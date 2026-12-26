import Foundation

enum BodyDatum: String, CaseIterable, Decodable {
    case orbitalDays, orbitAU, orbitalEccentricity, orbitalInclinationDeg, obliquityDeg
    case rotationDays, lightCurvePeriodDays, pulseSeconds, periodDerivative, xrayThermalEV, dipoleGauss
    case radiusKm, radiusEarth, radiusSolar, gmKm3S2, massKg, massEarth, massSolar, density
    case effectiveGravityMs2, escapeSpeedKmS, geometricAlbedo
    case temperatureK, temperatureOneBarK, temperatureTenthBarK, temperatureLowK, temperatureHighK
    case distancePC, raDeg, decDeg, parallaxMas, startJD, endJD

    static let thermalFields: [Self] = [.temperatureK, .temperatureOneBarK, .temperatureTenthBarK,
                                         .temperatureLowK, .temperatureHighK]
}

struct BodyEvidence: Decodable {
    struct Source: Decodable {
        let title: String
        let url: URL
    }
    enum Kind: String, Decodable {
        case measured, estimate, lowerLimit, upperLimit
    }
    struct Value: Decodable {
        let value: Double
        let source: String
        let kind: Kind
        let reference: URL?
        let detail: String?
        let plus, minus: Double?
    }
    enum Status: String, Decodable {
        case crossMatched, notInArchive, candidate, controversial, refuted, spacecraftModel, horizonsTrack, spiceTrack, meteorStream, catalogModelOnly
    }
    struct Record: Decodable {
        let fields: [String: Value]
        let externalName, spectralType, trajectory: String?
        let status: Status?
        let links: [String]?
        let orbitDiscrepancy: Bool?

        subscript(key: BodyDatum) -> Value? { fields[key.rawValue] }

        func renderingValue(_ key: BodyDatum, allowEstimate: Bool = false) -> Double? {
            guard status != .refuted, status != .controversial, status != .candidate,
                  let fact = self[key], fact.kind == .measured || (allowEstimate && fact.kind == .estimate),
                  fact.value.isFinite, fact.value > 0 else { return nil }
            return fact.value
        }
    }

    let schema: Int
    let checked: String
    let bodies: [String: Record]
    let sources: [String: Source]

    static func load(_ url: URL) throws -> Self {
        let result = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        guard result.schema == 1,
              result.sources.values.allSatisfy({ $0.url.scheme == "https" }),
              result.bodies.values.allSatisfy({ record in
                  (record.links ?? []).allSatisfy { result.sources[$0] != nil } &&
                  record.fields.allSatisfy { key, value in
                      BodyDatum(rawValue: key) != nil && value.value.isFinite &&
                      result.sources[value.source] != nil &&
                      (value.reference == nil || value.reference?.scheme == "https") &&
                      (value.plus ?? 0) >= 0 && (value.minus ?? 0) >= 0
                  }
              }) else { throw PhysicsError.invalidState }
        return result
    }

    /// Offline reference for cards, rendering and explicitly selected dynamics inputs.
    static let bundled: Self? = {
        guard let url = Bundle.main.url(forResource: "body-evidence", withExtension: "json") else { return nil }
        return try? load(url)
    }()
}


/// A model policy, not a claim that uncertain values or initial phases were observed.
/// All returned gravitational parameters use AU^3/day^2.
struct EvidenceDynamics {
    let evidence: BodyEvidence

    private func usable(_ id: String) -> BodyEvidence.Record? {
        guard let record=evidence.bodies[id],
              record.status != .refuted,record.status != .controversial,record.status != .candidate,
              record.status != .notInArchive else {return nil}
        return record
    }

    func isUnconfirmed(_ id: String) -> Bool {
        guard let status=evidence.bodies[id]?.status else{return false}
        return status == .refuted || status == .controversial || status == .candidate || status == .notInArchive
    }

    func memberGM(_ b: Catalog.Body) -> Double {
        if isUnconfirmed(b.id) {return 0}
        guard ["moon","exo","comet"].contains(b.category),let record=usable(b.id) else {
            return b.relativeGM
        }
        if let gm=record.renderingValue(.gmKm3S2,allowEstimate:true) {
            return gm*Gravity.scale
        }
        if b.category == "exo",let mass=record[.massEarth],mass.value.isFinite,mass.value>0,
           mass.kind != .upperLimit {
            // For RV minimum masses this is explicitly the edge-on, minimum-mass scenario.
            return mass.value*398600.435*Gravity.scale
        }
        return b.relativeGM
    }

