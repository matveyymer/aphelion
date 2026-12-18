import Foundation

/// A conservative, per-pixel sky mask. Scores must be absolute, never stretched
/// per frame: normalizing a wall-only view would invent high-confidence sky.
struct SkyVisibility {
    let side: Int
    let scores: [UInt8]
    var hasSky:Bool {scores.contains { $0 >= 217 }}

    func allows(x: Double, y: Double, marginX: Double = 0, marginY: Double = 0) -> Bool {
        guard side > 0, scores.count == side * side else {return false}
        for (dx,dy) in [(0.0,0.0),(-marginX,0),(marginX,0),(0,-marginY),(0,marginY),
                        (-marginX,-marginY),(marginX,-marginY),(-marginX,marginY),(marginX,marginY)] {
            let u=x+dx,v=y+dy
            guard u>=0,u<1,v>=0,v<1,
                  scores[Int(v*Double(side))*side+Int(u*Double(side))] >= 217 else {return false}
        }
        return true
    }
}
