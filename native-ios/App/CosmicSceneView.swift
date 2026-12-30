import SwiftUI
import MetalKit
import simd

enum CosmicKind: Hashable {
    case bang,milkyWay,galaxy,formation
    var title:String {
        switch self {
        case .bang:return "Большой взрыв"
        case .milkyWay:return "Млечный Путь"
        case .galaxy:return "Столкновение галактик"
        case .formation:return "Рождение Солнечной системы"
        }
    }
    var distance:Double {
        switch self {case .bang:return 5.2;case .milkyWay:return 40;case .galaxy:return 45;case .formation:return 46}
    }
    var defaultPitch: Double {
        switch self {case .bang:return 0.26;case .milkyWay:return 1.08;case .galaxy:return 0.54;case .formation:return 0.65}
    }
    var defaultYaw: Double {
        switch self {case .bang:return 0.62;case .milkyWay:return 0.72;case .galaxy:return 0.30;case .formation:return 0.70}
    }
    var exposure: Float {
        switch self {case .bang:return 1.1;case .milkyWay:return 1.2;case .galaxy:return 1.1;case .formation:return 1}
    }
    /// Fixed background star field strength (the early universe and the dark ages stay black).
    var starAmount: Float {
        switch self {case .bang:return 0;case .milkyWay:return 0.42;case .galaxy:return 0.85;case .formation:return 0.5}
    }
    var bloom: Float {
        switch self {case .bang:return 0.9;case .milkyWay:return 0.36;case .galaxy:return 0.7;case .formation:return 0.9}
    }
}
struct CosmicSceneView: View {
    @Environment(\.scenePhase) private var phase
    @State private var visible=false
    let kind:CosmicKind
    @Binding var showInfo:Bool
    @State private var time=0.0
    @State private var detail=""
    @State private var paused=false
    @State private var speed=1.0
    @State private var reset=0
    @State private var scrub=0
    @State private var yaw:Double
    @State private var pitch:Double
    @State private var zoom=1.0
    @State private var markGalacticCenter=false
    @AppStorage("graphics.fps") private var graphicsFPS=30
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDimFlashingLights) private var dimFlashingLights

    init(kind:CosmicKind, showInfo:Binding<Bool>) {
        self.kind=kind
        self._showInfo=showInfo
        self._yaw=State(initialValue:kind.defaultYaw)
        self._pitch=State(initialValue:kind.defaultPitch)
    }

    var body:some View {
        ZStack {
                CosmicMetalView(kind:kind,time:$time,detail:$detail,paused:paused || !visible || phase != .active,speed:speed,reset:reset,scrub:scrub,
                                yaw:yaw,pitch:pitch,zoom:zoom,fps:graphicsFPS,
                                allowBangIntro:!reduceMotion && !dimFlashingLights)
                    .id(kind)
                MapGestureSurface(pan:{d in
                    yaw -= Double(d.width)*0.006
                    pitch=min(1.5,max(-1.5,pitch+Double(d.height)*0.006))
                },pinch:{_,_,factor,_ in
                    zoom=max(0.4,min(4,zoom*Double(factor)))
                },tap:{_ in},doubleTap:{_,_ in zoom=min(4,zoom*1.5)})
                if kind == .milkyWay && markGalacticCenter {
                    // This reticle marks the same world-space origin the orbit camera tracks.
                    // At galactic scale the horizon and accretion flow are unresolvable.
                    Image(systemName:"scope")
                        .font(.system(size:18,weight:.medium))
                        .foregroundStyle(.white)
                        .shadow(color:.black,radius:2)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
        }
        .ignoresSafeArea(.container,edges:.all)
        .safeAreaInset(edge:.bottom,spacing:0) {
            SimulationControls(paused:$paused,speed:$speed,maxSpeed:kind == .formation || kind == .galaxy ? 12:4,reset:{
                time=0;detail="";reset+=1;yaw=kind.defaultYaw;pitch=kind.defaultPitch;zoom=1
                if kind == .bang && reduceMotion {
                    time=BangScene.firstScienceEpoch
                    scrub+=1
                }
            }) {
                if kind == .bang {
                    Slider(value:Binding(get:{BangScene.bounded(time)},set:{paused=true;time=$0;scrub+=1}),in:0...BangScene.lastEpoch)
                        .accessibilityLabel(Text("sim.expansionEpoch"))
                    Text(LocalizedStringKey(BangScene.epoch(at:time).title)).font(.caption)
                } else if kind == .milkyWay {
                    HStack {
                        Text("\(time,format:.number.precision(.fractionLength(1))) млн лет").font(.caption.monospacedDigit())
                        Spacer(minLength:8)
                        Button {markGalacticCenter.toggle()} label: {
                            Label("sim.sgrA",systemImage:"scope")
                                .font(.caption)
                                .padding(.horizontal,9)
                                .frame(minHeight:36)
                                .background(markGalacticCenter ? Color.accentColor.opacity(0.22) : Color.clear,in:Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(markGalacticCenter ? .isSelected : [])
                    }
                } else {
                    Text(detail).font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
        }
        .onAppear { visible=true;honorReduceMotion() }
        .onDisappear { visible=false }
        .onChange(of:reduceMotion) { _,_ in honorReduceMotion() }
        .sheet(isPresented:$showInfo){
            NavigationStack {
                List {
                    Section(LocalizedStringKey(kind.title)) {
                        if kind == .bang {
                            let epoch=BangScene.epoch(at:time)
                            Text(LocalizedStringKey(epoch.time)).font(.caption)
                            Text(LocalizedStringKey(epoch.title)).font(.headline)
                            Text(LocalizedStringKey(epoch.description))
                            if time>=BangScene.firstScienceEpoch {
                                Text("Масштабный фактор a = \(BangScene.scale(time),format:.number.precision(.fractionLength(4)))")
                            }
                            Text("sim.expansionDisclosure").font(.footnote).foregroundStyle(.secondary)
                            Text("sim.cmbModelNote").font(.footnote).foregroundStyle(.secondary)
                            Link("sim.earlyUniverseSource",destination:URL(string:"https://science.nasa.gov/mission/webb/early-universe/")!)
                        } else if kind == .milkyWay {
                            Text("Время: \(time,format:.number.precision(.fractionLength(1))) млн лет")
                            Text("Оборотов Солнца: \(MilkyWayScene.omega(8.2)*time/(2*Double.pi),format:.number.precision(.fractionLength(2)))")
                            Text("sim.milkyWayDisclosure")
                            Text("sim.sgrADisclosure").font(.footnote).foregroundStyle(.secondary)
                            Link("sim.milkyWaySource",destination:URL(string:"https://science.nasa.gov/photojournal/our-milky-way-gets-a-makeover-artist-concept/")!)
                            Link("sim.sgrAImage",destination:URL(string:"https://www.eso.org/public/images/eso2208-eht-mwh/")!)
                        } else {
                            Text(detail)
                            if kind == .galaxy {
                                Text("sim.collisionPhysics")
                                Link("sim.collisionSource",destination:URL(string:"https://science.nasa.gov/asset/hubble/antennae-galaxies/")!)
                            } else {
                                Text("sim.formationPhysics")
                                Link("sim.formationSource",destination:URL(string:"https://science.nasa.gov/exoplanets/resources/life-and-death/chapter-2/")!)
                            }
                        }
                    }
                    Text("sim.illustrationDisclosure").font(.caption).foregroundStyle(.secondary)
                }.navigationTitle("О симуляции").toolbar{Button("Готово"){showInfo=false}}
            }.presentationDetents([.medium,.large])
        }
    }

    private func honorReduceMotion() {
        guard reduceMotion else { return }
        paused=true
        if kind == .bang && time<BangScene.firstScienceEpoch {
            time=BangScene.firstScienceEpoch
            scrub+=1
        }
    }
}

struct CosmicMetalView: UIViewRepresentable {
    let kind: CosmicKind
    @Binding var time: Double
    @Binding var detail: String
    let paused:Bool
    let speed:Double
    let reset,scrub:Int
    let yaw,pitch,zoom:Double
    let fps:Int
    let allowBangIntro:Bool

    func makeCoordinator() -> Renderer { Renderer(kind:kind) }

    func makeUIView(context:Context) -> MTKView {
        let v=MTKView(frame:.zero,device:MTLCreateSystemDefaultDevice())
        v.colorPixelFormat = .bgra8Unorm
        v.clearColor=MTLClearColorMake(0,0,0,1)
        v.framebufferOnly=true
        v.autoResizeDrawable=false
        configurePlayback(v)
        context.coordinator.configure(v)
        context.coordinator.input=self
        v.delegate=context.coordinator
        return v
    }

    func updateUIView(_ v:MTKView,context:Context) {
        context.coordinator.input=self
        configurePlayback(v)
        if paused { v.setNeedsDisplay() }
    }

    private func configurePlayback(_ v:MTKView) {
        v.preferredFramesPerSecond=fps>=60 ? 60 : 30
        v.enableSetNeedsDisplay=paused
        v.isPaused=paused
    }

    static func dismantleUIView(_ v:MTKView,coordinator:Renderer){v.isPaused=true;v.delegate=nil}

    @MainActor final class Renderer:NSObject,MTKViewDelegate {
        struct Camera { var eye,right,up,forward,viewport:SIMD4<Float> }
        /// Mirrors CosmicPost in CosmicParticles.metal.
        private struct CosmicPost { var right,up,forward,view,style:SIMD4<Float> }
        private struct BangUniforms {
            var layers,viewport,timeline:SIMD4<Float>
        }
        var input:CosmicMetalView?
        private let bang:BangScene?
        private let milkyWay:MilkyWayScene?
        private var galaxy:GalaxyScene?
        private var galaxyGPU:GalaxyCompute?
        private var formation:FormationScene?
        private var queue:MTLCommandQueue?
        private var library:MTLLibrary?
        private var particlePSO:MTLRenderPipelineState?
        private var displayPSO:MTLRenderPipelineState?
        private var bangBackdropPSO:MTLRenderPipelineState?
        private var playBangIntro=true
        private var radiance:MTLTexture?
        private let flightLimit=DispatchSemaphore(value:3)
        private var dynamicBuffers=[MTLBuffer?](repeating:nil,count:3)
        private var slot=0
        private var previous=ProcessInfo.processInfo.systemUptime
        private var time=0.0,lastUI=0.0,lastReset=0,lastScrub=0
        private var particles:[SceneParticle]=[]
        private var hasFrame=false
        private var lastMilkyEye:Vector?
        private var detail=""
        private var frameProbe=GPUFrameProbe()
        private let quality=AdaptiveMetalQuality()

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
            library=lib
            let particles=MTLRenderPipelineDescriptor()
            particles.label="Cosmic billboards · linear radiance"
            particles.vertexFunction=lib.makeFunction(name:"aphCosmicVertex")
            particles.fragmentFunction=lib.makeFunction(name:"aphCosmicFragment")
            let a=particles.colorAttachments[0]!
            a.pixelFormat = .rgba16Float
            a.isBlendingEnabled=true
            a.sourceRGBBlendFactor = .one
            a.destinationRGBBlendFactor = .one
            a.sourceAlphaBlendFactor = .zero
            a.destinationAlphaBlendFactor = .one
            particlePSO=try? d.makeRenderPipelineState(descriptor:particles)

            let display=MTLRenderPipelineDescriptor()
            display.label="Cosmic HDR tonemap · native pixels"
            display.vertexFunction=lib.makeFunction(name:"aphCosmicDisplayVertex")
            display.fragmentFunction=lib.makeFunction(name:"aphCosmicDisplay")
            display.colorAttachments[0].pixelFormat=v.colorPixelFormat
            displayPSO=try? d.makeRenderPipelineState(descriptor:display)
            if bang != nil {
                let screen=MTLRenderPipelineDescriptor()
                screen.label="Bang full-screen light and CMB"
                screen.vertexFunction=lib.makeFunction(name:"aphBangScreenVertex")
                screen.fragmentFunction=lib.makeFunction(name:"aphBangScreenFragment")
                screen.colorAttachments[0].pixelFormat = .rgba16Float
                bangBackdropPSO=try? d.makeRenderPipelineState(descriptor:screen)
            }
            if galaxy != nil,let gpu=GalaxyCompute(device:d,library:lib) {galaxyGPU=gpu;galaxy=nil}
        }

        func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}

        private func radianceTarget(width:Int,height:Int,device:MTLDevice)->MTLTexture? {
            if let radiance,radiance.width==width,radiance.height==height {return radiance}
            let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:width,height:height,mipmapped:false)
            desc.usage=[.renderTarget,.shaderRead]
            desc.storageMode = .private
            radiance=device.makeTexture(descriptor:desc)
            radiance?.label="Cosmic radiance at drawable resolution"
            return radiance
        }

        private func uploadParticles(device:MTLDevice)->MTLBuffer? {
            particles.withUnsafeBytes { bytes in
                guard let base=bytes.baseAddress,bytes.count>0 else{return nil}
                if (dynamicBuffers[slot]?.length ?? 0)<bytes.count {
                    let previous=dynamicBuffers[slot]?.length ?? 0
                    dynamicBuffers[slot]=device.makeBuffer(length:max(bytes.count,previous*2),options:.storageModeShared)
                    dynamicBuffers[slot]?.label="Cosmic reusable dynamic particle buffer"
                }
                guard let buffer=dynamicBuffers[slot] else{return nil}
                buffer.contents().copyMemory(from:base,byteCount:bytes.count)
                return buffer
            }
        }

        private func seekOrAdvance(_ input:CosmicMetalView,eye:Vector,dt:Double,device:MTLDevice,command:MTLCommandBuffer) {
            if lastReset != input.reset {
                time=input.kind == .bang && input.paused && !input.allowBangIntro ? input.time:0
                lastReset=input.reset;lastScrub=input.scrub
                playBangIntro=true
                hasFrame=false;detail=""
                if input.kind == .galaxy {
                    if galaxyGPU != nil,let library {galaxyGPU=GalaxyCompute(device:device,library:library)}
                    galaxy=galaxyGPU == nil ? GalaxyScene():nil
                }
                if input.kind == .formation {formation=FormationScene()}
            }
            let didScrub=lastScrub != input.scrub
            if didScrub {lastScrub=input.scrub}
            let milkyEye:Vector? = input.kind == .milkyWay ? eye : nil
            let milkyViewChanged = milkyEye != nil && milkyEye != lastMilkyEye
            guard !hasFrame || !input.paused || didScrub || milkyViewChanged else{return}
            switch input.kind {
            case .bang:
                if didScrub {
                    time=input.time
                    playBangIntro=false
                } else if !input.paused {
                    // The short opening cannot become a strobe at 4× playback.
                    let rate = time<BangScene.firstScienceEpoch ? 0.52:input.speed*0.5
                    time=BangScene.bounded(time+dt*rate)
                }
                particles=bang?.particles(at:time) ?? []
            case .milkyWay:
                if !input.paused {time += dt*input.speed*12}
                particles=milkyWay?.particles(at:time,eye:milkyEye) ?? []
                lastMilkyEye=milkyEye
            case .galaxy:
                if let gpu=galaxyGPU {
                    if !input.paused && dt>0 {gpu.advance(dt*input.speed*11,command:command)}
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
            hasFrame=true
        }

        func draw(in v:MTKView){
            guard v.window != nil,
                  let input,let particlePSO,let displayPSO,let queue,let device=v.device else{return}
            let start=ProcessInfo.processInfo.systemUptime
            // Do not block a touch or enqueue unbounded work when the GPU is saturated.
            guard flightLimit.wait(timeout:.now()) == .success else{return}
            var submitted=false
            defer {if !submitted {flightLimit.signal()}}
            let adaptive = !input.paused
            guard let renderScale=quality.prepare(v,adaptive:adaptive),
                  let drawable=v.currentDrawable,let displayPass=v.currentRenderPassDescriptor,
                  let cmd=queue.makeCommandBuffer() else{return}
            let w=drawable.texture.width,h=drawable.texture.height
            guard w>0,h>0,let target=radianceTarget(width:w,height:h,device:device) else{return}
            let dt=min(0.05,max(0,start-previous))
            previous=start
            let orbitEye=CosmicProjection.orbitEye(distance:input.kind.distance/input.zoom,yaw:input.yaw,pitch:input.pitch)
            seekOrAdvance(input,eye:orbitEye,dt:dt,device:device,command:cmd)
            if start-lastUI>0.15 && !input.paused {
                lastUI=start;let t=time,d=detail
                DispatchQueue.main.async {input.time=t;input.detail=d}
            }

            let pass=MTLRenderPassDescriptor()
            let color=pass.colorAttachments[0]!
            color.texture=target;color.loadAction = .clear;color.storeAction = .store
            color.clearColor=MTLClearColorMake(0,0,0,0)
            guard let enc=cmd.makeRenderCommandEncoder(descriptor:pass) else{return}
            let y=Float(input.yaw),p=Float(input.pitch)
            let eye=SIMD3<Float>(Float(orbitEye.x),Float(orbitEye.y),Float(orbitEye.z))
            let forward=simd_normalize(-eye),right=simd_normalize(SIMD3<Float>(-forward.z,0,forward.x))
            let up=simd_cross(right,forward)
            let focal=Float(CosmicProjection.focalLength(width:w,height:h))
            var camera=Camera(eye:SIMD4(eye,0),right:SIMD4(right,0),up:SIMD4(up,0),
                              forward:SIMD4(forward,0),viewport:SIMD4(Float(w),Float(h),focal,0))
            if input.kind == .bang,let bangBackdropPSO {
                let light=BangScene.backdrop(at:time,allowFlash:input.allowBangIntro && playBangIntro)
                if light.flash>0 || light.plasma>0 || light.microwave>0 {
                    let layers=SIMD4(Float(light.flash),Float(light.radius),Float(light.plasma),Float(light.microwave))
                    var screen=BangUniforms(layers:layers,viewport:SIMD4(Float(w),Float(h),y,p),
                                            timeline:SIMD4(Float(time),0,0,0))
                    enc.setRenderPipelineState(bangBackdropPSO)
                    enc.setFragmentBytes(&screen,length:MemoryLayout<BangUniforms>.stride,index:0)
                    enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
                }
            }
            enc.setRenderPipelineState(particlePSO)
            enc.setVertexBytes(&camera,length:MemoryLayout<Camera>.stride,index:1)
            if let gpu=galaxyGPU,input.kind == .galaxy,gpu.count>0 {
                enc.setVertexBuffer(gpu.particles,offset:0,index:0)
                enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:gpu.count)
            }
            if let buffer=uploadParticles(device:device) {
                enc.setVertexBuffer(buffer,offset:0,index:0)
                enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:particles.count)
            }
            enc.endEncoding()
            guard let display=cmd.makeRenderCommandEncoder(descriptor:displayPass) else{return}
            let kind=input.kind
            var post=CosmicPost(right:SIMD4(right,0),up:SIMD4(up,0),forward:SIMD4(forward,0),
                                view:SIMD4(Float(w),Float(h),focal,kind.exposure),
                                style:SIMD4(kind.starAmount,kind.bloom,0,0))
            display.setRenderPipelineState(displayPSO)
            display.setFragmentTexture(target,index:0)
            display.setFragmentBytes(&post,length:MemoryLayout<CosmicPost>.stride,index:0)
            display.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            display.endEncoding()
            let semaphore=flightLimit
            cmd.addCompletedHandler { _ in semaphore.signal() }
            quality.track(cmd,scale:renderScale,fps:v.preferredFramesPerSecond,adaptive:adaptive)
            frameProbe.sample(cmd,tag:"cosmic",start:start)
            cmd.present(drawable)
            slot=(slot+1)%dynamicBuffers.count
            submitted=true
            cmd.commit()
        }
    }
}
