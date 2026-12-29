import Foundation
import XCTest
@testable import AphelionPhysics

final class MapRecoveryTests:XCTestCase {
    func testInterruptedOrionFrameRetargetsToResolvedSolarSystemBody() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let orion=try XCTUnwrap(vector(catalog.byID["m42"]?.position))
        let radius=try XCTUnwrap(NebulaCatalog.records["m42"]).radiusAU
        let positions=["m42":orion,"sun":Vector.zero,"mars":Vector(1.3,0.5,0.02)]
        let size=SIMD2<Double>(390,844)
        let cloudScale=NebulaMapProjection.maximumZoom(radius:radius,size:size)
        // The camera is still on the actual Orion frame but the previous
        // follow target may still be Sun because its flight was interrupted.
        let interrupted=MapCameraViewport(center:orion,scale:cloudScale,pan:.zero)
        for perspective in [false,true] {
            var cloud=interrupted.projection(size:size,following:positions["sun"],side:false)
            if perspective {cloud.cameraBasis=MapOrbitCamera().basis}
            XCTAssertFalse(MapCloudRecovery.shouldResetForDestination("m42",projection:cloud,positions:positions))
            for id in ["sun","mars"] {
                XCTAssertTrue(MapCloudRecovery.shouldResetForDestination(id,projection:cloud,positions:positions))
                let body=try XCTUnwrap(catalog.byID[id])
                let bodyRadius=try XCTUnwrap(MapBodyPresentation.displayRadiusKm(for:body))
                // Same clean tracking viewport as MapCamera.animate, with
                // no inherited cloud pan, huge billboard or old world center.
                let approach=MapCameraViewport(center:nil,scale:MapBodyPresentation.approachScale(radiusKm:bodyRadius))
                var restored=approach.projection(size:size,following:positions[id],side:false)
                if perspective {restored.cameraBasis=MapOrbitCamera().basis}
                let target=try XCTUnwrap(positions[id])
                XCTAssertEqual(restored.point(target),size/2)
                let localScale=try XCTUnwrap(restored.localScale(at:target))
                let screenRadius=localScale*bodyRadius/149_597_870.7
                XCTAssertEqual(screenRadius,72,accuracy:1e-8)
                XCTAssertEqual(MapBodyPresentation.dotOpacity(projectedRadius:screenRadius),0)
                XCTAssertFalse(MapCloudRecovery.shouldResetForDestination(id,projection:restored,positions:positions))
            }
        }
    }

    func testOrdinaryOverviewAndDistantNebulaDoNotResetCamera() {
        let size=SIMD2<Double>(390,844)
        let positions=["sun":Vector.zero,"m42":Vector(10_166_961,82_602_935,-45_520_479)]
        for scale in [5.0,1000,1e8] {
            var map=MapCameraViewport(center:nil,scale:scale).projection(size:size,following:positions["sun"],side:false)
            XCTAssertFalse(MapCloudRecovery.shouldResetForDestination("earth",projection:map,positions:positions))
            map.cameraBasis=MapOrbitCamera().basis
            XCTAssertFalse(MapCloudRecovery.shouldResetForDestination("earth",projection:map,positions:positions))
        }
    }

    func testTemporaryAtlasFailureCanRetryWithoutDecodingEveryFrame() {
        var policy=MapTextureRetry()
        let earth="earth:128"
        XCTAssertTrue(policy.permits(earth,at:0))
        policy.failed(earth,at:0)
        XCTAssertFalse(policy.permits(earth,at:1.999))
        XCTAssertTrue(policy.permits(earth,at:2))
        XCTAssertTrue(policy.permits("mars:128",at:0.1))
        policy.failed(earth,at:2)
        XCTAssertFalse(policy.permits(earth,at:5.999))
        XCTAssertTrue(policy.permits(earth,at:6))
        for _ in 0..<10 {policy.failed(earth,at:100)}
        XCTAssertFalse(policy.permits(earth,at:129.999))
        XCTAssertTrue(policy.permits(earth,at:130))
        policy.succeeded(earth)
        XCTAssertTrue(policy.permits(earth,at:131))
        policy.failed(earth,at:131)
        XCTAssertTrue(policy.permits(earth,at:133))
    }
}
