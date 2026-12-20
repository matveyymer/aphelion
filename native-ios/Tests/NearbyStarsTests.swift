import Foundation
import XCTest
@testable import AphelionPhysics

final class NearbyStarsTests:XCTestCase {
    private var native:URL {
        URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    func testBundledAstrometricCatalog() throws {
        let pack=try NearbyStarCatalog.load(native.appendingPathComponent("Resources/nearby-stars.json"))
        XCTAssertGreaterThan(pack.objects.count,5500)
        XCTAssertTrue(pack.objects.contains{$0.g == nil},"Faint infrared sources should not be omitted")
        XCTAssertTrue(pack.objects.contains{$0.n.hasPrefix("GJ ")})
        XCTAssertFalse(pack.objects.contains{$0.n == "GJ 251" || $0.n == "GJ 887"})
    }

    func testV3101OrbitAndCandidateClassification() throws {
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        let evidence=try BodyEvidence.load(native.appendingPathComponent("Resources/body-evidence.json"))
        let bodies=Dictionary(uniqueKeysWithValues:catalog.objects.map{($0.id,$0)})
        let anchor=try XCTUnwrap(vector(bodies[V3101Binary.primary]?.position))
        XCTAssertEqual(norm(anchor)/206264.80624709636,108.3,accuracy:0.001)
        let epoch=9820.831
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:epoch,evidence:evidence)
        let a=try XCTUnwrap(u.positions[V3101Binary.primary])
        let b=try XCTUnwrap(u.positions[V3101Binary.donor])
        XCTAssertEqual(norm(a-b),V3101Binary.orbitalSeparation,accuracy:1e-7)
        let barycenter=(V3101Binary.primaryMass*a+V3101Binary.donorMass*b)/(V3101Binary.primaryMass+V3101Binary.donorMass)
        XCTAssertLessThan(norm(barycenter-anchor),1e-7)
        XCTAssertEqual(evidence.bodies["gj887f"]?.status,.candidate)
        XCTAssertEqual(u.bodyOrbitSetup(for:"gj887f")?.gmKm3S2,0)
        XCTAssertEqual(bodies["gj887f"]?.parent,"lacaille")
        XCTAssertEqual(evidence.bodies["gj251c"]?.status,.crossMatched)
    }
}
