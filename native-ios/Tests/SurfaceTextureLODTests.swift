import XCTest
@testable import AphelionPhysics

final class SurfaceTextureLODTests: XCTestCase {
    func testOverviewRestoresModelsAfterTravel() {
        for id in ["mercury","venus","earth","mars","jupiter","saturn","uranus","neptune","pluto"] {
            let type=id=="pluto" ? "dwarf":"planet"
            XCTAssertTrue(MapMarkerStyle.hasModel(category:type,id:id,focused:false))
            let samples=[0.001,100,1200,100,0.001].map {
                MapMarkerStyle.modelRadius(category:type,id:id,physical:$0,visibility:1,strict:false)
            }
            XCTAssertEqual(samples.first,samples.last)
            XCTAssertGreaterThanOrEqual(samples[0],0.4)
            XCTAssertLessThanOrEqual(samples[0],1.8)
            XCTAssertEqual(samples[2],1200)
            XCTAssertEqual(MapMarkerStyle.modelRadius(category:type,id:id,physical:0.001,visibility:1,strict:true),0.001)
        }
        XCTAssertFalse(MapMarkerStyle.hasModel(category:"nebula",id:"m42",focused:true))
        XCTAssertTrue(MapMarkerStyle.hasModel(category:"star",id:"sun",focused:true))
        var previous=0.65
        for i in 0...1200 {
            let value=MapMarkerStyle.modelRadius(category:"planet",id:"earth",physical:Double(i)/100,visibility:1,strict:false)
            XCTAssertGreaterThanOrEqual(value,previous-1e-9)
            XCTAssertLessThanOrEqual(value-previous,0.010001)
            previous=value
        }
    }

    func testCacheAndTabReturn() {
        XCTAssertEqual(MapResidency.victim(["earth:2048","venus:512"],protectedID:"earth"),"venus:512")
        XCTAssertNil(MapResidency.victim([],protectedID:"earth"))
        XCTAssertEqual([true,false,true].map {MapResidency.canAnimate(visible:$0,active:true)},[true,false,true])
        XCTAssertFalse(MapResidency.canAnimate(visible:true,active:false))
    }

    func testCloseBodyUsesNativeFrameInEitherOrientation() {
        XCTAssertFalse(SurfaceTextureLOD.needsNativeFrame(radius:20,shortEdge:390))
        XCTAssertTrue(SurfaceTextureLOD.needsNativeFrame(radius:50,shortEdge:390))
        XCTAssertTrue(SurfaceTextureLOD.needsNativeFrame(radius:1200,shortEdge:768))
        XCTAssertFalse(SurfaceTextureLOD.needsNativeFrame(radius:1200,shortEdge:0))
    }

    func testMapKeepsBestLowerAtlasTierIfUpgradeFails() {
        XCTAssertEqual(SurfaceTextureLOD.fallbackWidths(below:4096),[2048,1024,512,128])
        XCTAssertEqual(SurfaceTextureLOD.fallbackWidths(below:1024),[512,128])
        XCTAssertEqual(SurfaceTextureLOD.fallbackWidths(below:128),[])
    }

    func testDistantDisksKeepAnAtlasAcrossTheFormerFlatColourCutoff() {
        for radius in [0.5, 2.0, 6.99, 7.0, 7.01, 16.0, 23.99] {
            XCTAssertEqual(SurfaceTextureLOD.mapWidth(radiusPixels: radius, maxWidth: 2048), 128)
        }
        XCTAssertEqual(SurfaceTextureLOD.mapWidth(radiusPixels: 24, maxWidth: 2048), 512)
    }

    func testAtlasDetailTiersRespectSettings() {
        XCTAssertEqual(SurfaceTextureLOD.mapWidth(radiusPixels: 150, maxWidth: 4096), 1024)
        XCTAssertEqual(SurfaceTextureLOD.mapWidth(radiusPixels: 400, maxWidth: 4096), 2048)
        XCTAssertEqual(SurfaceTextureLOD.mapWidth(radiusPixels: 900, maxWidth: 4096), 4096)
        XCTAssertEqual(SurfaceTextureLOD.mapWidth(radiusPixels: 1600, maxWidth: 2048), 2048)
        XCTAssertEqual(SurfaceTextureLOD.mapWidth(radiusPixels: 1600, maxWidth: 1024), 1024)
    }

    func testIcyAtlasRequestsEarlierDetailWithDevicePixelRadius() {
        let cases:[(Double,Int)]=[(20.99,128),(21,512),(81.99,512),(82,1024),
                                  (163.99,1024),(164,2048),(327.99,2048),(328,4096)]
        for (r,w) in cases {
            XCTAssertEqual(SurfaceTextureLOD.icyMapWidth(radiusPixels:r,maxWidth:4096,nativeWidth:4096),w)
        }
    }

