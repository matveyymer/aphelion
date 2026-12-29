import XCTest
@testable import AphelionPhysics

final class HolidayTreeTests: XCTestCase {
    func testRoomAndFirPreserveDecorationsAndGifts() {
        var state=HolidayTreeState()
        XCTAssertTrue(state.add(.neptune))
        XCTAssertTrue(state.addGift(.cosmic))
        _ = state.openGift(at:2,now:.distantFuture)
        let ornaments=state.ornaments, gifts=state.gifts
        for room in HolidayRoom.allCases {
            for fir in HolidayFir.allCases {
                state.room=room; state.fir=fir
                XCTAssertEqual(state.ornaments,ornaments)
                XCTAssertEqual(state.gifts,gifts)
            }
        }
        XCTAssertEqual(HolidayTreeState.restored(from:state.encoded()),state)
    }

    func testLimitsAndSafeRemoval() {
        var state=HolidayTreeState()
        for _ in 0..<100 { _=state.add(.earth); _=state.addGift(.mint) }
        XCTAssertEqual(state.ornaments.count,HolidayTreeState.maximumOrnaments)
        XCTAssertEqual(state.gifts.count,HolidayTreeState.maximumGifts)
        XCTAssertFalse(state.add(.mars)); XCTAssertFalse(state.addGift(.gold))
        state.removeOrnament(at:-1); state.removeGift(at:100); _ = state.openGift(at:-1)
        state.removeLastOrnament(); state.removeGift(at:0)
        XCTAssertEqual(state.ornaments.count,35); XCTAssertEqual(state.gifts.count,4)
        state.clearOrnaments()
        XCTAssertTrue(state.ornaments.isEmpty)
    }

    func testGiftUnlockAtLocalDecember31AndReward() {
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=TimeZone(secondsFromGMT:18000)!
        let now=cal.date(from:DateComponents(year:2026,month:12,day:29))!
        let unlock=cal.date(from:DateComponents(year:2026,month:12,day:31))!
        XCTAssertEqual(HolidayTreeState.unlockDate(now:now,calendar:cal),unlock)
        var state=HolidayTreeState()
        XCTAssertFalse(state.add(.galaxy))
        XCTAssertTrue(state.addGift(.violet,now:now,calendar:cal))
        XCTAssertNil(state.openGift(at:2,now:unlock.addingTimeInterval(-1)))
        XCTAssertFalse(state.gifts[2].opened)
        XCTAssertEqual(state.openGift(at:2,now:unlock),.galaxy)
        XCTAssertNil(state.openGift(at:2,now:unlock))
        XCTAssertTrue(state.add(.galaxy))
        XCTAssertTrue(HolidayTreeState.restored(from:state.encoded()).unlocked.contains(.galaxy))
    }

    func testRestorationAndPlacement() {
        XCTAssertEqual(HolidayTreeState.restored(from:Data([1,2,3])),HolidayTreeState())
        var coordinates=Set<String>()
        for i in 0..<HolidayTreeState.maximumOrnaments {
            let p=HolidayTreeState.placement(i)
            XCTAssertTrue((0.2...0.9).contains(p.height))
            XCTAssertTrue(p.angle.isFinite)
            coordinates.insert("\(p.height):\(p.angle)")
        }
        XCTAssertEqual(coordinates.count,HolidayTreeState.maximumOrnaments)
        XCTAssertEqual(HolidayRoom.allCases.count,8)
        XCTAssertEqual(HolidayFir.allCases.count,8)
        XCTAssertGreaterThanOrEqual(HolidayOrnament.allCases.count,22)
    }
}
