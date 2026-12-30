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
    @Published private(set) var headingAccuracy: Double?
    @Published private(set) var alignmentEpoch=0
    private let location = CLLocationManager()
    weak var view: ARSCNView?
    private var cameraWanted = true
    private var enabled = false
    private var running = false
    private var headingWait: Task<Void,Never>?
    private var headingWaitExpired=false

    override init() {
        super.init()
        location.delegate=self
        location.desiredAccuracy=kCLLocationAccuracyHundredMeters
        location.distanceFilter=50
        location.headingFilter=2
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
            if cameraWanted && CLLocationManager.headingAvailable() {
                location.startUpdatingHeading()
            }
            status = .cameraReady
            runIfReady()
        case .notDetermined:
            location.requestWhenInUseAuthorization()
        default:
            status = .locationDenied
            location.stopUpdatingLocation()
            location.stopUpdatingHeading()
            headingWait?.cancel();headingWait=nil
            observer=nil
            headingAccuracy=nil
            pause()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {updateAuthorization()}
    func locationManager(_ manager: CLLocationManager,didUpdateLocations values: [CLLocation]) {
        guard enabled,status == .cameraReady,
              let fix=values.last(where:{ $0.horizontalAccuracy>=0 &&
                  $0.horizontalAccuracy<=50_000 &&
                  abs($0.timestamp.timeIntervalSinceNow)<=300 &&
                  CLLocationCoordinate2DIsValid($0.coordinate) }) else {return}
        observer=fix
        if cameraWanted && !running && headingWait==nil {
            // Give Core Location time to determine true north before ARKit's
            // initial world alignment. Do not wait forever in poor conditions.
            headingWait=Task { [weak self] in
                do {try await Task.sleep(for:.seconds(3))} catch {return}
                guard let self,self.enabled else{return}
                self.headingWaitExpired=true
                self.runIfReady()
            }
        }
        runIfReady()
    }
    func locationManager(_ manager: CLLocationManager,didUpdateHeading fix:CLHeading) {
        guard enabled,cameraWanted else{return}
        let valid=fix.trueHeading>=0 && fix.headingAccuracy>=0 &&
            abs(fix.timestamp.timeIntervalSinceNow)<10
        headingAccuracy=valid ? fix.headingAccuracy:nil
        runIfReady()
    }
    func locationManagerShouldDisplayHeadingCalibration(_ manager:CLLocationManager)->Bool {
        enabled && cameraWanted && (headingAccuracy ?? .infinity)>15
    }
    func locationManager(_ manager: CLLocationManager,didFailWithError error: Error) {
        if (error as? CLError)?.code == .denied {updateAuthorization()}
    }

    func attach(_ view: ARSCNView) {
        if self.view !== view {pause();self.view=view}
        runIfReady()
    }
    func runIfReady() {
        guard cameraWanted,enabled,status == .cameraReady,!running,let view,observer != nil,
              AVCaptureDevice.authorizationStatus(for:.video) == .authorized else {return}
        let reliableHeading=(headingAccuracy ?? .infinity)<=15
        guard reliableHeading || headingWaitExpired || !CLLocationManager.headingAvailable() else{return}
        // Sky objects are directions at infinity; avoid feature-based relocalization.
        let configuration=AROrientationTrackingConfiguration()
        configuration.worldAlignment = .gravityAndHeading
        configuration.isLightEstimationEnabled=false
        view.session.run(configuration,options:[.resetTracking,.removeExistingAnchors])
        running=true
        alignmentEpoch += 1
        headingWait?.cancel();headingWait=nil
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
        location.stopUpdatingHeading()
        headingWait?.cancel();headingWait=nil
        headingWaitExpired=false
        headingAccuracy=nil
        observer=nil
        pause()
    }
}

