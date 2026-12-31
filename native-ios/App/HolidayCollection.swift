import SwiftUI
import SceneKit

struct HolidayMovie:UIViewRepresentable {
    let room:HolidayRoom
    let active:Bool
    let session:HolidayMovieSession
    func makeUIView(context:Context)->HolidayMovieView { HolidayMovieView(frame:.zero) }
    func updateUIView(_ view:HolidayMovieView,context:Context) { view.update(room,active:active,session:session) }
    static func dismantleUIView(_ view:HolidayMovieView,coordinator:Void) { view.releaseMovie() }
}

struct HolidayInspection:Identifiable { let id:Int }

/// Fit on the rendered bounds every time a sheet detent changes, until a
/// camera gesture occurs. Never replace the user's subsequent camera pose.
private final class HolidayPrizeSCNView:SCNView {
    var modelCenter=SCNVector3Zero
    var modelMinimum=SCNVector3Zero
    var modelMaximum=SCNVector3Zero
    var prize:HolidayImportedPrize?
    private var fittedSize:CGSize = .zero
    private var userMovedCamera=false
    private var observedGestures:Set<ObjectIdentifier>=[]
    func trackCameraGestures() {
        for gesture in gestureRecognizers ?? [] {
            guard gesture is UIPanGestureRecognizer || gesture is UIPinchGestureRecognizer ||
                  gesture is UIRotationGestureRecognizer else { continue }
            if observedGestures.insert(ObjectIdentifier(gesture)).inserted {
                gesture.addTarget(self,action:#selector(cameraGesture(_:)))
            }
        }
    }
    @objc private func cameraGesture(_ gesture:UIGestureRecognizer) {
        if gesture.state == .began || gesture.state == .changed || gesture.state == .ended {
            userMovedCamera=true
        }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        trackCameraGestures()
        // Some system camera gestures are recognized during layout.
        if (gestureRecognizers ?? []).contains(where: { ($0 is UIPanGestureRecognizer || $0 is UIPinchGestureRecognizer || $0 is UIRotationGestureRecognizer) &&
            ($0.state == .began || $0.state == .changed) }) { userMovedCamera=true }
        guard !userMovedCamera,bounds.width>1,bounds.height>1,let camera=pointOfView,
              abs(bounds.width-fittedSize.width)>0.5 || abs(bounds.height-fittedSize.height)>0.5 else { return }
        let minimum=SIMD3(Double(modelMinimum.x),Double(modelMinimum.y),Double(modelMinimum.z))
        let maximum=SIMD3(Double(modelMaximum.x),Double(modelMaximum.y),Double(modelMaximum.z))
        guard let pose=HolidayPrizeCameraFit.pose(minimum:minimum,maximum:maximum,aspect:Double(bounds.width/bounds.height),prize:prize) else { return }
        fittedSize=bounds.size
        let center=pose.center
        let eye=center+pose.direction*pose.distance
        modelCenter=SCNVector3(Float(center.x),Float(center.y),Float(center.z))
        camera.position=SCNVector3(Float(eye.x),Float(eye.y),Float(eye.z))
        camera.look(at:modelCenter,up:SCNVector3(0,1,0),localFront:SCNVector3(0,0,-1))
        defaultCameraController.target=modelCenter
        // Do not expose the temporary pre-layout camera at the start of a reveal.
        alpha=1
        setNeedsDisplay()
    }
}

struct HolidayModelViewer:UIViewRepresentable {
    let id:Int
    let model:SCNNode
    let active:Bool
    func makeUIView(context:Context)->SCNView {
        let view=HolidayPrizeSCNView()
        view.alpha=0
        view.prize=HolidayTreeState.importedPrize(id)
        let scene=SCNScene()
        scene.background.contents=UIColor.clear
        scene.lightingEnvironment.contents=HolidayAssets.studioEnvironment
        scene.lightingEnvironment.intensity=0.22
        scene.rootNode.addChildNode(model)
        if let b=HolidayAssets.visualBounds(model) {
            view.modelMinimum=b.min;view.modelMaximum=b.max
            view.modelCenter=SCNVector3((b.min.x+b.max.x)/2,(b.min.y+b.max.y)/2,(b.min.z+b.max.z)/2)
        }
        let camera=SCNNode();camera.camera=SCNCamera()
        camera.camera?.fieldOfView=CGFloat(HolidayPrizeCameraFit.verticalFieldOfView)
        camera.camera?.projectionDirection = .vertical
        camera.camera?.wantsHDR=false
        camera.camera?.zNear=0.002;camera.camera?.zFar=100
        camera.position=SCNVector3(view.modelCenter.x,view.modelCenter.y,view.modelCenter.z+3)
        camera.look(at:view.modelCenter);scene.rootNode.addChildNode(camera)
        let ambient=SCNNode();ambient.light=SCNLight();ambient.light?.type = .ambient;ambient.light?.intensity=210;scene.rootNode.addChildNode(ambient)
        let light=SCNNode();light.light=SCNLight();light.light?.type = .directional;light.light?.intensity=460
        light.position=SCNVector3(1,2,2);light.look(at:view.modelCenter);scene.rootNode.addChildNode(light)
        let fill=SCNNode();fill.light=SCNLight();fill.light?.type = .directional;fill.light?.intensity=150
        fill.position=SCNVector3(-2,1,1);fill.look(at:view.modelCenter);scene.rootNode.addChildNode(fill)
        view.scene=scene;view.pointOfView=camera;view.backgroundColor = .clear;view.isOpaque=false
        view.autoenablesDefaultLighting=false;view.allowsCameraControl=true
        view.trackCameraGestures()
        view.defaultCameraController.target=view.modelCenter
        view.preferredFramesPerSecond=30;view.rendersContinuously=false
        return view
    }
    func updateUIView(_ view:SCNView,context:Context) { view.isPlaying=active;if active { view.setNeedsDisplay() } }
}

/// Actual source thumbnails or visible SwiftUI symbols. Offscreen SceneKit
/// snapshots were blank on device and blocked the main thread while scrolling.
struct HolidayThumbnail:View {
    let key:String
    let symbol:String
    private var sourceImage:UIImage? {
        let asset=String(key.split(separator:".").last ?? "")
        if key.hasPrefix("holiday.room.") { return HolidayAssets.image(asset,"jpg") }
        if key.hasPrefix("holiday.fir.") { return HolidayAssets.image("holiday-fir","png") }
        if key.hasPrefix("prize"),let id=Int(key.dropFirst(5)),let imported=HolidayTreeState.importedPrize(id) { return HolidayAssets.image(imported.rawValue,"png") }
        if let ornament=HolidayOrnament.allCases.first(where:{$0.key==key}),let model=ornament.simReadyModel { return HolidayAssets.image(model,"png") }
        if key==HolidayTopper.glassSphere.key { return HolidayAssets.image("toy_marble_a02","png") }
        return nil
    }
    var body:some View {
        Group {
            if let image=sourceImage { Image(uiImage:image).resizable().scaledToFit() }
            else if key.hasPrefix("wrap"),let id=Int(key.dropFirst(4)) {
                Image(systemName:"gift.fill").font(.system(size:32,weight:.medium))
                    .foregroundStyle(Color(uiColor:HolidaySceneFactory.giftColor(HolidayGiftStyle.allCases[id%HolidayGiftStyle.allCases.count])).gradient)
            } else if symbol=="HolidayEvergreen" { Image("HolidayEvergreen").resizable().scaledToFit() }
            else { Image(systemName:symbol).font(.system(size:30,weight:.medium)) }
        }.frame(height:56)
        .accessibilityHidden(true)
    }
}

struct HolidayRewardView:View {
    let id:Int
    let active:Bool
    let newlyOpened:Bool
    let wrap:Int
    let placed:Bool
    let toggle:()->Void
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var reveal=false
    @State private var model:SCNNode?
    @State private var loadFinished=false
    var body:some View {
        VStack(spacing:12) {
            ZStack {
                if let model {
                    HolidayModelViewer(id:id,model:model,active:active)
                        .scaleEffect(reveal ? 1 : 0.25).opacity(reveal ? 1 : 0)
                } else if loadFinished {
                    // Preserve the actual catalog preview, honestly labeled below,
                    // if the device importer still cannot render the source asset.
                    if let imported=HolidayTreeState.importedPrize(id),
                       let image=HolidayAssets.image(imported.rawValue,"png") {
                        Image(uiImage:image).resizable().scaledToFit().padding(24)
                    } else {
                        Image(systemName:"exclamationmark.triangle").font(.largeTitle).foregroundStyle(.secondary)
                    }
                } else if !newlyOpened { ProgressView() }
                if newlyOpened && !reveal {
                    HolidayThumbnail(key:"wrap"+String(wrap),symbol:"gift.fill")
                        .scaleEffect(3).transition(.scale(scale:1.6).combined(with:.opacity))
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            Text(LocalizedStringKey(HolidayTreeState.prizeKey(id))).font(.title2.bold())
            if HolidayTreeState.importedPrize(id) != nil {
                if model != nil {
                    Label("holiday.simready.real",systemImage:"cube.transparent").font(.caption).foregroundStyle(.secondary)
                } else if loadFinished {
                    Label("holiday.simready.unavailable",systemImage:"photo").font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(LocalizedStringKey("holiday.rarity."+String(HolidayTreeState.rarity(id)))).foregroundStyle(.secondary)
            Button(action:toggle) { Text(LocalizedStringKey(placed ? "holiday.take" : "holiday.place")) }
                .buttonStyle(.borderedProminent).disabled(model == nil && !placed)
        }.padding().task(id:id) {
            reveal=false;loadFinished=false;model=nil
            let prizeID=id
            let loaded=await Task.detached(priority:.userInitiated) { HolidaySceneFactory.collectible(prizeID) }.value
            guard !Task.isCancelled else { return }
            model=loaded;loadFinished=true
            if newlyOpened && !reduced {
                try? await Task.sleep(for:.milliseconds(280))
                withAnimation(.spring(duration:0.56,bounce:0.23)) { reveal=true }
            } else { reveal=true }
        }
    }
}
