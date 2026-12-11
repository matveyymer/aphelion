import SwiftUI
import MetalKit
import simd

enum CosmicKind {
    case bang,milkyWay,galaxy,formation
    var title:String {
        switch self {
        case .bang:return "Большой взрыв"
        case .milkyWay:return "Млечный Путь"
        case .galaxy:return "Столкновение галактик"
        case .formation:return "Рождение системы"
        }
    }
    var distance:Double {
        switch self {case .bang:return 5.2;case .milkyWay:return 27;case .galaxy:return 36;case .formation:return 46}
    }
}
struct CosmicSceneView: View {
    let kind:CosmicKind
    @Binding var showInfo:Bool
    @State private var time=0.0
    @State private var detail=""
    @State private var paused=false
    @State private var speed=1.0
    @State private var reset=0
    @State private var yaw=0.7
    @State private var pitch=0.35
    @State private var zoom=1.0

    var body:some View {
        ZStack {
                CosmicMetalView(kind:kind,time:$time,detail:$detail,paused:paused,speed:speed,reset:reset,
                                yaw:yaw,pitch:pitch,zoom:zoom)
                MapGestureSurface(pan:{d in
                    yaw -= Double(d.width)*0.006
                    pitch=min(1.5,max(-1.5,pitch+Double(d.height)*0.006))
                },pinch:{_,_,factor,_ in
                    zoom=max(0.4,min(4,zoom*Double(factor)))
                },tap:{_ in},doubleTap:{_,_ in zoom=min(4,zoom*1.5)})
        }
        .ignoresSafeArea(.container,edges:.all)
        .safeAreaInset(edge:.bottom,spacing:0) {
            SimulationControls(paused:$paused,speed:$speed,maxSpeed:kind == .formation || kind == .galaxy ? 12:4,reset:{
                time=0;detail="";reset+=1;yaw=0.7;pitch=0.35;zoom=1
            }) {
                if kind == .bang {
                    Slider(value:Binding(get:{min(8,max(0,time))},set:{paused=true;time=$0}),in:0...8)
                    Text(LocalizedStringKey(BangScene.epochs[min(8,max(0,Int(time)))].title)).font(.caption)
                } else if kind == .milkyWay {
                    Text("\(time,format:.number.precision(.fractionLength(1))) млн лет").font(.caption.monospacedDigit())
                } else {
                    Text(detail).font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
        }
        .sheet(isPresented:$showInfo){
            NavigationStack {
                List {
                    Section(LocalizedStringKey(kind.title)) {
                        if kind == .bang {
                            let epoch=BangScene.epochs[min(8,max(0,Int(time)))]
                            Text(LocalizedStringKey(epoch.time)).font(.caption)
                            Text(LocalizedStringKey(epoch.title)).font(.headline)
                            Text(LocalizedStringKey(epoch.description))
                            Text("Масштабный фактор a = \(BangScene.scale(time),format:.number.precision(.fractionLength(4)))")
                        } else if kind == .milkyWay {
                            Text("Время: \(time,format:.number.precision(.fractionLength(1))) млн лет")
                            Text("Оборотов Солнца: \(MilkyWayScene.omega(8.2)*time/(2*Double.pi),format:.number.precision(.fractionLength(2)))")
                            Text("Рукава, искривлённый диск и движение Солнца вокруг центра. Орбиты планет и вертикальный масштаб преувеличены.")
                        } else {
                            Text(detail)
                            Text(LocalizedStringKey(kind == .galaxy ? "Два массивных ядра, пробные звёзды, потенциал гало и динамическое трение. Yoshida-4: ядра на CPU, звёзды на Metal Compute при поддержке GPU.":"Коллапс облака, протозвезда, вязкость диска, аккреция, столкновения планетезималей и миграция гигантов."))
                        }
                    }
                    Text("Иллюстративная модель из v205, а не точный прогноз физической эволюции.").font(.caption).foregroundStyle(.secondary)
                }.navigationTitle("О симуляции").toolbar{Button("Готово"){showInfo=false}}
            }.presentationDetents([.medium,.large])
        }
    }
}

struct CosmicMetalView: UIViewRepresentable {
    let kind: CosmicKind
    @Binding var time: Double
    @Binding var detail: String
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
        private var galaxy:GalaxyScene?
        private var galaxyGPU:GalaxyCompute?
        private var formation:FormationScene?
        private var queue:MTLCommandQueue?
        private var pipeline:MTLRenderPipelineState?
        private var previous=ProcessInfo.processInfo.systemUptime
        private var time=0.0,lastUI=0.0,lastReset=0
        init(kind:CosmicKind){
            bang=kind == .bang ? BangScene():nil
            milkyWay=kind == .milkyWay ? MilkyWayScene():nil
            galaxy=kind == .galaxy ? GalaxyScene():nil
            formation=kind == .formation ? FormationScene():nil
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
            if galaxy != nil,let gpu=GalaxyCompute(device:d,library:lib) {galaxyGPU=gpu;galaxy=nil}
        }
        func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
        func draw(in v:MTKView){
            guard v.window != nil else { return }
            guard let input,let pipeline,let queue,let device=v.device,
                  let drawable=v.currentDrawable,let pass=v.currentRenderPassDescriptor,
                  let cmd=queue.makeCommandBuffer() else{return}
            let now=ProcessInfo.processInfo.systemUptime,dt=min(0.05,max(0,now-previous))
            previous=now
            if lastReset != input.reset {
                time=0;lastReset=input.reset
                if input.kind == .galaxy {
                    if galaxyGPU != nil,let lib=device.makeDefaultLibrary() {galaxyGPU=GalaxyCompute(device:device,library:lib)}
                    galaxy=galaxyGPU == nil ? GalaxyScene():nil
                }
                if input.kind == .formation {formation=FormationScene()}
            }
            var detail=""
            var particles:[SceneParticle]=[]
            switch input.kind {
            case .bang:
                if input.paused {time=input.time} else {time=min(8,time+dt*input.speed*0.5)}
                particles=bang?.particles(at:time) ?? []
            case .milkyWay:
                if !input.paused {time += dt*input.speed*12}
                particles=milkyWay?.particles(at:time) ?? []
            case .galaxy:
                if let gpu=galaxyGPU {
                    if !input.paused {gpu.advance(dt*input.speed*11,command:cmd)}
                    time=gpu.scene.time
                    particles=gpu.coreParticles()
                    detail="Metal Compute · \(gpu.count) звёзд · \(Int(time*0.9)) млн лет · \(gpu.scene.merged ? "ядра слились":"сближение")"
                } else {
                    if !input.paused {galaxy?.advance(dt*input.speed*11)}
                    time=galaxy?.time ?? 0
                    particles=galaxy?.particles() ?? []
                    detail="CPU · \(galaxy?.stars.count ?? 0) звёзд · \(Int(time*0.9)) млн лет"
                }
            case .formation:
                let wc=1-smoothScene((time-130)/40)
                if !input.paused {formation?.advance(dt*input.speed*(4.5+3.5*wc))}
                time=formation?.time ?? 0
                particles=formation?.particles() ?? []
                let years=time<150 ? 0.5*time/150:0.5+(time-150)*0.2
                let mass=formation?.stellarMass ?? 0
                detail=String(format:"%.2f млн лет · %.3f M☉ · %d планетезималей",years,mass,formation?.embryos.count ?? 0)
            }
            if now-lastUI>0.15 && !input.paused {
                lastUI=now;let t=time,d=detail
                DispatchQueue.main.async {input.time=t;input.detail=d}
            }
            guard !particles.isEmpty else{return}
            let buffer=particles.withUnsafeBytes { bytes -> MTLBuffer? in
                guard let ptr=bytes.baseAddress else{return nil}
                return device.makeBuffer(bytes:ptr,length:bytes.count,options:.storageModeShared)
            }
            guard let buffer,let enc=cmd.makeRenderCommandEncoder(descriptor:pass) else{return}
            let y=Float(input.yaw),p=Float(input.pitch),d=Float(input.kind.distance/input.zoom)
            let eye=d*SIMD3<Float>(cos(p)*sin(y),sin(p),cos(p)*cos(y))
            let forward=simd_normalize(-eye),right=simd_normalize(SIMD3<Float>(-forward.z,0,forward.x)),up=simd_cross(right,forward)
            let w=Float(drawable.texture.width),h=Float(drawable.texture.height)
            var camera=Camera(eye:SIMD4(eye,0),right:SIMD4(right,0),up:SIMD4(up,0),forward:SIMD4(forward,0),viewport:SIMD4(w,h,h/(2*tan(Float(0.4))),0))
            enc.setRenderPipelineState(pipeline)
            enc.setVertexBytes(&camera,length:MemoryLayout<Camera>.stride,index:1)
            if let gpu=galaxyGPU,input.kind == .galaxy {
                enc.setVertexBuffer(gpu.particles,offset:0,index:0)
                enc.drawPrimitives(type:.point,vertexStart:0,vertexCount:gpu.count)
            }
            enc.setVertexBuffer(buffer,offset:0,index:0)
            enc.drawPrimitives(type:.point,vertexStart:0,vertexCount:particles.count)
            enc.endEncoding();cmd.present(drawable);cmd.commit()
        }
    }
}