@MainActor private struct SkyARCameraFeed: UIViewRepresentable {
    let session: SkyARSession
    let adaptive: Bool
    let manualDimming: Double
    func makeUIView(context: Context) -> ARSCNView {
        let view=ARSCNView(frame:.zero,options:nil)
        view.scene=SCNScene()
        view.isUserInteractionEnabled=false
        let preview=SkyARCityPreview(source:view)
        view.addSubview(preview)
        preview.configure(enabled:adaptive,manualDimming:manualDimming)
        session.attach(view)
        return view
    }
    func updateUIView(_ view: ARSCNView,context: Context) {
        view.subviews.compactMap { $0 as? SkyARCityPreview }.first?.configure(enabled:adaptive,manualDimming:manualDimming)
    }
    static func dismantleUIView(_ view: ARSCNView,coordinator: ()) {
        view.subviews.compactMap { $0 as? SkyARCityPreview }.first?.end()
        view.session.pause()
    }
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

private actor SkyAREphemeris {
    private var universe:Universe?
    func sample(day:Double,build:@Sendable () throws -> Universe)throws->MapMotionSample {
        try Task.checkCancellation()
        if var current=universe,day>=current.day,day-current.day<0.25 {
            try current.advance(to:day)
            universe=current
            return current.mapSample()
        }
        let current=try build()
        universe=current
        return current.mapSample()
    }
}

@MainActor private struct SkyARView: View {
    @ObservedObject var model: SolarModel
    @StateObject private var camera=SkyARSession()
    @StateObject private var classifier=SkyCameraMask()
    @Binding var directionOnly:Bool
    @Binding var showARControls:Bool
    @AppStorage(SkyARAppearance.dimmingKey) private var cameraDimming=0.0
    @AppStorage(SkyARAppearance.adaptiveCameraKey) private var adaptiveCamera=true
    @AppStorage(SkyARAppearance.nightKey) private var nightInterface=false
    @AppStorage(SkyARFrame.magnitudePreferenceKey) private var magnitudeLimit=SkyARFrame.defaultMagnitudeLimit
    @AppStorage(SkyARAppearance.zoomKey) private var cameraZoom=1.0
    @AppStorage(SkyARAppearance.compassKey) private var showCompass=true
    @AppStorage(SkyARAppearance.skyFilterKey) private var filterObstructions=true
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
    @State private var sky:MapMotionSample?
    @State private var showAlignmentTargets=false
    @State private var ephemeris=SkyAREphemeris()
    @StateObject private var labelChoices=SkyLabelChoices()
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
        var headingAccuracy:Double?=nil
        var calibrated=false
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
        .sheet(isPresented:$showAlignmentTargets) { alignmentPicker }
        .sheet(isPresented:$showARControls) {
            SkyARControls(directionOnly:$directionOnly,cameraZoom:$cameraZoom,cameraDimming:$cameraDimming,
                          adaptiveCamera:$adaptiveCamera,
                          nightInterface:$nightInterface,showCompass:$showCompass,filterObstructions:$filterObstructions,
                          magnitudeLimit:$magnitudeLimit,
                          labelScale:$labelScale,labelBackground:$labelBackground,
                          labelOutline:$labelOutline)
                .presentationDetents([.large])
        }
        .onChange(of:camera.alignmentEpoch) { _,_ in
            classifier.reset()
            labelChoices.reset()
            alignment=nil
            alignTarget=nil
        }
        .onChange(of:filterObstructions) { _,_ in classifier.reset() }
        .onChange(of:directionOnly) { _,_ in
            classifier.reset()
            labelChoices.reset()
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
                    let current=try await ephemeris.sample(day:AstronomicalTime.tdbDays(utc),build:build)
                    guard !Task.isCancelled else {return}
                    sky=current
                    calculationFailed=false
                } catch {
                    calculationFailed=sky == nil
                }
                do {try await Task.sleep(for:.seconds(30))} catch {return}
            }
        }
        .onChange(of:phase) { _,state in
            if state == .active {camera.runIfReady()}
            else {camera.stop()}
            if state == .background {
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
                    SkyARCameraFeed(session:camera,adaptive:adaptiveCamera && phase == .active && camera.status == .cameraReady,
                                    manualDimming:SkyARAppearance.clampedDimming(cameraDimming))
                        .frame(width:proxy.size.width,height:proxy.size.height)
                        .scaleEffect(CGFloat(zoom.factor),anchor:.center)
                        .allowsHitTesting(false)
                    Color.black.opacity(adaptiveCamera ? 0:SkyARAppearance.clampedDimming(cameraDimming))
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
            Divider()
            Button("skyAR.chooseAlignment",systemImage:"location.viewfinder") {showAlignmentTargets=true}
            if alignment != nil {
                Button("skyAR.resetAlignment",systemImage:"arrow.counterclockwise") {
                    alignment=nil;classifier.reset();labelChoices.reset()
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

    private var alignmentPicker:some View {
        NavigationStack {
            List {
                Text("skyAR.alignmentPickerHint").font(.footnote).foregroundStyle(.secondary)
                if let observer=camera.observer,let sky {
                    let utc=Date()
                    let horizontal=horizontalFrame(observer,utc:utc)
                    ForEach(SkyARFrame.planets+SkyARFrame.brightStars,id:\.self) { id in
                        if let body=model.body(id),let ray=apparentRay(id,horizontal:horizontal,sky:sky,utc:utc),
                           ray.y>sin(5*Double.pi/180),ray.y<sin(70*Double.pi/180) {
                            let title=localizedName(body)
                            Button {
                                let surface=MapSurface(id:id,point:.zero,radius:8,depth:0,
                                    input:model.mapSurface(for:body,day:sky.day,positions:sky.positions,detail:true),
                                    color:BodyColor.rgb(body.color) ?? SIMD3<Float>(repeating:0.7))
                                alignTarget=Target(body:body,title:title,surface:surface)
                                alignmentFailed=false;showAlignmentTargets=false
                            } label: {
                                HStack {
                                    Text(verbatim:title)
                                    Spacer()
                                    Text("skyAR.bearing \(Int((SkyARFrame.heading(ray) ?? 0).rounded()) % 360) \(Int((asin(ray.y)*180/Double.pi).rounded()))")
                                        .foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("skyAR.chooseAlignment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("skyAR.cancelAlign") {showAlignmentTargets=false}
                }
            }
        }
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
                let spots=labelLayout(targets:sky.targets,size:size,lowerMargin:lowerMargin)
                ForEach(spots,id:\.target.body.id) { label in
                    if let leader=label.leader {
                        Path { path in
                            path.move(to:leader.start)
                            path.addLine(to:leader.end)
                            let length=hypot(leader.end.x-leader.start.x,leader.end.y-leader.start.y)
                            if length>0 {
                                let ux=(leader.end.x-leader.start.x)/length
                                let uy=(leader.end.y-leader.start.y)/length
                                path.move(to:CGPoint(x:leader.end.x-ux*5-uy*3,y:leader.end.y-uy*5+ux*3))
                                path.addLine(to:leader.end)
                                path.addLine(to:CGPoint(x:leader.end.x-ux*5+uy*3,y:leader.end.y-uy*5-ux*3))
                            }
                        }
                        .stroke(ink.opacity(0.88),style:StrokeStyle(lineWidth:1.3,lineCap:.round,lineJoin:.round))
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
                SkyARCompass(heading:heading,accuracy:sky.headingAccuracy,calibrated:sky.calibrated,nightInterface:nightInterface)
                    .position(x:size.width/2,y:119)
                    .allowsHitTesting(false)
            }
            Text(sky.calibrated ? LocalizedStringKey("skyAR.calibrated") :
                    ((sky.headingAccuracy ?? .infinity)>15 ? LocalizedStringKey("skyAR.compassUncertain") : "skyAR.estimated"))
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

    private func labelLayout(targets:[SkyLabelTarget],size:CGSize,lowerMargin:CGFloat)->[LabelSpot] {
        guard size.width>70,size.height>320 else {return []}
        var occupied:[CGRect]=[]
        var spots:[LabelSpot]=[]
        let font=labelFont
        let halfHeight=max(10,font.lineHeight/2+4)
        let halfTapHeight=max(22,halfHeight)
        for target in targets {
            let width=min(174,max(44,ceil((target.title as NSString).size(withAttributes:[.font:font]).width)+18))
            let p=target.point
            let gap:CGFloat=19
            let offset=halfHeight+gap
            let clampedX=min(max(p.x,width/2+8),size.width-width/2-8)
            let candidates=[CGPoint(x:p.x+width/2+gap,y:p.y),CGPoint(x:p.x-width/2-gap,y:p.y),
                            CGPoint(x:clampedX,y:p.y+offset),CGPoint(x:clampedX,y:p.y-offset)]
            let preferred=labelChoices.index[target.body.id]
            let order=([preferred].compactMap{$0}+Array(candidates.indices)).reduce(into:[Int]()) { result,index in
                if !result.contains(index) {result.append(index)}
            }
            for i in order {
                let c=candidates[i]
                let tap=CGRect(x:c.x-width/2,y:c.y-halfTapHeight,width:width,height:2*halfTapHeight)
                let text=CGRect(x:c.x-width/2,y:c.y-halfHeight,width:width,height:halfHeight*2)
                guard tap.minX>=8,tap.maxX<=size.width-8,tap.minY>173,tap.maxY<size.height-lowerMargin,
                      !occupied.contains(where:{$0.intersects(tap.insetBy(dx:-2,dy:-2))}),
                      !targets.contains(where:{text.insetBy(dx:-10,dy:-10).contains($0.point)}) else {continue}
                let edge=CGPoint(x:min(max(p.x,text.minX),text.maxX),y:min(max(p.y,text.minY),text.maxY))
                let length=distance(p,edge)
                var leader:(start:CGPoint,end:CGPoint)?
                if length>12 {
                    let dx=(edge.x-p.x)/length,dy=(edge.y-p.y)/length
                    let start=CGPoint(x:edge.x-dx*2,y:edge.y-dy*2)
                    let end=CGPoint(x:p.x+dx*3,y:p.y+dy*3)
                    leader=(start,end)
                }
                spots.append(LabelSpot(target:target,point:c,width:width,leader:leader))
                labelChoices.index[target.body.id]=i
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
        let ndc=SIMD4(Float(u*2-1),Float(1-v*2),Float(0.5),Float(1))
        let p=inverse*ndc
        guard abs(p.w)>1e-7 else {alignmentFailed=true;return}
        let world=pose*SIMD4(p.x/p.w,p.y/p.w,p.z/p.w,0)
        guard let correction=SkyARAlignment(expected:expected,observed:Vector(Double(world.x),Double(world.y),Double(world.z)))
        else {alignmentFailed=true;return}
        alignment=correction
        classifier.reset()
        labelChoices.reset()
        alignTarget=nil;alignmentFailed=false
        NativeHaptics.selection()
    }

    private func distance(_ a:CGPoint,_ b:CGPoint)->CGFloat {hypot(a.x-b.x,a.y-b.y)}

    private func horizontalFrame(_ observer:CLLocation,utc:Date)->SkyARFrame {
        SkyARFrame(latitude:observer.coordinate.latitude,longitude:observer.coordinate.longitude,
                   altitudeMeters:observer.verticalAccuracy>=0 ? observer.altitude:0,utc:utc)
    }

    private func apparentRay(_ id:String,horizontal:SkyARFrame,sky:MapMotionSample,utc:Date,
                             refraction:Bool=true)->Vector? {
        guard let body=sky.bodies[id],let earth=sky.bodies["earth"] else{return nil}
        let solar=id=="sun" || SkyARFrame.planets.contains(id)
        return horizontal.apparentDirection(target:body,earth:earth,
            daysFromSample:AstronomicalTime.tdbDays(utc)-sky.day,solarSystem:solar,refraction:refraction)
    }

    private func localizedName(_ body:Catalog.Body)->String {
        let language=locale.language.languageCode?.identifier ?? "ru"
        let bundle=Bundle.main.path(forResource:language,ofType:"lproj").flatMap(Bundle.init(path:)) ?? .main
        return bundle.localizedString(forKey:body.name,value:body.name,table:nil)
    }

    private func render(size: CGSize,utc: Date) -> Presentation {
        func empty(_ message:LocalizedStringKey)->Presentation {Presentation(message:message)}
        guard let observer=camera.observer else {return empty("skyAR.waitingLocation")}
        guard let sky,sky.bodies["earth"] != nil,
              abs(AstronomicalTime.tdbDays(utc)-sky.day)<120/86400.0 else {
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
        let horizontal=horizontalFrame(observer,utc:utc)
        let observedOrientation=view.window?.windowScene?.interfaceOrientation ?? .unknown
        let orientation=observedOrientation == .unknown ? .portrait : observedOrientation
        let viewMatrix=frame.camera.viewMatrix(for:orientation)
        let pose=simd_inverse(viewMatrix)
        let viewport=view.bounds.size.width>0 && view.bounds.size.height>0 ? view.bounds.size:size
        let projection=frame.camera.projectionMatrix(for:orientation,viewportSize:viewport,zNear:0.01,zFar:500)
        let vp=projection*viewMatrix
        let mask=filterObstructions ? classifier.refresh(frame,size:viewport,orientation:orientation):nil
        func world(_ v: SIMD4<Float>)->Vector {Vector(Double(v.x),Double(v.y),Double(v.z))}
        let back=world(pose.columns.2)
        let sunHeight=apparentRay("sun",horizontal:horizontal,sky:sky,utc:utc,refraction:false)?.y ?? 0
        let night=sunHeight < -0.104528 // Sun below civil twilight.
        let ordered=SkyARFrame.targetIDs(night:night,magnitudeLimit:magnitudeLimit)
        var targets:[SkyLabelTarget]=[]
        var points:[CGPoint]=[]
        let zoom=self.zoom
        for id in ordered {
            guard targets.count<10,let body=model.body(id),
                  let expected=apparentRay(id,horizontal:horizontal,sky:sky,utc:utc),expected.y>0 else {continue}
            let d=alignment?.apply(expected) ?? expected
            guard dot(d,back)<0 else{continue}
            let ray=SIMD3(Float(d.x),Float(d.y),Float(d.z))
            let clip=vp*SIMD4(ray.x,ray.y,ray.z,0)
            guard let source=SkyARProjection.normalized(clipX:Double(clip.x),clipY:Double(clip.y),
                                                        clipW:Double(clip.w)) else{continue}
            let point=CGPoint(x:zoom.display(source.x)*Double(size.width),
                              y:zoom.display(source.y)*Double(size.height))
            guard point.x.isFinite,point.y.isFinite,point.x>=0,point.y>=0,
                  point.x<=size.width,point.y<=size.height,
                  !points.contains(where:{distance($0,point)<19}) else {continue}
            if filterObstructions && !classifier.allowsTarget(id:id,direction:ray,now:frame.timestamp,night:night) {continue}
            points.append(point)
            targets.append(SkyLabelTarget(body:body,title:localizedName(body),point:point))
        }
        let actualForward=alignment?.inverse(-back) ?? -back
        let heading=SkyARFrame.heading(actualForward)
        let alignmentRay=alignTarget.flatMap{apparentRay($0.body.id,horizontal:horizontal,sky:sky,utc:utc)}
        let rayMatrix=alignTarget == nil ? nil : simd_inverse(projection)
        let message:LocalizedStringKey?
        if !targets.isEmpty {message=trackingMessage}
        else if !filterObstructions || mask?.hasSky == true {message="skyAR.noVisibleTargets"}
        else if classifier.inferenceUnavailable {message="skyAR.noSegmentation"}
        else {message="skyAR.noClearSky"}
        return Presentation(targets:targets,message:message,
                            heading:heading,headingAccuracy:camera.headingAccuracy,calibrated:alignment != nil,
                            expectedRay:alignmentRay,screenToCamera:rayMatrix,cameraToWorld:pose,mask:mask)
    }
    @ViewBuilder private func directions(utc:Date,size:CGSize)->some View {
        if let observer=camera.observer,let sky,sky.bodies["earth"] != nil {
            let horizontal=horizontalFrame(observer,utc:utc)
            let sunHeight=apparentRay("sun",horizontal:horizontal,sky:sky,utc:utc,refraction:false)?.y ?? 0
            let ids=SkyARFrame.targetIDs(night:sunHeight < -0.104528,magnitudeLimit:magnitudeLimit)
            let language=locale.language.languageCode?.identifier ?? "ru"
            let bundle=Bundle.main.path(forResource:language,ofType:"lproj").flatMap(Bundle.init(path:)) ?? .main
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    Text("skyAR.directionHint").font(.footnote).foregroundStyle(mutedInk)
                    ForEach(ids,id:\.self) { id in
                        if let body=model.body(id),
                           let ray=apparentRay(id,horizontal:horizontal,sky:sky,utc:utc),ray.y>0 {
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

@MainActor private final class SkyLabelChoices:ObservableObject {
    var index:[String:Int]=[:]
    func reset() {index.removeAll()}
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
    let accuracy:Double?
    let calibrated:Bool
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
            if !calibrated,let accuracy,accuracy.isFinite,accuracy>=0 {
                Text(verbatim:"±\(Int(min(180,accuracy).rounded(.up)))°")
                    .foregroundStyle(accuracy>15 ? .orange : .secondary)
                    .monospacedDigit()
            }
        }
        .font(.caption)
        .padding(.horizontal,12).padding(.vertical,6)
        .background(.regularMaterial,in:Capsule())
        .accessibilityElement(children:.combine)
    }
}
