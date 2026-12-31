import XCTest
@testable import AphelionPhysics

final class HolidayPrizeCameraFitTests:XCTestCase {
    func testProjectedCornersFitAtDifferentSheetDetents() throws {
        let dimensions:[HolidayImportedPrize:SIMD3<Double>]=[
            .keyboard:SIMD3(1,0.046,0.321), .monitor:SIMD3(1,0.727,0.318),
            .headphones:SIMD3(1,0.428,0.995), .mouse:SIMD3(1,0.16,0.75),
            .paddle:SIMD3(1,0.119,0.582), .cassette:SIMD3(0.115,0.633,1),
            .clutch:SIMD3(0.077,1,0.341), .tower:SIMD3(0.316,0.785,1),
            .bicycle:SIMD3(1,0.563,0.368), .puzzleCube:SIMD3(1,1,1)]
        let tanY=tan(HolidayPrizeCameraFit.verticalFieldOfView*Double.pi/360)
        for (prize,size) in dimensions {
            let half=size/2
            for aspect in [0.55,0.8,1.15,1.8,3.0] {
                let pose=try XCTUnwrap(HolidayPrizeCameraFit.pose(minimum:-half,maximum:half,aspect:aspect,prize:prize))
                var limit=0.0
                for x in [-half.x,half.x] { for y in [-half.y,half.y] { for z in [-half.z,half.z] {
                    let corner=SIMD3(x,y,z)
                    let d=pose.distance-HolidayPrizeCameraFit.dot(corner,pose.direction)
                    XCTAssertGreaterThan(d,0)
                    let px=abs(HolidayPrizeCameraFit.dot(corner,pose.right))/(d*tanY*aspect)
                    let py=abs(HolidayPrizeCameraFit.dot(corner,pose.up))/(d*tanY)
                    XCTAssertLessThanOrEqual(px,pose.fill+1e-9,"\(prize)")
                    XCTAssertLessThanOrEqual(py,pose.fill+1e-9,"\(prize)")
                    limit=max(limit,max(px,py))
                } } }
                XCTAssertEqual(limit,pose.fill,accuracy:1e-8,"\(prize)")
            }
        }
    }
    func testKeyboardAndMonitorUseIntendedViewsAndMargins() throws {
        let key=try XCTUnwrap(HolidayPrizeCameraFit.pose(minimum:SIMD3(-0.5,-0.023,-0.16),maximum:SIMD3(0.5,0.023,0.16),aspect:1.6,prize:.keyboard))
        let monitor=try XCTUnwrap(HolidayPrizeCameraFit.pose(minimum:SIMD3(-0.5,-0.364,-0.159),maximum:SIMD3(0.5,0.364,0.159),aspect:1.6,prize:.monitor))
        XCTAssertGreaterThan(key.direction.y,0.9)
        XCTAssertGreaterThan(monitor.direction.z,0.98)
        XCTAssertGreaterThan(key.fill,monitor.fill)
        XCTAssertEqual(key.fill,0.96)
    }
    func testBallFillsSilhouetteWithoutClipping() throws {
        let h=SIMD3<Double>(repeating:0.5)
        for aspect in [0.55,1.0,1.8] {
            let pose=try XCTUnwrap(HolidayPrizeCameraFit.pose(minimum:-h,maximum:h,aspect:aspect,prize:.baseball))
            let tanHalf=tan(HolidayPrizeCameraFit.verticalFieldOfView*Double.pi/360)*min(1,aspect)
            let extent=0.5/sqrt(pose.distance*pose.distance-0.25)/tanHalf
            XCTAssertGreaterThan(extent,0.91)
            XCTAssertLessThan(extent,0.96)
        }
    }
}
