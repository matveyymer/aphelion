import XCTest
@testable import AphelionPhysics

final class ProceduralAppearanceTests: XCTestCase {
    private func bodies() throws -> [String:Catalog.Body] {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        return Dictionary(uniqueKeysWithValues:catalog.objects.map{($0.id,$0)})
    }

    func testProceduralAtlasRoutingAndTemperaturePriors() throws {
        let b=try bodies()
        func get(_ id: String) throws -> ProceduralAppearance {
            ProceduralAppearance.make(for:try XCTUnwrap(b[id]),fallback:SIMD3(repeating:0.63))
        }
        XCTAssertFalse(try get("earth").excludesAtlas)
        let sun=try get("sun")
        XCTAssertEqual(sun.kind,.star)
        XCTAssertTrue(sun.excludesAtlas)
        XCTAssertGreaterThan(sun.traits.x,0)
        XCTAssertGreaterThan(sun.traits.y,0)
        XCTAssertNotNil(sun.tint)
        let prox=try get("proximab"), hot=try get("c55e"), gas=try get("p51b")
        XCTAssertTrue(prox.excludesAtlas)
        XCTAssertTrue(gas.excludesAtlas)
        XCTAssertEqual(prox.kind,.exoRock)
        XCTAssertEqual(hot.kind,.exoRock)
        XCTAssertEqual(gas.kind,.exoGiant)
        XCTAssertGreaterThan(hot.thermal,gas.thermal)
        XCTAssertGreaterThan(gas.thermal,prox.thermal)
        XCTAssertEqual(try get("tce").thermal,0)
        XCTAssertEqual(try get("proximab").seed,prox.seed)
        XCTAssertNotEqual(try get("proximad").seed,prox.seed)
    }

    func testEnvelopeProfilesAreDistinctAndKeepColorsAndLimbFinite() throws {
        let b=try bodies()
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let pack=try BodyEvidence.load(root.appendingPathComponent("Resources/body-evidence.json"))
        func get(_ id: String) throws -> ProceduralAppearance {
            ProceduralAppearance.make(for:try XCTUnwrap(b[id]),fallback:SIMD3(repeating:0.65),evidence:pack.bodies[id])
        }
        let cold=try get("lalc"), neptune=try get("g876e"), wideCatalogPlaceholder=try get("c55c")
        let massive=try get("betapicb"), hot=try get("p51b"), rock=try get("c55e")
        for small in [cold,neptune,wideCatalogPlaceholder] {
            XCTAssertEqual(small.kind,.exoNeptune)
            XCTAssertTrue(small.excludesAtlas)
            XCTAssertTrue(small.kind.hasExoplanetEnvelope)
            let haze=try XCTUnwrap(small.envelopeAtmosphere)
            XCTAssertGreaterThan(haze.w,try XCTUnwrap(massive.envelopeAtmosphere).w)
            XCTAssertTrue([haze.x,haze.y,haze.z,haze.w].allSatisfy { $0.isFinite && $0>0 })
        }
        XCTAssertEqual(massive.kind,.exoGiant)
        XCTAssertEqual(hot.kind,.exoGiant)
        XCTAssertEqual(massive.traits.z,ProceduralAppearance.bandMultiplier(rotation:0.375))
        XCTAssertEqual(rock.kind,.exoRock)
        XCTAssertNil(rock.envelopeAtmosphere)
        XCTAssertEqual(ProceduralAppearance.Kind.exoNeptune.rawValue,9)
    }

