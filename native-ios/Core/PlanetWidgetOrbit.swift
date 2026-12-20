import Foundation

enum WidgetPlanet: String, CaseIterable, Sendable {
    case mercury, venus, earth, mars, jupiter, saturn, uranus, neptune

    var elements: OrbitalElements { OrbitalElements.planets.first { $0.id == rawValue }! }
    var nameKey: String { "planet." + rawValue }
    var route: SystemSurfaceRoute { SystemSurfaceRoute(rawValue: rawValue) ?? .map }
}

struct PlanetOrbitSnapshot {
    let distanceAU: Double
    let dailyDegrees: Double
    let position: SIMD2<Double>
    let orbit: [SIMD2<Double>]
    let fromDE440: Bool
}

enum PlanetWidgetOrbit {
    /// Three-hour snapshots for a day, not a live animation or accelerated clock.
    static func timelineDates(from now: Date) -> [Date] {
        (0...8).map { now.addingTimeInterval(10_800 * Double($0)) }
    }

    static func snapshots(for planet: WidgetPlanet, dates: [Date], ephemeris: Ephemeris?) -> [PlanetOrbitSnapshot] {
        let previous = dates.map { $0.addingTimeInterval(-86_400) }
        let requested = Set(dates + previous).sorted()
        let days = Dictionary(uniqueKeysWithValues: requested.map { ($0, AstronomicalTime.tdbDays($0)) })
        let integrated = ephemeris.flatMap { positions(for: planet, at: requested, days: days, ephemeris: $0) }
        let elements = planet.elements
        let scale = elements.a * (1 + elements.e)
        func diagram(_ point: Vector) -> SIMD2<Double> { SIMD2(point.x / scale, point.y / scale) }

        return zip(dates, previous).map { date, yesterday in
            let today = integrated?[date] ?? elements.position(at: days[date]!)
            let then = integrated?[yesterday] ?? elements.position(at: days[yesterday]!)
            let angle = atan2(today.y, today.x) - atan2(then.y, then.x)
            return PlanetOrbitSnapshot(
                distanceAU: norm(today), dailyDegrees: atan2(sin(angle), cos(angle)) * 180 / .pi,
                position: diagram(today), orbit: elements.orbit(at: days[date]!, samples: 60).map(diagram),
                fromDE440: integrated != nil
            )
        }
    }

    private static func positions(for planet: WidgetPlanet, at dates: [Date], days: [Date: Double],
                                  ephemeris: Ephemeris) -> [Date: Vector]? {
        guard let first = dates.first.flatMap({ days[$0] }), let last = dates.last.flatMap({ days[$0] }),
              let lo = ephemeris.epochs.first, let hi = ephemeris.epochs.last, first >= lo, last <= hi,
              let index = Ephemeris.ids.firstIndex(of: planet.rawValue),
              var engine = try? ephemeris.system(at: first) else { return nil }
        var result: [Date: Vector] = [:]
        for date in dates {
            guard let day = days[date] else { return nil }
            if day > engine.time {
                do { try engine.advance(to: day) }
                catch { return nil }
            }
            result[date] = engine.positions[index] - engine.positions[0]
        }
        return result
    }
}
