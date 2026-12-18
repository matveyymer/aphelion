import XCTest
@testable import AphelionPhysics

final class MapEDRTests:XCTestCase {
    func testDisplayHeadroomUsesSDRFallbackAndSafetyCap() {
        XCTAssertEqual(MapEDR.usableHeadroom(.nan),1)
        XCTAssertEqual(MapEDR.usableHeadroom(0),1)
        XCTAssertEqual(MapEDR.usableHeadroom(2.5),2.5)
        XCTAssertEqual(MapEDR.usableHeadroom(8),4)
    }
    func testLabelsAndEachEquipmentTypeCanBeMuted() {
        var tuning=MapVisualTuning()
        for item in [MapVisualTuning.Control.labelOpacity,.markerLight,.telescopeLight,.meteorLight] {
            tuning.set(item,to:0)
            XCTAssertEqual(tuning.value(item),0)
        }
    }
}
