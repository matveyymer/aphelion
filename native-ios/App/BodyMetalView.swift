import SwiftUI
import MetalKit
import UIKit
import QuartzCore

struct SurfaceInput {
    var axis: Vector = Vector(0,0,1)
    var light: Vector = Vector(1,0,0)
    var spin: Double = 0
    var primeMeridian: Vector? = nil
    func projectedSpin(axis:SIMD3<Float>,project:(Vector)->SIMD3<Float>) -> Float {
        guard let primeMeridian else{return Float(spin)}
        let p=project(primeMeridian)
        return Float(CartographicFrame.shaderPhase(axis:Vector(Double(axis.x),Double(axis.y),Double(axis.z)),
                                                    prime:Vector(Double(p.x),Double(p.y),Double(p.z))))
    }
    var period: Double = 0
    var radio = false
    var emissive = false
    var lighting = SurfaceGeometry.Lighting()
    var parentDirection: Vector? = nil
    /// x: material family; y: stable seed; z: Earth atlas layers or high exoplanet cloud opacity; w: catalog exoplanet temperature (K).
    var procedural = SIMD4<Float>.zero
    var proceduralAtmosphere: SIMD4<Float>? = nil
    var traits = SIMD4<Float>.zero
    var signature = SIMD4<Float>.zero
    var sourceTint = SIMD3<Float>(repeating:1)
    var appearanceStyle: Float = 0 // packed into sourceTint.w for non-pulsars
    var tint: SIMD3<Float>? = nil
    var usesAtlas = true
    var nebulaStyle: Float = 0

    func pulsarFrame(at seconds: Double) -> Pulsar.Frame? {
        period>0 ? Pulsar.frame(seconds:seconds,period:period,radio:radio):nil
    }

    func renderTraits(fps: Int) -> SIMD4<Float> {
        guard period > 0 else { return traits }
        let spin = Pulsar.spinAxis(radio:radio)
        let motion = min(0.55,2*Double.pi/(period*Double(max(fps,1))))
        return SIMD4(Float(spin.x),Float(spin.y),Float(spin.z),Float(motion))
    }
}

// Keep this layout in lockstep with SurfaceUniforms in Surface.metal.
// One Swift definition is used by both the detail card and the map.
struct SurfaceShaderUniforms {
    var axis,light,color,options,viewport: SIMD4<Float>
    var atmosphere,shape,source,occluder0,occluder1,occluder2,occluder3,procedural,traits,sourceTint: SIMD4<Float>
    var extraLight0,extraTint0,extraLight1,extraTint1,planetshine: SIMD4<Float>
    var display: SIMD4<Float> = .zero
    var signature: SIMD4<Float> = .zero
}

private final class BodyCanvasView: MTKView {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil,isPaused { setNeedsDisplay() }
    }
}

struct BodyMetalView: UIViewRepresentable {
    let id: String
    let input: SurfaceInput
    let baseColor: SIMD3<Float>
    let camera: BodyPreviewCamera
    let fps: Int
    let animate: Bool
    let sampleSurface: @MainActor (Double)->SurfaceInput
    let onOrbit: ((CGSize) -> Void)?
    var previewScale:Float=1
    var transparentBackground=false

    func makeCoordinator() -> Renderer { Renderer() }

    func makeUIView(context: Context) -> MTKView {
        let view = BodyCanvasView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColorMake(0,0,0,transparentBackground ? 0:1)
        view.backgroundColor = transparentBackground ? .clear:.black
        view.isOpaque = !transparentBackground
        view.layer.isOpaque = !transparentBackground
        view.framebufferOnly = true
        view.preferredFramesPerSecond = fps>=60 ? 60:30
        context.coordinator.configure(view)
        view.delegate = context.coordinator
        context.coordinator.installOrbitGesture(on:view)
        updateUIView(view,context:context)
        return view
    }

