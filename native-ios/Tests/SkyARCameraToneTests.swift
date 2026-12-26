import XCTest
@testable import AphelionPhysics

final class SkyARCameraToneTests: XCTestCase {
    func testMonotonicAndPreservesBlackAndWhite() {
        for strength in [0.0, 0.4, 0.78, 0.8, 1.0] {
            XCTAssertEqual(SkyARCameraTone.apply(0, strength: strength), 0)
            XCTAssertEqual(SkyARCameraTone.apply(1, strength: strength), 1)
            var previous = 0.0
            for i in 1...1000 {
                let input = Double(i)/1000
                let mapped = SkyARCameraTone.apply(input, strength: strength)
                XCTAssertGreaterThanOrEqual(mapped, previous)
                XCTAssertLessThanOrEqual(mapped, input)
                previous = mapped
            }
        }
    }

    func testGlareSuppressionKeepsBrightSources() {
        let strength = SkyARCameraTone.strength(background: 0.25, manual: 0)
        XCTAssertGreaterThan(strength, 0.75)
        XCTAssertLessThan(SkyARCameraTone.apply(0.2, strength: strength), 0.11)
        XCTAssertGreaterThan(SkyARCameraTone.apply(0.8, strength: strength), 0.77)
        XCTAssertGreaterThan(SkyARCameraTone.apply(0.95, strength: strength), 0.94)
    }

    func testAdaptsToDarkAndDayAndHonorsManualSetting() {
        XCTAssertEqual(SkyARCameraTone.automaticStrength(background: 0.01), 0)
        XCTAssertEqual(SkyARCameraTone.automaticStrength(background: 0.9), 0)
        XCTAssertEqual(SkyARCameraTone.strength(background: 0.9, manual: 0.65), 0.65)
        XCTAssertEqual(SkyARCameraTone.strength(background: .nan, manual: .infinity), 0)
    }

    func testPercentileIgnoresPointHighlightsAndInvalidSamples() {
        let samples = Array(repeating: 0.12, count: 96) + [0.9, 0.98, 1, 1, -1, .nan]
        XCTAssertEqual(SkyARCameraTone.backgroundSample(samples), 0.12)
        XCTAssertNil(SkyARCameraTone.backgroundSample([.nan,-1]))
    }
}
