import XCTest
@testable import AphelionPhysics

final class SurfaceTextureLODTests: XCTestCase {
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
