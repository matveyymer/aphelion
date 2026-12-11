import XCTest
@testable import AphelionPhysics

final class PhysicsTests: XCTestCase {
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
        XCTAssertEqual(c.objects.count,218)
        var u = try Universe.create(catalog:c,ephemeris:nil,lunar:nil,craft:nil,day:0)
        XCTAssertEqual(u.positions.count,218)
        XCTAssertEqual(u.stellarIDs.count,28)
        try u.advance(to:1.0/86400)
        XCTAssertTrue(u.positions.values.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        let moon = try XCTUnwrap(u.positions["moon"])
        let earth = try XCTUnwrap(u.positions["earth"])
        XCTAssertTrue((0.002...0.003).contains(norm(moon-earth)))
    }
    func testTDBEpoch() {
        let date = Date(timeIntervalSince1970:946728000)
        XCTAssertEqual(AstronomicalTime.tdbDays(date)*86400,64.184,accuracy:0.003)
    }
    func testEphemerisAndCurrentIntegration() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Ephemeris.load(root.appendingPathComponent("www/ephem/de.json"))
        let n = try data.system(at: data.epochs[20]+2)
        XCTAssertEqual(n.positions.count,10)
        XCTAssertTrue(n.positions.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        XCTAssertLessThan(norm(n.momentum()),1e-12)
    }
}
