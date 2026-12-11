import SwiftUI
import MetalKit
import ImageIO

// One GPU view for the entire map. Positions remain Double in the world model
// and are projected on CPU before conversion to Float pixel coordinates.
struct MapSurface {
    let id: String
    let point: CGPoint
    let radius: CGFloat
    let depth: Double
    let input: SurfaceInput
    let color: SIMD3<Float>
}
struct MapMetalView: UIViewRepresentable {
    let surfaces: [MapSurface]
    let side: Bool
    let fps:Int
    let textureLimit:Int

    func makeCoordinator() -> Renderer { Renderer() }
    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColorMake(0,0,0,0)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.layer.isOpaque = false
        view.isUserInteractionEnabled = false
        view.preferredFramesPerSecond = fps
        view.framebufferOnly = true
        context.coordinator.configure(view)
        view.delegate = context.coordinator
        context.coordinator.surfaces = surfaces
        context.coordinator.side = side
        context.coordinator.textureLimit=textureLimit
        return view
    }
    func updateUIView(_ view: MTKView,context: Context) {
        view.preferredFramesPerSecond=fps
        context.coordinator.surfaces = surfaces
        context.coordinator.side = side
        context.coordinator.textureLimit=textureLimit
    }
    static func dismantleUIView(_ view: MTKView,coordinator: Renderer) {
        view.isPaused = true;view.delegate = nil
    }
    final class Renderer: NSObject,MTKViewDelegate {
        struct Uniforms {
            var axis,light,color,options,viewport: SIMD4<Float>
            var atmosphere,shape,source,occluder0,occluder1,occluder2,occluder3: SIMD4<Float>
        }
        var surfaces: [MapSurface] = []
        var side = false
        var textureLimit=2048
        private var device: MTLDevice?
        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var white: MTLTexture?
        private var cache: [String:MTLTexture] = [:]
        private var order: [String] = []
        private var missing = Set<String>()
        private var cacheBytes=0
        private let cacheBudget=96*1024*1024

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
            white = d.makeTexture(descriptor:td)
            let bytes: [UInt8] = [255,255,255,255]
            bytes.withUnsafeBytes { p in
                if let b = p.baseAddress { white?.replace(region:MTLRegionMake2D(0,0,1,1),mipmapLevel:0,withBytes:b,bytesPerRow:4) }
            }
        }
        private func texture(_ id:String,radius:CGFloat)->MTLTexture? {
            // Select a texture tier from visible size and cap by user preference.
            let requested=min(max(1024,textureLimit),radius<150 ? 512:radius<400 ? 1024:radius<900 ? 2048:radius<1800 ? 4096:8192)
            let key="\(id):\(requested)"
            if let t=cache[key] {order.removeAll{$0==key};order.append(key);return t}
            guard !missing.contains(id),let device,
                  let url=Bundle.main.url(forResource:id,withExtension:"jpg",subdirectory:"Textures"),
                  let image=CGImageSourceCreateWithURL(url as CFURL,nil) else{missing.insert(id);return nil}
            guard let cg=CGImageSourceCreateThumbnailAtIndex(image,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceThumbnailMaxPixelSize:requested
            ] as CFDictionary),
            let t=try? MTKTextureLoader(device:device).newTexture(cgImage:cg,options:[.SRGB:false,.generateMipmaps:true]) else{missing.insert(id);return nil}
            // A single 8K texture can exceed the cache budget. Retain it while
            // visible but evict other entries, rather than decoding it every frame.
            let bytes=t.width*t.height*4*4/3
            while !order.isEmpty && (cacheBytes+bytes>cacheBudget || order.count>=12) {
                if let old=cache.removeValue(forKey:order.removeFirst()) {cacheBytes-=old.width*old.height*4*4/3}
            }
            cache[key]=t;order.append(key);cacheBytes+=bytes
            return t
        }
        func mtkView(_ view: MTKView,drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard view.window != nil else { return }
            guard let pipeline,let queue,let white,let drawable = view.currentDrawable,
                  let pass = view.currentRenderPassDescriptor,let command = queue.makeCommandBuffer(),
                  let encoder = command.makeRenderCommandEncoder(descriptor:pass) else { return }
            let width = Int(drawable.texture.width),height = Int(drawable.texture.height)
            guard view.bounds.width>0,view.bounds.height>0,width>0,height>0 else {
                encoder.endEncoding();command.commit();return
            }
            let sx = CGFloat(width)/view.bounds.width,sy = CGFloat(height)/view.bounds.height
            encoder.setRenderPipelineState(pipeline)
            let now = Date().timeIntervalSinceReferenceDate
            func screen(_ v: Vector) -> SIMD3<Float> {
                side ? SIMD3(Float(v.x),Float(v.z),Float(-v.y)) : SIMD3(Float(v.x),Float(v.y),Float(v.z))
            }
            for s in surfaces.sorted(by:{$0.depth<$1.depth}) {
                let r = s.radius*min(sx,sy),cx=s.point.x*sx,cy=s.point.y*sy
                let pulsar = s.input.period>0
                let geometry = SurfaceRenderGeometry.make(id:s.id,input:s.input,project:screen)
                let extent = r*(pulsar ? 7 : s.id == "saturn" ? 2.2 : CGFloat(geometry.shape.x)*(1+CGFloat(geometry.atmosphere.w)))+2
                let x0=max(0,Int(floor(max(-1,cx-extent)))),y0=max(0,Int(floor(max(-1,cy-extent))))
                let x1=min(width,Int(ceil(min(CGFloat(width)+1,cx+extent))))
                let y1=min(height,Int(ceil(min(CGFloat(height)+1,cy+extent))))
                guard x1>x0,y1>y0 else { continue }
                let tx = r>=7 ? texture(s.id,radius:r) : nil
                let a = pulsar ? Pulsar.axis(seconds:now.truncatingRemainder(dividingBy:s.input.period),period:s.input.period,radio:s.input.radio) : s.input.axis
                let axis = pulsar ? SIMD3<Float>(Float(a.x),Float(a.y),Float(a.z)) : screen(a)
                var u = Uniforms(axis:SIMD4(axis,Float(s.input.spin)),
                    light:SIMD4(screen(s.input.light),s.input.emissive ? 1:0),
                    color:SIMD4(s.color,tx == nil ? 0:1),
                    options:SIMD4(pulsar ? 1:0,s.input.radio ? 1:0,Float(r),s.id == "saturn" ? 1:0),
                    viewport:SIMD4(Float(width),Float(height),Float(cx),Float(cy)),
                    atmosphere:geometry.atmosphere,shape:geometry.shape,source:geometry.source,
                    occluder0:geometry.occluders[0],occluder1:geometry.occluders[1],occluder2:geometry.occluders[2],occluder3:geometry.occluders[3])
                encoder.setScissorRect(MTLScissorRect(x:x0,y:y0,width:x1-x0,height:y1-y0))
                encoder.setFragmentBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
                encoder.setFragmentTexture(tx ?? white,index:0)
                encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            }
            encoder.endEncoding();command.present(drawable);command.commit()
        }
    }
}
