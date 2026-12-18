import Foundation
import XCTest
@testable import AphelionPhysics

final class OrbitMapPathTests:XCTestCase {
    func testAnchorsCurrentAnomalyRatherThanNearestFixedSample() throws {
        let ellipse=try XCTUnwrap(OsculatingOrbit(position:Vector(0.8,0,0),velocity:Vector(0,sqrt(1.5),0),gm:1,origin:.zero))
        let point=ellipse.point(0.021)
        let route=try XCTUnwrap(OrbitMapPath(ellipse:ellipse,relativePosition:point,displayedPosition:point))
        XCTAssertEqual(route.offset(at:0),.zero)
        // 180 samples did not include the current anomaly.
        XCTAssertFalse(ellipse.points(count:180).contains(point))
        let center=SIMD2(195.0,425.0)
        for side in [false,true] {
            let lines=route.segments(origin:point,center:center,size:center*2,zoom:1e10,side:side)
            XCTAssertTrue(lines.contains { $0.a==center || $0.b==center })
            XCTAssertTrue(lines.allSatisfy { $0.errorBound<=0.15 })
        }
        XCTAssertNil(OrbitMapPath(ellipse:ellipse,relativePosition:point,displayedPosition:point+Vector(0,0.01,0)))
    }

    func testLalandeAndEveryLiveOrbitMeetTheMarkerInBothViewsAtMaximumZoom() throws {
        let native=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let resources=native.appendingPathComponent("Resources")
        let ephem=native.deletingLastPathComponent().appendingPathComponent("ephemerides")
        let catalog=try Catalog.load(resources.appendingPathComponent("catalog.json"))
        let evidence=try BodyEvidence.load(resources.appendingPathComponent("body-evidence.json"))
        let de=try Ephemeris.load(ephem.appendingPathComponent("de.json"))
        let lunar=try LunarEphemeris(url:ephem.appendingPathComponent("moon.bin"))
        let craft=try SpacecraftEphemeris.load(ephem.appendingPathComponent("spacecraft.json"))
        let date=try XCTUnwrap(ISO8601DateFormatter().date(from:"2026-12-13T04:13:32Z"))
        let model=try Universe.create(catalog:catalog,ephemeris:de,lunar:lunar,craft:craft,
                                      day:AstronomicalTime.tdbDays(date),evidence:evidence)
        let candidates=catalog.objects.compactMap { body in model.mapOrbit(for:body.id).map { (body.id,$0) } }
        XCTAssertGreaterThan(candidates.count,65)
        for id in ["lalc","venus","earth","moon","titan","proximab"] {
            XCTAssertTrue(candidates.contains { $0.0==id },id)
        }
        for (id,route) in candidates {
            let p=try XCTUnwrap(model.positions[id])
            let center=SIMD2(196.75,426.5)
            for side in [false,true] {
                let lines=route.segments(origin:p,center:center,size:center*2,zoom:1e10,side:side)
                XCTAssertTrue(lines.contains { $0.a==center || $0.b==center },id)
                XCTAssertTrue(lines.allSatisfy { $0.errorBound<=0.15 },id)
            }
        }
        for (id,track) in craft.tracks where track.position(at:model.day) != nil {
            XCTAssertNil(model.mapOrbit(for:id),id)
        }
    }

    func testVisibleArcSurvivesCullingWithEndpointsOffscreen() throws {
        let ellipse=try XCTUnwrap(OsculatingOrbit(position:Vector(1,0,0),velocity:Vector(0,1,0),gm:1,origin:.zero))
        let path=try XCTUnwrap(OrbitMapPath(ellipse:ellipse,relativePosition:Vector(1,0,0),displayedPosition:Vector(1,0,0)))
        // A viewport centred on an arc a quarter revolution from the anchor.
        // Neither half-arc has a visible endpoint.
        let center=SIMD2(100.0,100.0)
        let visible=path.segments(origin:Vector(0,1,0),center:center,size:center*2,zoom:1e8,side:false)
        XCTAssertFalse(visible.isEmpty)
        XCTAssertTrue(visible.allSatisfy { $0.errorBound<=0.15 })
        XCTAssertTrue(path.segments(origin:Vector(3,3,0),center:center,size:center*2,zoom:1e8,side:false).isEmpty)
    }
}
