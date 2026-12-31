import Foundation

/// Perspective fit of an imported prize's visual AABB at its intended viewing
/// angle. All distances are in the same model-space coordinates as the bounds.
struct HolidayPrizeCameraFit {
    struct Pose {
        let center:SIMD3<Double>
        let direction:SIMD3<Double>
        let right:SIMD3<Double>
        let up:SIMD3<Double>
        let distance:Double
        let fill:Double
    }

    static let verticalFieldOfView=36.0
    static func dot(_ a:SIMD3<Double>,_ b:SIMD3<Double>)->Double {
        a.x*b.x+a.y*b.y+a.z*b.z
    }
    private static func cross(_ a:SIMD3<Double>,_ b:SIMD3<Double>)->SIMD3<Double> {
        SIMD3(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)
    }
    private static func unit(_ v:SIMD3<Double>)->SIMD3<Double> {
        v/sqrt(dot(v,v))
    }
    private static func style(_ prize:HolidayImportedPrize?)->(SIMD3<Double>,Double) {
        switch prize {
        case .keyboard: return (SIMD3(0.035,0.94,0.35),0.96)
        case .baseball: return (SIMD3(0.16,0.12,1),0.95)
        case .monitor: return (SIMD3(0.075,0.10,1),0.86)
        case .headphones: return (SIMD3(0.12,0.85,0.52),0.94)
        case .mouse: return (SIMD3(0.18,0.79,0.60),0.94)
        case .paddle: return (SIMD3(0.08,0.91,0.42),0.94)
        case .cassette: return (SIMD3(1,0.13,0.10),0.94)
        case .clutch: return (SIMD3(1,0.08,0.12),0.93)
        case .tower: return (SIMD3(0.78,0.22,1),0.90)
        case .bicycle: return (SIMD3(0.10,0.18,1),0.94)
        case .puzzleCube: return (SIMD3(0.48,0.36,1),0.91)
        case nil: return (SIMD3(0.32,0.24,1),0.92)
        }
    }
    static func pose(minimum:SIMD3<Double>,maximum:SIMD3<Double>,aspect:Double,
                     prize:HolidayImportedPrize?)->Pose? {
        let half=(maximum-minimum)/2
        let center=(minimum+maximum)/2
        guard aspect.isFinite,aspect>0,half.x.isFinite,half.y.isFinite,half.z.isFinite,
              center.x.isFinite,center.y.isFinite,center.z.isFinite,
              min(half.x,min(half.y,half.z))>=0,max(half.x,max(half.y,half.z))>0 else { return nil }
        let (angle,fill)=style(prize)
        let direction=unit(angle)
        let right=unit(cross(SIMD3(0,1,0),direction))
        let up=cross(direction,right)
        // SCNCamera is explicitly configured to use a vertical field of view.
        let tanY=tan(verticalFieldOfView * Double.pi/360)
        let tanX=tanY*aspect
        var distance=0.0
        if prize == .baseball && min(half.x,min(half.y,half.z)) >= max(half.x,max(half.y,half.z))*0.97 {
            // An enclosing box has imaginary corners outside the round ball;
            // a slightly padded spherical silhouette fits it much closer.
            let radius=max(half.x,max(half.y,half.z))*1.02
            distance=radius/sin(atan(min(tanX,tanY)*fill))
        } else {
            // In camera coordinates each corner projects to x/(d-z), y/(d-z).
            // Solve both frustum inequalities for d, using all eight corners.
            for x in [-half.x,half.x] { for y in [-half.y,half.y] { for z in [-half.z,half.z] {
                let c=SIMD3(x,y,z)
                let depth=dot(c,direction)
                distance=max(distance,depth+abs(dot(c,right))/(tanX*fill))
                distance=max(distance,depth+abs(dot(c,up))/(tanY*fill))
                distance=max(distance,depth+0.002)
            } } }
        }
        guard distance.isFinite,distance>0 else { return nil }
        return Pose(center:center,direction:direction,right:right,up:up,distance:distance,fill:fill)
    }
}
