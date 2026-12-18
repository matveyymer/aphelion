import Foundation
import XCTest
@testable import AphelionPhysics

final class GalaxyCollisionSceneTests: XCTestCase {
    func testDistinctBoundedAndDeterministicInitialPopulations() {
        let first=GalaxyScene(perGalaxy:512), repeatScene=GalaxyScene(perGalaxy:512)
        XCTAssertEqual(first.stars.count,1024)
        XCTAssertEqual(GalaxyScene(perGalaxy:0).stars.count,2)
        for (a,b) in zip(first.stars,repeatScene.stars) {
            XCTAssertEqual(a.p,b.p)
            XCTAssertEqual(a.v,b.v)
            XCTAssertEqual(a.color,b.color)
            XCTAssertTrue(a.size.isFinite && a.size>0)
            XCTAssertTrue(a.alpha.isFinite && a.alpha>0)
        }
        let cold=first.stars.enumerated().filter{$0.offset.isMultiple(of:2)}.map(\.element)
        let warm=first.stars.enumerated().filter{!$0.offset.isMultiple(of:2)}.map(\.element)
        XCTAssertGreaterThan(cold.filter{$0.color.z>$0.color.x}.count,
                           warm.filter{$0.color.z>$0.color.x}.count)
        XCTAssertTrue(cold.contains{norm($0.p-first.cores[0].p)>3.0})
        XCTAssertTrue(warm.contains{norm($0.p-first.cores[1].p)>3.0})
    }

    func testCoreLayersFollowNumericalCentersAndStarsMove() {
        var scene=GalaxyScene(perGalaxy:64)
        let before=scene.stars[0].p
        let firstCore=scene.cores[0].p
        scene.advance(0.72)
        XCTAssertEqual(scene.time,0.72,accuracy:1e-10)
        XCTAssertNotEqual(scene.stars[0].p,before)
        XCTAssertNotEqual(scene.cores[0].p,firstCore)
        let layers=scene.coreParticles()
        XCTAssertEqual(layers.count,6)
        XCTAssertEqual(scene.particles().count,scene.stars.count+layers.count)
        for (i,c) in scene.cores.enumerated() {
            let p=SIMD3(Float(c.p.x),Float(c.p.y),Float(c.p.z))
            XCTAssertTrue(layers[(i*3)..<(i*3+3)].allSatisfy{$0.position==p})
        }
    }
    func testTidalKnotsEmergeOnlyAfterClosePassageWithinFixedBudget() {
        var scene=GalaxyScene(perGalaxy:16)
        XCTAssertTrue(scene.tidalParticles().isEmpty)
        for _ in 0..<44 {scene.advance(1)}
        let trail=scene.tidalParticles()
        XCTAssertLessThan(scene.closestPassage,5)
        XCTAssertFalse(trail.isEmpty)
        XCTAssertLessThanOrEqual(trail.count,192)
        XCTAssertTrue(trail.allSatisfy { $0.alpha.isFinite && $0.alpha>0 &&
            $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite })
        XCTAssertEqual(scene.particles().count,scene.stars.count+scene.coreParticles().count+trail.count)
    }
    func testDiscHasDiffuseContinuumWithoutOverbrightCompactCores() {
        let scene=GalaxyScene(perGalaxy:800)
        let diffuse=scene.stars.filter { $0.size>0.075 && $0.alpha<0.24 }
        let resolved=scene.stars.filter { $0.size<0.050 && $0.alpha>0.25 }
        XCTAssertGreaterThan(diffuse.count,160)
        XCTAssertGreaterThan(resolved.count,160)
        let layers=scene.coreParticles()
        XCTAssertEqual(layers.count,6)
        for i in stride(from:0,to:layers.count,by:3) {
            XCTAssertGreaterThan(layers[i].size,layers[i+1].size)
            XCTAssertGreaterThan(layers[i+1].size,layers[i+2].size)
            XCTAssertLessThan(layers[i].alpha,0.10)
            XCTAssertLessThanOrEqual(layers[i+2].alpha,1.0)
        }
    }
}
