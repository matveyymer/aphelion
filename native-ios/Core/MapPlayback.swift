import Foundation

struct MapMotionState {
    let position, velocity: Vector

    /// Cubic Hermite with physical positions and velocities in AU and AU/day.
    /// In this form the small displacement is evaluated before adding the
    /// large stellar position, so a nearby orbit stays precise far from Sun.
    func interpolated(to end: Self, fraction u: Double, days h: Double) -> Self {
        guard u > 0 else { return self }
        guard u < 1 else { return end }
        let u2 = u*u, u3 = u2*u
        let delta = end.position-position
        let positionWeights=(3*u2-2*u3)*delta
        let velocityWeights=(u3-2*u2+u)*velocity+(u3-u2)*end.velocity
        let displacement=positionWeights+h*velocityWeights
        // A small true velocity can be lost when differencing nearly equal
        // absolute star coordinates over less than a minute.
        let slope:Vector
        if h<0.001 {
            slope=velocity+u*(end.velocity-velocity)
        } else {
            let secant=((6*u-6*u2)/h)*delta
            slope=secant+(3*u2-4*u+1)*velocity+(3*u2-2*u)*end.velocity
        }
        return Self(position: position+displacement, velocity: slope)
    }
}

struct MapMotionSample {
    let day: Double
    let bodies: [String:MapMotionState]
    var positions: [String:Vector] { bodies.mapValues(\.position) }
}

struct MapOrbitReference {
    let host: String
    let gm: Double
    let missionInterval: ClosedRange<Double>?

    func path(for id: String, in sample: MapMotionSample) -> OrbitMapPath? {
        if let missionInterval, missionInterval.contains(sample.day) { return nil }
        guard let body=sample.bodies[id],let parent=sample.bodies[host] else{return nil}
        let relative=body.position-parent.position
        guard let orbit=OsculatingOrbit(position:relative,velocity:body.velocity-parent.velocity,gm:gm,origin:parent.position)
        else{return nil}
        return OrbitMapPath(ellipse:orbit,relativePosition:relative,displayedPosition:body.position)
    }
}

/// Playback can only cross confirmed N-body samples. If computation stalls,
/// pause on the last valid sample instead of skipping ahead to catch up.
struct MapPlayback {
    static let wallInterval = 0.10
    private(set) var samples: [MapMotionSample]
    private(set) var rate: Double = 0 // simulated days per wall second
    private var anchorWall, anchorDay: Double

    init(initial: MapMotionSample, wall: Double) {
        samples = [initial]
        anchorDay = initial.day
        anchorWall = wall
    }

    func day(at wall: Double) -> Double {
        min(samples.last!.day, anchorDay + max(0,wall-anchorWall)*rate)
    }

    mutating func setRate(_ value: Double, wall: Double) {
        guard value.isFinite,value>=0,value != rate else{return}
        anchorDay = day(at: wall)
        anchorWall = wall
        rate = value
    }

    mutating func append(_ next: [MapMotionSample], wall: Double) {
        let presented = day(at: wall)
        for frame in next where frame.day > samples.last!.day { samples.append(frame) }
        if let index = samples.lastIndex(where: { $0.day <= presented }), index > 0 {
            samples.removeFirst(index)
        }
        // Rebase against the old horizon. Time spent waiting for a slow batch
        // must not be added on the next rendered frame.
        anchorDay = presented
        anchorWall = wall
    }

    func sample(at wall: Double) -> MapMotionSample {
        let time = day(at: wall)
        guard let upper=samples.firstIndex(where:{$0.day>time}),upper>0 else{return samples.last!}
        let a=samples[upper-1], b=samples[upper]
        if time==a.day{return a}
        let h=b.day-a.day,u=(time-a.day)/h
        let bodies=a.bodies.reduce(into:[String:MapMotionState](minimumCapacity:a.bodies.count)) { out,pair in
            let (id,left)=pair
            out[id] = b.bodies[id].map { left.interpolated(to:$0,fraction:u,days:h) } ?? left
        }
        return MapMotionSample(day:time,bodies:bodies)
    }

    func pendingDays(at wall: Double) -> Double { samples.last!.day-day(at:wall) }

    /// Limit motion in a close follow view to about 1/8 of a revolution per
    /// frame; at a faster rate a short-period craft can orbit multiple times
    /// between frames and appear to move backwards. The UI shows actual rate.
    static func followRateLimit(period: Double?, fps: Int) -> Double {
        guard let period,period.isFinite,period != 0 else{return .infinity}
        return abs(period)*Double(max(1,fps))/8
    }

    func targets(at wall: Double, from engineDay: Double, period: Double?) -> [Double] {
        guard rate>0, pendingDays(at:wall)<rate*0.22 else{return []}
        let distance=day(at:wall)+rate*0.34-engineDay
        let phaseStep:Double=period.flatMap{ $0.isFinite && $0 != 0 ? abs($0)/12 : nil } ?? .infinity
        let step=min(0.075, rate/24, phaseStep)
        guard distance>0,step>1e-9 else{return []}
        let requested=max(1,Int(ceil(min(14,distance/step))))
        let span=min(distance,step*Double(requested))
        return (1...requested).map { engineDay+span*Double($0)/Double(requested) }
    }
}
