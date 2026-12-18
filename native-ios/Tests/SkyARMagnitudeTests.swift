import XCTest
@testable import AphelionPhysics

final class SkyARMagnitudeTests:XCTestCase {
    func testEveryStarHasAnApparentMagnitude() {
        XCTAssertEqual(Set(SkyARFrame.brightStars),Set(SkyARFrame.apparentMagnitude.keys))
        XCTAssertEqual(Set(SkyARFrame.targetIDs(night:true,magnitudeLimit:6)),
                       Set(SkyARFrame.planets+SkyARFrame.brightStars))
    }

    func testBrightnessLimitNeverFiltersPlanets() {
        let selected=SkyARFrame.targetIDs(night:true,magnitudeLimit:1)
        XCTAssertEqual(Array(selected.prefix(SkyARFrame.planets.count)),SkyARFrame.planets)
        XCTAssertEqual(selected.dropFirst(SkyARFrame.planets.count).first,"sirius")
        XCTAssertFalse(selected.contains("dubhe"))
        XCTAssertTrue(SkyARFrame.targetIDs(night:true,magnitudeLimit:2).contains("dubhe"))
        XCTAssertEqual(SkyARFrame.targetIDs(night:false,magnitudeLimit:6),SkyARFrame.planets)
        XCTAssertEqual(SkyARFrame.clampedMagnitudeLimit(.nan),6)
    }
}
