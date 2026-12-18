import Foundation

struct SpacecraftEphemeris: Decodable {
    struct Track: Decodable {
        let id: Int
        let first: Double
        let step: Double
        let states: [[Double]]
        func blendBoundary(at day:Double,fallback:Vector)->Vector {
            guard step>0,states.count>=2,day.isFinite else{return fallback}
            let last=first+step*Double(states.count-1)
            guard day<first || day>last else{return position(at:day) ?? fallback}
            let before=day<first,elapsed=day-(before ? first:last)
            let u=min(1,abs(elapsed)/7)
            guard u<1,let row=before ? states.first:states.last,row.count==6 else{return fallback}
            let p=Vector(row[0],row[1],row[2])+elapsed*Vector(row[3],row[4],row[5])
            let w=u*u*(3-2*u)
            return (1-w)*p+w*fallback
        }
        var dayRange: ClosedRange<Double>? {
            guard step>0,states.count>=2,first.isFinite,step.isFinite else{return nil}
            let end=first+step*Double(states.count-1)
            return end.isFinite ? first...end : nil
        }

        func position(at day: Double) -> Vector? { state(at:day)?.position }

        func state(at day: Double) -> MapMotionState? {
            guard step > 0, states.count >= 2, day.isFinite else { return nil }
            let t = (day-first)/step
            guard t >= 0, t <= Double(states.count-1) else { return nil }
            let i = min(states.count-2,Int(floor(t))), u = t-Double(i)
            let u2 = u*u, u3 = u2*u
            let a = states[i], b = states[i+1]
            guard a.count == 6,b.count == 6 else { return nil }
            var p=Vector.zero,v=Vector.zero
            for k in 0..<3 {
                let left = (2*u3-3*u2+1)*a[k] + (u3-2*u2+u)*step*a[k+3]
                let right = (-2*u3+3*u2)*b[k] + (u3-u2)*step*b[k+3]
                p[k] = left+right
                v[k] = ((6*u-6*u2)/step)*(b[k]-a[k]) + (3*u2-4*u+1)*a[k+3] + (3*u2-2*u)*b[k+3]
            }
            return MapMotionState(position:p,velocity:v)
        }
    }
    let schema: Int
    let source: String
    let frame: String
    let center: Int
    let time: String
    let units: String
    let tracks: [String:Track]
    static func load(_ url: URL) throws -> Self {
        let e = try JSONDecoder().decode(Self.self,from:Data(contentsOf:url))
        guard e.schema == 1,e.source == "JPL Horizons",e.frame == "ECLIPJ2000",e.center == 10,e.time == "TDB",e.units == "AU-D" else { throw PhysicsError.invalidState }
        return e
    }
}

// Binary DE440s Moon–Earth Chebyshev segment used by v205.
struct LunarEphemeris {
    let data: Data
    let first: Double
    let interval: Double
    let count: Int
    let records: Int
    init(url: URL) throws {
        let d = try Data(contentsOf:url)
        guard d.count > 20 else { throw PhysicsError.invalidState }
        func double(_ offset: Int) -> Double {
            Double(bitPattern:UInt64(littleEndian:d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset:offset,as:UInt64.self) }))
        }
        let first = double(0), interval = double(8)
        let count = Int(UInt32(littleEndian:d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset:16,as:UInt32.self) }))
        guard first.isFinite,interval == 345600,count == 13,(d.count-20) % (24*count) == 0 else { throw PhysicsError.invalidState }
        self.data = d; self.first = first; self.interval = interval; self.count = count
        records = (d.count-20)/(24*count)
    }
    func state(at day: Double) -> (Vector,Vector)? {
        let t = (day*86400-first)/interval
        guard t.isFinite,t >= 0,t < Double(records) else { return nil }
        let index = Int(floor(t)), x = 2*(t-Double(index))-1
        var p = Vector.zero,v = Vector.zero
        func double(_ offset: Int) -> Double {
            Double(bitPattern:UInt64(littleEndian:data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset:offset,as:UInt64.self) }))
        }
        for axis in 0..<3 {
            let base = 20+(index*3+axis)*count*8
            var previous = 1.0,current = x,dp = 0.0,dc = 1.0
            var value = double(base)+double(base+8)*x, velocity = double(base+8)
            for k in 2..<count {
                let next = 2*x*current-previous, dn = 2*current+2*x*dc-dp, c = double(base+k*8)
                value += c*next; velocity += c*dn
                previous = current; current = next; dp = dc; dc = dn
            }
            p[axis] = value/149597870.7
            v[axis] = velocity*172800/(interval*149597870.7)
        }
        return (SkyCoordinates.ecliptic(p),SkyCoordinates.ecliptic(v))
    }
}

enum SkyCoordinates {
    static let obliquity = 84381.448/3600*Double.pi/180
    static func ecliptic(_ p: Vector) -> Vector {
        let c = cos(obliquity), s = sin(obliquity)
        return Vector(p.x,p.y*c+p.z*s,-p.y*s+p.z*c)
    }
    static func equatorial(_ p: Vector) -> Vector {
        let c = cos(obliquity), s = sin(obliquity)
        return Vector(p.x,p.y*c-p.z*s,p.y*s+p.z*c)
    }
}
