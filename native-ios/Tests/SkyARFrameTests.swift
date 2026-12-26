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

    func testInfiniteProjectionMatchesPreviewZoom() throws {
        let p=try XCTUnwrap(SkyARProjection.normalized(clipX:0.25,clipY:0.50,clipW:1))
        XCTAssertEqual(p.x,0.625,accuracy:1e-12)
        XCTAssertEqual(p.y,0.25,accuracy:1e-12)
        XCTAssertEqual(SkyARZoom(2).display(p.x),0.75,accuracy:1e-12)
        XCTAssertEqual(SkyARZoom(2).display(p.y),0,accuracy:1e-12)
        XCTAssertNil(SkyARProjection.normalized(clipX:0,clipY:0,clipW:-1))
        XCTAssertNil(SkyARProjection.normalized(clipX:.nan,clipY:0,clipW:1))
    }

    func testTopocentricApparentPositionInterpolatesAtFrameEpoch() throws {
        let frame=SkyARFrame(latitude:0,longitude:79.53938163,altitudeMeters:0,
                              utc:Date(timeIntervalSince1970:946728000))
        let earth=MapMotionState(position:.zero,velocity:.zero)
        let target=MapMotionState(position:frame.observer+frame.ecliptic(Vector(0,0,-1)),
                                  velocity:frame.ecliptic(Vector(0.01,0,0)))
        let first=try XCTUnwrap(frame.apparentDirection(target:target,earth:earth,
                                  daysFromSample:0,solarSystem:false,refraction:false))
        let later=try XCTUnwrap(frame.apparentDirection(target:target,earth:earth,
                                  daysFromSample:0.001,solarSystem:false,refraction:false))
        XCTAssertLessThan(norm(first-Vector(0,0,-1)),1e-10)
        XCTAssertEqual(later.x,0.00001,accuracy:1e-9)
        XCTAssertNil(frame.apparentDirection(target:target,earth:earth,daysFromSample:0.1,
                                             solarSystem:false))
    }

    func testNearHorizonRefractionPreservesAzimuth() throws {
        let nearHorizon=Vector(1,0,0)
        let apparent=SkyARFrame.standardRefraction(nearHorizon)
        let elevation=asin(apparent.y)*180/Double.pi
        XCTAssertGreaterThan(elevation,0.4)
        XCTAssertLessThan(elevation,0.6)
        XCTAssertEqual(try XCTUnwrap(SkyARFrame.heading(apparent)),90,accuracy:1e-10)
        XCTAssertNil(SkyARFrame.heading(Vector(0,1,0)))
    }
}
