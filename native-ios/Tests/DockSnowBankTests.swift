import XCTest
@testable import AphelionPhysics

final class DockSnowBankTests: XCTestCase {
    func testSnowLandsAndCollectsAtImpact() {
        var bank = DockSnowBank()
        XCTAssertTrue(bank.land(fraction: 0.5, previousY: 94, nextY: 103, surfaceY: 100, radius: 2))
        XCTAssertGreaterThan(bank.height(at: 0.5), 0)
        XCTAssertEqual(bank.height(at: 0), 0)
        XCTAssertTrue(bank.hasSnow)
    }

    func testNoDepositOutsideDockOrBeforeCollision() {
        var bank = DockSnowBank()
        for fraction in [-0.1, 1.1] {
            XCTAssertFalse(bank.land(fraction: fraction, previousY: 94, nextY: 103, surfaceY: 100, radius: 2))
        }
        XCTAssertFalse(bank.land(fraction: 0.5, previousY: 50, nextY: 60, surfaceY: 100, radius: 2))
        XCTAssertFalse(bank.land(fraction: 0.5, previousY: 110, nextY: 120, surfaceY: 100, radius: 2))
        XCTAssertFalse(bank.hasSnow)
    }

    func testPileIsBoundedAndRisesWithoutBlockingDock() {
        var bank = DockSnowBank()
        for _ in 0..<1000 {
            XCTAssertTrue(bank.land(fraction: 0.5, previousY: 70, nextY: 100, surfaceY: 100, radius: 3))
        }
        XCTAssertEqual(bank.heights.max(), DockSnowBank.maximumHeight)
        XCTAssertTrue(bank.heights.allSatisfy { $0 <= 12 })
        XCTAssertTrue(bank.land(fraction: 0.5, previousY: 84, nextY: 90, surfaceY: 100, radius: 2))
    }

    func testSameBankCanBeReusedWithDifferentDockGeometry() {
        var bank = DockSnowBank()
        XCTAssertTrue(bank.land(fraction: 0.25, previousY: 390, nextY: 400, surfaceY: 400, radius: 3))
        let height = bank.height(at: 0.25)
        XCTAssertGreaterThan(height, 0)
        XCTAssertTrue(bank.land(fraction: 0.25, previousY: 590, nextY: 600, surfaceY: 600, radius: 3))
        XCTAssertGreaterThan(bank.height(at: 0.25), height)
    }
}
