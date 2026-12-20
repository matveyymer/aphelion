import SwiftUI

/// Shared Aphelion surface meshes/materials plus the card-only gas shaders.
struct AccretionPairView: View {
    let model: SolarModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(FirstLaunchPreferences.frameRateKey) private var configuredFPS=30
    @GestureState private var drag:CGSize = .zero
    @State private var orbit:CGSize = .zero
    @State private var isVisible=false
    @State private var timeOrigin=Date()
    @State private var pausedElapsed=0.0
    @State private var running=false

    private var animated:Bool {isVisible && scenePhase == .active && !reduceMotion}
    private var fps:Int {configuredFPS>=60 ? 60:30}
    private func elapsed(_ date:Date)->Double {
        pausedElapsed+(running ? max(0,date.timeIntervalSince(timeOrigin)):0)
    }
    private func syncClock() {
        let now=Date()
        pausedElapsed=elapsed(now)
        timeOrigin=now
        running=animated
    }

    var body: some View {
        GeometryReader { view in
            TimelineView(.animation(minimumInterval:1/Double(fps),paused:!animated)) { tick in
                let t=elapsed(tick.date)
                let rendered=scene(size:view.size,seconds:t)
                MapMetalView(frame:rendered,fps:fps,textureLimit:512,hdrEnabled:false,
                             presentationMeter:nil,animate: animated)
                    .allowsHitTesting(false)
            }
        }
        .frame(height:270)
        .background(.black)
        .clipped()
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:12).updating($drag) { value,state,_ in
            state=value.translation
        }.onEnded { value in
            orbit.width += value.translation.width
            orbit.height = max(-75,min(84,orbit.height+value.translation.height))
        })
        .onAppear {isVisible=true;syncClock()}
        .onDisappear {isVisible=false;syncClock()}
        .onChange(of:animated) { _,_ in syncClock() }
        .accessibilityLabel(Text("v3101.diagram"))
    }

    private func scene(size:CGSize,seconds:Double)->MapRenderFrame {
        let scale=max(1,min(size.width/2.48,size.height/1.60))
        let yaw = -1.25+2*Double.pi*seconds/19+0.010*Double(orbit.width+drag.width)
        let tilt = 0.91+0.007*Double(orbit.height+drag.height)
        let basis=V3101AccretionFlow.camera(yaw:yaw,inclination:tilt)
        let p=MapProjection(origin:Vector(0.17,0,0),
                            size:SIMD2(Double(size.width),Double(size.height)),
                            center:SIMD2(Double(size.width/2),Double(size.height/2)),
                            scale:Double(scale),side:false,eventView:basis)
        let pairs:[(String,Vector,Double)] = [
            (V3101Binary.primary,V3101AccretionFlow.primary,V3101AccretionFlow.primaryRadius),
            (V3101Binary.donor,V3101AccretionFlow.donor,V3101AccretionFlow.donorRadius)]
        let stars=pairs.compactMap { id,position,radius -> MapSurface? in
            guard let body=model.body(id) else{return nil}
            var input=model.surface(for:body)
            input.axis=Vector(0,0,1)
            input.primeMeridian=Vector(1,0,0)
            input.light=id==V3101Binary.donor ? Vector(-1,0,0):Vector(1,0,0)
            input.lighting=SurfaceGeometry.Lighting()
            let point=p.point(position)
            return .init(id:id,point:.init(x:point.x,y:point.y),radius:CGFloat(radius*Double(scale)),
                         depth:p.depth(position),input:input,color:BodyColor.rgb(body.color) ?? SIMD3(repeating:0.68))
        }
        return MapRenderFrame(projection:p,orbits:[],belts:[],surfaces:stars.sorted{$0.depth<$1.depth},
                              markers:[],captions:[],accretion:AccretionCardFrame(seconds:seconds))
    }
}
