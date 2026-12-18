import XCTest
@testable import AphelionPhysics

final class SkyVisibilityTests: XCTestCase {
    func testWallAndUncertainFrameNeverInventSky() {
        XCTAssertFalse(SkyVisibility(side:2,scores:[5,20,45,80]).allows(x:0.75,y:0.75))
        XCTAssertFalse(SkyVisibility(side:2,scores:[]).allows(x:0.5,y:0.5))
        XCTAssertFalse(SkyVisibility(side:2,scores:[255,255,10,10]).allows(x:0.25,y:0.75))
    }

    func testOpenSkyAndRoofBoundary() {
        let mask=SkyVisibility(side:2,scores:[255,255,10,10])
        XCTAssertTrue(mask.allows(x:0.25,y:0.25,marginX:0.10,marginY:0.10))
        XCTAssertFalse(mask.allows(x:0.25,y:0.47,marginY:0.05))
        XCTAssertFalse(mask.allows(x:0.02,y:0.25,marginX:0.03))
        XCTAssertFalse(mask.allows(x:.nan,y:0.25))
    }
}
