import XCTest
@testable import AphelionPhysics

final class PlanetWidgetTests: XCTestCase {
    func testExactlyEightPlanetChoicesAndRoutes() {
        XCTAssertEqual(WidgetPlanet.allCases.map(\.rawValue),
                       ["mercury","venus","earth","mars","jupiter","saturn","uranus","neptune"])
        for planet in WidgetPlanet.allCases {
            XCTAssertEqual(planet.elements.id, planet.rawValue)
            XCTAssertEqual(SystemSurfaceRoute(url: planet.route.url)?.rawValue, planet.rawValue)
        }
        XCTAssertNil(WidgetPlanet(rawValue:"sun"))
        XCTAssertNil(WidgetPlanet(rawValue:"moon"))
        XCTAssertNil(WidgetPlanet(rawValue:"pluto"))
    }

    func testOrbitUsesWallClockAndNaturalSpeed() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let dates = PlanetWidgetOrbit.timelineDates(from: now)
        XCTAssertEqual(dates.first, now)
        XCTAssertEqual(dates.count, 9)
        XCTAssertEqual(dates.last?.timeIntervalSince(now), 86_400)
        let inner = PlanetWidgetOrbit.snapshots(for: .mercury, dates: dates, ephemeris: nil)
        let outer = PlanetWidgetOrbit.snapshots(for: .neptune, dates: dates, ephemeris: nil)
        XCTAssertEqual(inner.count, dates.count)
        XCTAssertGreaterThan(abs(inner[0].dailyDegrees), 2)
        XCTAssertLessThan(abs(outer[0].dailyDegrees), 0.02)
        XCTAssertNotEqual(inner[0].position, inner[1].position)
        XCTAssertFalse(inner[0].fromDE440)
        XCTAssertTrue((28...32).contains(outer[0].distanceAU))
    }

    func testPredictedMarkerMatchesIntegratedEphemeris() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let ephemeris = try Ephemeris.load(root.appendingPathComponent("ephemerides/de.json"))
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let snapshot = try XCTUnwrap(PlanetWidgetOrbit.snapshots(for:.mars,dates:[date],ephemeris:ephemeris).first)
        let engine = try ephemeris.system(at:AstronomicalTime.tdbDays(date))
        let i = try XCTUnwrap(Ephemeris.ids.firstIndex(of:"mars"))
        XCTAssertTrue(snapshot.fromDE440)
        XCTAssertEqual(snapshot.distanceAU,norm(engine.positions[i]-engine.positions[0]),accuracy:1e-7)
        let outside = date.addingTimeInterval(86_400 * 365.25 * 100)
        XCTAssertFalse(try XCTUnwrap(PlanetWidgetOrbit.snapshots(for:.mars,dates:[outside],ephemeris:ephemeris).first).fromDE440)
    }
}
