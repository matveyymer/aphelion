import Foundation

/// Geometric, topocentric sky directions. UTC approximates UT1 for sidereal time.
/// Positions come from the app's ecliptic J2000 ephemeris, not image recognition.
struct SkyARFrame {
    static let brightStars = [
        "sirius","canopus","arcturus","vega","capella","acA","acB","procyon",
        "achernar","hadar","altair","acrux","aldebaran","betelgeuse","spica","pollux","fomalhaut",
        "mimosa","regulus","castor","dubhe","alphard","eltanin","denebola","algol",
        "tauceti","epseri","epsind","cyg61"
    ]
    // Johnson V, ESA Hipparcos I/239/hip_main. These reference values are
    // not adjusted for weather, light pollution, or variability (e.g. Algol).
    static let apparentMagnitude:[String:Double] = [
        "sirius": -1.44, // HIP 32349
        "canopus": -0.62, // HIP 30438
        "arcturus": -0.05, // HIP 69673
        "vega": 0.03, // HIP 91262
        "capella": 0.08, // HIP 24608
        "acA": -0.01, // HIP 71683
        "acB": 1.35, // HIP 71681
        "procyon": 0.40, // HIP 37279
        "achernar": 0.45, // HIP 7588
        "hadar": 0.61, // HIP 68702
        "altair": 0.76, // HIP 97649
        "acrux": 0.77, // HIP 60718
        "aldebaran": 0.87, // HIP 21421
        "betelgeuse": 0.42, // mean reference; highly variable, not a live magnitude
        "spica": 0.98, // HIP 65474
        "pollux": 1.16, // HIP 37826
        "fomalhaut": 1.17, // HIP 113368
        "mimosa": 1.25, // HIP 62434
        "regulus": 1.36, // HIP 49669
        "castor": 1.58, // HIP 36850
        "dubhe": 1.81, // HIP 54061
        "alphard": 1.99, // HIP 46390
        "eltanin": 2.24, // HIP 87833
        "denebola": 2.14, // HIP 57632
        "algol": 2.09, // HIP 14576
        "tauceti": 3.49, // HIP 8102
        "epseri": 3.72, // HIP 16537
        "epsind": 4.69, // HIP 108870
        "cyg61": 5.20, // HIP 104214
    ]
    static let magnitudePreferenceKey="skyAR.maximumStellarMagnitude"
    static let magnitudeRange=(-1.5)...6.0
    static let defaultMagnitudeLimit=6.0

    static func clampedMagnitudeLimit(_ limit:Double)->Double {
        guard limit.isFinite else{return defaultMagnitudeLimit}
        return min(magnitudeRange.upperBound,max(magnitudeRange.lowerBound,limit))
    }

    static func targetIDs(night:Bool,magnitudeLimit:Double)->[String] {
        guard night else{return planets}
        let limit=clampedMagnitudeLimit(magnitudeLimit)
        let stars=brightStars.compactMap { id -> (String,Double)? in
            guard let mag=apparentMagnitude[id],mag<=limit else{return nil}
            return (id,mag)
        }.sorted { $0.1<$1.1 }.map { $0.0 }
        return planets+stars
    }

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

    /// Resolve velocity at the frame epoch instead of holding the Moon and planets
    /// at a minute-old position. Retard Solar System target positions by one light
    /// travel time (linear approximation); catalogue stars already describe observed
    /// directions at their reference epoch, so do not apply a stellar light delay.
    func apparentDirection(target: MapMotionState, earth: MapMotionState,
                           daysFromSample dt: Double, solarSystem: Bool,
                           refraction: Bool = true) -> Vector? {
        guard dt.isFinite, abs(dt) <= 0.01 else{return nil}
        let earthNow=earth.position+dt*earth.velocity
        var targetNow=target.position+dt*target.velocity
        if solarSystem {
            let lightDays=norm(targetNow-earthNow-observer)/173.1446326846693
            targetNow=targetNow-lightDays*target.velocity
        }
        guard var ray=RotationModel.unit(targetNow-earthNow-observer) else{return nil}
        // First-order annual aberration; Earth velocity is heliocentric here.
        let beta=earth.velocity/173.1446326846693
        ray=RotationModel.unit(ray+beta-dot(ray,beta)*ray) ?? ray
        guard let result=RotationModel.unit(world(ray)) else{return nil}
        return refraction ? Self.standardRefraction(result):result
    }

