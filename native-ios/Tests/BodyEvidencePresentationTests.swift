import Foundation
import XCTest
@testable import AphelionPhysics

final class BodyEvidencePresentationTests: XCTestCase {
    func testScientificNotationAndDecimalSeparatorDoNotPadDigits() {
        let ru=BodyEvidencePresentation(locale:Locale(identifier:"ru_RU"))
        let en=BodyEvidencePresentation(locale:Locale(identifier:"en_US"))
        XCTAssertEqual(ru.compact(60),"60")
        XCTAssertEqual(ru.compact(7.055217),"7,055217")
        XCTAssertEqual(ru.compact(3.0075e-14),"3,0075 × 10⁻¹⁴")
        XCTAssertEqual(en.uncertainty(plus:4e-9,minus:4e-9),"± 4 × 10⁻⁹")
        XCTAssertEqual(ru.uncertainty(plus:0.1,minus:0.2,scale:24),"+2,4 / −4,8")
        XCTAssertNil(en.uncertainty(plus:nil,minus:nil))
    }

    func testPresentationKeepsProvenanceAndEveryFieldInOneGroup() {
        let format=BodyEvidencePresentation(locale:Locale(identifier:"en_US"))
        XCTAssertEqual(format.decorated("60 eV",kind:.estimate),"≈ 60 eV")
        XCTAssertEqual(format.decorated("1.4",kind:.lowerLimit),"≥ 1.4")
        XCTAssertEqual(format.decorated("1.4",kind:.upperLimit),"≤ 1.4")
        for order in [BodyEvidenceGroup.order(category:"moon",isPulsar:false),
                      BodyEvidenceGroup.order(category:"star",isPulsar:true),
                      BodyEvidenceGroup.order(category:"craft",isPulsar:false)] {
            let all=order.flatMap { group in BodyDatum.allCases.filter { $0.presentationGroup==group } }
            XCTAssertEqual(all.count,BodyDatum.allCases.count)
            XCTAssertEqual(Set(all),Set(BodyDatum.allCases))
        }
        XCTAssertEqual(BodyDatum.pulseSeconds.presentationGroup,.rhythm)
        XCTAssertEqual(BodyEvidenceGroup.order(category:"star",isPulsar:true).first,.rhythm)
        XCTAssertEqual(BodyEvidenceGroup.order(category:"scope",isPulsar:false).first,.mission)
    }
}