    func testRenderRegimesSeparateCloudStructureFromSurfaceAndIrradiation() throws {
        let b=try bodies()
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let evidence=try BodyEvidence.load(root.appendingPathComponent("Resources/body-evidence.json"))
        func get(_ id:String) throws -> ProceduralAppearance {
            let body=try XCTUnwrap(b[id])
            return ProceduralAppearance.make(for:body,fallback:SIMD3(repeating:0.64),evidence:evidence.bodies[id])
        }
        let cases:[(String,ProceduralAppearance.Style)]=[
            ("lalc",.subNeptune),("g876e",.subNeptune),("c55c",.neptune),
            ("p51b",.irradiated),("betapicb",.youngGiant),("eriB",.banded),
            ("t1h",.frost),("tce",.fractured),("g876d",.baked),("c55e",.lava),
            ("phobos",.rubble)
        ]
        for (id,style) in cases { XCTAssertEqual(try get(id).style,style,id) }
        XCTAssertGreaterThan(try get("lalc").thermal,0)
        XCTAssertEqual(try get("tce").thermal,0)
        XCTAssertEqual(try get("tce").traits.z,0)
        XCTAssertGreaterThan(try XCTUnwrap(get("g876e").envelopeAtmosphere).w,
                             try XCTUnwrap(get("c55c").envelopeAtmosphere).w)
        XCTAssertFalse(try get("phobos").excludesAtlas)
        XCTAssertFalse(try get("earth").excludesAtlas)
        XCTAssertEqual(try get("sun").style,.plain)
    }

    func testIcySurfaceFamiliesKeepObservedAtlasAvailable() throws {
        let b=try bodies()
        func get(_ id:String) throws -> ProceduralAppearance {
            .make(for:try XCTUnwrap(b[id]),fallback:SIMD3(0.65,0.4,0.3))
        }
        // Red surface color does not imply a rocky TNO, and cold terrain
        // does not imply a cloud deck.
        let expected:[(String,ProceduralAppearance.Style)]=[
            ("pluto",.iceBasin),("charon",.iceHighlands),("sedna",.iceHighlands),
            ("quaoar",.iceFractures),("triton",.iceFractures),("eris",.frost),("mimas",.impacts)
        ]
        for (id,style) in expected {
            let profile=try get(id)
            XCTAssertEqual(profile.kind,.ice,id)
            XCTAssertEqual(profile.style,style,id)
            XCTAssertFalse(profile.excludesAtlas,id)
            XCTAssertEqual(profile.upperCloudOpacity,0,id)
            XCTAssertNil(profile.envelopeAtmosphere,id)
        }
        XCTAssertEqual(try get("ceres").kind,.rock)
        XCTAssertEqual(try get("ceres").style,.impacts)
        XCTAssertEqual(try get("67p").kind,.comet)
    }

    func testSelectiveUpperCloudsDoNotChangeUnknownSolidWorlds() throws {
        let b=try bodies()
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let pack=try BodyEvidence.load(root.appendingPathComponent("Resources/body-evidence.json"))
        func get(_ b:Catalog.Body) -> ProceduralAppearance {
            .make(for:b,fallback:SIMD3(repeating:0.64),evidence:pack.bodies[b.id])
        }
        let sub=get(try XCTUnwrap(b["lalc"])), neptune=get(try XCTUnwrap(b["c55c"]))
        XCTAssertGreaterThan(sub.upperCloudOpacity,neptune.upperCloudOpacity)
        XCTAssertGreaterThan(neptune.upperCloudOpacity,0)
        XCTAssertEqual(get(try XCTUnwrap(b["p51b"])).upperCloudOpacity,0)
        let solids=b.values.filter{$0.category=="exo"}.map(get).filter{$0.kind == .exoRock}
        XCTAssertGreaterThanOrEqual(Set(solids.map{$0.style.rawValue}).count,6)
        XCTAssertTrue(solids.filter{$0.style != .terrestrialScenario}.allSatisfy{$0.upperCloudOpacity==0 && $0.envelopeAtmosphere==nil})
        XCTAssertTrue(solids.filter{$0.style == .terrestrialScenario}.allSatisfy{$0.upperCloudOpacity>0 && $0.envelopeAtmosphere != nil})
    }

