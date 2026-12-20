import Foundation
import XCTest
@testable import AphelionPhysics

final class ExpandedCatalogTests: XCTestCase {
    private var native:URL {
        URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    func testNebulaCentersStayInCatalogWithoutBodiesForGravity() throws {
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        let universe=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0)
        let nebulae=catalog.objects.filter { $0.category=="nebula" }
        XCTAssertEqual(Set(nebulae.map(\.id)),Set(NebulaCatalog.records.keys))
        XCTAssertEqual(nebulae.count,4)
        for body in nebulae {
            let record=try XCTUnwrap(NebulaCatalog.records[body.id])
            let position=try XCTUnwrap(universe.positions[body.id])
            XCTAssertEqual(norm(position)/63_241.077,record.distanceLY,accuracy:1e-7)
            XCTAssertLessThan(record.renderRadiusLY,record.distanceLY*0.05)
            XCTAssertEqual(body.relativeGM,0)
            XCTAssertNil(body.radius)
            XCTAssertNil(universe.mapOrbit(for:body.id))
            XCTAssertEqual(URL(string:record.imagePage)?.host,"science.nasa.gov")
            XCTAssertEqual(URL(string:record.imagePreview)?.host,"science.nasa.gov")
        }
    }

    func testCandidateOrbitsDoNotGravitateAndConfirmedPlanetsHaveTheCorrectHosts() throws {
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        let evidence=try BodyEvidence.load(native.appendingPathComponent("Resources/body-evidence.json"))
        let bodies=Dictionary(uniqueKeysWithValues:catalog.objects.map { ($0.id,$0) })
        let universe=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:evidence)
        for (id,host) in [("proximac","proxima"),("acAb","acA"),("s2398Bb","struve2398b")] {
            XCTAssertEqual(bodies[id]?.parent,host)
            XCTAssertEqual(evidence.bodies[id]?.status,.candidate)
            XCTAssertEqual(try XCTUnwrap(universe.bodyOrbitSetup(for:id)).gmKm3S2,0)
            XCTAssertNotNil(universe.positions[id])
        }
        for (id,host) in [("s2398Bc","struve2398b"),("c55Bb","cnc55B"),("c55Bc","cnc55B")] {
            XCTAssertEqual(bodies[id]?.parent,host)
            XCTAssertEqual(evidence.bodies[id]?.status,.crossMatched)
            XCTAssertTrue(try XCTUnwrap(universe.bodyOrbitSetup(for:id)).minimumMass)
            XCTAssertNotNil(universe.positions[id])
        }
        let secondary=try XCTUnwrap(universe.positions["struve2398b"])
        let primary=try XCTUnwrap(universe.positions["struve2398"])
        XCTAssertEqual(norm(secondary-primary),65,accuracy:0.01)
        for id in ["cheops","xmmnewton"] {
            XCTAssertEqual(evidence.bodies[id]?.status,.spacecraftModel)
            XCTAssertEqual(try XCTUnwrap(universe.bodyOrbitSetup(for:id)).gmKm3S2,0)
        }
    }

    func testNewHorizonsEntriesUseOnlyBundledCoverage() throws {
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        let evidence=try BodyEvidence.load(native.appendingPathComponent("Resources/body-evidence.json"))
        let path=native.deletingLastPathComponent().appendingPathComponent("ephemerides")
        let baseline=try SpacecraftEphemeris.load(path.appendingPathComponent("spacecraft.json"))
        let science=try SpacecraftEphemeris.load(path.appendingPathComponent("science-missions.json"))
        let orbiters=try SpacecraftEphemeris.load(path.appendingPathComponent("mercury-orbiters.json"))
        let tracks=baseline.merging(science).merging(orbiters)
        let day=9849.75
        let model=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:tracks,day:day,evidence:evidence)
        let outside=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:tracks,day:0,evidence:evidence)
        for id in ["europaclipper","psychecraft","lucy","juice","hera","osirisapex","hayabusa2","bepi-mpo","bepi-mio"] {
            let track=try XCTUnwrap(tracks.tracks[id])
            let range=try XCTUnwrap(track.dayRange)
            XCTAssertEqual(try XCTUnwrap(evidence.bodies[id]?[.startJD]?.value),range.lowerBound+2451545,accuracy:1e-8)
            XCTAssertEqual(try XCTUnwrap(evidence.bodies[id]?[.endJD]?.value),range.upperBound+2451545,accuracy:1e-8)
            let position=try XCTUnwrap(track.position(at:day))
            let host=track.centerBody.flatMap { model.positions[$0] } ?? .zero
            XCTAssertEqual(model.positions[id],position+host)
            XCTAssertNil(track.position(at:range.upperBound+0.01))
            XCTAssertNil(outside.positions[id])
            XCTAssertNil(outside.mapOrbit(for:id))
        }
        XCTAssertGreaterThan(try XCTUnwrap(tracks.tracks["europaclipper"]?.dayRange?.upperBound),11055)
        XCTAssertGreaterThan(try XCTUnwrap(tracks.tracks["juice"]?.dayRange?.upperBound),11500)
        let mercury=try XCTUnwrap(model.positions["mercury"])
        let mpo=try XCTUnwrap(model.positions["bepi-mpo"])
        let mio=try XCTUnwrap(model.positions["bepi-mio"])
        XCTAssertGreaterThan(norm(mpo-mercury)*149597870.7,2439.7)
        XCTAssertGreaterThan(norm(mio-mercury)*149597870.7,2439.7)
        XCTAssertGreaterThan(norm(mpo-mio)*149597870.7,100)
    }
}
