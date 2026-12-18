import XCTest
@testable import AphelionPhysics

final class SkyARAlignmentTests: XCTestCase {
    func testCorrectionAlignsAndUnalignsUnitRays() throws {
        let predict=Vector(0,0,-1)
        let angle=12.0*Double.pi/180
        let actual=Vector(sin(angle),0,-cos(angle))
        let alignment=try XCTUnwrap(SkyARAlignment(expected:predict,observed:actual))
        XCTAssertLessThan(norm(alignment.apply(predict)-actual),1e-12)
        XCTAssertLessThan(norm(alignment.inverse(actual)-predict),1e-12)
    }

    func testCalibrationRejectsUnrelatedLightAndPreservesDistance() throws {
        XCTAssertNil(SkyARAlignment(expected:Vector(0,0,-1),observed:Vector(1,0,0)))
        let p=Vector(0,0,-1)
        let same=try XCTUnwrap(SkyARAlignment(expected:p,observed:p))
        XCTAssertEqual(norm(same.apply(Vector(3,4,0))),5,accuracy:1e-12)
    }

    func testLargeGlobeAllowsRotationNearTheLimb() {
        XCTAssertFalse(BodyPreviewCamera.acceptsTouch(x:91,y:50,width:100,height:100))
        XCTAssertTrue(BodyPreviewCamera.acceptsTouch(x:91,y:50,width:100,height:100,scale:1.4))
    }
}
