import Foundation

/// A destination for the map, not an observing prediction for a place on Earth.
struct AstronomicalEvent: Identifiable, Sendable {
    enum Kind: Sendable { case solarEclipse, lunarEclipse, ioShadow }
    let date:Date
    let kind:Kind
    let title:String

    var id:String { "\(targetID):\(date.timeIntervalSince1970)" }
    var targetID:String {
        switch kind {
        case .solarEclipse:return "earth"
        case .lunarEclipse:return "moon"
        case .ioShadow:return "jupiter"
        }
    }

    init(date:Date,kind:Kind,title:String) {
        self.date=date;self.kind=kind;self.title=title
    }
    init(_ eclipse:EclipseEvent) {
        self.init(date:eclipse.date,kind:eclipse.solar ? .solarEclipse:.lunarEclipse,title:eclipse.title)
    }
}

/// A fixed, space-based viewing direction for the event. Look across the
/// illuminated face rather than down the light ray (where the caster itself
/// would obscure the shadow). Ordinary map controls restore top/side view.
struct EventViewingBasis {
    let right,up,towardViewer:Vector

    init(right:Vector,up:Vector,towardViewer:Vector) {
        self.right=right;self.up=up;self.towardViewer=towardViewer
    }

    init?(towardLight light:Vector) {
        guard let l=RotationModel.unit(light) else {return nil}
        let reference=abs(l.z)<0.92 ? Vector(0,0,1):Vector(0,1,0)
        guard let tangent=RotationModel.unit(cross(reference,l)),
              let viewer=RotationModel.unit(l+0.55*tangent),
              let right=RotationModel.unit(cross(reference,viewer)) else{return nil}
        self.right=right;up=cross(viewer,right);towardViewer=viewer
    }

    func project(_ v:Vector)->Vector {
        Vector(dot(v,right),dot(v,up),dot(v,towardViewer))
    }
}

enum IoShadowCalendar {
    /// Distance to the central shadow ray, not to the Io--Sun infinite line:
    /// Jupiter must be on Io's anti-solar side for a transit.
    static func impact(io:Vector,sun:Vector)->Double? {
        guard let ray=RotationModel.unit(io-sun),dot(ray,-io)>0 else{return nil}
        let distance=norm(cross(io,ray))
        return distance.isFinite ? distance:nil
    }

    /// Find center passages, then rapidly refine each bracketed minimum.
    /// Coarse steps resolve Io's 1.77 day orbit; refinement is for stable
    /// framing, not a claim of precise observed UTC times.
    static func midpoints(from start:Double,days:Double,radius:Double,limit:Int,
                          distance:(Double)->Double?)->[Double] {
        guard start.isFinite,days.isFinite,days>=1,days<=32,radius.isFinite,radius>0,limit>0 else{return []}
        let step=1.0/96.0
        func value(_ day:Double)->Double { distance(day) ?? .infinity }
        var result:[Double]=[]
        var left=value(start),middle=value(start+step)
        let count=Int(days/step)
        for i in 1..<count {
            let center=start+Double(i)*step
            let next=value(center+step)
            if middle.isFinite,middle<=left,middle<next {
                var a=center-step,b=center+step
                for _ in 0..<23 {
                    let x=a+(b-a)/3,y=b-(b-a)/3
                    if value(x)>value(y) {a=x} else {b=y}
                }
                let best=(a+b)/2
                if value(best)<radius,result.last.map({best-$0>0.5}) ?? true {
                    result.append(best)
                    if result.count>=limit {break}
                }
            }
            left=middle;middle=next
        }
        return result
    }

    static func upcoming(from date:Date,catalog:Catalog,ephemeris:Ephemeris?)->[AstronomicalEvent] {
        guard let io=catalog.byID["io"],
              let jupiter=catalog.byID["jupiter"],
              let radius=jupiter.radius,radius>0,
              let index=Ephemeris.ids.firstIndex(of:"jupiter") else{return []}
        let start=AstronomicalTime.tdbDays(date),days=18.0
        // Snapshot the slower Jupiter/Sun motion at each end, then use its
        // endpoint velocities while sampling Io's actual map-seed orbit.
        func motion(at day:Double)->MapMotionState? {
            let outer=ephemeris.flatMap{try? $0.system(at:day)} ?? (try? OrbitalElements.fallback(at:day))
            guard let outer,outer.positions.indices.contains(index) else{return nil}
            return MapMotionState(position:outer.positions[0]-outer.positions[index],
                                  velocity:outer.velocities[0]-outer.velocities[index])
        }
        guard !Task.isCancelled,let a=motion(at:start),!Task.isCancelled,
              let b=motion(at:start+days),!Task.isCancelled else{return []}
        // Require the central ray to reach Jupiter even at polar radius;
        // grazing penumbral-only passages are deliberately not listed.
        let polarRadius=radius*(1-(SurfaceGeometry.flattening["jupiter"] ?? 0))/149597870.7
        let times=midpoints(from:start,days:days,radius:polarRadius,limit:7) { day in
            guard let position=io.relativePosition(at:day) else{return nil}
            return impact(io:position,sun:a.interpolated(to:b,fraction:(day-start)/days,days:days).position)
        }
        return times.map { day in
            let guess=date.addingTimeInterval((day-start)*86400)
            let exact=guess.addingTimeInterval((day-AstronomicalTime.tdbDays(guess))*86400)
            return AstronomicalEvent(date:exact,kind:.ioShadow,title:"event.io.title")
        }
    }
}
