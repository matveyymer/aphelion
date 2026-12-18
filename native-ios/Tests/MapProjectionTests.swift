import XCTest
@testable import AphelionPhysics

final class MapProjectionTests: XCTestCase {
    func testTakingOverCameraKeepsTheFrameAndDoesNotResumeFollowingOnRelease() {
        let target=Vector(188_000,-120_000,50_000)
        let body=target+Vector(0.000_04,0.000_03,-0.000_02)
        let size=SIMD2<Double>(390,760)
        for side in [false,true] {
            var viewport=MapCameraViewport(scale:1e6,pan:SIMD2(20,-32))
            let before=viewport.projection(size:size,following:target,side:side)
            viewport.beginManual(following:target)
            let start=viewport.projection(size:size,following:target,side:side)
            XCTAssertEqual(before.point(body),start.point(body))

            let drag=SIMD2<Double>(73.5,-21.75),next=target+Vector(0.01,-0.02,0.03)
            viewport.translate(drag)
            let released=viewport.projection(size:size,following:next,side:side)
            let expected=start.point(body)+drag
            XCTAssertEqual(released.point(body).x,expected.x,accuracy:1e-9)
            XCTAssertEqual(released.point(body).y,expected.y,accuracy:1e-9)
        }
    }

    func testInterruptingAutoflightUsesItsCurrentOriginNotItsDestination() {
        let center=Vector(2,-1,4)
        var viewport=MapCameraViewport(center:center,scale:5000,pan:SIMD2(32,9))
        viewport.beginManual(following:Vector(190,300,-70))
        XCTAssertEqual(viewport.center,center)
        XCTAssertEqual(viewport.scale,5000)
        XCTAssertEqual(viewport.pan,SIMD2(32,9))
    }

    func testPinchKeepsWorldPointUnderTheMovingCentroid() {
        let center=Vector(0,0,0),body=Vector(2,1,-1)
        let size=SIMD2<Double>(400,800)
        var viewport=MapCameraViewport(center:center,scale:60,pan:SIMD2(12,34))
        let old=viewport.projection(size:size,following:nil,side:false).point(body)
        let next=old+SIMD2<Double>(17,-26)
        viewport.zoom(by:2.1,from:old,to:next,size:size)
        let p=viewport.projection(size:size,following:nil,side:false).point(body)
        XCTAssertEqual(p.x,next.x,accuracy:1e-10)
        XCTAssertEqual(p.y,next.y,accuracy:1e-10)
    }

    func testOrbitAnchorAndBodyProjectTogetherThroughoutPan() throws {
        let host=Vector(100_000,20_000,-30_000)
        let delta=Vector(0.02,0,0)
        let body=host+delta, a=0.02
        let ellipse=try XCTUnwrap(OsculatingOrbit(position:delta,velocity:Vector(0,(1/a).squareRoot(),0),gm:1,origin:host))
        let orbit=try XCTUnwrap(OrbitMapPath(ellipse:ellipse,relativePosition:delta,displayedPosition:body))
        let size=SIMD2<Double>(390,760)
        for side in [true,false] {
            var viewport=MapCameraViewport(center:body,scale:1e8)
            for step in 0..<10 {
                let frame=viewport.projection(size:size,following:host,side:side)
                let marker=frame.point(body)
                let segments=orbit.segments(in:frame)
                XCTAssertTrue(segments.contains{$0.a==marker || $0.b==marker},"pan step \(step)")
                viewport.translate(SIMD2(7,-5))
            }
        }
    }

    func testLongOffscreenLinesAreClippedBeforeCastingToFloat() throws {
        let p=MapProjection(origin:.zero,size:SIMD2(400,800),center:SIMD2(200,400),scale:10,side:false)
        let line=try XCTUnwrap(p.clip(SIMD2(-1e12,200),SIMD2(1e12,200)))
        XCTAssertEqual(line.0,SIMD2(-2,200))
        XCTAssertEqual(line.1,SIMD2(402,200))
        XCTAssertNil(p.clip(SIMD2(-1e12,-20),SIMD2(1e12,-20)))
    }
}

final class MapMarkerStyleTests:XCTestCase {
    func testTinyPlanetsHaveASeparateSizeIndependentGuide() {
        XCTAssertEqual(MapMarkerStyle.planetGuideOpacity(category:"planet",id:"mercury",radius:2),1)
        XCTAssertEqual(MapMarkerStyle.planetGuideOpacity(category:"planet",id:"mercury",radius:10),0)
        XCTAssertGreaterThan(MapMarkerStyle.planetGuideOpacity(category:"exo",id:"proximab",radius:4),0)
        XCTAssertEqual(MapMarkerStyle.planetGuideOpacity(category:"planet",id:"sun",radius:2),0)
        for category in ["moon","craft","scope","meteor","comet","star"] {
            XCTAssertEqual(MapMarkerStyle.planetGuideOpacity(category:category,id:"test",radius:2),0)
        }
    }
}
