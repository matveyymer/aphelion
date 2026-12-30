import SwiftUI
import SceneKit
import UIKit

private enum HolidayCategory: String, CaseIterable {
    case trees, rooms, ornaments, lights, gifts
    var key: String { "holiday.category." + rawValue }
    var symbol: String {
        switch self {
        case .trees: return "tree.fill"
        case .rooms: return "house.fill"
        case .ornaments: return "sparkles"
        case .lights: return "lightbulb.fill"
        case .gifts: return "gift.fill"
        }
    }
}

private struct HolidayGiftPreview: Identifiable {
    var id:Int
}

struct HolidayTreeView: View {
    @AppStorage(HolidayTreeState.storageKey) private var saved=Data()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("holiday.room.sound") private var soundEnabled=true
    @StateObject private var audio=HolidayRoomAudio()
    @State private var giftPreview: HolidayGiftPreview?
    @State private var state=HolidayTreeState()
    @State private var category: HolidayCategory = .trees
    @State private var cosmicOnly=false
    @State private var reset=false

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing:10) {
                ZStack(alignment:.topLeading) {
                    HolidaySceneView(state:state,reduceMotion:reduceMotion,active:scenePhase == .active,openGift:inspectGift)
                        .frame(height:max(260,min(440,geometry.size.height*0.55)))
                        .clipShape(RoundedRectangle(cornerRadius:24))
                    VStack(alignment:.leading,spacing:5) {
                        Text(LocalizedStringKey(state.room.key)).font(.headline)
                        Label("\(state.ornaments.count)/\(HolidayTreeState.maximumOrnaments)",systemImage:"sparkles")
                            .font(.caption.monospacedDigit())
                    }
                    .padding(12)
                    .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:16))
                    .padding(12)
                    .allowsHitTesting(false)
                    VStack { HStack { Spacer(); Button { soundEnabled.toggle() } label: { Image(systemName:soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill").font(.headline).padding(12).background(.ultraThinMaterial,in:Circle()) }.buttonStyle(.plain).accessibilityLabel(Text("holiday.sound")) }; Spacer() }.padding(12)
                }
                Text("holiday.hint").font(.caption2).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(HolidayCategory.allCases,id:\.self) { item in
                            Button {
                                category=item
                                NativeHaptics.selection()
                            } label: {
                                Label(LocalizedStringKey(item.key),systemImage:item.symbol)
                                    .font(.subheadline.weight(.medium))
                                    .padding(.vertical,9).padding(.horizontal,12)
                                    .background(category == item ? Color.accentColor.opacity(0.26) : Color.primary.opacity(0.07),
                                                in:Capsule())
                                    .overlay { if category == item { Capsule().strokeBorder(Color.accentColor,lineWidth:1) } }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(category == item ? .isSelected : [])
                        }
                    }
                }
                ScrollView {
                    VStack(alignment:.leading,spacing:10) {
                        controls
                        Button("holiday.reset",role:.destructive) { reset=true }
                            .font(.footnote)
                            .padding(.top,12)
                    }
                    .frame(maxWidth:.infinity,alignment:.leading)
                    .padding(.bottom,10)
                }
                .scrollIndicators(.hidden)
            }
            .padding(.horizontal,14)
            .padding(.top,6)
        }
        .background(Color.black.opacity(0.025))
        .onAppear { state=HolidayTreeState.restored(from:saved); updateAudio() }
        .onDisappear { audio.stop() }
        .onChange(of:scenePhase) { _,_ in updateAudio() }
        .onChange(of:soundEnabled) { _,_ in updateAudio() }
        .onChange(of:state.room) { _,_ in updateAudio() }
        .sheet(item:$giftPreview) { item in
            giftSheet(item.id)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .onChange(of:state) { _, newValue in saved=newValue.encoded() }
        .confirmationDialog("holiday.reset.confirm",isPresented:$reset,titleVisibility:.visible) {
            Button("holiday.reset",role:.destructive) { state=HolidayTreeState() }
            Button("settings.cancel",role:.cancel) {}
        }
    }

    @ViewBuilder private var controls: some View {
        switch category {
        case .trees:
            heading("holiday.category.trees", count:HolidayFir.allCases.count)
            optionsGrid {
                ForEach(HolidayFir.allCases,id:\.self) { fir in
                    option(fir.key,symbol:"tree.fill",tint:Color(uiColor:HolidaySceneFactory.firColor(fir)),selected:state.fir == fir) {
                        state.fir=fir
                    }
                }
            }
        case .rooms:
            heading("holiday.category.rooms",count:HolidayRoom.allCases.count)
            optionsGrid {
                ForEach(HolidayRoom.allCases,id:\.self) { room in
                    option(room.key,symbol:"house.fill",tint:Color(uiColor:HolidaySceneFactory.roomColor(room)),selected:state.room == room) {
                        state.room=room
                    }
                }
            }
        case .ornaments:
            Picker("holiday.category.ornaments",selection:$cosmicOnly) {
                Text("holiday.ordinary").tag(false)
                Text("holiday.cosmic").tag(true)
            }.pickerStyle(.segmented)
            HStack {
                heading("holiday.category.ornaments",count:state.ornaments.count)
                Spacer()
                Button { state.removeLastOrnament() } label: { Image(systemName:"arrow.uturn.backward") }
                    .disabled(state.ornaments.isEmpty)
                    .accessibilityLabel(Text("holiday.undo"))
            }
            optionsGrid {
                ForEach(HolidayOrnament.allCases.filter { $0.cosmic == cosmicOnly && (!$0.exclusive || state.unlocked.contains($0)) },id:\.self) { item in
                    option(item.key,symbol:item.symbol,tint:Color(uiColor:HolidaySceneFactory.ornamentColor(item)),selected:false) {
                        _=state.add(item)
                    }.disabled(state.ornaments.count >= HolidayTreeState.maximumOrnaments)
                }
            }
            if !state.ornaments.isEmpty {
                Button("holiday.clearOrnaments",role:.destructive) { state.clearOrnaments() }.font(.footnote)
            }
        case .lights:
            heading("holiday.garland",count:HolidayLights.allCases.count)
            optionsGrid {
                ForEach(HolidayLights.allCases,id:\.self) { item in
                    option(item.key,symbol:item == .none ? "lightbulb.slash" : "lightbulb.fill",
                           tint:Color(uiColor:HolidaySceneFactory.lightColor(item,index:0)),selected:state.lights == item) {
                        state.lights=item
                    }
                }
            }
            heading("holiday.topper",count:HolidayTopper.allCases.count)
            optionsGrid {
                ForEach(HolidayTopper.allCases,id:\.self) { item in
                    option(item.key,symbol:item == .moon ? "moon.fill" : item == .sun ? "sun.max.fill" : item == .none ? "circle.slash" : "star.fill",
                           tint:.yellow,selected:state.topper == item) { state.topper=item }
                }
            }
        case .gifts:
            heading("holiday.category.gifts",count:state.gifts.count)
            optionsGrid {
                ForEach(HolidayGiftStyle.allCases,id:\.self) { item in
                    option(item.key,symbol:"gift.fill",tint:Color(uiColor:HolidaySceneFactory.giftColor(item)),selected:false) {
                        _=state.addGift(item)
                    }.disabled(state.gifts.count >= HolidayTreeState.maximumGifts)
                }
            }
            ForEach(Array(state.gifts.enumerated()),id:\.offset) { entry in
                let i=entry.offset, gift=entry.element
                HStack {
                    Label(LocalizedStringKey(gift.style.key),systemImage:gift.opened ? "sparkle" : "gift.fill")
                    Spacer()
                    if !gift.opened {
                        Button("holiday.inspect") { inspectGift(i) }.buttonStyle(.bordered)
                    }
                    Button(role:.destructive) { state.removeGift(at:i) } label: { Image(systemName:"trash") }
                        .buttonStyle(.bordered)
                        .accessibilityLabel(Text("holiday.removeGift"))
                }.font(.subheadline)
            }
        }
    }

    private func heading(_ key: String,count:Int) -> some View {
        HStack {
            Text(LocalizedStringKey(key)).font(.headline)
            Text(String(count)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    private func optionsGrid<Content:View>(@ViewBuilder content:()->Content) -> some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:100),spacing:8)],spacing:8,content:content)
    }

    private func option(_ key:String,symbol:String,tint:Color,selected:Bool,action:@escaping ()->Void) -> some View {
        Button {
            action()
            NativeHaptics.selection()
        } label: {
            VStack(spacing:7) {
                Image(systemName:symbol).font(.system(size:29,weight:.semibold))
                    .foregroundStyle(tint.gradient)
                Text(LocalizedStringKey(key))
                    .font(.caption.weight(.medium)).lineLimit(2)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
            }
            .padding(8)
            .frame(maxWidth:.infinity,minHeight:74)
            .background(.thinMaterial,in:RoundedRectangle(cornerRadius:14))
            .overlay {
                if selected { RoundedRectangle(cornerRadius:14).strokeBorder(Color.accentColor,lineWidth:2) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func inspectGift(_ index:Int) {
        guard state.gifts.indices.contains(index) else { return }
        giftPreview=HolidayGiftPreview(id:index)
        NativeHaptics.selection()
    }

    @ViewBuilder private func giftSheet(_ index:Int)->some View {
        if state.gifts.indices.contains(index) {
            let gift=state.gifts[index]
            TimelineView(.periodic(from:.now,by:30)) { timeline in
                VStack(spacing:14) {
                    Image(systemName:gift.opened ? gift.reward.symbol : "gift.fill")
                        .font(.system(size:68,weight:.semibold))
                        .foregroundStyle(Color(uiColor:gift.opened ? HolidaySceneFactory.ornamentColor(gift.reward) : HolidaySceneFactory.giftColor(gift.style)).gradient)
                    Text(LocalizedStringKey(gift.opened ? gift.reward.key : gift.style.key)).font(.title2.bold())
                    if gift.opened {
                        Text("holiday.reward").foregroundStyle(.secondary)
                    } else {
                        Label { Text(gift.unlockAt,style:.date) } icon: { Image(systemName:"calendar") }
                            .foregroundStyle(.secondary)
                        Text("holiday.locked.hint").font(.footnote).foregroundStyle(.secondary)
                        Button("holiday.open") {
                            if state.openGift(at:index) != nil { NativeHaptics.selection() }
                        }.buttonStyle(.borderedProminent).disabled(!gift.canOpen(at:timeline.date))
                    }
                }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }
    }

    private func updateAudio() {
        if soundEnabled && scenePhase == .active { audio.play(room:state.room) }
        else { audio.stop() }
    }
}

private struct HolidaySceneView: UIViewRepresentable {
    var state: HolidayTreeState
    var reduceMotion: Bool
    var active: Bool
    var openGift:(Int)->Void

    func makeCoordinator()->Coordinator { Coordinator(openGift:openGift) }

    func makeUIView(context:Context)->SCNView {
        let view=SCNView()
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond=30
        view.allowsCameraControl=false
        view.backgroundColor = .black
        view.rendersContinuously=false
        let pan=UIPanGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.pan(_:)))
        view.addGestureRecognizer(pan)
        let tap=UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.tap(_:)))
        view.addGestureRecognizer(tap)
        context.coordinator.view=view
        return view
    }

    func updateUIView(_ view:SCNView,context:Context) {
        let coordinator=context.coordinator
        coordinator.openGift=openGift
        if coordinator.previous != state || coordinator.previousMotion != reduceMotion {
            let scene=HolidaySceneFactory.make(state,animate:!reduceMotion)
            scene.rootNode.childNode(withName:"holiday.fir",recursively:false)?.eulerAngles.y=coordinator.rotation
            view.scene=scene
            view.pointOfView=scene.rootNode.childNode(withName:"holiday.camera",recursively:false)
            coordinator.previous=state
            coordinator.previousMotion=reduceMotion
        }
        view.isPlaying=active && !reduceMotion
    }

    static func dismantleUIView(_ view:SCNView,coordinator:Coordinator) {
        view.isPlaying=false
        view.scene=nil
    }

    final class Coordinator:NSObject {
        weak var view: SCNView?
        var previous: HolidayTreeState?
        var previousMotion: Bool?
        var rotation: Float=0
        var openGift:(Int)->Void
        init(openGift:@escaping (Int)->Void) { self.openGift=openGift }

        @objc func pan(_ gesture:UIPanGestureRecognizer) {
            guard let view=view,
                  let fir=view.scene?.rootNode.childNode(withName:"holiday.fir",recursively:false) else { return }
            if gesture.state == .changed {
                rotation += Float(gesture.translation(in:view).x)*0.009
                rotation.formTruncatingRemainder(dividingBy:2*Float.pi)
                fir.eulerAngles.y=rotation
                gesture.setTranslation(.zero,in:view)
            }
        }

        @MainActor @objc func tap(_ gesture:UITapGestureRecognizer) {
            guard let view=view else { return }
            let hits=view.hitTest(gesture.location(in:view),options:nil)
            for hit in hits.prefix(1) {
                var node: SCNNode?=hit.node
                while let current=node {
                    if let name=current.name,name.hasPrefix("holiday.gift."),
                       let index=Int(name.dropFirst("holiday.gift.".count)) {
                        openGift(index)
                        return
                    }
                    if current.name == "holiday.fir" {
                        if previousMotion != true {
                            current.removeAction(forKey:"holiday.sway")
                            let a=SCNAction.rotateTo(x:0,y:CGFloat(rotation),z:0.045,duration:0.20,usesShortestUnitArc:true)
                            let b=SCNAction.rotateTo(x:0,y:CGFloat(rotation),z:-0.035,duration:0.30,usesShortestUnitArc:true)
                            let c=SCNAction.rotateTo(x:0,y:CGFloat(rotation),z:0,duration:0.26,usesShortestUnitArc:true)
                            current.runAction(.sequence([a,b,c]),forKey:"holiday.sway")
                            if let toys=current.childNode(withName:"holiday.ornaments",recursively:false) {
                                for toy in toys.childNodes {
                                    toy.runAction(.sequence([.rotateBy(x:0,y:0,z:0.16,duration:0.18),.rotateBy(x:0,y:0,z:-0.25,duration:0.26),.rotateBy(x:0,y:0,z:0.09,duration:0.22)]),forKey:"holiday.toySwing")
                                }
                            }
                        }
                        NativeHaptics.selection()
                        return
                    }
                    node=current.parent
                }
            }
        }
    }
}
