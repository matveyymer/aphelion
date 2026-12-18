import Foundation

/// A viewing orientation local to the object card. It never mutates the simulated body.
struct BodyPreviewCamera: Equatable {
    static let radiansPerPoint = 0.011
    private(set) var yaw = 0.0
    private(set) var pitch = 0.0

    mutating func drag(x: Double, y: Double) {
        rotate(yawBy: -x * Self.radiansPerPoint, pitchBy: y * Self.radiansPerPoint)
    }

    mutating func rotate(yawBy: Double = 0, pitchBy: Double = 0) {
        guard yawBy.isFinite,pitchBy.isFinite else { return }
        yaw = (yaw + yawBy.truncatingRemainder(dividingBy:2 * .pi))
            .truncatingRemainder(dividingBy:2 * .pi)
        pitch = max(-.pi/2,min(.pi/2,pitch + pitchBy))
    }

    var basis: Basis {
        let c=cos(yaw),s=sin(yaw),a=cos(pitch),b=sin(pitch)
        return Basis(right:Vector(c,s,0),up:Vector(-s*b,c*b,a),towardObserver:Vector(s*a,-c*a,b))
    }

    struct Basis {
        let right,up,towardObserver: Vector
        func project(_ v: Vector) -> Vector {
            Vector(dot(v,right),dot(v,up),dot(v,towardObserver))
        }
    }

    /// Start a rotation on or near the globe; swiping the surrounding space still scrolls.
    static func acceptsTouch(x:Double,y:Double,width:Double,height:Double,scale:Double=1) -> Bool {
        guard width.isFinite,height.isFinite,width>0,height>0 else { return false }
        let r=min(0.50,0.37*max(1,scale))*min(width,height)
        return hypot(x-width/2,y-height/2)<=r
    }
}
