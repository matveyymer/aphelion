import XCTest
@testable import AphelionPhysics

final class PhysicsTests: XCTestCase {
    func testInAppMercuryPrecessionAndStepConvergence() throws {
        let row = try XCTUnwrap(Accuracy.run().first { $0.id.hasPrefix("Прецессия перигелия Меркурия") })
        let halfStep = try Accuracy.mercuryPrecession(maxStep: 0.1)
        let arcSecondsPerRadian = 180.0 * 3600.0 / Double.pi
        XCTAssertTrue(row.passed)
        XCTAssertEqual(row.measured * arcSecondsPerRadian, 42.98, accuracy: 0.05)
        XCTAssertEqual(row.measured, halfStep, accuracy: 1e-8)
    }

    func testBundledPrimaryMapsDoNotRequireSunButDetectMissingMoon() {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let textures = root.appendingPathComponent("Resources/Textures")
        let hasTexture: (String) -> Bool = {
            FileManager.default.fileExists(atPath: textures.appendingPathComponent($0 + ".jpg").path)
        }
        XCTAssertFalse(hasTexture("sun"))
        let complete = Accuracy.solarTextureCheck(hasTexture: hasTexture)
        XCTAssertEqual(complete.expected, 9)
        XCTAssertEqual(complete.measured, 9)
        XCTAssertTrue(complete.passed)
        let missing = Accuracy.solarTextureCheck { $0 != "moon" && hasTexture($0) }
        XCTAssertEqual(missing.measured, 8)
        XCTAssertFalse(missing.passed)
    }

    func testStableDifferentialGravity() throws {
        let source=Vector(1e9,0,0),x=Vector(1e-8,2e-8,0)
        let tiny=try NBody.tidalAcceleration(gm:1,source:source,at:x)
        XCTAssertEqual(tiny.x,2e-35,accuracy:1e-49)
        XCTAssertEqual(tiny.y,-2e-35,accuracy:1e-49)
        let r=Vector(10,2,1),q=Vector(0.02,-0.01,0.03)
        let z=r-q
        let direct=z/pow(norm(z),3)-r/pow(norm(r),3)
        let stable=try NBody.tidalAcceleration(gm:1,source:r,at:q)
        XCTAssertLessThan(norm(stable-direct),1e-16)
        XCTAssertEqual(try NBody.tidalAcceleration(gm:1,source:r,at:.zero),.zero)
    }

