import XCTest
@testable import AphelionPhysics

final class BodyPreviewCameraTests: XCTestCase {
    func testDefaultViewMatchesLegacyCardAndHorizontalSwipeShowsFarSide() {
        var camera=BodyPreviewCamera()
        let v=Vector(2,3,5)
        XCTAssertEqual(camera.basis.project(v),Vector(2,5,-3))
        camera.rotate(yawBy:.pi)
        XCTAssertEqual(camera.basis.project(v).z,3,accuracy:1e-12)
        camera=BodyPreviewCamera()
        XCTAssertEqual(camera.basis.project(v),Vector(2,5,-3))
    }

    func testOrbitKeepsAnglesBetweenSurfaceAndLighting() {
        var camera=BodyPreviewCamera()
        camera.drag(x:65,y:-53)
        let basis=camera.basis
        let normal=Vector(0.2,0.6,0.8),source=Vector(-0.3,0.1,0.5)
        XCTAssertEqual(norm(basis.project(normal)),norm(normal),accuracy:1e-12)
        XCTAssertEqual(dot(basis.project(normal),basis.project(source)),dot(normal,source),accuracy:1e-12)
        XCTAssertLessThan(norm(cross(basis.right,basis.up)-basis.towardObserver),1e-12)
    }

    func testBothPolesAndWrappedYawRemainReachable() {
        var camera=BodyPreviewCamera()
        camera.drag(x:1_000,y:1_000)
        XCTAssertEqual(camera.pitch,.pi/2)
        XCTAssertLessThan(abs(camera.yaw),2 * .pi)
        XCTAssertEqual(camera.basis.project(Vector(0,0,1)).z,1,accuracy:1e-12)
        camera.drag(x:0,y:-1_000)
        XCTAssertEqual(camera.pitch,-.pi/2)
        XCTAssertEqual(camera.basis.project(Vector(0,0,-1)).z,1,accuracy:1e-12)
        let saved=camera
        camera.drag(x:.infinity,y:0)
        XCTAssertEqual(camera,saved)
    }

    func testSwipeOutsideTheModelStillBelongsToTheCard() {
        XCTAssertTrue(BodyPreviewCamera.acceptsTouch(x:180,y:150,width:360,height:300))
        XCTAssertTrue(BodyPreviewCamera.acceptsTouch(x:95,y:150,width:360,height:300))
        XCTAssertFalse(BodyPreviewCamera.acceptsTouch(x:10,y:150,width:360,height:300))
        XCTAssertFalse(BodyPreviewCamera.acceptsTouch(x:180,y:15,width:360,height:300))
        XCTAssertFalse(BodyPreviewCamera.acceptsTouch(x:0,y:0,width:0,height:0))
    }
}
