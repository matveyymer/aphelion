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
}
