import Foundation

enum MapCameraEase {
    /// Zero velocity and acceleration at both ends, no stops in the middle.
    static func value(_ progress:Double)->Double {
        let t=max(0,min(1,progress))
        return t*t*t*(10+t*(-15+6*t))
    }
}

/// Short moves preserve the surrounding view. Long flights deliberately
/// show the wider area before translating, then approach the target.
struct MapCameraFlight {
    struct Pose {
        let center:Vector
        let scale:Double
        let pan:SIMD2<Double>
    }

    enum Mode:Equatable { case nearby,distant }

    let start:Pose
    let goal,duration:Double
    let mode:Mode
    let retreatTime,travelTime,approachTime:Double
    private let fromLog,toLog,wideLog:Double

    init(start:Pose,target:Vector,goal:Double,viewport:SIMD2<Double> = SIMD2(390,760),side:Bool=false,cameraBasis:MapCameraBasis?=nil) {
        self.start=start;self.goal=goal
        let a=log(start.scale),b=log(goal)
        fromLog=a;toLog=b
        let delta=target-start.center
        let projected=cameraBasis?.project(delta) ?? (side ? Vector(delta.x,delta.z,-delta.y):delta)
        let worldOffset=SIMD2(projected.x,-projected.y)+start.pan/start.scale
        let horizontal=max(24,viewport.x/2-28)
        let vertical=max(24,viewport.y/2-52)
        let planarExtent=max(abs(worldOffset.x)*start.scale/horizontal,abs(worldOffset.y)*start.scale/vertical)
        let depthExtent=cameraBasis == nil ? 0 : abs(projected.z)*start.scale/(0.66*min(viewport.x,viewport.y))
        let screenExtent=max(planarExtent,depthExtent)
        if screenExtent<=1 {
            mode = .nearby
            wideLog=a
            retreatTime=0;travelTime=0;approachTime=0
            duration=min(1.74,max(0.72,0.78+0.16*abs(a-b)/log(10.0)+0.24*screenExtent))
        } else {
            mode = .distant
            let fit=start.scale*(0.72/screenExtent)
            let wide=min(a,b,log(fit))
            wideLog=wide
            let retreatOrders=(a-wide)/log(10.0)
            let approachOrders=(b-wide)/log(10.0)
            let out=retreatOrders>1e-5 ? min(1.85,0.46+0.25*retreatOrders):0
            let across=0.84
            let inward=approachOrders>1e-5 ? min(1.80,0.46+0.24*approachOrders):0
            retreatTime=out;travelTime=across;approachTime=inward
            duration=out+across+inward
        }
    }

    func pose(progress t:Double,target:Vector)->Pose {
        guard t>0 else{return start}
        if t>=1 {return Pose(center:target,scale:goal,pan:.zero)}
        let level,travel:Double
        if mode == .nearby {
            if toLog-fromLog>log(4.0) {
                // For a large close-up, glide onto the object before most of
                // the zoom. The two motions overlap slightly, without a snap.
                travel=MapCameraEase.value(t/0.60)
                level=fromLog+(toLog-fromLog)*MapCameraEase.value((t-0.36)/0.64)
            } else {
                travel=MapCameraEase.value(t)
                level=fromLog+(toLog-fromLog)*travel
            }
        } else {
            let elapsed=t*duration
            if elapsed<retreatTime {
                travel=0
                level=fromLog+(wideLog-fromLog)*MapCameraEase.value(elapsed/retreatTime)
            } else if elapsed<retreatTime+travelTime {
                travel=MapCameraEase.value((elapsed-retreatTime)/travelTime)
                level=wideLog
            } else {
                travel=1
                let ratio=approachTime>0 ? (elapsed-retreatTime-travelTime)/approachTime:1
                level=wideLog+(toLog-wideLog)*MapCameraEase.value(ratio)
            }
        }
        let scale=exp(level)
        // Work from the nearer endpoint. Subtracting a nebula's coordinates
        // from a moon's can otherwise cost several pixels during final zoom.
        let center=travel<0.5 ? start.center+(target-start.center)*travel
                              : target+(start.center-target)*(1-travel)
        return Pose(center:center,
                    scale:scale,pan:start.pan*(scale/start.scale*(1-travel)))
    }
}

struct MapPointZoom {
    let scale,targetScale:Double
    let pan,anchor:SIMD2<Double>

    func pose(progress:Double)->(scale:Double,pan:SIMD2<Double>) {
        if progress<=0 {return (scale,pan)}
        let next=progress>=1 ? targetScale : scale*exp(log(targetScale/scale)*MapCameraEase.value(progress))
        return (next,anchor-(anchor-pan)*(next/scale))
    }
}

enum CatalogStarNavigation {
    /// A common visual radius used only for unresolved CNS5 previews, never
    /// written to the catalogue or used as a measured physical parameter.
    static let illustrativeRadiusKm=696_340.0

    static func mapRadius(scale:Double,selected:Bool)->Double {
        selected ? illustrativeRadiusKm/149_597_870.7*scale : 0
    }

    /// Visible stellar dots are selectable even if their caption was culled.
    static func canTapStar(guideOpacity:Double, radius:Double, isCatalog:Bool)->Bool {
        guideOpacity>=0.025 || (!isCatalog && radius>=5)
    }
}

enum MapBodyPresentation {
    /// A rendering convention for bodies whose radius is unknown. Kept out
    /// of the evidence, orbital model and eclipse calculations.
    static func displayRadiusKm(for body:Catalog.Body)->Double? {
        if let radius=body.radius,radius.isFinite,radius>0 {return radius}
        return body.category=="exo" ? 6_371:nil
    }

    static func approachScale(radiusKm:Double)->Double {
        72*149_597_870.7/radiusKm
    }

    /// The same map scale controls depiction whether or not the object is selected.
    static func dotOpacity(projectedRadius:Double)->Double {
        let t=max(0,min(1,(projectedRadius-1.15)/2.65))
        return 1-t*t*(3-2*t)
    }

    /// Display only, leaving the terminator and the underlying shadow solution intact.
    static func nightFloor(isComet:Bool,isIo:Bool)->Float {
        isIo ? 0.065 : isComet ? 0.24 : 0.105
    }
}

enum MapLabelPlacement {
    /// A caption may move above a disk if the bottom is clipped. If neither
    /// side has room, the navigation title already names the selected object.
    static func verticalCenter(bodyY:Double,radius:Double,viewportHeight:Double,priority:Bool = false)->Double? {
        guard bodyY.isFinite,radius.isFinite,viewportHeight.isFinite,radius>=0 else{return nil}
        let gap=max(4,radius)+13
        let below=bodyY+gap,above=bodyY-gap
        let margin=10.0
        if below>=margin && below<=viewportHeight-margin {return below}
        if above>=margin && above<=viewportHeight-margin {return above}
        // Keep the selected star named when its photosphere fills the viewport.
        if priority,bodyY>=0,bodyY<=viewportHeight,viewportHeight>=128 {return viewportHeight-112}
        return nil
    }
}
