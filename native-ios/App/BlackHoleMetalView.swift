import SwiftUI
import MetalKit
import simd

struct BlackHoleMetalView: UIViewRepresentable {
    var spin: Double
    var kerr: Bool
    var yaw: Double
    var pitch: Double
    var distance: Double
    var paused: Bool
    var speed: Double
    var meter: MapFrameMeter? = nil

    func makeCoordinator() -> Renderer { Renderer() }
    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        v.colorPixelFormat = .bgra8Unorm
        v.clearColor = MTLClearColorMake(0,0,0,1)
        v.framebufferOnly = true
        v.preferredFramesPerSecond = UserDefaults.standard.integer(forKey:"graphics.fps") >= 60 ? 60 : 30
        v.autoResizeDrawable = true
        context.coordinator.configure(v)
        context.coordinator.input = self
        v.enableSetNeedsDisplay=paused;v.isPaused=paused
        v.delegate = context.coordinator
        return v
    }
    func updateUIView(_ v: MTKView,context: Context) {
        context.coordinator.input = self
        v.enableSetNeedsDisplay=paused;v.isPaused=paused
        if paused {v.setNeedsDisplay()}
        // Cached geometry makes idle frames cheap, so honour the 60 FPS setting here too.
        v.preferredFramesPerSecond = UserDefaults.standard.integer(forKey:"graphics.fps") >= 60 ? 60 : 30
    }
    static func dismantleUIView(_ v: MTKView,coordinator: Renderer) { v.isPaused = true;v.delegate = nil }

    final class Renderer: NSObject, MTKViewDelegate {
        struct Uniforms {
            var viewport,eye,right,up,forward,options,extra: SIMD4<Float>
        }
        private struct FrameKey: Equatable {
            let spin,yaw,pitch,distance: Double
            let kerr: Bool
            let width,height: Int
        }

        var input = BlackHoleMetalView(spin:0.8,kerr:false,yaw:0.9,pitch:0.2,distance:26,paused:false,speed:1)
        private var queue: MTLCommandQueue?
        private var kerrTrace: MTLRenderPipelineState?
        private var kerrShade: MTLRenderPipelineState?
        private var schwarzTrace: MTLRenderPipelineState?
        private var schwarzShade: MTLRenderPipelineState?
        private var compositePipeline: MTLRenderPipelineState?
        private var rayTexture: MTLTexture?
        private var kerrSky: MTLTexture?
        private var kerrDisk: MTLTexture?
        private var kerrDisk2: MTLTexture?
        private var cachedKerrFrame: FrameKey?
        private weak var activeMeter: MapFrameMeter?
        private var meterSession: UInt64 = 0
        private var lastCameraEdit = 0.0
        private var previous = ProcessInfo.processInfo.systemUptime
        private var time = 0.0
        private var inFlight = false
        private var lastFrame: FrameKey?
        private var lastModel: Bool?
        private var rayBudget = BlackHoleRayBudget(kerr:false)
        private var wasMoving = false

        func configure(_ view: MTKView) {
            guard let device = view.device, let library = device.makeDefaultLibrary() else { return }
            queue = device.makeCommandQueue()
            func pipeline(_ name: String, format: MTLPixelFormat,
                          secondary: MTLPixelFormat = .invalid,
                          tertiary: MTLPixelFormat = .invalid) -> MTLRenderPipelineState? {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name:"aphBHVertex")
                d.fragmentFunction = library.makeFunction(name:name)
                d.colorAttachments[0].pixelFormat = format
                d.colorAttachments[1].pixelFormat = secondary
                d.colorAttachments[2].pixelFormat = tertiary
                return try? device.makeRenderPipelineState(descriptor:d)
            }
            kerrTrace = pipeline("aphKerrTrace",format:.rgba16Float,secondary:.rgba32Float)
            kerrShade = pipeline("aphKerrShade",format:.rgba16Float)
            schwarzTrace = pipeline("aphSchwarzTrace",format:.rgba16Float,secondary:.rgba32Float,tertiary:.rgba32Float)
            schwarzShade = pipeline("aphSchwarzShade",format:.rgba16Float)
            compositePipeline = pipeline("aphBHComposite", format:view.colorPixelFormat)
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            lastFrame = nil
        }

        private func makeTexture(device: MTLDevice, width: Int, height: Int,
                                 format: MTLPixelFormat) -> MTLTexture? {
            let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:width,height:height,mipmapped:false)
            d.usage = [.renderTarget,.shaderRead]
            d.storageMode = .private
            return device.makeTexture(descriptor:d)
        }

        private func targetTexture(device: MTLDevice, width: Int, height: Int, moving: Bool) -> MTLTexture? {
            let (w,h) = rayBudget.size(width:width,height:height,moving:moving)
            if let stored = rayTexture, stored.width == w, stored.height == h { return stored }
            // The HDR texture can be reused over consecutive animation frames;
            // changing its grid invalidates the cached geometry on that grid.
            cachedKerrFrame = nil
            rayTexture = makeTexture(device:device,width:w,height:h,format:.rgba16Float)
            return rayTexture
        }

        private func pass(to target: MTLTexture, geometry: MTLTexture? = nil,
                          secondGeometry: MTLTexture? = nil) -> MTLRenderPassDescriptor {
            let p=MTLRenderPassDescriptor()
            p.colorAttachments[0].texture=target
            p.colorAttachments[0].loadAction = .dontCare
            p.colorAttachments[0].storeAction = .store
            if let geometry {
                p.colorAttachments[1].texture=geometry
                p.colorAttachments[1].loadAction = .dontCare
                p.colorAttachments[1].storeAction = .store
            }
            if let secondGeometry {
                p.colorAttachments[2].texture=secondGeometry
                p.colorAttachments[2].loadAction = .dontCare
                p.colorAttachments[2].storeAction = .store
            }
            return p
        }

        func draw(in view: MTKView) {
            let now = ProcessInfo.processInfo.systemUptime
            let delta = min(0.10,max(0,now-previous))
            previous = now
            guard view.window != nil else { return }
            let state = input
            if !state.paused { time += delta*state.speed*2.2 }
            // Do not enqueue stale camera positions when the ray pass runs long.
            guard !inFlight,let composite = compositePipeline,let queue,let device = view.device else { return }
            if state.kerr && (kerrTrace == nil || kerrShade == nil) { return }
            if !state.kerr && (schwarzTrace == nil || schwarzShade == nil) { return }
            let width = Int(view.drawableSize.width), height = Int(view.drawableSize.height)
            guard width >= 2,height >= 2 else { return }
            let frame = FrameKey(spin:state.spin,yaw:state.yaw,pitch:state.pitch,distance:state.distance,
                                 kerr:state.kerr,width:width,height:height)
            if let lastFrame, lastFrame != frame { lastCameraEdit = now }
            let moving = now-lastCameraEdit < 0.20
            let currentMeter = state.paused ? nil : state.meter
            if activeMeter !== currentMeter {
                _ = activeMeter?.restart()
                activeMeter = currentMeter
                meterSession = currentMeter?.restart() ?? 0
            } else if lastModel != state.kerr {
                meterSession = currentMeter?.restart() ?? 0
            }
            if state.paused && lastFrame == frame && moving == wasMoving { return }
            if lastModel != state.kerr {
                lastModel = state.kerr
                rayBudget = BlackHoleRayBudget(kerr:state.kerr)
                cachedKerrFrame = nil
                kerrDisk = nil; kerrSky = nil; kerrDisk2 = nil
            }
            guard let drawable = view.currentDrawable, let drawablePass = view.currentRenderPassDescriptor,
                  let target = targetTexture(device:device,width:drawable.texture.width,height:drawable.texture.height,
                                             moving:moving),
                  let command = queue.makeCommandBuffer() else { return }

            let y = Float(state.yaw),p = Float(state.pitch),d = Float(state.distance)
            let eye = d*SIMD3<Float>(cos(p)*sin(y),sin(p),cos(p)*cos(y))
            let forward = simd_normalize(-eye)
            let right = simd_normalize(SIMD3<Float>(-forward.z,0,forward.x))
            let up = simd_cross(right,forward)
            let k = Kerr.Parameters(spin:state.spin)
            let focus=Float(BlackHoleRaySampling.focus(at:state.distance))
            let aspect=Float(drawable.texture.width)/Float(drawable.texture.height)
            var u = Uniforms(viewport:SIMD4(Float(target.width),Float(target.height),focus,aspect),
                             eye:SIMD4(eye,0),right:SIMD4(right,0),up:SIMD4(up,0),forward:SIMD4(forward,0),
                             options:SIMD4(Float(time),Float(tan(Double(0.4))),Float(k.a),Float(k.horizon)),
                             extra:SIMD4(Float(k.isco),0,0,0))
            // Both models trace geometry only when the camera changes; every frame only shades.
            let kerrModel = state.kerr
            guard let trace = kerrModel ? kerrTrace : schwarzTrace,
                  let shade = kerrModel ? kerrShade : schwarzShade else { return }
            if kerrSky?.width != target.width || kerrSky?.height != target.height || kerrDisk == nil
                || (!kerrModel && kerrDisk2 == nil) {
                kerrSky=makeTexture(device:device,width:target.width,height:target.height,format:.rgba16Float)
                kerrDisk=makeTexture(device:device,width:target.width,height:target.height,format:.rgba32Float)
                kerrDisk2 = kerrModel ? nil : makeTexture(device:device,width:target.width,height:target.height,
                                                         format:.rgba32Float)
                cachedKerrFrame=nil
            }
            guard let sky=kerrSky,let disk=kerrDisk else { return }
            let disk2 = kerrDisk2
            if !kerrModel && disk2 == nil { return }
            let traced=cachedKerrFrame != frame
            if traced {
                guard let ray=command.makeRenderCommandEncoder(
                    descriptor:pass(to:sky,geometry:disk,secondGeometry:kerrModel ? nil:disk2)) else {return}
                ray.setRenderPipelineState(trace)
                ray.setFragmentBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
                ray.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
                ray.endEncoding()
            }
            guard let color=command.makeRenderCommandEncoder(descriptor:pass(to:target)) else {return}
            color.setRenderPipelineState(shade)
            color.setFragmentBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
            color.setFragmentTexture(sky,index:0);color.setFragmentTexture(disk,index:1)
            if !kerrModel { color.setFragmentTexture(disk2,index:2) }
            color.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            color.endEncoding()

            guard let output = command.makeRenderCommandEncoder(descriptor:drawablePass) else { return }
            var nativeSize = SIMD4(Float(drawable.texture.width),Float(drawable.texture.height),focus,0)
            output.setRenderPipelineState(composite)
            output.setFragmentTexture(target,index:0)
            output.setFragmentBytes(&nativeSize,length:MemoryLayout<SIMD4<Float>>.stride,index:0)
            output.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            output.endEncoding()

            inFlight = true
            lastFrame = frame
            wasMoving = moving
            if traced { cachedKerrFrame = frame }
            let model = state.kerr
            command.addCompletedHandler { [weak self] finished in
                let cost = finished.gpuEndTime-finished.gpuStartTime
                let succeeded = finished.status == .completed
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.inFlight = false
                    if succeeded {
                        if traced && self.lastModel == model { self.rayBudget.recordGPUTime(cost) }
                    } else {
                        self.lastFrame = nil
                        self.cachedKerrFrame = nil
                    }
                }
            }
            if let meter = activeMeter {
                let token = meterSession
                drawable.addPresentedHandler { [weak meter] shown in
                    meter?.didPresent(at:shown.presentedTime,token:token)
                }
            }
            command.present(drawable)
            command.commit()
        }
    }
}