    func minimumMass(_ id: String) -> Bool {
        usable(id)?[.massEarth]?.kind == .lowerLimit
    }

    func starGM(_ id: String, catalog: Catalog) -> Double? {
        if let mass=usable(id)?.renderingValue(.massSolar,allowEstimate:true) {
            return mass*Gravity.sun
        }
        if let mass=catalog.starMotion[id]?.last,mass.isFinite,mass>0 {return mass*Gravity.sun}
        return nil
    }

    // Only replace an exoplanet's model orbit when a period and semi-major axis
    // jointly agree with the selected central + companion mass. The observed
    // period determines a Kepler-consistent radius. The old illustrative phase
    // at J2000 remains illustrative, and unknown inclinations remain XY; sourced sky inclinations are transformed to ECLIPJ2000.
    struct CircularModel {
        let radius, period: Double
        var phase: Double
        var basisU=Vector(1,0,0)
        var basisV=Vector(0,1,0)
        var inclination: Double? = nil
        var inclinationKnown = false
        var nodeKnown = false
        var nodeDegrees: Double? = nil
        var eccentricity: Double = 0
        var publishedEccentricity: Double? = nil
        var eccentricityUpperLimit: Double? = nil
        var usesCircularScenario = false
        var publishedCircularFit = false
        var periapsis: Double = 0
        var periapsisKnown = false
        var phaseEpochJD: Double? = nil
        var epochMeanAnomaly: Double? = nil
        var conjunctionAnchor = false
        var independentlyFittedPhase = false
        var earlierFitPhase = false
        var pendingMeanLongitudeDeg: Double? = nil
        var pendingEpochJD: Double? = nil
        // Approximate inferior conjunction in the near-edge-on limit.
        // The radial axis is positive away from the observer.
        mutating func anchorTransit(jd:Double) {
            let f = -Double.pi/2-periapsis
            let E=atan2(sqrt(1-eccentricity*eccentricity)*sin(f),eccentricity+cos(f))
            anchorMeanAnomaly(jd:jd,anomaly:E-eccentricity*sin(E))
            conjunctionAnchor=true
        }
        mutating func anchorMeanAnomaly(jd:Double,anomaly:Double) {
            let offset=(jd-2451545).truncatingRemainder(dividingBy:period)
            phase=OrbitalElements.wrap(anomaly-2*Double.pi*offset/period)
            phaseEpochJD=jd
            epochMeanAnomaly=anomaly
            conjunctionAnchor=false
        }
        func state(at day: Double) -> (Vector,Vector) {
            let w=2*Double.pi/period
            let angle:Double
            if let epoch=phaseEpochJD,let mean=epochMeanAnomaly {
                angle=OrbitalElements.wrap(mean+w*(day-(epoch-2451545)).truncatingRemainder(dividingBy:period))
            } else {
                angle=OrbitalElements.wrap(phase+w*day.truncatingRemainder(dividingBy:period))
            }
            let anomaly=OrbitalElements.kepler(angle,eccentricity)
            let c=cos(anomaly),s=sin(anomaly),f=sqrt(1-eccentricity*eccentricity)
            let p=cos(periapsis)*basisU+sin(periapsis)*basisV
            let q = -sin(periapsis)*basisU+cos(periapsis)*basisV
            return (radius*((c-eccentricity)*p+f*s*q),
                    radius*w/(1-eccentricity*c)*(-s*p+f*c*q))
        }
    }

