import Foundation

/// V3101 Cyg, fitted values from Pala et al., Nature Astronomy (2026).
/// A circular visualization: unknown ascending node and starting phase are illustrative.
enum V3101Binary {
    static let primary = "v3101cyg"
    static let donor = "v3101cyg-b"
    static let primaryMass = 0.47
    static let donorMass = 0.041
    static let period = 77.07/1440
    static let orbitalSeparation = pow(Gravity.sun*(primaryMass+donorMass)*pow(period/(2*Double.pi),2),1.0/3.0)
    static let inclination = 38.0*Double.pi/180
    static let diskRadiusKm = 0.24*695700
    static let whiteDwarfRadiusKm = 0.0152*695700
    static let donorRadiusKm = 0.095*695700

    static func components(anchor:Vector,day:Double) -> (MapMotionState,MapMotionState) {
        let sight=anchor/norm(anchor)
        let east0=cross(Vector(0,0,1),sight)
        let east=east0/norm(east0)
        let north=cross(sight,east)
        let second=cos(inclination)*north+sin(inclination)*sight
        let orbitalAngle=2*Double.pi*day.truncatingRemainder(dividingBy:period)/period
        let r=orbitalSeparation*(cos(orbitalAngle)*east+sin(orbitalAngle)*second)
        let v=(2*Double.pi/period)*orbitalSeparation*(-sin(orbitalAngle)*east+cos(orbitalAngle)*second)
        let ratio=donorMass/(primaryMass+donorMass)
        return (.init(position:anchor-ratio*r,velocity:-ratio*v),
                .init(position:anchor+(1-ratio)*r,velocity:(1-ratio)*v))
    }
}
