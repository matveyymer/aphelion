import XCTest
@testable import AphelionPhysics

final class SurfaceSignatureTests: XCTestCase {
    private func bodies() throws -> [String:Catalog.Body] {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        return Dictionary(uniqueKeysWithValues:catalog.objects.map{($0.id,$0)})
    }

    private func signature(_ body: Catalog.Body) -> SurfaceSignature {
        let appearance=ProceduralAppearance.make(for:body,fallback:SIMD3(repeating:0.65))
        return SurfaceSignature.make(for:body,appearance:appearance)
    }

    func testStableDistinctSignaturesAcrossEntireCatalog() throws {
        let bodies=try bodies()
        var seen=Set<[Float]>()
        for body in bodies.values {
            let first=signature(body)
            XCTAssertEqual(first,signature(body),body.id)
            XCTAssertTrue((0.67...1.49).contains(first.macro),body.id)
            XCTAssertTrue((0.39...1.01).contains(first.relief),body.id)
            XCTAssertTrue((0.63...1.01).contains(first.contrast),body.id)
            let shader=first.shader
            XCTAssertTrue(seen.insert([shader.x,shader.y,shader.z,shader.w]).inserted,body.id)
        }
        XCTAssertEqual(seen.count,bodies.count)
    }

    func testSolarSystemLooksVaryByMaterialNotOnlyColor() throws {
        let catalog=try bodies()
        let expected:[String:SurfaceSignature.Family] = [
            "mercury":.basins,"earth":.terrestrialWeather,"mars":.dunes,"io":.sulphur,"europa":.crevasses,
            "ganymede":.icyMosaic,"charon":.icePlates,"jupiter":.stormLanes,
            "saturn":.quietBelts,"uranus":.hazyEnvelope,"neptune":.filamentClouds,
            "67p":.cometTerraces,"halley":.cometPits,"halebopp":.cometFrost
        ]
        for (id,family) in expected {
            XCTAssertEqual(signature(try XCTUnwrap(catalog[id])).family,family,id)
        }
    }

    func testIllustrativeWeatherLayerIsEarthOnly() throws {
        let catalog=try bodies()
        XCTAssertEqual(catalog.values.filter { signature($0).family == .terrestrialWeather }.map(\.id),["earth"])
    }

    func testUnknownExoplanetsDoNotAllUseOneTerrainAndKeepUnresolvedPriors() throws {
        let worlds=try bodies().values.filter{$0.category=="exo"}
        let rocky=worlds.filter {
            ProceduralAppearance.make(for:$0,fallback:SIMD3(repeating:0.65)).kind == .exoRock
        }
        let envelope=worlds.filter {
            ProceduralAppearance.make(for:$0,fallback:SIMD3(repeating:0.65)).kind.hasExoplanetEnvelope
        }
        XCTAssertGreaterThan(Set(rocky.map{signature($0).family}).count,2)
        XCTAssertGreaterThan(Set(envelope.map{signature($0).family}).count,2)
        for body in rocky {
            let p=ProceduralAppearance.make(for:body,fallback:SIMD3(repeating:0.65))
            XCTAssertNotNil(p.tint)
            if p.style == .terrestrialScenario {
                XCTAssertNotNil(p.envelopeAtmosphere)
                XCTAssertGreaterThan(p.upperCloudOpacity,0)
            } else {
                XCTAssertNil(p.envelopeAtmosphere)
                XCTAssertEqual(p.upperCloudOpacity,0)
            }
        }
    }

    func testStellarMaterialsNeverUseGiantCloudFamilies() throws {
        let catalog=try bodies()
        let expected:[String:SurfaceSignature.Family] = [
            "sun":.solarCells,"proxima":.redDwarfCells,"barnard":.redDwarfCells,
            "trappist1":.redDwarfCells,"gj251":.redDwarfCells,"mira":.deepCells,
            "sirb":.degenerate,"luhman":.patchyDwarf,"v3101cyg-b":.patchyDwarf
        ]
        for (id,family) in expected {
            XCTAssertEqual(signature(try XCTUnwrap(catalog[id])).family,family,id)
        }
        let ordinary:[SurfaceSignature.Family]=[.solarCells,.redDwarfCells,.deepCells,.activePatches]
        for body in catalog.values {
            let look=ProceduralAppearance.make(for:body,fallback:SIMD3(repeating:0.65))
            if look.kind == .star {XCTAssertTrue(ordinary.contains(signature(body).family),body.id)}
            if look.kind.hasExoplanetEnvelope {
                XCTAssertTrue((20...26).contains(signature(body).family.rawValue),body.id)
            }
        }
    }

    func testCompactObjectsAndMapMarkersDoNotUsePlanetSurfaces() throws {
        for body in try bodies().values where body.pulsarPeriod != nil ||
            ["craft","scope","meteor"].contains(body.category) {
            XCTAssertEqual(signature(body).family,.none,body.id)
        }
    }
}
