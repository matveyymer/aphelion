import Foundation

// Hierarchical model matching the structure of v205: solar N-body,
// stellar N-body, binary Alpha Centauri, and separate local systems.
struct Universe {
    struct Physics: Equatable, Sendable {
        var relativistic=true
        var adaptive=true
        var j2=true
    }

    struct Subsystem {
        let host: String
        let members: [Catalog.Body]
        var engine: NBody
        let step: Double
        let solarHost: Bool
        let catalogOblateness: NBody.Oblateness?
    }

    /// Inputs selected at initialization, not osculating elements of the live N-body orbit.
    struct BodyOrbitSetup {
        let circular: EvidenceDynamics.CircularModel?
        let gmKm3S2: Double
        let minimumMass: Bool
    }

    let catalog: Catalog
    var solar: NBody
    var solarIDs: [String]
    var stellar: NBody
    var stellarIDs: [String]
    var binary: NBody
    var subsystems: [Subsystem]
    let craft: SpacecraftEphemeris?
    var halos: [String:HaloOrbit] = [:]
    var positions: [String:Vector] = [:]
    private(set) var mapVelocities: [String:Vector] = [:]
    var source: String
    var day: Double
    var minimumMassIDs: Set<String> = []
    private var transverseOnlyIDs:Set<String> = []
    private var omittedStellarMassIDs:Set<String> = []
    private var partialStellarMassIDs:Set<String> = []
    private var revisedOrbits: [String:EvidenceDynamics.CircularModel] = [:]
    private var visualBinaryHosts: Set<String> = []

    private static let dwarfRatios: [String:Double] = ["ceres":2.12e9,"eris":1.2e8,"haumea":4.97e8,"makemake":6.4e8,"gonggong":1.1e9,"quaoar":1.3e9,"sedna":1e10]
    static func gm(_ id: String) -> Double? {
        if let m = Gravity.gm(id) { return m }
        return dwarfRatios[id].map { Gravity.sun/$0 }
    }
    private static func binaryRelative(at day: Double) -> Vector {
        let rad = Double.pi/180, a = 23.52,e = 0.5179
        let i = 79.205*rad,n = 204.85*rad,w = 231.65*rad
        let m = OrbitalElements.wrap(2*Double.pi*(2000+day/365.25-1955.56)/79.91)
        let E = OrbitalElements.kepler(m,e)
        let x = cos(E)-e,y = sqrt(1-e*e)*sin(E)
        let ci = cos(i)
        let A = cos(w)*cos(n)-sin(w)*sin(n)*ci
        let B = cos(w)*sin(n)+sin(w)*cos(n)*ci
        let F = -sin(w)*cos(n)-cos(w)*sin(n)*ci
        let G = -sin(w)*sin(n)+cos(w)*cos(n)*ci
        let X = a*(A*x+F*y),Y = a*(B*x+G*y),Z = a*sin(i)*(sin(w)*x+cos(w)*y)
        let ra = 219.9020*rad,de = -60.8340*rad
        let north = Vector(-sin(de)*cos(ra),-sin(de)*sin(ra),cos(de))
        let east = Vector(-sin(ra),cos(ra),0)
        let radial = Vector(cos(de)*cos(ra),cos(de)*sin(ra),sin(de))
        return SkyCoordinates.ecliptic(X*north+Y*east+Z*radial)
    }

    mutating func apply(_ physics: Physics) {
        solar.relativistic=physics.relativistic
        solar.adaptive=physics.adaptive
        for i in subsystems.indices {
            let oblateness=subsystems[i].catalogOblateness
            subsystems[i].engine.relativistic=physics.relativistic
            subsystems[i].engine.oblateness=physics.j2 ? oblateness:nil
        }
    }