    func updateUIView(_ view: MTKView,context: Context) {
        // SwiftUI can reuse the platform view when its background policy changes.
        // Keep UIKit, CAMetalLayer, and the render-pass alpha in agreement.
        if view.isOpaque == transparentBackground || view.layer.isOpaque == transparentBackground {
            view.isOpaque = !transparentBackground
            view.layer.isOpaque = !transparentBackground
            view.backgroundColor = transparentBackground ? .clear:.black
            view.clearColor = MTLClearColorMake(0,0,0,transparentBackground ? 0:1)
            view.setNeedsDisplay()
        }
        context.coordinator.update(id:id,input:input,color:baseColor,camera:camera,
                                   sampleSurface:sampleSurface,onOrbit:onOrbit,previewScale:previewScale,
                                   transparentBackground:transparentBackground)
        let cadence=fps>=60 ? 60:30
        if view.preferredFramesPerSecond != cadence {view.preferredFramesPerSecond=cadence}
        // Accelerated time and independent pulsar animation use display cadence.
        // Pause, inactive/hidden cards and ordinary time keep on-demand draws.
        let drawOnDemand = !animate
        view.enableSetNeedsDisplay=drawOnDemand
        view.isPaused=drawOnDemand
        if drawOnDemand { view.setNeedsDisplay() }
    }

    static func dismantleUIView(_ view: MTKView,coordinator: Renderer) {
        view.isPaused = true;view.delegate = nil
    }

    @MainActor final class Renderer: NSObject, MTKViewDelegate, UIGestureRecognizerDelegate {
        private var clouds: MTLTexture?
        private var relief: MTLTexture?
        private var night: MTLTexture?
        private var device: MTLDevice?
        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var texture: MTLTexture?
        private var fallback: MTLTexture?
        private var id = ""
        private var input = SurfaceInput()
        private var sampleSurface: (@MainActor (Double)->SurfaceInput)?
        private var frameProbe=GPUFrameProbe()
        private var color = SIMD3<Float>(repeating:0.7)
        private var camera=BodyPreviewCamera()
        private var previewScale:Float=1
        private var transparentBackground=false
        private var onOrbit: ((CGSize) -> Void)?
        private weak var orbitGesture: UIPanGestureRecognizer?
        private weak var canvas: MTKView?
        private var atlasGeneration:UInt64=0

