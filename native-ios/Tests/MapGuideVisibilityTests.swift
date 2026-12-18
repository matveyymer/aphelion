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
