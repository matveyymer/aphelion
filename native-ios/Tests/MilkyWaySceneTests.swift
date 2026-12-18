import XCTest
@testable import AphelionPhysics

final class MilkyWaySceneTests: XCTestCase {
    func testSharpStarAndDiffuseLayersStayWithinBudget() {
        let scene = MilkyWayScene()
        let start = scene.particles(at: 0)
        let later = scene.particles(at: 180)
        XCTAssertEqual(start.count, 12_801)
        XCTAssertLessThanOrEqual(later.count, 13_161)
        XCTAssertEqual(MilkyWayScene(count: 100_000).particles(at: 0).count, 18_001)
        let outer = start.dropLast().filter {
            let r2 = $0.position.x*$0.position.x + $0.position.z*$0.position.z
            return r2 > 25 && r2 < 169
        }
        XCTAssertGreaterThan(outer.filter { $0.size >= 0.16 }.count, 700)
        XCTAssertGreaterThan(outer.filter { $0.size < 0.08 }.count, 2_000)
        let sun = MilkyWayScene.sun(0)
        XCTAssertEqual(start.last?.position, SIMD3(Float(sun.x),Float(sun.y),Float(sun.z)))
        XCTAssertLessThan(start.last?.size ?? 1, 0.10)
        XCTAssertTrue(later.allSatisfy {
            $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite
                && $0.size > 0 && $0.alpha >= 0
        })
        XCTAssertNotEqual(start[0].position, later[0].position)
        let bulge = start.dropLast().filter {
            let r2 = $0.position.x*$0.position.x + $0.position.z*$0.position.z
            return r2 < 9 && $0.color.x > $0.color.z && $0.size >= 0.18
        }
        XCTAssertGreaterThan(bulge.count, 330)
    }

    func testStableSeedAndStaticTimeFallback() {
        let scene = MilkyWayScene(count: 128)
        let other = MilkyWayScene(count: 128)
        XCTAssertEqual(scene.particles(at: 0).map(\.position),other.particles(at: .nan).map(\.position))
        XCTAssertEqual(scene.particles(at: 0).map(\.size),other.particles(at: 0).map(\.size))
        XCTAssertGreaterThan(MilkyWayScene.omega(3),MilkyWayScene.omega(10))
        XCTAssertGreaterThan(abs(MilkyWayScene.warp(15,2)),abs(MilkyWayScene.warp(8,2)))
    }
    func testRidgesAndStellarDiskMoveAtDistinctRatesWithoutPopping() {
        let scene = MilkyWayScene(count: 1280)
        let first = scene.particles(at: 0)
        let next = scene.particles(at: 1)
        let center = first.dropLast()
        let gas = center.firstIndex { $0.size >= 0.16 && $0.color.z-$0.color.x > 0.17 }
        XCTAssertNotNil(gas)
        if let g = gas {
            func motion(_ index: Int) -> Float {
                let a = first[index].position, b = next[index].position
                return atan2(a.x*b.z-a.z*b.x, a.x*b.x+a.z*b.z)
            }
            XCTAssertNotEqual(motion(0),motion(g),accuracy:1e-5)
            XCTAssertEqual(first[g].alpha,next[g].alpha)
            XCTAssertEqual(first[g].size,next[g].size)
            XCTAssertLessThan(abs(motion(g)),0.06)
        }
        XCTAssertGreaterThan(center.filter { abs($0.position.y) > 1.15 && $0.size < 0.032 }.count,0)
    }

    func testGalacticDustObscuresBackdropNotForeground() {
        let eye = Vector(9,2,0)
        let behind = MilkyWayScene.dustTransmission(from:Vector(-3,-0.7,0),to:eye,barPhase:0)
        let foreground = MilkyWayScene.dustTransmission(from:Vector(-3,0.75,0),to:eye,barPhase:0)
        let outside = MilkyWayScene.dustTransmission(from:Vector(22,-0.7,12),to:eye,barPhase:0)
        XCTAssertLessThan(behind,0.36)
        XCTAssertEqual(foreground,1,accuracy:1e-12)
        XCTAssertEqual(outside,1,accuracy:1e-12)
        XCTAssertEqual(MilkyWayScene.sagittariusA,.zero)

        let scene = MilkyWayScene()
        let unattenuated = scene.particles(at:0)
        let attenuated = scene.particles(at:0,eye:eye)
        XCTAssertEqual(attenuated.count,unattenuated.count)
        XCTAssertLessThan(zip(attenuated,unattenuated).filter { $0.0.alpha < $0.1.alpha*0.6 }.count,unattenuated.count)
        XCTAssertGreaterThan(zip(attenuated,unattenuated).filter { $0.0.alpha < $0.1.alpha*0.6 }.count,20)
        XCTAssertTrue(zip(attenuated,unattenuated).allSatisfy { $0.0.position == $0.1.position })
    }

}
