import XCTest
@testable import AphelionPhysics

// Reference values executed from the original v205 JavaScript NBody class.
// Same initial states, step rules, mass constants, external field and epoch.
// Agreement is cross-implementation parity, not independent ephemeris accuracy.
final class ParityTests:XCTestCase {
    struct Fixture:Decodable {
        struct Body:Decodable {let gm:Double;let p,v:[Double]}
        struct J2:Decodable {let c:Double;let k:[Double]}
        struct Field:Decodable {let gm:Double;let R:[Double]}
        struct Options:Decodable {
            let start:Double?
            let gr,adapt:Bool?
            let hmax:Double?
            let j2:J2?
            let ext:[Field]?
        }
        struct Case:Decodable {
            let id:String
            let initial:[Body]
            let end,step:Double
            let opts:Options
            let positions,velocities:[[Double]]
            let steps:Int
            let energy:Double
        }
        let source:String
        let cases:[Case]
    }
    func testOriginalJavaScriptParity()throws {
        let path=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/nbody-v205.json")
        let fixture=try JSONDecoder().decode(Fixture.self,from:Data(contentsOf:path))
        XCTAssertEqual(fixture.cases.count,6)
        func v(_ a:[Double])->Vector {Vector(a[0],a[1],a[2])}
        for c in fixture.cases {
            var n=NBody()
            for b in c.initial {n.add(gm:b.gm,position:v(b.p),velocity:v(b.v))}
            n.barycentre()
            n.time=c.opts.start ?? 0
            n.relativistic=c.opts.gr ?? false
            n.adaptive=c.opts.adapt ?? false
            n.hmax=c.opts.hmax ?? 0.5
            n.tolerance=1e-10
            if let j=c.opts.j2 {n.oblateness = .init(coefficient:j.c,axis:v(j.k))}
            n.externalFields=(c.opts.ext ?? []).map{.init(gm:$0.gm,position:v($0.R))}
            try n.advance(to:c.end,maxStep:c.step)
            XCTAssertEqual(n.positions.count,c.positions.count,c.id)
            let ep=zip(n.positions,c.positions).map{norm($0.0-v($0.1))}.max() ?? .infinity
            let ev=zip(n.velocities,c.velocities).map{norm($0.0-v($0.1))}.max() ?? .infinity
            print("PARITY \(c.id): position \(ep) AU (\(ep*149597870700) m), velocity \(ev) AU/day, steps \(n.steps)/\(c.steps)")
            XCTAssertLessThan(ep,1e-10,c.id)
            XCTAssertLessThan(ev,1e-10,c.id)
            XCTAssertEqual(n.energy(),c.energy,accuracy:max(1e-25,abs(c.energy)*1e-9),c.id)
        }
    }
}
