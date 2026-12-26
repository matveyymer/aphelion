import Foundation

/// Camera-only preview tone curve. It darkens diffuse skyglow in shadows and
/// midtones, without crushing whites or inventing any astronomical objects.
enum SkyARCameraTone {
    static func clamp(_ value: Double) -> Double {
        value.isFinite ? max(0, min(1, value)) : 0
    }

    /// Scene lighting, not time of day: already dark skies receive little
    /// correction; the correction fades in bright daylight.
    static func automaticStrength(background: Double) -> Double {
        let luma = clamp(background)
        let rise = smoothstep(0.025, 0.23, luma)
        let daylightFade = 1 - smoothstep(0.48, 0.73, luma)
        return 0.78 * rise * daylightFade
    }

    static func strength(background: Double, manual: Double) -> Double {
        max(automaticStrength(background: background), min(0.8, clamp(manual)))
    }

    // f(x) = x * (1 - s(1-x)^2). Monotonic on [0,1], with f(0)=0 and
    // f(1)=1, so bright sources remain bright while background is darker.
    static func apply(_ value: Double, strength: Double) -> Double {
        let x = clamp(value)
        return x * (1 - clamp(strength) * (1-x) * (1-x))
    }

    static func backgroundSample(_ samples: [Double]) -> Double? {
        let valid = samples.filter { $0.isFinite && $0 >= 0 && $0 <= 1 }.sorted()
        guard !valid.isEmpty else { return nil }
        return valid[Int(Double(valid.count-1)*0.65)]
    }

    private static func smoothstep(_ a: Double, _ b: Double, _ value: Double) -> Double {
        let t = clamp((value-a)/(b-a))
        return t*t*(3-2*t)
    }
}
