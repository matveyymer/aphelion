import XCTest
@testable import AphelionPhysics

final class LaunchSequenceTests: XCTestCase {
    func testEveryPointArrivesBeforeTheHoldAndDissolveEndsAtDismissal() {
        XCTAssertEqual(LaunchSequence.gather(0, delay: 0), 0)
        XCTAssertEqual(LaunchSequence.gather(LaunchSequence.holdStart, delay: LaunchSequence.maximumDelay), 1, accuracy: 1e-9)
        XCTAssertEqual(LaunchSequence.dissolve(LaunchSequence.dissolveStart), 0)
        XCTAssertEqual(LaunchSequence.dissolve(LaunchSequence.duration), 1, accuracy: 1e-12)
        XCTAssertLessThan(LaunchSequence.holdStart + 0.0, LaunchSequence.dissolveStart)
        XCTAssertLessThanOrEqual(LaunchSequence.duration, 5)
    }

    func testPhasesAreMonotonicAndBounded() {
        var gather = 0.0, dissolve = 0.0, sweep = 0.0
        for frame in 0...300 {
            let t = Double(frame) / 60
            let g = LaunchSequence.gather(t, delay: 0.4), d = LaunchSequence.dissolve(t), s = LaunchSequence.sweep(t)
            for value in [g, d, s] { XCTAssertTrue((0...1).contains(value)) }
            XCTAssertGreaterThanOrEqual(g, gather); XCTAssertGreaterThanOrEqual(d, dissolve)
            XCTAssertGreaterThanOrEqual(s, sweep)
            (gather, dissolve, sweep) = (g, d, s)
        }
    }

    func testReducedMotionIsShorterThanTheFullIntro() {
        XCTAssertLessThan(LaunchSequence.reducedDuration, LaunchSequence.duration)
    }
}
