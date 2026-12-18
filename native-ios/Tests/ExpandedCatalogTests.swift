import Foundation
import XCTest
@testable import AphelionPhysics

final class ExpandedCatalogTests: XCTestCase {
    private var native:URL {
        URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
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
        let tracks=try SpacecraftEphemeris.load(native.deletingLastPathComponent().appendingPathComponent("ephemerides/spacecraft.json"))
        let day=9847.5
        let model=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:tracks,day:day,evidence:evidence)
        let outside=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:tracks,day:0,evidence:evidence)
        for id in ["europaclipper","psychecraft","lucy","juice"] {
            let track=try XCTUnwrap(tracks.tracks[id])
            let range=try XCTUnwrap(track.dayRange)
            XCTAssertEqual(track.step,1)
            XCTAssertEqual(evidence.bodies[id]?[.startJD]?.value,range.lowerBound+2451545)
            XCTAssertEqual(evidence.bodies[id]?[.endJD]?.value,range.upperBound+2451545)
            XCTAssertEqual(model.positions[id],try XCTUnwrap(track.position(at:day)))
            XCTAssertNil(outside.positions[id])
            XCTAssertNil(outside.mapOrbit(for:id))
        }
    }
}
