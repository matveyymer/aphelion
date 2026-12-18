import Foundation

/// Rendering policy only: the card and map still share the same physical clock.
enum SurfacePreviewPlayback {
    static func rotationDays(id:String,fallback:Double?) -> Double? {
        let period=CartographicFrame.coefficients[id].flatMap { $0.rate != 0 ? 360/$0.rate:nil } ?? fallback
        guard let period,period.isFinite,period != 0 else{return nil}
        return period
    }

    /// Keep a visible globe at 24 or more display samples/revolution at target
    /// cadence, leaving headroom for dropped frames and near-polar camera views.
    static func rateLimit(rotationDays:Double?,fps:Int) -> Double {
        guard let rotationDays,rotationDays.isFinite,rotationDays != 0 else{return .infinity}
        return abs(rotationDays)*Double(max(1,fps))/24
    }
}
