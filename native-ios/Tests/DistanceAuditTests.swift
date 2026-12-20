import Foundation
import XCTest
@testable import AphelionPhysics

final class DistanceAuditTests:XCTestCase {
    func testDistancesUseRelativePositionInKilometersAndSkipMissingBodies() throws {
        let earth=Vector(1,0,0)
        let record=DistanceAuditRecord(day:0,utc:Date(timeIntervalSince1970:946_728_000),
            positions:["earth":earth,"moon":earth+Vector(0,0.003,0.004)],
            labels:["moon":"lunar"],mode:"map",build:"test",source:"DE440",
            settings:.init(relativistic:true,adaptive:true,j2:false))
        let moon=try XCTUnwrap(record.rows.first)
        XCTAssertEqual(record.rows.count,1)
        XCTAssertEqual(moon.horizonsOrigin,399)
        XCTAssertEqual(moon.horizonsTarget,301)
        XCTAssertEqual(moon.distance,0.005*DistanceAuditRecord.kmPerAU,accuracy:1e-8)
        XCTAssertEqual(moon.x,0)
        XCTAssertEqual(moon.targetModel,"lunar")
        let decoded=try JSONDecoder().decode(DistanceAuditRecord.self,from:JSONEncoder().encode(record))
        XCTAssertEqual(decoded.id,record.id)
        XCTAssertTrue(DistanceAuditRecord.csv([decoded]).contains("\"2451545.0\",\"0.0\",\"ECLIPJ2000\",\"earth\",\"moon\",\"399\",\"301\""))
    }

    func testSeriesOffsetsAreShortAndMonotonic() {
        XCTAssertEqual(DistanceAuditRecord.offsets,[0,1,7,30])
    }

    private func sample(_ day: Int) -> DistanceAuditRecord {
        DistanceAuditRecord(day: Double(day), utc: Date(timeIntervalSince1970: 0),
            positions: ["earth": .zero, "moon": Vector(0.002, 0, 0)], labels: [:],
            mode: "series", build: "test", source: "DE440",
            settings: .init(relativistic: true, adaptive: true, j2: true))
    }

    func testJournalKeepsNewestSamplesAcrossSeriesAndClear() throws {
        let initial = try DistanceAuditLog.adding((0..<39).map(sample), to: Data())
        let result = try DistanceAuditLog.adding([sample(40), sample(41), sample(47), sample(70)], to: initial)
        let records = try DistanceAuditLog.read(result)
        XCTAssertEqual(records.count, 40)
        XCTAssertEqual(records.prefix(5).map(\.day), [70, 47, 41, 40, 38])
        XCTAssertEqual(records.last?.day, 3)
        XCTAssertTrue(try DistanceAuditLog.read(Data()).isEmpty)
    }

    func testJournalRefusesToReplaceUnreadableData() {
        let damaged = Data("[{".utf8)
        XCTAssertThrowsError(try DistanceAuditLog.adding([sample(1)], to: damaged))
        XCTAssertThrowsError(try DistanceAuditLog.adding([], to: Data()))
    }
}
