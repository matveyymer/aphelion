import Foundation
import XCTest
@testable import AphelionPhysics

final class MapCameraFlightTests: XCTestCase {
    func testRetargetStartsExactlyAtPreviousFlightFrame() {
        let start=MapCameraFlight.Pose(center:Vector(300_000,0,0),scale:720_000,pan:SIMD2(-53,19))
        let venus=Vector(0.4,0.5,0.02)
        let earlier=MapCameraFlight(start:start,target:venus,goal:1_780_000)
        let held=earlier.pose(progress:0.55,target:venus)
        let newTarget=Vector(-0.8,0.1,0)
        let next=MapCameraFlight(start:held,target:newTarget,goal:900_000)
        let first=next.pose(progress:0,target:newTarget)
        XCTAssertEqual(first.center,held.center)
        XCTAssertEqual(first.scale,held.scale)
        XCTAssertEqual(first.pan,held.pan)
        let last=next.pose(progress:1,target:newTarget)
        XCTAssertEqual(last.center,newTarget)
        XCTAssertEqual(last.scale,900_000)
        XCTAssertEqual(last.pan,.zero)
    }

    func testCaptionStaysOutsidePlanetAtEveryZoom() throws {
        let below=try XCTUnwrap(MapLabelPlacement.verticalCenter(bodyY:410,radius:70,viewportHeight:850))
        XCTAssertGreaterThan(below,480)
        let above=try XCTUnwrap(MapLabelPlacement.verticalCenter(bodyY:790,radius:70,viewportHeight:850))
        XCTAssertLessThan(above,720)
        XCTAssertNil(MapLabelPlacement.verticalCenter(bodyY:420,radius:500,viewportHeight:850))
    }

    func testDistantFlightRetreatsGentlyBeforeItTravelsAndApproaches() {
        let start=MapCameraFlight.Pose(center:.zero,scale:1e6,pan:.zero)
        let target=Vector(2e6,0,0)
        let path=MapCameraFlight(start:start,target:target,goal:1e6)
        XCTAssertEqual(path.mode,.distant)
        let first=path.pose(progress:1/(30*path.duration),target:target)
        XCTAssertEqual(first.center,start.center)
        XCTAssertGreaterThan(first.scale,0.95*start.scale)
        XCTAssertLessThan(first.scale,start.scale)
        let wide=path.pose(progress:path.retreatTime/path.duration,target:target)
        let across=path.pose(progress:(path.retreatTime+path.travelTime*0.5)/path.duration,target:target)
        let closing=path.pose(progress:(path.retreatTime+path.travelTime+path.approachTime*0.5)/path.duration,target:target)
        XCTAssertEqual(wide.center,start.center)
        XCTAssertEqual(across.center.x,target.x/2,accuracy:1e-8)
        XCTAssertEqual(across.scale,wide.scale,accuracy:1e-10)
        XCTAssertEqual(closing.center,target)
        XCTAssertGreaterThan(closing.scale,across.scale)
    }

    func testVisibleTargetMovesDirectlyAndIgnoresUnprojectedDepth() {
        let start=MapCameraFlight.Pose(center:.zero,scale:100,pan:.zero)
        let target=Vector(0.45,0.1,40)
        let path=MapCameraFlight(start:start,target:target,goal:180)
        XCTAssertEqual(path.mode,.nearby)
        let first=path.pose(progress:0.2,target:target)
        XCTAssertGreaterThan(first.center.x,0)
        for i in 0...20 {
            let p=path.pose(progress:Double(i)/20,target:target)
            XCTAssertGreaterThanOrEqual(p.scale,100-1e-10)
        }
        XCTAssertEqual(MapCameraFlight(start:start,target:target,goal:180,side:true).mode,.distant)
    }

    func testAnimatedDoubleTapKeepsThePointUnderTheFinger() {
        let p=MapPointZoom(scale:140,targetScale:280,pan:SIMD2(34,-20),anchor:SIMD2(80,90))
        let world=(p.anchor-p.pan)/p.scale
        for t in [0.0,0.25,0.5,0.75,1.0] {
            let sample=p.pose(progress:t)
            let rendered=sample.pan+world*sample.scale
            XCTAssertEqual(rendered.x,p.anchor.x,accuracy:1e-12)
            XCTAssertEqual(rendered.y,p.anchor.y,accuracy:1e-12)
        }
    }

    func testApproachFromNebulaKeepsExactTargetDuringFinalZoom() {
        let start=MapCameraFlight.Pose(center:Vector(401_020_310,-85_461_234,55_000_000),
                                       scale:0.0003,pan:SIMD2(18,-30))
        let target=Vector(0.123456789,-1.23456789,0.987654321)
        let flight=MapCameraFlight(start:start,target:target,goal:5e9)
        XCTAssertEqual(flight.mode,.distant)
        let approach=flight.pose(progress:0.98,target:target)
        XCTAssertEqual(approach.center,target)
        XCTAssertEqual(approach.pan,.zero)
        XCTAssertGreaterThan(approach.scale,1e9)
    }

    func testMapCanFrameSmallMoonsCometsAndRadiuslessExoplanets() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let disks=catalog.objects.filter { ["moon","comet","planet","dwarf","exo","star"].contains($0.category) }
        XCTAssertTrue(disks.contains { $0.category=="exo" && $0.radius==nil })
        XCTAssertTrue(disks.contains { $0.id=="67p" })
        for body in disks {
            let radius=try XCTUnwrap(MapBodyPresentation.displayRadiusKm(for:body),body.id)
            if let measured=body.radius {XCTAssertEqual(radius,measured,body.id)}
            else {XCTAssertEqual(body.category,"exo")}
            let scale=MapCameraViewport.boundedScale(MapBodyPresentation.approachScale(radiusKm:radius))
            XCTAssertEqual(radius/149_597_870.7*scale,72,accuracy:1e-9,body.id)
        }
        for body in catalog.objects where body.category=="nebula" || body.mode=="track" {
            XCTAssertNil(MapBodyPresentation.displayRadiusKm(for:body),body.id)
        }
    }
}
