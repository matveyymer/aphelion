import Foundation
import XCTest
@testable import AphelionPhysics

final class BodyGalleryTests: XCTestCase {
    private var nativeRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    func testCuratedGalleryUsesKnownBodiesAndSeparatesImageryTypes() throws {
        let gallery = try BodyGallery.load(nativeRoot.appendingPathComponent("App/body-gallery.json"))
        let catalog = try Catalog.load(nativeRoot.appendingPathComponent("Resources/catalog.json"))
        XCTAssertTrue(Set(gallery.bodies.keys).isSubset(of: Set(catalog.objects.map(\.id))))
        XCTAssertTrue(gallery.photos(for: "titan").contains { $0.kind == .surface && $0.image != nil })
        XCTAssertTrue(gallery.photos(for: "venus").contains { $0.kind == .radar && $0.image != nil })
        XCTAssertTrue(gallery.photos(for: "jupiter").contains { $0.kind == .clouds && $0.image != nil })
        for body in catalog.objects where ["craft","scope"].contains(body.category) {
            let entries = gallery.photos(for: body.id)
            if body.id == "tiangong" {
                XCTAssertGreaterThanOrEqual(entries.filter { $0.kind == .archive }.count, 2)
                XCTAssertTrue(entries.allSatisfy { $0.image == nil })
            } else if ["cheops","xmmnewton","europaclipper","psychecraft","lucy","juice","hera","osirisapex","hayabusa2"].contains(body.id) {
                XCTAssertTrue(entries.contains { $0.kind == .archive && $0.image == nil },body.id)
            } else {
                XCTAssertGreaterThanOrEqual(entries.filter { $0.image != nil }.count, 2, body.id)
            }
        }
        for object in catalog.objects where object.category == "exo" {
            XCTAssertFalse(gallery.photos(for: object.id).contains { $0.kind == .surface })
        }
    }
}
