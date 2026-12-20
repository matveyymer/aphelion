import SwiftUI
import UIKit
import QuartzCore
import Combine

@main
struct AphelionNativeApp: App {
    @AppStorage(FirstLaunchPreferences.languageKey) private var language="ru"
    @AppStorage(AphelionAccent.preferenceKey) private var accent="system"
    @AppStorage(AphelionTheme.preferenceKey) private var theme=AphelionTheme.defaultValue
    var body: some Scene {
        WindowGroup {
            RootView().preferredColorScheme((AphelionTheme(rawValue:theme) ?? .dark).scheme)
                .tint((AphelionAccent(rawValue:accent) ?? .system).color)
                .environment(\.locale,Locale(identifier:language))
        }
    }
}

@MainActor final class SolarModel: ObservableObject {
    @Published private(set) var objects: [Catalog.Body] = []
    @Published private(set) var searchObjects:[Catalog.Body]=[]
    private var nearby=NearbyMapStars(nil)
    func neighbors(in p:MapProjection)->[(NearbyMapStars.Star,Double)] {
        nearby.index.sample(for:p).map { (nearby.records[$0.id],$0.opacity) }
    }
    func neighbor(_ id:String)->NearbyMapStars.Star? {nearby.byID[id]}
    func body(_ id:String)->Catalog.Body? {
        nearby.byID[id]?.body ?? objects.first{$0.id==id}
    }
    func position(_ id:String)->Vector? {nearby.byID[id]?.position ?? positions[id]}
    func mapPositions(_ positions:[String:Vector],including ids:[String])->[String:Vector] {
        var result=positions
        for id in ids {if let star=nearby.byID[id] {result[id]=star.position}}
        return result
    }
    private(set) var orbitReferences:[String:MapOrbitReference]=[:]
    private var playback:MapPlayback?
    private var trackOnlyIDs:Set<String>=[]
    func missionMetrics(_ id:String) -> (speed:Double,distance:Double?,local:Bool)? {
        let sample=sample(at:CACurrentMediaTime())
        guard let track=engine?.craft?.tracks[id],let state=track.state(at:sample.day) else{return nil}
        let local=track.centerBody != nil
        var distance:Double?=nil
        if local {distance=norm(state.position)*149597870.7}
        else if (id=="europaclipper" || id=="juice"),let jupiter=sample.bodies["jupiter"] {
            distance=norm(state.position-jupiter.position)*149597870.7
        }
        return (norm(state.velocity)*149597870.7/86400,distance,local)
    }
    func missionPath(for id:String,in sample:MapMotionSample)->[Vector] {
        guard let track=engine?.craft?.tracks[id],let range=track.dayRange,
              range.contains(sample.day),let current=sample.bodies[id]?.position else{return []}
        let host=track.centerBody.flatMap {sample.bodies[$0]?.position} ?? .zero
        let local=track.centerBody != nil
        // Plot the recorded route, or a short section of the actual local orbit.
        let start=local ? max(range.lowerBound,sample.day-0.55):range.lowerBound
        let end=local ? min(range.upperBound,sample.day+0.55):range.upperBound
        let count=local ? 160:360
        var points:[Vector]=[]
        for i in 0...count {
            let day=i==count ? end:start+(end-start)*Double(i)/Double(count)
            let prior=start+(end-start)*Double(i-1)/Double(count)
            if i>0,prior<sample.day,sample.day<day {points.append(current)}
            if let position=track.position(at:day) {points.append(host+position)}
        }
        return points
    }
    private var epochDate=Date()
    private var epochDay=0.0
    private var workerCapacity=Double.infinity
    private var beltBefore:(day:Double,points:[Vector])?
    private var beltAfter:(day:Double,points:[Vector])?
    var positions: [String:Vector] { sample(at:CACurrentMediaTime()).positions }
    @Published private(set) var effectiveRate=1.0
    @Published private(set) var status = "Загрузка эфемерид…"
    @Published private(set) var date = Date()
    @Published private(set) var diagnostics = ""
    @Published private(set) var loading = false
    @Published var relativistic = UserDefaults.standard.object(forKey:"physics.1pn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(relativistic,forKey:"physics.1pn") }
    }
    @Published var adaptive = UserDefaults.standard.object(forKey:"physics.adaptive") as? Bool ?? true {
        didSet { UserDefaults.standard.set(adaptive,forKey:"physics.adaptive") }
    }
    @Published var j2 = UserDefaults.standard.object(forKey:"physics.j2") as? Bool ?? true {
        didSet { UserDefaults.standard.set(j2,forKey:"physics.j2") }
    }
    @Published var timeRate = 1.0
    @Published private var preEventRate:Double?
    var viewingEvent:Bool {preEventRate != nil}
    private var engine: Universe?
    private var generation = 0
    private var surfaceCache:[String:SurfaceInput]=[:]
    private var tickTask: Task<Void,Never>?
    private var rotation = RotationModel()
    private var belts = Belts()
    private var orbitOblateness: [String:NBody.Oblateness] = [:]

    func start() async {
        guard engine == nil, !loading else { return }
        loading = true
        defer { loading = false }
        let initialDate=Date()
        guard let build = Self.builder(day:AstronomicalTime.tdbDays(initialDate)) else {
            status = "Каталог не найден"; return
        }
        do {
            let result = try await Task.detached(priority:.userInitiated,operation:build).value
            install(result,at:initialDate)
        } catch { status = "Ошибка запуска: \(error)" }
    }

    /// Returns a closure that loads resources and builds the universe for a TDB day, or nil without a catalog.
    static func builder(day: Double) -> (@Sendable () throws -> Universe)? {
        guard let catalogURL = Bundle.main.url(forResource:"catalog",withExtension:"json") else { return nil }
        let ephemerisURL = Bundle.main.url(forResource:"de",withExtension:"json")
        let lunarURL = Bundle.main.url(forResource:"moon",withExtension:"bin")
        let craftURL = Bundle.main.url(forResource:"spacecraft",withExtension:"json")
        let scienceURL = Bundle.main.url(forResource:"science-missions",withExtension:"json")
        let mercuryURL = Bundle.main.url(forResource:"mercury-orbiters",withExtension:"json")
        return {
            _ = NearbyMapStars.bundled // Decode off the main thread.
            let catalog = try Catalog.load(catalogURL)
            let eph = ephemerisURL.flatMap { try? Ephemeris.load($0) }
            let lunar = lunarURL.flatMap { try? LunarEphemeris(url:$0) }
            let sources=[craftURL,scienceURL,mercuryURL].compactMap{$0}.compactMap{try? SpacecraftEphemeris.load($0)}
            let craft=sources.first.map { first in sources.dropFirst().reduce(first) { $0.merging($1) } }
            return try Universe.create(catalog:catalog,ephemeris:eph,lunar:lunar,craft:craft,day:day,evidence:BodyEvidence.bundled)
        }
    }

    /// Re-initializes the physical model at an arbitrary date (the integrator only moves forward).
    @discardableResult
    func jump(to newDate: Date,holdAtEvent:Bool=false,afterInstall:(()->Void)?=nil,onFailure:(()->Void)?=nil) -> Bool {
        guard !loading,let build = Self.builder(day:AstronomicalTime.tdbDays(newDate)) else { return false }
        generation += 1
        let mine = generation
        tickTask?.cancel();tickTask = nil
        loading = true
        Task { [weak self] in
            do {
                let result = try await Task.detached(priority:.userInitiated,operation:build).value
                guard let self,self.generation == mine else { return }
                self.install(result,at:newDate)
                if holdAtEvent {
                    if self.preEventRate == nil {self.preEventRate=self.timeRate}
                    self.timeRate=0;self.effectiveRate=0
                } else if let oldRate=self.preEventRate {
                    self.preEventRate=nil;self.timeRate=oldRate
                }
                self.loading = false
                afterInstall?()
            } catch {
                guard let self,self.generation == mine else { return }
                self.status = "Ошибка запуска: \(error)"
                self.loading = false
                onFailure?()
            }
        }
        return true
    }

