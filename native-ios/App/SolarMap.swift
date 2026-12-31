import SwiftUI
import QuartzCore

struct SolarMap: View {
    @ObservedObject var model: SolarModel
    @ObservedObject var camera: MapCamera
    @Binding var hideUI:Bool
    let present:(MapSheet)->Void
    @AppStorage("graphics.orbits") private var showOrbits=true
    @AppStorage(MapGuideVisibility.preferenceKey) private var orbitBrightness=MapGuideVisibility.defaultBrightness
    @AppStorage("graphics.belts") private var showBelts=true
    @AppStorage(MapVisualTuning.key) private var mapTuning=Data()
    @AppStorage(MapEDR.preferenceKey) private var mapHDR=false
    @AppStorage(WallpaperStore.enabledKey) private var wallpaperEnabled=false
    @AppStorage(WallpaperStore.revisionKey) private var wallpaperRevision=""
    @AppStorage(WallpaperStore.mapKey) private var wallpaperMap=false
    private var customMapBackground:Bool { wallpaperEnabled && wallpaperMap && !wallpaperRevision.isEmpty }
    @AppStorage(MapMarkerStyle.strictKey) private var strictScale=false
    @AppStorage("graphics.labels") private var showLabels=true
    @AppStorage(MapOrbitCamera.preferenceKey) private var perspectiveMap=false
    @AppStorage(FirstLaunchPreferences.frameRateKey) private var mapFPS=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    @AppStorage(MapFrameMeter.settingKey) private var showFrameMeter=false
    @State private var frameMeter = MapFrameMeter()
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var mapVisible=false
    @State private var timeChangeFailed=false
    private var current:Catalog.Body? {model.body(camera.selected)}
    var body:some View {
        NavigationStack {
            map
                .ignoresSafeArea(.container,edges:.all)
                .navigationTitle(LocalizedStringKey(current?.name ?? "Космос"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.topBarLeading) {
                        Menu {
                            Button("Вся система",systemImage:"scope"){
                                NativeHaptics.control()
                                camera.home()
                            }
                            Divider()
                            Menu {
                                Picker("Скорость времени",selection:$model.timeRate) {
                                    Text("event.pause").tag(0.0)
                                    Text("×1 (реальное время)").tag(1.0)
                                    Text("1 мин/с").tag(60.0)
                                    Text("1 час/с").tag(3600.0)
                                    Text("1 сутки/с").tag(86400.0)
                                    Text("7 суток/с").tag(604800.0)
                                }
                            } label: { Label("Скорость времени",systemImage:"speedometer") }
                            Button("Дата и время",systemImage:"calendar.badge.clock") {present(.date)}
                                .disabled(model.loading || model.objects.isEmpty)
                            Button("event.calendar.title",systemImage:"moon.stars") {present(.eclipses)}
                            Button("Сколько лететь",systemImage:"airplane") {present(.trip)}
                                .disabled(model.loading || model.objects.isEmpty)
                            if model.viewingEvent {
                                Button("event.return-now",systemImage:"clock.arrow.circlepath") {
                                    let started=model.jump(to:Date(),afterInstall:{
                                        camera.clearEventView()
                                        camera.checkTracking()
                                    },onFailure:{timeChangeFailed=true})
                                    if !started {timeChangeFailed=true}
                                }.disabled(model.loading)
                            }
                            Button("Скрыть интерфейс",systemImage:"eye.slash"){hideUI=true}
                            if let current {
                                Divider()
                                Button("К объекту",systemImage:"location.fill"){camera.fly(to:current)}
                                if current.category != "nebula" {
                                    Button("Система",systemImage:"circle.dotted"){camera.system(of:current,objects:model.objects)}
                                }
                            }
                        }label:{Image(systemName:"ellipsis")}
                        .accessibilityLabel(Text("Меню"))
                    }
                    ToolbarItemGroup(placement:.topBarTrailing) {
                        Button {
                            NativeHaptics.control()
                            present(.search)
                        } label: { Image(systemName:"magnifyingglass") }
                        .accessibilityLabel(Text("Поиск"))
                        Button {
                            guard let current else {return}
                            NativeHaptics.control()
                            camera.fly(to:current)
                        } label: { Image(systemName:"location.fill") }
                        .disabled(current==nil)
                        .accessibilityLabel(Text("К объекту"))
                        Button {
                            NativeHaptics.control()
                            present(.details)
                        } label: { Image(systemName:"info.circle") }
                        .disabled(current==nil)
                        .accessibilityLabel(Text("Объект"))
                    }
                }
                .safeAreaInset(edge:.bottom,spacing:0) {
                    if !hideUI {
                        let rate=Int(model.effectiveRate)
                        let requested=Int(model.timeRate)
                        let speed=rate==requested ? (rate<=1 ? "" : " · ×\(rate)") : " · ×\(requested) → ×\(rate)"
                        VStack(spacing:2) {
                            if showFrameMeter { MapFrameReadout(meter:frameMeter) }
                            HStack(spacing:4) {
                                if requested==0 { Image(systemName:"pause.fill").accessibilityLabel(Text("event.pause")) }
                                Text("\(model.date.formatted(.dateTime.year().month().day().hour().minute().second()))\(speed)")
                            }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth:.infinity)
                        .padding(.vertical,4)
                        .allowsHitTesting(false)
                        .environment(\.colorScheme,.dark)
                    }
                }
                .alert("map.time.failed",isPresented:$timeChangeFailed) {
                    Button("Готово",role:.cancel) {}
                }
                .modifier(AphelionSceneChrome())
                .toolbar(hideUI ? .hidden:.visible,for:.navigationBar)
                .toolbar(hideUI ? .hidden:.visible,for:.tabBar)
                .statusBarHidden(hideUI)
                .overlay(alignment:.topTrailing) {
                    if hideUI {
                        Button { hideUI=false } label: { Image(systemName:"eye") }
                            .buttonStyle(.borderedProminent).buttonBorderShape(.circle).controlSize(.regular)
                            .padding(12)
                            .accessibilityLabel(Text("Показать интерфейс"))
                    }
                }
        }
        .task(id:camera.selected) { await model.preparePlanetArt(for:camera.selected) }
    }

