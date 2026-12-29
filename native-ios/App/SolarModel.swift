import Foundation
import QuartzCore
import Combine

@MainActor final class SolarModel: ObservableObject {
    @Published private(set) var objects: [Catalog.Body] = []
    private(set) var searchIndex=CatalogSearchIndex(objects:[])
    private var nearby=NearbyMapStars(nil)
    func neighbors(in p:MapProjection)->[(NearbyMapStars.Star,Double)] {
        nearby.index.sample(for:p).map { (nearby.records[$0.id],$0.opacity) }
    }
    func neighbor(_ id:String)->NearbyMapStars.Star? {nearby.byID[id]}
    func body(_ id:String)->Catalog.Body? {
        nearby.byID[id]?.body ?? engine?.catalog.byID[id]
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
    // Full heliocentric recorded routes have immutable knots; only the
    // selected craft's actual interpolated anchor needs inserting per frame.
    private var recordedMissionPaths:[String:[(day:Double,position:Vector?)]]=[:]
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
        let knots:[(day:Double,position:Vector?)]
        if !local,let cached=recordedMissionPaths[id] {
            knots=cached
        } else {
            knots=(0...count).map { i in
                let day=i==count ? end:start+(end-start)*Double(i)/Double(count)
                return (day,track.position(at:day))
            }
            if !local {recordedMissionPaths[id]=knots}
        }
        var points:[Vector]=[]
        points.reserveCapacity(knots.count+1)
        var previous:Double?
        for knot in knots {
            if let prior=previous,prior<sample.day,sample.day<knot.day {points.append(current)}
            if let position=knot.position {points.append(host+position)}
            previous=knot.day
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
        didSet {
            UserDefaults.standard.set(relativistic,forKey:"physics.1pn")
            if oldValue != relativistic {updatePhysics()}
        }
    }
    @Published var adaptive = UserDefaults.standard.object(forKey:"physics.adaptive") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(adaptive,forKey:"physics.adaptive")
            if oldValue != adaptive {updatePhysics()}
        }
    }
    @Published var j2 = UserDefaults.standard.object(forKey:"physics.j2") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(j2,forKey:"physics.j2")
            if oldValue != j2 {updatePhysics()}
        }
    }
    @Published var timeRate = 1.0
    @Published private var preEventRate:Double?
    var viewingEvent:Bool {preEventRate != nil}
    private var engine: Universe?
    private var generation = 0
    private var surfacePhases:[String:Double]=[:]
    private var surfaceCache:[String:SurfaceInput]=[:]
    private var surfaceBaseCache:[String:SurfaceInput]=[:]
    private var planetArt:[String:PlanetArtParameters]=[:]
    private var planetArtWorker:Task<Void,Never>?
    private var currentPlanetArtID:String?
    private var queuedPlanetArtID:String?
    private var tickTask: Task<Void,Never>?
    private var rotation = RotationModel()
    private var belts = Belts()
    private var physics:Universe.Physics {
        Universe.Physics(relativistic:relativistic,adaptive:adaptive,j2:j2)
    }

    /// A pending batch still has the old flags. Invalidate only that batch,
    /// never an in-progress date change. Paused forecasts use the new flags too.
    private func updatePhysics() {
        if let task=tickTask {
            generation += 1
            task.cancel()
            tickTask=nil
        }
        engine?.apply(physics)
    }

    func start() async {
        guard engine == nil, !loading else { return }
        loading = true
        defer { loading = false }
        let initialDate=Date()
        guard let build = Self.builder(day:AstronomicalTime.tdbDays(initialDate),physics:physics) else {
            status = "Каталог не найден"; return
        }
        do {
            let result = try await Task.detached(priority:.userInitiated,operation:build).value
            install(result,at:initialDate)
        } catch { status = "Ошибка запуска: \(error)" }
    }

    /// Returns a closure that loads resources and builds the universe for a TDB day, or nil without a catalog.
    static func builder(day: Double,physics:Universe.Physics = .init()) -> (@Sendable () throws -> Universe)? {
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
            return try Universe.create(catalog:catalog,ephemeris:eph,lunar:lunar,craft:craft,day:day,
                                       evidence:BodyEvidence.bundled,physics:physics)
        }
    }

    /// Re-initializes the physical model at an arbitrary date (the integrator only moves forward).
    @discardableResult
    func jump(to newDate: Date,holdAtEvent:Bool=false,afterInstall:(()->Void)?=nil,onFailure:(()->Void)?=nil) -> Bool {
        guard !loading,let build = Self.builder(day:AstronomicalTime.tdbDays(newDate),physics:physics) else { return false }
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
        engine?.apply(physics)
        objects=universe.catalog.objects
        surfacePhases=Dictionary(uniqueKeysWithValues:objects.enumerated().map { index,object in
            (object.id,Self.surfacePhase(at:index))
        })
        nearby=NearbyMapStars.bundled
        let english=Bundle.main.path(forResource:"en",ofType:"lproj").flatMap(Bundle.init(path:))
        searchIndex=CatalogSearchIndex(objects:objects,englishName:{ key in
            english?.localizedString(forKey:key,value:key,table:nil) ?? key
        },evidence:BodyEvidence.bundled,neighbors:nearby.searchIndex)
        trackOnlyIDs=Set(objects.filter{$0.mode=="track"}.map(\.id))
        recordedMissionPaths.removeAll(keepingCapacity:true)
        epochDate=initialDate;epochDay=universe.day
        playback=MapPlayback(initial:universe.mapSample(),wall:CACurrentMediaTime())
        orbitReferences=universe.mapOrbitReferences()
        rotation=RotationModel();rotation.update(universe)
        belts=Belts();belts.reset(at:universe.day)
        beltBefore=nil;beltAfter=(universe.day,belts.positions)
        date=initialDate
        workerCapacity = .infinity
        surfaceCache.removeAll(keepingCapacity:true)
        surfaceBaseCache.removeAll(keepingCapacity:true)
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
        if let anchor=engine?.catalog.byID[V3101Binary.primary]?.position,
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
        var spin=rotation,particles=belts
        tickTask=Task { [weak self] in
            let worker=Task.detached(priority:.userInitiated) {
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
                self.surfaceBaseCache.removeAll(keepingCapacity:true)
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

    private static func surfacePhase(at index:Int)->Double {
        (Double(index+1)*2.399963).truncatingRemainder(dividingBy:6.2832)
    }

    private func renderRotationDays(for object: Catalog.Body) -> Double? {
        BodyEvidence.bundled?.bodies[object.id]?.renderingValue(.rotationDays)
            ?? (CartographicFrame.unknownLegacySpin.contains(object.id) ? nil : object.rotation)
    }

    func previewRotationDays(for object: Catalog.Body) -> Double? {
        guard BodySurfacePreview.supports(object),object.pulsarPeriod == nil else{return nil}
        return SurfacePreviewPlayback.rotationDays(id:object.id,fallback:renderRotationDays(for:object))
    }

    /// One local inference when inspecting an exoplanet, not for thousands of
    /// distant map bodies. The immediate renderer remains usable during inference.
    func preparePlanetArt(for id:String) async {
        guard let object=body(id),object.category=="exo",planetArt[id]==nil,
              currentPlanetArtID != id,PlanetArtAI.available else{return}
        // Keep at most one inference active; if the user browses quickly,
        // retain only the latest pending selection. The model lives above tabs.
        queuedPlanetArtID=id
        guard planetArtWorker == nil else{return}
        planetArtWorker=Task { [weak self] in
            guard let self else{return}
            await self.runPlanetArtQueue()
        }
    }

    private func runPlanetArtQueue() async {
        defer {currentPlanetArtID=nil;planetArtWorker=nil}
        while let id=queuedPlanetArtID {
            queuedPlanetArtID=nil
            guard let object=body(id),object.category=="exo",planetArt[id]==nil,
                  !Task.isCancelled,PlanetArtAI.available else{continue}
            currentPlanetArtID=id
            let profile=ProceduralAppearance.make(for:object,fallback:BodyColor.rgb(object.color) ?? SIMD3(repeating:0.7),
                                                    evidence:BodyEvidence.bundled?.bodies[id])
            if let art=await PlanetArtAI.generate(for:object,profile:profile),!Task.isCancelled {
                // Retain successful art across tabs and simulation time changes.
                // Do not edit records, orbital state or textures.
                objectWillChange.send()
                planetArt[id]=art
                surfaceCache.removeValue(forKey:id)
                surfaceBaseCache.removeValue(forKey:id)
            }
            currentPlanetArtID=nil
        }
    }

    func usesGeneratedPlanetArt(for id:String)->Bool {planetArt[id] != nil}

    func previewSurface(for object: Catalog.Body, at wall: Double) -> SurfaceInput {
        let presented=sample(at:wall)
        return mapSurface(for:object,day:presented.day,positions:presented.positions,detail:true)
    }

    func surface(for object: Catalog.Body) -> SurfaceInput {
        if let cached=surfaceCache[object.id]{return cached}
        var input=surfaceBase(for:object)
        guard object.category != "nebula",let u=engine else{return input}
        input.lighting=surfaceLighting(for:object,universe:u,positions:u.positions)
        surfaceCache[object.id]=input
        return input
    }

    /// Material, rotation and coarse light are shared by map/preview. Unlike
    /// the full body surface cache this does not perform eclipse/secondary
    /// light scans. Map detail computes them once at its presented epoch.
    private func surfaceBase(for object: Catalog.Body) -> SurfaceInput {
        if let cached=surfaceBaseCache[object.id]{return cached}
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
        let host = object.category == "exo" ? u.catalog.byID[sourceID]:nil
        let objectEvidence = BodyEvidence.bundled?.bodies[object.id]
        let hostEvidence = BodyEvidence.bundled?.bodies[sourceID]
        let profile = ProceduralAppearance.make(for:object,fallback:BodyColor.rgb(object.color) ?? SIMD3(repeating:0.7),
                                                evidence:objectEvidence,art:planetArt[object.id])
        let phase=surfacePhases[object.id] ?? Self.surfacePhase(at:0)
        let renderPeriod=renderRotationDays(for:object)
        let spin = renderPeriod.flatMap { $0 == 0 ? nil : OrbitalElements.wrap(2*Double.pi*u.day/$0) } ?? 0
        let prime=frame?.prime ?? CartographicFrame.referenceMeridian(axis:axis,angle:spin+phase)
        let signature=SurfaceSignature.make(for:object,appearance:profile)
        let result=SurfaceInput(axis:axis,light:source,spin:spin+phase,primeMeridian:prime,period:objectEvidence?.renderingValue(.pulseSeconds) ?? object.pulsarPeriod ?? 0,
                            radio:object.pulsarRadio ?? false,emissive:object.id == "sun" || object.category == "star",
                            parentDirection:object.parent.flatMap { id in
                                guard let p=u.positions[object.id],let q=u.positions[id] else{return nil}
                                return RotationModel.unit(q-p)
                            },procedural:SIMD4(profile.kind.rawValue,profile.seed,profile.upperCloudOpacity,
                                profile.kind == .comet ? CometAppearance.comaStrength(id:object.id,positions:u.positions) : profile.thermal),
                            proceduralAtmosphere:profile.envelopeAtmosphere,
                            traits:profile.traits,signature:signature.shader,sourceTint:ProceduralAppearance.illuminationTint(for:host,evidence:hostEvidence),
                            appearanceStyle:profile.style.rawValue,tint:profile.tint,
                            usesAtlas:!profile.excludesAtlas && object.pulsarPeriod == nil)
        surfaceBaseCache[object.id]=result
        return result
    }

    private func surfaceLighting(for object:Catalog.Body,universe:Universe,
                                 positions:[String:Vector])->SurfaceGeometry.Lighting {
        let evidence=BodyEvidence.bundled
        var lighting=SurfaceGeometry.lighting(for:object.id,catalog:universe.catalog,positions:positions,evidence:evidence)
        if object.category == "exo" || object.category == "moon" {
            lighting.extraLights=SurfaceGeometry.companionLights(for:object.id,catalog:universe.catalog,
                                                                 positions:positions,evidence:evidence)
        }
        return lighting
    }

    func mapSurface(for object: Catalog.Body, day: Double, positions: [String:Vector], detail: Bool) -> SurfaceInput {
        var input=surfaceBase(for:object)
        if object.category=="nebula" {return input}
        guard let u=engine else{return input}
        let phase=surfacePhases[object.id] ?? Self.surfacePhase(at:0)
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
            input.lighting=surfaceLighting(for:object,universe:u,positions:positions)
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
        let worker=Task.detached(priority:.userInitiated) {
            var copy=current
            var records:[DistanceAuditRecord]=[]
            for epoch in epochs {
                try Task.checkCancellation()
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
        }
        return try await withTaskCancellationHandler(operation: {
            try await worker.value
        }, onCancel: {
            worker.cancel()
        })
    }

    func distance(_ id: String, from origin: String = "sun") -> Double? {
        let snapshot=mapPositions(positions,including:[id,origin])
        guard let a=snapshot[id],let b=snapshot[origin] else {return nil}
        return norm(a-b)
    }
}