    func testIcyAtlasRespectsSourceSizeSettingsAndCompanionLimits() {
        XCTAssertEqual(SurfaceTextureLOD.icyMapWidth(radiusPixels:1500,maxWidth:4096,nativeWidth:3072),3072)
        XCTAssertEqual(SurfaceTextureLOD.icyMapWidth(radiusPixels:1500,maxWidth:2048,nativeWidth:3072),2048)
        XCTAssertEqual(SurfaceTextureLOD.icyMapWidth(radiusPixels:1500,maxWidth:1024,nativeWidth:4096),1024)
        XCTAssertEqual(SurfaceTextureLOD.pairedReliefWidth(albedoWidth:128),128)
        XCTAssertEqual(SurfaceTextureLOD.pairedReliefWidth(albedoWidth:512),512)
        XCTAssertEqual(SurfaceTextureLOD.pairedReliefWidth(albedoWidth:4096),2048)
    }

    func testIcyAtlasKeepsCoverageAndUsesResidentMipsWhileZoomingOut() {
        func request(_ r:Double,_ cap:Int=4096,base:Bool=true,fine:Int?=nil)->Int? {
            SurfaceTextureLOD.icyRequestWidth(radiusPixels:r,maxWidth:cap,nativeWidth:4096,
                                              hasCoarsePair:base,loadedFineWidth:fine)
        }
        XCTAssertEqual(request(350,base:false),128)
        XCTAssertEqual(request(350),4096)
        XCTAssertEqual(request(330,fine:2048),4096)
        XCTAssertNil(request(120,fine:4096))
        XCTAssertNil(request(18,fine:4096))
        XCTAssertEqual(request(350,1024,fine:4096),1024)
    }
}

final class NaturalMapLayoutTests:XCTestCase {
    func testConjunctionKeepsPhysicalCentresAndSuppressesOnlyArtificialInflation() {
        func body(_ id:String,_ x:Double,_ r:Double,_ physical:Double,_ rank:Int,_ extent:Double=1)->MapModelLayout.Candidate {
            .init(id:id,point:SIMD2(x,0),physicalRadius:physical,proposedRadius:r,extentScale:extent,rank:rank)
        }
        let layout=MapModelLayout.radii([body("sun",0,7,0.08,0),body("mercury",2,2,0.001,2),
            body("venus",10,3.5,0.001,2),body("saturn",28,5,0.01,2,2.27),body("neptune",60,4.5,0.01,2)])
        XCTAssertEqual(layout["sun"],7)
        XCTAssertEqual(layout["mercury"],0)
        XCTAssertEqual(layout["venus"],2)
        XCTAssertEqual(layout["saturn"],5)
        XCTAssertEqual(layout["neptune"],4.5)
        let transit=MapModelLayout.radii([body("sun",0,35,35,0),body("earth",0,6,4,2)])
        XCTAssertEqual(transit["sun"],35)
        XCTAssertEqual(transit["earth"],4)
    }

    func testRingExtentAndModelSizeHierarchy() {
        let a=MapModelLayout.Candidate(id:"saturn",point:SIMD2(0,0),physicalRadius:0.1,proposedRadius:5,extentScale:2.27,rank:0)
        let b=MapModelLayout.Candidate(id:"earth",point:SIMD2(14,0),physicalRadius:0.01,proposedRadius:3.5,extentScale:1,rank:2)
        let fitted=MapModelLayout.radii([a,b])
        XCTAssertEqual(fitted["earth"]!,1.65,accuracy:0.0001)
        let ids=["mercury","mars","earth","uranus","saturn","jupiter"]
        let radii=ids.map {MapMarkerStyle.modelRadius(category:"planet",id:$0,physical:0.01,visibility:1,strict:false)}
        XCTAssertEqual(radii,radii.sorted())
        let sun=MapMarkerStyle.modelRadius(category:"star",id:"sun",physical:0.01,visibility:1,strict:false)
        XCTAssertEqual(sun,7) // keep the original Sun silhouette
        XCTAssertLessThan(radii.last!,sun*0.3)
        XCTAssertLessThan(radii[4]*2.37,sun*0.45) // include the whole ring
        XCTAssertEqual(MapModelLayout.radii([a,b]),MapModelLayout.radii([b,a]))
    }

    func testCompactPlanetModelsRemainVisibleOnAnUnclutteredOverview() {
        let ids=["mercury","venus","earth","mars","jupiter","saturn","uranus","neptune","pluto"]
        let candidates=ids.enumerated().map { index,id in
            let radius=MapMarkerStyle.modelRadius(category:id=="pluto" ? "dwarf":"planet",id:id,physical:0.001,visibility:1,strict:false)
            return MapModelLayout.Candidate(id:id,point:SIMD2(Double(index)*30,0),physicalRadius:0.001,proposedRadius:radius,extentScale:id=="saturn" ? 2.37:1,rank:2)
        }
        let fitted=MapModelLayout.radii(candidates)
        for body in candidates {
            XCTAssertEqual(fitted[body.id],body.proposedRadius)
            XCTAssertGreaterThan(body.proposedRadius,0.35)
        }
    }
}