    static func create(catalog: Catalog, ephemeris: Ephemeris?, lunar: LunarEphemeris?,
                       craft: SpacecraftEphemeris?, day: Double, evidence: BodyEvidence? = nil,
                       physics: Physics = Physics()) throws -> Self {
        let lookup = catalog.byID
        let dynamics=evidence.map { EvidenceDynamics(evidence:$0) }
        let exoplanets=Dictionary(grouping:catalog.objects.filter{$0.category == "exo" && $0.parent != nil},by:{$0.parent!})
        func memberGM(_ b: Catalog.Body) -> Double {
            if dynamics != nil,let host=b.parent,let binary=SpatialOrbit.binaries[host],binary.companion==b.id {
                return binary.secondaryGM
            }
            return dynamics?.memberGM(b) ?? b.relativeGM
        }
        func stellarGM(_ id: String, fallback: Double) -> Double {
            guard let dynamics else{return fallback}
            if let binary=SpatialOrbit.binaries[id] {return binary.totalGM}
            let primary=dynamics.starGM(id,catalog:catalog) ?? fallback
            // A distant system is represented by its total mass, without double-counting its planets.
            return primary+(exoplanets[id] ?? []).reduce(0.0){$0+memberGM($1)}
        }
        func solarGM(_ b: Catalog.Body) -> Double {
            let prior=gm(b.id) ?? 0
            guard let dynamics else{return prior}
            if b.category == "comet" {return dynamics.memberGM(b)}
            if b.id == "ceres",let measured=evidence?.bodies[b.id]?.renderingValue(.gmKm3S2) {
                return measured*Gravity.scale
            }
            // Preserve DE440 system GMs and existing dwarf-system mass conventions.
            return prior
        }
        var solar = try OrbitalElements.fallback(at:day)
        var source = "Standish · приближение"
        if let ephemeris {
            do { solar = try ephemeris.initialSystem(near:day); source = ephemeris.source }
            catch PhysicsError.outsideEphemeris {}
        }
        // The first advance from the nearest DE440 epoch can span months.
        // Use the saved settings for that interval as well as subsequent ticks.
        solar.relativistic=physics.relativistic
        solar.adaptive=physics.adaptive
        var ids = Ephemeris.ids
        // Add remaining dwarf planets and test-body comets/heliocentric probes.
        // Initialize every heliocentric body at the same epoch as the planetary states.
        let initialDay=solar.time
        for b in catalog.objects where b.mode == "kep" || b.mode == "fixed" {
            func initial(_ d: Double) -> Vector? {
                if b.mode == "kep" { return b.keplerPosition(at:d) }
                guard let u = vector(b.direction),let distance = b.distance else { return nil }
                return (distance+(b.rate ?? 0)*(d-catalog.referenceDay))*u
            }
            guard let p = initial(initialDay),let before = initial(initialDay-0.05),let after = initial(initialDay+0.05) else { continue }
            solar.add(gm:solarGM(b),position:solar.positions[0]+p,velocity:solar.velocities[0]+(after-before)/0.1)
            ids.append(b.id)
        }
        solar.barycentre()
        var stars = NBody(), starIDs: [String] = []
        stars.add(gm:solar.gm.reduce(0,+),position:.zero,velocity:.zero)
        var motion=catalog.starMotion
        if dynamics != nil {
            for (id,m) in AdditionalStarMotion.values where motion[id]==nil {motion[id]=m}
        }
        for id in motion.keys.sorted() {
            guard let m = motion[id],m.count == 4,
                  let p = vector(id == "acbar" ? catalog.barycentre : lookup[id]?.position) else { continue }
            let r = norm(p)
            guard r > 0 else { continue }
            let u = SkyCoordinates.equatorial(p/r)
            let ra = atan2(u.y,u.x),de = asin(max(-1,min(1,u.z)))
            let east = Vector(-sin(ra),cos(ra),0)
            let north = Vector(-cos(ra)*sin(de),-sin(ra)*sin(de),cos(de))
            let factor = 4.74047*(r/206264.806)/1000
            let v = m[2]*u+(m[0]*factor)*east+(m[1]*factor)*north
            stars.add(gm:stellarGM(id,fallback:Gravity.sun*m[3]),position:p,velocity:(86400/149597870.7)*SkyCoordinates.ecliptic(v))
            starIDs.append(id)
        }
        stars.time = 0; stars.adaptive = true; stars.hmax = 365; stars.hmin = 1; stars.tolerance = 1e-6; stars.controlEvery = 8
        try stars.advance(to:initialDay,maxStep:365)
        let starOrigin=stars.positions[0]
        solar.externalFields=starIDs.enumerated().map { i,_ in
            .init(gm:stars.gm[i+1],position:stars.positions[i+1]-starOrigin)
        }
        try solar.advance(to:day)
        try stars.advance(to:day,maxStep:365)
        // Start model halo trajectories at the requested epoch to avoid uncorrected
        // months of unstable L1/L2 propagation on cold launch.
        var halos:[String:HaloOrbit]=[:]
        if let earth=ids.firstIndex(of:"earth") {
            let E=solar.positions[earth]-solar.positions[0],V=solar.velocities[earth]-solar.velocities[0]
            for b in catalog.objects where b.mode=="lag" {
                guard let h=HaloOrbit.make(body:b,index:solar.gm.count,day:day,earth:E),
                      let (p,v)=h.reference(day:day,earth:E,velocity:V) else{throw PhysicsError.invalidState}
                solar.add(gm:0,position:solar.positions[0]+p,velocity:solar.velocities[0]+v)
                ids.append(b.id);halos[b.id]=h
            }
        }
        var binary = NBody()
        let period = 79.91*365.25
        let totalGM = (2*Double.pi/period)*(2*Double.pi/period)*23.52*23.52*23.52
        let rel = binaryRelative(at:day),vel = (binaryRelative(at:day+30)-binaryRelative(at:day-30))/60
        binary.add(gm:totalGM*0.541,position:-0.459*rel,velocity:-0.459*vel)
        binary.add(gm:totalGM*0.459,position:0.541*rel,velocity:0.541*vel)
        binary.time = day
        let groups = Dictionary(grouping:catalog.objects.filter { $0.mode == "moon" && $0.parent != nil },by:{$0.parent!})
        var systems: [Subsystem] = []
        var minimumMassIDs=Set<String>(),visualBinaryHosts=Set<String>()
        var revisedOrbits: [String:EvidenceDynamics.CircularModel] = [:]
        for host in groups.keys.sorted() {
            guard let members = groups[host], !members.isEmpty else { continue }
            let hostInSolar = ids.contains(host)
            let sum = members.reduce(0.0) { $0+memberGM($1) }
            let central: Double
            if hostInSolar,let index=ids.firstIndex(of:host) {
                central=solar.gm[index]-sum
            } else if dynamics != nil,let visual=SpatialOrbit.binaries[host] {
                central=visual.totalGM-sum
                visualBinaryHosts.insert(host)
            } else if members.contains(where:{$0.category == "exo"}),
                      let m=dynamics?.starGM(host,catalog:catalog) {
                central=m
            } else {
                let estimates = members.compactMap { b -> Double? in
                    guard let p = b.period, let a = b.axis,p != 0 else { return nil }
                    let w = 2*Double.pi/p
                    return w*w*a*a*a
                }
                central = estimates.isEmpty ? 1e-12 : estimates.reduce(0,+)/Double(estimates.count)
            }
            guard central > 0 else { throw PhysicsError.invalidState }
            var n = NBody()
            n.add(gm:central,position:.zero,velocity:.zero)
            var used: [Catalog.Body] = [],minPeriod = Double.infinity
            for b in members {
                let p = abs(b.period ?? 1),h = p/2000
                guard let x = b.relativePosition(at:day),let l = b.relativePosition(at:day-h),let r = b.relativePosition(at:day+h) else { continue }
                let mass=memberGM(b)
                let hostPosition=vector(lookup[host]?.position)
                let revised=dynamics?.orbit(for:b,centralGM:central,memberGM:mass,hostPosition:hostPosition)
                let visual=visualBinaryHosts.contains(host) ? SpatialOrbit.binaries[host] : nil
                let visualState=hostPosition.flatMap{visual?.state(at:day,direction:$0)}
                let state = b.id == "moon" ? lunar?.state(at:day) : (visualState ?? revised?.state(at:day))
                n.add(gm:mass,position:state?.0 ?? x,velocity:state?.1 ?? (r-l)/(2*h))
                if mass>0,dynamics?.minimumMass(b.id) == true {minimumMassIDs.insert(b.id)}
                if let revised {revisedOrbits[b.id]=revised}
                used.append(b);minPeriod = min(minPeriod,revised?.period ?? p)
            }
            guard !used.isEmpty else { continue }
            n.barycentre();n.time = day
            if let j = catalog.j2[host],j.count == 2,let k = vector(catalog.poles[host]?.n) {
                let radius = j[1]/149597870.7
                n.oblateness = .init(coefficient:central*j[0]*radius*radius,axis:k)
            }
            systems.append(.init(host:host,members:used,engine:n,step:min(0.02,minPeriod/50),
                                 solarHost:hostInSolar,catalogOblateness:n.oblateness))
        }
        var universe = Self(catalog:catalog,solar:solar,solarIDs:ids,stellar:stars,stellarIDs:starIDs,binary:binary,subsystems:systems,craft:craft,halos:halos,source:source,day:day)
        universe.apply(physics)
        universe.minimumMassIDs=minimumMassIDs
        if dynamics != nil {
            universe.transverseOnlyIDs=AdditionalStarMotion.transverseOnly
            universe.omittedStellarMassIDs=AdditionalStarMotion.omittedMass
            universe.partialStellarMassIDs=AdditionalStarMotion.partialSystemMass
        }
        universe.revisedOrbits=revisedOrbits
        universe.visualBinaryHosts=visualBinaryHosts
        try universe.advance(to:day)
        return universe
    }

