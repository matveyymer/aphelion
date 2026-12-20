import ARKit
import AVFoundation
import CoreLocation
import SceneKit
import SwiftUI
import UIKit
import simd

@MainActor private final class SkyARSession: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    enum Status: Equatable { case starting, unsupported, cameraDenied, locationDenied, cameraReady }
    @Published private(set) var status: Status = .starting
    @Published private(set) var observer: CLLocation?
    private let location = CLLocationManager()
    weak var view: ARSCNView?
    private var cameraWanted = true
    private var enabled = false
    private var running = false

    override init() {
        super.init()
        location.delegate=self
        location.desiredAccuracy=kCLLocationAccuracyKilometer
    }

    func start(cameraWanted: Bool) async {
        guard !Task.isCancelled else {return}
        // A permission request can outlive a switch from the direction list.
        // Ignore location callbacks until the new mode has been authorized.
        stop()
        self.cameraWanted=cameraWanted
        if !cameraWanted {
            enabled=true
            updateAuthorization()
            return
        }
        guard AROrientationTrackingConfiguration.isSupported else {status = .unsupported;return}
        let cameraAllowed: Bool
        switch AVCaptureDevice.authorizationStatus(for:.video) {
        case .authorized: cameraAllowed=true
        case .notDetermined: cameraAllowed=await AVCaptureDevice.requestAccess(for:.video)
        default: cameraAllowed=false
        }
        guard !Task.isCancelled,self.cameraWanted else {return}
        guard cameraAllowed else {status = .cameraDenied;return}
        enabled=true
        updateAuthorization()
    }

    private func updateAuthorization() {
        guard enabled else {return}
        switch location.authorizationStatus {
        case .authorizedAlways,.authorizedWhenInUse:
            location.startUpdatingLocation()
            status = .cameraReady
            runIfReady()
        case .notDetermined:
            location.requestWhenInUseAuthorization()
        default:
            status = .locationDenied
            location.stopUpdatingLocation()
            observer=nil
            pause()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {updateAuthorization()}
    func locationManager(_ manager: CLLocationManager,didUpdateLocations values: [CLLocation]) {
        guard enabled,status == .cameraReady,let fix=values.last,fix.horizontalAccuracy>=0 else {return}
        observer=fix
    }
    func locationManager(_ manager: CLLocationManager,didFailWithError error: Error) {
        if (error as? CLError)?.code == .denied {updateAuthorization()}
    }

    func attach(_ view: ARSCNView) {
        if self.view !== view {pause();self.view=view}
        runIfReady()
    }
    func runIfReady() {
        guard cameraWanted,enabled,status == .cameraReady,!running,let view,
              AVCaptureDevice.authorizationStatus(for:.video) == .authorized else {return}
        let configuration: ARConfiguration
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            let world=ARWorldTrackingConfiguration()
            world.frameSemantics.insert(.smoothedSceneDepth)
            configuration=world
        } else {
            configuration=AROrientationTrackingConfiguration()
        }
        configuration.worldAlignment = .gravityAndHeading
        configuration.isLightEstimationEnabled=false
        view.session.run(configuration,options:[.resetTracking,.removeExistingAnchors])
        running=true
    }
    func pause() {
        view?.session.pause()
        running=false
    }
    func stop() {
        enabled=false
        cameraWanted=false
        status = .starting
        location.stopUpdatingLocation()
        observer=nil
        pause()
    }
}

@MainActor private struct SkyARCameraFeed: UIViewRepresentable {
    let session: SkyARSession
    func makeUIView(context: Context) -> ARSCNView {
        let view=ARSCNView(frame:.zero,options:nil)
        view.scene=SCNScene()
        view.isUserInteractionEnabled=false
        session.attach(view)
        return view
    }
    func updateUIView(_ view: ARSCNView,context: Context) {}
    static func dismantleUIView(_ view: ARSCNView,coordinator: ()) {view.session.pause()}
}

@MainActor struct SkyARTab: View {
    @ObservedObject var model: SolarModel
    @State private var directionOnly=false
    @State private var showControls=false
    @AppStorage(SkyARAppearance.nightKey) private var nightInterface=false

