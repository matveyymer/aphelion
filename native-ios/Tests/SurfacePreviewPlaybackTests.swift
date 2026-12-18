import XCTest
@testable import AphelionPhysics

final class SurfacePreviewPlaybackTests:XCTestCase {
    func testKnownFastAndRetrogradeBodiesUseActualRenderedRotation() throws {
        let jupiter=try XCTUnwrap(SurfacePreviewPlayback.rotationDays(id:"jupiter",fallback:4332.59))
        let venus=try XCTUnwrap(SurfacePreviewPlayback.rotationDays(id:"venus",fallback:224.7))
        XCTAssertEqual(jupiter,360/870.536,accuracy:1e-12)
        XCTAssertLessThan(venus,0)
        XCTAssertEqual(SurfacePreviewPlayback.rotationDays(id:"proxima-b",fallback:11.2),11.2)
        XCTAssertNil(SurfacePreviewPlayback.rotationDays(id:"unknown",fallback:0))
        XCTAssertEqual(SurfacePreviewPlayback.rateLimit(rotationDays:nil,fps:30),.infinity)
        XCTAssertEqual(SurfacePreviewPlayback.rateLimit(rotationDays:-0.24,fps:60),0.6,accuracy:1e-12)
    }

    func testCardClockSamplesSmoothSpinAcrossBatchesAndLongitudeWrap() throws {
        for fps in [30,60] {
            let period=try XCTUnwrap(SurfacePreviewPlayback.rotationDays(id:"jupiter",fallback:nil))
            let rate=SurfacePreviewPlayback.rateLimit(rotationDays:period,fps:fps)
            func state(_ day:Double)->MapMotionSample {
                MapMotionSample(day:day,bodies:[:])
            }
            var clock=MapPlayback(initial:state(10_000),wall:0)
            clock.setRate(rate,wall:0)
            clock.append([state(10_000+rate*0.18),state(10_000+rate*0.35)],wall:0)
            var last=try XCTUnwrap(CartographicFrame.angularElements(for:"jupiter",day:clock.day(at:0))).w
            for frame in 1...fps {
                let wall=Double(frame)/Double(fps)
                if frame%(fps/5)==0 {
                    clock.append([state(10_000+rate*(wall+0.19)),state(10_000+rate*(wall+0.34))],wall:wall)
                }
                let phase=try XCTUnwrap(CartographicFrame.angularElements(for:"jupiter",day:clock.day(at:wall))).w
                let delta=(phase-last+360).truncatingRemainder(dividingBy:360)
                XCTAssertEqual(delta,15,accuracy:1e-7)
                last=phase
            }
            let before=clock.day(at:1)
            clock.setRate(0,wall:1)
            XCTAssertEqual(clock.day(at:4),before,accuracy:1e-12)
        }
    }
}
