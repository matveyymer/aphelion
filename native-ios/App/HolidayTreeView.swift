import SwiftUI
import SceneKit
import UIKit

private enum HolidayCategory: String, CaseIterable {
    case trees, rooms, ornaments, lights, toppers, gifts
    var key: String { "holiday.category." + rawValue }
    var symbol: String {
        switch self {
        case .trees: return "HolidayEvergreen"
        case .rooms: return "house.fill"
        case .ornaments: return "sparkles"
        case .lights: return "lightbulb.fill"
        case .toppers: return "star.fill"
        case .gifts: return "gift.fill"
        }
    }
}

private struct HolidayGiftPreview: Identifiable {
    var id:Int
}

private struct HolidayGlassButton:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.headline).frame(width:44,height:44)
            .background(.ultraThinMaterial,in:Circle()).scaleEffect(configuration.isPressed ? 0.92 : 1)
    }
}

struct HolidayTreeView: View {
    @State private var visible=false
    @State private var panel=false
    @State private var inspection:HolidayInspection?
    @State private var revealing:Int?
    private func reward(_ id:Int,newly:Bool,wrap:Int)->some View {
        HolidayRewardView(id:id,active:scenePhase == .active,newlyOpened:newly,wrap:wrap,placed:state.displayed.contains(id)) { state.toggleDisplay(id) }
    }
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
        ZStack {
            HolidayMovie(room:state.room,active:visible && scenePhase == .active && !reduceMotion)
                .ignoresSafeArea().allowsHitTesting(false)
            if reduceMotion,let poster=HolidayAssets.image(state.room.rawValue,"jpg") {
                GeometryReader { proxy in
                    Image(uiImage:poster).resizable().scaledToFill()
                        .frame(width:proxy.size.width,height:proxy.size.height).clipped()
                }.ignoresSafeArea().allowsHitTesting(false)
            }
            HolidaySceneView(state:state,reduceMotion:reduceMotion,active:visible && scenePhase == .active,openGift:inspectGift,
                             roomTap:{ fire in if soundEnabled { audio.accent(fire:fire) } },
                             inspect:{ inspection=HolidayInspection(id:$0) })
                .ignoresSafeArea()
            VStack {
                HStack {
                    Button { soundEnabled.toggle() } label: {
                        Image(systemName:soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    }.accessibilityLabel(Text("holiday.sound"))
                    Spacer()
                    Button { withAnimation(reduceMotion ? nil : .snappy) { panel.toggle() } } label: {
                        Image(systemName:panel ? "xmark" : "slider.horizontal.3")
                    }.accessibilityLabel(Text("holiday.custom"))
                }.buttonStyle(HolidayGlassButton()).padding(.horizontal,16).padding(.top,6)
                Spacer()
                if panel {
                    VStack(spacing:10) {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(HolidayCategory.allCases,id:\.self) { item in
                            Button {
                                category=item
                                NativeHaptics.selection()
                            } label: {
                                Label { Text(LocalizedStringKey(item.key)) } icon: {
                                    if item == .trees { Image("HolidayEvergreen").renderingMode(.template) }
                                    else { Image(systemName:item.symbol) }
                                }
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
                .frame(height:42)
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
                .scrollIndicators(.hidden).frame(height:212)
            }
                    .padding(14).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:26))
                    .padding(.horizontal,10).padding(.bottom,8)
                    .transition(.move(edge:.bottom).combined(with:.opacity))
                }
            }
        }
        .onAppear { state=HolidayTreeState.restored(from:saved); visible=true;updateAudio() }
        .onDisappear { visible=false;audio.stop() }
        .sheet(item:$inspection) { item in
            reward(item.id,newly:false,wrap:0)
        }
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
            Button("holiday.reset",role:.destructive) { state.resetDesign() }
            Button("settings.cancel",role:.cancel) {}
        }
    }

    @ViewBuilder private var controls: some View {
        switch category {
        case .trees:
            heading("holiday.category.trees", count:HolidayFir.allCases.count)
            optionsGrid {
                ForEach(HolidayFir.allCases,id:\.self) { fir in
                    option(fir.key,symbol:"HolidayEvergreen",tint:Color(uiColor:HolidaySceneFactory.firColor(fir)),selected:state.fir == fir) {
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
        case .toppers:
            heading("holiday.topper",count:HolidayTopper.allCases.count)
            optionsGrid {
                ForEach(HolidayTopper.allCases,id:\.self) { item in
                    option(item.key,symbol:item == .moon ? "moon.fill" : item == .sun ? "sun.max.fill" : item == .none ? "circle.slash" : "star.fill",
                           tint:.yellow,selected:state.topper == item) { state.topper=item }
                }
            }
        case .gifts:
            if !state.collection.isEmpty {
                heading("holiday.collection",count:state.collection.count)
                ScrollView(.horizontal,showsIndicators:false) {
                    LazyHStack {
                        ForEach(state.collection,id:\.self) { id in
                            Button { inspection=HolidayInspection(id:id) } label: {
                                HolidayThumbnail(key:"prize"+String(id),symbol:"gift.fill").frame(width:72)
                            }.accessibilityLabel(Text(LocalizedStringKey("holiday.family."+String(id/5))))
                        }
                    }
                }.frame(height:72)
            }
            heading("holiday.category.gifts",count:state.gifts.count)
            optionsGrid {
                ForEach(HolidayGiftStyle.allCases,id:\.self) { item in
                    option(item.key,symbol:"gift.fill",tint:Color(uiColor:HolidaySceneFactory.giftColor(item)),selected:false) {
                        _=state.addGift(item)
                    }.disabled(state.gifts.count >= HolidayTreeState.maximumGifts)
                }
            }
            heading("holiday.packages",count:HolidayTreeState.prizeCount)
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack {
                    ForEach(0..<HolidayTreeState.prizeCount,id:\.self) { i in
                        Button {
                            let styles=HolidayGiftStyle.allCases
                            _=state.addGift(styles[i%styles.count],wrap:i)
                        } label: {
                            VStack {
                                HolidayThumbnail(key:"wrap"+String(i),symbol:"gift.fill")
                                Text(LocalizedStringKey("holiday.rarity."+String(HolidayTreeState.rarity(i)))).font(.caption2)
                            }.frame(width:90)
                        }.disabled(state.gifts.count>=HolidayTreeState.maximumGifts)
                    }
                }
            }.frame(height:90)
            ForEach(Array(state.gifts.enumerated()),id:\.offset) { entry in
                let i=entry.offset, gift=entry.element
                HStack {
                    Label(LocalizedStringKey(gift.style.key),systemImage:gift.opened ? "sparkle" : "gift.fill")
                    Spacer()
                    if !gift.opened || gift.prizeID != nil {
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
                HolidayThumbnail(key:key,symbol:symbol)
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
        revealing=nil
        giftPreview=HolidayGiftPreview(id:index)
        NativeHaptics.selection()
    }

    @ViewBuilder private func giftSheet(_ index:Int)->some View {
        if state.gifts.indices.contains(index) {
            let gift=state.gifts[index]
            if gift.opened,let id=gift.prizeID { reward(id,newly:revealing==index,wrap:gift.wrapID ?? 0) } else {
            TimelineView(.periodic(from:.now,by:30)) { timeline in
                VStack(spacing:14) {
                    if !gift.opened { HolidayThumbnail(key:"wrap"+String(gift.wrapID ?? 0),symbol:"gift.fill");Text(LocalizedStringKey("holiday.rarity."+String(HolidayTreeState.rarity(gift.wrapID ?? 0)))) }
                    if gift.opened {
                    Image(systemName:gift.opened ? gift.reward.symbol : "gift.fill")
                        .font(.system(size:68,weight:.semibold))
                        .foregroundStyle(Color(uiColor:gift.opened ? HolidaySceneFactory.ornamentColor(gift.reward) : HolidaySceneFactory.giftColor(gift.style)).gradient)
                    }
                    Text(LocalizedStringKey(gift.opened ? gift.reward.key : gift.style.key)).font(.title2.bold())
                    if gift.opened {
                        Text("holiday.reward").foregroundStyle(.secondary)
                    } else {
                        Label { Text(gift.unlockAt,style:.date) } icon: { Image(systemName:"calendar") }
                            .foregroundStyle(.secondary)
                        Text("holiday.locked.hint").font(.footnote).foregroundStyle(.secondary)
                        Button("holiday.open") {
                            if state.openGift(at:index) != nil { revealing=index;NativeHaptics.selection() }
                        }.buttonStyle(.borderedProminent).disabled(!gift.canOpen(at:timeline.date))
                    }
                }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }
    }

    }
    private func updateAudio() {
        if visible && soundEnabled && scenePhase == .active { audio.play(room:state.room) }
        else { audio.stop() }
    }
}

private struct HolidaySceneView: UIViewRepresentable {
    var state: HolidayTreeState
    var reduceMotion: Bool
    var active: Bool
    var openGift:(Int)->Void

    var roomTap:(Bool)->Void
    var inspect:(Int)->Void
    func makeCoordinator()->Coordinator { Coordinator(openGift:openGift) }

    func makeUIView(context:Context)->SCNView {
        let view=SCNView()
        view.antialiasingMode = .multisampling2X
        view.preferredFramesPerSecond=60
        view.allowsCameraControl=false
        view.backgroundColor = .clear;view.isOpaque=false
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
        coordinator.roomTap=roomTap;coordinator.inspect=inspect
        if let scene=view.scene {
            if coordinator.previous != state || coordinator.previousMotion != reduceMotion {
                HolidaySceneFactory.update(scene,state,previous:coordinator.previousMotion == reduceMotion ? coordinator.previous : nil,animate:!reduceMotion)
            }
        } else {
            let scene=HolidaySceneFactory.make(state,animate:!reduceMotion)
            view.scene=scene
            view.pointOfView=scene.rootNode.childNode(withName:"holiday.camera",recursively:false)
        }
        coordinator.previous=state;coordinator.previousMotion=reduceMotion
        view.scene?.isPaused = !active
        view.isPlaying=active && !reduceMotion
    }

    static func dismantleUIView(_ view:SCNView,coordinator:Coordinator) {
        view.isPlaying=false
        view.scene=nil
    }

    final class Coordinator:NSObject {
        weak var view: SCNView?
        var roomTap:((Bool)->Void)?
        var inspect:((Int)->Void)?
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
                    if let name=current.name,name.hasPrefix("prize."),let id=Int(name.dropFirst(6)){inspect?(id);return}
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
            let p=gesture.location(in:view), size=view.bounds.size
            let factor=max(size.width/1080,size.height/1920)
            guard factor>0,let room=previous?.room else {return}
            let x=(p.x-size.width/2)/factor+540,y=(p.y-size.height/2)/factor+960
            let mirrored=[HolidayRoom.classic,.scandinavian,.library,.observatory].contains(room)
            let u=mirrored ? 1080-x : x
            if u<328 && (1090...1380).contains(y) {roomTap?(true);NativeHaptics.selection()}
            else if u>620 && (465...1030).contains(y) {roomTap?(false);NativeHaptics.selection()}
        }
    }
}