    private func install(_ universe: Universe, at initialDate: Date) {
        engine=universe
        objects=universe.catalog.objects
        nearby=NearbyMapStars.bundled
        searchObjects=objects+nearby.records.map(\.body)
        trackOnlyIDs=Set(objects.filter{$0.mode=="track"}.map(\.id))
        epochDate=initialDate;epochDay=universe.day
        playback=MapPlayback(initial:universe.mapSample(),wall:CACurrentMediaTime())
        orbitReferences=universe.mapOrbitReferences()
        orbitOblateness=Dictionary(uniqueKeysWithValues:universe.subsystems.compactMap { s in
            s.engine.oblateness.map { (s.host,$0) }
        })
        rotation=RotationModel();rotation.update(universe)
        belts=Belts();belts.reset(at:universe.day)
        beltBefore=nil;beltAfter=(universe.day,belts.positions)
        date=initialDate
        workerCapacity = .infinity
        surfaceCache.removeAll(keepingCapacity:true)
        status=universe.source
        diagnostics="\(universe.solarIDs.count) тел в главной системе · \(universe.stellarIDs.count) звёздных тел · \(universe.subsystems.count) локальных систем"
    }

    func sample(at wall: Double) -> MapMotionSample {
        let sample=playback?.sample(at:wall) ?? MapMotionSample(day:epochDay,bodies:[:])
        // Missions use their original Horizons Hermite track whenever available,
        // not a second interpolation over top of an ephemeris knot.
        var bodies=sample.bodies
        for (id,track) in engine?.craft?.tracks ?? [:] {
            let host=track.centerBody.flatMap {sample.bodies[$0]}
            if let state=track.resolvedState(at:sample.day,host:host) { bodies[id]=state }
            else if trackOnlyIDs.contains(id) { bodies.removeValue(forKey:id) }
        }
        if let anchor=engine?.catalog.objects.first(where:{$0.id==V3101Binary.primary})?.position,
           let origin=vector(anchor) {
            let (wd,donor)=V3101Binary.components(anchor:origin,day:sample.day)
            bodies[V3101Binary.primary]=wd;bodies[V3101Binary.donor]=donor
        }
        return MapMotionSample(day:sample.day,bodies:bodies)
    }

    func beltPositions(at day: Double) -> [Vector] {
        guard let b=beltAfter else{return []}
        guard let a=beltBefore,a.day<b.day,a.points.count==b.points.count,day<b.day else{return b.points}
        let fraction=max(0,(day-a.day)/(b.day-a.day))
        if fraction==0 {return a.points}
        return a.points.indices.map { i in a.points[i]+fraction*(b.points[i]-a.points[i]) }
    }

    private func simulationDate(_ day: Double) -> Date {
        let estimate=epochDate.addingTimeInterval((day-epochDay)*86400)
        return estimate.addingTimeInterval((day-AstronomicalTime.tdbDays(estimate))*86400)
    }

    func tick(period: Double?, surfaceRotationDays: Double?, fps: Int) {
        guard !loading,var u=engine,var playback else{return}
        let wall=CACurrentMediaTime()
        let surfaceLimit=SurfacePreviewPlayback.rateLimit(rotationDays:surfaceRotationDays,fps:fps)
        let rate=min(max(0,timeRate)/86400,MapPlayback.followRateLimit(period:period,fps:fps),surfaceLimit,workerCapacity)
        playback.setRate(rate,wall:wall)
        self.playback=playback
        let displayedDate=simulationDate(playback.day(at:wall))
        if floor(displayedDate.timeIntervalSince1970) != floor(date.timeIntervalSince1970) { date=displayedDate }
        let shownRate=(rate*86400).rounded()
        if effectiveRate != shownRate { effectiveRate=shownRate }
        guard tickTask == nil else {return}
        let targets=playback.targets(at:wall,from:u.day,period:period)
        guard let end=targets.last else{return}
        let start=u.day,mine=generation
        let r=relativistic,a=adaptive,useJ2=j2
        let oblateness=orbitOblateness
        var spin=rotation,particles=belts
        tickTask=Task { [weak self] in
            let worker=Task.detached(priority:.userInitiated) {
                u.solar.relativistic=r;u.solar.adaptive=a
                for i in u.subsystems.indices {
                    u.subsystems[i].engine.relativistic=r
                    u.subsystems[i].engine.oblateness=useJ2 ? oblateness[u.subsystems[i].host]:nil
                }
                var samples:[MapMotionSample]=[]
                samples.reserveCapacity(targets.count)
                for target in targets {
                    try Task.checkCancellation()
                    try u.advance(to:target)
                    samples.append(u.mapSample())
                }
                spin.update(u)
                particles.advance(to:u.day,solar:u.solar)
                return (u,spin,particles,samples)
            }
            do {
                let result=try await withTaskCancellationHandler(operation:{ try await worker.value },
                                                                  onCancel:{ worker.cancel() })
                guard let self,self.generation == mine else{return}
                let now=CACurrentMediaTime()
                self.engine=result.0;self.rotation=result.1;self.belts=result.2
                self.beltBefore=self.beltAfter
                self.beltAfter=(end,result.2.positions)
                self.surfaceCache.removeAll(keepingCapacity:true)
                self.playback?.append(result.3,wall:now)
                // When a device cannot keep up, play more slowly rather than
                // accumulating time debt. Cheap batches still allow full rate.
                let elapsed=now-wall
                if elapsed>0.085 {
                    let capacity=max(1.0/86400,0.72*(end-start)/elapsed)
                    self.workerCapacity=min(capacity,self.workerCapacity*1.25)
                } else if self.workerCapacity.isFinite {
                    self.workerCapacity *= 1.25
                    if self.workerCapacity>7 { self.workerCapacity = .infinity }
                }
                self.tickTask=nil
            } catch {
                guard let self,self.generation == mine else{return}
                if !(error is CancellationError) { self.status="Ошибка интеграции: \(error)" }
                self.tickTask=nil
            }
        }
    }

    private func renderRotationDays(for object: Catalog.Body) -> Double? {
        BodyEvidence.bundled?.bodies[object.id]?.renderingValue(.rotationDays)
            ?? (CartographicFrame.unknownLegacySpin.contains(object.id) ? nil : object.rotation)
    }

    func previewRotationDays(for object: Catalog.Body) -> Double? {
        guard BodySurfacePreview.supports(object),object.pulsarPeriod == nil else{return nil}
        return SurfacePreviewPlayback.rotationDays(id:object.id,fallback:renderRotationDays(for:object))
    }

    func previewSurface(for object: Catalog.Body, at wall: Double) -> SurfaceInput {
        let presented=sample(at:wall)
        return mapSurface(for:object,day:presented.day,positions:presented.positions,detail:true)
    }

