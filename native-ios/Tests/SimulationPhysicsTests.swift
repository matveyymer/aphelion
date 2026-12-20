import Foundation
import XCTest
@testable import AphelionPhysics

final class SimulationPhysicsTests: XCTestCase {
    func testPreferencesApplyBeforeFirstStepAndJ2CanBeRestored() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let file=root.deletingLastPathComponent().appendingPathComponent("ephemerides/de.json")
        let eph=try Ephemeris.load(file)
        let day=try XCTUnwrap(eph.epochs.min { abs($0)<abs($1) })+0.11
        let disabled=Universe.Physics(relativistic:false,adaptive:false,j2:false)
        var model=try Universe.create(catalog:catalog,ephemeris:eph,lunar:nil,craft:nil,
                                      day:day,physics:disabled)
        XCTAssertFalse(model.solar.relativistic)
        XCTAssertFalse(model.solar.adaptive)
        XCTAssertEqual(model.solar.steps,6)
        XCTAssertTrue(model.subsystems.allSatisfy { !$0.engine.relativistic && $0.engine.oblateness==nil })
        let before=model.positions
        model.apply(.init())
        XCTAssertTrue(model.solar.relativistic && model.solar.adaptive)
        XCTAssertTrue(model.subsystems.allSatisfy { $0.engine.relativistic })
        let jupiter=try XCTUnwrap(model.subsystems.first { $0.host=="jupiter" })
        XCTAssertNotNil(jupiter.engine.oblateness)
        XCTAssertEqual(before,model.positions)
        model.apply(disabled)
        XCTAssertTrue(model.subsystems.allSatisfy { $0.engine.oblateness==nil })
    }

    func testLeapSecondBoundaryIsAppliedInUTC() {
        let midnight=Date(timeIntervalSince1970:1_483_228_800)
        let now=AstronomicalTime.tdbDays(midnight)
        let before=AstronomicalTime.tdbDays(midnight.addingTimeInterval(-1))
        let after=AstronomicalTime.tdbDays(midnight.addingTimeInterval(1))
        XCTAssertEqual((now-before)*86_400,2,accuracy:1e-5)
        XCTAssertEqual((after-now)*86_400,1,accuracy:1e-5)
    }
}
