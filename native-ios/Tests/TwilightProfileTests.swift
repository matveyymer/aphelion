import XCTest
@testable import AphelionPhysics

final class TwilightProfileTests: XCTestCase {
    func testOnlyModeledAtmospheresReceiveTwilight() {
        for id in ["moon", "mercury", "charon", "europa", "proximab"] {
            XCTAssertNil(SurfaceGeometry.atmosphere[id])
            XCTAssertEqual(SurfaceGeometry.twilightWidth(for:id,proceduralAtmosphere:nil),0)
        }
        for id in SurfaceGeometry.atmosphere.keys {
            XCTAssertGreaterThan(SurfaceGeometry.twilightWidth(for:id,proceduralAtmosphere:nil),0)
        }
    }

    func testDistinguishesThinHazeAndThickTitan() {
        func width(_ id:String)->Float {
            SurfaceGeometry.twilightWidth(for:id,proceduralAtmosphere:nil)
        }
        XCTAssertGreaterThan(width("titan"),width("venus"))
        XCTAssertGreaterThan(width("venus"),width("earth"))
        XCTAssertGreaterThan(width("earth"),width("mars"))
        XCTAssertGreaterThan(width("mars"),width("pluto"))
        XCTAssertGreaterThan(width("pluto"),width("triton"))
        XCTAssertLessThan(width("pluto"),0.03)
    }

    func testProceduralEnvelopesAreBoundedAndInvalidGeometryAddsNoHaze() {
        func width(_ height:Float)->Float {
            SurfaceGeometry.twilightWidth(for:"lalc",proceduralAtmosphere:SIMD4(0.2,0.3,0.4,height))
        }
        XCTAssertEqual(width(.nan),0)
        XCTAssertEqual(width(0),0)
        XCTAssertEqual(width(-0.1),0)
        XCTAssertGreaterThan(width(0.08),width(0.025))
        XCTAssertLessThanOrEqual(width(10),0.28)
        XCTAssertLessThan(width(10),SurfaceGeometry.twilightWidth(for:"titan",proceduralAtmosphere:nil))
    }
}
