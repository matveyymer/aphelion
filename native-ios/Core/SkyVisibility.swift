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

    /// The segmentation model may mistake a dark sky or a
    /// saturated astronomical point for a wall. At night, reject a direction
    /// only when there is confirmed sky somewhere and the entire immediate
    /// neighborhood is confidently an obstruction. A mixed/low-light frame
    /// is unknown; it must not suppress calculated celestial positions.
    func nightObservation(x: Double, y: Double, hasConfirmedSky: Bool) -> Bool? {
        guard let center = observation(x: x, y: y) else { return nil }
        if center { return true }
        guard hasConfirmedSky else { return nil }
        for radius in [0.025, 0.055] {
            for (dx, dy) in [(-radius,0.0),(radius,0.0),(0.0,-radius),(0.0,radius),
                             (-radius,-radius),(radius,-radius),(-radius,radius),(radius,radius)] {
                guard observation(x: x+dx, y: y+dy) == false else { return nil }
            }
        }
        return false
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

    mutating func update(observation:Bool?,capturedAt:Double?,now:Double,allowUnconfirmed:Bool=false)->Bool {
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
        if allowUnconfirmed {
            // Nighttime fallback is deliberately a calculated direction,
            // not a claim of optical visibility. Require fresh, sustained
            // obstruction evidence before removing it from the display.
            if let blockedSince, lastSample-blockedSince>=0.35, now-lastSample<=1.0 {
                return false
            }
            return true
        }
        if now-lastSky>1.0 {visible=false}
        return visible
    }
}
