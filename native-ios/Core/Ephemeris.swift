import Foundation

// Same leap-second table and TDB approximation as src/js/10-time-scales.js.
enum AstronomicalTime {
    private static let j2000UTC = 946728000.0
    private static let leapSeconds: [(Int,Int,Int)] = [
        (1972,1,10),(1972,7,11),(1973,1,12),(1974,1,13),(1975,1,14),(1976,1,15),
        (1977,1,16),(1978,1,17),(1979,1,18),(1980,1,19),(1981,7,20),(1982,7,21),
        (1983,7,22),(1985,7,23),(1988,1,24),(1990,1,25),(1991,1,26),(1992,7,27),
        (1993,7,28),(1994,7,29),(1996,1,30),(1997,7,31),(1999,1,32),(2006,1,33),
        (2009,1,34),(2012,7,35),(2015,7,36),(2017,1,37)
    ]
    private static let transitions: [(epoch: Date, offset: Int)] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return leapSeconds.compactMap { year,month,seconds in
            calendar.date(from: DateComponents(year:year,month:month,day:1)).map { ($0,seconds) }
        }
    }()

    static func tdbDays(_ date: Date) -> Double {
        let tai = transitions.last(where: { $0.epoch <= date })?.offset ?? 10
        let tt = (date.timeIntervalSince1970-j2000UTC+Double(tai)+32.184)/86400
        let t = tt/36525
        let b = 0.001657*sin(628.3076*t+6.2401)+0.000022*sin(575.3385*t+4.2970)
              + 0.000014*sin(1256.6152*t+6.1969)+0.000005*sin(606.9777*t+4.0212)
              + 0.000005*sin(52.9691*t+0.4444)+0.000002*sin(21.3299*t+5.5431)
              + 0.00001*t*sin(628.3076*t+4.2490)
        return tt+b/86400
    }
}

struct Ephemeris: Decodable {
    let schema: Int
    let frame: String
    let center: Int
    let time: String
    let units: String
    let source: String
    let epochs: [Double]
    let bodies: [String:[[Double]]]
    static let ids = ["sun","mercury","venus","earth","mars","jupiter","saturn","uranus","neptune","pluto"]

    static func load(_ url: URL) throws -> Ephemeris {
        let result = try JSONDecoder().decode(Ephemeris.self, from: Data(contentsOf:url))
        guard result.schema == 2, result.frame == "ECLIPJ2000", result.center == 10,
              result.time == "TDB", result.units == "AU-D",
              !result.epochs.isEmpty, result.epochs.allSatisfy({$0.isFinite}),
              zip(result.epochs,result.epochs.dropFirst()).allSatisfy({$0.0 < $0.1}) else {
            throw PhysicsError.invalidState
        }
        for id in ids.dropFirst() {
            guard let states = result.bodies[id], states.count == result.epochs.count,
                  states.allSatisfy({$0.count == 6 && $0.allSatisfy({$0.isFinite})}) else {
                throw PhysicsError.invalidState
            }
        }
        return result
    }

    func initialSystem(near target: Double, relativistic: Bool = true) throws -> NBody {
        guard let index = epochs.indices.min(by: {abs(epochs[$0]-target)<abs(epochs[$1]-target)}),
              abs(epochs[index]-target) <= 200 else { throw PhysicsError.outsideEphemeris }
        var n = NBody()
        n.add(gm:Gravity.sun,position:.zero,velocity:.zero)
        for id in Self.ids.dropFirst() {
            guard let s = bodies[id]?[index], s.count == 6, let gm = Gravity.gm(id) else {
                throw PhysicsError.invalidState
            }
            n.add(gm:gm,position:Vector(s[0],s[1],s[2]),velocity:Vector(s[3],s[4],s[5]))
        }
        n.barycentre()
        n.time = epochs[index]
        n.relativistic = relativistic
        n.adaptive = true
        n.tolerance = 1e-10
        return n
    }
    func system(at target:Double,relativistic:Bool=true)throws->NBody {
        var n=try initialSystem(near:target,relativistic:relativistic)
        try n.advance(to:target)
        return n
    }
}
