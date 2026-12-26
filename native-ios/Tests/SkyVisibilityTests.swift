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

    func testNightRejectsOnlyBroadConfirmedObstruction() {
        let allDark = SkyVisibility(side: 20, scores: Array(repeating: 7, count: 400))
        XCTAssertNil(allDark.nightObservation(x: 0.5, y: 0.5, hasConfirmedSky: false))

        var brightSky = Array(repeating: UInt8(245), count: 400)
        brightSky[10 * 20 + 10] = 7 // saturated point / false local obstruction
        let point = SkyVisibility(side: 20, scores: brightSky)
        XCTAssertNil(point.nightObservation(x: 0.525, y: 0.525, hasConfirmedSky: true))
        XCTAssertEqual(point.nightObservation(x: 0.2, y: 0.2, hasConfirmedSky: true), true)

        var roof = Array(repeating: UInt8(7), count: 400)
        roof[0] = 245 // genuinely recognized sky elsewhere
        let mask = SkyVisibility(side: 20, scores: roof)
        XCTAssertEqual(mask.nightObservation(x: 0.5, y: 0.5, hasConfirmedSky: true), false)
    }

    func testNightFallbackPreservesLabelsDuringUncertainFrames() {
        var state = SkyTargetVisibility()
        XCTAssertTrue(state.update(observation: nil, capturedAt: nil, now: 0, allowUnconfirmed: true))
        XCTAssertTrue(state.update(observation: false, capturedAt: 0.1, now: 0.2, allowUnconfirmed: true))
        XCTAssertFalse(state.update(observation: false, capturedAt: 0.6, now: 0.7, allowUnconfirmed: true))
        XCTAssertTrue(state.update(observation: nil, capturedAt: nil, now: 1.7, allowUnconfirmed: true))
        XCTAssertTrue(state.update(observation: true, capturedAt: 1.8, now: 1.9, allowUnconfirmed: true))
    }
}
