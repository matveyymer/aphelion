import SwiftUI
import Combine

@main
struct AphelionNativeApp: App {
    @AppStorage(FirstLaunchPreferences.languageKey) private var language="ru"
    @AppStorage(AphelionAccent.preferenceKey) private var accent="system"
    @AppStorage(AphelionTheme.preferenceKey) private var theme=AphelionTheme.defaultValue
    @AppStorage(WallpaperStore.enabledKey) private var wallpaperEnabled=false
    @AppStorage(WallpaperStore.revisionKey) private var wallpaperRevision=""
    @AppStorage(WallpaperStore.adaptiveKey) private var wallpaperAdaptive=true
    @AppStorage(WallpaperStore.brightnessKey) private var wallpaperBrightness=0.0
    private var effectiveScheme: ColorScheme? {
        if wallpaperEnabled && wallpaperAdaptive && !wallpaperRevision.isEmpty {
            return wallpaperBrightness >= 0.60 ? .light : .dark
        }
        return (AphelionTheme(rawValue:theme) ?? .dark).scheme
    }
    var body: some Scene {
        WindowGroup {
            RootView().modifier(WallpaperPlaybackHost())
                .preferredColorScheme(effectiveScheme)
                .tint((AphelionAccent(rawValue:accent) ?? .system).color)
                .environment(\.locale,Locale(identifier:language))
        }
    }
}

enum MapSheet: String, Identifiable {
    case search, details, eclipses, date, trip
    var id: String { rawValue }
}

private enum MainPage: Hashable {
    case space, sky, simulations, holiday, settings
}

struct RootView: View {
    @StateObject private var model=SolarModel()
    @StateObject private var dockSnow=DockSnowSession()
    @AppStorage(DockSnowSession.preferenceKey) private var dockSnowEnabled=true
    @AppStorage(HolidayTreeState.enabledKey) private var holidayEnabled=true
    @StateObject private var camera=MapCamera()
    @StateObject private var liveActivities=EclipseActivityController()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mapSheet: MapSheet?
    @State private var pendingBodyLink: String?
    @State private var eventJumpFailed=false
    @State private var pendingSetupRoute: SystemSurfaceRoute?
    @AppStorage(FirstLaunchPreferences.completedKey) private var setupComplete=false
    @State private var page: MainPage = .space
    @State private var holidayVisited=false
    @StateObject private var holidayScene=HolidaySceneSession()
    @State private var hideUI=false
    @AppStorage(FirstLaunchPreferences.frameRateKey) private var mapFPS=30
    private let timer=Timer.publish(every:MapPlayback.wallInterval,on:.main,in:.common).autoconnect()

    var body:some View {
        Group {
            if setupComplete {
                workspace
            } else {
                FirstLaunchView(onFinish:finishSetup)
            }
        }
        .onOpenURL(perform:openSystemSurface)
        .alert("event.jump.failed",isPresented:$eventJumpFailed) {
            Button("Готово",role:.cancel) {}
        } message: {
            Text("event.jump.recovery")
        }
    }

    private var tabSelection:Binding<MainPage> {
        Binding(get:{page},set:{ next in
            guard next != page else {return}
            if next == .holiday { holidayScene.beginEntry();holidayVisited=true }
            else if page == .holiday { holidayScene.leaveTab() }
            page=next
            NativeHaptics.control()
        })
    }

    @State private var searchedBodyDetails:Catalog.Body?

