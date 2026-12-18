import Foundation

// Port of src/js/18-nbody-integrator.js in Aphelion v205.
// Units: AU, TDB days, AU/day, gravitational parameter AU^3/day^2.
typealias Vector = SIMD3<Double>
func dot(_ a: Vector, _ b: Vector) -> Double { a.x*b.x + a.y*b.y + a.z*b.z }
func norm(_ a: Vector) -> Double { sqrt(dot(a,a)) }
func cross(_ a: Vector, _ b: Vector) -> Vector {
    Vector(a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x)
}

enum Gravity {
    static let scale: Double = (86400.0 * 86400.0) / (149597870.7 * 149597870.7 * 149597870.7)
    static let c = 173.1446326846693
    static let jplGM: [String: Double] = [
        "sun":132712440041.27942, "mercury":22031.8685514, "venus":324858.592,
        "earth":403503.2356254802, "mars":42828.3758157561, "jupiter":126712764.1,
        "saturn":37940584.8418, "uranus":5794556.4, "neptune":6836527.100580399, "pluto":975.5
    ]
    static let sun = jplGM["sun"]! * scale
    static func gm(_ id: String) -> Double? { jplGM[id].map { $0 * scale } }
}

enum PhysicsError: Error { case coincidentBodies, invalidInterval, invalidState, missingEphemeris, outsideEphemeris }

struct NBody {
    struct ExternalField { var gm: Double; var position: Vector }
    struct Oblateness { var coefficient: Double; var axis: Vector }
    var gm: [Double] = []
    var positions: [Vector] = []
    var velocities: [Vector] = []
    var time = 0.0
    var relativistic = false
    var oblateness: Oblateness?
    var externalFields: [ExternalField] = []
    var adaptive = false
    var eta = 0.002
    var maxEta = 0.02
    var hmax = 0.5
    var hmin = 1e-5
    var tolerance: Double? = nil
    var controlEvery = 64
    private(set) var steps = 0
    private(set) var lastError: Double?

    @discardableResult mutating func add(gm mass: Double, position: Vector, velocity: Vector) -> Int {
        gm.append(mass); positions.append(position); velocities.append(velocity)
        return gm.count - 1
    }

    mutating func barycentre() {
        let mass = gm.reduce(0,+)
        guard mass > 0 else { return }
        var x = Vector.zero, v = Vector.zero
        for i in gm.indices { x += gm[i]*positions[i]; v += gm[i]*velocities[i] }
        for i in gm.indices { positions[i] -= x/mass; velocities[i] -= v/mass }
    }

    // Exact differential Newtonian acceleration, evaluated without subtracting
    // two almost equal far-field accelerations when |x| << |source|.
    static func tidalAcceleration(gm:Double,source r:Vector,at x:Vector) throws -> Vector {
        let r2=dot(r,r)
        guard r2>0,r2.isFinite else{throw PhysicsError.coincidentBodies}
        let radius=sqrt(r2)
        let unit=r/radius
        let u=x/radius
        if dot(u,u)<1e-4 {
            let z=dot(u,u)-2*dot(unit,u)
            let delta=expm1(-1.5*log1p(z))
            return (gm/r2)*(delta*unit-(1+delta)*u)
        }
        let d=r-x,d2=dot(d,d)
        guard d2>0,d2.isFinite else{throw PhysicsError.coincidentBodies}
        return gm*(d/(d2*sqrt(d2))-unit/r2)
    }

    func acceleration(_ x: [Vector], _ v: [Vector]) throws -> [Vector] {
        var a = Array(repeating: Vector.zero, count: gm.count)
        for i in gm.indices {
            for j in (i+1)..<gm.count {
                if gm[i] == 0 && gm[j] == 0 { continue }
                let d = x[j]-x[i], r2 = dot(d,d)
                guard r2 > 0, r2.isFinite else { throw PhysicsError.coincidentBodies }
                let inv = 1/(r2*sqrt(r2))
                a[i] += (gm[j]*inv)*d
                a[j] -= (gm[i]*inv)*d
            }
        }
        if relativistic, let mu = gm.first, mu > 0 {
            let c2 = Gravity.c*Gravity.c
            for i in 1..<gm.count {
                let r = x[i]-x[0], u = v[i]-v[0], r2 = dot(r,r)
                guard r2 > 0 else { throw PhysicsError.coincidentBodies }
                let radius = sqrt(r2)
                let aa = 4*mu/radius-dot(u,u), bb = 4*dot(r,u)
                let g = (mu/(c2*r2*radius))*(aa*r+bb*u)
                a[i] += g
                if gm[i] > 0 { a[0] -= (gm[i]/mu)*g }
            }
        }
        if let j = oblateness, let mu = gm.first, mu > 0 {
            for i in 1..<gm.count {
                let r = x[i]-x[0], r2 = dot(r,r)
                guard r2 > 0 else { throw PhysicsError.coincidentBodies }
                let radius = sqrt(r2), s = dot(r,j.axis)/radius
                let g = (-1.5*j.coefficient/(r2*r2))*((1-5*s*s)*(r/radius)+2*s*j.axis)
                a[i] += g
                if gm[i] > 0 { a[0] -= (gm[i]/mu)*g }
            }
        }
        for field in externalFields where field.gm>0 {
            for i in gm.indices {
                a[i] += try Self.tidalAcceleration(gm:field.gm,source:field.position,at:x[i])
            }
        }
        return a
    }

