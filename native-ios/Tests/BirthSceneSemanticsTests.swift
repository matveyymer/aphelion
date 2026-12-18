import XCTest
@testable import AphelionPhysics

final class BirthSceneSemanticsTests: XCTestCase {
    func testEarlyGalaxyLightPrecedesOrderedDisks() {
        XCTAssertEqual(BangScene.clumpyGalaxyGrowth(at:5.80),0)
        XCTAssertGreaterThan(BangScene.clumpyGalaxyGrowth(at:6.30),0)
        XCTAssertEqual(BangScene.orderedGalaxyGrowth(at:6.30),0)
        XCTAssertEqual(BangScene.orderedGalaxyGrowth(at:8.0),1)
        let frame=BangScene().particles(at:8)
        XCTAssertTrue(frame.allSatisfy { $0.alpha.isFinite && $0.alpha>=0 && $0.size.isFinite })
        XCTAssertLessThan(frame.count,18_000)
    }

    func testIllustrativeDustRateRetainsKeplerianOrdering() {
        let first=FormationScene.dustAngularRate(radius:1,centralMass:0.5)
        let outer=FormationScene.dustAngularRate(radius:4,centralMass:0.5)
        XCTAssertEqual(first/outer,8,accuracy:1e-10)
        XCTAssertEqual(FormationScene.dustAngularRate(radius:1,centralMass:2)/first,2,accuracy:1e-10)
        XCTAssertEqual(FormationScene.dustAngularRate(radius:.nan,centralMass:0.5),0)
        XCTAssertTrue(FormationScene.dustAngularRate(radius:0,centralMass:1).isFinite)
    }
}
