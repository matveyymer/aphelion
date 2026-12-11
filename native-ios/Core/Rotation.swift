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
    // Angles and compactness are illustrative, periods come from the catalog.
    static func axis(seconds: Double, period: Double, radio: Bool) -> Vector {
        let i = radio ? 0.70 : 0.43, beta = radio ? 0.65 : 0.31
        let tilt = radio ? -0.36 : 0.44, phase = radio ? 0.25 : 0.85
        let ph = 2*Double.pi*(seconds/period).truncatingRemainder(dividingBy:1)+phase
        let si = sin(i),ci = cos(i),st = sin(tilt),ct = cos(tilt)
        let ca = cos(beta),sa = sin(beta),c = cos(ph),s = sin(ph)
        return Vector(ca*si*st+sa*(c*ct+s*ci*st),
                      ca*si*ct+sa*(-c*st+s*ci*ct),
                      ca*ci-sa*s*si)
    }
}
