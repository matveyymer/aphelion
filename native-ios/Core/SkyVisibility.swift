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

/// Hysteresis per celestial object; asynchronous inference gaps are not walls.
struct SkyTargetVisibility {
    private var lastSample = -Double.infinity
    private var lastSky = -Double.infinity
    private var blockedSince:Double?=nil
    private var visible=false

    mutating func update(observation:Bool?,capturedAt:Double?,now:Double)->Bool {
        if let observation,let capturedAt,capturedAt>lastSample,capturedAt<=now {
            lastSample=capturedAt
            if observation {
                lastSky=capturedAt
                blockedSince=nil
                visible=true
            } else {
                if blockedSince==nil {blockedSince=capturedAt}
                if let blockedSince,capturedAt-blockedSince>=0.35 {visible=false}
            }
        }
        if now-lastSky>1.0 {visible=false}
        return visible
    }
}
