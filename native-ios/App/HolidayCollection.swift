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
        camera.position=SCNVector3(0,1.03,1.75)
        camera.look(at:SCNVector3(0,0.57,0))
        scene.rootNode.addChildNode(camera)
        view.scene=scene;view.pointOfView=camera
        view.backgroundColor = .clear
        view.autoenablesDefaultLighting=true
        view.allowsCameraControl=true
        view.defaultCameraController.target=SCNVector3(0,0.57,0)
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
            if let cached=Self.cache.object(forKey:key as NSString) { image=cached;return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            let asset=String(key.split(separator:".").last ?? "")
            if key.hasPrefix("holiday.room.") { image=HolidayAssets.image(asset,"jpg") }
            else if key.hasPrefix("holiday.fir.") || key.hasPrefix("wrap") || key.hasPrefix("prize") { image=HolidayAssets.image(asset,"png") }
            else { image=HolidaySceneFactory.preview(key) }
            if let image { Self.cache.setObject(image,forKey:key as NSString,cost:Int(image.size.width*image.size.height)*4) }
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
            Text(LocalizedStringKey("holiday.family."+String(id/5))).font(.title2.bold())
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
