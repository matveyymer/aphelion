import XCTest
@testable import AphelionPhysics

final class SkyVisibilityTests: XCTestCase {
    func testWallAndUncertainFrameNeverInventSky() {
        XCTAssertFalse(SkyVisibility(side:2,scores:[5,20,45,80]).allows(x:0.75,y:0.75))
        XCTAssertFalse(SkyVisibility(side:2,scores:[]).allows(x:0.5,y:0.5))
        XCTAssertFalse(SkyVisibility(side:2,scores:[255,255,10,10]).allows(x:0.25,y:0.75))
    }

    func testAsyncInferenceKeepsConfirmedTargetThroughGaps() {
        var state=SkyTargetVisibility()
        XCTAssertFalse(state.update(observation:nil,capturedAt:nil,now:0))
        XCTAssertTrue(state.update(observation:true,capturedAt:0.1,now:0.2))
        XCTAssertTrue(state.update(observation:nil,capturedAt:nil,now:0.4))
        XCTAssertTrue(state.update(observation:false,capturedAt:0.5,now:0.6))
        XCTAssertTrue(state.update(observation:true,capturedAt:0.7,now:0.8))
        XCTAssertFalse(state.update(observation:nil,capturedAt:nil,now:1.71))
    }

    func testSustainedObstructionHidesTargetAndNewSkyRestoresIt() {
        var state=SkyTargetVisibility()
        XCTAssertTrue(state.update(observation:true,capturedAt:0,now:0))
        XCTAssertTrue(state.update(observation:false,capturedAt:0.1,now:0.2))
        XCTAssertTrue(state.update(observation:false,capturedAt:0.1,now:0.5))
        XCTAssertFalse(state.update(observation:false,capturedAt:0.6,now:0.7))
        XCTAssertTrue(state.update(observation:true,capturedAt:0.8,now:0.9))
    }

    func testOpenSkyAndRoofBoundary() {
        let mask=SkyVisibility(side:2,scores:[255,255,10,10])
        XCTAssertTrue(mask.allows(x:0.25,y:0.25,marginX:0.10,marginY:0.10))
        XCTAssertFalse(mask.allows(x:0.25,y:0.47,marginY:0.05))
        XCTAssertFalse(mask.allows(x:0.02,y:0.25,marginX:0.03))
        XCTAssertFalse(mask.allows(x:.nan,y:0.25))
    }

    func testUncertainSegmentationIsNotAnObstruction() {
        let mask=SkyVisibility(side:2,scores:[240,160,10,220])
        XCTAssertEqual(mask.observation(x:0.2,y:0.2),true)
        XCTAssertNil(mask.observation(x:0.8,y:0.2))
        XCTAssertEqual(mask.observation(x:0.2,y:0.8),false)
        XCTAssertNil(mask.observation(x:1.1,y:0.8))
    }
}
