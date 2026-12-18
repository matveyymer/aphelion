import Foundation

// Double-precision port of v205 kerr-geodesics.js. G=c=M=1.
// Outgoing Cartesian Kerr-Schild coordinates; spin along +z.
enum Kerr {
    struct Parameters {
        let a: Double
        let horizon: Double
        let isco: Double
        init(spin: Double) {
            a = spin.isFinite ? min(0.95,max(0,spin)) : 0.8
            horizon = 1+sqrt(1-a*a)
            let z1 = 1+cbrt(1-a*a)*(cbrt(1+a)+cbrt(1-a))
            let z2 = sqrt(3*a*a+z1*z1)
            isco = 3+z2-sqrt(max(0,(3-z1)*(3+z1+2*z2)))
        }
    }
    struct Ray { var x: Vector; var p: Vector }
    struct Metric { var r: Double; var f: Double; var ell: Vector }

    static func metric(_ x: Vector, _ a: Double) -> Metric {
        let aa = 0.5*(dot(x,x)-a*a)
        let r = sqrt(max(0.0001,aa+sqrt(aa*aa+a*a*x.z*x.z)))
        let r2 = r*r, den = r2+a*a
        return Metric(r:r,f:2*r*r2/(r2*r2+a*a*x.z*x.z),
                      ell:Vector((r*x.x-a*x.y)/den,(r*x.y+a*x.x)/den,x.z/r))
    }
    static func ray(x: Vector, direction: Vector, spin: Double) throws -> Ray {
        let m = metric(x,spin)
        guard m.f < 1 else { throw PhysicsError.invalidState }
        let s = sqrt(1-m.f), z = dot(m.ell,direction)
        let w = direction+(s-1)*z*m.ell
        return Ray(x:x,p:(w+m.f*(1+z)*m.ell/s)/s)
    }
    static func hamiltonian(_ s: Ray, _ a: Double) -> Double {
        let m = metric(s.x,a), q = 1+dot(m.ell,s.p)
        return 0.5*(dot(s.p,s.p)-1-m.f*q*q)
    }
    static func derivative(_ s: Ray, _ a: Double) -> Ray {
        let m = metric(s.x,a), r = m.r, r2 = r*r, a2 = a*a, den = r2+a2
        let d = r2*r2+a2*s.x.z*s.x.z
        let ez = Vector(0,0,1)
        let gr = (r*r2*s.x+a2*r*s.x.z*ez)/d
        let gf = m.f*((3/r)*gr-(4*r*r2*gr+2*a2*s.x.z*ez)/d)
        var gp = Vector((r*s.p.x+a*s.p.y)/den,(r*s.p.y-a*s.p.x)/den,s.p.z/r)
        let pxy = s.p.x*s.x.x+s.p.y*s.x.y
        let elxy = s.p.x*m.ell.x+s.p.y*m.ell.y
        let pr = (pxy-2*r*elxy)/den-s.p.z*m.ell.z/r
        gp += pr*gr
        let q = 1+dot(m.ell,s.p)
        return Ray(x:s.p-m.f*q*m.ell,p:0.5*q*q*gf+m.f*q*gp)
    }
    private static func plus(_ s: Ray, _ d: Ray, _ h: Double) -> Ray {
        Ray(x:s.x+h*d.x,p:s.p+h*d.p)
    }
    static func step(_ s: Ray, spin: Double, h: Double) -> Ray {
        let k1 = derivative(s,spin)
        let k2 = derivative(plus(s,k1,h/2),spin)
        let k3 = derivative(plus(s,k2,h/2),spin)
        let k4 = derivative(plus(s,k3,h),spin)
        let dx = k1.x+2*k2.x+2*k3.x+k4.x
        let dp = k1.p+2*k2.p+2*k3.p+k4.p
        return Ray(x:s.x+(h/6)*dx,p:s.p+(h/6)*dp)
    }
    static func stepSize(radius: Double, horizon: Double) -> Double {
        min(6,max(0.018,0.10*(radius-0.72*horizon)))
    }
}
