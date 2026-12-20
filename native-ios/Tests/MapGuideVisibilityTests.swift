import XCTest
@testable import AphelionPhysics

final class MapGuideVisibilityTests:XCTestCase {
    func testSmallGuidesFadeMonotonicallyAndSelectedGuideStaysVisible() {
        func alpha(_ size:Double)->Double {
            MapGuideVisibility.opacity(apparentDistance:size,important:false,brightness:1)
        }
        XCTAssertEqual(alpha(5),0)
        XCTAssertEqual(alpha(12.5),0.08,accuracy:1e-12)
        XCTAssertEqual(alpha(20),0.16,accuracy:1e-12)
        for i in 0..<400 {XCTAssertLessThanOrEqual(alpha(Double(i)/10),alpha(Double(i+1)/10))}
        XCTAssertEqual(MapGuideVisibility.opacity(apparentDistance:2,important:true,brightness:2),0.32,accuracy:1e-12)
        XCTAssertEqual(MapGuideVisibility.opacity(apparentDistance:2,important:true,brightness:.nan),0.16,accuracy:1e-12)
    }

    func testDistantMarkersFadeAndRecoverWithCameraScale() {
        func alpha(_ span:Double,_ strength:Double=1,_ priority:Bool=false)->Double {
            MapDetailVisibility.rangeOpacity(distance:10,reference:span,strength:strength,priority:priority)
        }
        XCTAssertEqual(alpha(1),0)
        XCTAssertEqual(alpha(10),1)
        XCTAssertGreaterThan(alpha(3),alpha(2))
        XCTAssertEqual(alpha(1,0),1)
        XCTAssertEqual(alpha(1,0.5),0.5)
        XCTAssertEqual(alpha(1,1,true),1)
    }

    func testPanningToAnotherSystemDoesNotFadeItsVisibleBodies() {
        func alpha(_ offset:SIMD2<Double>,_ scale:Double,_ screenBased:Bool)->Double {
            MapDetailVisibility.bodyRangeOpacity(worldDistance:8,screenOffset:offset,scale:scale,
                reference:390/scale,strength:1,priority:false,screenBased:screenBased)
        }
        // The camera is still focused on the Sun in depth, but the visible
        // orthographic viewport is centred on a planet and its moons.
        XCTAssertEqual(alpha(SIMD2(90,150),5000,true),1)
        XCTAssertEqual(alpha(SIMD2(180,300),10000,true),1)
        XCTAssertEqual(alpha(SIMD2(180,300),10000,false),0)
        XCTAssertEqual(alpha(SIMD2(4000,2000),10000,true),0)
    }

    func testMoonHidesBackgroundButNotForegroundMarkers() {
        func alpha(_ separation:Double,_ depth:Double)->Double {
            MapDetailVisibility.limbOpacity(separation:separation,opaqueRadius:140,pointDepth:depth,
                                            bodyDepth:1,padding:2)
        }
        XCTAssertEqual(alpha(0,0),0)
        XCTAssertEqual(alpha(140,0),0)
        XCTAssertEqual(alpha(143.5,0),0.5,accuracy:1e-12)
        XCTAssertEqual(alpha(145,0),1)
        XCTAssertEqual(alpha(0,2),1)
    }
}
