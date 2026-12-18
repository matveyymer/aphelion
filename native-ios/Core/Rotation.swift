import Foundation

// v205 axial precession and Cassini-state model. The orbital basis remains
// fixed while the spin axes evolve; catalogue estimates are not measurements.
struct RotationModel {
    private(set) var axes: [String:Vector] = [:]
    private var previousDay: Double?
    private var mercuryNormal: Vector?
    private var moonNormal: Vector?
    static let flattening: [String:Double] = ["venus":1.35e-5,"earth":0.0032738,"mars":0.005353,"jupiter":0.05802,"saturn":0.07760,"uranus":0.01486,"neptune":0.01476]
    static let moonGM = Gravity.sun/27068708.7

    static func unit(_ v: Vector) -> Vector? {
        let length = norm(v)
        return length.isFinite && length > 0 ? v/length : nil
    }
    static func pole(_ ra: Double,_ dec: Double) -> Vector {
        let a = ra*Double.pi/180, d = dec*Double.pi/180
        return SkyCoordinates.ecliptic(Vector(cos(d)*cos(a),cos(d)*sin(a),sin(d)))
    }
    static func rate(body: OrbitalElements, axis: Vector, period: Double) -> Double {
        guard let h = flattening[body.id], period != 0 else { return 0 }
        var k = Gravity.sun/(body.a*body.a*body.a)/pow(1-body.e*body.e,1.5)
        if body.id == "earth" {
            let r = 384400/149597870.7
            k += moonGM/(r*r*r)
        }
        return 1.5*k*h*axis.z/(2*Double.pi/period)
    }

    mutating func update(_ universe: Universe) {
        let day = universe.day
        let lookup = Dictionary(uniqueKeysWithValues:universe.catalog.objects.map { ($0.id,$0) })
        let dt = max(0,day-(previousDay ?? day))
        if previousDay == nil || day < previousDay! {
            axes = [:]; mercuryNormal = nil; moonNormal = nil
            for (id,basis) in universe.catalog.poles { axes[id] = vector(basis.n) }
            axes["sun"] = Self.pole(286.13,63.87)
            axes["venus"] = Self.pole(272.76,67.16)
            axes["ceres"] = Self.pole(291.42,66.76)
            axes["moon"] = Vector(0,0.0269,0.99964)
            for b in universe.catalog.objects where b.category == "moon" && axes[b.id] == nil {
                if let parent = b.parent, let n = vector(universe.catalog.poles[parent]?.n) { axes[b.id] = n }
            }
            for body in OrbitalElements.planets {
                guard let axis = axes[body.id],let period = lookup[body.id]?.rotation,Self.flattening[body.id] != nil else { continue }
                let ph = -Self.rate(body:body,axis:axis,period:period)*day
                axes[body.id] = Vector(axis.x*cos(ph)-axis.y*sin(ph),axis.x*sin(ph)+axis.y*cos(ph),axis.z)
            }
        } else if dt > 0 {
            let steps = max(1,min(200,Int(ceil(min(dt/0.5,200)))))
            let h = dt/Double(steps)
            for (id,shape) in Self.flattening {
                guard var axis = axes[id],let period = lookup[id]?.rotation,period != 0,
                      let p = universe.positions[id] else { continue }
                var sources: [(Vector,Double)] = [(-p,Gravity.sun)]
                if id == "earth",let moon = universe.positions["moon"] { sources.append((moon-p,Self.moonGM)) }
                let w = 2*Double.pi/period
                for _ in 0..<steps {
                    var force = Vector.zero
                    for (r,gm) in sources {
                        let length = norm(r)
                        guard length > 0 else { continue }
                        let u = r/length
                        let k = 3*gm*shape*dot(u,axis)/(length*length*length*w)
                        force += k*cross(u,axis)
                    }
                    axis = Self.unit(axis+h*force) ?? axis
                }
                axes[id] = axis
            }
        }
        func smooth(_ old: Vector?,_ new: Vector,_ tau: Double) -> Vector {
            guard let old else { return new }
            return Self.unit(old+(1-exp(-dt/tau))*(new-old)) ?? new
        }
        if let i = universe.solarIDs.firstIndex(of:"mercury"),
           let n = Self.unit(cross(universe.solar.positions[i]-universe.solar.positions[0],universe.solar.velocities[i]-universe.solar.velocities[0])) {
            mercuryNormal = smooth(mercuryNormal,n,88); axes["mercury"] = mercuryNormal
        }
        if let s = universe.subsystems.first(where:{$0.host == "earth"}),
           let j = s.members.firstIndex(where:{$0.id == "moon"}) {
            let i = j+1
            if let n = Self.unit(cross(s.engine.positions[i]-s.engine.positions[0],s.engine.velocities[i]-s.engine.velocities[0])) {
                let m = smooth(moonNormal,n,20)
                moonNormal = m
                let h = hypot(m.x,m.y),t = 1.543*Double.pi/180
                if h > 1e-9 { axes["moon"] = Vector(-sin(t)*m.x/h,-sin(t)*m.y/h,cos(t)) }
            }
        }
        // Use the same cartographic pole as the body-fixed renderer.
        for id in CartographicFrame.coefficients.keys {
            if let frame=CartographicFrame.frame(for:id,day:day) {axes[id]=frame.pole}
        }
        previousDay = day
    }
}