    func surface(for object: Catalog.Body) -> SurfaceInput {
        if let cached=surfaceCache[object.id]{return cached}
        if let nebula=NebulaCatalog.records[object.id] {
            let axis=object.position.flatMap { vector($0) }.flatMap { RotationModel.unit($0) } ?? Vector(0,0,1)
            let prime=CartographicFrame.referenceMeridian(axis:axis,angle:0)
            return SurfaceInput(axis:axis,primeMeridian:prime,usesAtlas:false,nebulaStyle:nebula.style)
        }
        guard let u = engine else { return SurfaceInput() }
        let frame=CartographicFrame.frame(for:object.id,day:u.day)
        let axis = frame?.pole ?? rotation.axes[object.id] ?? Vector(0,0,1)
        let sourceID = Illumination.source(for:object.id,catalog:u.catalog)
        let source = u.positions[sourceID].flatMap { p in
            u.positions[object.id].flatMap { RotationModel.unit(p-$0) }
        } ?? Vector(1,0,0)
        let host = object.category == "exo" ? u.catalog.objects.first(where:{$0.id == sourceID}):nil
        let objectEvidence = BodyEvidence.bundled?.bodies[object.id]
        let hostEvidence = BodyEvidence.bundled?.bodies[sourceID]
        let profile = ProceduralAppearance.make(for:object,fallback:BodyColor.rgb(object.color) ?? SIMD3(repeating:0.7),
                                                evidence:objectEvidence)
        let index = u.catalog.objects.firstIndex(where:{$0.id == object.id}) ?? 0
        let phase = (Double(index+1)*2.399963).truncatingRemainder(dividingBy:6.2832)
        let renderPeriod=renderRotationDays(for:object)
        let spin = renderPeriod.flatMap { $0 == 0 ? nil : OrbitalElements.wrap(2*Double.pi*u.day/$0) } ?? 0
        let prime=frame?.prime ?? CartographicFrame.referenceMeridian(axis:axis,angle:spin+phase)
        var lighting=SurfaceGeometry.lighting(for:object.id,catalog:u.catalog,positions:u.positions,
                                              evidence:BodyEvidence.bundled)
        if object.category == "exo" || object.category == "moon" {
            lighting.extraLights=SurfaceGeometry.companionLights(for:object.id,catalog:u.catalog,positions:u.positions,evidence:BodyEvidence.bundled)
        }
        let signature=SurfaceSignature.make(for:object,appearance:profile)
        let result=SurfaceInput(axis:axis,light:source,spin:spin+phase,primeMeridian:prime,period:objectEvidence?.renderingValue(.pulseSeconds) ?? object.pulsarPeriod ?? 0,
                            radio:object.pulsarRadio ?? false,emissive:object.id == "sun" || object.category == "star",
                            lighting:lighting,
                            parentDirection:object.parent.flatMap { id in
                                guard let p=u.positions[object.id],let q=u.positions[id] else{return nil}
                                return RotationModel.unit(q-p)
                            },procedural:SIMD4(profile.kind.rawValue,profile.seed,profile.upperCloudOpacity,
                                profile.kind == .comet ? CometAppearance.comaStrength(id:object.id,positions:u.positions) : profile.thermal),
                            proceduralAtmosphere:profile.envelopeAtmosphere,
                            traits:profile.traits,signature:signature.shader,sourceTint:ProceduralAppearance.illuminationTint(for:host,evidence:hostEvidence),
                            appearanceStyle:profile.style.rawValue,tint:profile.tint,
                            usesAtlas:!profile.excludesAtlas && object.pulsarPeriod == nil)
        surfaceCache[object.id]=result
        return result
    }
    func mapSurface(for object: Catalog.Body, day: Double, positions: [String:Vector], detail: Bool) -> SurfaceInput {
        var input=surface(for:object)
        if object.category=="nebula" {return input}
        guard let u=engine else{return input}
        let evidence=BodyEvidence.bundled
        let phaseIndex=u.catalog.objects.firstIndex(where:{$0.id == object.id}) ?? 0
        let phase=(Double(phaseIndex+1)*2.399963).truncatingRemainder(dividingBy:6.2832)
        let renderPeriod=renderRotationDays(for:object)
        let spin=renderPeriod.flatMap{$0 == 0 ? nil : OrbitalElements.wrap(2*Double.pi*day/$0)} ?? 0
        let frame=CartographicFrame.frame(for:object.id,day:day)
        input.axis=frame?.pole ?? input.axis
        input.spin=spin+phase
        input.primeMeridian=frame?.prime ?? CartographicFrame.referenceMeridian(axis:input.axis,angle:input.spin)
        let source=Illumination.source(for:object.id,catalog:u.catalog)
        if let p=positions[object.id],let q=positions[source],let direction=RotationModel.unit(q-p) {
            input.light=direction
        }
        if let p=positions[object.id],let host=object.parent,let q=positions[host] {
            input.parentDirection=RotationModel.unit(q-p)
        }
        if object.category == "comet" {
            input.procedural.w=CometAppearance.comaStrength(id:object.id,positions:positions)
        }
        if detail || object.id == "io" {
            // Keep Io's physical shadows and reflected light continuous across map zoom.
            input.lighting=SurfaceGeometry.lighting(for:object.id,catalog:u.catalog,positions:positions,evidence:evidence)
            if object.category == "exo" || object.category == "moon" {
                input.lighting.extraLights=SurfaceGeometry.companionLights(for:object.id,catalog:u.catalog,
                                                                         positions:positions,evidence:evidence)
            }
        } else {
            input.lighting=SurfaceGeometry.Lighting()
        }
        return input
    }

    func label(_ id: String) -> String {
        if NebulaCatalog.records[id] != nil {return "nebula.fixed"}
        if nearby.byID[id] != nil {return "nearby.source"}
        if id==V3101Binary.primary || id==V3101Binary.donor {return "v3101.motion"}
        return engine?.modelLabel(for:id) ?? "Нет расчёта"
    }
    func bodyOrbitSetup(_ id: String) -> Universe.BodyOrbitSetup? { engine?.bodyOrbitSetup(for: id) }
    private func auditLabels(_ universe:Universe)->[String:String] {
        let ids=Set(DistanceAuditRecord.Pair.primary.flatMap {[$0.origin,$0.target]})
        return Dictionary(uniqueKeysWithValues:ids.map {($0,universe.modelLabel(for:$0))})
    }

    private func auditBuild()->String {
        let installed=InstalledAppVersion()
        return installed.commit.map {installed.displayVersion+" ("+$0+")"} ?? installed.displayVersion
    }

    func distanceAuditSnapshot()->DistanceAuditRecord? {
        guard !loading,let universe=engine else{return nil}
        let current=sample(at:CACurrentMediaTime())
        let settings=DistanceAuditRecord.Settings(relativistic:universe.solar.relativistic,
                                                  adaptive:universe.solar.adaptive,
                                                  j2:universe.subsystems.contains{$0.engine.oblateness != nil})
        return DistanceAuditRecord(day:current.day,utc:simulationDate(current.day),positions:current.positions,
                                   labels:auditLabels(universe),mode:"map",build:auditBuild(),
                                   source:universe.source,settings:settings)
    }

