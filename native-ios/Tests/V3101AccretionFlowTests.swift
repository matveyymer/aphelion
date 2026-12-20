import XCTest
@testable import AphelionPhysics

final class V3101AccretionFlowTests: XCTestCase {
    func testStreamStartsBetweenBothStarsAndHitsDiskRim() throws {
        let path=V3101AccretionFlow.stream
        XCTAssertEqual(path.count,64)
        let start=try XCTUnwrap(path.first),end=try XCTUnwrap(path.last)
        XCTAssertEqual(start.x,V3101AccretionFlow.l1-0.004,accuracy:1e-8)
        XCTAssertGreaterThan(start.x,V3101AccretionFlow.primary.x+V3101AccretionFlow.diskRadius)
        XCTAssertLessThan(start.x,V3101AccretionFlow.donor.x)
        XCTAssertEqual(norm(end-V3101AccretionFlow.primary),V3101AccretionFlow.diskRadius,accuracy:1e-5)
        XCTAssertGreaterThan(abs(end.y),0.02)
        XCTAssertTrue(path.allSatisfy{$0.x.isFinite && $0.y.isFinite && $0.z==0})
    }

    func testPreviewProjectionUsesOrthonormalViewAndNeverLooksAlongSlab() {
        for angle in [-1.0,0.6,3.0] {
            let b=V3101AccretionFlow.camera(yaw:angle,inclination:2.4)
            for v in [b.right,b.up,b.towardViewer] {
                XCTAssertEqual(norm(v),1,accuracy:1e-12)
            }
            XCTAssertEqual(dot(b.right,b.up),0,accuracy:1e-12)
            XCTAssertEqual(dot(b.up,b.towardViewer),0,accuracy:1e-12)
            XCTAssertGreaterThan(b.towardViewer.z,0.19)
        }
    }
}
