import Foundation
import XCTest
@testable import AphelionPhysics

final class NearbyStarLODTests:XCTestCase {
    private func projection(scale:Double,pan:Double=0,side:Bool=false)->MapProjection {
        .init(origin:.zero,size:.init(400,800),center:.init(200+pan,400),scale:scale,side:side)
    }

    func testMovingViewportDoesNotSwapAdjacentPoints() {
        let index=NearbyStarLOD(positions:[Vector(27_000,23_000,18_000),Vector(45_000,38_000,20_000),Vector(-22_000,-30_000,-15_000)])
        let p=projection(scale:0.0009)
        let before=index.sample(for:p)
        let after=index.sample(for:projection(scale:p.scale,pan:9))
        XCTAssertEqual(before.map(\.id),after.map(\.id))
        XCTAssertEqual(before.map(\.opacity),after.map(\.opacity))
        XCTAssertFalse(before.isEmpty)
    }

    func testPyramidCrossfadesAtScaleBoundary() throws {
        let index=NearbyStarLOD(positions:[Vector(1_000,0,0),Vector(20_000,0,0)])
        let boundary=44/32_768.0
        let justBefore=index.sample(for:projection(scale:boundary*(1-1e-6)))
        let justAfter=index.sample(for:projection(scale:boundary*(1+1e-6)))
        for id in 0...1 {
            let a=justBefore.first{$0.id==id}?.opacity ?? 0
            let b=justAfter.first{$0.id==id}?.opacity ?? 0
            XCTAssertEqual(a,b,accuracy:0.001)
        }
        XCTAssertEqual(try XCTUnwrap(justBefore.first{$0.id==0}).opacity,1,accuracy:0.001)
    }

    func testCloseZoomKeepsStarsAndResolvesBothPointsInOneCell() {
        let index=NearbyStarLOD(positions:[Vector(50,1,0),Vector(90,4,0),Vector(900,1,0)])
        XCTAssertEqual(index.sample(for:projection(scale:0.1)).map(\.id),[0,1,2])
        let close=index.sample(for:projection(scale:2))
        XCTAssertEqual(close.map(\.id),[0,1])
        XCTAssertEqual(close.map(\.opacity),[1,1])
    }

    func testCloseCellFiltersOffScreenStarsBeforeTheDrawBudget() {
        let outside=(1...250).map{Vector(100,Double($0)*0.01,0)}
        let index=NearbyStarLOD(positions:outside+[Vector(3,4,0)])
        XCTAssertEqual(index.sample(for:projection(scale:5)).map(\.id),[250])
    }

    func testCatalogMarkerTapApproachAndSelectedLabel() {
        XCTAssertTrue(CatalogStarNavigation.canTapStar(guideOpacity:0.06,radius:1.65,isCatalog:true))
        XCTAssertFalse(CatalogStarNavigation.canTapStar(guideOpacity:0,radius:1.65,isCatalog:true))
        let landing=MapBodyPresentation.approachScale(radiusKm:CatalogStarNavigation.illustrativeRadiusKm)
        XCTAssertEqual(CatalogStarNavigation.mapRadius(scale:landing,selected:true),72,accuracy:1e-9)
        XCTAssertEqual(CatalogStarNavigation.mapRadius(scale:landing,selected:false),0)
        XCTAssertLessThan(CatalogStarNavigation.mapRadius(scale:0.001,selected:true),0.01)
        XCTAssertNil(MapLabelPlacement.verticalCenter(bodyY:400,radius:600,viewportHeight:800))
        XCTAssertEqual(MapLabelPlacement.verticalCenter(bodyY:400,radius:600,viewportHeight:800,priority:true),688)
    }

    func testMapBodyTransitionsAndDarkSideRemainLegible() {
        XCTAssertEqual(MapBodyPresentation.dotOpacity(projectedRadius:0.5),1)
        XCTAssertEqual(MapBodyPresentation.dotOpacity(projectedRadius:5),0)
        let between=MapBodyPresentation.dotOpacity(projectedRadius:2.5)
        XCTAssertGreaterThan(between,0)
        XCTAssertLessThan(between,1)
        XCTAssertGreaterThan(MapBodyPresentation.nightFloor(isComet:true,isIo:false),
                             MapBodyPresentation.nightFloor(isComet:false,isIo:false))
        XCTAssertEqual(MapBodyPresentation.nightFloor(isComet:false,isIo:true),0.065)
    }

    func testCloseZoomSkipsBackgroundWorkAndSideViewFindsStar() {
        let index=NearbyStarLOD(positions:[Vector(50_000,2_000_000,30_000)])
        XCTAssertTrue(index.sample(for:projection(scale:5)).isEmpty)
        XCTAssertEqual(index.sample(for:projection(scale:0.001,side:true)).map(\.id),[0])
        XCTAssertTrue(index.sample(for:projection(scale:0.001)).isEmpty)
    }
}
