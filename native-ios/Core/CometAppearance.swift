import Foundation

/// Illustrative comet nucleus material. Only 67P's two-lobed silhouette is
/// based on resolved shape evidence; no image, activity observation or albedo
/// measurement is being synthesized. See ESA Rosetta: Getting to know Rosetta's comet.
enum CometAppearance {
    static let maximumExtent: Double = 1.5

    static func nucleusTraits(id: String, radiusKm: Double, seed: Float) -> SIMD4<Float> {
        let s = seed.isFinite ? min(1,max(0,seed)) : 0.5
        let radius = radiusKm.isFinite ? max(0,radiusKm) : 0
        // Shape and contrast priors are not fitted to the available size.
        let deposits = min(Float(0.46),0.16+0.18*s+Float(min(12,radius))*0.01)
        return SIMD4(0.66+0.22*s,0.59+0.19*(1-s),deposits,id == "67p" ? 1:0)
    }

    /// Smooth proximity cue for a faint illustrative inner coma, not a
    /// sublimation threshold, composition estimate or tail measurement.
    static func comaStrength(heliocentricAU distance: Double) -> Float {
        guard distance.isFinite, distance>0 else { return 0 }
        let r = max(0.4,distance)
        let irradiance = 1/(r*r)
        let t = min(1,max(0,(irradiance-0.0625)/0.9375))
        return Float(t*t*(3-2*t))
    }

    static func comaStrength(id: String, positions: [String:Vector]) -> Float {
        guard let body=positions[id],let sun=positions["sun"] else {return 0}
        return comaStrength(heliocentricAU:norm(body-sun))
    }
}
