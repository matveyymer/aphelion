import XCTest
@testable import AphelionPhysics

final class BirthSceneVisualTests: XCTestCase {
    private func validate(_ frame: [SceneParticle], maximum: Int,
                          file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(frame.isEmpty, file:file, line:line)
        XCTAssertLessThanOrEqual(frame.count,maximum,file:file,line:line)
        XCTAssertTrue(frame.allSatisfy {
            $0.position.x.isFinite && $0.position.y.isFinite && $0.position.z.isFinite
                && $0.color.x.isFinite && $0.color.y.isFinite && $0.color.z.isFinite
                && $0.alpha.isFinite && $0.alpha>=0 && $0.size.isFinite && $0.size>0
        },file:file,line:line)
    }

    func testLateCosmicWebIsBoundedAndDeterministic() {
        let scene=BangScene()
        for epoch in [5.48,6.25,7.30,8.0] {
            let sceneParticles=scene.particles(at:epoch)
            validate(sceneParticles,maximum:16_000)
            XCTAssertEqual(sceneParticles.first?.position,scene.particles(at:epoch).first?.position)
        }
        let settling=scene.particles(at:7.3)
        let present=scene.particles(at:8.0)
        XCTAssertNotEqual(settling.first?.position,present.first?.position)
        XCTAssertTrue(present.contains { $0.alpha>0.7 && $0.size<0.02 })
        XCTAssertTrue(present.contains { $0.color.z>0.94 && $0.size<0.009 })
    }

    func testFormationLayersRemainBoundedThroughIgnitionAndDiskGrowth() {
        var scene=FormationScene(count:140)
        let initial=scene.particles()
        validate(initial,maximum:4200)
        XCTAssertFalse(initial.contains { $0.position == .zero && $0.alpha>0.3 })
        for _ in 0..<20 { scene.advance(4) }
        let accretion=scene.particles()
        validate(accretion,maximum:4200)
        XCTAssertNotNil(accretion.first { $0.position == .zero && $0.alpha>0.3 })
        XCTAssertGreaterThan(scene.stellarMass,0.0039)
        XCTAssertTrue(accretion.contains { abs($0.position.y)>3 && $0.color.z>0.95 })
        let innerDisk=accretion.filter {
            let r2=$0.position.x*$0.position.x+$0.position.z*$0.position.z
            return r2>0.3 && r2<22 && abs($0.position.y)<0.15 && $0.size<0.17
        }
        XCTAssertGreaterThan(innerDisk.count,40)
        XCTAssertEqual(scene.particles().map(\.position),accretion.map(\.position))
        scene.advance(1.5)
        XCTAssertNotEqual(scene.particles().prefix(100).map(\.position),accretion.prefix(100).map(\.position))
    }
}
