import XCTest
@testable import AphelionPhysics

final class MapPlaybackTests: XCTestCase {
    private func sample(_ day: Double) -> MapMotionSample {
        MapMotionSample(day:day,bodies:["probe":MapMotionState(position:Vector(day,0,0),velocity:Vector(1,0,0))])
    }

    func testRenderingBetweenVerifiedSamplesAt30And60FPS() throws {
        for fps in [30,60] {
            var playback=MapPlayback(initial:sample(0),wall:10)
            playback.setRate(0.6,wall:10)
            playback.append([sample(0.07),sample(0.14),sample(0.23)],wall:10)
            for frame in 0...fps/3 {
                let wall=10+Double(frame)/Double(fps)
                let state=playback.sample(at:wall)
                let expected=Double(frame)*0.6/Double(fps)
                XCTAssertEqual(state.day,expected,accuracy:1e-12)
                XCTAssertEqual(try XCTUnwrap(state.bodies["probe"]).position.x,expected,accuracy:1e-12)
            }
        }
    }

    func testLateBatchDoesNotCauseCatchUpJumpAndRateChangeIsContinuous() {
        var playback=MapPlayback(initial:sample(0),wall:0)
        playback.setRate(1,wall:0)
        playback.append([sample(0.1),sample(0.2)],wall:0)
        XCTAssertEqual(playback.day(at:7),0.2)
        playback.append([sample(0.3),sample(0.4)],wall:7)
        XCTAssertEqual(playback.day(at:7),0.2)
        XCTAssertEqual(playback.day(at:7.05),0.25,accuracy:1e-12)
        playback.setRate(0.5,wall:7.05)
        XCTAssertEqual(playback.day(at:7.05),0.25,accuracy:1e-12)
        XCTAssertEqual(playback.day(at:7.15),0.30,accuracy:1e-12)
    }

    func testFastTargetStaysInTheSameScreenPositionAfterZoomAndPan() throws {
        let viewportSize=SIMD2<Double>(390,760)
        var viewport=MapCameraViewport(scale:1e7)
        let center=viewportSize/2
        viewport.zoom(by:2,from:center,to:center,size:viewportSize)
        viewport.translate(SIMD2(12,-8))
        var playback=MapPlayback(initial:sample(0),wall:0)
        playback.setRate(1,wall:0)
        playback.append([sample(0.09),sample(0.18)],wall:0)
        for frame in 0...10 {
            let point=try XCTUnwrap(playback.sample(at:Double(frame)/60).bodies["probe"]).position
            let projection=viewport.projection(size:viewportSize,following:point,side:false)
            XCTAssertEqual(projection.point(point),center+SIMD2(12,-8))
        }
        XCTAssertNil(viewport.center)
    }

    func testFastFollowRateAndIntegrationBatchesAreBounded() {
        XCTAssertEqual(MapPlayback.followRateLimit(period:0.064,fps:30),0.24,accuracy:1e-12)
        XCTAssertEqual(MapPlayback.followRateLimit(period:0.064,fps:60),0.48,accuracy:1e-12)
        XCTAssertEqual(MapPlayback.followRateLimit(period:nil,fps:60),.infinity)
        var playback=MapPlayback(initial:sample(0),wall:0)
        playback.setRate(7,wall:0)
        let targets=playback.targets(at:0,from:0,period:nil)
        XCTAssertLessThanOrEqual(targets.count,14)
        XCTAssertGreaterThan(targets.count,1)
        for (previous,next) in zip([0]+targets,targets) {
            XCTAssertLessThanOrEqual(next-previous,0.0750000001)
        }
        playback.setRate(0.24,wall:0)
        let close=playback.targets(at:0,from:0,period:0.064)
        XCTAssertGreaterThan(close.count,1)
        for (previous,next) in zip([0]+close,close) {
            XCTAssertLessThanOrEqual(next-previous,0.064/12+1e-12)
        }
    }

    func testOrbitAnchorFollowsTheInterpolatedBodyWithoutDetaching() throws {
        let gm=0.001, origin=Vector(103_000,-57_000,40_000), radius=0.012
        let w=sqrt(gm/(radius*radius*radius))
        func key(_ day: Double) -> MapMotionSample {
            let theta=w*day
            let p=Vector(radius*cos(theta),radius*sin(theta),0)
            let v=Vector(-w*p.y,w*p.x,0)
            return MapMotionSample(day:day,bodies:["host":MapMotionState(position:origin,velocity:.zero),
                                                   "moon":MapMotionState(position:origin+p,velocity:v)])
        }
        var playback=MapPlayback(initial:key(0),wall:0)
        playback.setRate(0.005,wall:0)
        playback.append([key(0.001),key(0.002)],wall:0)
        let state=playback.sample(at:0.3)
        let reference=MapOrbitReference(host:"host",gm:gm,missionInterval:nil)
        let path=try XCTUnwrap(reference.path(for:"moon",in:state))
        XCTAssertEqual(path.anchor,state.bodies["moon"]?.position)
        let relativeOffset=try XCTUnwrap(state.bodies["moon"]?.position)-origin
        XCTAssertEqual(norm(relativeOffset),radius,accuracy:1e-8)
        let mission=MapOrbitReference(host:"host",gm:gm,missionInterval:0...1)
        XCTAssertNil(mission.path(for:"moon",in:state))
    }

    func testMissionSampleRetainsPublishedHermitePositionAndVelocity() throws {
        let track=SpacecraftEphemeris.Track(id:1,first:0,step:2,states:[[0,0,0,0,0,0],[4,0,0,4,0,0]])
        let state=try XCTUnwrap(track.state(at:1))
        XCTAssertEqual(state.position,Vector(1,0,0))
        XCTAssertEqual(state.velocity,Vector(2,0,0))
        XCTAssertEqual(track.position(at:1),state.position)
        XCTAssertNil(track.state(at:2.1))
    }

    func testUniverseSuppliesHeliocentricAndSatelliteVelocities() throws {
        let native = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(native.appendingPathComponent("Resources/catalog.json"))
        var universe=try Universe.create(catalog:catalog,ephemeris:nil,lunar:nil,craft:nil,day:0)
        let a=universe.mapSample()
        let dt=0.5/86400
        try universe.advance(to:dt)
        let b=universe.mapSample()
        for id in ["earth","io","phobos","proximab"] {
            let x=try XCTUnwrap(a.bodies[id],id),y=try XCTUnwrap(b.bodies[id],id)
            XCTAssertGreaterThan(norm(x.velocity),0,id)
            XCTAssertLessThan(norm((y.position-x.position)/dt-x.velocity),4e-5,id)
        }
    }
}