    func distanceAuditSeries() async throws->[DistanceAuditRecord] {
        guard !loading,let current=engine else{throw PhysicsError.invalidState}
        let start=current.day
        let epochs=DistanceAuditRecord.offsets.map { offset in
            (day:start+offset,utc:simulationDate(start+offset))
        }
        let build=auditBuild()
        let ids=Set(DistanceAuditRecord.Pair.primary.flatMap {[$0.origin,$0.target]})
        let settings=DistanceAuditRecord.Settings(relativistic:current.solar.relativistic,
                                                  adaptive:current.solar.adaptive,
                                                  j2:current.subsystems.contains{$0.engine.oblateness != nil})
        return try await Task.detached(priority:.userInitiated) {
            var copy=current
            var records:[DistanceAuditRecord]=[]
            for epoch in epochs {
                // Advance only the copied engine. Yield cancellation boundaries
                // without altering the app clock, camera, or current trajectory.
                while copy.day<epoch.day {
                    try Task.checkCancellation()
                    try copy.advance(to:min(epoch.day,copy.day+1))
                }
                let labels=Dictionary(uniqueKeysWithValues:ids.map {($0,copy.modelLabel(for:$0))})
                records.append(DistanceAuditRecord(day:copy.day,utc:epoch.utc,positions:copy.positions,
                                                  labels:labels,mode:"series",build:build,
                                                  source:copy.source,settings:settings))
            }
            return records
        }.value
    }

    func distance(_ id: String, from origin: String = "sun") -> Double? {
        guard let a = positions[id],let b = positions[origin] else { return nil }
        return norm(a-b)
    }
}

@MainActor final class MapCamera:ObservableObject {
    private enum Motion {
        case flight(MapCameraFlight,id:String,fallback:Vector)
        case zoom(MapPointZoom,center:Vector?)
    }

    weak var model:SolarModel?
    @Published private var viewport=MapCameraViewport()
    @Published private var orbit=MapOrbitCamera()
    private var perspective=false
    @Published private var eventView:EventViewingBasis?
    @Published var selected="sun"
    @Published var focus="sun"
    @Published private var motion:Motion?
    private var started=0.0
    private var finishTask:Task<Void,Never>?
    private var viewportSize=CGSize(width:390,height:760)

    var trackingID:String? {
        if case let .flight(_,id,_)? = motion {return id}
        return viewport.center == nil ? focus : nil
    }

    func updateViewportSize(_ value:CGSize) {
        if value.width>0,value.height>0 {viewportSize=value}
    }

    private func renderViewport(at wall: Double, positions:[String:Vector]) -> MapCameraViewport {
        guard let motion else{return viewport}
        let elapsed=max(0,wall-started)
        switch motion {
        case let .flight(path,id,fallback):
            let pose=path.pose(progress:elapsed/path.duration,target:positions[id] ?? fallback)
            return MapCameraViewport(center:pose.center,scale:pose.scale,pan:pose.pan)
        case let .zoom(path,center):
            let pose=path.pose(progress:elapsed/0.30)
            return MapCameraViewport(center:center,scale:pose.scale,pan:pose.pan)
        }
    }

    func projection(size:CGSize,positions:[String:Vector],wall:Double)->MapProjection {
        var projection=renderViewport(at:wall,positions:positions).projection(
            size:SIMD2(Double(size.width),Double(size.height)),following:positions[focus],side:false)
        projection.eventView=eventView
        if perspective { projection.cameraBasis=orbit.basis }
        return projection
    }

    func setPerspective(_ enabled:Bool) {
        guard perspective != enabled else{return}
        beginManualInteraction()
        perspective=enabled
        viewport.pan = .zero
        eventView=nil
    }

    func clearEventView() {eventView=nil}

    func show(_ event:AstronomicalEvent,body:Catalog.Body,positions:[String:Vector]) {
        stopMotion()
        let direction=positions["sun"].flatMap {sun in positions[body.id].map {sun-$0}}
        eventView=direction.flatMap {EventViewingBasis(towardLight:$0)}
        selected=event.targetID;focus=event.targetID
        let screenRadius=0.38*Double(min(viewportSize.width,viewportSize.height))
        let radius=max(1,body.radius ?? 1)
        viewport=MapCameraViewport(center:nil,scale:screenRadius*149597870.7/radius)
    }

    private func stopMotion() {
        finishTask?.cancel()
        finishTask=nil
        motion=nil
    }

    private func startMotion(_ motion:Motion, duration:Double) {
        started=CACurrentMediaTime()
        self.motion=motion
        finishTask=Task { [weak self] in
            do {try await Task.sleep(for:.seconds(duration))} catch {return}
            guard let self,let motion=self.motion else{return}
            switch motion {
            case let .flight(path,id,_):
                self.focus=id
                self.viewport=MapCameraViewport(center:nil,scale:path.goal)
            case let .zoom(path,center):
                let pose=path.pose(progress:1)
                self.viewport=MapCameraViewport(center:center,scale:pose.scale,pan:pose.pan)
            }
            self.motion=nil
            self.finishTask=nil
        }
    }

    private func animate(to id:String,scale requested:Double) {
        clearEventView()
        let now=CACurrentMediaTime()
        let sample=model?.sample(at:now).positions ?? [:]
        let positions=model?.mapPositions(sample,including:[id,selected,focus]) ?? sample
        let visible=renderViewport(at:now,positions:positions)
        stopMotion()
        let size=SIMD2(Double(viewportSize.width),Double(viewportSize.height))
        let goal=min(1e9,max(1e-6,requested))
        selected=id
        guard let target=positions[id],!UIAccessibility.isReduceMotionEnabled else {
            focus=id;viewport=MapCameraViewport(center:nil,scale:goal)
            return
        }
        let from=visible.origin(following:positions[focus])
        if norm(from-target)<1e-12 && abs(log(goal/visible.scale))<1e-6 && visible.pan == .zero {
            focus=id
            viewport=MapCameraViewport(center:nil,scale:goal)
            return
        }
        let start=MapCameraFlight.Pose(center:from,scale:visible.scale,pan:visible.pan)
        viewport=MapCameraViewport(center:from,scale:visible.scale,pan:visible.pan)
        let path=MapCameraFlight(start:start,target:target,goal:goal,viewport:size,cameraBasis:perspective ? orbit.basis:nil)
        startMotion(.flight(path,id:id,fallback:target),duration:path.duration)
    }

    func beginManualInteraction() {
        guard motion != nil else{return}
        let wall=CACurrentMediaTime()
        let sample=model?.sample(at:wall).positions ?? [:]
        viewport=renderViewport(at:wall,positions:model?.mapPositions(sample,including:[selected,focus]) ?? sample)
        stopMotion()
        // Interrupt a flight in place. If we're already following an object
        // (including during a zoom), gestures only change the screen offset.
    }

    func move(_ delta:CGSize) {
        guard delta != .zero else {return}
        beginManualInteraction()
        if perspective {
            clearEventView()
            orbit.rotate(horizontal:Double(delta.width),vertical:Double(delta.height))
        } else {
            viewport.translate(SIMD2(Double(delta.width),Double(delta.height)))
        }
    }

    func zoom(by factor:CGFloat,from old:CGPoint,to new:CGPoint,size:CGSize) {
        guard factor.isFinite,factor>0 else{return}
        beginManualInteraction()
        let dimensions=SIMD2(Double(size.width),Double(size.height))
        let factor=Double(factor)
        viewport.zoom(by:factor,from:SIMD2(Double(old.x),Double(old.y)),
                      to:SIMD2(Double(new.x),Double(new.y)),size:dimensions)
    }