    func orbit(for b: Catalog.Body, centralGM: Double, memberGM: Double, hostPosition: Vector? = nil) -> CircularModel? {
        guard b.category == "exo",let record=usable(b.id),
              let p=record.renderingValue(.orbitalDays,allowEstimate:true),
              let a=record.renderingValue(.orbitAU,allowEstimate:true),
              let phase=b.phase,phase.isFinite,centralGM>0,memberGM>=0 else{return nil}
        let w=2*Double.pi/p
        let consistent=pow((centralGM+memberGM)/(w*w),1.0/3.0)
        guard consistent.isFinite,consistent>0,abs(consistent/a-1)<=0.10 else{return nil}
        var model=CircularModel(radius:consistent,period:p,phase:phase)
        // Unknown RV inclination: use the explicit minimum-mass geometry.
        let orientation=SpatialOrbit.inclinations[b.id]
            ?? (minimumMass(b.id) ? SpatialOrbit.Orientation(i:90,node:nil,measured:false) : nil)
        if let orientation,let hostPosition,
           let basis=SpatialOrbit.basis(direction:hostPosition,inclination:orientation.i,node:orientation.node ?? 0) {
            model.basisU=basis.0;model.basisV=basis.1
            model.inclination=orientation.i;model.inclinationKnown=orientation.measured
            model.nodeKnown=orientation.node != nil
            model.nodeDegrees=orientation.node
        }
        model.pendingMeanLongitudeDeg=SpatialOrbit.unanchoredMeanLongitudes[b.id]
        model.pendingEpochJD=SpatialOrbit.unadoptedEpochs[b.id]
        if let ellipse=SpatialOrbit.ellipses[b.id] {
            model.publishedEccentricity=ellipse.previousEstimate ?? (ellipse.upperLimit == nil && !ellipse.fixedCircular ? ellipse.e : nil)
            model.publishedCircularFit=ellipse.fixedCircular
            model.eccentricityUpperLimit=ellipse.upperLimit
            model.usesCircularScenario=ellipse.circularScenario || ellipse.fixedCircular
            model.eccentricity=model.usesCircularScenario ? 0 : ellipse.e
            if let peri=ellipse.peri {
                model.periapsis=peri*Double.pi/180
                model.periapsisKnown = !ellipse.independentFit
            }
            if let jd=ellipse.transitJD,model.inclination != nil {
                model.anchorTransit(jd:jd)
            } else if let jd=ellipse.epochJD,let mean=ellipse.meanDeg {
                model.anchorMeanAnomaly(jd:jd,anomaly:mean*Double.pi/180)
            }
            model.independentlyFittedPhase=ellipse.independentFit && model.phaseEpochJD != nil
            model.earlierFitPhase=ellipse.earlierFit && model.phaseEpochJD != nil
        }
        return model
    }
}


