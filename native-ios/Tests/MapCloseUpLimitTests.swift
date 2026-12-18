import XCTest
@testable import AphelionPhysics

final class MapCloseUpLimitTests: XCTestCase {
    func testPinchContinuesBeyondPriorBodyScreenCap() {
        let size=SIMD2<Double>(390,760), midpoint=size/2
        let radius=69911.0/149597870.7
        var viewport=MapCameraViewport(center:.zero,scale:0.44*size.x/radius)
        viewport.zoom(by:4,from:midpoint,to:midpoint,size:size)
        XCTAssertGreaterThan(2*radius*viewport.scale,3*size.x)
        XCTAssertEqual(viewport.pan,.zero)
    }

    func testDoubleTapContinuesBeyondPriorBodyScreenCap() {
        let radius=1821.6/149597870.7
        let initial=0.44*390/radius
        let goal=min(MapCameraViewport.maximumScale,2*initial)
        let zoom=MapPointZoom(scale:initial,targetScale:goal,pan:.zero,anchor:.zero)
        XCTAssertEqual(zoom.pose(progress:1).scale,2*initial)
    }

    func testExtremelyLargeGestureUsesOnlyNumericProtection() {
        var viewport=MapCameraViewport()
        viewport.zoom(by:1e300,from:.zero,to:.zero,size:SIMD2<Double>(390,760))
        XCTAssertEqual(viewport.scale,MapCameraViewport.maximumScale)
        XCTAssertTrue(viewport.pan.x.isFinite && viewport.pan.y.isFinite)
    }
}
