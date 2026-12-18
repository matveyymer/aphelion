import Foundation

// v205 deterministic illustrative populations, not a catalogue of measured asteroids.
// The asteroid and Kuiper samples are massless test particles, integrated by leapfrog.
struct Belts {
    struct Seed {
        let a,theta,w,z: Double
    }
    struct RNG {
        var state: Int64 = 42
        mutating func next() -> Double {
            state = (state*16807)%2147483647
            return Double(state-1)/2147483646
        }
    }
    static let population: (seeds:[Seed],oort:[Vector]) = {
        var rng = RNG()
        var cloud: [Vector] = []
        for i in 0..<6500 {
            let inner = i<2600
            let r1 = inner ? 2000.0 : 20000.0, r2 = inner ? 20000.0 : 100000.0
            let r = cbrt(rng.next()*(r2*r2*r2-r1*r1*r1)+r1*r1*r1)
            let th = rng.next()*2*Double.pi
            let cz = (rng.next()*2-1)*(inner ? 0.35 : 1)
            let k = sqrt(1-cz*cz)
            cloud.append(Vector(r*k*cos(th),r*k*sin(th),r*cz))
            _ = rng.next(); _ = rng.next()
        }
        var result: [Seed] = []
        for (count,a1,a2,zs) in [(1600,2.1,3.3,0.1),(1500,42.0,48.0,0.09),(500,39.0,39.9,0.22),(450,48.0,100.0,0.3)] {
            for _ in 0..<count {
                let a = a1+rng.next()*(a2-a1)
                let th = rng.next()*6.283
                let w = 6.283/365.256/(a*sqrt(a))
                let z = (rng.next()+rng.next()+rng.next()-1.5)*a*zs
                result.append(Seed(a:a,theta:th,w:w,z:z))
            }
        }
        return (result,cloud)
    }()
    private(set) var positions: [Vector] = []
    private var velocities: [Vector] = []
    private var time: Double?
    mutating func reset(at day: Double) {
        positions = []; velocities = []
        for p in Self.population.seeds {
            let th = p.theta+p.w*day, v = sqrt(Gravity.sun/p.a)
            positions.append(Vector(p.a*cos(th),p.a*sin(th),p.z))
            velocities.append(Vector(-v*sin(th),v*cos(th),0))
        }
        time = day
    }
    mutating func advance(to day: Double, solar: NBody) {
        guard let t = time,day>=t,day-t<=0.004 else { reset(at:day);return }
        let dt = day-t
        guard dt>0 else { return }
        let sun = solar.positions[0]
        let perturbers: [(Vector,Double,Vector)] = solar.gm.indices.dropFirst().compactMap { i in
            let p = solar.positions[i]-sun,r = norm(p),g = solar.gm[i]
            guard g>1e-9,r>0 else { return nil }
            return (p,g,p/(r*r*r))
        }
        func acceleration(_ x: Vector) -> Vector {
            let r = norm(x)
            guard r>0 else { return .zero }
            var a = (-Gravity.sun/(r*r*r))*x
            for (p,g,origin) in perturbers {
                let d = p-x,r = norm(d)
                if r>0 { a += g*(d/(r*r*r)-origin) }
            }
            return a
        }
        for i in positions.indices {
            let v = velocities[i]+(dt/2)*acceleration(positions[i])
            let x = positions[i]+dt*v
            positions[i] = x
            velocities[i] = v+(dt/2)*acceleration(x)
        }
        time = day
    }
}
