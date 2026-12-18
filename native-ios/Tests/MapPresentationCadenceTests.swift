import XCTest
@testable import AphelionPhysics

final class MapPresentationCadenceTests: XCTestCase {
    func testActualPresentationRatesUseTimeBetweenSuccessiveFrames() throws {
        for rate in [30, 60] {
            var stream = MapPresentationCadence()
            var result: MapPresentationCadence.Reading?
            for count in 0...rate { result = stream.record(100 + Double(count) / Double(rate)) ?? result }
            let reading = try XCTUnwrap(result)
            XCTAssertEqual(reading.framesPerSecond, Double(rate), accuracy: 0.00001)
            XCTAssertEqual(reading.worstGapSeconds, 1.0 / Double(rate), accuracy: 0.00001)
        }
    }

    func testZeroAndRepeatedFramesDoNotMaskStallOrInflateFPS() throws {
        var stream = MapPresentationCadence()
        XCTAssertNil(stream.record(100))
        XCTAssertNil(stream.record(.nan))
        XCTAssertNil(stream.record(0))
        XCTAssertNil(stream.record(100))
        XCTAssertNil(stream.record(99))
        XCTAssertNil(stream.record(100.25))
        let stalled = try XCTUnwrap(stream.record(101))
        XCTAssertEqual(stalled.framesPerSecond, 2, accuracy: 0.00001)
        XCTAssertEqual(stalled.worstGapSeconds, 0.75, accuracy: 0.00001)
        var recovered: MapPresentationCadence.Reading?
        for count in 1...30 { recovered = stream.record(101 + Double(count) / 30) ?? recovered }
        let reading = try XCTUnwrap(recovered)
        XCTAssertEqual(reading.framesPerSecond, 30, accuracy: 0.00001)
        XCTAssertEqual(reading.worstGapSeconds, 0.75, accuracy: 0.00001)
    }
}