        func installOrbitGesture(on view: MTKView) {
            let gesture=UIPanGestureRecognizer(target:self,action:#selector(orbitChanged(_:)))
            gesture.minimumNumberOfTouches=1
            gesture.maximumNumberOfTouches=1
            gesture.delegate=self
            view.addGestureRecognizer(gesture)
            orbitGesture=gesture
        }

        @objc private func orbitChanged(_ gesture: UIPanGestureRecognizer) {
            guard gesture.state == .began || gesture.state == .changed,
                  let view=gesture.view else { return }
            let delta=gesture.translation(in:view)
            gesture.setTranslation(.zero,in:view)
            if delta != .zero { onOrbit?(CGSize(width:delta.x,height:delta.y)) }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,shouldReceive touch: UITouch)->Bool {
            guard onOrbit != nil,let view=gestureRecognizer.view else { return false }
            let p=touch.location(in:view)
            return BodyPreviewCamera.acceptsTouch(x:Double(p.x-view.bounds.minX),y:Double(p.y-view.bounds.minY),
                                                  width:Double(view.bounds.width),height:Double(view.bounds.height),
                                                  scale:Double(previewScale))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer)->Bool {
            // Only the enclosing scroll view waits, and only on touches the
            // model accepts. A drag outside the globe can still scroll the list.
            guard gestureRecognizer === orbitGesture,let view=gestureRecognizer.view,
                  let scroll=otherGestureRecognizer.view as? UIScrollView,
                  otherGestureRecognizer === scroll.panGestureRecognizer else { return false }
            return view.isDescendant(of:scroll)
        }

        func configure(_ view: MTKView) {
            canvas=view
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

        func update(id:String,input:SurfaceInput,color:SIMD3<Float>,camera:BodyPreviewCamera,
                    sampleSurface:@escaping @MainActor (Double)->SurfaceInput,onOrbit:((CGSize)->Void)?,previewScale:Float,
                    transparentBackground:Bool) {
            let reload = self.id != id || self.input.usesAtlas != input.usesAtlas
            self.input=input;self.color=color;self.camera=camera;self.onOrbit=onOrbit
            self.sampleSurface=sampleSurface
            self.previewScale=previewScale
            self.transparentBackground=transparentBackground
            if orbitGesture?.isEnabled != (onOrbit != nil) { orbitGesture?.isEnabled=onOrbit != nil }
            guard reload else { return }
            self.id = id;texture = nil
            clouds = nil;night = nil;relief = nil
            atlasGeneration &+= 1
            guard input.usesAtlas,let device else{return}
            if let width=TextureStore.pairedAtlasWidths[id] {
                let generation=atlasGeneration
                TextureStore.loadPair(id:id,device:device,width:width) { [weak self] pair in
                    guard let self,self.atlasGeneration==generation,let pair else{return}
                    self.texture=pair.albedo;self.relief=pair.relief
                    self.canvas?.setNeedsDisplay()
                }
                return
            }
            guard let url=TextureStore.url(id:id) else{return}
            let generation=atlasGeneration
            TextureStore.load(device:device,url:url,width:4096) { [weak self] atlas in
                guard let self,self.atlasGeneration==generation,let atlas else{return}
                self.texture=atlas
                self.canvas?.setNeedsDisplay()
                guard id=="earth" else {return}
                for layer in ["clouds","earthnight"] {
                    guard let layerURL=TextureStore.url(id:layer) else {continue}
                    TextureStore.load(device:device,url:layerURL,width:4096) { [weak self] overlay in
                        guard let self,self.atlasGeneration==generation else{return}
                        if layer=="clouds" {self.clouds=overlay}
                        else {self.night=overlay}
                        self.canvas?.setNeedsDisplay()
                    }
                }
            }
        }

        func mtkView(_ view: MTKView,drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard view.window != nil else { return }
            guard let pipeline,let queue,let drawable = view.currentDrawable,
                  let pass = view.currentRenderPassDescriptor,let tx = texture ?? fallback,
                  let buffer = queue.makeCommandBuffer(),let encoder = buffer.makeRenderCommandEncoder(descriptor:pass) else { return }
            let elapsed = ProcessInfo.processInfo.systemUptime
            // Same monotonic timestamp and confirmed trajectory as the map.
            // Never render the integrator's future batch endpoint as the present.
            let input = sampleSurface?(CACurrentMediaTime()) ?? self.input
            let pulsar = input.period > 0
            let pulse=input.pulsarFrame(at:elapsed)
            let axis=pulse?.magneticAxis ?? input.axis
            // Project every world-space input into the same viewing basis.
            // The orbit gesture does not move the star, reflector or body in the universe.
            let basis=camera.basis
            func screen(_ v: Vector) -> SIMD3<Float> {
                let p=basis.project(v)
                return SIMD3(Float(p.x),Float(p.y),Float(p.z))
            }
            let a = pulsar ? SIMD3<Float>(Float(axis.x),Float(axis.y),Float(axis.z)) : screen(axis)
            let l = screen(input.light)
            let geometry = SurfaceRenderGeometry.make(id:id,input:input,project:screen)
            var procedural = input.procedural
            if texture != nil { procedural.z = Float((clouds != nil ? 1:0) + (night != nil ? 2:0)) }
            var u = SurfaceShaderUniforms(axis:SIMD4(a,pulse.map{Float($0.phase.x)} ?? input.projectedSpin(axis:a,project:screen)),
                             light:SIMD4(l,input.emissive ? 1:0),
                             color:SIMD4(input.tint ?? color,texture == nil ? 0:(relief == nil ? 1:2)),
                             options:SIMD4(pulsar ? 1:0,input.radio ? 1:0,0,id == "saturn" ? 1:0),
                             viewport:SIMD4(Float(view.drawableSize.width),Float(view.drawableSize.height),0,0),
                             atmosphere:geometry.atmosphere,shape:geometry.shape,source:geometry.source,
                             occluder0:geometry.occluders[0],occluder1:geometry.occluders[1],occluder2:geometry.occluders[2],occluder3:geometry.occluders[3],procedural:procedural,
                             traits:input.renderTraits(fps:view.preferredFramesPerSecond),
                             sourceTint:SIMD4(input.sourceTint,pulse.map { Float($0.phase.y) } ?? input.appearanceStyle),
                             extraLight0:geometry.extraLight0,extraTint0:geometry.extraTint0,
                             extraLight1:geometry.extraLight1,extraTint1:geometry.extraTint1,
                             planetshine:geometry.planetshine,
                             display:SIMD4(MapBodyPresentation.nightFloor(isComet:input.procedural.x==ProceduralAppearance.Kind.comet.rawValue,
                                                                          isIo:id=="io"),previewScale,transparentBackground ? 1:0,input.nebulaStyle),
                             signature:input.signature)
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&u,length:MemoryLayout<SurfaceShaderUniforms>.stride,index:0)
            encoder.setFragmentTexture(tx,index:0)
            encoder.setFragmentTexture(relief ?? clouds ?? fallback,index:1)
            encoder.setFragmentTexture(night ?? fallback,index:2)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.endEncoding();buffer.present(drawable)
            frameProbe.sample(buffer,tag:"detail",start:elapsed)
            buffer.commit()
        }
    }
}


struct SurfaceRenderGeometry {
    let atmosphere,shape,source: SIMD4<Float>
    let occluders: [SIMD4<Float>]
    let extraLight0,extraTint0,extraLight1,extraTint1,planetshine:SIMD4<Float>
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
        func extra(_ i:Int)->(SIMD4<Float>,SIMD4<Float>) {
            guard i<input.lighting.extraLights.count else{return (.zero,.zero)}
            let light=input.lighting.extraLights[i]
            return (SIMD4(project(light.direction),Float(light.ratio)),SIMD4(light.tint,0))
        }
        let x=extra(0),y=extra(1)
        let bounce=input.lighting.planetshine.map { SIMD4(project($0.direction),Float($0.irradianceRatio)) } ?? .zero
        return Self(atmosphere:input.proceduralAtmosphere ?? SurfaceGeometry.atmosphere[id] ?? .zero,
                    shape:SIMD4(Float(e),angle,flat>0 ? Float(m):0,
                                SurfaceGeometry.twilightWidth(for:id,proceduralAtmosphere:input.proceduralAtmosphere)),
                    source:pack(input.lighting.source),occluders:occluders,
                    extraLight0:x.0,extraTint0:x.1,extraLight1:y.0,extraTint1:y.1,planetshine:bounce)
    }
}


/// Opt-in device profiling. No CPU/GPU timings are invented on CI.
/// Enable with the launch argument -diagnostics.gpuTiming YES.
struct GPUFrameProbe {
    private var frames=0
    mutating func sample(_ buffer:MTLCommandBuffer,tag:String,start:Double) {
        guard UserDefaults.standard.bool(forKey:"diagnostics.gpuTiming") else{return}
        frames=(frames+1)%120
        guard frames==0 else{return}
        let cpu=(ProcessInfo.processInfo.systemUptime-start)*1000
        buffer.addCompletedHandler { command in
            let gpu=(command.gpuEndTime-command.gpuStartTime)*1000
            print("Aphelion GPU timing [\(tag)] encode=\(cpu) ms, gpu=\(gpu) ms")
        }
    }
}
