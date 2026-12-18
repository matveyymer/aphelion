import XCTest
@testable import AphelionPhysics

final class PlanetshineTests: XCTestCase {
    func testLambertPhaseAndDistance() throws {
        let sun=Vector(1_000_000,0,0)
        func ratio(_ x:Double,_ y:Double) throws -> Double {
            try XCTUnwrap(SurfaceGeometry.reflectedIrradiance(star:sun,reflector:.zero,
                target:Vector(x,y,0),radius:1,albedo:0.5))
        }
        let full=try ratio(10,0)
        XCTAssertEqual(full,0.005,accuracy:0.000001)
        XCTAssertEqual(try ratio(0,10)/full,1/Double.pi,accuracy:0.00001)
        XCTAssertEqual(try ratio(-10,0),0)
        XCTAssertEqual(try ratio(20,0)/full,0.25,accuracy:0.00001)
        XCTAssertNil(SurfaceGeometry.reflectedIrradiance(star:sun,reflector:.zero,target:.zero,radius:1,albedo:0.5))
        XCTAssertNil(SurfaceGeometry.reflectedIrradiance(star:sun,reflector:.zero,target:Vector(10,0,0),radius:1,albedo:.nan))
    }

    func testEveryCatalogMoonHasAReferenceReflector() throws {
        let resources=URL(fileURLWithPath:#filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Resources")
        let catalog=try Catalog.load(resources.appendingPathComponent("catalog.json"))
        let evidence=try BodyEvidence.load(resources.appendingPathComponent("body-evidence.json"))
        let moons=catalog.objects.filter { $0.category == "moon" }
        XCTAssertEqual(moons.count,56)
        for moon in moons {
            let parent=try XCTUnwrap(moon.parent)
            let orbit=try XCTUnwrap(moon.axis)
            let current=["sun":Vector.zero,parent:Vector(10,0,0),moon.id:Vector(10-orbit,0,0)]
            let back=["sun":Vector.zero,parent:Vector(10,0,0),moon.id:Vector(10+orbit,0,0)]
            let day=SurfaceGeometry.lighting(for:moon.id,catalog:catalog,positions:current,evidence:evidence)
            let night=SurfaceGeometry.lighting(for:moon.id,catalog:catalog,positions:back,evidence:evidence)
            let shine=try XCTUnwrap(day.planetshine,moon.id)
            XCTAssertGreaterThan(shine.irradianceRatio,0,moon.id)
            XCTAssertEqual(shine.direction.x,1,accuracy:1e-12,moon.id)
            XCTAssertEqual(shine.direction.y,0,accuracy:1e-12,moon.id)
            XCTAssertEqual(shine.direction.z,0,accuracy:1e-12,moon.id)
            XCTAssertNotNil(day.source,moon.id)
            XCTAssertNil(night.planetshine,moon.id)
            if moon.id == "titan" { XCTAssertEqual(shine.irradianceRatio,0.00113,accuracy:0.00002) }
            XCTAssertNil(SurfaceGeometry.lighting(for:moon.id,catalog:catalog,positions:current).planetshine)
        }
        let extraSolar=Set(catalog.objects.filter { $0.category == "exo" }.map(\.id))
        XCTAssertTrue(moons.allSatisfy { !extraSolar.contains($0.parent ?? "") })
    }

    func testAllCatalogSatellitesHaveLiveParentAndPrimaryCoordinates() throws {
        let native=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        let evidence=try BodyEvidence.load(native.appendingPathComponent("Resources/body-evidence.json"))
        let ephemeris=try Ephemeris.load(native.deletingLastPathComponent().appendingPathComponent("ephemerides/de.json"))
        let day=AstronomicalTime.tdbDays(Date(timeIntervalSince1970:1_800_000_000))
        let universe=try Universe.create(catalog:catalog,ephemeris:ephemeris,lunar:nil,craft:nil,day:day,evidence:evidence)
        let coordinates=universe.positions
        var reflected=0
        for moon in catalog.objects where moon.category=="moon" {
            XCTAssertNotNil(coordinates[moon.id],moon.id)
            XCTAssertNotNil(coordinates[moon.parent ?? ""],moon.id)
            let light=SurfaceGeometry.lighting(for:moon.id,catalog:catalog,positions:coordinates,evidence:evidence)
            XCTAssertNotNil(light.source,moon.id)
            if let planetshine=light.planetshine {
                XCTAssertTrue(planetshine.irradianceRatio.isFinite,moon.id)
                XCTAssertGreaterThan(planetshine.irradianceRatio,0,moon.id)
                reflected+=1
            }
        }
        XCTAssertGreaterThan(reflected,0)
    }

    func testSyntheticExomoonUsesItsOwnStarAndParent() throws {
        let catalogJSON = """
        {"objects":[{"id":"sun","name":"Sun","category":"star","radius":696000},
          {"id":"star","name":"Other star","category":"star","radius":510000},
          {"id":"p","name":"Planet","category":"exo","parent":"star","radius":62000},
          {"id":"m","name":"Moon","category":"moon","parent":"p","radius":2270}],
         "starMotion":{},"barycentre":[0,0,0],"poles":{},"j2":{},"referenceDay":0}
        """
        let evidenceJSON = """
        {"schema":1,"checked":"synthetic test only","sources":{"fixture":{"title":"Fixture","url":"https://example.invalid/"}},
         "bodies":{"p":{"fields":{"geometricAlbedo":{"source":"fixture","kind":"estimate","value":0.4}}}}}
        """
        let dec=JSONDecoder()
        let cat=try dec.decode(Catalog.self,from:Data(catalogJSON.utf8))
        let ev=try dec.decode(BodyEvidence.self,from:Data(evidenceJSON.utf8))
        let positions=["sun":Vector(50,0,0),"star":Vector(0,0,0),"p":Vector(3,0,0),"m":Vector(2.99,0,0)]
        XCTAssertEqual(Illumination.source(for:"m",catalog:cat),"star")
        let light=SurfaceGeometry.lighting(for:"m",catalog:cat,positions:positions,evidence:ev)
        XCTAssertLessThan(try XCTUnwrap(light.source?.position.x),0)
        XCTAssertEqual(try XCTUnwrap(light.planetshine?.direction),Vector(1,0,0))
        XCTAssertGreaterThan(try XCTUnwrap(light.planetshine?.irradianceRatio),0)
        XCTAssertNil(SurfaceGeometry.lighting(for:"p",catalog:cat,positions:positions,evidence:ev).planetshine)
    }
}
