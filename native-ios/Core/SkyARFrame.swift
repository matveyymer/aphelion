import Foundation

/// Geometric, topocentric sky directions. UTC approximates UT1 for sidereal time.
/// Positions come from the app's ecliptic J2000 ephemeris, not image recognition.
struct SkyARFrame {
    static let brightStars = [
        "sirius","canopus","arcturus","vega","capella","acA","acB","procyon",
        "achernar","hadar","altair","acrux","aldebaran","spica","pollux","fomalhaut",
        "mimosa","regulus","castor","dubhe","alphard","eltanin","denebola","algol",
        "tauceti","epseri","epsind","cyg61"
    ]
    static let planets = ["moon","venus","jupiter","saturn","mars","mercury"]
    static let accessWord = "AURORA"
    static func accepts(_ word: String) -> Bool {
        word.trimmingCharacters(in:.whitespacesAndNewlines).uppercased() == accessWord
    }

    let east, up, north: Vector
    let observer: Vector

    init(latitude: Double, longitude: Double, altitudeMeters: Double, utc: Date) {
        let days = utc.timeIntervalSince1970 / 86400 - 10957.5
        let t = days / 36525
        let rad = Double.pi / 180
        let latitude = latitude * rad
        let sidereal = (280.46061837 + 360.98564736629 * days + 0.000387933*t*t
                        - t*t*t/38710000 + longitude).truncatingRemainder(dividingBy:360) * rad
        // Inverse of mean J2000 -> equator/equinox-of-date precession.
        let zeta = (2306.2181*t + 0.30188*t*t + 0.017998*t*t*t)*rad/3600
        let z = (2306.2181*t + 1.09468*t*t + 0.018203*t*t*t)*rad/3600
        let theta = (2004.3109*t - 0.42665*t*t - 0.041833*t*t*t)*rad/3600
        func j2000(_ v: Vector) -> Vector {
            let a = Vector(cos(z)*v.x+sin(z)*v.y,-sin(z)*v.x+cos(z)*v.y,v.z)
            let b = Vector(cos(theta)*a.x+sin(theta)*a.z,a.y,-sin(theta)*a.x+cos(theta)*a.z)
            return SkyCoordinates.ecliptic(Vector(cos(zeta)*b.x+sin(zeta)*b.y,
                                                   -sin(zeta)*b.x+cos(zeta)*b.y,b.z))
        }
        let p = cos(latitude), q = sin(latitude), c = cos(sidereal), s = sin(sidereal)
        east=j2000(Vector(-s,c,0))
        north=j2000(Vector(-q*c,-q*s,p))
        up=j2000(Vector(p*c,p*s,q))
        let e2=0.00669437999014, h=altitudeMeters/1000
        let n=6378.137/sqrt(1-e2*q*q)
        observer=j2000(Vector((n+h)*p*c,(n+h)*p*s,(n*(1-e2)+h)*q))/149597870.7
    }

    /// ARKit gravity-and-heading world: +X east, +Y up, -Z true north.
    func world(_ direction: Vector) -> Vector {
        Vector(dot(direction,east),dot(direction,up),-dot(direction,north))
    }

    func ecliptic(_ world: Vector) -> Vector { world.x*east + world.y*up - world.z*north }

    func direction(to target: Vector, fromEarth earth: Vector) -> Vector? {
        RotationModel.unit(world(target-earth-observer))
    }
}

// Session-only correction from a single identified object. It doesn't identify
// points from pixels or change the ephemeris.
struct SkyARAlignment {
    let axis: Vector
    let cosine, sine: Double

    init?(expected: Vector, observed: Vector) {
        guard let a=RotationModel.unit(expected),let b=RotationModel.unit(observed) else{return nil}
        let c=max(-1,min(1,dot(a,b)))
        // Larger discrepancies likely mean the selected point wasn't this object.
        guard c>=cos(Double.pi/6) else{return nil}
        let normal=cross(a,b),s=norm(normal)
        cosine=c
        sine=s
        axis=s>1e-12 ? normal/s : Vector(0,1,0)
    }

    func apply(_ v: Vector) -> Vector {rotate(v,s:sine)}
    func inverse(_ v: Vector) -> Vector {rotate(v,s:-sine)}
    private func rotate(_ v: Vector,s:Double)->Vector {
        cosine*v+s*cross(axis,v)+(1-cosine)*dot(axis,v)*axis
    }
}
