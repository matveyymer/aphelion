import XCTest
@testable import AphelionPhysics

final class SimulationDetailTests: XCTestCase {
    func testFormationGasDetailIsBoundedAndContinuous() {
        var minimum = 1.0, maximum = 0.0
        for index in 0..<120 {
            let phi = Double(index) * 2 * Double.pi / 120
            let radius = 0.5 + Double(index % 17)
            let t = Double(index) * 0.4
            let sample = FormationScene.gasDetail(radius:radius,azimuth:phi,time:t)
            XCTAssertTrue((-1.0...1.0).contains(sample.ridge))
            XCTAssertTrue((0.0...1.0).contains(sample.knots))
            XCTAssertTrue((-1.0...1.0).contains(sample.corrugation))
            minimum = min(minimum,sample.knots)
            maximum = max(maximum,sample.knots)
            let next = FormationScene.gasDetail(radius:radius,azimuth:phi,time:t+0.01)
            XCTAssertLessThan(abs(next.ridge-sample.ridge),0.01)
            XCTAssertLessThan(abs(next.knots-sample.knots),0.01)
            let repeatSample = FormationScene.gasDetail(radius:radius,azimuth:phi+2*Double.pi,time:t)
            XCTAssertEqual(sample.ridge,repeatSample.ridge,accuracy:1e-10)
            XCTAssertEqual(sample.knots,repeatSample.knots,accuracy:1e-10)
        }
        XCTAssertGreaterThan(maximum-minimum,0.65)
    }

    func testInvalidGasCoordinatesDoNotPoisonVisualParticles() {
        let sample = FormationScene.gasDetail(radius:.nan,azimuth:0,time:0)
        XCTAssertEqual(sample.ridge,0)
        XCTAssertEqual(sample.knots,0.5)
        XCTAssertEqual(sample.corrugation,0)
    }
}
