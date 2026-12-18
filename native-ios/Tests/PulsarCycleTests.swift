import XCTest
@testable import AphelionPhysics

final class PulsarCycleTests: XCTestCase {
    private let period=0.808

    private func projectedStep(_ a:Vector,_ b:Vector)->Double {
        atan2(a.x*b.y-a.y*b.x,a.x*b.x+a.y*b.y)
    }

    func testRadioBeamsCompleteOneForwardTurnWithoutCollapsing() {
        let samples=720
        var rotation=0.0
        for i in 0..<samples {
            let t=period*Double(i)/Double(samples)
            let next=period*Double(i+1)/Double(samples)
            let a=Pulsar.axis(seconds:t,period:period,radio:true)
            let b=Pulsar.axis(seconds:next,period:period,radio:true)
            XCTAssertGreaterThan(hypot(a.x,a.y),0.55)
            let step=projectedStep(a,b)
            XCTAssertGreaterThan(step,0,"Projection reversed at phase sample \(i)")
            rotation+=step
        }
        XCTAssertEqual(rotation,2*Double.pi,accuracy:1e-10)
    }

    func testFrameIntervalsAt30And60FPSRemainForwardAndBounded() {
        for fps in [30.0,60.0] {
            for i in 0..<360 {
                let t=period*Double(i)/360
                let a=Pulsar.axis(seconds:t,period:period,radio:true)
                let b=Pulsar.axis(seconds:t+1/fps,period:period,radio:true)
                let step=projectedStep(a,b)
                XCTAssertGreaterThan(step,0)
                XCTAssertLessThan(step,0.35*30/fps)
            }
        }
    }

    func testBeamAndShaderPhaseMatchAcrossTheLoop() {
        for base in [0.0,-1.7,4_000_000.0] {
            let a=Pulsar.frame(seconds:base,period:period,radio:true)
            let b=Pulsar.frame(seconds:base+period,period:period,radio:true)
            XCTAssertLessThan(norm(a.magneticAxis-b.magneticAxis),1e-8)
            XCTAssertEqual(a.phase.x,b.phase.x,accuracy:1e-8)
            XCTAssertEqual(a.phase.y,b.phase.y,accuracy:1e-8)
        }
        let dt=1e-6
        let last=Pulsar.frame(seconds:period-dt,period:period,radio:true)
        let first=Pulsar.frame(seconds:dt,period:period,radio:true)
        let end=Pulsar.frame(seconds:period,period:period,radio:true)
        let incoming=end.magneticAxis-last.magneticAxis
        let outgoing=first.magneticAxis-end.magneticAxis
        XCTAssertLessThan(norm(incoming-outgoing),1e-9)
        XCTAssertGreaterThan(projectedStep(last.magneticAxis,first.magneticAxis),0)
    }

    func testPhysicalConeAngleAndThermalPresentationArePreservedPerProfile() {
        for (radio,angle) in [(true,0.86),(false,0.31)] {
            for i in 0..<20 {
                let rotation=Pulsar.frame(seconds:period*Double(i)/20,period:period,radio:radio)
                XCTAssertEqual(norm(rotation.magneticAxis),1,accuracy:1e-12)
                XCTAssertEqual(dot(rotation.magneticAxis,Pulsar.spinAxis(radio:radio)),cos(angle),accuracy:1e-12)
            }
        }
        let thermal=Pulsar.spinAxis(radio:false)
        XCTAssertEqual(thermal.x,sin(0.43)*sin(0.44),accuracy:1e-12)
        XCTAssertEqual(thermal.y,sin(0.43)*cos(0.44),accuracy:1e-12)
        XCTAssertEqual(thermal.z,cos(0.43),accuracy:1e-12)
    }
}
