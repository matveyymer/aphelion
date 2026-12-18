import XCTest
@testable import AphelionPhysics

final class SystemSurfaceTests: XCTestCase {
    func testWidgetRoutesRoundTripAndRejectUnrecognizedInput() {
        for route in SystemSurfaceRoute.allCases {
            XCTAssertEqual(SystemSurfaceRoute(url: route.url), route)
        }
        for raw in ["https://map", "aphelion-native://sun", "aphelion-native://moon/details",
                    "aphelion-native://moon?body=sun", "aphelion-native://moon#event",
                    "aphelion-native://name@moon", "aphelion-native://moon:123"] {
            XCTAssertNil(SystemSurfaceRoute(url: URL(string: raw)!), raw)
        }
    }

    func testWidgetTimelineSwitchesAtCatalogMaxima() throws {
        let first = try XCTUnwrap(EclipseEvent.all.first)
        let second = try XCTUnwrap(EclipseEvent.all.dropFirst().first)
        let last = try XCTUnwrap(EclipseEvent.all.last)
        XCTAssertTrue(zip(EclipseEvent.all, EclipseEvent.all.dropFirst()).allSatisfy { pair in pair.0.date < pair.1.date })
        let beforeFirst = first.date.addingTimeInterval(-1)
        XCTAssertEqual(EclipseSurfaces.next(after: beforeFirst)?.id, first.id)
        XCTAssertEqual(EclipseSurfaces.next(after: first.date)?.id, second.id)
        XCTAssertEqual(EclipseSurfaces.timelineDates(from: beforeFirst, transitions: 2),
                       [beforeFirst, first.date, second.date])
        let beforeLast = last.date.addingTimeInterval(-1)
        XCTAssertEqual(EclipseSurfaces.timelineDates(from: beforeLast), [beforeLast, last.date])
        XCTAssertNil(EclipseSurfaces.next(after: last.date))
    }

    func testLiveActivityWindowUsesFutureWallClockTime() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertFalse(EclipseSurfaces.canTrack(now, at: now))
        XCTAssertFalse(EclipseSurfaces.canTrack(now.addingTimeInterval(-1), at: now))
        XCTAssertTrue(EclipseSurfaces.canTrack(now.addingTimeInterval(1), at: now))
        XCTAssertTrue(EclipseSurfaces.canTrack(now.addingTimeInterval(8 * 3600), at: now))
        XCTAssertFalse(EclipseSurfaces.canTrack(now.addingTimeInterval(8 * 3600 + 1), at: now))
    }
}
