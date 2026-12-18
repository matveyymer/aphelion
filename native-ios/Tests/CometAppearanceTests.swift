import XCTest
@testable import AphelionPhysics

final class CometAppearanceTests: XCTestCase {
    func testCatalogueCometsUseStableNucleusPriorsAndOnly67PUsesTwoLobes() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let comets=catalog.objects.filter { $0.category=="comet" }
        XCTAssertEqual(comets.count,6)
        let materialCodes=comets.map { ProceduralAppearance.make(for:$0,fallback:SIMD3(repeating:0.9)) }
        XCTAssertTrue(materialCodes.allSatisfy { $0.kind == .comet && !$0.excludesAtlas })
        XCTAssertEqual(Set(materialCodes.map(\.seed)).count,comets.count)
        for (body,material) in zip(comets,materialCodes) {
            XCTAssertEqual(material.traits.w,body.id=="67p" ? 1:0)
            XCTAssertTrue((0.59...0.89).contains(material.traits.x))
            XCTAssertTrue((0.58...0.80).contains(material.traits.y))
            XCTAssertTrue((0.15...0.47).contains(material.traits.z))
        }
    }

    func testIllustrativeComaFadesMonotonicallyAwayFromSun() {
        let strengths=[0.5,1.0,1.5,2.0,3.0,4.0,8.0].map { CometAppearance.comaStrength(heliocentricAU:$0) }
        XCTAssertEqual(strengths.first,1)
        XCTAssertEqual(strengths.last,0)
        for (near,far) in zip(strengths,strengths.dropFirst()) { XCTAssertGreaterThanOrEqual(near,far) }
        XCTAssertGreaterThan(strengths[2],strengths[4])
        for invalid in [Double.nan,.infinity,0,-2] {
            XCTAssertEqual(CometAppearance.comaStrength(heliocentricAU:invalid),0)
        }
        let sample=["sun":Vector(8,4,2),"67p":Vector(10,4,2)]
        XCTAssertEqual(CometAppearance.comaStrength(id:"67p",positions:sample),strengths[3])
        XCTAssertEqual(CometAppearance.comaStrength(id:"67p",positions:["67p":Vector(1,0,0)]),0)
    }
}