enum Illumination {
    static func source(for id: String, catalog: Catalog) -> String {
        let lookup = Dictionary(uniqueKeysWithValues:catalog.objects.map { ($0.id,$0) })
        var parent = lookup[id]?.parent
        for _ in 0..<6 {
            guard let key = parent,let object = lookup[key] else { break }
            if object.category == "star" { return key }
            parent = object.parent
        }
        return "sun"
    }
    static func direction(for id: String,catalog: Catalog,positions: [String:Vector]) -> Vector? {
        guard let p = positions[id],let s = positions[source(for:id,catalog:catalog)] else { return nil }
        return RotationModel.unit(s-p)
    }
}

enum Pulsar {
    struct Frame {
        let magneticAxis: Vector
        /// Circular animation phase: cosine and sine from the same rotation
        /// as the axis. No comparison/reset of a linear shader clock.
        let phase: SIMD2<Double>
    }

    private struct ViewGeometry {
        let inclination,obliquity,tilt,offset: Double
    }
    // These are illustration viewing angles, not a measured orientation of
    // either source. For J0108 the sightline is inside the magnetic cone with
    // clearance: the projected axis winds once, never collapsing or reversing.
    // The X-ray source keeps its original view and has no radio beam.
    private static func geometry(radio: Bool) -> ViewGeometry {
        radio ? ViewGeometry(inclination:0.24,obliquity:0.86,tilt:-0.36,offset:0.25)
              : ViewGeometry(inclination:0.43,obliquity:0.31,tilt:0.44,offset:0.85)
    }

    static func spinAxis(radio: Bool) -> Vector {
        let g=geometry(radio:radio)
        let s=sin(g.inclination)
        return Vector(s*sin(g.tilt),s*cos(g.tilt),cos(g.inclination))
    }

    static func frame(seconds: Double, period: Double, radio: Bool) -> Frame {
        let g=geometry(radio:radio)
        let turn: Double
        if seconds.isFinite && period.isFinite && period>0 {
            // Reduce first so long-running sessions preserve fine phase.
            let fraction=seconds.truncatingRemainder(dividingBy:period)/period
            turn=fraction<0 ? fraction+1:fraction
        } else {
            turn=0
        }
        let angle=2*Double.pi*turn+g.offset
        let c=cos(angle),s=sin(angle)
        let si=sin(g.inclination),ci=cos(g.inclination),st=sin(g.tilt),ct=cos(g.tilt)
        let ca=cos(g.obliquity),sa=sin(g.obliquity)
        let axis=Vector(ca*si*st+sa*(c*ct+s*ci*st),
                        ca*si*ct+sa*(-c*st+s*ci*ct),
                        ca*ci-sa*s*si)
        return Frame(magneticAxis:axis,phase:SIMD2(c,s))
    }

