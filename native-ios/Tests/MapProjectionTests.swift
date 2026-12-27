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

    func testSpatialMapPerspectiveAndNearPlane() throws {
        var p=MapProjection(origin:.zero,size:SIMD2(400,800),center:SIMD2(200,400),scale:100,side:false)
        p.cameraBasis=MapOrbitCamera(yaw:0,pitch:Double.pi/2).basis
        let near=Vector(0.5,0,1.2),far=Vector(0.5,0,-1.2)
        XCTAssertGreaterThan(try XCTUnwrap(p.localScale(at:near)),try XCTUnwrap(p.localScale(at:far)))
        XCTAssertGreaterThan(p.point(near).x,p.point(far).x)
        XCTAssertNil(p.localScale(at:Vector(0,0,7)))
        let segment=try XCTUnwrap(p.projectSegment(Vector(-0.3,0,1),Vector(0.01,0,6)))
        XCTAssertTrue(segment.1.x.isFinite)
        XCTAssertFalse(p.includesSphere(center:Vector(0,0,8),radius:0.25))
    }

    func testSpatialRotationKeepsFocalObjectCenteredAndBasisOrthonormal() {
        var camera=MapOrbitCamera()
        camera.rotate(horizontal:200,vertical:-300)
        let focus=Vector(203_000,180_000,-97_000),size=SIMD2<Double>(390,760)
        var p=MapProjection(origin:focus,size:size,center:size/2,scale:70,side:false)
        p.cameraBasis=camera.basis
        XCTAssertEqual(p.point(focus),size/2)
        XCTAssertEqual(norm(p.viewCoordinates(Vector(1,2,3))),sqrt(14),accuracy:1e-12)
    }

    func testOrbitPerspectiveSharesMarkerAnchor() throws {
        let delta=Vector(0.02,0,0)
        let ellipse=try XCTUnwrap(OsculatingOrbit(position:delta,velocity:Vector(0,sqrt(50),0),gm:1,origin:.zero))
        let orbit=try XCTUnwrap(OrbitMapPath(ellipse:ellipse,relativePosition:delta,displayedPosition:delta))
        let size=SIMD2<Double>(390,760)
        var p=MapProjection(origin:delta,size:size,center:size/2,scale:24_000,side:false)
        p.cameraBasis=MapOrbitCamera().basis
        let marker=p.point(delta)
        XCTAssertTrue(orbit.segments(in:p).contains{$0.a==marker || $0.b==marker})
    }

    func testLongOffscreenLinesAreClippedBeforeCastingToFloat() throws {
        let p=MapProjection(origin:.zero,size:SIMD2(400,800),center:SIMD2(200,400),scale:10,side:false)
        let line=try XCTUnwrap(p.clip(SIMD2(-1e12,200),SIMD2(1e12,200)))
        XCTAssertEqual(line.0,SIMD2(-2,200))
        XCTAssertEqual(line.1,SIMD2(402,200))
        XCTAssertNil(p.clip(SIMD2(-1e12,-20),SIMD2(1e12,-20)))
    }
    func testStaticPopulationBoundsKeepVisiblePointsAndCullDistantSystems() {
        let size=SIMD2<Double>(400,800)
        let radius=100_000.0
        for side in [false,true] {
            let solar=MapProjection(origin:.zero,size:size,center:size/2,scale:0.001,side:side)
            XCTAssertTrue(solar.includesProjectedSphere(center:.zero,radius:radius))
            let distant=MapProjection(origin:Vector(4_000_000,0,0),size:size,center:size/2,scale:0.01,side:side)
            XCTAssertFalse(distant.includesProjectedSphere(center:.zero,radius:radius))
            let nearEdge=MapProjection(origin:Vector(115_000,0,0),size:size,center:size/2,scale:0.01,side:side)
            XCTAssertTrue(nearEdge.includesProjectedSphere(center:.zero,radius:radius))
        }
        var spatial=MapProjection(origin:Vector(4_000_000,0,0),size:size,center:size/2,scale:0.01,side:false)
        spatial.cameraBasis=MapOrbitCamera(yaw:0,pitch:Double.pi/2).basis
        XCTAssertFalse(spatial.includesProjectedSphere(center:.zero,radius:radius))
        spatial=MapProjection(origin:.zero,size:size,center:size/2,scale:0.001,side:false,
                              cameraBasis:MapOrbitCamera().basis)
        XCTAssertTrue(spatial.includesProjectedSphere(center:.zero,radius:radius))
    }

    func testNebulaProjectionStaysFiniteInsideCloudAtExtremeZoom() throws {
        let size=SIMD2<Double>(390,760)
        let world=Vector(94_000_000,-56_000_000,34_000_000)
        let radius=1_264_821.54
        let basis=MapOrbitCamera(yaw:0,pitch:Double.pi/2).basis
        for relativeDistance in [7.5,2.0,1.001,1.0,0.999,0.1,1e-10] {
            let p=MapProjection(origin:world,size:size,center:size/2,
                                scale:390*0.86/(radius*relativeDistance),side:false,cameraBasis:basis)
            let view=try XCTUnwrap(NebulaMapProjection(projection:p,world:world,radius:radius))
            let ray=try XCTUnwrap(view.interval(at:size/2))
            XCTAssertTrue(ray.lowerBound.isFinite && ray.upperBound.isFinite)
            XCTAssertEqual(ray.lowerBound,max(0,relativeDistance-1),accuracy:1e-10)
            XCTAssertEqual(ray.upperBound,relativeDistance+1,accuracy:1e-10)
        }
        let inside=MapProjection(origin:world,size:size,center:size/2,scale:1e10,
                                 side:false,cameraBasis:basis)
        let view=try XCTUnwrap(NebulaMapProjection(projection:inside,world:world,radius:radius))
        for x in [0.0,195,390] {
            for y in [0.0,380,760] {
                let ray=try XCTUnwrap(view.interval(at:SIMD2(x,y)))
                XCTAssertEqual(ray.lowerBound,0)
                XCTAssertEqual(ray.upperBound,1,accuracy:1e-10)
            }
        }
    }

    func testNebulaCenterBehindCameraCanStillIntersectRay() throws {
        let size=SIMD2<Double>(400,800),world=Vector(0,0,50)
        let p=MapProjection(origin:.zero,size:size,center:size/2,scale:344/10,side:false,
                            cameraBasis:MapOrbitCamera(yaw:0,pitch:Double.pi/2).basis)
        XCTAssertNil(p.localScale(at:world))
        let cloud=try XCTUnwrap(NebulaMapProjection(projection:p,world:world,radius:100))
        XCTAssertEqual(try XCTUnwrap(cloud.interval(at:size/2)).upperBound,0.6,accuracy:1e-12)
    }

    func testCloudZoomKeepsCameraInsideButAvoidsExtremeBillboardMagnification() throws {
        let size=SIMD2<Double>(390,760),mid=size/2
        for record in NebulaCatalog.records.values {
            let radius=record.radiusAU
            let limit=NebulaMapProjection.maximumZoom(radius:radius,size:size)
            var view=MapCameraViewport(center:.zero,scale:100/radius)
            view.zoom(by:1e20,from:mid,to:mid,size:size,maximum:limit)
            XCTAssertEqual(view.scale,limit,accuracy:1e-12)
            XCTAssertEqual(radius*view.scale,1560,accuracy:1e-9)
            XCTAssertTrue(NebulaMapProjection.isDeepZoom(scale:view.scale,radius:radius,size:size))
            var projection=view.projection(size:size,following:nil,side:false)
            projection.cameraBasis=MapOrbitCamera().basis
            let volume=try XCTUnwrap(NebulaMapProjection(projection:projection,world:.zero,radius:radius))
            XCTAssertLessThan(norm(volume.eye),1)
            XCTAssertEqual(try XCTUnwrap(volume.interval(at:mid)).lowerBound,0)
        }
    }

    func testVolumeRasterBudgetIsIndependentOfFullMapResolution() {
        let volume=NebulaMapProjection.volumeRasterSize(width:1179,height:2556)
        XCTAssertEqual(volume.y,840)
        XCTAssertLessThan(volume.x*volume.y,1179*2556/8)
        XCTAssertEqual(Double(volume.x)/Double(volume.y),1179.0/2556.0,accuracy:0.002)
        XCTAssertEqual(NebulaMapProjection.volumeRasterSize(width:360,height:760),SIMD2(360,760))
    }

    func testExtremeCloudPanUsesUncappedNormalizedCoordinates() {
        let size=SIMD2<Double>(400,800),radius=1.264e16
        let point=SIMD2<Double>(radius*0.55,-radius*0.3)
        let offset=NebulaMapProjection.normalizedOffset(point:point,radius:radius)
        XCTAssertEqual(offset.x,-0.55,accuracy:1e-12)
        XCTAssertEqual(offset.y,-0.3,accuracy:1e-12)
        XCTAssertTrue(NebulaMapProjection.coversDisplay(point:point,radius:radius,size:size))
        XCTAssertFalse(NebulaMapProjection.coversDisplay(point:point*3,radius:radius,size:size))
        XCTAssertFalse(NebulaMapProjection.coversDisplay(point:size/2,radius:40,size:size))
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