    private var map: some View {
        let tuning=MapVisualTuning(data:mapTuning)
        return GeometryReader { proxy in
            TimelineView(.animation(minimumInterval:1/Double(max(1,mapFPS)),paused:!mapVisible || scenePhase != .active)) { _ in
                // Camera, positions, orbit anchors and hit testing use one physical sample.
                let wall=CACurrentMediaTime()
                let sample=model.sample(at:wall)
                let positions=model.mapPositions(sample.positions,including:[camera.selected,camera.focus])
                let projection=camera.projection(size:proxy.size,positions:positions,wall:wall)
                let selectedID=camera.selected,focusID=camera.focus
                let displayed=visibleObjects(projection:projection,positions:positions,selectedID:selectedID,focusID:focusID,tuning:tuning)
                let scene=renderFrame(projection:projection,sample:sample,positions:positions,displayed:displayed,selectedID:selectedID,focusID:focusID,tuning:tuning)
                ZStack {
                    if customMapBackground { AppWallpaper(forMap:true) }
                    else { Color.black }
                    MapMetalView(frame:scene,fps:mapFPS,textureLimit:textureLimit,hdrEnabled:mapHDR && !customMapBackground,
                                 presentationMeter:showFrameMeter && mapVisible && scenePhase == .active && !hideUI ? frameMeter:nil,
                                 selectedID:selectedID,transparent:customMapBackground,drawTransparentMapGuides:customMapBackground,
                                 animate:MapResidency.canAnimate(visible:mapVisible,active:scenePhase == .active))
                        .id("\(mapHDR)-\(customMapBackground)")
                        .allowsHitTesting(false)
                    MapGestureSurface(
                        begin:{camera.beginManualInteraction()},
                        pan:{delta in camera.move(delta)},
                        pinch:{old,new,factor,size in camera.zoom(by:factor,from:old,to:new,size:size)},
                        tap:{point in
                            let matches=displayed.filter {
                                let allowed=$0.body.category=="star"
                                    ? CatalogStarNavigation.canTapStar(guideOpacity:$0.guideOpacity,radius:Double($0.radius),
                                                                      isCatalog:$0.body.mode=="nearby")
                                    : ($0.guideOpacity>=0.12 || (!$0.isMarker && $0.radius>=5))
                                return allowed && hypot($0.point.x-point.x,$0.point.y-point.y)
                                    <= max($0.body.mode=="nearby" ? 16:22,$0.radius)
                            }
                            // A tap on an actual foreground disk still belongs to that
                            // body. Otherwise a closer star can beat a planet's padding.
                            let disks=matches.filter{!$0.isMarker && $0.body.category != "nebula" && $0.radius>=5 &&
                                hypot($0.point.x-point.x,$0.point.y-point.y)<=$0.radius}
                            let picked=disks.max(by:{$0.depth<$1.depth}) ?? matches.min(by:{
                                let x=hypot($0.point.x-point.x,$0.point.y-point.y)
                                let y=hypot($1.point.x-point.x,$1.point.y-point.y)
                                if abs(x-y)<1 {
                                    if ($0.body.mode=="nearby") != ($1.body.mode=="nearby") {return $0.body.mode != "nearby"}
                                    return $0.depth>$1.depth
                                }
                                return x<y
                            })
                            if let item=picked {
                                NativeHaptics.selection()
                                camera.fly(to:item.body)
                            }
                        },
                        doubleTap:{point,size in camera.doubleTapZoom(at:point,size:size)})
                    if model.loading { ProgressView("Расчёт начального состояния…").allowsHitTesting(false) }
                }
                .frame(width:proxy.size.width,height:proxy.size.height)
                .clipped()
            }
            .onAppear {
                mapVisible=true;camera.updateViewportSize(proxy.size)
                camera.setPerspective(perspectiveMap)
            }
            .onChange(of:perspectiveMap) { _,next in camera.setPerspective(next) }
            .onDisappear { mapVisible=false }
            .onChange(of:proxy.size) { _,size in camera.updateViewportSize(size) }
        }
    }

