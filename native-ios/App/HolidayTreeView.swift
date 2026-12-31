import SwiftUI
import SceneKit
import UIKit
import QuartzCore
import os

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

@MainActor struct HolidayTreeView: View {
    let selected:Bool
    @ObservedObject var sceneSession:HolidaySceneSession
    init(selected:Bool,sceneSession:HolidaySceneSession) {
        self.selected=selected;self.sceneSession=sceneSession
        _state=State(initialValue:sceneSession.restoredDesign())
    }
    @State private var visible=false
    @State private var restored=false
    @AppStorage(HolidayTreeState.rotationKey) private var savedRotation=0.0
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

    private var renderingActive:Bool {
        selected && visible && scenePhase == .active && inspection == nil && giftPreview == nil
    }
    private var sceneRequest:HolidaySceneBuildRequest {
        HolidaySceneBuildRequest(state:state,reduceMotion:reduceMotion,active:renderingActive)
    }

    var body: some View {
        ZStack {
            // The room is entirely a photographic video background. No
            // geometry, animated clocks or hard-coded click targets over it.
            Color.black.ignoresSafeArea()
            if let poster=HolidayAssets.image(state.room.rawValue,"jpg") {
                GeometryReader { proxy in
                    Image(uiImage:poster).resizable().scaledToFill()
                        .frame(width:proxy.size.width,height:proxy.size.height).clipped()
                }.ignoresSafeArea().allowsHitTesting(false)
            }
            // The poster and controls are already visible on the first tab
            // frame. Decode one local video only after the isolated CPU scene
            // has been built; no decoder is started on an unvisited tab.
            if sceneSession.scene != nil,selected {
                HolidayMovie(room:state.room,active:renderingActive && sceneSession.entryID>0 && sceneSession.lastRenderedEntry==sceneSession.entryID && !reduceMotion,session:sceneSession.movie)
                    .opacity(reduceMotion ? 0 : 1).ignoresSafeArea().allowsHitTesting(false)
            }
            if let scene=sceneSession.scene,selected {
                HolidaySceneView(scene:scene,reduceMotion:reduceMotion,active:renderingActive,rotation:savedRotation,session:sceneSession,rotationChanged:{ savedRotation=HolidayTreeState.normalizedRotation($0) },openGift:inspectGift,
                                 inspect:{ inspection=HolidayInspection(id:$0) })
                    .ignoresSafeArea()
            }
            if selected && (sceneSession.scene == nil || sceneSession.lastRenderedEntry != sceneSession.entryID) {
                ProgressView().tint(.white).allowsHitTesting(false).accessibilityHidden(true)
            }
            VStack(spacing:10) {
                HStack(spacing:10) {
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy) { panel.toggle() }
                        NativeHaptics.selection()
                    } label: {
                        Image(systemName:panel ? "xmark" : "slider.horizontal.3")
                    }.buttonStyle(HolidayGlassButton()).accessibilityLabel(Text("holiday.custom"))
                    Button {
                        category = .rooms
                        withAnimation(reduceMotion ? nil : .snappy) { panel=true }
                    } label: {
                        HStack(spacing:6) {
                            Image(systemName:"house.fill").font(.caption)
                            Text(LocalizedStringKey(state.room.key)).font(.subheadline.weight(.semibold)).lineLimit(1)
                        }.padding(.horizontal,12).frame(height:44)
                            .background(.ultraThinMaterial,in:Capsule())
                    }.buttonStyle(.plain).accessibilityLabel(Text("holiday.category.rooms"))
                    Spacer(minLength:3)
                    Button { soundEnabled.toggle() } label: {
                        Image(systemName:soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    }.buttonStyle(HolidayGlassButton()).accessibilityLabel(Text("holiday.sound"))
                }.padding(.horizontal,16).padding(.top,8)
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
                .id(category).scrollIndicators(.hidden).frame(maxHeight:250)
            }
                    .padding(14)
                    .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:26))
                    .overlay(RoundedRectangle(cornerRadius:26).strokeBorder(.white.opacity(0.16),lineWidth:1))
                    .padding(.horizontal,10).padding(.bottom,8)
                    .transition(.move(edge:.bottom).combined(with:.opacity))
                }
            }
        }
        .onAppear {
            if !restored { restored=true;let encoded=state.encoded();if saved != encoded {saved=encoded} }
            visible=true
            if selected { sceneSession.beginEntry();sceneSession.posterMounted() }
            updateAudio()
        }
        .task(id:sceneRequest) {
            // SwiftUI may evaluate this body repeatedly; only distinct visual
            // requests enter the single, coalescing background worker.
            sceneSession.request(sceneRequest)
        }
        .onChange(of:selected) { _,isSelected in
            if !isSelected {
                panel=false; inspection=nil; giftPreview=nil
                sceneSession.leaveTab()
            } else { sceneSession.beginEntry();sceneSession.posterMounted() }
            updateAudio()
        }
        .onDisappear {
            visible=false;audio.stop();sceneSession.leaveTab()
        }
        .sheet(item:$inspection) { item in
            reward(item.id,newly:false,wrap:0).presentationDetents([.medium,.large])
        }
        .onChange(of:sceneSession.lastRenderedEntry) { _,_ in updateAudio() }
        .onChange(of:scenePhase) { _,_ in updateAudio() }
        .onChange(of:soundEnabled) { _,_ in updateAudio() }
        .onChange(of:state.room) { _,_ in updateAudio() }
        .sheet(item:$giftPreview) { item in
            giftSheet(item.id)
                .presentationDetents([.medium,.large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of:state) { _, newValue in
            sceneSession.remember(newValue)
            if restored { saved=newValue.encoded() }
        }
        .confirmationDialog("holiday.reset.confirm",isPresented:$reset,titleVisibility:.visible) {
            Button("holiday.reset",role:.destructive) { state.resetDesign();savedRotation=0 }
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
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) {
                ForEach(HolidayRoom.allCases,id:\.self) { room in
                    Button {
                        state.room=room
                        NativeHaptics.selection()
                    } label: {
                        ZStack(alignment:.bottomLeading) {
                            GeometryReader { geometry in
                                if let image=HolidayAssets.image(room.rawValue,"jpg") {
                                    Image(uiImage:image).resizable().scaledToFill()
                                        .frame(width:geometry.size.width,height:geometry.size.height).clipped()
                                } else { Color(uiColor:HolidaySceneFactory.roomColor(room)) }
                            }
                            LinearGradient(colors:[.clear,.black.opacity(0.78)],startPoint:.center,endPoint:.bottom)
                            HStack(alignment:.bottom) {
                                Text(LocalizedStringKey(room.key)).font(.caption.weight(.semibold)).lineLimit(2)
                                Spacer()
                                if state.room == room { Image(systemName:"checkmark.circle.fill").font(.body) }
                            }.foregroundStyle(.white).padding(9)
                        }.frame(height:108).clipShape(RoundedRectangle(cornerRadius:16))
                         .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(state.room == room ? Color.accentColor : .white.opacity(0.15),lineWidth:state.room == room ? 2 : 1))
                    }.buttonStyle(.plain).accessibilityAddTraits(state.room == room ? .isSelected : [])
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
                ForEach(HolidayOrnament.allCases.filter { !$0.legacyBlender && $0.cosmic == cosmicOnly && (!$0.exclusive || state.unlocked.contains($0)) }.sorted { lhs,rhs in
                    (lhs.simReadyModel != nil ? 0 : 1) < (rhs.simReadyModel != nil ? 0 : 1)
                },id:\.self) { item in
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
                    option(item.key,symbol:item == .moon ? "moon.fill" : item == .sun ? "sun.max.fill" : item == .none ? "circle.slash" : item == .glassSphere ? "diamond.fill" : "star.fill",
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
                            }.accessibilityLabel(Text(LocalizedStringKey(HolidayTreeState.prizeKey(id))))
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
        if selected && visible && soundEnabled && scenePhase == .active && sceneSession.lastRenderedEntry==sceneSession.entryID && sceneSession.entryID>0 { audio.play(room:state.room) }
        else { audio.stop() }
    }
}

/// The request is a snapshot of the Codable design, not a mutable SceneKit object.
/// It crosses the worker boundary only by value (all design fields are value types).
fileprivate struct HolidaySceneBuildRequest:Equatable,@unchecked Sendable {
    let state:HolidayTreeState
    let reduceMotion:Bool
    let active:Bool

    func sameGeometry(as other:Self)->Bool {
        state.fir==other.state.fir && state.ornaments==other.state.ornaments &&
        state.lights==other.state.lights && state.topper==other.state.topper &&
        state.gifts==other.state.gifts && state.displayed==other.state.displayed &&
        reduceMotion==other.reduceMotion
    }
}

/// SceneKit scene construction owns the graph exclusively on its worker.
/// After this handoff only main-thread attachment and rendering may access it.
private struct HolidayBuiltScene:@unchecked Sendable { let scene:SCNScene }

/// Owned by the root tab rather than transient SwiftUI/UIKit views. At most
/// one detached build is active and only its latest requested design is shown.
@MainActor final class HolidaySceneSession:ObservableObject {
    @Published private(set) var scene:SCNScene?
    private var design:HolidayTreeState?
    private var installed:HolidaySceneBuildRequest?
    private var pending:HolidaySceneBuildRequest?
    private var building:Task<Void,Never>?
    private var active=false
    // Retain the prepared renderer when SwiftUI removes an inactive tab.
    // It is always paused while detached; no renderer or player at app start.
    var renderer:SCNView?
    private var movieSession:HolidayMovieSession?
    var movie:HolidayMovieSession {
        if let movieSession {return movieSession}
        let session=HolidayMovieSession();movieSession=session;return session
    }

    private let logger=Logger(subsystem:"app.aphelion.sim.native",category:"HolidayPerformance")
    private let signposter=OSSignposter(subsystem:"app.aphelion.sim.native",category:"HolidayPerformance")
    private var entryInterval:OSSignpostIntervalState?
    private var entryStarted:CFTimeInterval?
    private var posterReported=false
    private var entryOpen=false
    private(set) var entryID=0
    @Published private(set) var lastRenderedEntry=0

    func restoredDesign()->HolidayTreeState {
        if let design { return design }
        let restored=HolidayTreeState.restored(from:UserDefaults.standard.data(forKey:HolidayTreeState.storageKey) ?? Data())
        design=restored
        return restored
    }
    func remember(_ state:HolidayTreeState) { design=state }

    func beginEntry() {
        guard !entryOpen else { return }
        entryOpen=true;entryID += 1;posterReported=false
        entryStarted=CACurrentMediaTime()
        entryInterval=signposter.beginInterval("HolidayEntryToFirstRender",id:signposter.makeSignpostID())
        logger.notice("entry=\(self.entryID,privacy:.public) selected cached=\(self.scene != nil,privacy:.public)")
    }

    func posterMounted() {
        guard !posterReported,let start=entryStarted else { return }
        posterReported=true
        let milliseconds=Int((CACurrentMediaTime()-start)*1000)
        logger.notice("entry=\(self.entryID,privacy:.public) poster-mounted ms=\(milliseconds,privacy:.public)")
    }

    func didRenderFirstFrame(_ entry:Int) {
        guard entry==entryID,let start=entryStarted else{return}
        lastRenderedEntry=entry
        let milliseconds=Int((CACurrentMediaTime()-start)*1000)
        logger.notice("entry=\(entry,privacy:.public) first-scene-frame ms=\(milliseconds,privacy:.public)")
        if let entryInterval { signposter.endInterval("HolidayEntryToFirstRender",entryInterval) }
        entryInterval=nil;entryStarted=nil
    }

    func leaveTab() {
        active=false;pending=nil
        renderer?.isPlaying=false;renderer?.rendersContinuously=false;renderer?.scene?.isPaused=true
        movieSession?.pause()
        if let entryInterval { signposter.endInterval("HolidayEntryToFirstRender",entryInterval) }
        entryInterval=nil;entryStarted=nil;entryOpen=false
    }

    fileprivate func request(_ request:HolidaySceneBuildRequest) {
        active=request.active
        guard active else { pending=nil;return }
        pending=request
        advance()
    }

    private func advance() {
        guard active,building==nil,let next=pending else { return }
        if let scene,let installed,next.sameGeometry(as:installed) {
            // Room selection only changes three light values and the studio
            // environment. Collection bookkeeping does not rebuild geometry.
            if next.state.room != installed.state.room {
                HolidaySceneFactory.update(scene,next.state,previous:installed.state,animate:!next.reduceMotion)
                renderer?.setNeedsDisplay()
            }
            self.installed=next;pending=nil
            return
        }
        let started=CACurrentMediaTime()
        let worker=Task.detached(priority:.userInitiated) {
            autoreleasepool {
                HolidayBuiltScene(scene:HolidaySceneFactory.make(next.state,animate:!next.reduceMotion))
            }
        }
        building=Task { [weak self] in
            let result=await worker.value
            guard let self else{return}
            self.building=nil
            let milliseconds=Int((CACurrentMediaTime()-started)*1000)
            self.logger.notice("scene-built off-main ms=\(milliseconds,privacy:.public)")
            if self.active,let latest=self.pending,latest.sameGeometry(as:next) {
                if latest.state.room != next.state.room {
                    HolidaySceneFactory.update(result.scene,latest.state,previous:next.state,animate:!latest.reduceMotion)
                }
                result.scene.isPaused=true
                self.installed=latest;self.pending=nil;self.scene=result.scene
            } else if !self.active,self.scene==nil {
                // A completed first build can be reused if the user switched
                // away during loading; no new background work starts offscreen.
                result.scene.isPaused=true
                self.installed=next;self.scene=result.scene
            }
            self.advance()
        }
    }
}

@MainActor private struct HolidaySceneView: UIViewRepresentable {
    let scene:SCNScene
    var reduceMotion:Bool
    var active:Bool
    var rotation:Double
    let session:HolidaySceneSession
    var rotationChanged:(Double)->Void
    var openGift:(Int)->Void
    var inspect:(Int)->Void
    func makeCoordinator()->Coordinator { Coordinator(openGift:openGift,rotation:rotation) }

    func makeUIView(context:Context)->SCNView {
        // Reuse a renderer only after SwiftUI detached its old parent; never
        // graft a still-mounted UIKit view into a new representable.
        let view:SCNView
        if let existing=session.renderer,existing.superview==nil { view=existing }
        else { view=SCNView();session.renderer=view }
        view.antialiasingMode = .multisampling2X
        view.preferredFramesPerSecond=ProcessInfo.processInfo.isLowPowerModeEnabled ? 30 : 60
        view.allowsCameraControl=false
        view.autoenablesDefaultLighting=false
        view.backgroundColor = .clear;view.isOpaque=false
        view.rendersContinuously=false;view.isPlaying=false
        let pan=UIPanGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.pan(_:)))
        view.addGestureRecognizer(pan)
        let tap=UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.tap(_:)))
        tap.require(toFail:pan);view.addGestureRecognizer(tap)
        context.coordinator.gestures=[pan,tap]
        context.coordinator.view=view
        return view
    }

    func updateUIView(_ view:SCNView,context:Context) {
        let coordinator=context.coordinator
        coordinator.openGift=openGift;coordinator.inspect=inspect;coordinator.rotationChanged=rotationChanged
        coordinator.session=session
        coordinator.active=active
        coordinator.previousMotion=reduceMotion
        coordinator.requestedScene=scene
        if !coordinator.dragging { coordinator.rotation=Float(HolidayTreeState.normalizedRotation(rotation)) }
        coordinator.prepareLatestScene(view)
        coordinator.applyPlayback(view)
    }

    static func dismantleUIView(_ view:SCNView,coordinator:Coordinator) {
        coordinator.requestedScene=nil;coordinator.preparingScene=nil
        coordinator.active=false;view.delegate=nil
        coordinator.clearFrameTicket()
        for gesture in coordinator.gestures { view.removeGestureRecognizer(gesture) }
        view.rendersContinuously=false;view.isPlaying=false;view.scene?.isPaused=true
        // Keep the scene and its prepared GPU resources for a normal return.
    }

    final class Coordinator:NSObject,SCNSceneRendererDelegate {
        weak var view:SCNView?
        weak var session:HolidaySceneSession?
        var requestedScene:SCNScene?
        var preparingScene:SCNScene?
        var active=false
        var gestures:[UIGestureRecognizer]=[]
        private var wasActive=false
        private var lastRotation:Float?
        private var lastScene:SCNScene?
        private var armedEntry=0
        private let frameLock=NSLock()
        private var frameTicket:Int?

        @MainActor func prepareLatestScene(_ view:SCNView) {
            guard preparingScene==nil,let next=requestedScene,view.scene !== next else{return}
            preparingScene=next
            // SceneKit uploads asynchronously. Keep the current graph or
            // poster visible, and coalesce newer edits behind this one job.
            view.prepare([next]) { [weak self,weak view] _ in
                DispatchQueue.main.async {
                    guard let self,let view,self.preparingScene === next else{return}
                    self.preparingScene=nil
                    if self.requestedScene === next {
                        view.scene=next
                        view.pointOfView=next.rootNode.childNode(withName:"holiday.camera",recursively:false)
                        self.applyPlayback(view)
                        view.setNeedsDisplay()
                    }
                    self.prepareLatestScene(view)
                }
            }
        }

        @MainActor func applyPlayback(_ view:SCNView) {
            let changed=lastScene !== view.scene || lastRotation != rotation || wasActive != active
            if !dragging,changed {
                view.scene?.rootNode.childNode(withName:"holiday.fir",recursively:false)?.eulerAngles.y=rotation
            }
            let playing=active && view.scene != nil
            view.scene?.isPaused = !playing
            view.preferredFramesPerSecond=ProcessInfo.processInfo.isLowPowerModeEnabled ? 30 : 60
            view.isPlaying=playing
            view.rendersContinuously=playing && previousMotion != true
            if playing,let session,session.entryID != armedEntry,session.lastRenderedEntry != session.entryID {
                armedEntry=session.entryID
                frameLock.lock();frameTicket=armedEntry;frameLock.unlock()
                view.delegate=self
                view.setNeedsDisplay()
            } else if playing,changed { view.setNeedsDisplay() }
            wasActive=active;lastRotation=rotation;lastScene=view.scene
        }

        func clearFrameTicket() {
            frameLock.lock();frameTicket=nil;frameLock.unlock()
        }

        // Actual SceneKit rendering callback; no timer or synthetic FPS
        // estimate. The delegate is removed immediately after the first frame.
        func renderer(_ renderer:any SCNSceneRenderer,didRenderScene scene:SCNScene,atTime time:TimeInterval) {
            frameLock.lock();let ticket=frameTicket;frameTicket=nil;frameLock.unlock()
            guard let ticket else{return}
            DispatchQueue.main.async { [weak self] in
                guard let self,self.armedEntry==ticket else{return}
                self.view?.delegate=nil
                self.session?.didRenderFirstFrame(ticket)
            }
        }
        var inspect:((Int)->Void)?
        var rotationChanged:((Double)->Void)?
        var previousMotion:Bool?
        var rotation:Float
        var dragging=false
        var openGift:(Int)->Void
        init(openGift:@escaping (Int)->Void,rotation:Double) { self.openGift=openGift;self.rotation=Float(HolidayTreeState.normalizedRotation(rotation)) }

        @objc func pan(_ gesture:UIPanGestureRecognizer) {
            guard let view=view,let fir=view.scene?.rootNode.childNode(withName:"holiday.fir",recursively:false) else { return }
            switch gesture.state {
            case .began:
                dragging=true;fir.removeAction(forKey:"holiday.sway");fir.eulerAngles.z=0
            case .changed:
                rotation += Float(gesture.translation(in:view).x)*0.009
                rotation.formTruncatingRemainder(dividingBy:2*Float.pi)
                fir.eulerAngles.y=rotation
                gesture.setTranslation(.zero,in:view)
                view.setNeedsDisplay()
            case .ended,.cancelled,.failed:
                dragging=false;rotationChanged?(Double(rotation))
            default:break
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

        }
    }
}
