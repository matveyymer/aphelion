import SwiftUI
import MetalKit

struct SurfaceInput {
    var axis: Vector = Vector(0,0,1)
    var light: Vector = Vector(1,0,0)
    var spin: Double = 0
    var period: Double = 0
    var radio = false
    var emissive = false
    var lighting = SurfaceGeometry.Lighting()
    var parentDirection: Vector? = nil
}

struct BodyMetalView: UIViewRepresentable {
    let id: String
    let input: SurfaceInput
    let baseColor: SIMD3<Float>

    func makeCoordinator() -> Renderer { Renderer() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColorMake(0,0,0,1)
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 30
        context.coordinator.configure(view)
        view.delegate = context.coordinator
        context.coordinator.update(id:id,input:input,color:baseColor)
        return view
    }

    func updateUIView(_ view: MTKView,context: Context) {
        context.coordinator.update(id:id,input:input,color:baseColor)
    }

    static func dismantleUIView(_ view: MTKView,coordinator: Renderer) {
        view.isPaused = true;view.delegate = nil
    }

    final class Renderer: NSObject, MTKViewDelegate {
        private struct Uniforms {
            var axis: SIMD4<Float>
            var light: SIMD4<Float>
            var color: SIMD4<Float>
            var options: SIMD4<Float>
            var viewport: SIMD4<Float>
            var atmosphere,shape,source,occluder0,occluder1,occluder2,occluder3: SIMD4<Float>
        }
        private var device: MTLDevice?
        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var texture: MTLTexture?
        private var fallback: MTLTexture?
        private var id = ""
        private var input = SurfaceInput()
        private var color = SIMD3<Float>(repeating:0.7)
        private var started = ProcessInfo.processInfo.systemUptime

        func configure(_ view: MTKView) {
            guard let d = view.device,let library = d.makeDefaultLibrary() else { return }
            device = d;queue = d.makeCommandQueue()
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name:"aphSurfaceVertex")
            desc.fragmentFunction = library.makeFunction(name:"aphSurfaceFragment")
            desc.colorAttachments[0].pixelFormat = view.colorPixelFormat
            pipeline = try? d.makeRenderPipelineState(descriptor:desc)
            let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:1,height:1,mipmapped:false)
            td.usage = .shaderRead
            fallback = d.makeTexture(descriptor:td)
            let white: [UInt8] = [255,255,255,255]
            white.withUnsafeBytes { bytes in
                if let ptr = bytes.baseAddress { fallback?.replace(region:MTLRegionMake2D(0,0,1,1),mipmapLevel:0,withBytes:ptr,bytesPerRow:4) }
            }
        }

        func update(id: String,input: SurfaceInput,color: SIMD3<Float>) {
            self.input = input;self.color = color
            guard self.id != id else { return }
            self.id = id;started = ProcessInfo.processInfo.systemUptime;texture = nil
            guard let device,let url = Bundle.main.url(forResource:id,withExtension:"jpg",subdirectory:"Textures") else { return }
            texture = try? MTKTextureLoader(device:device).newTexture(URL:url,options:[.SRGB:false,.generateMipmaps:true,.textureUsage:NSNumber(value:MTLTextureUsage.shaderRead.rawValue)])
        }

        func mtkView(_ view: MTKView,drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard view.window != nil else { return }
            guard let pipeline,let queue,let drawable = view.currentDrawable,
                  let pass = view.currentRenderPassDescriptor,let tx = texture ?? fallback,
                  let buffer = queue.makeCommandBuffer(),let encoder = buffer.makeRenderCommandEncoder(descriptor:pass) else { return }
            let elapsed = ProcessInfo.processInfo.systemUptime-started
            let pulsar = input.period > 0
            let axis = pulsar ? Pulsar.axis(seconds:elapsed,period:input.period,radio:input.radio) : input.axis
            // Detail camera looks along -Y, north (+Z) up; right is +X.
            func screen(_ v: Vector) -> SIMD3<Float> { SIMD3(Float(v.x),Float(v.z),Float(-v.y)) }
            let a = pulsar ? SIMD3<Float>(Float(axis.x),Float(axis.y),Float(axis.z)) : screen(axis)
            let l = screen(input.light)
            let geometry = SurfaceRenderGeometry.make(id:id,input:input,project:screen)
            var u = Uniforms(axis:SIMD4(a,Float(input.spin)),
                             light:SIMD4(l,input.emissive ? 1:0),
                             color:SIMD4(color,texture == nil ? 0:1),
                             options:SIMD4(pulsar ? 1:0,input.radio ? 1:0,0,id == "saturn" ? 1:0),
                             viewport:SIMD4(Float(view.drawableSize.width),Float(view.drawableSize.height),0,0),
                             atmosphere:geometry.atmosphere,shape:geometry.shape,source:geometry.source,
                             occluder0:geometry.occluders[0],occluder1:geometry.occluders[1],occluder2:geometry.occluders[2],occluder3:geometry.occluders[3])
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
            encoder.setFragmentTexture(tx,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.endEncoding();buffer.present(drawable);buffer.commit()
        }
    }
}


struct SurfaceRenderGeometry {
    let atmosphere,shape,source: SIMD4<Float>
    let occluders: [SIMD4<Float>]
    static func make(id:String,input:SurfaceInput,project:(Vector)->SIMD3<Float>)->Self {
        let a=project(input.axis)
        let flat=SurfaceGeometry.flattening[id] ?? 0
        let e=SurfaceGeometry.elongation[id] ?? 1
        let m=sqrt((1-flat)*(1-flat)+(1-(1-flat)*(1-flat))*Double(a.z*a.z))
        let p=input.parentDirection.map(project)
        let angle:Float
        if e>1 {
            if let p,abs(p.x)+abs(p.y)>1e-8 {angle=atan2(p.y,p.x)}
            else {angle=atan2(a.y,a.x)+Float.pi/2}
        } else {angle=atan2(a.y,a.x)}
        func pack(_ sphere:SurfaceGeometry.Sphere?)->SIMD4<Float> {
            guard let sphere else{return .zero}
            return SIMD4(project(sphere.position),Float(sphere.radius))
        }
        var occluders=input.lighting.occluders.prefix(4).map{pack($0)}
        while occluders.count<4 {occluders.append(.zero)}
        return Self(atmosphere:SurfaceGeometry.atmosphere[id] ?? .zero,
                    shape:SIMD4(Float(e),angle,flat>0 ? Float(m):0,0),
                    source:pack(input.lighting.source),occluders:occluders)
    }
}
