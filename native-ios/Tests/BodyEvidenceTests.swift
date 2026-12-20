import Foundation
import XCTest
@testable import AphelionPhysics

final class BodyEvidenceTests: XCTestCase {
    private func resources(_ file: String) -> URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources").appendingPathComponent(file)
    }

    private func evidence() throws -> BodyEvidence {
        try BodyEvidence.load(resources("body-evidence.json"))
    }

    func testPackCoversTheCatalogAndAllKeysHaveReferences() throws {
        let pack = try evidence()
        let catalog = try Catalog.load(resources("catalog.json"))
        XCTAssertEqual(Set(pack.bodies.keys), Set(catalog.objects.map(\.id)))
        XCTAssertEqual(pack.bodies.count, catalog.objects.count)
        XCTAssertGreaterThan(pack.bodies.values.reduce(0) { $0 + $1.fields.count }, 900)
    }

    func testPlanetDayAndMassLimitsAreNotConfused() throws {
        let pack = try evidence()
        let beta = try XCTUnwrap(pack.bodies["betapicb"])
        let turn = try XCTUnwrap(beta.renderingValue(.rotationDays))
        XCTAssertEqual(turn * 24, 9, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(beta[.rotationDays]?.plus) * 24, 0.13, accuracy: 1e-8)
        let prox = try XCTUnwrap(pack.bodies["proximab"])
        XCTAssertNotNil(prox[.orbitalDays])
        XCTAssertNil(prox[.rotationDays])
        XCTAssertEqual(prox[.massEarth]?.kind, .lowerLimit)
        XCTAssertNil(prox.renderingValue(.massEarth))
        let contested = try XCTUnwrap(pack.bodies["tcg"])
        XCTAssertEqual(contested.status, .controversial)
        XCTAssertNil(contested.renderingValue(.temperatureK, allowEstimate: true))
    }

    func testOrbitAndGravitationalInputsWereNotOverwritten() throws {
        let pack = try evidence()
        let catalog = try Catalog.load(resources("catalog.json"))
        let wolf = try XCTUnwrap(catalog.objects.first { $0.id == "w1061d" })
        let published = try XCTUnwrap(pack.bodies["w1061d"])
        XCTAssertEqual(try XCTUnwrap(wolf.period), 67.27, accuracy: 1e-8)
        XCTAssertEqual(try XCTUnwrap(published[.orbitalDays]?.value), 217.21, accuracy: 1e-8)
        XCTAssertEqual(published.orbitDiscrepancy, true)
        for key in ["psrj0108", "rxj1856"] {
            let pulsar = try XCTUnwrap(pack.bodies[key])
            XCTAssertNotNil(pulsar[.pulseSeconds])
            XCTAssertNotNil(pulsar[.periodDerivative])
            XCTAssertNil(pulsar[.massSolar])
            XCTAssertNil(pulsar[.gmKm3S2])
        }
        XCTAssertEqual(pack.bodies["g832c"]?.status, .refuted)
        XCTAssertEqual(pack.bodies["tce"]?.status, .refuted)
    }

    func testEvidenceDynamicsAndConsistentMassBudget() throws {
        let pack=try evidence()
        let catalog=try Catalog.load(resources("catalog.json"))
        let bodies=Dictionary(uniqueKeysWithValues:catalog.objects.map{($0.id,$0)})
        let policy=EvidenceDynamics(evidence:pack)
        let prox=try XCTUnwrap(bodies["proximab"])
        XCTAssertEqual(policy.memberGM(prox)/Gravity.scale,1.055*398600.435,accuracy:1e-6)
        XCTAssertTrue(policy.minimumMass("proximab"))
        XCTAssertEqual(policy.memberGM(try XCTUnwrap(bodies["amalthea"]))/Gravity.scale,0.16456,accuracy:1e-10)
        XCTAssertEqual(policy.memberGM(try XCTUnwrap(bodies["styx"])),0)
        XCTAssertEqual(policy.memberGM(try XCTUnwrap(bodies["g832c"])),0)
        XCTAssertEqual(policy.memberGM(try XCTUnwrap(bodies["tcg"])),0)
        var u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        XCTAssertEqual(u.positions.count,catalog.objects.filter{$0.mode != "track"}.count)
        let i=try XCTUnwrap(u.stellarIDs.firstIndex(of:"barnard"))+1
        let local=try XCTUnwrap(u.subsystems.first{$0.host=="barnard"})
        XCTAssertEqual(local.engine.gm[0],0.162*Gravity.sun,accuracy:1e-15)
        XCTAssertEqual(u.stellar.gm[i],local.engine.gm.reduce(0,+),accuracy:1e-15)
        let earth=try XCTUnwrap(u.solarIDs.firstIndex(of:"earth"))
        XCTAssertEqual(u.solar.gm[earth],try XCTUnwrap(Gravity.gm("earth")))
        let wolf=try XCTUnwrap(u.subsystems.first{$0.host=="wolf1061"})
        let k=try XCTUnwrap(wolf.members.firstIndex{$0.id=="w1061d"})+1
        let setup = try XCTUnwrap(u.bodyOrbitSetup(for: "w1061d"))
        let seed = try XCTUnwrap(setup.circular)
        XCTAssertTrue(setup.minimumMass)
        XCTAssertEqual(seed.period,217.21,accuracy:1e-8)
        XCTAssertEqual(setup.gmKm3S2,wolf.engine.gm[k]/Gravity.scale,accuracy:1e-8)
        let probe = try XCTUnwrap(u.bodyOrbitSetup(for: "g832c"))
        XCTAssertNil(probe.circular)
        XCTAssertEqual(probe.gmKm3S2,0)
        XCTAssertFalse(probe.minimumMass)
        XCTAssertNil(u.bodyOrbitSetup(for: "sun"))
        let r=wolf.engine.positions[k]-wolf.engine.positions[0]
        let v=wolf.engine.velocities[k]-wolf.engine.velocities[0]
        XCTAssertEqual(seed.eccentricity,0.55,accuracy:1e-12)
        let state=seed.state(at:0)
        XCTAssertLessThan(norm(r-state.0),1e-10)
        XCTAssertLessThan(norm(v-state.1),1e-10)
        let mu=wolf.engine.gm[0]+wolf.engine.gm[k]
        XCTAssertEqual(dot(v,v),mu*(2/norm(r)-1/seed.radius),accuracy:1e-12)
        XCTAssertEqual(2*Double.pi*sqrt(pow(seed.radius,3)/mu),seed.period,accuracy:1e-7)
        XCTAssertTrue(u.minimumMassIDs.contains("proximab"))
        try u.advance(to:0.001)
        XCTAssertTrue(u.positions.values.allSatisfy{norm($0).isFinite})
    }

    func testSpatialOrbitsAndBinaryMasses() throws {
        let direction=Vector(1,2,3)
        let (a,b)=try XCTUnwrap(SpatialOrbit.basis(direction:direction,inclination:89.65,node:0))
        XCTAssertEqual(norm(a),1,accuracy:1e-12)
        XCTAssertEqual(norm(b),1,accuracy:1e-12)
        XCTAssertEqual(dot(a,b),0,accuracy:1e-12)
        XCTAssertEqual(dot(cross(a,b),-direction/norm(direction)),cos(89.65*Double.pi/180),accuracy:1e-12)
        let catalog=try Catalog.load(resources("catalog.json"))
        let pack=try evidence()
        var universe=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let trappist=try XCTUnwrap(universe.bodyOrbitSetup(for:"t1b")?.circular)
        XCTAssertEqual(try XCTUnwrap(trappist.inclination),89.65,accuracy:1e-10)
        XCTAssertFalse(trappist.nodeKnown)
        for (host,visual) in SpatialOrbit.binaries {
            let s=try XCTUnwrap(universe.subsystems.first{$0.host==host})
            XCTAssertEqual(s.engine.gm[1],visual.secondaryGM,accuracy:1e-15)
            XCTAssertEqual(s.engine.gm.reduce(0,+),visual.totalGM,accuracy:1e-15)
            XCTAssertLessThan(norm(s.engine.momentum()),1e-12)
            let i=try XCTUnwrap(universe.stellarIDs.firstIndex(of:host))+1
            XCTAssertEqual(universe.stellar.gm[i],visual.totalGM,accuracy:1e-15)
        }
        try universe.advance(to:0.001)
        XCTAssertEqual(universe.positions.count,catalog.objects.filter{$0.mode != "track"}.count)
        XCTAssertTrue(universe.positions.values.allSatisfy{norm($0).isFinite})
    }

    func testEllipticalStateAndExtraStarMotion() throws {
        var orbit=EvidenceDynamics.CircularModel(radius:10,period:1000,phase:0)
        orbit.eccentricity=0.3
        let (p,v)=orbit.state(at:0)
        let mu=pow(2*Double.pi/orbit.period,2)*pow(orbit.radius,3)
        XCTAssertEqual(norm(p),7,accuracy:1e-10)
        XCTAssertEqual(dot(v,v),mu*(2/7.0-1/10.0),accuracy:1e-12)
        XCTAssertEqual(norm(orbit.state(at:500).0),13,accuracy:1e-10)
        let catalog=try Catalog.load(resources("catalog.json"))
        let pack=try evidence()
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        XCTAssertTrue(u.stellarIDs.contains("fomalhaut"))
        let i=try XCTUnwrap(u.stellarIDs.firstIndex(of:"fomalhaut"))+1
        XCTAssertEqual(u.stellar.gm[i],1.92*Gravity.sun,accuracy:1e-15)
        let binary=try XCTUnwrap(u.subsystems.first{$0.host=="cyg61"})
        XCTAssertEqual(binary.engine.gm[1],0.605*Gravity.sun,accuracy:1e-15)
        let prox=try XCTUnwrap(u.subsystems.first{$0.host=="proxima"})
        XCTAssertFalse(prox.engine.externalFields.isEmpty)
    }

    func testCartographicFramesAreCameraInvariant() throws {
        for id in CartographicFrame.coefficients.keys {
            let f=try XCTUnwrap(CartographicFrame.frame(for:id,day:9820))
            XCTAssertEqual(norm(f.pole),1,accuracy:1e-12)
            XCTAssertEqual(norm(f.prime),1,accuracy:1e-12)
            XCTAssertEqual(dot(f.pole,f.prime),0,accuracy:1e-12)
            let phase=CartographicFrame.shaderPhase(axis:f.pole,prime:f.prime)
            XCTAssertLessThan(norm(CartographicFrame.referenceMeridian(axis:f.pole,angle:phase)-f.prime),1e-10)
            func side(_ v:Vector)->Vector {Vector(v.x,v.z,-v.y)}
            let sidePhase=CartographicFrame.shaderPhase(axis:side(f.pole),prime:side(f.prime))
            XCTAssertLessThan(norm(CartographicFrame.referenceMeridian(axis:side(f.pole),angle:sidePhase)-side(f.prime)),1e-10)
        }
        XCTAssertNil(CartographicFrame.frame(for:"proximab",day:0))
    }

    func testReferenceEphemerisPropagationResiduals() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let ephemeris=try Ephemeris.load(root.appendingPathComponent("ephemerides/de.json"))
        let rows=try Accuracy.residuals(ephemeris:ephemeris,index:20)
        XCTAssertEqual(rows.count,9)
        for row in rows {
            XCTAssertTrue(row.positionKm.isFinite && row.velocityKmS.isFinite)
            XCTAssertGreaterThan(row.days,0)
            print("DE440 \(row.id) \(row.days) d: \(row.positionKm) km, \(row.velocityKmS) km/s")
        }
    }

    func testCompanionLightInverseSquare() throws {
        let ratio=try XCTUnwrap(SurfaceGeometry.relativeFlux(radius:1,temperature:6000,distance:2,
                                                            primaryRadius:1,primaryTemperature:6000,primaryDistance:1))
        XCTAssertEqual(ratio,0.25,accuracy:1e-14)
        XCTAssertNil(SurfaceGeometry.relativeFlux(radius:1,temperature:0,distance:2,
                                                  primaryRadius:1,primaryTemperature:6000,primaryDistance:1))
        let catalog=try Catalog.load(resources("catalog.json"))
        let pack=try evidence()
        let universe=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let lights=SurfaceGeometry.companionLights(for:"proximab",catalog:catalog,positions:universe.positions,evidence:pack)
        XCTAssertEqual(lights.count,2)
        XCTAssertTrue(lights.allSatisfy{$0.ratio.isFinite && $0.ratio>0 && abs(norm($0.direction)-1)<1e-12})
        XCTAssertTrue(SurfaceGeometry.companionLights(for:"earth",catalog:catalog,positions:universe.positions,evidence:pack).isEmpty)
    }

    func testAllStaticStarsHaveAstrometricMotion() throws {
        let pack=try evidence()
        let catalog=try Catalog.load(resources("catalog.json"))
        var universe=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let fixed=catalog.objects.filter{$0.category=="star" && $0.mode=="static"}
        XCTAssertTrue(fixed.allSatisfy{universe.stellarIDs.contains($0.id)})
        let v=try XCTUnwrap(universe.stellarIDs.firstIndex(of:"vega"))+1
        XCTAssertEqual(universe.stellar.gm[v],2.15*Gravity.sun,accuracy:1e-15)
        for id in AdditionalStarMotion.omittedMass {
            let i=try XCTUnwrap(universe.stellarIDs.firstIndex(of:id))+1
            XCTAssertEqual(universe.stellar.gm[i],0)
            XCTAssertGreaterThan(norm(universe.stellar.velocities[i]),0)
        }
        let before=try XCTUnwrap(universe.positions["vega"])
        try universe.advance(to:0.01)
        XCTAssertGreaterThan(norm(try XCTUnwrap(universe.positions["vega"])-before),0)
        XCTAssertEqual(universe.positions.count,catalog.objects.filter{$0.mode != "track"}.count)
    }

    func testPublishedEpochAnchorsAndEccentricities() throws {
        var model=EvidenceDynamics.CircularModel(radius:1,period:100,phase:0)
        model.eccentricity=0.2;model.periapsis=0.37
        model.anchorTransit(jd:2451545)
        let (p,v)=model.state(at:0)
        XCTAssertEqual(p.x,0,accuracy:1e-12)
        XCTAssertLessThan(p.y,0)
        XCTAssertTrue(norm(v).isFinite)
        model.anchorMeanAnomaly(jd:2451545,anomaly:0)
        XCTAssertEqual(norm(model.state(at:0).0),0.8,accuracy:1e-12)
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for id in ["t1b","t1c","t1d","t1e","t1f","t1g","t1h","g876b","g876c","g876d","g876e"] {
            let setup=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertGreaterThan(setup.eccentricity,0)
            XCTAssertTrue(setup.periapsisKnown)
            XCTAssertNotNil(setup.phaseEpochJD)
        }
        XCTAssertEqual(u.positions.count,catalog.objects.filter{$0.mode != "track"}.count)
    }

    func testAdditionalPublishedOrbitsAndCircularScenarios() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for (id,e) in [("r128b",0.116),("c55e",0.05),("c55b",0.0029),("c55c",0.088),("c55f",0.063),("c55d",0.0913)] {
            let orbit=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(orbit.eccentricity,e,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(orbit.publishedEccentricity),e,accuracy:1e-12)
            let (p,v)=orbit.state(at:0)
            XCTAssertTrue(norm(p).isFinite && norm(v).isFinite)
        }
        let barnard=try XCTUnwrap(u.bodyOrbitSetup(for:"barnc")?.circular)
        XCTAssertEqual(barnard.eccentricity,0)
        XCTAssertEqual(try XCTUnwrap(barnard.publishedEccentricity),0.08,accuracy:1e-12)
        XCTAssertTrue(barnard.usesCircularScenario)
        let peg=try XCTUnwrap(u.bodyOrbitSetup(for:"p51b")?.circular)
        XCTAssertEqual(peg.eccentricity,0)
        XCTAssertEqual(try XCTUnwrap(peg.eccentricityUpperLimit),0.0063,accuracy:1e-12)
        XCTAssertEqual(try XCTUnwrap(peg.inclination),49.8,accuracy:1e-12)
        XCTAssertTrue(peg.inclinationKnown)
        XCTAssertNotNil(peg.phaseEpochJD)
        let cancri=try XCTUnwrap(u.bodyOrbitSetup(for:"c55e")?.circular)
        XCTAssertTrue(cancri.inclinationKnown)
        XCTAssertNotNil(cancri.phaseEpochJD)
        let assumed=try XCTUnwrap(u.bodyOrbitSetup(for:"c55c")?.circular)
        XCTAssertFalse(assumed.inclinationKnown)
        XCTAssertEqual(try XCTUnwrap(assumed.inclination),89.59,accuracy:1e-12)
    }

    func testProxima2025ConjunctionSolution() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for (id,jd,period,limit,oldE) in [("proximab",2460548.59,11.18465,0.1,0.02),("proximad",2460557.55,5.12338,0.25,0.04)] {
            let orbit=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(orbit.period,period,accuracy:1e-8)
            XCTAssertEqual(orbit.eccentricity,0)
            XCTAssertEqual(try XCTUnwrap(orbit.publishedEccentricity),oldE,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(orbit.eccentricityUpperLimit),limit,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(orbit.phaseEpochJD),jd,accuracy:1e-8)
            XCTAssertTrue(orbit.conjunctionAnchor)
            XCTAssertFalse(orbit.inclinationKnown)
            XCTAssertEqual(try XCTUnwrap(orbit.inclination),90)
            let day=jd-2451545
            let (r,v)=orbit.state(at:day)
            XCTAssertEqual(dot(r,orbit.basisU),0,accuracy:1e-12)
            XCTAssertEqual(dot(r,orbit.basisV),-orbit.radius,accuracy:1e-12)
            XCTAssertEqual(dot(r,v),0,accuracy:1e-12)
            XCTAssertLessThan(norm(orbit.state(at:day+period).0-r),1e-10)
        }
        for id in ["tgb","tgc","tgd"] {
            let orbit=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(try XCTUnwrap(orbit.inclination),90)
            XCTAssertFalse(orbit.inclinationKnown)
            XCTAssertFalse(orbit.nodeKnown)
        }
    }

    func testEveryConfirmedExoplanetHasReviewedEccentricityPolicy() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let planets=catalog.objects.filter{$0.category=="exo"}
        let confirmed=planets.filter{pack.bodies[$0.id]?.status == .crossMatched}
        XCTAssertEqual(planets.count,65)
        XCTAssertEqual(confirmed.count,56)
        XCTAssertEqual(Set(SpatialOrbit.ellipses.keys),Set(confirmed.map(\.id)))
        for body in confirmed {
            let orbit=try XCTUnwrap(u.bodyOrbitSetup(for:body.id)?.circular,body.id)
            XCTAssertTrue(orbit.publishedEccentricity != nil || orbit.eccentricityUpperLimit != nil || orbit.publishedCircularFit,body.id)
            XCTAssertTrue(orbit.eccentricity>=0 && orbit.eccentricity<1,body.id)
            let (p,v)=orbit.state(at:10000)
            XCTAssertTrue(norm(p).isFinite && norm(v).isFinite,body.id)
        }
        for body in planets where pack.bodies[body.id]?.status != .crossMatched {
            let setup=try XCTUnwrap(u.bodyOrbitSetup(for:body.id))
            XCTAssertNil(setup.circular,body.id)
            XCTAssertEqual(setup.gmKm3S2,0,body.id)
        }
        for id in ["lacd","lace","s2398b","yzc"] {
            let orbit=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertTrue(orbit.publishedCircularFit)
            XCTAssertNil(orbit.publishedEccentricity)
            XCTAssertEqual(orbit.eccentricity,0)
        }
        XCTAssertEqual(try XCTUnwrap(u.bodyOrbitSetup(for:"indb")?.circular?.inclination),102.18,accuracy:1e-12)
    }

    func testSkyPlanePolicyAndBarnardEpochAnchors() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let eri=try XCTUnwrap(u.bodyOrbitSetup(for:"eriB")?.circular)
        XCTAssertTrue(eri.nodeKnown && eri.inclinationKnown)
        XCTAssertEqual(try XCTUnwrap(eri.nodeDegrees),186)
        let anchors:[String:(Double,Double)]=["barnb":(2460243.38,183.8),"barnc":(2460242.92,270.8),"barnd":(2460243.70,128.2),"barne":(2460245.30,152.5)]
        for (id,anchor) in anchors {
            let model=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(try XCTUnwrap(model.inclination),90,accuracy:1e-12)
            XCTAssertFalse(model.inclinationKnown || model.nodeKnown)
            XCTAssertEqual(try XCTUnwrap(model.phaseEpochJD),anchor.0)
            XCTAssertEqual(model.eccentricity,0)
            let p=model.state(at:anchor.0-2451545).0
            let angle=anchor.1*Double.pi/180
            XCTAssertEqual(dot(p,model.basisU)/model.radius,cos(angle),accuracy:1e-9)
            XCTAssertEqual(dot(p,model.basisV)/model.radius,sin(angle),accuracy:1e-9)
        }
    }

    func testBetaPictorisCommonEpochAndRossConjunction() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for (id,e,i,node,peri,mean) in [
            ("betapicb",0.105,88.993,211.787,23.7,298.9),
            ("betapicc",0.307,88.93,211.08,-114.9,402.9)
        ] {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(o.eccentricity,e,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(o.inclination),i,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(o.nodeDegrees),node,accuracy:1e-12)
            XCTAssertEqual(o.periapsis,peri*Double.pi/180,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),2455197.5)
            XCTAssertEqual(try XCTUnwrap(o.epochMeanAnomaly),mean*Double.pi/180,accuracy:1e-12)
            let day=3652.5
            let (r,v)=o.state(at:day)
            let mu=pow(2*Double.pi/o.period,2)*pow(o.radius,3)
            XCTAssertEqual(dot(v,v),mu*(2/norm(r)-1/o.radius),accuracy:1e-12)
            XCTAssertLessThan(norm(o.state(at:day+o.period).0-r),1e-9)
        }
        let ross=try XCTUnwrap(u.bodyOrbitSetup(for:"r128b")?.circular)
        XCTAssertTrue(ross.conjunctionAnchor)
        XCTAssertFalse(ross.periapsisKnown || ross.inclinationKnown)
        XCTAssertEqual(try XCTUnwrap(ross.phaseEpochJD),2456740.07,accuracy:1e-8)
        let r=ross.state(at:2456740.07-2451545).0
        XCTAssertEqual(dot(r,ross.basisU),0,accuracy:1e-10)
        XCTAssertLessThan(dot(r,ross.basisV),0)
    }

    func testWolfConjunctionsAndEridaniPeriastron() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for (id,jd,e) in [("w1061b",2456311.498,0.15),("w1061c",2456325.333,0.11),("w1061d",2456501.7,0.55)] {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),jd,accuracy:1e-8)
            XCTAssertEqual(o.eccentricity,e,accuracy:1e-12)
            XCTAssertTrue(o.conjunctionAnchor)
            XCTAssertFalse(o.periapsisKnown || o.inclinationKnown)
            let r=o.state(at:jd-2451545).0
            XCTAssertEqual(dot(r,o.basisU),0,accuracy:1e-9)
            XCTAssertLessThan(dot(r,o.basisV),0)
        }
        let eri=try XCTUnwrap(u.bodyOrbitSetup(for:"eriB")?.circular)
        XCTAssertEqual(try XCTUnwrap(eri.phaseEpochJD),2458017.5)
        XCTAssertTrue(eri.nodeKnown && eri.periapsisKnown)
        XCTAssertFalse(eri.conjunctionAnchor)
        let (r,v)=eri.state(at:2458017.5-2451545)
        XCTAssertEqual(norm(r),eri.radius*(1-eri.eccentricity),accuracy:1e-9)
        XCTAssertEqual(dot(r,v),0,accuracy:1e-9)
    }

    func testGJ887FourPlanetConjunctionEpochs() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for (id,jd,e,period) in [("lacb",2453492.75,0.14,9.2619),("lacc",2453498.2,0.17,21.784),("lacd",2453496,0.0,50.77),("lace",2453488.05,0.0,4.4249)] {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),jd,accuracy:1e-8)
            XCTAssertEqual(o.period,period,accuracy:1e-8)
            XCTAssertEqual(o.eccentricity,e,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(o.inclination),90,accuracy:1e-12)
            XCTAssertFalse(o.inclinationKnown || o.nodeKnown)
            XCTAssertTrue(o.conjunctionAnchor)
            let day=jd-2451545
            let (r,v)=o.state(at:day)
            XCTAssertEqual(dot(r,o.basisU),0,accuracy:1e-9)
            XCTAssertLessThan(dot(r,o.basisV),0)
            let mu=pow(2*Double.pi/o.period,2)*pow(o.radius,3)
            XCTAssertEqual(dot(v,v),mu*(2/norm(r)-1/o.radius),accuracy:1e-12)
            XCTAssertLessThan(norm(o.state(at:day+period).0-r),1e-9)
            XCTAssertEqual(o.publishedCircularFit,e==0)
        }
        XCTAssertEqual(try XCTUnwrap(u.bodyOrbitSetup(for:"lacb")?.circular).periapsis,0,accuracy:1e-12)
        XCTAssertEqual(try XCTUnwrap(u.bodyOrbitSetup(for:"lacc")?.circular).periapsis,20*Double.pi/180,accuracy:1e-12)
    }

    func testCancriAndGl725PublishedConjunctions() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let fits:[(String,Double,Double,Double,Double)] = [
            ("c55b",2455495.595,14.651552,0.0029,0.41),
            ("c55c",2455491.23,44.3936,0.088,0.54),
            ("c55f",2455236.4,260.58,0.063,1.75),
            ("c55d",2451517.8,4799,0.0913,-1.57)
        ]
        for (id,jd,period,e,stellarOmega) in fits {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(o.period,period,accuracy:1e-8)
            XCTAssertEqual(o.eccentricity,e,accuracy:1e-12)
            XCTAssertEqual(o.periapsis,Double.pi+stellarOmega,accuracy:1e-12)
            XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),jd,accuracy:1e-8)
            XCTAssertTrue(o.conjunctionAnchor && o.periapsisKnown)
            XCTAssertFalse(o.inclinationKnown || o.nodeKnown)
            let day=jd-2451545
            let (r,v)=o.state(at:day)
            XCTAssertEqual(dot(r,o.basisU),0,accuracy:1e-9)
            XCTAssertLessThan(dot(r,o.basisV),0)
            let mu=pow(2*Double.pi/o.period,2)*pow(o.radius,3)
            XCTAssertEqual(dot(v,v),mu*(2/norm(r)-1/o.radius),accuracy:1e-12)
        }
        let gl=try XCTUnwrap(u.bodyOrbitSetup(for:"s2398b")?.circular)
        XCTAssertEqual(gl.period,11.2201,accuracy:1e-8)
        XCTAssertEqual(try XCTUnwrap(gl.phaseEpochJD),2458597.7,accuracy:1e-8)
        XCTAssertTrue(gl.publishedCircularFit && gl.conjunctionAnchor)
        XCTAssertFalse(gl.inclinationKnown || gl.nodeKnown)
        let r=gl.state(at:2458597.7-2451545).0
        XCTAssertEqual(dot(r,gl.basisU),0,accuracy:1e-9)
        XCTAssertEqual(dot(r,gl.basisV),-gl.radius,accuracy:1e-9)
    }

    func testGJ1061CommonPlaneAndGJ832Epoch() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let b=try XCTUnwrap(u.bodyOrbitSetup(for:"g1061b")?.circular)
        for id in ["g1061b","g1061c","g1061d"] {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertEqual(try XCTUnwrap(o.inclination),77,accuracy:1e-12)
            XCTAssertTrue(o.inclinationKnown)
            XCTAssertFalse(o.nodeKnown)
            XCTAssertLessThan(norm(o.basisU-b.basisU),1e-12)
            XCTAssertLessThan(norm(o.basisV-b.basisV),1e-12)
        }
        let o=try XCTUnwrap(u.bodyOrbitSetup(for:"g832b")?.circular)
        XCTAssertEqual(try XCTUnwrap(o.inclination),51,accuracy:1e-12)
        XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),2456696,accuracy:1e-8)
        XCTAssertFalse(o.nodeKnown || o.periapsisKnown || o.conjunctionAnchor)
        let (r,v)=o.state(at:2456696-2451545)
        XCTAssertEqual(norm(r),o.radius*(1-o.eccentricity),accuracy:1e-10)
        XCTAssertEqual(dot(r,v),0,accuracy:1e-10)
        let mu=pow(2*Double.pi/o.period,2)*pow(o.radius,3)
        XCTAssertEqual(dot(v,v),mu*(2/norm(r)-1/o.radius),accuracy:1e-12)
    }

    func testGl15ConsistentFitAndUnadoptedPhaseData() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let setup=try XCTUnwrap(u.bodyOrbitSetup(for:"grb"))
        let o=try XCTUnwrap(setup.circular)
        XCTAssertEqual(o.period,11.4432,accuracy:1e-8)
        XCTAssertEqual(o.eccentricity,0.075,accuracy:1e-12)
        XCTAssertEqual(setup.gmKm3S2,5.43*398600.435,accuracy:1e-6)
        XCTAssertTrue(setup.minimumMass && o.conjunctionAnchor)
        XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),2455783.63,accuracy:1e-8)
        let r=o.state(at:2455783.63-2451545).0
        XCTAssertEqual(dot(r,o.basisU),0,accuracy:1e-9)
        XCTAssertLessThan(dot(r,o.basisV),0)
        let outer=try XCTUnwrap(u.bodyOrbitSetup(for:"grc")?.circular)
        XCTAssertEqual(outer.periapsis,121.6*Double.pi/180,accuracy:1e-12)
        XCTAssertEqual(try XCTUnwrap(outer.phaseEpochJD),2450461.771,accuracy:1e-8)
        XCTAssertTrue(outer.earlierFitPhase)
        XCTAssertFalse(outer.conjunctionAnchor)
        XCTAssertEqual(try XCTUnwrap(outer.epochMeanAnomaly)+outer.periapsis,123.4*Double.pi/180,accuracy:1e-12)
        for (id,value) in [("tgd",325.7)] {
            let p=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertNil(p.phaseEpochJD)
            XCTAssertEqual(try XCTUnwrap(p.pendingMeanLongitudeDeg),value,accuracy:1e-12)
        }
        let yz=try XCTUnwrap(u.bodyOrbitSetup(for:"yzc")?.circular)
        XCTAssertEqual(try XCTUnwrap(yz.phaseEpochJD),2452997.62,accuracy:1e-8)
        XCTAssertTrue(yz.conjunctionAnchor)
        XCTAssertNil(yz.pendingEpochJD)
    }

    func testGJ1061IndependentFitAndYZConjunctionConvention() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for (id,mean,peri) in [("g1061b",308.59652962,310.91438322),("g1061c",358.72186933,36.86989765),("g1061d",2.15608118,323.97262661)] {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertTrue(o.independentlyFittedPhase)
            XCTAssertFalse(o.periapsisKnown)
            XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),2460260)
            XCTAssertEqual(try XCTUnwrap(o.epochMeanAnomaly),mean*Double.pi/180,accuracy:1e-10)
            XCTAssertEqual(o.periapsis,peri*Double.pi/180,accuracy:1e-10)
            let (r,v)=o.state(at:2460260-2451545)
            let mu=pow(2*Double.pi/o.period,2)*pow(o.radius,3)
            XCTAssertEqual(dot(v,v),mu*(2/norm(r)-1/o.radius),accuracy:1e-12)
        }
        for (id,jd) in [("yzb",2452996.25),("yzc",2452997.62),("yzd",2452996.83)] {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertTrue(o.conjunctionAnchor)
            XCTAssertFalse(o.independentlyFittedPhase)
            XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),jd,accuracy:1e-8)
            let r=o.state(at:jd-2451545).0
            XCTAssertEqual(dot(r,o.basisU),0,accuracy:1e-9)
            XCTAssertLessThan(dot(r,o.basisV),0)
        }
    }

    func testTeegardenEarlierFitConjunctions() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        for (id,jd,period,peri) in [("tgb",2458052.44,4.90634,158.0),("tgc",2458046.95,11.416,121.0)] {
            let o=try XCTUnwrap(u.bodyOrbitSetup(for:id)?.circular)
            XCTAssertTrue(o.earlierFitPhase && o.conjunctionAnchor)
            XCTAssertFalse(o.independentlyFittedPhase || o.inclinationKnown)
            XCTAssertEqual(try XCTUnwrap(o.phaseEpochJD),jd,accuracy:1e-8)
            XCTAssertEqual(o.period,period,accuracy:1e-10)
            XCTAssertEqual(o.periapsis,peri*Double.pi/180,accuracy:1e-12)
            let (r,v)=o.state(at:jd-2451545)
            XCTAssertEqual(dot(r,o.basisU),0,accuracy:1e-9)
            XCTAssertLessThan(dot(r,o.basisV),0)
            let mu=pow(2*Double.pi/o.period,2)*pow(o.radius,3)
            XCTAssertEqual(dot(v,v),mu*(2/norm(r)-1/o.radius),accuracy:1e-12)
        }
        let outer=try XCTUnwrap(u.bodyOrbitSetup(for:"tgd")?.circular)
        XCTAssertNil(outer.phaseEpochJD)
        XCTAssertFalse(outer.earlierFitPhase)
        XCTAssertEqual(outer.periapsis,165*Double.pi/180,accuracy:1e-12)
    }

    func testCatalogExoplanetPhaseCoverage() throws {
        let pack=try evidence(),catalog=try Catalog.load(resources("catalog.json"))
        let u=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0,evidence:pack)
        let confirmed=catalog.objects.filter{$0.category=="exo" && pack.bodies[$0.id]?.status == .crossMatched}
        var missing=Set<String>()
        var anchored=0
        for body in confirmed {
            let orbit=try XCTUnwrap(u.bodyOrbitSetup(for:body.id)?.circular,body.id)
            if orbit.phaseEpochJD == nil {
                missing.insert(body.id)
            } else {
                anchored+=1
                XCTAssertNotNil(orbit.epochMeanAnomaly,body.id)
            }
        }
        XCTAssertEqual(anchored,52)
        XCTAssertEqual(missing,Set(["tgd","s2398Bc","gj251b","gj251c"]))
    }

    func testLunarPeriodicOrientationAndAdditionalSatelliteFrames() throws {
        let expected:[(Double,Double,Double,Double)] = [
            (0,266.85773344495135,65.64110274784532,41.19526398074521),
            (100,266.7778156845652,65.77998471854795,278.9310638467068),
            (9820,272.2922960798474,67.81684802549049,188.0320904169639)
        ]
        for (day,ra,dec,w) in expected {
            let a=try XCTUnwrap(CartographicFrame.angularElements(for:"moon",day:day))
            XCTAssertEqual(a.ra,ra,accuracy:1e-9)
            XCTAssertEqual(a.dec,dec,accuracy:1e-9)
            XCTAssertEqual(a.w,w,accuracy:1e-8)
            let f=try XCTUnwrap(CartographicFrame.frame(for:"moon",day:day))
            XCTAssertLessThan(norm(f.pole-RotationModel.pole(ra,dec)),1e-10)
            XCTAssertEqual(norm(f.prime),1,accuracy:1e-10)
            XCTAssertEqual(dot(f.pole,f.prime),0,accuracy:1e-10)
        }
        let satellites:[(String,Double,Double)] = [
            ("atlas",137.88,598.306),("prometheus",296.14,587.289),
            ("pandora",162.92,572.7891),("pan",48.8,626.044),
            ("portia",25.03,-701.486587),("puck",91.24,-472.545069),
            ("thalassa",102.06,1155.7555612),("despina",306.51,1075.7341562),
            ("galatea",258.09,839.6597686),("larissa",179.41,649.053447)
        ]
        for (id,w,rate) in satellites {
            let coefficients=try XCTUnwrap(CartographicFrame.coefficients[id])
            XCTAssertEqual(coefficients.w,w,accuracy:1e-10)
            XCTAssertEqual(coefficients.rate,rate,accuracy:1e-10)
            let a=try XCTUnwrap(CartographicFrame.angularElements(for:id,day:0))
            let b=try XCTUnwrap(CartographicFrame.angularElements(for:id,day:0.01))
            XCTAssertTrue(a.w.isFinite && b.w.isFinite)
            let f=try XCTUnwrap(CartographicFrame.frame(for:id,day:9820))
            XCTAssertEqual(norm(f.pole),1,accuracy:1e-10)
            XCTAssertEqual(dot(f.pole,f.prime),0,accuracy:1e-10)
        }
        XCTAssertEqual(CartographicFrame.coefficients.count,51)
    }

    func testSatellitePeriodicTermsAndMetis() throws {
        let a=try XCTUnwrap(CartographicFrame.angularElements(for:"io",day:0))
        let j3=283.90*Double.pi/180,j4=355.80*Double.pi/180
        XCTAssertEqual(a.ra,268.05+0.094*sin(j3)+0.024*sin(j4),accuracy:1e-10)
        XCTAssertEqual(a.dec,64.50+0.040*cos(j3)+0.011*cos(j4),accuracy:1e-10)
        XCTAssertEqual(a.w,200.39-0.085*sin(j3)-0.022*sin(j4),accuracy:1e-10)
        let m=try XCTUnwrap(CartographicFrame.angularElements(for:"metis",day:0))
        XCTAssertEqual(m.w,346.09,accuracy:1e-10)
        let f=try XCTUnwrap(CartographicFrame.frame(for:"mimas",day:36525))
        XCTAssertEqual(dot(f.pole,f.prime),0,accuracy:1e-10)
        let neptune=try XCTUnwrap(CartographicFrame.angularElements(for:"neptune",day:0))
        XCTAssertEqual(neptune.ra,299.36+0.70*sin(357.85*Double.pi/180),accuracy:1e-10)
    }

    func testCompanionEclipseGeometry() {
        let source=Vector(100,0,0)
        XCTAssertEqual(SurfaceGeometry.visibleFraction(source:source,radius:1,occluders:[]),1)
        let total=SurfaceGeometry.Sphere(position:Vector(50,0,0),radius:1)
        XCTAssertEqual(SurfaceGeometry.visibleFraction(source:source,radius:1,occluders:[total]),0)
        let annular=SurfaceGeometry.Sphere(position:Vector(50,0,0),radius:0.25)
        XCTAssertEqual(SurfaceGeometry.visibleFraction(source:source,radius:1,occluders:[annular]),0.75000625,accuracy:1e-6)
        let behind=SurfaceGeometry.Sphere(position:Vector(150,0,0),radius:5)
        XCTAssertEqual(SurfaceGeometry.visibleFraction(source:source,radius:1,occluders:[behind]),1)
    }

    func testRemainingPeriodicTerms() throws {
        func sn(_ a:Double)->Double {sin(a*Double.pi/180)}
        func cs(_ a:Double)->Double {cos(a*Double.pi/180)}
        let day=36525.0
        let phobos=try XCTUnwrap(CartographicFrame.angularElements(for:"phobos",day:day))
        let coefficient=try XCTUnwrap(CartographicFrame.coefficients["phobos"])
        let correction=1.42421769*sn(190.72646643+15917.10818695)
            - 0.02273783*sn(21.46892470+31834.27934054)
            + 0.00410711*sn(332.86082793+19139.89694742)
            + 0.00631964*sn(394.93256437+38280.79631835)
            - 1.143*sn(189.63271560+41215158.18420050+12.711923222)
        let w=coefficient.w+coefficient.rate*day+coefficient.wQuadratic*day*day+correction
        XCTAssertEqual(phobos.w,w.truncatingRemainder(dividingBy:360),accuracy:1e-7)
        let miranda=try XCTUnwrap(CartographicFrame.angularElements(for:"miranda",day:0))
        XCTAssertEqual(miranda.ra,257.43+4.41*sn(102.23)-0.04*sn(204.46),accuracy:1e-10)
        let triton=try XCTUnwrap(CartographicFrame.angularElements(for:"triton",day:0))
        XCTAssertEqual(triton.dec,41.17+22.55*cs(177.85)+2.10*cs(355.7)+0.55*cs(533.55)+0.16*cs(711.4)+0.05*cs(889.25)+0.02*cs(1067.1)+0.01*cs(1244.95),accuracy:1e-10)
        let mercury=try XCTUnwrap(CartographicFrame.angularElements(for:"mercury",day:0))
        XCTAssertEqual(mercury.w,329.5988+0.01067257*sn(174.7910857)-0.00112309*sn(349.5821714)-0.00011040*sn(164.3732571)-0.00002539*sn(339.1643429)-0.00000571*sn(153.9554286),accuracy:1e-10)
    }

    func testSolarSystemReferenceFieldsKeepTemperatureContextsAndMassBounds() throws {
        let pack = try evidence()
        let catalog = try Catalog.load(resources("catalog.json"))
        let natural = catalog.objects.filter { ["planet", "dwarf", "moon", "comet"].contains($0.category) }
        XCTAssertEqual(natural.count,79)
        for body in natural {
            let record = try XCTUnwrap(pack.bodies[body.id])
            XCTAssertNotNil(record[.radiusKm],body.id)
            XCTAssertNotNil(record[body.id == "sun" ? .massKg : .orbitalDays],body.id)
        }
        for id in ["mercury","venus","earth","mars"] {
            let record = try XCTUnwrap(pack.bodies[id])
            XCTAssertNotNil(record[.temperatureK])
            XCTAssertNil(record[.temperatureOneBarK])
            XCTAssertNotNil(record[.orbitalEccentricity])
        }
        let atOneBar: [String:Double] = ["jupiter":165,"saturn":134,"uranus":76,"neptune":72]
        for (id,expected) in atOneBar {
            let record = try XCTUnwrap(pack.bodies[id])
            XCTAssertEqual(try XCTUnwrap(record[.temperatureOneBarK]).value,expected)
            XCTAssertLessThan(try XCTUnwrap(record[.temperatureTenthBarK]).value,expected)
            XCTAssertNil(record[.temperatureK])
        }
        let lunar = try XCTUnwrap(pack.bodies["moon"])
        XCTAssertEqual(lunar[.temperatureLowK]?.value,100)
        XCTAssertEqual(lunar[.temperatureHighK]?.value,400)
        XCTAssertEqual(pack.bodies["titan"]?[.temperatureK]?.kind,.measured)
        XCTAssertNil(pack.bodies["sedna"]?[.massKg])
        XCTAssertEqual(pack.bodies["styx"]?[.massKg]?.kind,.upperLimit)
        XCTAssertEqual(pack.bodies["dysnomia"]?[.massKg]?.kind,.upperLimit)
        XCTAssertNil(pack.bodies["halley"]?[.rotationDays])
        XCTAssertNotNil(pack.bodies["halley"]?[.lightCurvePeriodDays])
        XCTAssertNil(pack.bodies["m_gem"]?[.temperatureK])
    }

    func testOnlyEmbeddedMissionTracksHaveIntervals() throws {
        let pack = try evidence()
        let path=URL(fileURLWithPath:#filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("ephemerides")
        let base=try SpacecraftEphemeris.load(path.appendingPathComponent("spacecraft.json"))
        let additions=try SpacecraftEphemeris.load(path.appendingPathComponent("science-missions.json"))
        let mercury=try SpacecraftEphemeris.load(path.appendingPathComponent("mercury-orbiters.json"))
        let expected=base.merging(additions).merging(mercury).tracks
        let records=pack.bodies.filter { $0.value.status == .horizonsTrack || $0.value.status == .spiceTrack }
        XCTAssertEqual(Set(records.keys),Set(expected.keys))
        for (id,track) in expected {
            let record=try XCTUnwrap(records[id])
            XCTAssertEqual(record.status,track.source=="ESA SPICE" ? .spiceTrack : .horizonsTrack,id)
            XCTAssertNotNil(record[.startJD],id)
            XCTAssertNotNil(record[.endJD],id)
        }
        let web = try XCTUnwrap(pack.bodies["jwst"])
        XCTAssertGreaterThan(try XCTUnwrap(web[.endJD]?.value), try XCTUnwrap(web[.startJD]?.value))
        XCTAssertEqual(pack.bodies["iss"]?.status, .spacecraftModel)
        XCTAssertNil(pack.bodies["iss"]?[.startJD])
        XCTAssertEqual(pack.bodies["m_gem"]?.status, .meteorStream)
    }
}