    var body: some View {
        NavigationStack {
            SkyARView(model:model,directionOnly:$directionOnly,showARControls:$showControls)
                .navigationTitle("skyAR.title")
                .navigationBarTitleDisplayMode(.inline)
                .modifier(AphelionSceneChrome())
                .toolbar {
                    if nightInterface {
                        ToolbarItem(placement:.principal) {
                            Text("skyAR.title").font(.headline).foregroundStyle(SkyARAppearance.red)
                        }
                    }
                    ToolbarItem(placement:.topBarTrailing) {
                        Button("skyAR.controls",systemImage:"slider.horizontal.3") {showControls=true}
                            .labelStyle(.iconOnly)
                    }
                }
                .tint(nightInterface ? SkyARAppearance.red : .accentColor)
        }
    }
}

@MainActor private struct SkyARView: View {
    @ObservedObject var model: SolarModel
    @StateObject private var camera=SkyARSession()
    @StateObject private var classifier=SkyCameraMask()
    @Binding var directionOnly:Bool
    @Binding var showARControls:Bool
    @AppStorage(SkyARAppearance.dimmingKey) private var cameraDimming=0.0
    @AppStorage(SkyARAppearance.nightKey) private var nightInterface=false
    @AppStorage(SkyARFrame.magnitudePreferenceKey) private var magnitudeLimit=SkyARFrame.defaultMagnitudeLimit
    @AppStorage(SkyARAppearance.zoomKey) private var cameraZoom=1.0
    @AppStorage(SkyARAppearance.compassKey) private var showCompass=true
    @AppStorage(SkyARAppearance.markerKey) private var markerOutline=1.0
    @AppStorage(SkyARAppearance.labelSizeKey) private var labelScale=1.0
    @AppStorage(SkyARAppearance.labelBackgroundKey) private var labelBackground=SkyARAppearance.defaultLabelBackground
    @AppStorage(SkyARAppearance.labelOutlineKey) private var labelOutline=0.0
    private var zoom:SkyARZoom {SkyARZoom(cameraZoom)}
    private var labelFont:UIFont {
        let base=UIFont.preferredFont(forTextStyle:.caption1)
        return .systemFont(ofSize:min(28,base.pointSize*CGFloat(SkyARAppearance.safeLabelScale(labelScale))),weight:.semibold)
    }
    private var ink:Color {nightInterface ? SkyARAppearance.red : .white}
    private var mutedInk:Color {nightInterface ? SkyARAppearance.mutedRed : .secondary}
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @State private var sky: (day: Double, positions: [String:Vector])?
    @State private var details: Catalog.Body?
    @State private var focus:Target?
    @State private var alignTarget:Target?
    @State private var alignment:SkyARAlignment?
    @State private var alignmentFailed=false
    @State private var calculationFailed=false

    struct Target {
        let body:Catalog.Body
        let title:String
        let surface:MapSurface
    }
    private struct SkyLabelTarget {
        let body:Catalog.Body
        let title:String
        let point:CGPoint
    }
    private struct Presentation {
        var targets:[SkyLabelTarget]=[]
        var message:LocalizedStringKey?=nil
        var heading:Double?=nil
        var expectedRay:Vector?=nil
        var screenToCamera:simd_float4x4?=nil
        var cameraToWorld:simd_float4x4?=nil
        var mask:SkyVisibility?=nil
    }