    mutating func advance(to target: Double) throws {
        if abs(target-stellar.time) >= 0.5 { try stellar.advance(to:target,maxStep:365) }
        let dt = target-stellar.time
        let origin = stellar.positions[0]+dt*stellar.velocities[0]
        var starPositions: [String:Vector] = [:]
        var starVelocities: [String:Vector] = [:]
        for (i,id) in stellarIDs.enumerated() {
            let k = i+1
            starPositions[id] = stellar.positions[k]+dt*stellar.velocities[k]-origin
            starVelocities[id] = stellar.velocities[k]-stellar.velocities[0]
        }
        solar.externalFields = stellarIDs.enumerated().compactMap { i,id in
            guard let p = starPositions[id] else { return nil }
            return .init(gm:stellar.gm[i+1],position:p)
        }
        // Apply corrections at each 20-day boundary, never teleport the spacecraft.
        if let earth=solarIDs.firstIndex(of:"earth"),target>=solar.time {
            while let next=halos.values.map({$0.lastCorrection+20}).min(),next<=target {
                let epoch=max(solar.time,next)
                try solar.advance(to:epoch)
                for id in halos.keys.sorted() {
                    guard var h=halos[id],epoch-h.lastCorrection>=20-1e-9 else{continue}
                    if craft?.tracks[id]?.position(at:epoch)==nil {
                        do {
                            if let dv=try h.correction(engine:solar,earth:earth,day:epoch) {
                                solar.velocities[h.index] += dv
                                h.corrections += 1;h.deltaVMetersPerSecond += norm(dv)*149597870.7/86400*1000
                            } else {h.failedCorrections += 1}
                        } catch {h.failedCorrections += 1}
                    }
                    h.lastCorrection=epoch;halos[id]=h
                }
            }
        }
        try solar.advance(to:target)
        try binary.advance(to:target,maxStep:30)
        let sun = solar.positions[0]
        var out: [String:Vector] = [:]
        var velocities: [String:Vector] = [:]
        let sunVelocity=solar.velocities[0]
        for (i,id) in solarIDs.enumerated() {
            out[id] = solar.positions[i]-sun
            velocities[id] = solar.velocities[i]-sunVelocity
        }
        for b in catalog.objects where b.mode == "static" {
            out[b.id] = starPositions[b.id] ?? vector(b.position)
            velocities[b.id] = starVelocities[b.id] ?? .zero
        }
        if let center = starPositions["acbar"] ?? vector(catalog.barycentre) {
            out["acA"] = center+binary.positions[0]
            out["acB"] = center+binary.positions[1]
            let v=starVelocities["acbar"] ?? .zero
            velocities["acA"] = v+binary.velocities[0]
            velocities["acB"] = v+binary.velocities[1]
        }
        // A known visual companion follows the measured transverse offset
        // from its primary. Do not treat unknown line-of-sight separation
        // as a measured binary orbit or add a duplicate coarse stellar field.
        for b in catalog.objects where b.mode=="companion" {
            guard let primary=b.who,let origin=out[primary],
                  let rawPrimary=vector(catalog.byID[primary]?.position),
                  let rawCompanion=vector(b.position) else{continue}
            out[b.id]=origin+(rawCompanion-rawPrimary)
            velocities[b.id]=velocities[primary] ?? .zero
        }
        let solarCentres = out
        let centreVelocities = velocities
        // Resolve Alpha Centauri A/B instead of adding both the aggregate and
        // its members. Their sum replaces the coarse acbar field.
        func stellarFields(near base:Vector,excluding host:String)->[NBody.ExternalField] {
            var fields:[NBody.ExternalField]=[]
            for (j,id) in stellarIDs.enumerated() where id != host && stellar.gm[j+1]>0 {
                if id=="acbar",let a=solarCentres["acA"],let b=solarCentres["acB"],binary.gm.count==2 {
                    let sum=binary.gm[0]+binary.gm[1]
                    if sum>0 {
                        for (name,p,k) in [("acA",a,0),("acB",b,1)] where name != host && norm(p-base)>0 {
                            fields.append(.init(gm:stellar.gm[j+1]*binary.gm[k]/sum,position:p-base))
                        }
                        continue
                    }
                }
                if let p=starPositions[id],norm(p-base)>0 {
                    fields.append(.init(gm:stellar.gm[j+1],position:p-base))
                }
            }
            return fields
        }
        if let center=starPositions["acbar"] {
            // The binary's own coarse aggregate is excluded. External fields
            // are held at the endpoint over each integration interval.
            binary.externalFields=stellarFields(near:center,excluding:"acbar")
            if norm(center)>0 {
                binary.externalFields.append(.init(gm:solar.gm.reduce(0,+),position:-center))
            }
        }
        for i in subsystems.indices {
            var s = subsystems[i]
            guard let base = solarCentres[s.host] else { continue }
            if s.solarHost {
                var fields: [NBody.ExternalField] = [.init(gm:Gravity.sun,position:-base)]
                for (j,id) in solarIDs.enumerated() where id != s.host && id != "sun" && solar.gm[j]>0 {
                    if let p=solarCentres[id] {fields.append(.init(gm:solar.gm[j],position:p-base))}
                }
                fields += stellarFields(near:base,excluding:s.host)
                s.engine.externalFields = fields
            } else if visualBinaryHosts.contains(s.host) || s.members.contains(where:{$0.category=="exo"}) {
                // Differential external acceleration; coarse stellar positions are held
                // constant over this integration interval. Do not add the host twice.
                var fields:[NBody.ExternalField]=[]
                if norm(base)>0 {fields.append(.init(gm:solar.gm.reduce(0,+),position:-base))}
                fields += stellarFields(near:base,excluding:s.host)
                s.engine.externalFields=fields
            }
            try s.engine.advance(to:target,maxStep:s.step)
            let center = s.engine.positions[0]
            // The coarse outer location is treated as a system barycentre for
            // evidence-backed exoplanet systems. Preserve the old placement for
            // unmodified binary and fallback systems.
            let barycentric=s.solarHost || visualBinaryHosts.contains(s.host) || s.members.contains(where:{revisedOrbits[$0.id] != nil})
            let baseVelocity=centreVelocities[s.host] ?? .zero
            let centreVelocity=s.engine.velocities[0]
            if barycentric {
                out[s.host] = base+center
                velocities[s.host] = baseVelocity+centreVelocity
            }
            for (j,b) in s.members.enumerated() {
                out[b.id] = base+s.engine.positions[j+1]-(barycentric ? .zero : center)
                velocities[b.id] = baseVelocity+s.engine.velocities[j+1]-(barycentric ? .zero : centreVelocity)
            }
            subsystems[i] = s
        }
        if let anchor=vector(catalog.byID[V3101Binary.primary]?.position),
           catalog.byID[V3101Binary.donor] != nil {
            let (primary,donor)=V3101Binary.components(anchor:anchor,day:target)
            out[V3101Binary.primary]=primary.position;velocities[V3101Binary.primary]=primary.velocity
            out[V3101Binary.donor]=donor.position;velocities[V3101Binary.donor]=donor.velocity
        }
        if let craft {
            for (id,track) in craft.tracks {
                let host=track.centerBody.flatMap { id in
                    out[id].map { MapMotionState(position:$0,velocity:velocities[id] ?? .zero) }
                }
                if let state=track.resolvedState(at:target,host:host) {
                    out[id]=state.position; velocities[id]=state.velocity
                } else if track.centerBody==nil,let fallback=out[id] {
                    out[id]=track.blendBoundary(at:target,fallback:fallback)
                    guard let span=track.dayRange, target>=span.lowerBound-7,target<=span.upperBound+7 else{continue}
                    let h=0.0001,v=velocities[id] ?? .zero
                    let before=track.blendBoundary(at:target-h,fallback:fallback-h*v)
                    let after=track.blendBoundary(at:target+h,fallback:fallback+h*v)
                    velocities[id]=(after-before)/(2*h)
                }
            }
        }
        positions = out;mapVelocities=velocities;day = target
    }