/// Sky position angles measured north through east, radial positive away.
enum SpatialOrbit {
    struct Orientation {
        let i: Double
        let node: Double?
        var measured = true
    }
    // Gillon et al. 2017; Brandt et al. 2021, tabulated in MNRAS 523, 3526.
    static let inclinations: [String:Orientation] = [
        "t1b":.init(i:89.65,node:nil),"t1c":.init(i:89.67,node:nil),
        "t1d":.init(i:89.75,node:nil),"t1e":.init(i:89.86,node:nil),
        "t1f":.init(i:89.680,node:nil),"t1g":.init(i:89.710,node:nil),
        "t1h":.init(i:89.80,node:nil),
        // Sutlieff et al. 2026, joint astrometry/RV fit, Table 4.
        "betapicb":.init(i:88.993,node:211.787),"betapicc":.init(i:88.93,node:211.08),
        "g876d":.init(i:59,node:nil),"g876c":.init(i:59,node:nil),
        "g876b":.init(i:59,node:nil),"g876e":.init(i:59,node:nil),
        // Dreizler et al. 2025, Table 4 model D5: one fitted common inclination.
        // The absolute node is not constrained by the RV fit.
        "g1061b":.init(i:77,node:nil),"g1061c":.init(i:77,node:nil),
        "g1061d":.init(i:77,node:nil),
        // 55 Cnc e: Bourrier et al. 2018, sky inclination.
        // For the other four planets a shared plane is only a model assumption.
        "c55e":.init(i:89.59,node:nil),
        "c55b":.init(i:89.59,node:nil,measured:false),
        "c55c":.init(i:89.59,node:nil,measured:false),
        "c55f":.init(i:89.59,node:nil,measured:false),
        "c55d":.init(i:89.59,node:nil,measured:false),
        // Cont et al. 2026: alternative spectroscopic orbital solution.
        "p51b":.init(i:49.8,node:nil),
        // Selected archive fits; nodal angles not adopted. GJ 832 b has
        // a degenerate retrograde alternative (134 degrees).
        "eriB":.init(i:40,node:186),"indb":.init(i:102.18,node:nil),
        "g832b":.init(i:51,node:nil),
        // Explicit minimum-mass / edge-on scenarios, not measured inclinations.
        "proximab":.init(i:90,node:nil,measured:false),
        "proximad":.init(i:90,node:nil,measured:false),
        // Dreizler et al. 2024 section 3 adopts i=90, Omega=0 in its RV fit.
        "tgb":.init(i:90,node:nil,measured:false),
        "tgc":.init(i:90,node:nil,measured:false),
        "tgd":.init(i:90,node:nil,measured:false)
    ]
    static func basis(direction:Vector,inclination:Double,node:Double) -> (Vector,Vector)? {
        guard let radial=RotationModel.unit(direction),inclination.isFinite,node.isFinite else{return nil}
        let eq=SkyCoordinates.equatorial(radial)
        let ra=atan2(eq.y,eq.x),dec=asin(max(-1,min(1,eq.z)))
        let north=SkyCoordinates.ecliptic(Vector(-sin(dec)*cos(ra),-sin(dec)*sin(ra),cos(dec)))
        let east=SkyCoordinates.ecliptic(Vector(-sin(ra),cos(ra),0))
        let o=node*Double.pi/180,i=inclination*Double.pi/180
        let first=cos(o)*north+sin(o)*east
        let tangent = -sin(o)*north+cos(o)*east
        return (first,cos(i)*tangent+sin(i)*radial)
    }
    // Published central estimates, not a single refitted N-body solution.
    // Missing angles remain explicit model assumptions.
    struct Ellipse {
        let e:Double
        var peri:Double? = nil
        var transitJD:Double? = nil
        var epochJD:Double? = nil
        var meanDeg:Double? = nil
        var upperLimit:Double? = nil
        var circularScenario = false
        var fixedCircular = false
        var previousEstimate: Double? = nil
        var independentFit = false
        var earlierFit = false
    }
    // Published values retained for review, deliberately not used as
    // absolute phase without a verified reference epoch/convention.
    static let unanchoredMeanLongitudes:[String:Double] = [
        "g1061b":229,"g1061c":337,"g1061d":83,
        "tgb":171.8,"tgc":336.7,"tgd":325.7
    ]
    static let unadoptedEpochs:[String:Double] = [:]
    static let ellipses:[String:Ellipse] = [
        // Ould-Elhkim 2026 Table 3 and Moutou 2026; adopted circular solutions.
        "s2398Bc":.init(e:0,fixedCircular:true),
        "c55Bb":.init(e:0,transitJD:2455495.70,fixedCircular:true),
        "c55Bc":.init(e:0,transitJD:2455491.8,fixedCircular:true),
        // Sutlieff et al. 2026 Table 4: common Julian epoch 2010.0.
        // M = mean longitude - argument of periapsis in the published fit.
        "betapicb":.init(e:0.105,peri:23.7,epochJD:2455197.5,meanDeg:298.9),
        "betapicc":.init(e:0.307,peri:-114.9,epochJD:2455197.5,meanDeg:402.9),
        // TRAPPIST-1: Grimm 2018 e, omega; Ducrot 2020 observed transit anchors.
        // The existing Agol 2021 mean periods are retained; TTVs are not fitted.
        "t1b":.init(e:0.00622,peri:336.86,transitJD:2457322.514193),
        "t1c":.init(e:0.00654,peri:282.45,transitJD:2457282.8113871),
        "t1d":.init(e:0.00837,peri:-8.73,transitJD:2457670.1463014),
        "t1e":.init(e:0.00510,peri:108.37,transitJD:2457660.3676621),
        "t1f":.init(e:0.01007,peri:368.81,transitJD:2457671.3737299),
        "t1g":.init(e:0.00208,peri:191.34,transitJD:2457665.3628439),
        "t1h":.init(e:0.00567,peri:338.92,transitJD:2457662.5741486),
        // GJ 876: Rivera 2010, four-planet coplanar fit, Table 3.
        "g876d":.init(e:0.207,peri:234,epochJD:2450602.093,meanDeg:355),
        "g876c":.init(e:0.25591,peri:48.76,epochJD:2450602.093,meanDeg:294.59),
        "g876b":.init(e:0.0324,peri:50.3,epochJD:2450602.093,meanDeg:325.7),
        "g876e":.init(e:0.055,peri:239,epochJD:2450602.093,meanDeg:335),
        // Dreizler 2025: e only; no adopted argument of periastron/epoch.
        // Independent phase-only Kepler fit to Dreizler 2025 Table 5 ESPRESSO RVs.
        // See Tools/fit_gj1061_phases.py; these are not the authors' D5 epoch.
        "g1061b":.init(e:0.05,peri:310.91438322,epochJD:2460260,meanDeg:308.59652962,independentFit:true),
        "g1061c":.init(e:0.02,peri:36.86989765,epochJD:2460260,meanDeg:358.72186933,independentFit:true),
        "g1061d":.init(e:0.04,peri:323.97262661,epochJD:2460260,meanDeg:2.15608118,independentFit:true),
        // Stock 2020: YZ Cet b/d. Plane remains illustrative.
        // Stock 2020 Tables 3 and 8: t0 is conjunction, not periastron.
        // Convert stellar RV argument to planet argument (+180 modulo 360).
        "yzb":.init(e:0.06,peri:17,transitJD:2452996.25),
        "yzd":.init(e:0.07,peri:20,transitJD:2452996.83),
        // Hatzes 2006: Pollux b.
        "pollb":.init(e:0.02,peri:354.58,epochJD:2447739.02,meanDeg:0),
        // Suarez Mascareno et al. 2025, section 5.3.3: adopted circular fit
        // with the SAME periods as the evidence pack. Preserve older Faria
        // estimates separately; the new bounds have 95% confidence.
        "proximab":.init(e:0,transitJD:2460548.59,upperLimit:0.1,circularScenario:true,fixedCircular:true,previousEstimate:0.02),
        "proximad":.init(e:0,transitJD:2460557.55,upperLimit:0.25,circularScenario:true,fixedCircular:true,previousEstimate:0.04),
        // Bonfils et al. 2018; weakly constrained eccentricity.
        // Bonfils et al. 2018 Table 4, inferred conjunction, not a detected transit.
        // The periastron argument remains a model value.
        "r128b":.init(e:0.116,transitJD:2456740.07),
        // Bourrier et al. 2018 central estimates, rounded as in PASJ 71, 53.
        "c55e":.init(e:0.05,peri:86,transitJD:2457063.2096),
        // Moutou et al. 2026, Table C.1. Periods already match the evidence pack.
        // RadVel stellar reflex omega (radians) converted to planet degrees.
        "c55b":.init(e:0.0029,peri:180+0.41*180/Double.pi,transitJD:2455495.595),
        "c55c":.init(e:0.088,peri:180+0.54*180/Double.pi,transitJD:2455491.23),
        "c55f":.init(e:0.063,peri:180+1.75*180/Double.pi,transitJD:2455236.4),
        "c55d":.init(e:0.0913,peri:180-1.57*180/Double.pi,transitJD:2451517.8),
        // Basant et al. 2025 central estimates. A 2026 stability analysis
        // disfavors the eccentric fit and supports a circular scenario.
        // Basant et al. 2025 Table 3, circularized mean longitude at t0.
        // The RV argument refers to the star; planet longitude = omega + 180.
        "barnb":.init(e:0.03,epochJD:2460243.38,meanDeg:183.8,circularScenario:true),
        "barnc":.init(e:0.08,epochJD:2460242.92,meanDeg:270.8,circularScenario:true),
        "barnd":.init(e:0.04,epochJD:2460243.70,meanDeg:128.2,circularScenario:true),
        "barne":.init(e:0.04,epochJD:2460245.30,meanDeg:152.5,circularScenario:true),
        // Cont et al. 2026: upper limit, not a nonzero eccentricity measurement.
        "p51b":.init(e:0,transitJD:2456326.9323,upperLimit:0.0063,circularScenario:true),
        // Hurt et al. 2022: matching periods and semimajor axes.
        "lalb":.init(e:0.063,peri:-30,epochJD:2456307.8,meanDeg:0),
        "lalc":.init(e:0.132,peri:63,epochJD:2457250,meanDeg:0),
        // Revised Epsilon Eridani solution, AJ (2025), doi:10.3847/1538-3881/ae0cbd.
        // Thompson et al. 2025 Table 3, full model marginal medians.
        // Near-circular orbit: tp and omega are strongly uncertain/correlated.
        "eriB":.init(e:0.06,peri:268,epochJD:2458017.5,meanDeg:0),
        // Hartogh et al. 2026, four-planet model D: d/e fixed circular.
        // Hartogh et al. 2026 Table 3: RV-inferred inferior conjunctions.
        // RadVel uses stellar RV omega; convert to the planet's radial-away
        // basis by adding 180 degrees. Retain the rounded archive angles.
        "gj251b":.init(e:0,fixedCircular:true),
        "gj251c":.init(e:0,fixedCircular:true),
        "lacb":.init(e:0.14,peri:0,transitJD:2453492.75),
        "lacc":.init(e:0.17,peri:20,transitJD:2453498.2),
        "lacd":.init(e:0,transitJD:2453496,fixedCircular:true),
        "lace":.init(e:0,transitJD:2453488.05,fixedCircular:true),
        // Cortes-Zuleta 2025, circular fit; not a measured zero eccentricity.
        "s2398b":.init(e:0,transitJD:2458597.7,fixedCircular:true),
        // Pinamonti et al. 2018.
        // Rosenthal et al. 2021: matched archive period, minimum mass,
        // eccentricity and RV conjunction. Stellar omega=5 degrees.
        "grb":.init(e:0.075,peri:185,transitJD:2455783.63),
        // Pinamonti et al. 2018: stellar omega=-58.4 degrees.
        // Trifonov 2018 Table 7 two-planet circular alternative:
        // stellar mean longitude 303.4 deg at JD 2450461.771.
        // Match planetary mean longitude (123.4 deg) at that epoch,
        // retaining Pinamonti 2018 eccentricity/period and planet omega.
        "grc":.init(e:0.27,peri:121.6,epochJD:2450461.771,meanDeg:1.8,earlierFit:true),
        // Matthews et al. 2026, archive 25450 d solution.
        "indb":.init(e:0.25,epochJD:2441420.76,meanDeg:0),
        // Dreizler et al. 2024, matching existing periods.
        // Zechmeister 2019 Fig. C.2: inferred conjunction dates for b/c.
        // Retain Dreizler 2024 periods/e; earlier-fit anchors are approximate.
        // Stellar RV arguments from 2024 converted to planet angles.
        "tgb":.init(e:0.03,peri:158,transitJD:2458052.44,earlierFit:true),
        "tgc":.init(e:0.04,peri:121,transitJD:2458046.95,earlierFit:true),
        "tgd":.init(e:0.07,peri:165),
        // Stock 2020, circular fit for c; no unique periastron.
        "yzc":.init(e:0,transitJD:2452997.62,fixedCircular:true),
        // Astudillo-Defru et al. 2017, including the revised outer planet.
        // Astudillo-Defru et al. 2017 Table 6: inferred conjunction
        // epochs, not observed transits. Periastron angles remain model values.
        "w1061b":.init(e:0.15,transitJD:2456311.498),
        "w1061c":.init(e:0.11,transitJD:2456325.333),
        "w1061d":.init(e:0.55,transitJD:2456501.7),
        // Philipot et al. 2023, 3853 d solution.
        // Philipot et al. 2023, NASA archive periastron epoch.
        // Do not adopt an absolute periapsis direction before checking conventions.
        "g832b":.init(e:0.05,epochJD:2456696,meanDeg:0)
    ]
    struct VisualBinary {
        let companion: String
        let primaryMass,secondaryMass,years,eccentricity,inclination,node,peri,epoch: Double
        var totalGM: Double { (primaryMass+secondaryMass)*Gravity.sun }
        var secondaryGM: Double { secondaryMass*Gravity.sun }
        func state(at day:Double,direction:Vector) -> (Vector,Vector)? {
            guard let (u,v)=SpatialOrbit.basis(direction:direction,inclination:inclination,node:node) else{return nil}
            let period=years*365.25,w=2*Double.pi/period
            let a=pow(totalGM/(w*w),1.0/3.0)
            let anomaly=OrbitalElements.kepler(OrbitalElements.wrap(w*(day-(epoch-2000)*365.25)),eccentricity)
            let omega=peri*Double.pi/180
            let p=cos(omega)*u+sin(omega)*v,q = -sin(omega)*u+cos(omega)*v
            let f=sqrt(1-eccentricity*eccentricity),rate=w/(1-eccentricity*cos(anomaly))
            let position=a*((cos(anomaly)-eccentricity)*p+f*sin(anomaly)*q)
            let velocity=a*rate*(-sin(anomaly)*p+f*cos(anomaly)*q)
            return (position,velocity)
        }
    }
    // Relative orbit fits and masses, Bond et al. 2017/2015.
    static let binaries: [String:VisualBinary] = [
        "sirius":.init(companion:"sirb",primaryMass:2.063,secondaryMass:1.018,years:50.1284,eccentricity:0.59142,inclination:136.336,node:45.400,peri:149.161,epoch:1994.5715),
        "procyon":.init(companion:"procb",primaryMass:1.478,secondaryMass:0.592,years:40.840,eccentricity:0.39785,inclination:31.408,node:100.683,peri:89.23,epoch:1968.076),
        // Historical visual fit (Pulkovo) with Kervella et al. 2008 model masses.
        "cyg61":.init(companion:"cygb",primaryMass:0.690,secondaryMass:0.605,years:659,eccentricity:0.48,inclination:146,node:176,peri:146,epoch:1697.0)
    ]
}


