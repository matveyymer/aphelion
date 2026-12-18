import XCTest
@testable import AphelionPhysics

final class StellarGlareStyleTests:XCTestCase {
    func testExtentIsBoundedAndScalesAcrossPixelDensity() {
        XCTAssertEqual(StellarGlareStyle.extent(radius:4,shortEdge:400),11)
        XCTAssertEqual(StellarGlareStyle.extent(radius:12,shortEdge:1200,pointsToPixels:3),33)
        XCTAssertEqual(StellarGlareStyle.extent(radius:400,shortEdge:400),468)
        XCTAssertEqual(StellarGlareStyle.extent(radius:.nan,shortEdge:400),0)
    }
    func testGlareDoesNotChangePlanetOrPulsarRendering() {
        XCTAssertGreaterThan(StellarGlareStyle.strength(kind:3,radius:50),StellarGlareStyle.strength(kind:3,radius:4))
        XCTAssertGreaterThan(StellarGlareStyle.strength(kind:6,radius:16),StellarGlareStyle.strength(kind:7,radius:16))
        for kind in [Float(0),1,2,4,5,8,9,20] {
            XCTAssertEqual(StellarGlareStyle.strength(kind:kind,radius:80),0)
        }
    }
}
