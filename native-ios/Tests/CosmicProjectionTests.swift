import XCTest
@testable import AphelionPhysics

final class CosmicProjectionTests: XCTestCase {
    func testPortraitAndLandscapeFitTheSameShortAxis() {
        let portrait=CosmicProjection.focalLength(width:1179,height:2556)
        let landscape=CosmicProjection.focalLength(width:2556,height:1179)
        XCTAssertEqual(portrait,landscape)
        XCTAssertEqual(2*portrait*tan(0.4),1179,accuracy:1e-8)
    }

    func testObserverFollowsYawPitchAndZoomAroundOneCenter() {
        let a=CosmicProjection.orbitEye(distance:40,yaw:0,pitch:0)
        XCTAssertEqual(a,Vector(0,0,40))
        let b=CosmicProjection.orbitEye(distance:20,yaw:.pi/2,pitch:0)
        XCTAssertEqual(b.x,20,accuracy:1e-10)
        XCTAssertEqual(b.z,0,accuracy:1e-10)
        let c=CosmicProjection.orbitEye(distance:10,yaw:.pi/2,pitch:.pi/3)
        XCTAssertEqual(norm(c),10,accuracy:1e-10)
        XCTAssertGreaterThan(c.y,c.x)
    }

    func testCosmicParticleLayoutMatchesMetal() {
        XCTAssertEqual(MemoryLayout<SceneParticle>.stride,48)
        XCTAssertEqual(MemoryLayout<SceneParticle>.offset(of:\.position),0)
        XCTAssertEqual(MemoryLayout<SceneParticle>.offset(of:\.color),16)
        XCTAssertEqual(MemoryLayout<SceneParticle>.offset(of:\.alpha),32)
        XCTAssertEqual(MemoryLayout<SceneParticle>.offset(of:\.size),36)
    }
}
