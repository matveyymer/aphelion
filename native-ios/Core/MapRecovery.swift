import Foundation

/// A visible close cloud needs the same isolated render lifecycle regardless
/// of the camera's selected/focused catalogue ID (which can lag an interrupted flight).
enum MapCloudRecovery {
    static func shouldResetForDestination(_ destination:String,
                                          projection:MapProjection,
                                          positions:[String:Vector])->Bool {
        for (id,record) in NebulaCatalog.records where id != destination {
            guard let center=positions[id] else{continue}
            let radius=record.radiusAU
            if let volume=NebulaMapProjection(projection:projection,world:center,radius:radius),
               norm(volume.eye)<1.6 {return true}
            guard let scale=projection.localScale(at:center) else{continue}
            let point=projection.point(center),apparentRadius=radius*scale
            guard point.x.isFinite,point.y.isFinite,apparentRadius.isFinite else{continue}
            if NebulaMapProjection.coversDisplay(point:point,radius:apparentRadius,size:projection.size) {
                return true
            }
        }
        return false
    }
}

/// A bundled atlas can fail to decode/upload temporarily (for example during
/// a camera transition with high memory pressure). Missing URLs are handled
/// separately; transient failures use a bounded, per-tier exponential backoff.
struct MapTextureRetry {
    private struct Failure {
        let count:Int
        let retryAt:TimeInterval
    }
    private var failures:[String:Failure]=[:]

    func permits(_ key:String,at now:TimeInterval)->Bool {
        guard let failure=failures[key] else{return true}
        return now>=failure.retryAt
    }

    mutating func failed(_ key:String,at now:TimeInterval) {
        let count=min(5,(failures[key]?.count ?? 0)+1)
        let delay=min(30.0,pow(2.0,Double(count)))
        failures[key]=Failure(count:count,retryAt:now+delay)
    }

    mutating func succeeded(_ key:String) {
        failures.removeValue(forKey:key)
    }
}

enum MapResidency {
    static func victim(_ keys:[String],protectedID:String)->String? {
        keys.first { !$0.hasPrefix(protectedID+":") } ?? keys.first
    }
    static func canAnimate(visible:Bool,active:Bool,paused:Bool=false)->Bool {
        visible && active && !paused
    }
}
