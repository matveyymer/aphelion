import XCTest
@testable import AphelionPhysics

final class SkyARFrameTests: XCTestCase {
    func testCameraZoomUsesCenteredCropAndRoundTrips() {
        XCTAssertEqual(SkyARZoom(1).display(0.65),0.65)
        XCTAssertEqual(SkyARZoom(2).display(0.5),0.5)
        XCTAssertEqual(SkyARZoom(2).display(0.2),-0.1,accuracy:1e-12)
        for factor in [1.0,1.5,2.0] {
            let zoom=SkyARZoom(factor)
            for coord in [0.25,0.45,0.65,0.75] {
                XCTAssertEqual(zoom.source(zoom.display(coord)),coord,accuracy:1e-12)
            }
        }
        XCTAssertEqual(SkyARZoom(2).source(0),0.25)
        XCTAssertEqual(SkyARZoom(2).source(1),0.75)
        XCTAssertEqual(SkyARZoom(0).factor,1)
        XCTAssertEqual(SkyARZoom(3).factor,2)
        XCTAssertEqual(SkyARZoom(.nan).factor,1)
    }

    func testAccessWord() {
        XCTAssertTrue(SkyARFrame.accepts(" aurora\n"))
        XCTAssertFalse(SkyARFrame.accepts("AURORA 2"))
    }
    func testEastUpAndNorthAtJ2000() {
        let utc=Date(timeIntervalSince1970:946728000)
        // Offset the Greenwich sidereal angle to make RA zero the equatorial zenith.
        let f=SkyARFrame(latitude:0,longitude:79.53938163,altitudeMeters:0,utc:utc)
        let zenith=f.world(SkyCoordinates.ecliptic(Vector(1,0,0)))
        let east=f.world(SkyCoordinates.ecliptic(Vector(0,1,0)))
        let north=f.world(SkyCoordinates.ecliptic(Vector(0,0,1)))
        XCTAssertLessThan(norm(zenith-Vector(0,1,0)),1e-10)
        XCTAssertLessThan(norm(east-Vector(1,0,0)),1e-10)
        XCTAssertLessThan(norm(north-Vector(0,0,-1)),1e-10)
    }
    func testFrameRoundTripAndLunarParallax() throws {
        let f=SkyARFrame(latitude:44,longitude:65,altitudeMeters:100,
                         utc:Date(timeIntervalSince1970:1_797_500_000))
        let v=Vector(0.2,-0.3,0.4)
        XCTAssertLessThan(norm(f.ecliptic(f.world(v))-v),1e-12)
        let moon=f.ecliptic(Vector(384400/149597870.7,0,0))
        let direction=try XCTUnwrap(f.direction(to:moon,fromEarth:Vector(0,0,0)))
        XCTAssertLessThan(direction.y,-0.016)
        XCTAssertGreaterThan(direction.y,-0.017)
    }
}
