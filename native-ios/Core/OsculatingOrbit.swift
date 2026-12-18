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
    private func osculatingState(for id: String) -> (r:Vector,v:Vector,gm:Double,origin:Vector)? {
        if let s=subsystems.first(where:{$0.members.contains(where:{$0.id==id})}),
           let j=s.members.firstIndex(where:{$0.id==id}),let host=positions[s.host] {
            let k=j+1
            return (s.engine.positions[k]-s.engine.positions[0],s.engine.velocities[k]-s.engine.velocities[0],
                    s.engine.gm[0]+s.engine.gm[k],host)
        }
        if let k=solarIDs.firstIndex(of:id),k>0,let p=positions[id] {
            let correction=subsystems.first(where:{$0.host==id && $0.solarHost})?.engine.velocities.first ?? .zero
            return (p,solar.velocities[k]-solar.velocities[0]+correction,solar.gm[0]+solar.gm[k],.zero)
        }
        return nil
    }
    func orbit(for id: String) -> OsculatingOrbit? {
        guard let s=osculatingState(for:id) else{return nil}
        return OsculatingOrbit(position:s.r,velocity:s.v,gm:s.gm,origin:s.origin)
    }
    func mapOrbit(for id: String) -> OrbitMapPath? {
        // A mission track (and its transition belt) is not the simulated
        // two-body ellipse. Do not give a Horizons marker a mismatched guide.
        if let track=craft?.tracks[id] {
            let end=track.first+track.step*Double(track.states.count-1)
            if day>track.first-7 && day<end+7 {return nil}
        }
        guard let s=osculatingState(for:id),let displayed=positions[id],
              let ellipse=OsculatingOrbit(position:s.r,velocity:s.v,gm:s.gm,origin:s.origin)
        else{return nil}
        return OrbitMapPath(ellipse:ellipse,relativePosition:s.r,displayedPosition:displayed)
    }
}