    static func axis(seconds: Double, period: Double, radio: Bool) -> Vector {
        frame(seconds:seconds,period:period,radio:radio).magneticAxis
    }
}


/// NAIF pck00011.tpc orientation models.
/// Selected lunar/planetary/satellite periodic terms are included.
/// Not binary SPICE orientation kernels or Earth EOP.
enum CartographicFrame {
    struct Coefficients {
        let ra,dec,w,rate: Double
        var raRate: Double = 0
        var decRate: Double = 0
        var wQuadratic: Double = 0
    }
    static let coefficients: [String:Coefficients] = [
        "sun":.init(ra:286.13,dec:63.87,w:84.176,rate:14.18440),
        "mercury":.init(ra:281.0103,dec:61.4155,w:329.5988,rate:6.1385108,raRate:-0.0328,decRate:-0.0049),
        "venus":.init(ra:272.76,dec:67.16,w:160.20,rate:-1.4813688),
        "earth":.init(ra:0,dec:90,w:190.147,rate:360.9856235,raRate:-0.641,decRate:-0.557),
        "mars":.init(ra:317.269202,dec:54.432516,w:176.049863,rate:350.891982443297,raRate:-0.10927547,decRate:-0.05827105),
        "jupiter":.init(ra:268.056595,dec:64.495303,w:284.95,rate:870.536,raRate:-0.006499,decRate:0.002413),
        "saturn":.init(ra:40.589,dec:83.537,w:38.90,rate:810.7939024,raRate:-0.036,decRate:-0.004),
        "uranus":.init(ra:257.311,dec:-15.175,w:203.81,rate:-501.1600928),
        "neptune":.init(ra:299.36,dec:43.46,w:249.978,rate:541.1397757),
        "pluto":.init(ra:132.993,dec:-6.163,w:302.695,rate:56.3625225),
        "charon":.init(ra:132.993,dec:-6.163,w:122.695,rate:56.3625225),
        "ceres":.init(ra:291.418,dec:66.764,w:170.650,rate:952.1532),
        "io":.init(ra:268.05,dec:64.50,w:200.39,rate:203.4889538,raRate:-0.009,decRate:0.003),
        "europa":.init(ra:268.08,dec:64.51,w:36.022,rate:101.3747235,raRate:-0.009,decRate:0.003),
        "ganymede":.init(ra:268.20,dec:64.57,w:44.064,rate:50.3176081,raRate:-0.009,decRate:0.003),
        "callisto":.init(ra:268.72,dec:64.83,w:259.51,rate:21.5710715,raRate:-0.009,decRate:0.003),
        "amalthea":.init(ra:268.05,dec:64.49,w:231.67,rate:722.6314560,raRate:-0.009,decRate:0.003),
        "enceladus":.init(ra:40.66,dec:83.52,w:6.32,rate:262.7318996,raRate:-0.036,decRate:-0.004),
        "dione":.init(ra:40.66,dec:83.52,w:357.6,rate:131.5349316,raRate:-0.036,decRate:-0.004),
        "titan":.init(ra:39.4827,dec:83.4279,w:186.5855,rate:22.5769768),
        "iapetus":.init(ra:318.16,dec:75.03,w:355.2,rate:4.5379572,raRate:-3.949,decRate:-1.143),
        "phoebe":.init(ra:356.90,dec:77.80,w:178.58,rate:931.639),
        "ariel":.init(ra:257.43,dec:-15.10,w:156.22,rate:-142.8356681),
        "umbriel":.init(ra:257.43,dec:-15.10,w:108.05,rate:-86.8688923),
        "titania":.init(ra:257.43,dec:-15.10,w:77.74,rate:-41.3514316),
        "oberon":.init(ra:257.43,dec:-15.10,w:6.77,rate:-26.7394932),
        "phobos":.init(ra:317.67071657,dec:52.88627266,w:35.18774440,rate:1128.84475928,raRate:-0.10844326,decRate:-0.06134706,wQuadratic:9.536137031212154e-9),
        "deimos":.init(ra:316.65705808,dec:53.50992033,w:79.39932954,rate:285.16188899,raRate:-0.10518014,decRate:-0.05979094),
        "mimas":.init(ra:40.66,dec:83.52,w:333.46,rate:381.9945550,raRate:-0.036,decRate:-0.004),
        "tethys":.init(ra:40.66,dec:83.52,w:8.95,rate:190.6979085,raRate:-0.036,decRate:-0.004),
        "rhea":.init(ra:40.38,dec:83.55,w:235.16,rate:79.6900478,raRate:-0.036,decRate:-0.004),
        "janus":.init(ra:40.58,dec:83.52,w:58.83,rate:518.2359876,raRate:-0.036,decRate:-0.004),
        "epimetheus":.init(ra:40.58,dec:83.52,w:293.87,rate:518.4907239,raRate:-0.036,decRate:-0.004),
        "thebe":.init(ra:268.05,dec:64.49,w:8.56,rate:533.7004100,raRate:-0.009,decRate:0.003),
        "adrastea":.init(ra:268.05,dec:64.49,w:33.29,rate:1206.9986602,raRate:-0.009,decRate:0.003),
        "miranda":.init(ra:257.43,dec:-15.08,w:30.70,rate:-254.6906892),
        "triton":.init(ra:299.36,dec:41.17,w:296.53,rate:-61.2572637),
        "naiad":.init(ra:299.36,dec:43.36,w:254.06,rate:1222.8441209),
        "proteus":.init(ra:299.27,dec:42.91,w:93.38,rate:320.7654228),
        "atlas":.init(ra:40.58,dec:83.53,w:137.88,rate:598.306,raRate:-0.036,decRate:-0.004),
        "prometheus":.init(ra:40.58,dec:83.53,w:296.14,rate:587.289,raRate:-0.036,decRate:-0.004),
        "pandora":.init(ra:40.58,dec:83.53,w:162.92,rate:572.7891,raRate:-0.036,decRate:-0.004),
        "pan":.init(ra:40.6,dec:83.5,w:48.8,rate:626.044,raRate:-0.036,decRate:-0.004),
        "portia":.init(ra:257.31,dec:-15.18,w:25.03,rate:-701.486587),
        "puck":.init(ra:257.31,dec:-15.18,w:91.24,rate:-472.545069),
        "thalassa":.init(ra:299.36,dec:43.45,w:102.06,rate:1155.7555612),
        "despina":.init(ra:299.36,dec:43.45,w:306.51,rate:1075.7341562),
        "galatea":.init(ra:299.36,dec:43.43,w:258.09,rate:839.6597686),
        "larissa":.init(ra:299.36,dec:43.41,w:179.41,rate:649.053447),
        "moon":.init(ra:269.9949,dec:66.5392,w:38.3213,rate:13.17635815,raRate:0.0031,decRate:0.013,wQuadratic:-1.4e-12),
        "metis":.init(ra:268.05,dec:64.49,w:346.09,rate:1221.2547301,raRate:-0.009,decRate:0.003)
    ]
    // BODY3_NUT_PREC_ANGLES in their original degrees/day units;
    // BODY301_NUT_PREC_RA/DEC/PM in degrees (IAU_MOON mean Earth/polar axis).
    private static let lunarTerms:[(Double,Double,Double,Double,Double)] = [
        (125.045,-0.0529921,-3.8787,1.5419,3.5610),
        (250.089,-0.1059842,-0.1204,0.0239,0.1208),
        (260.008,13.0120009,0.0700,-0.0278,-0.0642),
        (176.625,13.3407154,-0.0172,0.0068,0.0158),
        (357.529,0.9856003,0,0,0.0252),
        (311.589,26.4057084,0.0072,-0.0029,-0.0066),
        (134.963,13.0649930,0,0.0009,-0.0047),
        (276.617,0.3287146,0,0,-0.0046),
        (34.226,1.7484877,0,0,0.0028),
        (15.134,-0.1589763,-0.0052,0.0008,0.0052),
        (119.743,0.0036096,0,0,0.0040),
        (239.961,0.1643573,0,0,0.0019),
        (25.053,12.9590088,0.0043,-0.0009,-0.0044)
    ]
    // PCK system-angle polynomials use degrees per Julian century.
    // Sparse terms are indexed by the zero-based kernel angle index.
    private struct PeriodicTerm {
        let start,rate,ra,dec,w:Double
        var quadratic:Double = 0
    }
    private static let jovianAngles:[(Double,Double)] = [
        (73.32,91472.9),(24.62,45137.2),(283.90,4850.7),
        (355.80,1191.3),(119.90,262.1),(229.80,64.3),
        (352.25,2382.6),(113.35,6070),(146.64,182945.8),(49.24,90274.4),
        (99.360714,4850.4046),(175.895369,1191.9605),(300.323162,262.5475),
        (114.012305,6070.2476),(49.511251,64.3)
    ]
    private static let saturnianAngles:[(Double,Double)] = [
        (353.32,75706.7),(28.72,75706.7),(177.40,-36505.5),(300,-7225.9),
        (316.45,506.2),(345.20,-1016.3),(706.64,151413.4),(57.44,151413.4)
    ]
    private static let uranianAngles:[(Double,Double)] = [
        (115.75,54991.87),(141.69,41887.66),(135.03,29927.35),(61.77,25733.59),
        (249.32,24471.46),(43.86,22278.41),(77.66,20289.42),(157.36,16652.76),
        (101.81,12872.63),(138.64,8061.81),(102.23,-2024.22),(316.41,2863.96),
        (304.01,-51.94),(308.71,-93.17),(340.82,-75.32),(259.14,-504.81),
        (204.46,-4048.44),(632.82,5727.92)
    ]
    private static let neptunianAngles:[(Double,Double)] = [
        (357.85,52.316),(323.92,62606.6),(220.51,55064.2),(354.27,46564.5),
        (75.31,26109.4),(35.36,14325.4),(142.61,2824.6),(177.85,52.316),
        (647.840,125213.200),(355.700,104.632),(533.550,156.948),
        (711.400,209.264),(889.250,261.580),(1067.100,313.896),
        (1244.950,366.212),(1422.800,418.528),(1600.650,470.844)
    ]
    private static let mercuryAngles:[(Double,Double)] = [
        (174.7910857,149472.535875),(349.5821714,298945.07175),
        (164.3732571,448417.607625),(339.1643429,597890.1435),
        (153.9554286,747362.679375)
    ]
    private static let martianAngles:[(Double,Double,Double)] = [
        (190.72646643,15917.10818695,0),(21.46892470,31834.27934054,0),
        (332.86082793,19139.89694742,0),(394.93256437,38280.79631835,0),
        (189.63271560,41215158.18420050,12.711923222),
        (121.46893664,660.22803474,0),(231.05028581,660.99123540,0),
        (251.37314025,1320.50145245,0),(217.98635955,38279.96125550,0),
        (196.19729402,19139.83628608,0),(198.991226,19139.4819985,0),
        (226.292679,38280.8511281,0),(249.663391,57420.7251593,0),
        (266.183510,76560.6367950,0),(79.398797,0.5042615,0),
        (122.433576,19139.9407476,0),(43.058401,38280.8753272,0),
        (57.663379,57420.7517205,0),(79.476401,76560.6495004,0),
        (166.325722,0.5042615,0),(129.071773,19140.0328244,0),
        (36.352167,38281.0473591,0),(56.668646,57420.9295360,0),
        (67.364003,76560.2552215,0),(104.792680,95700.4387578,0),
        (95.391654,0.5042615,0)
    ]
    private static func marsTerms(_ coefficients:[(Int,Double,Double,Double)]) -> [PeriodicTerm] {
        coefficients.map { i,a,b,w in
            PeriodicTerm(start:martianAngles[i].0,rate:martianAngles[i].1,ra:a,dec:b,w:w,quadratic:martianAngles[i].2)
        }
    }
    private static func terms(_ angles:[(Double,Double)],_ coefficients:[(Int,Double,Double,Double)]) -> [PeriodicTerm] {
        coefficients.map { i,a,b,w in
            PeriodicTerm(start:angles[i].0,rate:angles[i].1,ra:a,dec:b,w:w)
        }
    }
    private static let periodic:[String:[PeriodicTerm]] = [
        "jupiter":terms(jovianAngles,[(10,0.000117,0.000050,0),(11,0.000938,0.000404,0),(12,0.001432,0.000617,0),(13,0.000030,-0.000013,0),(14,0.002150,0.000926,0)]),
        "io":terms(jovianAngles,[(2,0.094,0.040,-0.085),(3,0.024,0.011,-0.022)]),
        "europa":terms(jovianAngles,[(3,1.086,0.468,-0.980),(4,0.060,0.026,-0.054),(5,0.015,0.007,-0.014),(6,0.009,0.002,-0.008)]),
        "ganymede":terms(jovianAngles,[(3,-0.037,-0.016,0.033),(4,0.431,0.186,-0.389),(5,0.091,0.039,-0.082)]),
        "callisto":terms(jovianAngles,[(4,-0.068,-0.029,0.061),(5,0.590,0.254,-0.533),(7,0.010,-0.004,-0.009)]),
        "amalthea":terms(jovianAngles,[(0,-0.84,-0.36,0.76),(8,0.01,0,-0.01)]),
        "thebe":terms(jovianAngles,[(1,-2.11,-0.91,1.91),(9,0.04,0.01,-0.04)]),
        "mimas":terms(saturnianAngles,[(2,13.56,-1.53,-13.48),(4,0,0,-44.85)]),
        "tethys":terms(saturnianAngles,[(3,9.66,-1.09,-9.60),(4,0,0,2.23)]),
        "rhea":terms(saturnianAngles,[(5,3.10,-0.35,-3.08)]),
        "janus":terms(saturnianAngles,[(1,-1.623,-0.183,1.613),(7,0.023,0.001,-0.023)]),
        "epimetheus":terms(saturnianAngles,[(0,-3.153,-0.356,3.133),(6,0.086,0.005,-0.086)]),
        "ariel":terms(uranianAngles,[(11,0,0,0.05),(12,0.29,0.28,0.08)]),
        "umbriel":terms(uranianAngles,[(11,0,0,-0.09),(13,0.21,0.20,0.06)]),
        "titania":terms(uranianAngles,[(14,0.29,0.28,0.08)]),
        "oberon":terms(uranianAngles,[(15,0.16,0.16,0.04)]),
        "miranda":terms(uranianAngles,[(10,4.41,4.25,1.15),(11,0,0,-1.27),(16,-0.04,-0.02,-0.09),(17,0,0,0.15)]),
        "portia":terms(uranianAngles,[(6,-0.09,0.09,-0.02)]),
        "puck":terms(uranianAngles,[(9,-0.33,0.31,-0.09)]),
        "neptune":terms(neptunianAngles,[(0,0.70,-0.51,-0.48)]),
        "triton":terms(neptunianAngles,[(7,-32.35,22.55,22.25),(9,-6.28,2.10,6.73),
            (10,-2.08,0.55,2.05),(11,-0.74,0.16,0.74),(12,-0.28,0.05,0.28),
            (13,-0.11,0.02,0.11),(14,-0.07,0.01,0.05),(15,-0.02,0,0.02),(16,-0.01,0,0.01)]),
        "naiad":terms(neptunianAngles,[(0,0.70,-0.51,-0.48),(1,-6.49,-4.75,4.40),(8,0.25,0.09,-0.27)]),
        "thalassa":terms(neptunianAngles,[(0,0.70,-0.51,-0.48),(2,-0.28,-0.21,0.19)]),
        "despina":terms(neptunianAngles,[(0,0.70,-0.51,-0.49),(3,-0.09,-0.07,0.06)]),
        "galatea":terms(neptunianAngles,[(0,0.70,-0.51,-0.48),(4,-0.07,-0.05,0.05)]),
        "larissa":terms(neptunianAngles,[(0,0.70,-0.51,-0.48),(5,-0.27,-0.20,0.19)]),
        "proteus":terms(neptunianAngles,[(0,0.70,-0.51,-0.48),(6,-0.05,-0.04,0.04)]),
        "mercury":terms(mercuryAngles,[(0,0,0,0.01067257),(1,0,0,-0.00112309),
            (2,0,0,-0.00011040),(3,0,0,-0.00002539),(4,0,0,-0.00000571)]),
        "phobos":marsTerms([(0,-1.78428399,-1.07516537,1.42421769),
            (1,0.02212824,0.00668626,-0.02273783),(2,-0.01028251,-0.00648740,0.00410711),
            (3,-0.00475595,0.00281576,0.00631964),(4,0,0,-1.143)]),
        "deimos":marsTerms([(5,3.09217726,1.83936004,-2.73954829),
            (6,0.22980637,0.14325320,-0.39968606),(7,0.06418655,0.01911409,-0.06563259),
            (8,0.02533537,-0.01482590,-0.02912940),(9,0.00778695,0.00192430,0.01699160)]),
        "mars":marsTerms([(10,0.000068,0,0),(11,0.000238,0,0),(12,0.000052,0,0),
            (13,0.000009,0,0),(14,0.419057,0,0),(15,0,0.000051,0),
            (16,0,0.000141,0),(17,0,0.000031,0),(18,0,0.000005,0),(19,0,1.591274,0),
            (20,0,0,0.000145),(21,0,0,0.000157),(22,0,0,0.000040),
            (23,0,0,0.000001),(24,0,0,0.000001),(25,0,0,0.584542)])
    ]
    static func angularElements(for id:String,day:Double) -> (ra:Double,dec:Double,w:Double)? {
        guard let c=coefficients[id],day.isFinite else{return nil}
        let t=day/36525
        var ra=c.ra+c.raRate*t,dec=c.dec+c.decRate*t
        var w=c.w+c.rate*day+c.wQuadratic*day*day
        if id=="moon" {
            for (start,rate,a,b,p) in lunarTerms {
                let angle=(start+rate*day).truncatingRemainder(dividingBy:360)*Double.pi/180
                ra += a*sin(angle)
                dec += b*cos(angle)
                w += p*sin(angle)
            }
        }
        for term in periodic[id] ?? [] {
            let angle=(term.start+term.rate*t+term.quadratic*t*t).truncatingRemainder(dividingBy:360)*Double.pi/180
            ra += term.ra*sin(angle)
            dec += term.dec*cos(angle)
            w += term.w*sin(angle)
        }
        guard ra.isFinite,dec.isFinite,w.isFinite else{return nil}
        let reduced=w.truncatingRemainder(dividingBy:360)
        return (ra,dec,reduced<0 ? reduced+360 : reduced)
    }
    struct Frame { let pole,prime:Vector }
    static func frame(for id:String,day:Double) -> Frame? {
        guard let angles=angularElements(for:id,day:day) else{return nil}
        let rad=Double.pi/180
        let ra=angles.ra*rad,dec=angles.dec*rad
        let pole=SkyCoordinates.ecliptic(Vector(cos(dec)*cos(ra),cos(dec)*sin(ra),sin(dec)))
        let q=SkyCoordinates.ecliptic(Vector(-sin(ra),cos(ra),0))
        let w=angles.w*rad
        return Frame(pole:pole,prime:cos(w)*q+sin(w)*cross(pole,q))
    }
    static func referenceMeridian(axis:Vector,angle:Double) -> Vector {
        let ref=abs(axis.z)>0.99 ? Vector(0,1,0):Vector(0,0,1)
        let east=RotationModel.unit(cross(axis,ref)) ?? Vector(1,0,0)
        return cos(angle)*cross(east,axis)+sin(angle)*east
    }
    static func shaderPhase(axis:Vector,prime:Vector) -> Double {
        let ref=abs(axis.z)>0.99 ? Vector(0,1,0):Vector(0,0,1)
        let east=RotationModel.unit(cross(axis,ref)) ?? Vector(1,0,0)
        return atan2(dot(prime,east),dot(prime,cross(east,axis)))
    }
    // Unknown irregular-satellite spins must not inherit the orbital period.
    static let unknownLegacySpin: Set<String> = [
        "himalia","elara","pasiphae","sinope","nereid","caliban","sycorax","styx","kerberos"
    ]
}