    func doubleTapZoom(at point:CGPoint,size:CGSize) {
        if UIAccessibility.isReduceMotionEnabled { zoom(by:2,from:point,to:point,size:size);return }
        beginManualInteraction()
        let scale=viewport.scale
        let target=min(MapCameraViewport.maximumScale,scale*2)
        guard target>scale else {return}
        let anchor=SIMD2(Double(point.x-size.width/2),Double(point.y-size.height/2))
        let path=MapPointZoom(scale:scale,targetScale:target,pan:viewport.pan,anchor:anchor)
        startMotion(.zoom(path,center:viewport.center),duration:0.30)
    }

    func home() {animate(to:"sun",scale:5)}
    func fly(to b:Catalog.Body) {
        let small=["craft","scope","meteor"].contains(b.category)
        let target:Double
        if let nebula=NebulaCatalog.records[b.id] {
            target=100/nebula.radiusAU
        } else if b.mode=="nearby" {
            target=MapBodyPresentation.approachScale(radiusKm:CatalogStarNavigation.illustrativeRadiusKm)
        } else if !small,let r=b.radius,r>0.1 {
            target=MapBodyPresentation.approachScale(radiusKm:r)
        } else if let m=model,let p=m.positions[b.id],let host=b.parent.flatMap({m.positions[$0]}),norm(p-host)>1e-12 {
            // Spacecraft and telescopes: frame the craft together with the body it belongs to.
            target=80/norm(p-host)
        } else if let a=b.axis,a>0 {target=100/a}
        else if let a=b.a,a>0 {target=90/a}
        else {target=5}
        animate(to:b.id,scale:target)
    }
    func system(of b:Catalog.Body,objects:[Catalog.Body]) {
        let host=b.parent ?? b.id
        let outer=objects.filter{$0.parent==host}.compactMap{$0.axis ?? $0.a}.max() ?? 0
        let hostBody=objects.first{$0.id==host} ?? b
        _=hostBody
        animate(to:host,scale:outer>0 ? 130/outer:5)
    }
}


private enum MapSheet: String, Identifiable {
    case search, details, eclipses
    var id: String { rawValue }
}

private enum MainPage: Hashable {
    case space, sky, simulations, settings
}

struct RootView: View {
    @StateObject private var model=SolarModel()
    @StateObject private var camera=MapCamera()
    @StateObject private var liveActivities=EclipseActivityController()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var introReduceMotion
    @Environment(\.accessibilityDimFlashingLights) private var introDimFlashes
    @State private var mapSheet: MapSheet?
    @State private var pendingBodyLink: String?
    @State private var eventJumpFailed=false
    @State private var pendingSetupRoute: SystemSurfaceRoute?
    @AppStorage(FirstLaunchPreferences.completedKey) private var setupComplete=false
    @AppStorage("intro.enabled") private var introEnabled=true
    @AppStorage(LaunchVideoStore.styleKey) private var introStyle=LaunchVideoStore.particles
    @State private var introVisible=true
    @State private var page: MainPage = .space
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
            page=next
            NativeHaptics.control()
        })
    }

    private func finishIntro() {
        if introReduceMotion { introVisible=false }
        else { withAnimation(.easeOut(duration:0.20)) { introVisible=false } }
    }

    @State private var searchedBodyDetails:Catalog.Body?

    private var workspace:some View {
        TabView(selection:tabSelection) {
            Tab("Космос",systemImage:"globe.americas",value:MainPage.space) {
                if introEnabled && introVisible {
                    Color.black.ignoresSafeArea()
                } else {
                    SolarMap(model:model,camera:camera,hideUI:$hideUI,
                             showCalendar:{mapSheet = .eclipses},showSearch:{mapSheet = .search},
                             showObject:{searchedBodyDetails=nil;mapSheet = .details})
                        .transition(.identity)
                }
            }
            Tab("skyAR.tab",systemImage:"camera.viewfinder",value:MainPage.sky) {
                if page == .sky && !(introEnabled && introVisible) {
                    SkyARTab(model:model)
                } else {
                    Color.black.ignoresSafeArea()
                }
            }
            Tab("Симуляции",systemImage:"sparkles",value:MainPage.simulations) {
                SimulationMenu()
            }
            Tab("Настройки",systemImage:"gearshape",value:MainPage.settings) {
                PhysicsSettings(model:model,liveActivities:liveActivities,openEvent:openEvent,openSkyAR:openSkyAR)
            }
        }
        .sheet(item:$mapSheet) { sheet in
            switch sheet {
            case .search:
                CatalogSearchSheet(objects:model.searchObjects) { body in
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
            case .eclipses:
                NavigationStack {
                    EclipseCalendarView(liveActivities:liveActivities,canOpen:!model.loading && !model.objects.isEmpty,openEvent:openEvent)
                        .toolbar { Button("Готово") { mapSheet=nil } }
                }
            }
        }
        .overlay {
            if introEnabled && introVisible {
                Group {
                    if introStyle == LaunchVideoStore.video && !introReduceMotion && !introDimFlashes,
                       let url = LaunchVideoStore.installedURL {
                        LaunchVideoIntro(url: url, onFinish: finishIntro)
                    } else {
                        IntroView(onFinish: finishIntro)
                    }
                }
                .transition(.opacity).zIndex(100)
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
            guard scenePhase == .active else{return}
            let period=camera.trackingID.flatMap { id in model.objects.first{$0.id==id}?.period }
            let rotationDays = mapSheet == .details
                ? model.body(camera.selected).flatMap { model.previewRotationDays(for:$0) }
                : nil
            model.tick(period:period,surfaceRotationDays:rotationDays,fps:mapFPS)
        }
    }

    private func openSkyAR() {
        hideUI=false
        page = .sky
    }

    private func finishSetup(_ name:String?,_ preferences:FirstLaunchPreferences?) {
        // The welcome screen already introduces the app; don't replay the intro
        // in this session. The user's intro preference is not changed.
        introVisible=false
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
        introVisible=false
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
            guard let body=model.objects.first(where:{$0.id==event.targetID}) else{return}
            camera.show(event,body:body,positions:model.positions)
        },onFailure:{eventJumpFailed=true}) else{return}
        NativeHaptics.selection()
        pendingBodyLink=nil;mapSheet=nil;hideUI=false;page = .space
    }

    private func openPendingBody() {
        guard let id=pendingBodyLink, let body=model.objects.first(where:{$0.id==id}) else { return }
        pendingBodyLink=nil
        camera.fly(to:body)
    }
}

