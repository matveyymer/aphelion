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

struct HolidayModelViewer:UIViewRepresentable {
    let id:Int
    let active:Bool
    func makeUIView(context:Context)->SCNView {
        let view=SCNView()
        let scene=SCNScene()
        let model=HolidaySceneFactory.collectible(id)
        scene.rootNode.addChildNode(model)
        let camera=SCNNode()
        camera.camera=SCNCamera()
        let (center,boundRadius)=model.boundingSphere
        let radius=max(0.18,boundRadius)
        camera.position=SCNVector3(center.x+radius*0.8,center.y+radius*0.65,center.z+radius*3.6)
        camera.look(at:center)
        scene.rootNode.addChildNode(camera)
        view.scene=scene;view.pointOfView=camera
        view.backgroundColor = .clear
        view.autoenablesDefaultLighting=true
        view.allowsCameraControl=true
        view.defaultCameraController.target=center
        view.preferredFramesPerSecond=60
        return view
    }
    func updateUIView(_ view:SCNView,context:Context) { view.isPlaying=active }
}

struct HolidayThumbnail:View {
    let key:String
    let symbol:String
    @State private var image:UIImage?
    @MainActor private static let cache:NSCache<NSString,UIImage> = {
        let cache=NSCache<NSString,UIImage>();cache.countLimit=72;cache.totalCostLimit=8*1024*1024;return cache
    }()
    var body:some View {
        Group {
            if let image { Image(uiImage:image).resizable().scaledToFit() }
            else if symbol=="HolidayEvergreen" { Image("HolidayEvergreen").resizable().scaledToFit() }
            else { Image(systemName:symbol).font(.title) }
        }
        .frame(height:56)
        .task(id:key) {
            let cacheKey:String
            if key.hasPrefix("wrap"),let id=Int(key.dropFirst(4)) {
                cacheKey="wrap-style-"+String(id%HolidayGiftStyle.allCases.count)
            } else { cacheKey=key }
            if let cached=Self.cache.object(forKey:cacheKey as NSString) { image=cached;return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            let asset=String(key.split(separator:".").last ?? "")
            if key.hasPrefix("holiday.room.") { image=HolidayAssets.image(asset,"jpg") }
            else if key.hasPrefix("holiday.fir.") { image=HolidayAssets.image(asset,"png") }
            else if key.hasPrefix("prize"),let id=Int(key.dropFirst(5)) {
                if let imported=HolidayTreeState.importedPrize(id) {
                    image=HolidayAssets.image(imported.rawValue,"png") ?? HolidaySceneFactory.previewPrize(id)
                } else { image=HolidayAssets.image(asset,"png") }
            } else if key.hasPrefix("wrap"),let id=Int(key.dropFirst(4)) {
                image=HolidaySceneFactory.previewWrap(id) ?? HolidayAssets.image(asset,"png")
            } else if let ornament=HolidayOrnament.allCases.first(where:{$0.key==key}),let model=ornament.simReadyModel {
                image=HolidayAssets.image(model,"png") ?? HolidaySceneFactory.preview(key)
            } else if key==HolidayTopper.glassSphere.key {
                image=HolidayAssets.image("toy_marble_a02","png") ?? HolidaySceneFactory.preview(key)
            } else { image=HolidaySceneFactory.preview(key) }
            if let image { Self.cache.setObject(image,forKey:cacheKey as NSString,cost:Int(image.size.width*image.size.height)*4) }
        }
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