    private mutating func drift(_ h: Double) {
        for i in gm.indices { positions[i] += h*velocities[i] }
    }
    private mutating func kick(_ h: Double) throws {
        let a = try acceleration(positions, velocities)
        for i in gm.indices { velocities[i] += h*a[i] }
    }
    /// Use the same integrator for the Newtonian control in the 1PN diagnostic.
    mutating func stepRK4(_ h: Double) throws {
        let x = positions, v = velocities
        var xs = x, vs = v
        var dx = Array(repeating: Vector.zero, count: gm.count), dv = dx
        for stage in 0..<4 {
            let a = try acceleration(xs,vs)
            let weight = stage == 0 || stage == 3 ? 1.0 : 2.0
            let dt = stage == 2 ? h : h/2
            for i in gm.indices {
                let previousV = vs[i]
                dx[i] += weight*previousV
                dv[i] += weight*a[i]
                if stage < 3 {
                    xs[i] = x[i]+dt*previousV
                    vs[i] = v[i]+dt*a[i]
                }
            }
        }
        for i in gm.indices {
            positions[i] += (h/6)*dx[i]
            velocities[i] += (h/6)*dv[i]
        }
        time += h
    }

    mutating func step(_ h: Double) throws {
        if relativistic {
            try stepRK4(h)
            return
        }
        let w1 = 1.3512071919596578, w0 = -1.7024143839193153
        let c1 = w1/2, c2 = (w0+w1)/2
        drift(c1*h); try kick(w1*h); drift(c2*h); try kick(w0*h)
        drift(c2*h); try kick(w1*h); drift(c1*h)
        time += h
    }

    func tauMin() -> Double {
        var result = Double.infinity
        for i in gm.indices {
            for j in (i+1)..<gm.count {
                let g = gm[i]+gm[j]
                if g <= 0 { continue }
                let d = positions[j]-positions[i], r2 = dot(d,d)
                result = min(result, r2*sqrt(r2)/g)
            }
        }
        return sqrt(result)
    }

    func localError(_ h: Double) throws -> Double {
        var a = self, b = self
        try a.step(h); try b.step(h/2); try b.step(h/2)
        var error = 0.0
        for i in gm.indices {
            let d = a.positions[i]-b.positions[i]
            error = max(error, abs(d.x), abs(d.y), abs(d.z))
        }
        return error/15
    }

    mutating func advance(to end: Double, maxStep: Double = 0.02) throws {
        let limit = adaptive ? hmax : maxStep
        guard end.isFinite, limit.isFinite, limit > 0 else { throw PhysicsError.invalidInterval }
        let direction = end >= time ? 1.0 : -1.0
        while abs(end-time) > 1e-10 {
            var h = limit
            if adaptive { h = min(h,max(hmin,eta*tauMin())) }
            h = min(h,abs(end-time))
            guard time+direction*h != time else { throw PhysicsError.invalidInterval }
            try step(direction*h)
            steps += 1
            if adaptive, let tol = tolerance, controlEvery > 0, steps % controlEvery == 0 {
                let e = try localError(direction*h)
                lastError = e
                if e > tol { eta = max(1e-4,eta*max(0.5,0.9*pow(tol/e,0.2))) }
                else if e < tol*0.25 { eta = min(maxEta,eta*1.15) }
            }
        }
    }

    func momentum() -> Vector {
        gm.indices.reduce(.zero) { $0 + gm[$1]*velocities[$1] }
    }
    func angularMomentum() -> Vector {
        gm.indices.reduce(.zero) { $0 + gm[$1]*cross(positions[$1],velocities[$1]) }
    }
    // Newtonian diagnostic, not a conserved 1PN Hamiltonian.
    func energy() -> Double {
        var e = 0.0
        for i in gm.indices {
            e += 0.5*gm[i]*dot(velocities[i],velocities[i])
            for j in (i+1)..<gm.count where gm[i] > 0 && gm[j] > 0 {
                e -= gm[i]*gm[j]/norm(positions[i]-positions[j])
            }
        }
        return e/Gravity.sun
    }
}
