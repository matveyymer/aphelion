import XCTest
@testable import AphelionPhysics

final class PlanetArtParametersTests:XCTestCase {
    private func data() throws -> (Catalog,BodyEvidence) {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        return (try Catalog.load(root.appendingPathComponent("Resources/catalog.json")),
                try BodyEvidence.load(root.appendingPathComponent("Resources/body-evidence.json")))
    }

    func testModelRecipeIsValidatedAndNeverAcceptsNonfiniteValues() throws {
        XCTAssertNil(PlanetArtParameters(terrainScale:.nan,relief:0.8,ocean:0.6,cloud:0.5))
        XCTAssertNil(PlanetArtParameters(terrainScale:1,relief:.infinity,ocean:0.6,cloud:0.5))
        let p=try XCTUnwrap(PlanetArtParameters(terrainScale:-5,relief:10,ocean:12,cloud:-5))
        XCTAssertEqual(p.terrainScale,0.65)
        XCTAssertEqual(p.relief,1.12)
        XCTAssertEqual(p.ocean,0.79)
        XCTAssertEqual(p.cloud,0.26)
    }

    func testHabitableScenariosAreCuratedAndNeverSelectGiantsOrRefutedSignals() throws {
        let (catalog,evidence)=try data()
        func look(_ id:String) throws -> ProceduralAppearance {
            .make(for:try XCTUnwrap(catalog.byID[id]),fallback:SIMD3(repeating:0.6),
                  evidence:evidence.bodies[id])
        }
        for id in ["proximab","t1e","t1f","t1g","g1061d","tgb","tgc"] {
            let p=try look(id)
            XCTAssertEqual(p.kind,.exoRock,id)
            XCTAssertEqual(p.style,.terrestrialScenario,id)
            XCTAssertNotNil(p.envelopeAtmosphere,id)
            XCTAssertGreaterThan(p.upperCloudOpacity,0,id)
        }
        for id in ["c55f","lalc","p51b","tce","tcf","g832c","t1b","t1h","c55e","earth"] {
            let p=try look(id)
            XCTAssertNotEqual(p.style,.terrestrialScenario,id)
        }
    }

    func testArtOnlyChangesRenderingNotThermalKindOrAtlasEligibility() throws {
        let (catalog,evidence)=try data()
        let art=try XCTUnwrap(PlanetArtParameters(terrainScale:1.55,relief:0.88,ocean:0.72,cloud:0.42))
        for id in ["proximab","c55e","lalc","p51b","earth","sun"] {
            let b=try XCTUnwrap(catalog.byID[id])
            let fallback=ProceduralAppearance.make(for:b,fallback:SIMD3(repeating:0.6),evidence:evidence.bodies[id])
            let generated=ProceduralAppearance.make(for:b,fallback:SIMD3(repeating:0.6),evidence:evidence.bodies[id],art:art)
            XCTAssertEqual(generated.kind,fallback.kind,id)
            XCTAssertEqual(generated.style,fallback.style,id)
            XCTAssertEqual(generated.thermal,fallback.thermal,id)
            XCTAssertEqual(generated.seed,fallback.seed,id)
            XCTAssertEqual(generated.excludesAtlas,fallback.excludesAtlas,id)
            XCTAssertEqual(generated.traits.w,fallback.traits.w,id)
            if id=="proximab" {
                XCTAssertEqual(generated.traits.z,art.ocean)
                XCTAssertEqual(generated.upperCloudOpacity,art.cloud)
            } else {
                XCTAssertEqual(generated.traits.z,fallback.traits.z,id)
            }
        }
    }

    func testFallbackStableAndVariedWithoutAnAIModel() {
        let a=PlanetArtParameters.fallback(seed:0.2,temperature:248)
        XCTAssertEqual(a,PlanetArtParameters.fallback(seed:0.2,temperature:248))
        XCTAssertNotEqual(a,PlanetArtParameters.fallback(seed:0.8,temperature:248))
    }
}
