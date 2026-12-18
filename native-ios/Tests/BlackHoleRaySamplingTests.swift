import XCTest
@testable import AphelionPhysics

final class BlackHoleRaySamplingTests:XCTestCase {
    func testZoomProfileKeepsNormalViewUniformAndBoundsFarFocus() {
        for distance in [8.0,26.0,Double.nan,Double.infinity] {
            XCTAssertEqual(BlackHoleRaySampling.focus(at:distance),0)
        }
        let far=BlackHoleRaySampling.focus(at:100)
        XCTAssertEqual(far,1.35,accuracy:1e-12)
        XCTAssertEqual(BlackHoleRaySampling.footprintScale(0,focus:far),1/2.35,accuracy:1e-12)
        XCTAssertGreaterThan(BlackHoleRaySampling.footprintScale(1,focus:far),1)
    }

    func testProjectionIsReversibleAndMonotonicInBothAxes() {
        for distance in [8.0,26.0,47.0,90.0,100.0] {
            let f=BlackHoleRaySampling.focus(at:distance)
            var prior = -2.0
            for i in 0...200 {
                let t=Double(i)*0.01-1
                let screen=BlackHoleRaySampling.rayToScreen(t,focus:f)
                XCTAssertGreaterThan(screen,prior)
                XCTAssertEqual(BlackHoleRaySampling.screenToRay(screen,focus:f),t,accuracy:1e-12)
                prior=screen
            }
            XCTAssertEqual(BlackHoleRaySampling.rayToScreen(-1,focus:f),-1,accuracy:1e-12)
            XCTAssertEqual(BlackHoleRaySampling.rayToScreen(1,focus:f),1,accuracy:1e-12)
        }
    }

    func testFootprintMatchesLocalRayToScreenDerivative() {
        for point in [-0.9,-0.5,-0.02,0.0,0.14,0.4,0.9] {
            let f=BlackHoleRaySampling.focus(at:90)
            let right=BlackHoleRaySampling.rayToScreen(point+1e-6,focus:f)
            let left=BlackHoleRaySampling.rayToScreen(point-1e-6,focus:f)
            XCTAssertEqual((right-left)/2e-6,BlackHoleRaySampling.footprintScale(point,focus:f),accuracy:1e-6)
        }
    }
}