    var body: some View {
        GeometryReader { chrome in
            let showZoom=camera.status == .cameraReady && !directionOnly && focus == nil && alignTarget == nil
            let lowerMargin=max(130,chrome.safeAreaInsets.bottom+(showZoom ? 70:18))
            // Only the camera scene extends under the system bars. The menu
            // uses the tab's safe area, independently of full-screen projection.
            ZStack(alignment:.bottomTrailing) {
                cameraScene(lowerMargin:lowerMargin)
                    .environment(\.colorScheme,.dark)
                    .ignoresSafeArea(.container,edges:.all)
                if showZoom {
                    zoomMenu
                        .padding(.trailing,16)
                        .padding(.bottom,12)
                }
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        .sheet(item:$details) { body in BodyDetails(object:body,model:model) }
        .sheet(isPresented:$showARControls) {
            SkyARControls(directionOnly:$directionOnly,cameraZoom:$cameraZoom,cameraDimming:$cameraDimming,
                          nightInterface:$nightInterface,showCompass:$showCompass,magnitudeLimit:$magnitudeLimit,
                          markerOutline:$markerOutline,labelScale:$labelScale,labelBackground:$labelBackground,
                          labelOutline:$labelOutline)
                .presentationDetents([.large])
        }
        .onChange(of:directionOnly) { _,_ in
            classifier.reset()
            alignment=nil
            alignTarget=nil
            alignmentFailed=false
            focus=nil
        }
        // Remain stable while an iOS permission sheet makes the scene
        // inactive. Recheck permissions after returning from the background.
        .task(id:phase == .background ? nil:directionOnly) {
            guard phase != .background else {return}
            await camera.start(cameraWanted:!directionOnly)
        }
        .task(id:camera.status == .cameraReady) {
            guard camera.status == .cameraReady else {return}
            while !Task.isCancelled {
                let utc=Date()
                guard let build=SolarModel.builder(day:AstronomicalTime.tdbDays(utc)) else {
                    calculationFailed=true;return
                }
                do {
                    let current=try await Task.detached(priority:.utility,operation:build).value
                    guard !Task.isCancelled else {return}
                    sky=(current.day,current.positions)
                    calculationFailed=false
                } catch {
                    calculationFailed=sky == nil
                }
                do {try await Task.sleep(for:.seconds(60))} catch {return}
            }
        }
        .onChange(of:phase) { _,state in
            if state == .active {camera.runIfReady()}
            if state == .background {
                camera.stop()
                classifier.reset()
                alignment=nil
                alignTarget=nil
                sky=nil
            }
        }
        .onDisappear {camera.stop()}
    }

    private func cameraScene(lowerMargin:CGFloat)->some View {
        GeometryReader { proxy in
            ZStack {
                Color.black
                if !directionOnly {
                    SkyARCameraFeed(session:camera)
                        .scaleEffect(CGFloat(zoom.factor))
                        .allowsHitTesting(false)
                    Color.black.opacity(SkyARAppearance.clampedDimming(cameraDimming))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
                if camera.status == .cameraReady {
                    if directionOnly {
                        TimelineView(.periodic(from:.now,by:15)) { timeline in
                            directions(utc:timeline.date,size:proxy.size)
                        }
                        .opacity(focus == nil ? 1:0)
                        .allowsHitTesting(focus == nil)
                    } else {
                        TimelineView(.animation(minimumInterval:1.0/30,paused:phase != .active || focus != nil)) { timeline in
                            let skyFrame=render(size:proxy.size,utc:timeline.date)
                            skyOverlay(skyFrame,size:proxy.size,lowerMargin:lowerMargin)
                                .opacity(focus == nil ? 1:0)
                                .allowsHitTesting(focus == nil)
                        }
                    }
                    if let focus {
                        SkyARFocusPane(target:focus,size:proxy.size,canAlign:!directionOnly,nightInterface:nightInterface,onBack:{self.focus=nil},
                                       onDetails:{details=focus.body},onAlign:{
                            alignTarget=focus
                            alignmentFailed=false
                            self.focus=nil
                        })
                        .id(focus.body.id)
                        .zIndex(2)
                    }
                } else {
                    permissionMessage
                }
            }.clipped()
        }
    }

    private var zoomMenu:some View {
        Menu {
            ForEach(SkyARZoom.presets,id:\.self) { factor in
                Button {
                    cameraZoom=factor
                    NativeHaptics.selection()
                } label: {
                    Label(zoomTitle(factor),systemImage:zoom.factor == factor ? "checkmark" : "magnifyingglass")
                }
            }
        } label: {
            Label(zoomTitle(zoom.factor),systemImage:"magnifyingglass")
                .font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(nightInterface ? SkyARAppearance.red : .primary)
                .padding(.horizontal,13)
                .frame(minHeight:44)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .modifier(SkyARZoomGlass())
        .accessibilityLabel(Text("skyAR.cameraZoom"))
        .accessibilityValue(Text(verbatim:zoomTitle(zoom.factor)))
    }

    private func zoomTitle(_ factor:Double)->String {
        factor.formatted(.number.precision(.fractionLength(0...1))) + "×"
    }

    @ViewBuilder private var permissionMessage: some View {
        switch camera.status {
        case .starting: ProgressView("skyAR.starting")
        case .unsupported: Text("skyAR.unsupported")
        case .cameraDenied,.locationDenied:
            VStack(spacing:12) {
                Text(camera.status == .cameraDenied ? LocalizedStringKey("skyAR.cameraDenied") : "skyAR.locationDenied")
                Button("skyAR.settings") {
                    if let url=URL(string:UIApplication.openSettingsURLString) {openURL(url)}
                }.buttonStyle(.bordered)
            }.multilineTextAlignment(.center).padding()
        case .cameraReady: EmptyView()
        }
    }

    @ViewBuilder private func skyOverlay(_ sky:Presentation,size:CGSize,lowerMargin:CGFloat)->some View {
        ZStack {
            if alignTarget != nil {
                Color.clear.contentShape(Rectangle()).gesture(SpatialTapGesture().onEnded { tap in
                    align(at:tap.location,in:size,sky:sky)
                })
            } else {
                let spots=labelLayout(targets:sky.targets,size:size,mask:sky.mask,lowerMargin:lowerMargin)
                ForEach(sky.targets.filter { markerOutline>0 && $0.point.y>178 && $0.point.y<size.height-lowerMargin },id:\.body.id) { target in
                    Button {
                        openTarget(target)
                    } label: {
                        SkyARLightGuide(ink:ink,strength:SkyARAppearance.unit(markerOutline))
                            .frame(width:28,height:28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim:target.title))
                    .accessibilityHidden(spots.contains(where:{$0.target.body.id==target.body.id}))
                    .position(target.point)
                }
                ForEach(spots,id:\.target.body.id) { label in
                    if let leader=label.leader {
                        Path { path in
                            path.move(to:leader.start)
                            path.addLine(to:leader.end)
                        }
                        .stroke(ink.opacity(0.53),style:StrokeStyle(lineWidth:1,lineCap:.round))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                    Button {
                        openTarget(label.target)
                    } label: {
                        Text(verbatim:label.target.title)
                            .font(.system(size:labelFont.pointSize,weight:.semibold))
                            .foregroundStyle(ink)
                            .lineLimit(1)
                            .padding(.horizontal,7).padding(.vertical,3)
                            .background(.black.opacity(SkyARAppearance.unit(labelBackground)),in:Capsule())
                            .overlay {
                                Capsule().strokeBorder(ink.opacity(SkyARAppearance.unit(labelOutline)),lineWidth:1)
                            }
                            .frame(width:label.width,height:max(44,labelFont.lineHeight+8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .position(label.point)
                }
            }
            if showCompass,let heading=sky.heading {
                SkyARCompass(heading:heading,nightInterface:nightInterface)
                    .position(x:size.width/2,y:119)
                    .allowsHitTesting(false)
            }
            Text("skyAR.estimated")
                .font(.caption2.weight(.medium))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal,10).padding(.vertical,4)
                .background(.regularMaterial,in:Capsule())
                .frame(maxWidth:max(1,size.width-32))
                .position(x:size.width/2,y:(!showCompass || sky.heading == nil) ? 119:152)
                .allowsHitTesting(false)
            if let alignTarget {
                VStack(spacing:7) {
                    Text(alignmentFailed ? String(localized:"skyAR.alignFailed") :
                         String(format:String(localized:"skyAR.alignInstruction"),alignTarget.title))
                        .font(.footnote.weight(.semibold)).foregroundStyle(ink).multilineTextAlignment(.center)
                    Button("skyAR.cancelAlign") {self.alignTarget=nil;alignmentFailed=false}
                        .font(.footnote).tint(nightInterface ? SkyARAppearance.red : .accentColor)
                }
                .padding(10).background(.regularMaterial,in:RoundedRectangle(cornerRadius:16))
                .frame(maxWidth:min(size.width-20,340))
                .position(x:size.width/2,y:size.height-158)
            } else if let message=sky.message {
                Text(message).font(.footnote.weight(.medium)).foregroundStyle(ink)
                    .padding(8).background(.regularMaterial,in:Capsule())
                    .allowsHitTesting(false)
            }
        }
    }

    private struct LabelSpot {
        let target:SkyLabelTarget
        let point:CGPoint
        let width:CGFloat
        let leader:(start:CGPoint,end:CGPoint)?
    }

    private func labelLayout(targets:[SkyLabelTarget],size:CGSize,mask:SkyVisibility?,lowerMargin:CGFloat)->[LabelSpot] {
        guard let mask,size.width>70,size.height>320 else {return []}
        var occupied:[CGRect]=[]
        var spots:[LabelSpot]=[]
        let font=labelFont
        let halfHeight=max(10,font.lineHeight/2+4)
        let halfTapHeight=max(22,halfHeight)
        let zoom=self.zoom
        for target in targets {
            let width=min(174,max(44,ceil((target.title as NSString).size(withAttributes:[.font:font]).width)+18))
            let p=target.point
            let gap:CGFloat=19
            let offset=halfHeight+gap
            let clampedX=min(max(p.x,width/2+8),size.width-width/2-8)
            let candidates=[CGPoint(x:p.x+width/2+gap,y:p.y),CGPoint(x:p.x-width/2-gap,y:p.y),
                            CGPoint(x:clampedX,y:p.y+offset),CGPoint(x:clampedX,y:p.y-offset)]
            for c in candidates {
                let tap=CGRect(x:c.x-width/2,y:c.y-halfTapHeight,width:width,height:2*halfTapHeight)
                let text=CGRect(x:c.x-width/2,y:c.y-halfHeight,width:width,height:halfHeight*2)
                guard tap.minX>=8,tap.maxX<=size.width-8,tap.minY>173,tap.maxY<size.height-lowerMargin,
                      mask.allows(x:zoom.source(Double(c.x/size.width)),y:zoom.source(Double(c.y/size.height)),
                                  marginX:Double(width/2/size.width)/zoom.factor,
                                  marginY:Double(halfHeight/size.height)/zoom.factor),
                      !occupied.contains(where:{$0.intersects(tap.insetBy(dx:-2,dy:-2))}),
                      !targets.contains(where:{text.insetBy(dx:-10,dy:-10).contains($0.point)}) else {continue}
                let edge=CGPoint(x:min(max(p.x,text.minX),text.maxX),y:min(max(p.y,text.minY),text.maxY))
                let length=distance(p,edge)
                var leader:(start:CGPoint,end:CGPoint)?
                if length>12 {
                    let dx=(edge.x-p.x)/length,dy=(edge.y-p.y)/length
                    let end=CGPoint(x:edge.x-dx*2,y:edge.y-dy*2)
                    let start=CGPoint(x:p.x+dx*7,y:p.y+dy*7)
                    let clear=(0...4).allSatisfy { sample in
                        let t=CGFloat(sample)/4
                        return mask.allows(x:zoom.source(Double((start.x+(end.x-start.x)*t)/size.width)),
                                           y:zoom.source(Double((start.y+(end.y-start.y)*t)/size.height)))
                    }
                    if clear {leader=(start,end)}
                }
                spots.append(LabelSpot(target:target,point:c,width:width,leader:leader))
                occupied.append(tap)
                break
            }
        }
        return spots
    }

    private func openTarget(_ target:SkyLabelTarget) {
        guard let sky else {return}
        NativeHaptics.selection()
        let body=target.body
        let surface=MapSurface(id:body.id,point:target.point,radius:8,depth:0,
                               input:model.mapSurface(for:body,day:sky.day,positions:sky.positions,detail:true),
                               color:BodyColor.rgb(body.color) ?? SIMD3<Float>(repeating:0.7))
        focus=Target(body:body,title:target.title,surface:surface)
    }

    private func align(at point:CGPoint,in size:CGSize,sky:Presentation) {
        guard size.width>0,size.height>0,let expected=sky.expectedRay,
              let inverse=sky.screenToCamera,let pose=sky.cameraToWorld else{alignmentFailed=true;return}
        let u=zoom.source(Double(point.x/size.width)),v=zoom.source(Double(point.y/size.height))
        guard sky.mask?.allows(x:u,y:v) == true else {alignmentFailed=true;return}
        let ndc=SIMD4(Float(u*2-1),Float(1-v*2),Float(0.5),Float(1))
        let p=inverse*ndc
        guard abs(p.w)>1e-7 else {alignmentFailed=true;return}
        let world=pose*SIMD4(p.x/p.w,p.y/p.w,p.z/p.w,0)
        guard let correction=SkyARAlignment(expected:expected,observed:Vector(Double(world.x),Double(world.y),Double(world.z)))
        else {alignmentFailed=true;return}
        alignment=correction
        alignTarget=nil;alignmentFailed=false
        NativeHaptics.selection()
    }

    private func distance(_ a:CGPoint,_ b:CGPoint)->CGFloat {hypot(a.x-b.x,a.y-b.y)}

    private func render(size: CGSize,utc: Date) -> Presentation {
        func empty(_ message:LocalizedStringKey)->Presentation {Presentation(message:message)}
        guard let observer=camera.observer else {return empty("skyAR.waitingLocation")}
        guard let sky,let earth=sky.positions["earth"] else {
            return empty(calculationFailed ? "skyAR.ephemerisFailed" : "skyAR.calculating")
        }
        guard let view=camera.view, let frame=view.session.currentFrame,size.width>0,size.height>0 else {
            return empty("skyAR.waitingCamera")
        }
        let trackingMessage: LocalizedStringKey?
        switch frame.camera.trackingState {
        case .normal: trackingMessage=nil
        case .limited(.insufficientFeatures): trackingMessage="skyAR.trackingLimited"
        default: return empty("skyAR.waitingCamera")
        }
        let location=observer.coordinate
        let horizontal=SkyARFrame(latitude:location.latitude,longitude:location.longitude,
                                  altitudeMeters:observer.verticalAccuracy>=0 ? observer.altitude:0,utc:utc)
        let observedOrientation=view.window?.windowScene?.interfaceOrientation ?? .unknown
        let orientation=observedOrientation == .unknown ? .portrait : observedOrientation
        let pose=simd_inverse(frame.camera.viewMatrix(for:orientation))
        let mask=classifier.refresh(frame,size:size,orientation:orientation)
        let imageTransform=frame.displayTransform(for:orientation,viewportSize:size).inverted()
        func world(_ v: SIMD4<Float>)->Vector {Vector(Double(v.x),Double(v.y),Double(v.z))}
        let t=pose.columns.3
        let eye=SIMD3(t.x,t.y,t.z)
        let back=world(pose.columns.2)
        let sunHeight=sky.positions["sun"].flatMap {horizontal.direction(to:$0,fromEarth:earth)}?.y ?? 0
        let night=sunHeight < -0.104528 // Sun below civil twilight.
        let ordered=SkyARFrame.targetIDs(night:night,magnitudeLimit:magnitudeLimit)
        let language=locale.language.languageCode?.identifier ?? "ru"
        let bundle=Bundle.main.path(forResource:language,ofType:"lproj").flatMap(Bundle.init(path:)) ?? .main
        var targets:[SkyLabelTarget]=[]
        var points:[CGPoint]=[]
        let zoom=self.zoom
        for id in ordered {
            guard targets.count<10,let body=model.body(id),let position=sky.positions[id],
                  let expected=horizontal.direction(to:position,fromEarth:earth),expected.y>0 else {continue}
            let d=alignment?.apply(expected) ?? expected
            guard dot(d,back)<0 else{continue}
            let ray=SIMD3(Float(d.x),Float(d.y),Float(d.z))
            let sourcePoint=frame.camera.projectPoint(eye+100*ray,orientation:orientation,viewportSize:size)
            let point=CGPoint(x:zoom.display(Double(sourcePoint.x/size.width))*Double(size.width),
                              y:zoom.display(Double(sourcePoint.y/size.height))*Double(size.height))
            guard point.x.isFinite,point.y.isFinite,point.x>=0,point.y>=0,
                  point.x<=size.width,point.y<=size.height,
                  !points.contains(where:{distance($0,point)<19}) else {continue}
            let u=sourcePoint.x/size.width,v=sourcePoint.y/size.height
            guard mask?.allows(x:Double(u),y:Double(v),marginX:Double(8/size.width)/zoom.factor,
                               marginY:Double(8/size.height)/zoom.factor) == true,
                  !Self.blockedByNearDepth(frame, imagePoint:CGPoint(x:u,y:v).applying(imageTransform))
            else {continue}
            points.append(point)
            targets.append(SkyLabelTarget(body:body,
                title:bundle.localizedString(forKey:body.name,value:body.name,table:nil),point:point))
        }
        let actualForward=alignment?.inverse(-back) ?? -back
        let hasHeading=hypot(actualForward.x,actualForward.z)>0.15
        var heading=atan2(actualForward.x,-actualForward.z)*180/Double.pi
        if heading<0 {heading+=360}
        let alignmentRay=alignTarget.flatMap{sky.positions[$0.body.id]}.flatMap{horizontal.direction(to:$0,fromEarth:earth)}
        let rayMatrix=alignTarget == nil ? nil : simd_inverse(frame.camera.projectionMatrix(for:orientation,
                                                                                            viewportSize:size,
                                                                                            zNear:0.01,zFar:500))
        return Presentation(targets:targets,message:targets.isEmpty
                                ? (mask?.hasSky == true ? "skyAR.noVisibleTargets" : "skyAR.noClearSky") : trackingMessage,
                            heading:hasHeading ? heading:nil,
                            expectedRay:alignmentRay,screenToCamera:rayMatrix,cameraToWorld:pose,mask:mask)
    }
    // LiDAR is a veto for measured nearby obstruction, never evidence of sky.
    private static func blockedByNearDepth(_ frame:ARFrame,imagePoint p:CGPoint) -> Bool {
        guard p.x>=0,p.x<1,p.y>=0,p.y<1,
              let data=frame.smoothedSceneDepth,let confidence=data.confidenceMap else {return false}
        let depth=data.depthMap
        let w=CVPixelBufferGetWidth(depth),h=CVPixelBufferGetHeight(depth)
        guard w>=3,h>=3,w==CVPixelBufferGetWidth(confidence),h==CVPixelBufferGetHeight(confidence),
              CVPixelBufferLockBaseAddress(depth,.readOnly)==kCVReturnSuccess else {return false}
        defer {CVPixelBufferUnlockBaseAddress(depth,.readOnly)}
        guard CVPixelBufferLockBaseAddress(confidence,.readOnly)==kCVReturnSuccess else {return false}
        defer {CVPixelBufferUnlockBaseAddress(confidence,.readOnly)}
        guard let d=CVPixelBufferGetBaseAddress(depth),let c=CVPixelBufferGetBaseAddress(confidence) else {return false}
        let x=min(w-2,max(1,Int(p.x*CGFloat(w)))),y=min(h-2,max(1,Int(p.y*CGFloat(h))))
        let ds=CVPixelBufferGetBytesPerRow(depth),cs=CVPixelBufferGetBytesPerRow(confidence)
        var hits=0
        for row in (y-1)...(y+1) {
            let distances=d.advanced(by:row*ds).assumingMemoryBound(to:Float.self)
            let confidenceValues=c.advanced(by:row*cs).assumingMemoryBound(to:UInt8.self)
            for col in (x-1)...(x+1) {
                let meters=distances[col]
                if confidenceValues[col]>=2,meters.isFinite,meters>0.12,meters<4 {hits+=1}
            }
        }
        return hits>=5
    }

    @ViewBuilder private func directions(utc:Date,size:CGSize)->some View {
        if let observer=camera.observer,let sky,let earth=sky.positions["earth"] {
            let location=observer.coordinate
            let horizontal=SkyARFrame(latitude:location.latitude,longitude:location.longitude,
                                      altitudeMeters:observer.verticalAccuracy>=0 ? observer.altitude:0,utc:utc)
            let sunHeight=sky.positions["sun"].flatMap{horizontal.direction(to:$0,fromEarth:earth)}?.y ?? 0
            let ids=SkyARFrame.targetIDs(night:sunHeight < -0.104528,magnitudeLimit:magnitudeLimit)
            let language=locale.language.languageCode?.identifier ?? "ru"
            let bundle=Bundle.main.path(forResource:language,ofType:"lproj").flatMap(Bundle.init(path:)) ?? .main
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    Text("skyAR.directionHint").font(.footnote).foregroundStyle(mutedInk)
                    ForEach(ids,id:\.self) { id in
                        if let body=model.body(id),let position=sky.positions[id],
                           let ray=horizontal.direction(to:position,fromEarth:earth),ray.y>0 {
                            let azimuth=(atan2(ray.x,-ray.z)*180/Double.pi+360).truncatingRemainder(dividingBy:360)
                            let altitude=asin(min(1,max(-1,ray.y)))*180/Double.pi
                            let name=bundle.localizedString(forKey:body.name,value:body.name,table:nil)
                            Button {
                                let surface=MapSurface(id:id,point:CGPoint(x:size.width/2,y:size.height*0.47),
                                                       radius:13,depth:0,
                                                       input:model.mapSurface(for:body,day:sky.day,positions:sky.positions,detail:true),
                                                       color:BodyColor.rgb(body.color) ?? SIMD3<Float>(repeating:0.7))
                                focus=Target(body:body,title:name,surface:surface)
                            } label: {
                                HStack {
                                    Text(verbatim:name).foregroundStyle(ink)
                                    Spacer()
                                    Text("skyAR.bearing \(Int(azimuth.rounded()) % 360) \(Int(altitude.rounded()))")
                                        .monospacedDigit().foregroundStyle(mutedInk)
                                }
                                .padding(10).background(.thinMaterial,in:RoundedRectangle(cornerRadius:12))
                            }.buttonStyle(.plain)
                        }
                    }
                }.padding(.horizontal,18)
            }.padding(.top,108).padding(.bottom,125)
        } else {
            ProgressView(observerProgress)
        }
    }

    private var observerProgress:LocalizedStringKey {
        camera.observer == nil ? "skyAR.waitingLocation" : (calculationFailed ? "skyAR.ephemerisFailed" : "skyAR.calculating")
    }

}

private struct SkyARZoomGlass:ViewModifier {
    func body(content:Content)->some View {
        if #available(iOS 26.0,*) {
            content.glassEffect(.regular.interactive(),in:Capsule())
        } else {
            content.background(.regularMaterial,in:Capsule())
        }
    }
}

/// A hollow, non-pulsing guide. The camera pixel at its center stays untouched.
private struct SkyARLightGuide: View {
    let ink:Color
    let strength:Double
    var body: some View {
        Circle()
            .strokeBorder(.black.opacity(0.62*strength),lineWidth:2.1)
            .overlay { Circle().inset(by:0.5).stroke(ink.opacity(0.88*strength),lineWidth:0.9) }
            .frame(width:10,height:10)
            .shadow(color:ink.opacity(0.32*strength),radius:2)
    }
}

private struct SkyARFocusPane: View {
    let target: SkyARView.Target
    let size: CGSize
    let canAlign:Bool
    let nightInterface:Bool
    let onBack,onDetails,onAlign:()->Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded=false
    @State private var closing=false

    var body: some View {
        let edge=min(size.width,size.height)
        let stableCenter=CGPoint(x:size.width/2,y:size.height*0.47)
        let center=expanded ? stableCenter:target.surface.point
        let factor=expanded ? 1:max(0.025,2*target.surface.radius/(edge*0.88))
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
                .overlay(Color.black.opacity(0.14))
                .opacity(expanded ? 1:0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            BodySurfacePreview(id:target.body.id,input:target.surface.input,color:target.surface.color,
                               canOrbit:true,liveClock:false,sampleSurface:{ _ in target.surface.input },
                               previewScale:target.body.id == "saturn" ? 1:1.40,
                               transparentBackground:true)
                .frame(width:edge,height:edge)
                .clipShape(Rectangle())
                .scaleEffect(factor)
                .position(center)
                .allowsHitTesting(expanded && !closing)
                .opacity(closing && reduceMotion ? 0:1)
            if expanded {
                VStack(spacing:13) {
                    Text(target.title).font(.title2.weight(.semibold))
                        .foregroundStyle(nightInterface ? SkyARAppearance.red : .white)
                    Text("skyAR.dragModel").font(.footnote)
                        .foregroundStyle(nightInterface ? SkyARAppearance.mutedRed : .secondary)
                    HStack(spacing:18) {
                        Button("skyAR.backToSky",systemImage:"arrow.uturn.backward",action:close)
                            .buttonStyle(.borderedProminent)
                        Button("skyAR.aboutModel",systemImage:"info.circle",action:onDetails)
                            .labelStyle(.iconOnly).buttonStyle(.bordered)
                    }
                    if canAlign {Button("skyAR.alignModel",action:onAlign).font(.footnote)}
                }
                .tint(nightInterface ? SkyARAppearance.red : .accentColor)
                .frame(maxWidth:.infinity)
                .padding(.horizontal,12)
                .position(x:size.width/2,y:max(size.height*0.79,size.height-214))
                .transition(.opacity)
            }
        }
        .task(id:target.body.id) {
            if reduceMotion {expanded=true}
            else {
                try? await Task.sleep(for:.milliseconds(28))
                guard !Task.isCancelled else{return}
                withAnimation(.spring(response:0.53,dampingFraction:0.85)) {expanded=true}
            }
        }
        .accessibilityAction(.escape) { close() }
    }

    private func close() {
        guard !closing else{return}
        if reduceMotion {onBack();return}
        closing=true
        withAnimation(.easeInOut(duration:0.25),completionCriteria:.logicallyComplete) {
            expanded=false
        } completion: {onBack()}
    }
}

private struct SkyARCompass: View {
    let heading: Double
    let nightInterface:Bool
    @Environment(\.locale) private var locale
    private var direction: String {
        let sector=Int((heading/45).rounded()) % 8
        let language=locale.language.languageCode?.identifier ?? "ru"
        let bundle=Bundle.main.path(forResource:language,ofType:"lproj").flatMap(Bundle.init(path:)) ?? .main
        return bundle.localizedString(forKey:"skyAR.direction.\(sector)",
                                      value:["N","NE","E","SE","S","SW","W","NW"][sector],table:nil)
    }
    private var degrees: Int {Int(heading.rounded()) % 360}
    var body: some View {
        HStack(spacing:8) {
            Image(systemName:"location.north.line")
                .rotationEffect(.degrees(-heading))
                .foregroundStyle(nightInterface ? SkyARAppearance.red : .accentColor)
            Text(verbatim:direction).fontWeight(.semibold)
                .foregroundStyle(nightInterface ? SkyARAppearance.red : .white)
            Text("\(degrees)°").monospacedDigit()
                .foregroundStyle(nightInterface ? SkyARAppearance.mutedRed : .secondary)
        }
        .font(.caption)
        .padding(.horizontal,12).padding(.vertical,6)
        .background(.regularMaterial,in:Capsule())
        .accessibilityElement(children:.combine)
    }
}