    func mapSample() -> MapMotionSample {
        var bodies=[String:MapMotionState](minimumCapacity:positions.count)
        for (id,position) in positions {
            bodies[id]=MapMotionState(position:position,velocity:mapVelocities[id] ?? .zero)
        }
        return MapMotionSample(day:day,bodies:bodies)
    }

    func mapOrbitReferences() -> [String:MapOrbitReference] {
        func reference(host: String,id: String,gm: Double) -> MapOrbitReference {
            let bounds:ClosedRange<Double>?=craft?.tracks[id]?.dayRange
            let mission=bounds.map { ($0.lowerBound-7)...($0.upperBound+7) }
            return MapOrbitReference(host:host,gm:gm,missionInterval:mission)
        }
        var out:[String:MapOrbitReference]=[:]
        for (i,id) in solarIDs.enumerated() where i>0 {
            out[id]=reference(host:"sun",id:id,gm:solar.gm[0]+solar.gm[i])
        }
        for s in subsystems {
            for (j,b) in s.members.enumerated() {
                out[b.id]=reference(host:s.host,id:b.id,gm:s.engine.gm[0]+s.engine.gm[j+1])
            }
        }
        return out
    }

    func bodyOrbitSetup(for id: String) -> BodyOrbitSetup? {
        for system in subsystems {
            if let index = system.members.firstIndex(where: { $0.id == id }) {
                return BodyOrbitSetup(circular: revisedOrbits[id],
                                      gmKm3S2: system.engine.gm[index+1]/Gravity.scale,
                                      minimumMass: minimumMassIDs.contains(id))
            }
        }
        // These entries are isolated bodies; other top-level masses can be system totals.
        if let index = solarIDs.firstIndex(of: id),
           id == "ceres" || catalog.byID[id]?.category == "comet" {
            return BodyOrbitSetup(circular: nil, gmKm3S2: solar.gm[index]/Gravity.scale, minimumMass: false)
        }
        return nil
    }

