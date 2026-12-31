import SwiftUI
import SceneKit

struct HolidayMovie:UIViewRepresentable {
    let room:HolidayRoom
    let active:Bool
    func makeUIView(context:Context)->HolidayMovieView { HolidayMovieView() }
    func updateUIView(_ view:HolidayMovieView,context:Context) { view.update(room,active:active) }
    static func dismantleUIView(_ view:HolidayMovieView,coordinator:Void) { view.releaseMovie() }
}

struct HolidayInspection:Identifiable { let id:Int }

/// Fits the camera only after UIKit supplies the actual sheet dimensions.
/// The fit uses rendered geometry, not imported empty-node bounding spheres.
private final class HolidayPrizeSCNView:SCNView {
    var modelCenter=SCNVector3Zero
    var radius:Float=0.5
    private var fitted=false
    override func layoutSubviews() {
        super.layoutSubviews()
        guard !fitted,bounds.width>1,bounds.height>1,let camera=pointOfView else { return }
        fitted=true
        let aspect=Float(bounds.width/bounds.height)
        let vertical=Float.pi/10 // 36 degree vertical field of view
        let horizontal=2*atan(tan(vertical/2)*max(0.2,aspect))
        let distance=max(0.2,radius)/sin(min(vertical,horizontal)/2)*1.16
        let direction=SIMD3<Float>(0.32,0.24,1)
        let norm=sqrt(direction.x*direction.x+direction.y*direction.y+direction.z*direction.z)
        camera.position=SCNVector3(modelCenter.x+direction.x/norm*distance,modelCenter.y+direction.y/norm*distance,modelCenter.z+direction.z/norm*distance)
        camera.look(at:modelCenter)
        defaultCameraController.target=modelCenter
        setNeedsDisplay()
    }
}

struct HolidayModelViewer:UIViewRepresentable {
    let id:Int
    let active:Bool
    func makeUIView(context:Context)->SCNView {
        let view=HolidayPrizeSCNView()
        let scene=SCNScene()
        scene.background.contents=UIColor.clear
        scene.lightingEnvironment.contents=HolidayAssets.studioEnvironment
        scene.lightingEnvironment.intensity=0.22
        let model=HolidaySceneFactory.collectible(id)
        scene.rootNode.addChildNode(model)
        if let b=HolidayAssets.visualBounds(model) {
            view.modelCenter=SCNVector3((b.min.x+b.max.x)/2,(b.min.y+b.max.y)/2,(b.min.z+b.max.z)/2)
            let x=b.max.x-b.min.x,y=b.max.y-b.min.y,z=b.max.z-b.min.z
            view.radius=max(0.06,sqrt(x*x+y*y+z*z)/2)
        }
        let camera=SCNNode();camera.camera=SCNCamera();camera.camera?.fieldOfView=36
        camera.camera?.wantsHDR=false
        camera.position=SCNVector3(view.modelCenter.x,view.modelCenter.y,view.modelCenter.z+view.radius*4)
        camera.look(at:view.modelCenter);scene.rootNode.addChildNode(camera)
        let ambient=SCNNode();ambient.light=SCNLight();ambient.light?.type = .ambient;ambient.light?.intensity=210;scene.rootNode.addChildNode(ambient)
        let light=SCNNode();light.light=SCNLight();light.light?.type = .directional;light.light?.intensity=460
        light.position=SCNVector3(1,2,2);light.look(at:view.modelCenter);scene.rootNode.addChildNode(light)
        let fill=SCNNode();fill.light=SCNLight();fill.light?.type = .directional;fill.light?.intensity=150
        fill.position=SCNVector3(-2,1,1);fill.look(at:view.modelCenter);scene.rootNode.addChildNode(fill)
        view.scene=scene;view.pointOfView=camera;view.backgroundColor = .clear;view.isOpaque=false
        view.autoenablesDefaultLighting=false;view.allowsCameraControl=true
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
    var body:some View {
        VStack(spacing:12) {
            ZStack {
                HolidayModelViewer(id:id,active:active)
                    .scaleEffect(reveal ? 1 : 0.25).opacity(reveal ? 1 : 0)
                if newlyOpened && !reveal {
                    HolidayThumbnail(key:"wrap"+String(wrap),symbol:"gift.fill")
                        .scaleEffect(3).transition(.scale(scale:1.6).combined(with:.opacity))
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            Text(LocalizedStringKey(HolidayTreeState.prizeKey(id))).font(.title2.bold())
            if HolidayTreeState.importedPrize(id) != nil {
                Label("holiday.simready.real",systemImage:"cube.transparent").font(.caption).foregroundStyle(.secondary)
            }
            Text(LocalizedStringKey("holiday.rarity."+String(HolidayTreeState.rarity(id)))).foregroundStyle(.secondary)
            Button(action:toggle) { Text(LocalizedStringKey(placed ? "holiday.take" : "holiday.place")) }.buttonStyle(.borderedProminent)
        }.padding().task {
            if newlyOpened && !reduced {
                try? await Task.sleep(for:.milliseconds(280))
                withAnimation(.spring(duration:0.56,bounce:0.23)) { reveal=true }
            } else { reveal=true }
        }
    }
}
