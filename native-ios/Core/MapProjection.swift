import Foundation

/// Every spatial layer projects against the same immutable camera and viewport.
struct MapOrbitCamera: Equatable {
    static let preferenceKey="map.camera.perspective"
    var yaw=0.42
    var pitch=0.69

    mutating func rotate(horizontal:Double,vertical:Double) {
        yaw=(yaw-horizontal*0.006).truncatingRemainder(dividingBy:2*Double.pi)
        pitch=max(-1.54,min(1.54,pitch+vertical*0.006))
    }

    var basis: MapCameraBasis { MapCameraBasis(yaw:yaw,pitch:pitch) }
}

struct MapCameraBasis {
    let right,up,toward:Vector

    init(yaw:Double,pitch:Double) {
        let cy=cos(yaw),sy=sin(yaw),cp=cos(pitch),sp=sin(pitch)
        right=Vector(cy,sy,0)
        up=Vector(-sy*sp,cy*sp,cp)
        toward=Vector(sy*cp,-cy*cp,sp)
    }

    func project(_ delta:Vector)->Vector {
        Vector(dot(delta,right),dot(delta,up),dot(delta,toward))
    }
}

struct MapProjection {
    let origin: Vector
    let size, center: SIMD2<Double>
    let scale: Double
    let side: Bool
    var eventView: EventViewingBasis? = nil
    var cameraBasis: MapCameraBasis? = nil
    var isPerspective: Bool {cameraBasis != nil && eventView == nil}
    var focal:Double { max(1,min(size.x,size.y))*0.86 }
    var eyeDistance:Double { focal/scale }
    var near:Double { eyeDistance*0.025 }

    /// Screen pan translated back into the plane through the camera target.
    var rangeCenter:Vector {
        let p=(size/2-center)/scale
        if eventView != nil {return origin}
        if let cameraBasis {return origin+cameraBasis.right*p.x-cameraBasis.up*p.y}
        return origin+(side ? Vector(p.x,0,-p.y):Vector(p.x,-p.y,0))
    }

    func localScale(at world:Vector)->Double? {
        guard isPerspective else{return scale}
        let d=eyeDistance-depth(world)
        return d>=near ? focal/d:nil
    }

    /// Right/up/viewer coordinates; lighting, surfaces and orbit guides share this frame.
    func viewCoordinates(_ vector: Vector) -> Vector {
        if let eventView { return eventView.project(vector) }
        if let cameraBasis {return cameraBasis.project(vector)}
        return side ? Vector(vector.x,vector.z,-vector.y) : vector
    }

    func offset(_ delta: Vector) -> SIMD2<Double> {
        let q=viewCoordinates(delta)
        return SIMD2(q.x*scale,-q.y*scale)
    }

    func point(_ world: Vector) -> SIMD2<Double> {
        guard isPerspective else {return center+offset(world-origin)}
        let p=viewCoordinates(world-origin),d=eyeDistance-p.z
        guard d>=near else {return SIMD2(repeating:Double.nan)}
        return perspectivePoint(p)
    }

    private func perspectivePoint(_ p:Vector)->SIMD2<Double> {
        center+SIMD2(p.x,-p.y)*(focal/max(near,eyeDistance-p.z))
    }

    /// Clip in camera space before projective division, then clip to the viewport.
    func projectSegment(_ a:Vector,_ b:Vector)->(SIMD2<Double>,SIMD2<Double>)? {
        guard isPerspective else{return clip(point(a),point(b))}
        var p=viewCoordinates(a-origin),q=viewCoordinates(b-origin)
        let limit=eyeDistance-near
        if p.z>limit && q.z>limit {return nil}
        if p.z>limit {p=p+(q-p)*((limit-p.z)/(q.z-p.z))}
        if q.z>limit {q=q+(p-q)*((limit-q.z)/(p.z-q.z))}
        return clip(perspectivePoint(p),perspectivePoint(q))
    }

    /// Conservative frustum test for orbit bounding spheres.
    func includesSphere(center world:Vector,radius:Double)->Bool {
        guard isPerspective else{return true}
        let p=viewCoordinates(world-origin),d=eyeDistance-p.z
        guard d+radius>=near else{return false}
        let l=(-center.x-2)/focal,r=(size.x-center.x+2)/focal
        let bottom=(center.y-size.y-2)/focal,top=(center.y+2)/focal
        return p.x-l*d >= -radius*hypot(1,l) && r*d-p.x >= -radius*hypot(1,r)
            && p.y-bottom*d >= -radius*hypot(1,bottom) && top*d-p.y >= -radius*hypot(1,top)
    }

