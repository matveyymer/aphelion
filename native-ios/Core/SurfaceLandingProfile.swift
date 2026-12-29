import Foundation

/// An explicitly illustrative local landing site, never measured topography or
/// evidence of an exoplanet surface. The prototype is restricted to known solids.
struct SurfaceLandingProfile: Equatable {
    enum Ground: Int { case regolith, earth, mars, ice, venus, titan }
    let radiusKM: Float
    let reliefKM: Float
    let ground: Ground
    let seed: Float
    let lowColor: SIMD3<Float>
    let highColor: SIMD3<Float>
    /// Relative optical depths at reference sea level. Not a density retrieval.
    let rayleigh: SIMD3<Float>
    let mie: Float
    let scaleHeightKM: Float
    let sunRadius: Float

    static func forBody(id: String) -> Self? {
        switch id {
        case "mercury":
            return Self(radiusKM:2439.7,reliefKM:0.46,ground:.regolith,seed:9.31,lowColor:SIMD3(0.26,0.23,0.21),highColor:SIMD3(0.64,0.58,0.51),rayleigh:.zero,mie:0,scaleHeightKM:0,sunRadius:0.012)
        case "venus":
            return Self(radiusKM:6051.8,reliefKM:0.70,ground:.venus,seed:12.62,lowColor:SIMD3(0.23,0.16,0.07),highColor:SIMD3(0.64,0.43,0.20),rayleigh:SIMD3(0.75,0.46,0.22),mie:8.0,scaleHeightKM:15.9,sunRadius:0.0064)
        case "earth":
            return Self(radiusKM:6371,reliefKM:0.92,ground:.earth,seed:35.2,lowColor:SIMD3(0.10,0.24,0.095),highColor:SIMD3(0.45,0.46,0.37),rayleigh:SIMD3(0.09,0.18,0.40),mie:0.055,scaleHeightKM:8.0,sunRadius:0.00465)
        case "mars":
            return Self(radiusKM:3389.5,reliefKM:1.1,ground:.mars,seed:19.7,lowColor:SIMD3(0.35,0.115,0.055),highColor:SIMD3(0.76,0.40,0.20),rayleigh:SIMD3(0.008,0.015,0.032),mie:0.22,scaleHeightKM:11.1,sunRadius:0.0030)
        case "moon":
            return Self(radiusKM:1737.4,reliefKM:0.48,ground:.regolith,seed:24.93,lowColor:SIMD3(0.18,0.175,0.17),highColor:SIMD3(0.58,0.57,0.55),rayleigh:.zero,mie:0,scaleHeightKM:0,sunRadius:0.00465)
        case "europa":
            return Self(radiusKM:1560.8,reliefKM:0.18,ground:.ice,seed:81.2,lowColor:SIMD3(0.29,0.18,0.13),highColor:SIMD3(0.73,0.77,0.75),rayleigh:.zero,mie:0,scaleHeightKM:0,sunRadius:0.0009)
        case "titan":
            return Self(radiusKM:2574.7,reliefKM:0.28,ground:.titan,seed:48.47,lowColor:SIMD3(0.18,0.10,0.045),highColor:SIMD3(0.66,0.37,0.11),rayleigh:SIMD3(0.23,0.36,0.48),mie:2.7,scaleHeightKM:22.0,sunRadius:0.00049)
        case "pluto":
            return Self(radiusKM:1188.3,reliefKM:0.72,ground:.ice,seed:98.7,lowColor:SIMD3(0.27,0.15,0.12),highColor:SIMD3(0.73,0.67,0.59),rayleigh:SIMD3(0.0003,0.0014,0.0035),mie:0.002,scaleHeightKM:43.0,sunRadius:0.00012)
        default:return nil
        }
    }

    static func supports(_ object: Catalog.Body) -> Bool {
        ["planet","moon","dwarf"].contains(object.category) && forBody(id:object.id) != nil
    }
}

/// Local illustrative tangent patch in km, yaw/pitch and sun elevation in radians.
/// The camera is always sampled relative to the generated ground height.
struct SurfaceLandingCamera: Equatable {
    static let altitudeRange = 2.0...1800.0
    static let pitchRange = -1.26...1.26
    static let extentKM:Double = 15
    private(set) var eastKM:Double=0
    private(set) var northKM:Double=0
    private(set) var yaw:Double=0.55
    private(set) var pitch:Double = -0.16
    private(set) var altitudeM:Double=600

    mutating func look(yawBy:Double,pitchBy:Double) {
        guard yawBy.isFinite,pitchBy.isFinite else{return}
        yaw=(yaw+yawBy).truncatingRemainder(dividingBy:2 * .pi)
        pitch=min(Self.pitchRange.upperBound,max(Self.pitchRange.lowerBound,pitch+pitchBy))
    }

    mutating func move(forwardKM:Double=0,rightKM:Double=0) {
        guard forwardKM.isFinite,rightKM.isFinite else{return}
        let east = eastKM+sin(yaw)*forwardKM+cos(yaw)*rightKM
        let north = northKM+cos(yaw)*forwardKM-sin(yaw)*rightKM
        eastKM=min(Self.extentKM,max(-Self.extentKM,east))
        northKM=min(Self.extentKM,max(-Self.extentKM,north))
    }

    mutating func setAltitude(_ meters:Double) {
        guard meters.isFinite else{return}
        altitudeM=min(Self.altitudeRange.upperBound,max(Self.altitudeRange.lowerBound,meters))
    }
}