/// Additional astrometry is opt-in with the evidence pack. Values are rounded
/// estimates, not a homogeneous multi-epoch astrometric solution.
enum AdditionalStarMotion {
    // pmRA*cos(dec), pmDec (mas/yr), radial velocity (km/s), mass (solar).
    // Zero in the last two columns can be a model omission, not an observed zero.
    static let transverseOnly:Set<String> = ["rxj1856","psrj0108"]
    static let omittedMass:Set<String> = ["zetaret","rxj1856","psrj0108","betelgeuse"]
    // Mass is for the named component(s), not necessarily the whole multiple system.
    static let partialSystemMass:Set<String> = ["capella","castor","regulus","dubhe","mimosa","mira","acrux","hadar"]

    static let values:[String:[Double]] = [
        "gj251":[-726.394,-398.134,23.04,0.35],
        "fomalhaut":[328.95,-164.67,6.50,1.92],
        "vega":[200.94,286.23,-13.5,2.15],
        "altair":[536.23,385.29,-26.60,1.86],
        "zetaret":[1331.027,647.725,11.953,0],
        "denebola":[-497.68,-114.67,-0.20,1.78],
        "pollux":[-626.55,-45.80,3.391,2.0],
        "arcturus":[-1093.39,-2000.06,-5.229,1.08],
        "capella":[75.25,-426.89,29.19,5.0515],
        "castor":[-191.45,-145.19,-11.230,4.94],
        "betapic":[5.160,84.041,16.84,1.789],
        "aldebaran":[63.45,-188.94,54.398,1.16],
        "regulus":[-248.73,5.59,0.719522,4.01],
        "algol":[2.99,-1.66,4.0,5.74],
        "dubhe":[-134.11,-34.70,-9.40,4.25],
        "achernar":[87.00,-38.24,8.470,8.0],
        "eltanin":[-8.48,-22.79,-27.91,1.72],
        "alphard":[-15.23,34.37,-4.561,3.03],
        "spica":[-42.35,-30.67,-3.310,18.64],
        "mimosa":[-42.97,-16.18,10.30,14.5],
        "mira":[9.33,-237.36,63.50,1.2],
        "canopus":[19.93,23.24,20.30,9.81],
        "acrux":[-35.83,-14.86,11.90,24],
        "hadar":[-33.27,-23.16,2.520,22.60],
        // Transverse motion measured; radial velocity and mass omitted in this model.
        "rxj1856":[326.7,-59.1,0,0],
        "psrj0108":[75.05,-152.54,0,0]
    ]
}