    /// Conservative bounds for a whole static population. Unlike the
    /// perspective-only orbit test this also rejects disjoint top/side views.
    func includesProjectedSphere(center world:Vector,radius:Double)->Bool {
        guard radius.isFinite,radius>=0,scale.isFinite,scale>0 else{return true}
        if isPerspective {return includesSphere(center:world,radius:radius)}
        let p=point(world),extent=radius*scale
        guard p.x.isFinite,p.y.isFinite,extent.isFinite else{return true}
        return p.x+extent >= -2 && p.y+extent >= -2
            && p.x-extent <= size.x+2 && p.y-extent <= size.y+2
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

/// Normalized illustrative cloud volume for close perspective rendering.
struct NebulaMapProjection {
    let eye:Vector
    let center:SIMD2<Double>
    let focal:Double

    init?(projection:MapProjection,world:Vector,radius:Double) {
        guard projection.isPerspective,radius.isFinite,radius>0,
              projection.focal.isFinite,projection.focal>0 else{return nil}
        let p=projection.viewCoordinates(world-projection.origin)
        // Subtract in Double before normalizing: world positions are hundreds
        // of millions of AU away and the camera may be deep inside the cloud.
        let eye=Vector(-p.x,-p.y,projection.eyeDistance-p.z)/radius
        guard norm(eye).isFinite,norm(eye)<=8,
              projection.includesSphere(center:world,radius:radius) else{return nil}
        self.eye=eye;self.center=projection.center;self.focal=projection.focal
    }

    /// Mirrors the MSL sphere interval, clipping at the camera rather than
    /// dropping the whole cloud when its centre crosses the near plane.
    func interval(at point:SIMD2<Double>)->ClosedRange<Double>? {
        let delta=(point-center)/focal
        let v=Vector(delta.x,-delta.y,-1)
        let direction=v/norm(v)
        let b=dot(eye,direction)
        let disc=b*b-dot(eye,eye)+1
        guard disc.isFinite,disc>0 else{return nil}
        let extent=sqrt(disc),start=max(0,-b-extent),end = -b+extent
        guard end>start else{return nil}
        return start...end
    }

    static func normalizedOffset(point:SIMD2<Double>,radius:Double)->SIMD2<Double> {
        SIMD2(-point.x/radius,point.y/radius)
    }

    /// These clouds are illustrative fields, not arbitrarily detailed terrain.
    /// Four screen widths of radius still put the perspective eye inside the
    /// volume, but avoid magnifying an unresolved patch into an enormous pixel.
    static func maximumZoom(radius:Double,size:SIMD2<Double>)->Double {
        guard radius.isFinite,radius>0,size.x>0,size.y>0 else{return MapCameraViewport.maximumScale}
        return MapCameraViewport.boundedScale(4*min(size.x,size.y)/radius)
    }

    static func isDeepZoom(scale:Double,radius:Double,size:SIMD2<Double>)->Bool {
        scale.isFinite && radius.isFinite && radius>0 && scale*radius > 1.6*min(size.x,size.y)
    }

    /// The volume is smooth and diffuse. Keep its expensive ray march in a
    /// separate bounded raster, NOT the map's drawable or the label raster.
    static func volumeRasterSize(width:Int,height:Int,maximumEdge:Int=840)->SIMD2<Int> {
        guard width>0,height>0,maximumEdge>0 else{return SIMD2(1,1)}
        let factor=min(1,Double(maximumEdge)/Double(max(width,height)))
        return SIMD2(max(1,Int((Double(width)*factor).rounded())),
                     max(1,Int((Double(height)*factor).rounded())))
    }

    /// A cloud covering most of the display uses a bounded volume step count
    /// rather than forcing every overlay and body into a low-res drawable.
    static func coversDisplay(point:SIMD2<Double>,radius:Double,size:SIMD2<Double>)->Bool {
        guard size.x>0,size.y>0,radius.isFinite,radius>0 else{return false}
        let x=max(0,min(size.x,point.x+radius)-max(0,point.x-radius))
        let y=max(0,min(size.y,point.y+radius)-max(0,point.y-radius))
        return x*y>=0.72*size.x*size.y
    }
}

/// A nil center follows the current focus. Interrupted flights can instead
/// hold a world-space center while gestures change the screen offset.
struct MapCameraViewport {
    /// Numerical range only; no body-dependent zoom cap.
    static let minimumScale=1e-8
    static let maximumScale=1e10
    static func boundedScale(_ requested:Double)->Double {
        min(maximumScale,max(minimumScale,requested))
    }
    var center: Vector? = nil
    var scale = 5.0
    var pan: SIMD2<Double> = .zero

    func origin(following: Vector?) -> Vector { center ?? following ?? .zero }

    mutating func beginManual(following: Vector?) {
        if center == nil,let following { center=following }
    }

    mutating func translate(_ delta: SIMD2<Double>) { pan += delta }

    mutating func zoom(by factor: Double,from old: SIMD2<Double>,to new: SIMD2<Double>,size: SIMD2<Double>,maximum:Double=MapCameraViewport.maximumScale) {
        guard factor.isFinite,factor>0 else {return}
        let next=min(Self.boundedScale(scale*factor),max(Self.minimumScale,maximum))
        let centerOfView=size/2
        pan=new-centerOfView-(old-centerOfView-pan)*(next/scale)
        scale=next
    }

    func projection(size: SIMD2<Double>,following: Vector?,side: Bool) -> MapProjection {
        MapProjection(origin:origin(following:following),size:size,center:size/2+pan,scale:scale,side:side)
    }
}

enum MapMarkerStyle {
    static let strictKey="graphics.strictPlanetScale"
    static func hasModel(category:String,id:String,focused:Bool)->Bool {
        id=="sun" || category=="planet" || category=="dwarf" ||
        (focused && (category=="exo" || category=="moon" || category=="asteroid")) ||
        ["moon","io","europa","ganymede","callisto","titan","triton"].contains(id)
    }

    // Presentation in points only. Blend the lower bound into the physical
    // projection with matching first derivatives at either end.
    static func modelRadius(category:String,id:String,physical:Double,visibility:Double,strict:Bool)->Double {
        guard physical.isFinite,physical>=0 else{return 0}
        if strict {return physical}
        let minimum:Double
        switch id {
        case "sun": minimum=7
        // Compact textured models, not large planet icons. Keep the Sun's
        // overview radius unchanged and allow even Saturn's outer ring to
        // fit well inside the Sun's silhouette at system overview scale.
        case "jupiter": minimum=1.8
        case "saturn": minimum=1.15
        case "uranus","neptune": minimum=0.9
        case "earth","venus": minimum=0.65
        case "mars": minimum=0.5
        case "mercury": minimum=0.43
        default:
            minimum=category=="planet" || category=="exo" ? 0.65 : 0.40
        }
        let r=minimum*max(0,min(1,visibility))
        if r==0 || physical>=1.5*r {return physical}
        let t=max(0,physical/r-0.5)
        return r*(1+0.5*t*t)
    }

    /// UI-only guide for tiny projected planets. The real radius, hit target
    /// position and ephemerides are unchanged.
    static func planetGuideOpacity(category:String,id:String,radius:Double)->Double {
        guard radius.isFinite,radius>=0, id != "sun",
              ["planet","exo","dwarf"].contains(category) else {return 0}
        let u=max(0,min(1,(radius-2.5)/4.5))
        return 1-u*u*(3-2*u)
    }
}

/// Display-space allocation for enlarged far-away bodies, never orbital or
/// physical geometry. The center and depth of every model remain unchanged.
/// On conjunctions, lower priority artificial disks yield to visible ones;
/// a true projected disk is never shrunk, even during a real transit.
enum MapModelLayout {
    struct Candidate {
        let id:String
        let point:SIMD2<Double>
        let physicalRadius:Double
        let proposedRadius:Double
        let extentScale:Double
        let rank:Int
    }

    static func radii(_ candidates:[Candidate])->[String:Double] {
        let bodies=candidates.filter {
            $0.point.x.isFinite && $0.point.y.isFinite &&
            $0.physicalRadius.isFinite && $0.physicalRadius>=0 &&
            $0.proposedRadius.isFinite && $0.proposedRadius>=0 &&
            $0.extentScale.isFinite && $0.extentScale>=1
        }.sorted {
            if $0.rank != $1.rank {return $0.rank<$1.rank}
            if $0.proposedRadius != $1.proposedRadius {return $0.proposedRadius>$1.proposedRadius}
            return $0.id<$1.id
        }
        var placed:[(Candidate,Double)]=[]
        var result:[String:Double]=[:]
        for body in bodies {
            var limit=body.proposedRadius
            // A resolved physical body retains its silhouette even when it has
            // lower UI priority. This also keeps close planetary systems intact.
            for other in bodies where other.id != body.id && other.physicalRadius>=2 {
                let distance=hypot(body.point.x-other.point.x,body.point.y-other.point.y)
                limit=min(limit,(distance-other.physicalRadius*other.extentScale-1)/body.extentScale)
            }
            for (other,radius) in placed {
                let distance=hypot(body.point.x-other.point.x,body.point.y-other.point.y)
                limit=min(limit,(distance-radius*other.extentScale-1)/body.extentScale)
            }
            // A tiny body may genuinely coincide with an artificial icon:
            // defer its enlarged miniature rather than piling up opaque discs.
            let radius=max(body.physicalRadius,limit)
            // Sub-point textured miniatures are still valid at Retina scale.
            // Do not discard the compact planets simply for being small.
            let visible=radius>=0.35 || body.physicalRadius>=0.35 ? radius:0
            result[body.id]=visible
            if visible>0 {placed.append((body,visible))}
        }
        return result
    }
}