    private struct MapItem {
        let body:Catalog.Body
        let point:CGPoint
        var radius:CGFloat
        let depth:Double
        let isMarker:Bool
        var guideOpacity:Double
        var projectedRadius:Double=0
        var nebulaView:NebulaMapProjection?=nil
        var modelVisualRadius:Double?=nil
    }

    private func visibleObjects(projection:MapProjection,positions:[String:Vector],
                                selectedID:String,focusID:String,tuning:MapVisualTuning) -> [MapItem] {
        let zoom=projection.scale,size=projection.size
        let span=max(1,min(size.x,size.y)*0.95)/zoom
        let strength=tuning.value(.distanceFade)
        let rangeCenter=projection.rangeCenter
        var visible:[MapItem]=model.objects.compactMap { b in
            guard let p=positions[b.id] else{return nil}
            let nebula=NebulaCatalog.records[b.id]
            let nebulaView=nebula.flatMap {NebulaMapProjection(projection:projection,world:p,radius:$0.radiusAU)}
            // A volumetric nebula may still intersect the camera if its centre
            // is clipped. Render it with normalized camera rays in that case.
            guard let apparentScale=projection.localScale(at:p) ?? (nebulaView != nil ? projection.scale:nil) else{return nil}
            if b.category != "craft", b.category != "planet", b.category != "dwarf", b.id != focusID && b.id != selectedID,let host=b.parent,let h=positions[host],
               norm(p-h)*apparentScale < 12 {return nil}
            let projectedPoint=projection.point(p)
            guard nebulaView != nil || (projectedPoint.x.isFinite && projectedPoint.y.isFinite) else{return nil}
            let at=projectedPoint.x.isFinite && projectedPoint.y.isFinite ? projectedPoint:size/2
            let radiusKm=MapBodyPresentation.displayRadiusKm(for:b) ?? 0
            let physical=(nebula?.radiusAU ?? radiusKm/149597870.7)*apparentScale
            let priority=b.id==selectedID || b.id==focusID
            // Keep resolved or explicitly selected stars; remove unresolved
            // background stars in perspective mode without removing catalog entries.
            if projection.isPerspective && b.category=="star" && b.id != "sun" && !priority && physical<3 {return nil}
            if nebula != nil && nebulaView == nil && !priority && norm(p-rangeCenter)>max(span*4,12*(nebula?.radiusAU ?? 0)) {return nil}
            let isMarker=b.category=="craft" || b.category=="scope" || b.category=="meteor" || (nebula != nil && physical<3)
            // In 3D distant systems project into the viewport even at extreme zoom.
            // A 2D pan, in contrast, deliberately ignores depth.
            let screenBased = !projection.isPerspective && b.category != "star" && b.category != "meteor" && b.category != "scope"
            let distant=MapDetailVisibility.bodyRangeOpacity(worldDistance:screenBased ? 0:norm(p-rangeCenter),
                screenOffset:at-size/2,scale:zoom,reference:span,strength:strength,
                priority:priority,screenBased:screenBased)
            let resolved=isMarker ? 0:min(1,max(0,(physical-1)/6))
            let detail=max(distant,resolved)
            let minimum=b.id=="sun" ? 4.0:2.0
            // Shrink only the minimum UI dot, never the physical radius.
            // Preserve physical cloud scale even past the ordinary billboard cap.
            // At large zoom, a clipped radius otherwise changes the sampling
            // coordinates and makes the cloud disappear during a pinch/pan.
            let radius=nebula != nil ? max(minimum*detail,physical):min(1e8,max(minimum*detail,physical))
            guard (isMarker ? detail>0 : radius>=0.35) else{return nil}
            let atmosphereHalo=Double(SurfaceGeometry.atmosphere[b.id]?.w ?? 0)
            let proceduralHalo=b.category == "star" ? 0.5 : (b.category == "exo" ? 0.10 : 0)
            let shape=SurfaceGeometry.elongation[b.id] ?? 1
            let extentFactor=b.category == "comet" ? CometAppearance.maximumExtent
                : b.id == "saturn" ? 2.2 : b.pulsarPeriod != nil ? 7 : shape*(1+max(atmosphereHalo,proceduralHalo))
            let stellarExtent=(b.id=="sun" || b.category=="star") && b.pulsarPeriod==nil
                ? StellarGlareStyle.extent(radius:radius,shortEdge:min(size.x,size.y),spread:tuning.value(.glowSize)) : 0
            let margin=MapMarkerStyle.hasModel(category:b.category,id:b.id,focused:priority) && !strictScale ? 18.0 : 0.0
            let extent=max(margin,radius*(nebula == nil ? extentFactor:1.18),stellarExtent)
            guard radius.isFinite,at.x.isFinite,at.y.isFinite,
                  nebulaView != nil || (at.x+extent>=0 && at.y+extent>=0 &&
                  at.x-extent<=size.x && at.y-extent<=size.y) else {return nil}
            return MapItem(body:b,point:CGPoint(x:at.x,y:at.y),radius:CGFloat(radius),
                           depth:projection.depth(p),isMarker:isMarker,guideOpacity:detail,projectedRadius:physical,nebulaView:nebulaView)
        }
        func addNeighbor(_ star:NearbyMapStars.Star,opacity:Double,priority:Bool) {
            let p=star.position
            let pt=projection.point(p)
            guard let localScale=projection.localScale(at:p) else{return}
            let projected=CatalogStarNavigation.mapRadius(scale:localScale,selected:priority)
            let radius=min(1e8,max(priority ? 3.8:1.65,projected))
            let extent=radius*1.5
            guard pt.x.isFinite,pt.y.isFinite,pt.x>=(-extent),pt.y>=(-extent),
                  pt.x<=size.x+extent,pt.y<=size.y+extent else{return}
            // Spatial LOD is still batched; only the selected/followed stars can become disks.
            let visibility=priority ? 1 : opacity*0.68
            guard visibility>0 else{return}
            visible.append(.init(body:star.body,point:.init(x:pt.x,y:pt.y),radius:CGFloat(radius),
                                 depth:projection.depth(p),isMarker:projected<1.2,guideOpacity:visibility,
                                 projectedRadius:projected))
        }
        if let star=model.neighbor(selectedID) {addNeighbor(star,opacity:1,priority:true)}
        if focusID != selectedID,let star=model.neighbor(focusID) {addNeighbor(star,opacity:1,priority:true)}
        if !projection.isPerspective {
            for (star,alpha) in model.neighbors(in:projection) where star.body.id != selectedID && star.body.id != focusID {
                addNeighbor(star,opacity:alpha,priority:false)
            }
        }
        let occluders=visible.compactMap { item -> (item:MapItem,radius:Double)? in
            guard !item.isMarker,item.body.category != "comet",item.body.category != "nebula",
                  item.projectedRadius>0 else{return nil}
            // Use the whole spherical disc, or the inner opaque disc for
            // elongated/oblate bodies. Do not block with atmospheres or rings.
            let flattening=SurfaceGeometry.flattening[item.body.id] ?? 0
            let elongation=SurfaceGeometry.elongation[item.body.id] ?? 1
            let radius=min(Double(item.radius),item.projectedRadius)*min(1-flattening,1/elongation)
            return radius>=5 ? (item,radius):nil
        }
        let unoccluded:[MapItem]=visible.compactMap { original in
            // An explicitly selected catalogue star keeps its position guide
            // during the flight instead of vanishing behind a foreground disk.
            if original.body.mode=="nearby" && original.body.id==selectedID {return original}
            var item=original
            for disk in occluders where disk.item.body.id != item.body.id && disk.item.depth>item.depth {
                let separation=Double(hypot(item.point.x-disk.item.point.x,item.point.y-disk.item.point.y))
                item.guideOpacity=min(item.guideOpacity,MapDetailVisibility.limbOpacity(
                    separation:separation,opaqueRadius:disk.radius,pointDepth:item.depth,
                    bodyDepth:disk.item.depth,padding:item.isMarker ? 4:5))
                if item.guideOpacity==0 {break}
            }
            return item.isMarker && item.guideOpacity==0 ? nil:item
        }
        // Only the small subset of named model bodies participates, not the
        // thousands of catalogue stars or belt particles.
        let candidates=unoccluded.compactMap { item -> MapModelLayout.Candidate? in
            let b=item.body,focused=b.id==selectedID || b.id==focusID
            guard MapMarkerStyle.hasModel(category:b.category,id:b.id,focused:focused) else{return nil}
            let visual=MapMarkerStyle.modelRadius(category:b.category,id:b.id,physical:item.projectedRadius,
                                                   visibility:item.guideOpacity,strict:strictScale)
            let rank=focused ? 0 : b.id=="sun" ? 1 : b.category=="planet" ? 2 : b.category=="dwarf" ? 3:4
            let extent=b.id=="saturn" ? 2.27 : max(1,SurfaceGeometry.elongation[b.id] ?? 1)
            return MapModelLayout.Candidate(id:b.id,point:SIMD2(Double(item.point.x),Double(item.point.y)),
                physicalRadius:item.projectedRadius,proposedRadius:visual,extentScale:extent,rank:rank)
        }
        let fitted=strictScale ? Dictionary(uniqueKeysWithValues:candidates.map{($0.id,$0.physicalRadius)})
                               : MapModelLayout.radii(candidates)
        return unoccluded.compactMap { original in
            guard let radius=fitted[original.body.id] else{return original}
            // Keep strict-scale and explicit focus/navigation behavior; avoid
            // ambiguous labels and taps on an artificially obscured miniature.
            if !strictScale && radius==0 && original.body.id != selectedID && original.body.id != focusID {return nil}
            var item=original;item.modelVisualRadius=radius
            item.radius=CGFloat(min(1e8,radius))
            return item
        }
    }

