import Foundation

// Direct port of v205 Standish fallback (src/js/10-time-scales.js and
// src/js/11-orbit-elements.js). These are approximate elements, not DE440.
struct OrbitalElements {
    let id: String
    let name: String
    let colorHex: String
    let radiusKm: Double
    let a: Double
    let e: Double
    let l: Double
    let w: Double
    let period: Double
    let inclination: Double
    let node: Double
    let lRate: Double
    let wRate: Double
    let nodeRate: Double

    private static let radians = Double.pi / 180
    static let planets: [Self] = [
        .init(id: "mercury", name: "Меркурий", colorHex: "#b5a99a", radiusKm: 2439.7, a: 0.38709927, e: 0.20563593, l: 252.2503235, w: 77.45779628, period: 87.969, inclination: 7.00497902, node: 48.33076593, lRate: 149472.67411175, wRate: 0.16047689, nodeRate: -0.12534081),
        .init(id: "venus", name: "Венера", colorHex: "#e8c78a", radiusKm: 6051.8, a: 0.72333566, e: 0.00677672, l: 181.9790995, w: 131.60246718, period: 224.701, inclination: 3.39467605, node: 76.67984255, lRate: 58517.81538729, wRate: 0.00268329, nodeRate: -0.27769418),
        .init(id: "earth", name: "Земля", colorHex: "#5aa7ff", radiusKm: 6371, a: 1.00000261, e: 0.01671123, l: 100.46457166, w: 102.93768193, period: 365.256, inclination: -0.00001531, node: 0, lRate: 35999.37244981, wRate: 0.32327364, nodeRate: 0),
        .init(id: "mars", name: "Марс", colorHex: "#d9694a", radiusKm: 3389.5, a: 1.52371034, e: 0.0933941, l: -4.55343205, w: -23.94362959, period: 686.98, inclination: 1.84969142, node: 49.55953891, lRate: 19140.30268499, wRate: 0.44441088, nodeRate: -0.29257343),
        .init(id: "jupiter", name: "Юпитер", colorHex: "#d8b48a", radiusKm: 69911, a: 5.202887, e: 0.04838624, l: 34.39644051, w: 14.72847983, period: 4332.589, inclination: 1.30439695, node: 100.47390909, lRate: 3034.74612775, wRate: 0.21252668, nodeRate: 0.20469106),
        .init(id: "saturn", name: "Сатурн", colorHex: "#e6d3a0", radiusKm: 58232, a: 9.53667594, e: 0.05386179, l: 49.95424423, w: 92.59887831, period: 10759.22, inclination: 2.48599187, node: 113.66242448, lRate: 1222.49362201, wRate: -0.41897216, nodeRate: -0.28867794),
        .init(id: "uranus", name: "Уран", colorHex: "#8fe0e6", radiusKm: 25362, a: 19.18916464, e: 0.04725744, l: 313.23810451, w: 170.9542763, period: 30685.4, inclination: 0.77263783, node: 74.01692503, lRate: 428.48202785, wRate: 0.40805281, nodeRate: 0.04240589),
        .init(id: "neptune", name: "Нептун", colorHex: "#4f74ff", radiusKm: 24622, a: 30.06992276, e: 0.00859048, l: -55.12002969, w: 44.96476227, period: 60189, inclination: 1.77004347, node: 131.78422574, lRate: 218.45945325, wRate: -0.32241464, nodeRate: -0.00508664),
        .init(id: "pluto", name: "Плутон", colorHex: "#c9b8a6", radiusKm: 1188.3, a: 39.48211675, e: 0.2488273, l: 238.92903833, w: 224.06891629, period: 90560, inclination: 17.14001206, node: 110.30393684, lRate: 145.20780515, wRate: -0.04062942, nodeRate: -0.01183482)
    ]

    static func wrap(_ x: Double) -> Double {
        let twoPi = 2 * Double.pi
        return (x.truncatingRemainder(dividingBy:twoPi)+twoPi).truncatingRemainder(dividingBy:twoPi)
    }

    static func kepler(_ m: Double, _ e: Double) -> Double {
        var anomaly = e > 0.8 ? Double.pi : m + e*sin(m)
        for _ in 0..<60 {
            let f = anomaly-e*sin(anomaly)-m
            anomaly -= f/(1-e*cos(anomaly))
            if abs(f)<1e-12 { break }
        }
        return anomaly
    }

    static func xyz(a: Double, e: Double, i: Double, node: Double, peri: Double, anomaly: Double) -> Vector {
        let x = a*(cos(anomaly)-e)
        let y = a*sqrt(1-e*e)*sin(anomaly)
        let cw = cos(peri), sw = sin(peri), cn = cos(node), sn = sin(node), ci = cos(i), si = sin(i)
        return Vector(x*(cw*cn-sw*sn*ci)-y*(sw*cn+cw*sn*ci),
                      x*(cw*sn+sw*cn*ci)-y*(sw*sn-cw*cn*ci),
                      (x*sw+y*cw)*si)
    }

    func position(at day: Double) -> Vector {
        let t = day/36525, vp = w+wRate*t, n = node+nodeRate*t, longitude = l+lRate*t
        return Self.xyz(a:a,e:e,i:inclination*Self.radians,node:n*Self.radians,
                        peri:(vp-n)*Self.radians,anomaly:Self.kepler(Self.wrap((longitude-vp)*Self.radians),e))
    }

    func orbit(at day: Double, samples: Int = 360) -> [Vector] {
        let t = day/36525, vp = w+wRate*t, n = node+nodeRate*t
        return (0...samples).map { step in
            Self.xyz(a:a,e:e,i:inclination*Self.radians,node:n*Self.radians,
                     peri:(vp-n)*Self.radians,anomaly:Double(step)/Double(samples)*2*Double.pi)
        }
    }

    static func fallback(at day: Double, relativistic: Bool = true) throws -> NBody {
        guard day.isFinite else { throw PhysicsError.invalidInterval }
        var engine = NBody()
        engine.add(gm:Gravity.sun,position:.zero,velocity:.zero)
        for body in planets {
            let h = 0.05
            let velocity = (body.position(at:day+h)-body.position(at:day-h))/(2*h)
            guard let gm = Gravity.gm(body.id) else { throw PhysicsError.invalidState }
            engine.add(gm:gm,position:body.position(at:day),velocity:velocity)
        }
        engine.barycentre()
        engine.time = day
        engine.relativistic = relativistic
        engine.adaptive = true
        engine.tolerance = 1e-10
        return engine
    }
}
