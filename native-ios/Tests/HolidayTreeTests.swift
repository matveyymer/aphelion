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
        XCTAssertEqual(state.ornaments.count,HolidayTreeState.maximumOrnaments-1); XCTAssertEqual(state.gifts.count,HolidayTreeState.maximumGifts-1)
        state.clearOrnaments()
        XCTAssertTrue(state.ornaments.isEmpty)
    }

    func testGiftUnlockAtLocalDecember31AndReward() {
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=TimeZone(secondsFromGMT:18000)!
        let now=cal.date(from:DateComponents(year:2026,month:12,day:29))!
        let unlock=cal.date(from:DateComponents(year:2026,month:12,day:31))!
        XCTAssertEqual(HolidayTreeState.unlockDate(now:now,calendar:cal),unlock)
        let january=cal.date(from:DateComponents(year:2027,month:1,day:1))!
        XCTAssertEqual(HolidayTreeState.unlockDate(now:january,calendar:cal),unlock)
        let february=cal.date(from:DateComponents(year:2027,month:2,day:1))!
        XCTAssertEqual(HolidayTreeState.unlockDate(now:february,calendar:cal),cal.date(from:DateComponents(year:2027,month:12,day:31))!)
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
        XCTAssertEqual(HolidayRoom.allCases.count,9)
        XCTAssertEqual(HolidayFir.allCases.count,8)
        XCTAssertGreaterThanOrEqual(HolidayOrnament.allCases.count,22)
    }
}

extension HolidayTreeTests {
    func testLoopLifecycle() {
        var loop=HolidayPlayback()
        XCTAssertEqual(loop.update(.classic,active:true),.replace)
        XCTAssertEqual(loop.update(.classic,active:true),.unchanged)
        XCTAssertEqual(loop.update(.classic,active:false),.pause)
        XCTAssertEqual(loop.update(.classic,active:true),.resume)
        XCTAssertEqual(loop.update(.loft,active:false),.pause)
        XCTAssertEqual(loop.update(.loft,active:true),.replace)
    }
    func testCollectionAndReset() {
        var s=HolidayTreeState()
        XCTAssertGreaterThanOrEqual(HolidayOrnament.allCases.count,60)
        XCTAssertNil(s.gifts.first?.prizeID)
        s.toggleDisplay(4)
        XCTAssertTrue(s.displayed.isEmpty)
        for i in 0..<HolidayTreeState.prizeCount {
            XCTAssertTrue(s.addGift(.snow,wrap:i))
            XCTAssertNil(s.openGift(at:2,now:.distantPast))
            XCTAssertNotNil(s.openGift(at:2,now:.distantFuture))
            XCTAssertNil(s.openGift(at:2,now:.distantFuture))
            guard let id=s.gifts[2].prizeID else { XCTFail();return }
            s.removeGift(at:2);s.toggleDisplay(id)
            XCTAssertEqual(s.collection.count,i+1)
            XCTAssertEqual(HolidayTreeState.restored(from:s.encoded()),s)
        }
        XCTAssertEqual(s.displayed.count,3)
        s.resetDesign()
        XCTAssertEqual(s.collection.count,HolidayTreeState.prizeCount)
    }
}


extension HolidayTreeTests {
    func testOnlyNewSourcePrizesAndMigration() {
        XCTAssertNil(HolidayTreeState.importedPrize(49))
        XCTAssertNil(HolidayTreeState.importedPrize(50))
        XCTAssertEqual(HolidayTreeState.importedPrize(100),.puzzleCube)
        XCTAssertNil(HolidayTreeState.importedPrize(-1))
        XCTAssertNil(HolidayTreeState.importedPrize(HolidayTreeState.prizeBase+HolidayTreeState.prizeCount))
        XCTAssertEqual(Set(HolidayImportedPrize.allCases.map(\.rawValue)).count,HolidayImportedPrize.allCases.count)
        XCTAssertEqual(HolidayTreeState.migratePrize(55),HolidayTreeState.prizeBase)
        XCTAssertEqual(HolidayTreeState.migratePrize(61),HolidayTreeState.prizeBase+1)
        for id in 0..<62 {
            let replacement=HolidayTreeState.migratePrize(id)
            XCTAssertNotNil(replacement.flatMap(HolidayTreeState.importedPrize))
        }
        let initial=HolidayTreeState()
        var json=(try! JSONSerialization.jsonObject(with:initial.encoded())) as! [String:Any]
        json["prizes"]=[5,55,60,61];json["placements"]=[55,61];json["ornaments"]=["glass0","glass8","earth"]
        var gifts=json["gifts"] as! [[String:Any]]
        gifts[0]["opened"]=true;gifts[0]["prizeID"]=55;json["gifts"]=gifts
        let restored=HolidayTreeState.restored(from:try! JSONSerialization.data(withJSONObject:json))
        XCTAssertTrue(restored.gifts[0].opened)
        XCTAssertEqual(restored.gifts[0].prizeID,HolidayTreeState.prizeBase)
        XCTAssertTrue(restored.ornaments.allSatisfy{ !$0.legacyBlender })
        XCTAssertTrue(restored.collection.allSatisfy{ HolidayTreeState.importedPrize($0) != nil })
        XCTAssertEqual(restored.displayed,[HolidayTreeState.prizeBase,HolidayTreeState.prizeBase+1])
    }

    func testRotationIsFiniteAndPersists() {
        XCTAssertEqual(HolidayTreeState.normalizedRotation(.infinity),0)
        XCTAssertEqual(HolidayTreeState.normalizedRotation(8*Double.pi+0.72),0.72,accuracy:0.000001)
        XCTAssertEqual(HolidayTreeState.normalizedRotation(-8*Double.pi-0.5),-0.5,accuracy:0.000001)
    }

    func testGroundSlotsClearFullRotatingCanopy() {
        for fir in HolidayFir.allCases {
            let gifts=(0..<HolidayTreeState.maximumGifts).map { HolidayTreeLayout.gift($0,canopyRadius:fir.width) }
            for g in gifts { XCTAssertGreaterThan(g.radius-g.extent*0.71,fir.width+0.05) }
            for i in gifts.indices { for j in gifts.indices where j>i {
                let a=gifts[i],b=gifts[j]
                XCTAssertGreaterThan(hypot(a.x-b.x,a.z-b.z),(a.extent+b.extent)*0.5)
            } }
            let loot=(0..<3).map { HolidayTreeLayout.prize($0,canopyRadius:fir.width) }
            for p in loot { XCTAssertGreaterThan(p.radius-p.extent*0.71,fir.width+0.05) }
        }
    }
}

extension HolidayTreeTests {
    func testFoliageProfileIsFinitePeriodicAndWithinCanopy() {
        for fir in HolidayFir.allCases {
            for i in 0...20 {
                let h=Double(i)/20
                for j in 0..<16 {
                    let angle=Double(j)*2*Double.pi/16
                    let radius=HolidayTreeLayout.radius(h,width:fir.width,angle:angle)
                    XCTAssertTrue(radius.isFinite)
                    XCTAssertGreaterThan(radius,0)
                    XCTAssertLessThanOrEqual(radius,fir.width+0.0001)
                    XCTAssertEqual(radius,HolidayTreeLayout.radius(h,width:fir.width,angle:angle+2*Double.pi),accuracy:0.0001)
                }
            }
        }
        XCTAssertLessThan(HolidayTreeLayout.radius(0.95,width:1),HolidayTreeLayout.radius(0.3,width:1))
    }
}
