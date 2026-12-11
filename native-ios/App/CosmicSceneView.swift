import SwiftUI
import MetalKit
import simd

enum CosmicKind { case bang,milkyWay }
struct CosmicSceneView: View {
    let kind: CosmicKind
    @State private var time=0.0
    @State private var paused=false
    @State private var speed=1.0
    @State private var reset=0
    @State private var yaw=0.7
    @State private var pitch=0.35
    @State private var zoom=1.0
    @GestureState private var drag:CGSize = .zero
    @GestureState private var pinch:CGFloat = 1

    var body: some View {
        ScrollView {
            VStack(spacing:16) {
                CosmicMetalView(kind:kind,time:$time,paused:paused,speed:speed,reset:reset,
                    yaw:yaw-Double(drag.width)*0.006,pitch:min(1.5,max(-1.5,pitch+Double(drag.height)*0.006)),
                    zoom:max(0.4,min(3,zoom*Double(pinch))))
                    .frame(height:390)
                    .gesture(DragGesture().updating($drag){v,s,_ in s=v.translation}
                        .onEnded{v in yaw -= Double(v.translation.width)*0.006;pitch=min(1.5,max(-1.5,pitch+Double(v.translation.height)*0.006))})
                    .simultaneousGesture(MagnifyGesture().updating($pinch){v,s,_ in s=v.magnification}
                        .onEnded{v in zoom=max(0.4,min(3,zoom*Double(v.magnification)))})
                HStack {
                    Button(paused ? "Продолжить":"Пауза"){paused.toggle()}
                    Spacer()
                    Button("С начала"){time=0;reset += 1}
                }
                if kind == .bang {
                    Slider(value:Binding(get:{min(8,max(0,time))},set:{paused=true;time=$0}),in:0...8)
                    let epoch=BangScene.epochs[min(8,max(0,Int(time)))]
                    Text(epoch.time+" после Большого взрыва").font(.caption).foregroundStyle(.secondary)
                    Text(epoch.title).font(.headline)
                    Text(epoch.description)
                    Text("Масштабный фактор a = \(BangScene.scale(time),format:.number.precision(.fractionLength(4)))")
                } else {
                    Text("Время: \(time,format:.number.precision(.fractionLength(1))) млн лет")
                    Text("Оборотов Солнца: \(MilkyWayScene.omega(8.2)*time/(2*Double.pi),format:.number.precision(.fractionLength(2)))")
                    Text("Рукава, искривлённый диск и движение Солнца вокруг центра. Орбиты планет и вертикальный масштаб преувеличены.")
                }
                Text("Скорость симуляции").font(.caption)
                Slider(value:$speed,in:0.1...4)
                Text("Иллюстративная модель из v205, а не точный прогноз физической эволюции.").font(.caption).foregroundStyle(.secondary)
            }.padding()
        }.navigationTitle(kind == .bang ? "Большой взрыв":"Млечный Путь")
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct CosmicMetalView: UIViewRepresentable {
    let kind: CosmicKind
    @Binding var time: Double
    let paused:Bool
    let speed:Double
    let reset:Int
    let yaw,pitch,zoom:Double

    func makeCoordinator() -> Renderer { Renderer(kind:kind) }
    func makeUIView(context:Context) -> MTKView {
        let v=MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        v.colorPixelFormat = .bgra8Unorm
        v.clearColor=MTLClearColorMake(0,0,0,1)
        v.framebufferOnly=true;v.preferredFramesPerSecond=24
        context.coordinator.configure(v);context.coordinator.input=self
        v.delegate=context.coordinator
        return v
    }
    func updateUIView(_ v:MTKView,context:Context){context.coordinator.input=self}
    static func dismantleUIView(_ v:MTKView,coordinator:Renderer){v.isPaused=true;v.delegate=nil}

    final class Renderer:NSObject,MTKViewDelegate {
        struct Camera { var eye,right,up,forward,viewport:SIMD4<Float> }
        var input:CosmicMetalView?
        private let bang:BangScene?
        private let milkyWay:MilkyWayScene?
        private var queue:MTLCommandQueue?
        private var pipeline:MTLRenderPipelineState?
        private var previous=ProcessInfo.processInfo.systemUptime
        private var time=0.0,lastUI=0.0,lastReset=0
        init(kind:CosmicKind){
            bang=kind == .bang ? BangScene():nil
            milkyWay=kind == .milkyWay ? MilkyWayScene():nil
            super.init()
        }
        func configure(_ v:MTKView){
            guard let d=v.device,let lib=d.makeDefaultLibrary() else{return}
            queue=d.makeCommandQueue()
            let p=MTLRenderPipelineDescriptor()
            p.vertexFunction=lib.makeFunction(name:"aphCosmicVertex")
            p.fragmentFunction=lib.makeFunction(name:"aphCosmicFragment")
            let a=p.colorAttachments[0]!
            a.pixelFormat=v.colorPixelFormat;a.isBlendingEnabled=true
            a.sourceRGBBlendFactor = .one;a.destinationRGBBlendFactor = .one
            a.sourceAlphaBlendFactor = .one;a.destinationAlphaBlendFactor = .one
            pipeline=try? d.makeRenderPipelineState(descriptor:p)
        }
        func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
        func draw(in v:MTKView){
            guard let input,let pipeline,let queue,let device=v.device,
                  let drawable=v.currentDrawable,let pass=v.currentRenderPassDescriptor,
                  let cmd=queue.makeCommandBuffer() else{return}
            let now=ProcessInfo.processInfo.systemUptime,dt=min(0.05,max(0,now-previous))
            previous=now
            if lastReset != input.reset {time=0;lastReset=input.reset}
            if input.paused {time=input.time}
            else {time += dt*input.speed*(input.kind == .bang ? 0.5:12)}
            if input.kind == .bang {time=min(8,max(0,time))}
            if now-lastUI>0.15 && !input.paused {
                lastUI=now;let t=time
                DispatchQueue.main.async {input.time=t}
            }
            let particles=bang?.particles(at:time) ?? milkyWay?.particles(at:time) ?? []
            guard !particles.isEmpty else{return}
            let buffer=particles.withUnsafeBytes { bytes -> MTLBuffer? in
                guard let ptr=bytes.baseAddress else{return nil}
                return device.makeBuffer(bytes:ptr,length:bytes.count,options:.storageModeShared)
            }
            guard let buffer,let enc=cmd.makeRenderCommandEncoder(descriptor:pass) else{return}
            let y=Float(input.yaw),p=Float(input.pitch),d=Float((input.kind == .bang ? 5.2:27)/input.zoom)
            let eye=d*SIMD3<Float>(cos(p)*sin(y),sin(p),cos(p)*cos(y))
            let forward=simd_normalize(-eye),right=simd_normalize(SIMD3<Float>(-forward.z,0,forward.x)),up=simd_cross(right,forward)
            let w=Float(drawable.texture.width),h=Float(drawable.texture.height)
            var camera=Camera(eye:SIMD4(eye,0),right:SIMD4(right,0),up:SIMD4(up,0),forward:SIMD4(forward,0),viewport:SIMD4(w,h,h/(2*tan(Float(0.4))),0))
            enc.setRenderPipelineState(pipeline)
            enc.setVertexBuffer(buffer,offset:0,index:0)
            enc.setVertexBytes(&camera,length:MemoryLayout<Camera>.stride,index:1)
            enc.drawPrimitives(type:.point,vertexStart:0,vertexCount:particles.count)
            enc.endEncoding();cmd.present(drawable);cmd.commit()
        }
    }
}