    func testNewtonianConservation() throws {
        var n = NBody()
        n.add(gm:Gravity.sun,position:.zero,velocity:.zero)
        n.add(gm:Gravity.gm("earth")!,position:Vector(1,0,0),velocity:Vector(0,sqrt(Gravity.sun),0))
        n.barycentre()
        let e = n.energy(), l = n.angularMomentum()
        try n.advance(to:365.25,maxStep:0.2)
        XCTAssertLessThan(abs((n.energy()-e)/e),1e-8)
        XCTAssertLessThan(norm(n.angularMomentum()-l)/norm(l),1e-10)
        XCTAssertLessThan(norm(n.momentum()),1e-15)
        XCTAssertEqual(n.time,365.25,accuracy:1e-9)
    }
    func testMasslessBodyDoesNotAccelerateSun() throws {
        var n = NBody()
        n.add(gm:Gravity.sun,position:.zero,velocity:.zero)
        n.add(gm:0,position:Vector(1,0,0),velocity:Vector(0,sqrt(Gravity.sun),0))
        let a = try n.acceleration(n.positions,n.velocities)
        XCTAssertEqual(a[0],.zero)
        XCTAssertEqual(a[1].x,-Gravity.sun,accuracy:1e-15)
    }
    func testStandishFallback() throws {
        let n = try OrbitalElements.fallback(at: 0, relativistic: false)
        XCTAssertEqual(n.positions.count, 10)
        XCTAssertLessThan(norm(n.momentum()), 1e-12)
        for (i,body) in OrbitalElements.planets.enumerated() {
            XCTAssertLessThan(norm(n.positions[i+1]-n.positions[0]-body.position(at:0)),1e-12)
        }
    }
    func testKerrSchwarzschildLimit() throws {
        let p = Kerr.Parameters(spin:0)
        XCTAssertEqual(p.horizon,2,accuracy:1e-12)
        XCTAssertEqual(p.isco,6,accuracy:1e-12)
        let initial = try Kerr.ray(x:Vector(20,0,0),direction:Vector(-1,0,0),spin:0)
        XCTAssertEqual(Kerr.hamiltonian(initial,0),0,accuracy:1e-12)
        let next = Kerr.step(initial,spin:0,h:0.01)
        XCTAssertEqual(Kerr.hamiltonian(next,0),0,accuracy:1e-8)
    }
    func testCatalogUniverse() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let c = try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        XCTAssertEqual(c.objects.filter { $0.category != "nebula" }.count,243)
        var u = try Universe.create(catalog:c,ephemeris:nil,lunar:nil,craft:nil,day:0)
        XCTAssertEqual(u.positions.count,c.objects.filter{$0.mode != "track"}.count)
        XCTAssertEqual(u.stellarIDs.count,29)
        XCTAssertTrue(u.stellarIDs.contains("betelgeuse"))
        XCTAssertEqual(u.halos.count,4)
        for id in ["jwst","euclid","soho","roman"] {
            let i=try XCTUnwrap(u.solarIDs.firstIndex(of:id))
            XCTAssertEqual(u.solar.gm[i],0)
            XCTAssertNotNil(u.halos[id])
        }
        try u.advance(to:1.0/86400)
        XCTAssertTrue(u.positions.values.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        var rotation = RotationModel()
        rotation.update(u)
        for axis in rotation.axes.values { XCTAssertEqual(norm(axis),1,accuracy:0.001) }
        XCTAssertEqual(Illumination.source(for:"proximab",catalog:c),"proxima")
        XCTAssertEqual(Illumination.source(for:"moon",catalog:c),"sun")
        let light = try XCTUnwrap(Illumination.direction(for:"proximab",catalog:c,positions:u.positions))
        let star = try XCTUnwrap(u.positions["proxima"])
        let planet = try XCTUnwrap(u.positions["proximab"])
        XCTAssertGreaterThan(dot(light,star-planet),0)
        let moon = try XCTUnwrap(u.positions["moon"])
        let earth = try XCTUnwrap(u.positions["earth"])
        XCTAssertTrue((0.002...0.003).contains(norm(moon-earth)))
    }
    func testPulsarPeriod() {
        for radio in [true,false] {
            let p = radio ? 0.808 : 7.055
            let a = Pulsar.axis(seconds:0.14,period:p,radio:radio)
            let b = Pulsar.axis(seconds:0.14+p,period:p,radio:radio)
            XCTAssertEqual(norm(a),1,accuracy:1e-12)
            XCTAssertLessThan(norm(a-b),1e-12)
        }
    }
    func testBelts() {
        XCTAssertEqual(Belts.population.seeds.count,4050)
        XCTAssertEqual(Belts.population.oort.count,6500)
        var solar = NBody()
        solar.add(gm:Gravity.sun,position:.zero,velocity:.zero)
        var belts = Belts()
        belts.advance(to:0,solar:solar)
        let first = belts.positions[0]
        belts.advance(to:1.0/86400,solar:solar)
        XCTAssertEqual(belts.positions.count,4050)
        XCTAssertGreaterThan(norm(belts.positions[0]-first),0)
        XCTAssertTrue(belts.positions.allSatisfy{$0.x.isFinite && $0.y.isFinite && $0.z.isFinite})
    }
    func testOsculatingOrbit() throws {
        let r=Vector(1,0,0),v=Vector(0,sqrt(Gravity.sun),0)
        let o=try XCTUnwrap(OsculatingOrbit(position:r,velocity:v,gm:Gravity.sun,origin:.zero))
        XCTAssertEqual(o.a,1,accuracy:1e-12)
        XCTAssertEqual(o.e,0,accuracy:1e-12)
        XCTAssertLessThan(norm(o.point(0)-r),1e-12)
    }
    func testCosmicScenes() {
        XCTAssertEqual(BangScene.scale(0),exp(-3.4),accuracy:1e-12)
        XCTAssertEqual(BangScene.scale(8),1,accuracy:1e-12)
        let scene=BangScene(grid:8)
        XCTAssertTrue(scene.particles(at:0).isEmpty)
        XCTAssertTrue(scene.particles(at:8).allSatisfy{$0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite})
        let mw=MilkyWayScene(count:100)
        XCTAssertTrue(mw.particles(at:225).allSatisfy{$0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite})
        XCTAssertEqual(hypot(MilkyWayScene.sun(0).x,MilkyWayScene.sun(0).z),8.2,accuracy:1e-10)
        let sun=MilkyWayScene.sun(25)
        XCTAssertTrue(mw.particles(at:25).contains { p in
            norm(Vector(Double(p.position.x),Double(p.position.y),Double(p.position.z))-sun)<1e-5
        })
    }
    func testGalaxyAndFormation() {
        var galaxy=GalaxyScene(perGalaxy:40)
        let p=galaxy.stars[0].p
        galaxy.advance(0.12)
        XCTAssertEqual(galaxy.stars.count,80)
        XCTAssertEqual(galaxy.time,0.12,accuracy:1e-12)
        XCTAssertGreaterThan(norm(galaxy.stars[0].p-p),0)
        XCTAssertTrue(galaxy.stars.allSatisfy{norm($0.p).isFinite})
        var formation=FormationScene(count:100)
        formation.advance(0.3)
        XCTAssertEqual(formation.time,0.3,accuracy:1e-12)
        XCTAssertGreaterThanOrEqual(formation.stellarMass,0.004)
        XCTAssertTrue(formation.particles().allSatisfy{$0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite})
    }
    func testEclipseGeometry() {
        XCTAssertEqual(SurfaceGeometry.blockedFraction(star:1,occluder:2,separation:0),1)
        XCTAssertEqual(SurfaceGeometry.blockedFraction(star:1,occluder:0.5,separation:0),0.25)
        XCTAssertEqual(SurfaceGeometry.blockedFraction(star:1,occluder:1,separation:2),0)
        XCTAssertEqual(SurfaceGeometry.blockedFraction(star:1,occluder:1,separation:1),0.3910022189557706,accuracy:1e-12)
        XCTAssertEqual(EclipseEvent.all.count,452)
        XCTAssertTrue(zip(EclipseEvent.all,EclipseEvent.all.dropFirst()).allSatisfy{$0.0.seconds<=$0.1.seconds})
    }
    func testHaloReferenceAndBoundary() throws {
        let table=try XCTUnwrap(HaloOrbit.tables["L2a"])
        let (p,v)=table.state(0), (q,w)=table.state(table.T)
        XCTAssertLessThan(norm(p-q),1e-12)
        XCTAssertLessThan(norm(v-w),1e-12)
        XCTAssertEqual(p.x,0.011125605,accuracy:1e-12)
        let track=SpacecraftEphemeris.Track(id:1,first:0,step:1,states:[[1,0,0,1,0,0],[2,0,0,1,0,0]])
        XCTAssertEqual(track.position(at:0.5)?.x,1.5)
        XCTAssertEqual(track.blendBoundary(at:8,fallback:Vector(20,0,0)).x,20,accuracy:1e-12)
        XCTAssertEqual(track.blendBoundary(at:1,fallback:Vector(20,0,0)).x,2,accuracy:1e-12)
    }
    func testMusicScores() {
        XCTAssertEqual(MusicScore.names.count,16)
        XCTAssertEqual(MusicScore.categories.count,9)
        for i in 0..<16 {
            let sequence=MusicScore.score(i)
            XCTAssertGreaterThan(sequence.length,0)
            XCTAssertFalse(sequence.notes.isEmpty)
            XCTAssertTrue(sequence.notes.allSatisfy{$0.frequency.isFinite && $0.duration>0})
        }
        let seq=MusicScore.custom(bpm:136,key:45,selections:["kick":0,"mel":0],grids:[:])
        XCTAssertFalse(seq.notes.isEmpty)
        let data=MusicScore.wav(seq,sampleRate:1000)
        XCTAssertEqual(String(decoding:data.prefix(4),as:UTF8.self),"RIFF")
        XCTAssertEqual(data.count,44+Int(seq.length*1000)*4)
    }
    func testGalaxyCoreStages() {
        var a=GalaxyScene(perGalaxy:2),b=a
        let stages=a.coreStep(0.06)
        b.step(0.06)
        XCTAssertEqual(stages.count,3)
        XCTAssertEqual(stages.flatMap{$0}.count,6)
        XCTAssertEqual(a.time,b.time)
        for i in 0..<2 {
            XCTAssertLessThan(norm(a.cores[i].p-b.cores[i].p),1e-14)
            XCTAssertLessThan(norm(a.cores[i].v-b.cores[i].v),1e-14)
        }
        let s=a.stars[0]
        var x=s.p,v=s.v
        let w1=1.3512071919596578,w0 = -1.7024143839193153,h=0.06
        let dr=[w1/2,(w0+w1)/2,(w0+w1)/2,w1/2],k=[w1,w0,w1]
        for i in 0..<4 {
            x += (h*dr[i])*v
            if i<3 {v += (h*k[i])*(GalaxyScene.field(x,stages[i][0])+GalaxyScene.field(x,stages[i][1]))}
        }
        XCTAssertLessThan(norm(x-b.stars[0].p),1e-14)
        XCTAssertLessThan(norm(v-b.stars[0].v),1e-14)
    }
    func testTDBEpoch() {
        let date = Date(timeIntervalSince1970:946728000)
        XCTAssertEqual(AstronomicalTime.tdbDays(date)*86400,64.184,accuracy:0.003)
    }
    func testEphemerisAndCurrentIntegration() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Ephemeris.load(root.appendingPathComponent("ephemerides/de.json"))
        let n = try data.system(at: data.epochs[20]+2)
        XCTAssertEqual(n.positions.count,10)
        XCTAssertTrue(n.positions.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        XCTAssertLessThan(norm(n.momentum()),1e-12)
    }
}
