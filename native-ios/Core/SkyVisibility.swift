import Foundation

/// A conservative, per-pixel sky mask. Scores must be absolute, never stretched
/// per frame: normalizing a wall-only view would invent high-confidence sky.
struct SkyVisibility {
    let side: Int
    let scores: [UInt8]
    var hasSky:Bool {scores.contains { $0 >= 217 }}

    /// Distinguish high-confidence sky, clear obstruction and uncertain pixels.
    /// Uncertainty is not evidence that an astronomical position moved.
    func observation(x: Double, y: Double) -> Bool? {
        guard side>0,scores.count==side*side,x>=0,x<1,y>=0,y<1 else{return nil}
        let score=scores[Int(y*Double(side))*side+Int(x*Double(side))]
        if score>=217 {return true}
        if score<=110 {return false}
        return nil
    }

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