    func testStellarKindsAndHostLightDifferFromTheSun() throws {
        let b=try bodies()
        func get(_ id: String) throws -> ProceduralAppearance {
            ProceduralAppearance.make(for:try XCTUnwrap(b[id]),fallback:SIMD3(repeating:0.63))
        }
        let cool=try get("proxima"), blue=try get("sirius")
        XCTAssertEqual(cool.kind,.star)
        XCTAssertTrue(cool.excludesAtlas)
        XCTAssertEqual(try get("sirb").kind,.whiteDwarf)
        XCTAssertEqual(try get("luhman").kind,.brownDwarf)
        XCTAssertGreaterThan(try XCTUnwrap(cool.tint).x,try XCTUnwrap(cool.tint).z)
        XCTAssertGreaterThan(try XCTUnwrap(blue.tint).z,try XCTUnwrap(blue.tint).x)
        let light=ProceduralAppearance.illuminationTint(for:b["proxima"])
        XCTAssertGreaterThan(light.x,light.z)
        XCTAssertEqual(ProceduralAppearance.illuminationTint(for:b["sun"]),SIMD3(repeating:1))
    }

    func testPlanckTintAndRotationPriors() {
        let cool=ProceduralAppearance.blackbodyTint(kelvin:3000)
        let hot=ProceduralAppearance.blackbodyTint(kelvin:12000)
        let solar=ProceduralAppearance.blackbodyTint(kelvin:5772)
        XCTAssertGreaterThan(cool.x,cool.z)
        XCTAssertGreaterThan(hot.z,hot.x)
        XCTAssertEqual(solar,SIMD3<Float>(repeating:1))
        XCTAssertEqual(ProceduralAppearance.bandMultiplier(rotation:nil),1)
        XCTAssertEqual(ProceduralAppearance.bandMultiplier(rotation:Double.nan),1)
        XCTAssertGreaterThan(ProceduralAppearance.bandMultiplier(rotation:0.3),
                             ProceduralAppearance.bandMultiplier(rotation:3))
        XCTAssertEqual(ProceduralAppearance.bandMultiplier(rotation:-0.3),
                       ProceduralAppearance.bandMultiplier(rotation:0.3))
    }

    func testCompactnessAndLavaHypotheses() throws {
        let c=299792.458
        let gm=0.42*12*c*c/2
        XCTAssertEqual(ProceduralAppearance.compactness(gm:gm,radius:12,radio:false),0.42,accuracy:1e-6)
        XCTAssertEqual(ProceduralAppearance.compactness(gm:nil,radius:12,radio:false),0.34,accuracy:1e-6)
        XCTAssertEqual(ProceduralAppearance.compactness(gm:gm,radius:0,radio:true),0.36,accuracy:1e-6)
        let b=try bodies()
        let color=SIMD3<Float>(repeating:0.63)
        let lava=ProceduralAppearance.make(for:try XCTUnwrap(b["c55e"]),fallback:color)
        let rocky=ProceduralAppearance.make(for:try XCTUnwrap(b["proximab"]),fallback:color)
        let pulsar=ProceduralAppearance.make(for:try XCTUnwrap(b["psrj0108"]),fallback:color)
        XCTAssertEqual(lava.kind,.exoRock)
        XCTAssertEqual(lava.traits.z,1)
        XCTAssertEqual(rocky.style,.terrestrialScenario)
        XCTAssertTrue((0.42...0.79).contains(rocky.traits.z))
        XCTAssertEqual(pulsar.kind,.compact)
        XCTAssertGreaterThan(pulsar.thermal,0)
        let profiles=b.values.map{ProceduralAppearance.make(for:$0,fallback:color)}
        XCTAssertTrue(profiles.allSatisfy{$0.seed>=0 && $0.seed<1 && $0.thermal.isFinite})
    }

    func testMagneticSweepHasFixedSpinAxis() {
        for radio in [false,true] {
            let period=radio ? 0.808:7.055, spin=Pulsar.spinAxis(radio:radio)
            XCTAssertEqual(norm(spin),1,accuracy:1e-12)
            let initial=dot(spin,Pulsar.axis(seconds:0,period:period,radio:radio))
            for frame in 0..<60 {
                let value=Pulsar.axis(seconds:Double(frame)*period/60.0,period:period,radio:radio)
                XCTAssertEqual(dot(spin,value),initial,accuracy:1e-12)
            }
        }
    }
}
