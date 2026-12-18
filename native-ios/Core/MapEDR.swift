import Foundation

enum MapEDR {
    static let preferenceKey="graphics.mapHDR.v1"

    /// iOS headroom changes with ambient conditions and screen brightness.
    static func usableHeadroom(_ reported:Double)->Float {
        guard reported.isFinite else {return 1}
        return Float(min(4,max(1,reported)))
    }
}
