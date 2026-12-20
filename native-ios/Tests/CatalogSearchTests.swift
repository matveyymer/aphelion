import Foundation
import XCTest
@testable import AphelionPhysics

final class CatalogSearchTests: XCTestCase {
    private let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()

    func testEveryBodyCanBeFoundByItsDisplayNameInBothLanguages() throws {
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let evidence=try BodyEvidence.load(root.appendingPathComponent("Resources/body-evidence.json"))
        let englishURL=root.appendingPathComponent("App/en.lproj/Localizable.strings")
        let text=try String(contentsOf:englishURL,encoding:.utf8)
        let english=try XCTUnwrap((text as NSString).propertyListFromStringsFileFormat() as? [String:String])
        let search=CatalogSearchIndex(objects:catalog.objects,englishName:{ english[$0] ?? $0 },evidence:evidence)
        XCTAssertEqual(search.results(for:"  ").map(\.id),catalog.objects.map(\.id))
        XCTAssertEqual(catalog.byID.count,catalog.objects.count)
        for body in catalog.objects {
            let translated=english[body.name] ?? body.name
            XCTAssertNil(translated.range(of:"[А-Яа-яЁё]",options:.regularExpression),body.id)
            for title in [body.name,translated] {
                XCTAssertTrue(search.results(for:title).contains { $0.id==body.id },title)
            }
        }
        for (term,id) in [("Alpha Centauri A","acA"),("GJ251b","gj251b"),("m 42","m42"),
                          ("NGC1976","m42"),("  гЛиЗе887 ","lacaille"),("MPO","bepi-mpo")] {
            XCTAssertTrue(search.results(for:term).contains { $0.id==id },term)
        }
    }

    func testDecodingRejectsDuplicateIdentifiersAndDanglingParents() {
        let body=#"{"id":"x","category":"star","name":"X"}"#
        let orphan=#"{"id":"y","category":"moon","name":"Y","parent":"absent"}"#
        for objects in ["\(body),\(body)",orphan] {
            let data=Data("""
            {"objects":[\(objects)],"starMotion":{},"barycentre":[0,0,0],"poles":{},"j2":{},"referenceDay":0}
            """.utf8)
            XCTAssertThrowsError(try JSONDecoder().decode(Catalog.self,from:data))
        }
    }
}