struct SolarMap: View {
    @ObservedObject var model: SolarModel
    @ObservedObject var camera: MapCamera
    @Binding var hideUI:Bool
    let showCalendar,showSearch,showObject:()->Void
    @AppStorage("graphics.orbits") private var showOrbits=true
    @AppStorage(MapGuideVisibility.preferenceKey) private var orbitBrightness=MapGuideVisibility.defaultBrightness
    @AppStorage("graphics.belts") private var showBelts=true
    @AppStorage(MapVisualTuning.key) private var mapTuning=Data()
    @AppStorage(MapEDR.preferenceKey) private var mapHDR=false
    @AppStorage("graphics.labels") private var showLabels=true
    @AppStorage(MapOrbitCamera.preferenceKey) private var perspectiveMap=false
    @AppStorage(FirstLaunchPreferences.frameRateKey) private var mapFPS=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    @AppStorage(MapFrameMeter.settingKey) private var showFrameMeter=false
    @State private var frameMeter = MapFrameMeter()
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var mapVisible=false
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
                            Button("event.calendar.title",systemImage:"moon.stars",action:showCalendar)
                            if model.viewingEvent {
                                Button("event.return-now",systemImage:"clock.arrow.circlepath") {
                                    model.jump(to:Date(),afterInstall:{camera.clearEventView()})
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
                            showSearch()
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
                            showObject()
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
                    Color.black
                    MapMetalView(frame:scene,fps:mapFPS,textureLimit:textureLimit,hdrEnabled:mapHDR,
                                 presentationMeter:showFrameMeter && mapVisible && scenePhase == .active && !hideUI ? frameMeter:nil)
                        .id(mapHDR)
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
        let radius:CGFloat
        let depth:Double
        let isMarker:Bool
        var guideOpacity:Double
        var projectedRadius:Double=0
    }

    private func visibleObjects(projection:MapProjection,positions:[String:Vector],
                                selectedID:String,focusID:String,tuning:MapVisualTuning) -> [MapItem] {
        let zoom=projection.scale,size=projection.size
        let span=max(1,min(size.x,size.y)*0.95)/zoom
        let strength=tuning.value(.distanceFade)
        let rangeCenter=projection.rangeCenter
        var visible:[MapItem]=model.objects.compactMap { b in
            guard let p=positions[b.id],let apparentScale=projection.localScale(at:p) else {return nil}
            if b.category != "craft", b.id != focusID && b.id != selectedID,let host=b.parent,let h=positions[host],
               norm(p-h)*apparentScale < 12 {return nil}
            let at=projection.point(p)
            let nebula=NebulaCatalog.records[b.id]
            let physical=(nebula?.radiusAU ?? (b.radius ?? 0)/149597870.7)*apparentScale
            let priority=b.id==selectedID || b.id==focusID
            if nebula != nil && !priority && norm(p-rangeCenter)>max(span*4,12*(nebula?.radiusAU ?? 0)) {return nil}
            let isMarker=b.category=="craft" || b.category=="scope" || b.category=="meteor" || (nebula != nil && physical<3)
            let screenBased=b.category != "star" && b.category != "meteor" && b.category != "scope"
            let distant=MapDetailVisibility.bodyRangeOpacity(worldDistance:screenBased ? 0:norm(p-rangeCenter),
                screenOffset:at-size/2,scale:zoom,reference:span,strength:strength,
                priority:priority,screenBased:screenBased)
            let resolved=isMarker ? 0:min(1,max(0,(physical-1)/6))
            let detail=max(distant,resolved)
            let minimum=b.id=="sun" ? 4.0:2.0
            // Shrink only the minimum UI dot, never the physical radius.
            let radius=min(1e8,max(minimum*detail,physical))
            guard (isMarker ? detail>0 : radius>=0.35) else{return nil}
            let atmosphereHalo=Double(SurfaceGeometry.atmosphere[b.id]?.w ?? 0)
            let proceduralHalo=b.category == "star" ? 0.5 : (b.category == "exo" ? 0.10 : 0)
            let shape=SurfaceGeometry.elongation[b.id] ?? 1
            let extentFactor=b.category == "comet" ? CometAppearance.maximumExtent
                : b.id == "saturn" ? 2.2 : b.pulsarPeriod != nil ? 7 : shape*(1+max(atmosphereHalo,proceduralHalo))
            let stellarExtent=(b.id=="sun" || b.category=="star") && b.pulsarPeriod==nil
                ? StellarGlareStyle.extent(radius:radius,shortEdge:min(size.x,size.y),spread:tuning.value(.glowSize)) : 0
            let extent=max(radius*(nebula == nil ? extentFactor:1.18),stellarExtent)
            guard at.x.isFinite,at.y.isFinite,at.x+extent>=0,at.y+extent>=0,
                  at.x-extent<=size.x,at.y-extent<=size.y else {return nil}
            return MapItem(body:b,point:CGPoint(x:at.x,y:at.y),radius:CGFloat(radius),
                           depth:projection.depth(p),isMarker:isMarker,guideOpacity:detail,projectedRadius:physical)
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
        for (star,alpha) in model.neighbors(in:projection) where star.body.id != selectedID && star.body.id != focusID {
            addNeighbor(star,opacity:alpha,priority:false)
        }
        let occluders=visible.compactMap { item -> (item:MapItem,radius:Double)? in
            guard !item.isMarker,item.body.category != "comet",item.body.category != "nebula",
                  let physicalRadius=item.body.radius,physicalRadius.isFinite,physicalRadius>0 else{return nil}
            // Use the whole spherical disc, or the inner opaque disc for
            // elongated/oblate bodies. Do not block with atmospheres or rings.
            let flattening=SurfaceGeometry.flattening[item.body.id] ?? 0
            let elongation=SurfaceGeometry.elongation[item.body.id] ?? 1
            let radius=Double(item.radius)*min(1-flattening,1/elongation)
            return radius>=5 ? (item,radius):nil
        }
        return visible.compactMap { original in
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
        let dots=showBelts ? (projection.scale<0.08 ? Belts.population.oort:model.beltPositions(at:sample.day)):[]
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
            if b.mode=="nearby",dot {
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
                let focused=b.id==selectedID || b.id==focusID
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
                let drawRadius=resolvedPlanetLike ? CGFloat(max(1.15,angularRadius)):item.radius
                surfaces.append(MapSurface(id:b.id,point:item.point,radius:drawRadius,depth:item.depth,
                                           input:model.mapSurface(for:b,day:sample.day,positions:positions,
                                                                   detail:drawRadius>=8),color:color))
                if dotMix>0 {
                    markers.append(.dot(item.point,SIMD4(color,Float(dotMix)*guideOpacity),1.65))
                }
            }
            let guide=min(1,MapMarkerStyle.planetGuideOpacity(category:b.category,id:b.id,radius:Double(item.radius))
                            * tuning.value(.planetGuide))*item.guideOpacity
            if guide>0 {
                let tint=color*0.55+SIMD3<Float>(repeating:0.45)
                // A UI-only light under the planet, not an atmospheric or ring model.
                priorityMarkers.append(.glow(item.point,max(3,item.radius),
                                             SIMD4(tint,Float(guide)*0.48),8))
            }
            if b.id==selectedID,guideOpacity>0,angularRadius<1.15,!resolvedPlanetLike {
                let radius=max(2.5,item.radius)
                let spread=Float(max(9,min(22,radius*0.16)))
                let tint=color*0.35+SIMD3<Float>(repeating:0.65)
                priorityMarkers.append(.glow(item.point,radius,SIMD4(tint,0.78*guideOpacity),spread))
            }
            let catalogLabel=b.mode=="nearby" && !focused
            if catalogLabel && (guideOpacity<0.26 || catalogCaptions>=14) {continue}
            guard showLabels,guideOpacity>0,tuning.value(.labelOpacity)>0,b.category != "meteor",
                  let y=MapLabelPlacement.verticalCenter(bodyY:Double(item.point.y),radius:guide>0.3 ? max(4.2,Double(item.radius)):Double(item.radius),
                                                         viewportHeight:projection.size.y,
                                                         priority:focused && b.category=="star") else {continue}
            let rank=b.id==selectedID ? 0:(b.id==focusID || b.id=="sun") ? 1:(b.category=="planet" || b.category=="dwarf") ? 2:(catalogLabel ? 4:3)
            if catalogLabel {catalogCaptions+=1}
            let title=b.mode=="nearby" ? b.name:localization.localizedString(forKey:b.name,value:b.name,table:nil)
            captions.append(MapOverlayCaption(text:title,point:CGPoint(x:item.point.x,y:CGFloat(y)),
                                               rank:rank,radius:item.radius,opacity:guideOpacity,
                                               bodyY:catalogLabel ? nil:item.point.y))
        }
        let mission=showOrbits ? model.missionPath(for:selectedID,in:sample):[]
        return MapRenderFrame(projection:projection,orbits:paths,belts:dots,mission:mission,
                              missionOpacity:Float(max(0,min(1,orbitBrightness))*0.62),
                              surfaces:surfaces.sorted{$0.depth<$1.depth},markers:markers+priorityMarkers,
                              captions:captions.sorted{$0.rank == $1.rank ? $0.radius>$1.radius:$0.rank<$1.rank},tuning:tuning)
    }
}

struct BodyDetails: View {
    @Environment(\.locale) private var cardLocale
    @State private var missionMedia:MissionMediaLink?
    let object: Catalog.Body
    @ObservedObject var model: SolarModel
    @Environment(\.dismiss) private var dismiss
    private var canOrbitPreview: Bool {
        ["planet","dwarf","moon","exo","comet","star","nebula"].contains(object.category)
    }
    private var surfaceColor: SIMD3<Float> {
        BodyColor.rgb(object.color) ?? SIMD3(repeating:0.7)
    }
    private var surfaceDisclosure: String {
        if object.category=="nebula" {return "nebula.model"}
        if object.mode=="nearby" {return "nearby.surfaceModel"}
        if object.pulsarPeriod != nil {
            return object.pulsarRadio == true
                ? "Измеренный радиопериод. Геометрия лучей и голубое свечение условны."
                : "Измеренный рентгеновский период. Тепловые пятна условны; радиолучи не показаны."
        }
        if object.category == "comet" {
            return object.id == "67p" ? "comet.appearance.67p" : "comet.appearance.nucleus"
        }
        if object.id == "triton" {
            return "surface.voyager-triton.disclosure"
        }
        if object.id == "pluto" || object.id == "charon" {
            return "surface.new-horizons.disclosure"
        }
        if object.category == "exo" {
            return "Визуальная гипотеза по параметрам каталога, не снимок поверхности. Свет от родительской звезды."
        }
        if object.id == "sun" || object.category == "star" {
            return "Процедурная фотосфера. Цвет и зернистость оцениваются по спектральному классу, детали условны."
        }
        return "Исходная карта при наличии; иначе условная процедурная поверхность. Ориентация и направление света берутся из модели."
    }

    var body: some View {
        let setup=model.bodyOrbitSetup(object.id)
        NavigationStack {
            List {
                if object.id==V3101Binary.primary || object.id==V3101Binary.donor {
                    Section("v3101.accretion") {
                        AccretionPairView(model:model).listRowInsets(EdgeInsets())
                        VStack(alignment:.leading,spacing:5) {
                            Label("v3101.drag",systemImage:"hand.draw")
                            Text("v3101.disclosure")
                        }.font(.caption).foregroundStyle(.secondary)
                    }
                }
                if BodySurfacePreview.supports(object) {
                    let surface=model.surface(for:object)
                    Section("card.appearance") {
                        BodySurfacePreview(id:object.id,input:surface,color:surfaceColor,
                                           canOrbit:canOrbitPreview,liveClock:object.category != "nebula" && !model.loading && model.timeRate>1,
                                           sampleSurface:{ wall in model.previewSurface(for:object,at:wall) })
                            .id(object.id)
                            .frame(height:300)
                            .listRowInsets(EdgeInsets())
                        VStack(alignment:.leading,spacing:6) {
                            if canOrbitPreview {
                                Label("preview.drag",systemImage:"hand.draw").accessibilityHidden(true)
                            }
                            Text(LocalizedStringKey(surfaceDisclosure))
                        }.font(.caption).foregroundStyle(.secondary)
                        if object.category != "nebula" {
                            SurfaceAttribution(bodyID:object.id,usesAtlas:surface.usesAtlas)
                        }
                    }
                }
                Section("card.overview") {
                    if object.category == "exo" {
                        let record=BodyEvidence.bundled?.bodies[object.id]
                        let facts=ExoplanetCardFacts(body:object,record:record)
                        Text(LocalizedStringKey(record?.status == .candidate ? "catalog.candidate.title" : "card.exoplanet"))
                        LabeledContent {
                            Text(facts.type.typeTitle)
                        } label: {
                            Text("card.exoplanet.type")
                        }
                        if facts.type == .unknown,facts.visualModel != .unknown {
                            LabeledContent {
                                Text(facts.visualModel.visualTitle)
                            } label: {
                                Text("card.exoplanet.visual")
                            }
                        }
                        LabeledContent {
                            if let temperature=facts.equilibriumTemperatureK {
                                Text(verbatim:temperature.formatted(.number.precision(.fractionLength(0...1)).locale(cardLocale))+" K")
                            } else {
                                Text("card.exoplanet.noData")
                            }
                        } label: {
                            Text("card.exoplanet.temperature")
                        }
                    }
                    else { Text(LocalizedStringKey(object.type ?? object.category)) }
                    if object.category != "exo",object.pulsarPeriod == nil,
                       let description=object.description,!description.isEmpty {
                        Text(LocalizedStringKey(description)).font(.subheadline).foregroundStyle(.secondary)
                    }
                    VStack(alignment:.leading,spacing:3) {
                        Text("card.motionModel").font(.caption).foregroundStyle(.secondary)
                        Text(LocalizedStringKey(model.label(object.id)))
                    }.accessibilityElement(children:.combine)
                }
                if let nebula=NebulaCatalog.records[object.id] {
                    Section("nebula.observations") {
                        LabeledContent("nebula.distance") {
                            Text(nebula.distanceLY,format:.number.precision(.fractionLength(0))) + Text("nearby.ly")
                        }
                        LabeledContent("nebula.stars") {Text(LocalizedStringKey(nebula.stellarKey))}
                        if let previewURL=URL(string:nebula.imagePreview) {
                            AsyncImage(url:previewURL) { phase in
                                switch phase {
                                case .success(let photo):
                                    photo.resizable().scaledToFit()
                                        .frame(maxWidth:.infinity,maxHeight:260)
                                        .clipShape(.rect(cornerRadius:10))
                                        .accessibilityLabel(Text("nebula.nasaPhoto"))
                                case .failure:
                                    Label("gallery.unavailable",systemImage:"photo")
                                        .font(.footnote).foregroundStyle(.secondary)
                                default:
                                    ProgressView()
                                        .frame(maxWidth:.infinity,minHeight:90)
                                        .accessibilityLabel(Text("gallery.loading"))
                                }
                            }
                        }
                        if let imageURL=URL(string:nebula.imagePage) {
                            Link(destination:imageURL) {Label("nebula.nasaPhoto",systemImage:"photo")}
                            Text(verbatim:nebula.credits).font(.caption).foregroundStyle(.secondary)
                        }
                        if let coordinateURL=URL(string:"https://simbad.cds.unistra.fr/simbad/sim-id?Ident=\(object.id)") {
                            Link("nebula.coordinates",destination:coordinateURL)
                        }
                    }
                }
                if object.mode=="nearby",let position=model.position(object.id) {
                    Section("nearby.source") {
                        LabeledContent("nearby.distance") {
                            Text(norm(position)/63241.077,format:.number.precision(.fractionLength(2))) + Text("nearby.ly")
                        }
                        Link("nearby.catalog",destination:URL(string:"https://doi.org/10.26093/cds/vizier.36700019")!)
                    }
                }
                Section {
                    if BodyGallery.bundled?.photos(for:object.id).isEmpty == false {
                        let galleryTitle:LocalizedStringKey = (object.category=="scope" || object.category=="craft")
                            ? "mission.media.hardware":"card.gallery"
                        NavigationLink {
                            List { BodyGallerySection(bodyID:object.id) }
                                .navigationTitle(galleryTitle).navigationBarTitleDisplayMode(.inline)
                        } label: {
                            Label(galleryTitle,systemImage:"photo.on.rectangle")
                        }
                    }
                    NavigationLink {
                        BodyCalculationDetails(object:object,setup:setup,position:model.position(object.id))
                    } label: {
                        Label("card.calculation",systemImage:"function")
                    }
                }
                if let motion=model.missionMetrics(object.id) {
                    Section("missions.position") {
                        LabeledContent(LocalizedStringKey(motion.local ? "missions.speed.mercury" : "missions.speed.sun")) {
                            Text(motion.speed,format:.number.precision(.fractionLength(1...2))) + Text("missions.kms")
                        }
                        if let distance=motion.distance {
                            LabeledContent(LocalizedStringKey(motion.local ? "missions.distance.mercury" : "missions.distance.jupiter")) {
                                Text(distance,format:.number.precision(.fractionLength(0))) + Text("missions.km")
                            }
                        }
                    }
                }
                MissionMediaSection(sources:MissionMediaLink.sources(for:object.id)) { missionMedia=$0 }
                BodyEvidenceView(object:object,usesPublishedPeriod:setup?.circular != nil)
            }
            .navigationTitle(LocalizedStringKey(object.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Готово") { dismiss() } }
        }
        .fullScreenCover(item:$missionMedia) { source in
            MissionMediaBrowser(url:source.url)
        }
    }
}

private struct BodyCalculationDetails: View {
    let object:Catalog.Body
    let setup:Universe.BodyOrbitSetup?
    let position:Vector?
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            if let setup {
                Section("В расчёте орбиты") {
                    if let orbit = setup.circular {
                        LabeledContent("Начальный период, сут.", value: orbitNumber(orbit.period))
                        LabeledContent(orbit.eccentricity>0 ? "a (AU)" : "Начальный радиус, а.е.", value: orbitNumber(orbit.radius))
                        if let inclination=orbit.inclination {
                            LabeledContent("i (sky), °",value:orbitNumber(inclination))
                            if let node=orbit.nodeDegrees {
                                LabeledContent("Ω, °",value:orbitNumber(node))
                            }
                            Text(verbatim:!orbit.inclinationKnown ? "i, Ω: assumed model" : (orbit.nodeKnown ? "i, Ω: published" : "i: published; Ω: model"))
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            Text("Плоскость орбиты — условная; измеренное наклонение не подключено.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        LabeledContent("e (model)",value:orbitNumber(orbit.eccentricity))
                        if let observed=orbit.publishedEccentricity {
                            LabeledContent("e (published)",value:orbitNumber(observed))
                        }
                        if let limit=orbit.eccentricityUpperLimit {
                            LabeledContent("e (upper limit)",value:orbitNumber(limit))
                        }
                        if orbit.publishedCircularFit {
                            Text("В опубликованном решении эксцентриситет принят равным нулю; это не измерение нулевого эксцентриситета.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.usesCircularScenario {
                            Text("Круговая модель согласуется с наблюдениями; опубликованные оценки не считаются точными значениями.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.periapsisKnown && orbit.eccentricity>0 {
                            Text(verbatim:"ω: published").font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.eccentricity>0 {
                            Text(verbatim:"ω: model").font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.publishedEccentricity == nil {
                            Text("Круговая орбита — начальное приближение модели.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        if let epoch=orbit.phaseEpochJD {
                            LabeledContent(orbit.conjunctionAnchor ? "JD₀ (conjunction)" : "JD₀ (epoch)",value:epoch.formatted(.number.precision(.fractionLength(4...6)).locale(locale)))
                            if orbit.earlierFitPhase {
                                Text("Фаза приближённая: опорная эпоха и фазовый угол из более раннего орбитального решения; остальные элементы из более позднего решения.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            } else {
                                Text(verbatim:orbit.independentlyFittedPhase ? "Phase: independent approximate fit to published RV observations" : "Phase: approximate propagation from published epoch")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        } else {
                            Text(verbatim:"Phase: illustrative")
                                .font(.footnote).foregroundStyle(.secondary)
                            if let longitude=orbit.pendingMeanLongitudeDeg {
                                LabeledContent("λ (published), °",value:orbitNumber(longitude))
                                Text("Опорная эпоха средней долготы пока не подтверждена; значение не используется для начальной фазы.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            if let pending=orbit.pendingEpochJD {
                                LabeledContent("JD (published)",value:pending.formatted(.number.precision(.fractionLength(4...6)).locale(locale)))
                                Text("Соглашение об отсчёте фазы круговой орбиты пока не проверено; эпоха не используется в расчёте.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    } else if object.category == "exo" {
                        Text("Для начальной орбиты используются параметры исходной модели.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    LabeledContent("GM в расчёте, км³/с²", value: orbitNumber(setup.gmKm3S2))
                    if setup.minimumMass {
                        Text("Используется нижняя оценка массы, а не измеренная полная масса.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else if setup.gmKm3S2 == 0 {
                        Text("Пробное тело: движется под действием гравитации, но само её не создаёт в модели.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Параметры исходного каталога") {
                if !["craft","scope","meteor"].contains(object.category), let r = object.radius {
                    LabeledContent("Радиус",value:"\(r) км")
                }
                if let p = object.period { LabeledContent("Период в каталоге, сут.", value: orbitNumber(p)) }
                if let r = object.rotation { LabeledContent("Вращение",value:"\(r) сут.") }
                if let p = object.pulsarPeriod { LabeledContent("Период",value:"\(p) с") }
                if let m = object.massText { LabeledContent("Масса",value:m) }
                if let t = object.temperature { LabeledContent("Оценка температуры",value:"\(t) K") }
            }
            if let p=position {
                Section("ECLIPJ2000 · а.е.") {
                    Text("X: \(p.x,format:.number.precision(.significantDigits(12)))")
                    Text("Y: \(p.y,format:.number.precision(.significantDigits(12)))")
                    Text("Z: \(p.z,format:.number.precision(.significantDigits(12)))")
                }.font(.caption.monospacedDigit())
            }
        }
        .navigationTitle("card.calculation").navigationBarTitleDisplayMode(.inline)
    }

    private func orbitNumber(_ value:Double)->String {
        BodyEvidencePresentation(locale:locale).compact(value)
    }
}

private extension ExoplanetCardFacts.Family {
    // Use explicit keys: interpolating a LocalizedStringKey creates a format key.
    var typeTitle: LocalizedStringKey {
        switch self {
        case .rocky: return "card.exoplanet.type.rocky"
        case .subNeptune: return "card.exoplanet.type.subNeptune"
        case .neptune: return "card.exoplanet.type.neptune"
        case .gasGiant: return "card.exoplanet.type.gasGiant"
        case .unknown: return "card.exoplanet.type.unknown"
        }
    }

    var visualTitle: LocalizedStringKey {
        switch self {
        case .rocky: return "card.exoplanet.visual.rocky"
        case .subNeptune: return "card.exoplanet.visual.subNeptune"
        case .neptune: return "card.exoplanet.visual.neptune"
        case .gasGiant: return "card.exoplanet.visual.gasGiant"
        case .unknown: return "card.exoplanet.noData"
        }
    }
}
