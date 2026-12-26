import XCTest
@testable import AphelionPhysics

final class AdaptiveRasterScaleTests:XCTestCase {
    private func submit(_ policy:inout AdaptiveRasterScale,seconds:Double,count:Int) {
        for _ in 0..<count {policy.observe(gpuSeconds:seconds,renderedScale:policy.scale,fps:policy.targetFPS)}
    }

    func testNativeResolutionWhenWithinBudgetAndDropsOnlyForSustainedCost() {
        var policy=AdaptiveRasterScale()
        policy.setTargetFPS(60)
        submit(&policy,seconds:0.008,count:100)
        XCTAssertEqual(policy.scale,1)
        submit(&policy,seconds:0.025,count:3)
        XCTAssertEqual(policy.scale,1)
        submit(&policy,seconds:0.026,count:40)
        XCTAssertLessThan(policy.scale,1)
        submit(&policy,seconds:0.10,count:100)
        XCTAssertEqual(policy.scale,0.62)
    }

    func testRecoveryIsDeliberateAndBudgetAware() {
        var policy=AdaptiveRasterScale()
        policy.setTargetFPS(60)
        submit(&policy,seconds:0.03,count:10)
        XCTAssertEqual(policy.scale,0.85)
        submit(&policy,seconds:0.012,count:200)
        XCTAssertEqual(policy.scale,0.85)
        submit(&policy,seconds:0.005,count:30)
        XCTAssertEqual(policy.scale,0.85)
        submit(&policy,seconds:0.005,count:100)
        XCTAssertEqual(policy.scale,1)
    }

    func testIgnoresStaleInvalidTimingsAndResetsOnFPSChange() {
        var policy=AdaptiveRasterScale()
        policy.setTargetFPS(60)
        for _ in 0..<100 {
            policy.observe(gpuSeconds:0.08,renderedScale:0.85,fps:60)
            policy.observe(gpuSeconds:0.08,renderedScale:1,fps:30)
            policy.observe(gpuSeconds:.nan,renderedScale:1,fps:60)
        }
        XCTAssertEqual(policy.scale,1)
        submit(&policy,seconds:0.03,count:10)
        XCTAssertEqual(policy.scale,0.85)
        policy.setTargetFPS(30)
        XCTAssertEqual(policy.scale,1)
    }
}
