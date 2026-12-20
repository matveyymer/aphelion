import Foundation
import XCTest
@testable import AphelionPhysics

final class NearbyStarLODTests:XCTestCase {
    private func projection(scale:Double,pan:Double=0,side:Bool=false)->MapProjection {
        .init(origin:.zero,size:.init(400,800),center:.init(200+pan,400),scale:scale,side:side)
    }

    func testMovingViewportDoesNotSwapAdjacentPoints() {
        let index=NearbyStarLOD(positions:[Vector(27_000,23_000,18_000),Vector(45_000,38_000,20_000),Vector(-22_000,-30_000,-15_000)])
        let p=projection(scale:0.0009)
        let before=index.sample(for:p)
        let after=index.sample(for:projection(scale:p.scale,pan:9))
        XCTAssertEqual(before.map(\.id),after.map(\.id))
        XCTAssertEqual(before.map(\.opacity),after.map(\.opacity))
        XCTAssertFalse(before.isEmpty)
    }

    func testPyramidCrossfadesAtScaleBoundary() throws {
        let index=NearbyStarLOD(positions:[Vector(1_000,0,0),Vector(20_000,0,0)])
        let boundary=44/32_768.0
        let justBefore=index.sample(for:projection(scale:boundary*(1-1e-6)))
        let justAfter=index.sample(for:projection(scale:boundary*(1+1e-6)))
        for id in 0...1 {
            let a=justBefore.first{$0.id==id}?.opacity ?? 0
            let b=justAfter.first{$0.id==id}?.opacity ?? 0
            XCTAssertEqual(a,b,accuracy:0.001)
        }
        XCTAssertEqual(try XCTUnwrap(justBefore.first{$0.id==0}).opacity,1,accuracy:0.001)
    }

    func testCloseZoomSkipsBackgroundWorkAndSideViewFindsStar() {
        let index=NearbyStarLOD(positions:[Vector(50_000,2_000_000,30_000)])
        XCTAssertTrue(index.sample(for:projection(scale:5)).isEmpty)
        XCTAssertEqual(index.sample(for:projection(scale:0.001,side:true)).map(\.id),[0])
        XCTAssertTrue(index.sample(for:projection(scale:0.001)).isEmpty)
    }
}
