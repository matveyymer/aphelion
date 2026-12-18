import XCTest
@testable import AphelionPhysics

final class MapVisualTuningTests:XCTestCase {
    func testDefaultsAndResetPreserveBaseline() {
        for item in MapVisualTuning.Control.allCases {
            XCTAssertEqual(MapVisualTuning().value(item),1)
            XCTAssertEqual(MapVisualTuning(data:Data([0,1])).value(item),1)
        }
    }
    func testLabelDensityAffectsSmallScenes() {
        var map=MapVisualTuning()
        XCTAssertEqual(map.ordinaryCaptionLimit(candidateCount:10),10)
        map.set(.labelDensity,to:0.3)
        XCTAssertEqual(map.ordinaryCaptionLimit(candidateCount:10),3)
        XCTAssertEqual(map.ordinaryCaptionLimit(candidateCount:0),0)
        map.set(.labelDensity,to:1.5)
        XCTAssertEqual(map.ordinaryCaptionLimit(candidateCount:150),135)
    }

    func testSelectedMarkerRespondsToFullBrightnessAndSizeRange() {
        var map=MapVisualTuning()
        let baseline=map.markerAppearance(.telescopeLight,focused:true)
        map.set(.telescopeLight,to:2)
        map.set(.markerSize,to:1.5)
        let boosted=map.markerAppearance(.telescopeLight,focused:true)
        XCTAssertGreaterThan(boosted.opacity,baseline.opacity)
        XCTAssertGreaterThan(boosted.radius,baseline.radius)
        map.set(.telescopeLight,to:0)
        XCTAssertEqual(map.markerAppearance(.telescopeLight,focused:true).opacity,0)
    }

    func testPreferencesRoundTripAndClamp() {
        var map=MapVisualTuning()
        map.set(.rays,to:0)
        map.set(.distanceFade,to:0.35)
        map.set(.glowSize,to:99)
        map.set(.labelSize,to:.nan)
        let restored=MapVisualTuning(data:map.data)
        XCTAssertEqual(restored.value(.rays),0)
        XCTAssertEqual(restored.value(.distanceFade),0.35)
        XCTAssertEqual(restored.value(.glowSize),2)
        XCTAssertEqual(restored.value(.labelSize),1)
        XCTAssertEqual(restored.value(.markerSize),1)
    }
}
