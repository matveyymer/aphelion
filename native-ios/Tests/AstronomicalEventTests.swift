import XCTest
@testable import AphelionPhysics

final class AstronomicalEventTests:XCTestCase {
    func testEclipseDestinationKeepsCatalogMaximum() throws {
        let solar=try XCTUnwrap(EclipseEvent.all.first(where:{$0.solar}))
        let lunar=try XCTUnwrap(EclipseEvent.all.first(where:{!$0.solar}))
        XCTAssertEqual(AstronomicalEvent(solar).date,solar.date)
        XCTAssertEqual(AstronomicalEvent(solar).targetID,"earth")
        XCTAssertEqual(AstronomicalEvent(lunar).date,lunar.date)
        XCTAssertEqual(AstronomicalEvent(lunar).targetID,"moon")
    }

    func testImpactUsesAntiSolarRay() throws {
        let sun=Vector(20,0,0)
        XCTAssertEqual(try XCTUnwrap(IoShadowCalendar.impact(io:Vector(4,0,0),sun:sun)),0,accuracy:1e-12)
        XCTAssertNil(IoShadowCalendar.impact(io:Vector(-4,0,0),sun:sun))
        let offAxis=try XCTUnwrap(IoShadowCalendar.impact(io:Vector(4,1,0),sun:sun))
        XCTAssertEqual(offAxis,20/sqrt(257),accuracy:1e-12)
    }

    func testCenterSearchRefinesAndSkipsGrazes() {
        let dates=IoShadowCalendar.midpoints(from:0,days:6,radius:0.2,limit:4) { t in
            t<3 ? hypot(t-1.23456,0.05):hypot(t-4.6789,0.3)
        }
        XCTAssertEqual(dates.count,1)
        if let date=dates.first {XCTAssertEqual(date,1.23456,accuracy:0.000003)}
    }

    func testFixedViewingBasisKeepsDaySideAndAvoidsCasterAlignment() throws {
        for light in [Vector(0,-1,0),Vector(0,0,1),Vector(-2,3,-2)] {
            let basis=try XCTUnwrap(EventViewingBasis(towardLight:light))
            let point=basis.project(light)
            XCTAssertGreaterThan(point.z,0)
            XCTAssertGreaterThan(abs(point.x),0.1)
            XCTAssertEqual(norm(point),norm(light),accuracy:1e-12)
            XCTAssertEqual(dot(cross(basis.right,basis.up),basis.towardViewer),1,accuracy:1e-12)
            let projection=MapProjection(origin:.zero,size:SIMD2(400,400),center:SIMD2(200,200),
                                         scale:10,side:false,eventView:basis)
            XCTAssertEqual(projection.depth(light),point.z,accuracy:1e-12)
            XCTAssertEqual(projection.point(light).x,200+point.x*10,accuracy:1e-12)
        }
    }

    func testUpcomingIoUsesBundledOrbit() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let date=Date(timeIntervalSince1970:1797200000)
        let events=IoShadowCalendar.upcoming(from:date,catalog:catalog,ephemeris:nil)
        XCTAssertGreaterThan(events.count,4)
        XCTAssertLessThanOrEqual(events.count,7)
        XCTAssertTrue(events.allSatisfy{$0.targetID=="jupiter" && $0.date>date &&
                                       $0.date.timeIntervalSince(date)<18*86400})
        XCTAssertTrue(zip(events,events.dropFirst()).allSatisfy{$0.0.date<$0.1.date})
    }
}
