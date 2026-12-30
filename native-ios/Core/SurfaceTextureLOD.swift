/// The map uses the same source atlas at every scale. The tiers control
/// texture memory and detail, never whether a resolved surface is coloured.
enum SurfaceTextureLOD {
    static func needsNativeFrame(radius:Double, shortEdge:Double) -> Bool {
        shortEdge > 0 && radius >= shortEdge * 0.12
    }

    static let coarseWidth = 128

    static func mapWidth(radiusPixels: Double, maxWidth: Int) -> Int {
        let requested: Int
        switch radiusPixels {
        case ..<24: requested = coarseWidth
        case ..<150: requested = 512
        case ..<400: requested = 1024
        case ..<900: requested = 2048
        default: requested = 4096
        }
        return min(requested, min(4096, max(1024, maxWidth)))
    }

    static func fallbackWidths(below requested: Int) -> [Int] {
        [2048,1024,512,coarseWidth].filter{$0<requested}
    }

    /// Reserve roughly six texels of atlas width per pixel of projected radius
    /// at the center of the body, before the next larger resident tier is used.
    /// The shader's existing mip filtering handles the finer level at smaller
    /// scales, so retaining it while zooming out avoids tier oscillation.
    static func icyMapWidth(radiusPixels: Double, maxWidth: Int, nativeWidth: Int) -> Int {
        let requested: Int
        switch radiusPixels {
        case ..<21: requested = coarseWidth
        case ..<82: requested = 512
        case ..<164: requested = 1024
        case ..<328: requested = 2048
        default: requested = 4096
        }
        return min(requested, icyMapLimit(maxWidth: maxWidth,nativeWidth: nativeWidth))
    }

    static func icyMapLimit(maxWidth: Int,nativeWidth: Int) -> Int {
        min(nativeWidth, min(4096, max(1024, maxWidth)))
    }

    static func icyRequestWidth(radiusPixels:Double,maxWidth:Int,nativeWidth:Int,
                                hasCoarsePair:Bool,loadedFineWidth:Int?) -> Int? {
        guard hasCoarsePair else{return coarseWidth}
        let desired=icyMapWidth(radiusPixels:radiusPixels,maxWidth:maxWidth,nativeWidth:nativeWidth)
        let cap=icyMapLimit(maxWidth:maxWidth,nativeWidth:nativeWidth)
        let resident=(loadedFineWidth ?? 0)<=cap ? (loadedFineWidth ?? 0):0
        return desired>max(coarseWidth,resident) ? desired:nil
    }

    static func pairedReliefWidth(albedoWidth: Int) -> Int {
        min(2048,albedoWidth)
    }
}
