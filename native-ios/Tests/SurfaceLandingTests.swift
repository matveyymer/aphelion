import XCTest
@testable import AphelionPhysics

final class SurfaceLandingTests: XCTestCase {
    func testOnlyKnownSolidsAreSupported() {
        for id in ["mercury","venus","earth","mars","moon","europa","titan","pluto"] {
            let profile=SurfaceLandingProfile.forBody(id:id)
            XCTAssertNotNil(profile,id)
            XCTAssertGreaterThan(profile!.radiusKM,1000)
            XCTAssertGreaterThan(profile!.reliefKM,0)
        }
        for id in ["sun","jupiter","saturn","uranus","neptune","proximab","t1e","halley","M42","unknown"] {
            XCTAssertNil(SurfaceLandingProfile.forBody(id:id),id)
        }
    }

    func testAirlessAndAtmosphericProfilesDiffer() {
        let moon=SurfaceLandingProfile.forBody(id:"moon")!, earth=SurfaceLandingProfile.forBody(id:"earth")!
        XCTAssertEqual(moon.rayleigh,.zero)
        XCTAssertEqual(moon.mie,0)
        XCTAssertEqual(moon.scaleHeightKM,0)
        XCTAssertGreaterThan(earth.rayleigh.z,earth.rayleigh.x)
        XCTAssertGreaterThan(SurfaceLandingProfile.forBody(id:"venus")!.mie,earth.mie)
        XCTAssertGreaterThan(SurfaceLandingProfile.forBody(id:"titan")!.mie,earth.mie)
    }

    func testCameraRejectsNonfiniteAndClampsToPatch() {
        var camera=SurfaceLandingCamera()
        camera.look(yawBy:.infinity,pitchBy:2)
        XCTAssertEqual(camera,SurfaceLandingCamera())
        camera.look(yawBy:100,pitchBy:4)
        XCTAssertTrue(SurfaceLandingCamera.pitchRange.contains(camera.pitch))
        XCTAssertLessThan(abs(camera.yaw),2 * .pi)
        camera.setAltitude(-9)
        XCTAssertEqual(camera.altitudeM,2)
        camera.setAltitude(Double.nan)
        XCTAssertEqual(camera.altitudeM,2)
        camera.move(forwardKM:1e6,rightKM:1e6)
        XCTAssertLessThanOrEqual(abs(camera.eastKM),15)
        XCTAssertLessThanOrEqual(abs(camera.northKM),15)
        camera.setAltitude(1e4)
        XCTAssertEqual(camera.altitudeM,1800)
    }

    func testMovementFollowsHeading() {
        var camera=SurfaceLandingCamera()
        camera.look(yawBy:-camera.yaw,pitchBy:0)
        camera.move(forwardKM:0.1)
        XCTAssertEqual(camera.eastKM,0,accuracy:1e-12)
        XCTAssertEqual(camera.northKM,0.1,accuracy:1e-12)
        camera.move(rightKM:0.2)
        XCTAssertEqual(camera.eastKM,0.2,accuracy:1e-12)
    }
}
