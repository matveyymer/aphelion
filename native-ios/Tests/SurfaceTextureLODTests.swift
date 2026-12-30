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
            XCTAssertGreaterThanOrEqual(samples[0],4)
            XCTAssertEqual(samples[2],1200)
            XCTAssertEqual(MapMarkerStyle.modelRadius(category:type,id:id,physical:0.001,visibility:1,strict:true),0.001)
        }
        XCTAssertFalse(MapMarkerStyle.hasModel(category:"nebula",id:"m42",focused:true))
        XCTAssertTrue(MapMarkerStyle.hasModel(category:"star",id:"sun",focused:true))
        var previous=6.0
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