    /// Standard-atmosphere Bennett estimate. Near-horizon uncertainty can be large;
    /// preserve the azimuth and do not extrapolate the approximation below -1°.
    static func standardRefraction(_ ray: Vector) -> Vector {
        let altitude=asin(min(1,max(-1,ray.y)))*180/Double.pi
        guard altitude >= -1, altitude < 85 else{return ray}
        let tangent=hypot(ray.x,ray.z)
        guard tangent > 1e-8 else{return ray}
        let correction=max(0,min(0.65,1.02/tan((altitude+10.3/(altitude+5.11))*Double.pi/180)/60))
        let apparent=(altitude+correction)*Double.pi/180
        return Vector(ray.x/tangent*cos(apparent),sin(apparent),ray.z/tangent*cos(apparent))
    }

    /// North-clockwise heading, valid only for vectors with a horizontal component.
    static func heading(_ ray: Vector) -> Double? {
        guard hypot(ray.x,ray.z)>0.15 else{return nil}
        return (atan2(ray.x,-ray.z)*180/Double.pi+360).truncatingRemainder(dividingBy:360)
    }
}

// Session-only correction from a single identified object. It doesn't identify
// points from pixels or change the ephemeris.
struct SkyARAlignment {
    let axis: Vector
    let cosine, sine: Double

    init?(expected: Vector, observed: Vector) {
        guard let a=RotationModel.unit(expected),let b=RotationModel.unit(observed),
              hypot(a.x,a.z)>0.30,hypot(b.x,b.z)>0.30 else{return nil}
        // Gravity is measured independently of compass heading. A single sighting
        // cannot determine arbitrary three-dimensional rotation; correct yaw only
        // and reject mismatched altitude or unrelated lights.
        guard abs(asin(max(-1,min(1,a.y)))-asin(max(-1,min(1,b.y))))<=6*Double.pi/180 else{return nil}
        let ah=Vector(a.x,0,a.z)/hypot(a.x,a.z)
        let bh=Vector(b.x,0,b.z)/hypot(b.x,b.z)
        let c=max(-1,min(1,dot(ah,bh)))
        guard c>=cos(Double.pi/3) else{return nil}
        cosine=c
        sine=cross(ah,bh).y
        axis=Vector(0,1,0)
    }

    func apply(_ v: Vector) -> Vector {rotate(v,s:sine)}
    func inverse(_ v: Vector) -> Vector {rotate(v,s:-sine)}
    private func rotate(_ v: Vector,s:Double)->Vector {
        cosine*v+s*cross(axis,v)+(1-cosine)*dot(axis,v)*axis
    }
}

/// Digital crop around the viewport centre. Labels, tap rays and sky-mask
/// samples use the same crop as the camera preview.
struct SkyARZoom {
    static let range = 1.0...2.0
    static let presets = [1.0, 1.5, 2.0]
    let factor: Double

    init(_ factor: Double) {
        self.factor = factor.isFinite ? min(Self.range.upperBound,max(Self.range.lowerBound,factor)) : 1
    }

    func display(_ normalized: Double) -> Double {
        0.5 + (normalized - 0.5) * factor
    }

    func source(_ normalized: Double) -> Double {
        0.5 + (normalized - 0.5) / factor
    }
}

/// Infinite camera rays are projected as directions (homogeneous w=0).
/// Convert the resulting clip point to ARKit's normalized top-left viewport,
/// then apply the same centered crop used for the displayed camera image.
struct SkyARProjection {
    static func normalized(clipX:Double,clipY:Double,clipW:Double)->(x:Double,y:Double)? {
        guard clipX.isFinite,clipY.isFinite,clipW.isFinite,clipW>0 else{return nil}
        let x=0.5+0.5*clipX/clipW,y=0.5-0.5*clipY/clipW
        return (x,y)
    }
}
