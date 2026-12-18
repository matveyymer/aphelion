import XCTest
@testable import AphelionPhysics

final class ExoplanetCardFactsTests:XCTestCase {
    func testConservativeTypeLabels() {
        XCTAssertEqual(ExoplanetCardFacts.infer(radius:0.9...1.1,mass:0.9...1.1),.rocky)
        XCTAssertEqual(ExoplanetCardFacts.infer(radius:2.2...2.9,mass:nil),.subNeptune)
        XCTAssertEqual(ExoplanetCardFacts.infer(radius:3.6...4.5,mass:nil),.neptune)
        XCTAssertEqual(ExoplanetCardFacts.infer(radius:9.0...11.0,mass:80.0...100.0),.gasGiant)
        XCTAssertEqual(ExoplanetCardFacts.infer(radius:1.0...1.2,mass:nil),.unknown)
        XCTAssertEqual(ExoplanetCardFacts.infer(radius:3.0...3.6,mass:nil),.unknown)
        XCTAssertEqual(ExoplanetCardFacts.infer(radius:nil,mass:80.0...100.0),.unknown)
    }

    func testLimitsAndModelRadiiAreNotMeasurements() {
        for kind in [BodyEvidence.Kind.estimate,.lowerLimit,.upperLimit] {
            let fact=BodyEvidence.Value(value:2.6,source:"test",kind:kind,reference:nil,detail:nil,plus:0.2,minus:0.1)
            XCTAssertNil(ExoplanetCardFacts.measuredRange(fact))
        }
        let fact=BodyEvidence.Value(value:2.5,source:"test",kind:.measured,reference:nil,detail:nil,plus:0.25,minus:0.25)
        XCTAssertEqual(ExoplanetCardFacts.measuredRange(fact),2.25...2.75)
    }
}
