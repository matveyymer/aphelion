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
