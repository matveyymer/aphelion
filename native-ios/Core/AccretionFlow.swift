import Foundation

/// Restricted circular three-body illustration in the binary's co-rotating plane.
enum V3101AccretionFlow {
    static let mu=V3101Binary.donorMass/(V3101Binary.primaryMass+V3101Binary.donorMass)
    static let primary=Vector(-mu,0,0)
    static let donor=Vector(1-mu,0,0)
    static let separationKm=V3101Binary.orbitalSeparation*149597870.7
    static let primaryRadius=V3101Binary.whiteDwarfRadiusKm/separationKm
    static let donorRadius=V3101Binary.donorRadiusKm/separationKm
    static let diskRadius=V3101Binary.diskRadiusKm/separationKm

    private static func force(_ p:Vector)->Vector {
        let left=p-primary,right=p-donor
        let a=max(1e-10,norm(left)),b=max(1e-10,norm(right))
        return Vector(p.x,p.y,0)-(1-mu)*left/(a*a*a)-mu*right/(b*b*b)
    }

    static let l1:Double = {
        var low=primary.x+primaryRadius, high=donor.x-0.001
        // Bracket between the point masses; don't use the spherical donor's
        // projected photosphere as the true Roche lobe.
        for _ in 0..<60 {
            let x=(low+high)/2
            if force(Vector(x,0,0)).x>0 {high=x} else {low=x}
        }
        return (low+high)/2
    }()

    static let stream:[Vector] = {
        var position=Vector(l1-0.004,0,0),velocity=Vector(-0.028,0,0)
        let h=0.0025
        func acceleration(_ p:Vector,_ v:Vector)->Vector {
            force(p)+Vector(2*v.y,-2*v.x,0)
        }
        var path=[position]
        for _ in 0..<1200 {
            let a=acceleration(position,velocity)
            let middle=position+velocity*(h/2)
            let midVelocity=velocity+a*(h/2)
            let next=position+midVelocity*h
            velocity+=acceleration(middle,midVelocity)*h
            if norm(next-primary)<=diskRadius {
                let r0=norm(position-primary),r1=norm(next-primary)
                let fraction=(r0-diskRadius)/(r0-r1)
                path.append(position+(next-position)*fraction)
                break
            }
            position=next
            path.append(position)
        }
        // Resample in flight time for a fixed-size Metal uniform block.
        return (0..<64).map { i in
            let v=Double(i)*Double(path.count-1)/63
            let a=Int(v),b=min(a+1,path.count-1)
            return path[a]+(path[b]-path[a])*(v-Double(a))
        }
    }()

    static var impactAzimuth:Double {
        let impact=(stream.last ?? primary)-primary
        return atan2(impact.y,impact.x)
    }

    static func camera(yaw:Double,inclination:Double)->EventViewingBasis {
        let i=max(0.12,min(1.37,inclination))
        let right=Vector(-sin(yaw),cos(yaw),0)
        let viewer=Vector(sin(i)*cos(yaw),sin(i)*sin(yaw),cos(i))
        return .init(right:right,up:cross(viewer,right),towardViewer:viewer)
    }
}
