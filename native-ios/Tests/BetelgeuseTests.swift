import Foundation
import XCTest
@testable import AphelionPhysics

final class BetelgeuseTests: XCTestCase {
    func testCatalogPositionEvidenceAndAliases() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog = try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let evidence = try BodyEvidence.load(root.appendingPathComponent("Resources/body-evidence.json"))
        let body = try XCTUnwrap(catalog.byID["betelgeuse"])
        let position = try XCTUnwrap(vector(body.position))
        let equatorial = SkyCoordinates.equatorial(position / norm(position))
        XCTAssertEqual(atan2(equatorial.y,equatorial.x)*180/Double.pi,88.792939,accuracy:1e-7)
        XCTAssertEqual(asin(equatorial.z)*180/Double.pi,7.407064,accuracy:1e-7)
        XCTAssertEqual(norm(position)/206264.80624709636,168,accuracy:1e-7)
        let record = try XCTUnwrap(evidence.bodies[body.id])
        XCTAssertEqual(record[.distancePC]?.kind,.estimate)
        XCTAssertEqual(record[.radiusSolar]?.value,764)
        XCTAssertNil(record[.massSolar])
        XCTAssertEqual(catalog.starMotion[body.id]?.last,0)
        let search = CatalogSearchIndex(objects:catalog.objects,evidence:evidence)
        for term in ["Бетельгейзе","Betelgeuse","Alpha Orionis","HD 39801"] {
            XCTAssertTrue(search.results(for:term).contains { $0.id==body.id })
        }
    }
}
