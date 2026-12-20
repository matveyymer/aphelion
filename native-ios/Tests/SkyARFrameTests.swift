import XCTest
@testable import AphelionPhysics

final class SkyARFrameTests: XCTestCase {
    func testCameraZoomUsesCenteredCropAndRoundTrips() {
        let size=CGSize(width:400,height:800)
        let point=CGPoint(x:260,y:360)
        XCTAssertEqual(SkyARZoom(1).displayPoint(point,in:size),point)
        XCTAssertEqual(SkyARZoom(2).displayPoint(CGPoint(x:200,y:400),in:size),CGPoint(x:200,y:400))
        for factor in [1.0,1.5,2.0] {
            let zoom=SkyARZoom(factor)
            let displayed=zoom.displayPoint(point,in:size)
            XCTAssertEqual(zoom.source(Double(displayed.x/size.width)),0.65,accuracy:1e-12)
            XCTAssertEqual(zoom.source(Double(displayed.y/size.height)),0.45,accuracy:1e-12)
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
