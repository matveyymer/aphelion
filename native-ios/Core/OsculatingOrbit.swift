import Foundation

struct OsculatingOrbit {
    let a,e: Double
    let origin,p,q: Vector
    init?(position r: Vector,velocity v: Vector,gm: Double,origin: Vector) {
        let radius=norm(r),h=cross(r,v),length=norm(h)
        guard radius>0,length>0,gm>0 else { return nil }
        let inverse=2/radius-dot(v,v)/gm
        guard inverse>0 else { return nil }
        let ev=cross(v,h)/gm-r/radius, ecc=norm(ev)
        guard ecc<1 else { return nil }
        a=1/inverse;e=ecc;self.origin=origin
        p=ecc>1e-10 ? ev/ecc : r/radius
        q=cross(h/length,p)
    }
    func point(_ anomaly: Double) -> Vector {
        origin+(a*(cos(anomaly)-e))*p+(a*sqrt(1-e*e)*sin(anomaly))*q
    }
    func points(count: Int=360) -> [Vector] {
        (0...count).map { point(Double($0)/Double(count)*2*Double.pi) }
    }
}
extension Universe {
    func orbit(for id: String) -> OsculatingOrbit? {
        if let s=subsystems.first(where:{$0.members.contains(where:{$0.id==id})}),
           let j=s.members.firstIndex(where:{$0.id==id}),let host=positions[s.host] {
            let k=j+1
            return OsculatingOrbit(position:s.engine.positions[k]-s.engine.positions[0],velocity:s.engine.velocities[k]-s.engine.velocities[0],gm:s.engine.gm[0]+s.engine.gm[k],origin:host)
        }
        if let k=solarIDs.firstIndex(of:id),k>0,let p=positions[id] {
            let correction=subsystems.first(where:{$0.host==id && $0.solarHost})?.engine.velocities.first ?? .zero
            return OsculatingOrbit(position:p,velocity:solar.velocities[k]-solar.velocities[0]+correction,gm:solar.gm[0]+solar.gm[k],origin:.zero)
        }
        return nil
    }
}

