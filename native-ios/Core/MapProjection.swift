import Foundation

/// Every spatial layer projects against the same immutable camera and viewport.
struct MapProjection {
    let origin: Vector
    let size, center: SIMD2<Double>
    let scale: Double
    let side: Bool
    var eventView: EventViewingBasis? = nil

    /// Right/up/viewer coordinates; lighting, surfaces and orbit guides share this frame.
    func viewCoordinates(_ vector: Vector) -> Vector {
        if let eventView { return eventView.project(vector) }
        return side ? Vector(vector.x,vector.z,-vector.y) : vector
    }

    func offset(_ delta: Vector) -> SIMD2<Double> {
        let q=viewCoordinates(delta)
        return SIMD2(q.x*scale,-q.y*scale)
    }

    func point(_ world: Vector) -> SIMD2<Double> {
        center+offset(world-origin)
    }

    func depth(_ world: Vector) -> Double {
        viewCoordinates(world-origin).z
    }

    /// Clip in Double before handing coordinates to Metal. Very large orbits
    /// can cross a tiny viewport, where casting the far ends first loses pixels.
    func clip(_ a: SIMD2<Double>,_ b: SIMD2<Double>,padding: Double = 2) -> (SIMD2<Double>,SIMD2<Double>)? {
        let d=b-a
        guard a.x.isFinite,a.y.isFinite,b.x.isFinite,b.y.isFinite,d.x.isFinite,d.y.isFinite else {return nil}
        var lo=0.0,hi=1.0
        var startAxis: Int?,endAxis: Int?
        var startBound=0.0,endBound=0.0
        for axis in 0..<2 {
            let minEdge = -padding,maxEdge=size[axis]+padding
            if d[axis]==0 {
                guard a[axis]>=minEdge,a[axis]<=maxEdge else {return nil}
                continue
            }
            let enter = d[axis]>0 ? minEdge:maxEdge
            let exit = d[axis]>0 ? maxEdge:minEdge
            let t0=(enter-a[axis])/d[axis],t1=(exit-a[axis])/d[axis]
            if t0>lo {lo=t0;startAxis=axis;startBound=enter}
            if t1<hi {hi=t1;endAxis=axis;endBound=exit}
            guard lo<=hi else {return nil}
        }
        var p=a+d*lo,q=a+d*hi
        if let startAxis {p[startAxis]=startBound}
        if let endAxis {q[endAxis]=endBound}
        return (p,q)
    }
}

/// A nil center follows the current focus. A recognized manual gesture freezes
/// that same origin until the next deliberate flight, including after release.
struct MapCameraViewport {
    /// Numerical range only; no body-dependent zoom cap.
    static let maximumScale=1e10
    var center: Vector? = nil
    var scale = 5.0
    var pan: SIMD2<Double> = .zero

    func origin(following: Vector?) -> Vector { center ?? following ?? .zero }

    mutating func beginManual(following: Vector?) {
        if center == nil,let following { center=following }
    }

    mutating func translate(_ delta: SIMD2<Double>) { pan += delta }

    mutating func zoom(by factor: Double,from old: SIMD2<Double>,to new: SIMD2<Double>,size: SIMD2<Double>) {
        guard factor.isFinite,factor>0 else {return}
        let next=min(Self.maximumScale,max(1e-8,scale*factor))
        let centerOfView=size/2
        pan=new-centerOfView-(old-centerOfView-pan)*(next/scale)
        scale=next
    }

    func projection(size: SIMD2<Double>,following: Vector?,side: Bool) -> MapProjection {
        MapProjection(origin:origin(following:following),size:size,center:size/2+pan,scale:scale,side:side)
    }
}

enum MapMarkerStyle {
    /// UI-only guide for tiny projected planets. The real radius, hit target
    /// position and ephemerides are unchanged.
    static func planetGuideOpacity(category:String,id:String,radius:Double)->Double {
        guard radius.isFinite,radius>=0, id != "sun",
              ["planet","exo","dwarf"].contains(category) else {return 0}
        let u=max(0,min(1,(radius-2.5)/4.5))
        return 1-u*u*(3-2*u)
    }
}
