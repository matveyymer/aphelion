import Foundation
import XCTest
@testable import AphelionPhysics

final class MissionMediaLinkTests:XCTestCase {
    func testEveryBundledTelescopeHasAnOfficialPublicArchive() throws {
        let native=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        let telescopes=catalog.objects.filter{$0.category=="scope"}
        XCTAssertFalse(telescopes.isEmpty)
        for telescope in telescopes {
            let links=MissionMediaLink.sources(for:telescope.id)
            XCTAssertTrue(links.contains{$0.kind == .archive},telescope.id)
            XCTAssertFalse(links.contains{$0.kind == .live},telescope.id)
            XCTAssertTrue(links.allSatisfy{$0.url.scheme == "https" && !$0.provider.isEmpty})
            XCTAssertEqual(Set(links.map(\.id)).count,links.count)
        }
    }

    func testScienceImagesAreSeparateFromDataArchivesAndHardwareGallery() throws {
        let native=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        let hardware=try BodyGallery.load(native.appendingPathComponent("App/body-gallery.json"))
        for telescope in catalog.objects where telescope.category=="scope" {
            let links=MissionMediaLink.sources(for:telescope.id)
            XCTAssertTrue(links.contains{$0.kind == .gallery || $0.kind == .latest || $0.kind == .image},telescope.id)
            XCTAssertTrue(links.allSatisfy { link in !hardware.photos(for:telescope.id).contains{$0.source==link.url} })
        }
        for id in ["tiangong","mro","bepi-mpo","parker","voyager1","voyager2","pioneer10","pioneer11",
                   "newhorizons","europaclipper","psychecraft","lucy","juice"] {
            XCTAssertTrue(MissionMediaLink.sources(for:id).contains{$0.kind == .gallery || $0.kind == .image},id)
        }
    }

    func testISSFeedAndRecentlyPublishedStillImagesAreDifferent() {
        XCTAssertTrue(MissionMediaLink.sources(for:"iss").contains{$0.kind == .live})
        XCTAssertTrue(MissionMediaLink.sources(for:"soho").contains{$0.kind == .latest})
        XCTAssertTrue(MissionMediaLink.sources(for:"mars").isEmpty)
    }
}
