import XCTest
@testable import AphelionPhysics

final class AphelionEasterEggTests:XCTestCase {
    func testCodesIgnoreCaseAndOuterWhitespace() {
        XCTAssertEqual(AphelionEasterEgg.match(" voyager\n"),.voyager)
        XCTAssertEqual(AphelionEasterEgg.match("еВрОпА"),.transit)
        XCTAssertEqual(AphelionEasterEgg.match(" PULSAR "),.pulsar)
    }

    func testUnknownWordsAndPublicARShortcutRemainSeparate() {
        XCTAssertNil(AphelionEasterEgg.match("unrecognized"))
        XCTAssertNil(AphelionEasterEgg.match("Voyager 2"))
        XCTAssertNil(AphelionEasterEgg.match("AURORA"))
        XCTAssertTrue(SkyARFrame.accepts(" aurora "))
    }
}