    func modelLabel(for id: String) -> String {
        if let track=craft?.tracks[id],track.position(at:day) != nil {
            return (track.source ?? "JPL Horizons")+" · интерполяция"
        }
        if halos[id] != nil {
            return "Гало-орбита L1/L2 · N-body"
        }
        if solarIDs.contains(id) {
            if let i=solarIDs.firstIndex(of:id),solar.gm[i]==0 {return "Солнечная система · пробное тело N-body"}
            return "Солнечная система · N-body"
        }
        if stellarIDs.contains(id) || id == "acA" || id == "acB" {
            if transverseOnlyIDs.contains(id) {return "Звёздная динамика · поперечное движение, пробное тело"}
            if omittedStellarMassIDs.contains(id) {return "Звёздная динамика · пробное тело N-body"}
            if partialStellarMassIDs.contains(id) {return "Звёздная динамика · частичная масса системы"}
            return "Звёздная динамика · N-body"
        }
        if let s=subsystems.first(where:{$0.members.contains(where:{$0.id == id})}),
           let i=s.members.firstIndex(where:{$0.id == id}) {
            if minimumMassIDs.contains(id) {return "Локальная система · N-body (минимальная масса)"}
            if s.engine.gm[i+1]==0 {return "Локальная система · пробное тело N-body"}
            return "Локальная система · N-body"
        }
        switch catalog.byID[id]?.mode {
        case "lag": return "Приближённая орбита L1/L2"
        case "track": return "Вне интервала встроенной траектории"
        case "companion": return "Двойная звезда · проекция разделения"
        default: return "Положение из каталога"
        }
    }
}
