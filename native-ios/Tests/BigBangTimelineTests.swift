import XCTest
@testable import AphelionPhysics

final class BigBangTimelineTests: XCTestCase {
    func testOneSmoothIntroIsBlackBeforeAndAfterTheCue() {
        let samples=(0...800).map { BangScene.backdrop(at:Double($0)/100,allowFlash:true) }
        XCTAssertEqual(samples[0].flash,0)
        XCTAssertEqual(samples[0].plasma,0)
        XCTAssertEqual(samples[0].microwave,0)
        XCTAssertEqual(samples[50].flash,0.40,accuracy:1e-9)
        XCTAssertGreaterThan(samples[65].radius,samples[33].radius)
        XCTAssertTrue(samples[88...].allSatisfy { $0.flash==0 })
        XCTAssertTrue(zip(samples[0...49],samples[1...50]).allSatisfy { $0.0.flash<=$0.1.flash })
        XCTAssertTrue(zip(samples[50...87],samples[51...88]).allSatisfy { $0.0.flash>=$0.1.flash })
        XCTAssertEqual(BangScene.backdrop(at:0.5,allowFlash:false).flash,0)
    }

    func testScienceEpochsAndDarkAgesStaySeparate() {
        let scene=BangScene()
        for epoch in [0.0,2.0,4.0,4.4] { XCTAssertTrue(scene.particles(at:epoch).isEmpty) }
        // The faint matter web emerges gradually from the dark ages.
        let early=scene.particles(at:4.9).reduce(0.0){$0+Double($1.alpha)}
        let later=scene.particles(at:6.0).reduce(0.0){$0+Double($1.alpha)}
        XCTAssertGreaterThan(early,0)
        XCTAssertLessThan(early,later)
        let cmb=BangScene.backdrop(at:4.03,allowFlash:false)
        let dark=BangScene.backdrop(at:4.90,allowFlash:false)
        XCTAssertGreaterThan(cmb.microwave,0.95)
        XCTAssertEqual(dark.plasma+dark.microwave+dark.flash,0)
        XCTAssertEqual(BangScene.epoch(at:4.9).title,"sim.bang.dark.title")
        XCTAssertEqual(BangScene.epoch(at:5.6).title,"Первые звёзды")
        XCTAssertEqual(BangScene.epoch(at:6.2).title,"Первые галактики")
        XCTAssertEqual(BangScene.epoch(at:7.0).title,"sim.bang.seed.title")
        XCTAssertEqual(BangScene.epoch(at:100).title,"Сегодня")
        XCTAssertFalse(scene.particles(at:8).isEmpty)
    }
}
