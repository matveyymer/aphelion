import Foundation

/// The instantaneous two-body guide from the integrated body's position and
/// velocity. This is a local osculating ellipse, not a future N-body trajectory.
struct OrbitMapPath {
    let anchor: Vector
    private let radial,tangent: Vector

    init?(ellipse: OsculatingOrbit,relativePosition r: Vector,displayedPosition displayed: Vector) {
        let b=ellipse.a*sqrt(1-ellipse.e*ellipse.e)
        guard ellipse.a.isFinite,ellipse.a>0,b.isFinite,b>0 else{return nil}
        let cosine=dot(r,ellipse.p)/ellipse.a+ellipse.e
        let sine=dot(r,ellipse.q)/b
        guard cosine.isFinite,sine.isFinite else{return nil}
        let angle=atan2(sine,cosine)
        let major=ellipse.p*ellipse.a,minor=ellipse.q*b
        let c=cos(angle),s=sin(angle)
        let u=major*c+minor*s
        let v=minor*c-major*s
        // Accept only the same state as the marker, allowing roundoff when
        // subtracting absolute stellar coordinates. Never anchor a foreign conic.
        let coordinateScale=max(norm(displayed),norm(ellipse.origin))
        let residual=norm((displayed-ellipse.origin)-r)
        let tolerance=16*coordinateScale.ulp+1e-12*max(1,norm(r))
        guard coordinateScale.isFinite,residual<=tolerance,
              norm(u-major*ellipse.e-r)<=1e-8*max(norm(r),ellipse.a) else{return nil}
        anchor=displayed
        radial=u;tangent=v
    }

    func offset(at delta: Double) -> Vector {
        // cos(delta)-1 in a form that remains accurate right around the body.
        let half=sin(delta/2)
        return radial*(-2*half*half)+tangent*sin(delta)
    }

    struct Segment {
        let a,b: SIMD2<Double>
        let errorBound: Double
    }

    func segments(origin: Vector,center: SIMD2<Double>,size: SIMD2<Double>,
                  zoom: Double,side: Bool,tolerance: Double=0.15) -> [Segment] {
        segments(in:MapProjection(origin:origin,size:size,center:center,scale:zoom,side:side),tolerance:tolerance)
    }

    func segments(in projection: MapProjection,tolerance: Double=0.15) -> [Segment] {
        let size=projection.size
        guard projection.scale.isFinite,projection.scale>0,size.x>0,size.y>0,
              tolerance.isFinite,tolerance>0 else{return []}
        if projection.isPerspective {return perspectiveSegments(in:projection,tolerance:tolerance)}
        let start=projection.point(anchor)
        let u=projection.offset(radial),v=projection.offset(tangent)
        let ux=hypot(u.x,v.x),uy=hypot(u.y,v.y)
        let curvature=hypot(ux,uy)
        // Entire projected ellipse bounds; most irrelevant Solar System paths
        // cannot intersect a chart centered on a distant star.
        let mid=start-u
        let pad=2.0
        guard start.x.isFinite,start.y.isFinite,curvature.isFinite,
              mid.x+ux >= -pad,mid.y+uy >= -pad,
              mid.x-ux <= size.x+pad,mid.y-uy <= size.y+pad else{return []}
        func point(_ t: Double) -> SIMD2<Double> {
            let h=sin(t/2)
            return start+u*(-2*h*h)+v*sin(t)
        }
        var result:[Segment]=[]
        func visit(_ t0:Double,_ t1:Double,_ a:SIMD2<Double>,_ b:SIMD2<Double>,_ depth:Int) {
            // Linear interpolation error <= max(|f''|) * interval² / 8.
            // Use it both to conservatively reject off-screen arcs and to
            // bound the screen-space gap between a segment and the conic.
            let d=t1-t0,factor=d*d/8
            let ex=ux*factor,ey=uy*factor
            guard max(a.x,b.x)+ex >= -pad,max(a.y,b.y)+ey >= -pad,
                  min(a.x,b.x)-ex <= size.x+pad,min(a.y,b.y)-ey <= size.y+pad else{return}
            let error=curvature*factor
            if error<=tolerance || depth==28 {
                result.append(Segment(a:a,b:b,errorBound:error));return
            }
            let t=(t0+t1)/2,p=point(t)
            visit(t0,t,a,p,depth+1)
            visit(t,t1,p,b,depth+1)
        }
        // Explicitly preserve the current anomaly as a vertex at any scale.
        visit(-Double.pi,0,point(-Double.pi),start,0)
        visit(0,Double.pi,start,point(Double.pi),0)
        return result
    }

    private func perspectiveSegments(in p:MapProjection,tolerance:Double)->[Segment] {
        // The rotated pair (radial,tangent) spans the whole ellipse.
        let bound=hypot(norm(radial),norm(tangent))
        guard bound.isFinite,p.includesSphere(center:anchor-radial,radius:bound) else{return []}
        var output:[Segment]=[]
        let pixelTolerance=max(0.35,tolerance)
        func visit(_ a:Double,_ b:Double,_ start:Vector,_ end:Vector,_ level:Int) {
            let m=(a+b)/2,mid=anchor+offset(at:m)
            // Conservative local bound: speed is no greater than bound AU/radian.
            guard p.includesSphere(center:mid,radius:bound*(b-a)/2) else{return}
            let x=p.point(start),y=p.point(end),z=p.point(mid)
            let delta=y-x
            let length=max(1e-12,delta.x*delta.x+delta.y*delta.y)
            let dz=z-x
            let t=max(0,min(1,(dz.x*delta.x+dz.y*delta.y)/length))
            let error=hypot(dz.x-t*delta.x,dz.y-t*delta.y)
            if level<7 && (!error.isFinite || error>pixelTolerance) {
                visit(a,m,start,mid,level+1)
                visit(m,b,mid,end,level+1)
            } else if let (u,v)=p.projectSegment(start,end) {
                output.append(Segment(a:u,b:v,errorBound:error.isFinite ? error:pixelTolerance))
            }
        }
        let count=32
        for i in 0..<count {
            let a=(Double(i)-16)*Double.pi/16
            let b=(Double(i+1)-16)*Double.pi/16
            visit(a,b,anchor+offset(at:a),anchor+offset(at:b),0)
        }
        return output
    }
}
