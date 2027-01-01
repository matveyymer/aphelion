import XCTest
@testable import AphelionPhysics

final class SurfaceTextureLODTests: XCTestCase {
    func testOverviewRestoresModelsAfterTravel() {
        for category in ["planet","dwarf","moon","exo","asteroid","comet","star"] {
            XCTAssertTrue(MapMarkerStyle.hasModel(category:category,id:"object",focused:false))
            XCTAssertTrue(MapMarkerStyle.hasModel(category:category,id:"object",focused:true))
        }
        XCTAssertFalse(MapMarkerStyle.hasModel(category:"nebula",id:"m42",focused:true))
        XCTAssertFalse(MapMarkerStyle.hasModel(category:"craft",id:"voyager",focused:true))
        let samples=[0.001,100,1200,100,0.001].map {
            MapMarkerStyle.overviewMagnification(referenceProjectedRadius:$0,strict:false)
        }
        XCTAssertEqual(samples.first,samples.last)
        XCTAssertEqual(samples[2],1)
        XCTAssertEqual(samples[0],1024)
        XCTAssertEqual(MapMarkerStyle.overviewMagnification(referenceProjectedRadius:0.001,strict:true),1)
        // The uniform reference disk joins the actual projection smoothly
        // and never shrinks while the camera zooms in.
        var previous=0.0
        for i in 1...1200 {
            let physical=Double(i)/100
            let magnification=MapMarkerStyle.overviewMagnification(referenceProjectedRadius:physical,strict:false)
            let value=MapMarkerStyle.proportionalRadius(physical:physical,magnification:magnification)
            XCTAssertGreaterThanOrEqual(value,previous-1e-9)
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
    func testEveryMeasuredCatalogueRadiusSharesOneScale() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let measured=catalog.objects.filter {
            MapMarkerStyle.hasModel(category:$0.category,id:$0.id,focused:false)
                && ($0.radius ?? 0)>0 && ($0.radius ?? 0).isFinite
        }
        XCTAssertGreaterThanOrEqual(measured.count,198)
        XCTAssertTrue(measured.contains{$0.category=="exo"})
        XCTAssertTrue(measured.contains{$0.category=="moon"})
        XCTAssertTrue(measured.contains{$0.category=="star" && $0.id != "sun"})
        let sun=try XCTUnwrap(catalog.byID["sun"]?.radius)
        for reference in [1e-12,1e-8,1e-5,0.001,0.01,0.05,0.1,0.5,2,3.5,7,10.5,20,100,1e8] {
            let zoom=reference*149_597_870.7/sun
            let m=MapMarkerStyle.overviewMagnification(referenceProjectedRadius:reference,strict:false)
            let renderedSun=MapMarkerStyle.proportionalRadius(physical:reference,magnification:m)
            for body in measured {
                let radius=try XCTUnwrap(body.radius)
                let physical=radius/149_597_870.7*zoom
                let visual=MapMarkerStyle.proportionalRadius(physical:physical,magnification:m)
                let ratio=radius/sun
                XCTAssertEqual(visual/renderedSun,ratio,accuracy:max(1e-12,ratio*1e-12),body.id)
                XCTAssertEqual(MapMarkerStyle.proportionalRadius(physical:physical,
                    magnification:MapMarkerStyle.overviewMagnification(referenceProjectedRadius:reference,strict:true)),
                    physical,body.id)
            }
        }
    }

    func testOverviewRingExtentAndSubpixelDisks() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let sun=try XCTUnwrap(catalog.byID["sun"]?.radius)
        let jupiter=try XCTUnwrap(catalog.byID["jupiter"]?.radius)
        let saturn=try XCTUnwrap(catalog.byID["saturn"]?.radius)
        let earth=try XCTUnwrap(catalog.byID["earth"]?.radius)
        let ref=0.1,m=MapMarkerStyle.overviewMagnification(referenceProjectedRadius:0.1,strict:false)
        func visual(_ km:Double)->Double {
            MapMarkerStyle.proportionalRadius(physical:ref*km/sun,magnification:m)
        }
        XCTAssertEqual(visual(sun),7,accuracy:1e-9)
        XCTAssertLessThan(visual(jupiter),visual(sun)*0.11)
        XCTAssertLessThan(visual(saturn)*2.37,visual(sun)*0.22)
        XCTAssertLessThan(visual(earth),0.1)
        XCTAssertGreaterThan(visual(earth),0)
    }

    func testUnknownRadiiAreNotTreatedAsMeasurements() throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let catalog=try Catalog.load(root.appendingPathComponent("Resources/catalog.json"))
        let unknown=catalog.objects.filter {
            MapMarkerStyle.hasModel(category:$0.category,id:$0.id,focused:false) && $0.radius==nil
        }
        XCTAssertFalse(unknown.isEmpty)
        for body in unknown {
            XCTAssertEqual(body.category,"exo")
            // Existing, explicitly illustrative rendering convention only.
            XCTAssertEqual(MapBodyPresentation.displayRadiusKm(for:body),6_371)
            XCTAssertNil(body.radius)
        }
    }
}