    private var workspace:some View {
        TabView(selection:tabSelection) {
            Tab("Космос",systemImage:"globe.americas",value:MainPage.space) {
                SolarMap(model:model,camera:camera,hideUI:$hideUI) { sheet in
                    searchedBodyDetails=nil
                    mapSheet=sheet
                }
                .transition(.identity)
            }
            Tab("skyAR.tab",systemImage:"camera.viewfinder",value:MainPage.sky) {
                if page == .sky {
                    SkyARTab(model:model)
                } else {
                    Color.black.ignoresSafeArea()
                }
            }
            Tab("Симуляции",systemImage:"sparkles",value:MainPage.simulations) {
                SimulationMenu()
            }
            if holidayEnabled {
                Tab("holiday.title",image:"HolidayEvergreen",value:MainPage.holiday) {
                    if holidayVisited || page == .holiday { HolidayTreeView(selected:page == .holiday,sceneSession:holidayScene) }
                    else { Color.clear }
                }
            }
            Tab("Настройки",systemImage:"gearshape",value:MainPage.settings) {
                PhysicsSettings(model:model,liveActivities:liveActivities,openEvent:openEvent,openSkyAR:openSkyAR)
            }
        }
        .onChange(of:page) { previous,next in
            if next == .holiday { holidayScene.beginEntry();holidayVisited=true }
            else if previous == .holiday { holidayScene.leaveTab() }
        }
        .overlay {
            DockSnowOverlay(session:dockSnow,active:dockSnowEnabled && !reduceMotion &&
                            scenePhase == .active && mapSheet == nil &&
                            !(page == .space && hideUI))
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .sheet(item:$mapSheet) { sheet in
            switch sheet {
            case .search:
                CatalogSearchSheet(index:model.searchIndex) { body in
                    NativeHaptics.selection()
                    hideUI=false
                    if body.mode=="track",model.positions[body.id]==nil {
                        // Show the standard card without changing the map time.
                        searchedBodyDetails=body
                        mapSheet = .details
                    } else {
                        mapSheet=nil
                        camera.fly(to:body)
                    }
                }
                // Keep one height so opening the keyboard cannot also expand the sheet.
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            case .details:
                if let body=searchedBodyDetails ?? model.body(camera.selected) {
                    BodyDetails(object:body,model:model)
                }
            case .date:
                TimeJumpView(model:model) {camera.clearEventView();camera.checkTracking()}
            case .trip:
                TripCalculatorView(model:model)
            case .eclipses:
                NavigationStack {
                    EclipseCalendarView(liveActivities:liveActivities,canOpen:!model.loading && !model.objects.isEmpty,openEvent:openEvent)
                        .toolbar { Button("Готово") { mapSheet=nil } }
                }
            }
        }
        .task {
            camera.model=model
            if let route=pendingSetupRoute {
                pendingSetupRoute=nil
                showSystemSurface(route)
            }
            await model.start()
            openPendingBody()
        }
        .task { await liveActivities.observeAuthorization() }
        .task(id:scenePhase) {
            if scenePhase == .active { await liveActivities.refresh() }
        }
        .task(id:liveActivities.activeMaximum) {
            guard let maximum=liveActivities.activeMaximum else { return }
            do { try await Task.sleep(for:.seconds(max(0,maximum.timeIntervalSinceNow))) }
            catch { return }
            await liveActivities.refresh()
        }
        .onReceive(timer) { _ in
            // Holiday is independent of the N-body map. Do not run a hidden
            // ephemeris/belt integration while loading or drawing this tab.
            // MapPlayback resumes from its last confirmed sample on return.
            guard scenePhase == .active, page != .holiday else{return}
            if !model.loading {camera.checkTracking()}
            let period=camera.trackingID.flatMap { model.body($0)?.period }
            let rotationDays = mapSheet == .details
                ? (searchedBodyDetails ?? model.body(camera.selected)).flatMap { model.previewRotationDays(for:$0) }
                : nil
            model.tick(period:period,surfaceRotationDays:rotationDays,fps:mapFPS)
        }
    }

    private func openSkyAR() {
        hideUI=false
        page = .sky
    }

    private func finishSetup(_ name:String?,_ preferences:FirstLaunchPreferences?) {
        FirstLaunchPreferences.complete(name:name,preferences:preferences)
        setupComplete=true
    }

    private func openSystemSurface(_ url: URL) {
        guard let route=SystemSurfaceRoute(url:url) else {return}
        guard setupComplete else {
            pendingSetupRoute=route
            return
        }
        pendingSetupRoute=nil
        showSystemSurface(route)
    }

    private func showSystemSurface(_ route: SystemSurfaceRoute) {
        hideUI=false
        page = .space
        pendingBodyLink=nil
        switch route {
        case .map:
            mapSheet=nil
            camera.home()
        case .eclipses:
            mapSheet = .eclipses
        case .moon, .mercury, .venus, .earth, .mars, .jupiter, .saturn, .uranus, .neptune:
            mapSheet=nil
            pendingBodyLink=route.rawValue
            openPendingBody()
        }
    }

    private func openEvent(_ event:AstronomicalEvent) {
        guard model.jump(to:event.date,holdAtEvent:true,afterInstall:{
            guard let body=model.body(event.targetID) else{return}
            camera.show(event,body:body,positions:model.positions)
        },onFailure:{eventJumpFailed=true}) else {eventJumpFailed=true;return}
        NativeHaptics.selection()
        pendingBodyLink=nil;mapSheet=nil;hideUI=false;page = .space
    }

    private func openPendingBody() {
        guard let id=pendingBodyLink, let body=model.body(id) else { return }
        pendingBodyLink=nil
        camera.fly(to:body)
    }
}
