import XCTest
@testable import AphelionPhysics

final class BlackHoleRayBudgetTests:XCTestCase {
    func testInteractiveBudgetIsBoundedAcrossDrawableSizes() {
        for kerr in [false,true] {
            let budget=BlackHoleRayBudget(kerr:kerr)
            for (w,h) in [(1179,2556),(2556,1179),(750,1334)] {
                let (iw,ih)=budget.size(width:w,height:h,moving:true)
                let (sw,sh)=budget.size(width:w,height:h,moving:false)
                XCTAssertLessThan(iw*ih,sw*sh)
                XCTAssertLessThan(Double(iw*ih),kerr ? 225_000 : 335_000)
                XCTAssertEqual(Double(iw)/Double(ih),Double(w)/Double(h),accuracy:0.05)
            }
        }
    }

    func testSlowFramesReduceQuicklyButRecoveryIsBounded() {
        var budget=BlackHoleRayBudget(kerr:true)
        budget.recordGPUTime(.nan); budget.recordGPUTime(0)
        budget.recordGPUTime(0.050)
        XCTAssertEqual(budget.samples,315_000)
        budget.recordGPUTime(0.050)
        XCTAssertLessThan(budget.samples,180_000)
        for _ in 0..<100 {budget.recordGPUTime(0.060)}
        XCTAssertEqual(budget.samples,105_000)
        for _ in 0..<700 {budget.recordGPUTime(0.010)}
        XCTAssertEqual(budget.samples,670_000)
    }
}