    private func renderFrame(projection:MapProjection,sample:MapMotionSample,positions:[String:Vector],displayed:[MapItem],
                             selectedID:String,focusID:String,tuning:MapVisualTuning) -> MapRenderFrame {
        let candidates=model.orbitReferences
        let paths:[MapOrbitGuide]=showOrbits ? model.objects.compactMap { b in
            guard let reference=candidates[b.id] else {return nil}
            var apparentDistance=Double.infinity
            if let parent=b.parent,let center=positions[parent],let body=positions[b.id] {
                if let local=projection.localScale(at:body) {
                    apparentDistance=norm(body-center)*local
                } else if projection.isPerspective {
                    apparentDistance=norm(body-center)*projection.scale
                }
            }
            let important=Ephemeris.ids.contains(b.id) || b.id==selectedID || b.id==focusID
            let opacity=MapGuideVisibility.opacity(apparentDistance:apparentDistance,
                                                   important:important,brightness:orbitBrightness)
            guard opacity>0,let path=reference.path(for:b.id,in:sample) else{return nil}
            return MapOrbitGuide(path:path,opacity:Float(opacity))
        }:[]
        let dots:[Vector]
        if !showBelts || tuning.value(.beltLight)<=0 {
            dots=[]
        } else if projection.scale<0.08 {
            // The illustrative Oort population is fixed within 100,000 AU.
            // A map centered on a remote stellar system need not project
            // thousands of Oort particles that cannot intersect its viewport.
            dots=projection.includesProjectedSphere(center:.zero,radius:100_000)
                ? Belts.population.oort:[]
        } else {
            dots=model.beltPositions(at:sample.day)
        }
        let language=locale.language.languageCode?.identifier ?? "ru"
        let localization=Bundle.main.path(forResource:language,ofType:"lproj").flatMap(Bundle.init(path:)) ?? .main
        var surfaces:[MapSurface]=[],markers:[MapOverlayMarker]=[],captions:[MapOverlayCaption]=[]
        var priorityMarkers:[MapOverlayMarker]=[]
        var catalogCaptions=0
        for item in displayed {
            let b=item.body
            let dot=item.isMarker
            let guideOpacity=Float(item.guideOpacity)
            let color=BodyColor.rgb(b.color) ?? SIMD3<Float>(repeating:0.7)
            let focused=b.id==selectedID || b.id==focusID
            let angularRadius=item.projectedRadius
            let resolvedPlanetLike=["planet","dwarf","exo","moon","comet","asteroid"].contains(b.category)
                && b.id != "sun"
            let dotMix=resolvedPlanetLike ? MapBodyPresentation.dotOpacity(projectedRadius:angularRadius) : 0
            let modelBody=MapMarkerStyle.hasModel(category:b.category,id:b.id,focused:focused)
            let visual=item.modelVisualRadius ?? Double(item.radius)
            if modelBody {
                if visual>=0.15 {
                    let lift=strictScale ? 0 : max(0,min(1,1-angularRadius/12))*(0.65+0.35*min(1,tuning.value(.planetGuide)))
                    surfaces.append(MapSurface(id:b.id,point:item.point,radius:CGFloat(min(1e8,visual)),depth:item.depth,
                        input:model.mapSurface(for:b,day:sample.day,positions:positions,detail:angularRadius>=8),
                        color:color,miniature:Float(lift)))
                }
            } else if b.mode=="nearby",dot {
                priorityMarkers.append(.skyDot(item.point,SIMD4(color,guideOpacity),Float(item.radius)))
            } else if b.category=="star",b.pulsarPeriod==nil,angularRadius<0.9 {
                // Subpixel stars do not need a separate surface/glare draw.
                let neutral=SIMD3<Float>(repeating:max(color.x,max(color.y,color.z)))
                let tint=neutral+Float(tuning.value(.starColor))*(color-neutral)
                let spread=Float(tuning.value(.glowSize))*4
                if tuning.value(.glow)>0 {
                    markers.append(.glow(item.point,1.4,SIMD4(tint,min(0.6,guideOpacity*0.30*Float(tuning.value(.glow)))),spread))
                }
                markers.append(.skyDot(item.point,SIMD4(tint,guideOpacity),Float(max(1.3,item.radius))))
            } else if b.category=="nebula",dot {
                let strength=min(1,guideOpacity*0.85)
                markers.append(.glow(item.point,2,SIMD4(color,strength*0.42),4))
                markers.append(.dot(item.point,SIMD4(color,strength),1.7))
            } else if dotMix>=1 {
                markers.append(.dot(item.point,SIMD4(color,guideOpacity),1.65))
            } else if dot {
                let tint=focused ? color : color*0.45+SIMD3<Float>(repeating:0.35)
                let control:MapVisualTuning.Control=b.category=="scope" ? .telescopeLight
                    : (b.category=="meteor" ? .meteorLight:.markerLight)
                let appearance=tuning.markerAppearance(control,focused:focused)
                let alpha=guideOpacity*Float(appearance.opacity)
                let marker=MapOverlayMarker.dot(item.point,SIMD4(tint,alpha),Float(appearance.radius))
                if alpha>0 {
                    if focused {priorityMarkers.append(marker)} else {markers.append(marker)}
                }
            } else {
                let drawRadius=resolvedPlanetLike ? min(item.radius,CGFloat(max(1.15,angularRadius))):item.radius
                surfaces.append(MapSurface(id:b.id,point:item.point,radius:drawRadius,depth:item.depth,
                                           input:model.mapSurface(for:b,day:sample.day,positions:positions,
                                                                   detail:drawRadius>=8),color:color,nebulaView:item.nebulaView))
                if dotMix>0 {
                    markers.append(.dot(item.point,SIMD4(color,Float(dotMix)*guideOpacity),1.65))
                }
            }
            let guide=strictScale ? 0 : min(1,MapMarkerStyle.planetGuideOpacity(category:b.category,id:b.id,radius:Double(item.radius))
                            * tuning.value(.planetGuide))*item.guideOpacity
            if guide>0 && !modelBody {
                let tint=color*0.55+SIMD3<Float>(repeating:0.45)
                // A UI-only light under the planet, not an atmospheric or ring model.
                priorityMarkers.append(.glow(item.point,max(3,item.radius),
                                             SIMD4(tint,Float(guide)*0.48),8))
            }
            // Model stars already have their own photosphere and camera glare.
            // A second large foreground marker was obscuring the miniature Sun.
            if b.id==selectedID,guideOpacity>0,angularRadius<1.15,!resolvedPlanetLike,!modelBody {
                let radius=max(2.5,item.radius)
                let spread=Float(max(9,min(22,radius*0.16)))
                let tint=color*0.35+SIMD3<Float>(repeating:0.65)
                priorityMarkers.append(.glow(item.point,radius,SIMD4(tint,0.78*guideOpacity),spread))
            }
            let catalogLabel=b.mode=="nearby" && !focused
            if catalogLabel && (guideOpacity<0.26 || catalogCaptions>=14) {continue}
            guard showLabels,guideOpacity>0,tuning.value(.labelOpacity)>0,b.category != "meteor",
                  let y=MapLabelPlacement.verticalCenter(bodyY:Double(item.point.y),radius:visual*(b.id=="saturn" ? 2.27:1),
                                                         viewportHeight:projection.size.y,
                                                         priority:b.id==selectedID) else {continue}
            let rank=b.id==selectedID ? 0:(b.id==focusID || b.id=="sun") ? 1:(b.category=="planet" || b.category=="dwarf") ? 2:(catalogLabel ? 4:3)
            if catalogLabel {catalogCaptions+=1}
            let title=b.mode=="nearby" ? b.name:localization.localizedString(forKey:b.name,value:b.name,table:nil)
            captions.append(MapOverlayCaption(text:title,point:CGPoint(x:item.point.x,y:CGFloat(y)),
                                               rank:rank,radius:CGFloat(visual*(b.id=="saturn" ? 2.27:1)),opacity:guideOpacity,
                                               bodyY:catalogLabel ? nil:item.point.y,bodyID:b.id))
        }
        let mission=showOrbits ? model.missionPath(for:selectedID,in:sample):[]
        return MapRenderFrame(projection:projection,orbits:paths,belts:dots,mission:mission,
                              missionOpacity:Float(max(0,min(1,orbitBrightness))*0.62),
                              surfaces:surfaces.sorted{$0.depth<$1.depth},markers:markers+priorityMarkers,
                              captions:captions.sorted{$0.rank == $1.rank ? $0.radius>$1.radius:$0.rank<$1.rank},tuning:tuning)
    }
}
