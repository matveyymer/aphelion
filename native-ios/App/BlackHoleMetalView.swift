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

    func makeCoordinator() -> Renderer { Renderer() }
    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        v.colorPixelFormat = .bgra8Unorm
        v.clearColor = MTLClearColorMake(0,0,0,1)
        v.framebufferOnly = true
        v.preferredFramesPerSecond = 24
        v.autoResizeDrawable = false
        context.coordinator.configure(v)
        context.coordinator.input = self
        v.delegate = context.coordinator
        return v
    }
    func updateUIView(_ v: MTKView,context: Context) { context.coordinator.input = self }
    static func dismantleUIView(_ v: MTKView,coordinator: Renderer) { v.isPaused = true;v.delegate = nil }

    final class Renderer: NSObject,MTKViewDelegate {
        struct Uniforms {
            var viewport,eye,right,up,forward,options,extra: SIMD4<Float>
        }
        var input = BlackHoleMetalView(spin:0.8,kerr:false,yaw:0.9,pitch:0.2,distance:26,paused:false,speed:1)
        private var queue: MTLCommandQueue?
        private var kerrPipeline: MTLRenderPipelineState?
        private var schwarzPipeline: MTLRenderPipelineState?
        private var previous = ProcessInfo.processInfo.systemUptime
        private var time = 0.0

        func configure(_ view: MTKView) {
            guard let device = view.device,let library = device.makeDefaultLibrary() else { return }
            queue = device.makeCommandQueue()
            func pipeline(_ name: String) -> MTLRenderPipelineState? {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name:"aphBHVertex")
                d.fragmentFunction = library.makeFunction(name:name)
                d.colorAttachments[0].pixelFormat = view.colorPixelFormat
                return try? device.makeRenderPipelineState(descriptor:d)
            }
            kerrPipeline = pipeline("aphKerrFragment")
            schwarzPipeline = pipeline("aphSchwarzschildFragment")
        }
        func mtkView(_ view: MTKView,drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard view.window != nil else { return }
            let now = ProcessInfo.processInfo.systemUptime
            if !input.paused { time += min(0.1,max(0,now-previous))*input.speed*2.2 }
            previous = now
            let size = view.bounds.size
            guard size.width > 0,size.height > 0 else { return }
            // Conservative GPU pixel budget for the initial native version.
            let factor = min(1.0,420.0/max(size.width,size.height))
            let target = CGSize(width:max(2,round(size.width*factor)),height:max(2,round(size.height*factor)))
            if view.drawableSize != target { view.drawableSize = target }
            guard let pipeline = input.kerr ? kerrPipeline : schwarzPipeline,
                  let queue,let drawable = view.currentDrawable,let pass = view.currentRenderPassDescriptor,
                  let command = queue.makeCommandBuffer(),let encoder = command.makeRenderCommandEncoder(descriptor:pass) else { return }
            let y = Float(input.yaw),p = Float(input.pitch),d = Float(input.distance)
            let eye = d*SIMD3<Float>(cos(p)*sin(y),sin(p),cos(p)*cos(y))
            let forward = simd_normalize(-eye)
            let right = simd_normalize(SIMD3<Float>(-forward.z,0,forward.x))
            let up = simd_cross(right,forward)
            let k = Kerr.Parameters(spin:input.spin)
            var u = Uniforms(viewport:SIMD4(Float(target.width),Float(target.height),0,0),
                             eye:SIMD4(eye,0),right:SIMD4(right,0),up:SIMD4(up,0),forward:SIMD4(forward,0),
                             options:SIMD4(Float(time),Float(tan(Double(0.4))),Float(k.a),Float(k.horizon)),
                             extra:SIMD4(Float(k.isco),0,0,0))
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.endEncoding();command.present(drawable);command.commit()
        }
    }
}
