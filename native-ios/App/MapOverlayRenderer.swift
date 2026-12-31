import UIKit
import MetalKit

enum MapOverlayMarker {
    case dot(CGPoint,SIMD4<Float>,Float)
    case skyDot(CGPoint,SIMD4<Float>,Float)
    case ring(CGPoint,CGFloat,SIMD4<Float>,Float)
    case glow(CGPoint,CGFloat,SIMD4<Float>,Float)
}
struct MapOverlayCaption {
    let text:String
    let point:CGPoint
    let rank:Int
    let radius:CGFloat
    let opacity:Float
    var bodyY:CGFloat?=nil
    var bodyID:String?=nil
}

struct MapOrbitGuide {
    let path:OrbitMapPath
    let opacity:Float
}

/// Published atomically from SwiftUI and drawn into one drawable. No layer reads
/// live camera state while a frame is encoding.
final class MapRenderFrame {
    let projection:MapProjection
    let orbits:[MapOrbitGuide]
    let belts:[Vector]
    let mission:[Vector]
    let missionOpacity:Float
    let surfaces:[MapSurface]
    let markers:[MapOverlayMarker]
    let captions:[MapOverlayCaption]
    let tuning:MapVisualTuning
    let accretion:AccretionCardFrame?
    init(projection:MapProjection,orbits:[MapOrbitGuide],belts:[Vector],
         mission:[Vector]=[],missionOpacity:Float=0,surfaces:[MapSurface],
         markers:[MapOverlayMarker],captions:[MapOverlayCaption],tuning:MapVisualTuning=MapVisualTuning(),
         accretion:AccretionCardFrame?=nil) {
        self.projection=projection;self.orbits=orbits;self.belts=belts;self.surfaces=surfaces
        self.mission=mission;self.missionOpacity=missionOpacity
        self.markers=markers;self.captions=captions;self.tuning=tuning;self.accretion=accretion
    }
}

final class MapOverlayRenderer {
    private struct Instance {
        let ends,color,style:SIMD4<Float> // MapOverlayInstance in Metal
    }
    private struct Batch {
        let buffer:MTLBuffer
        let count:Int
    }
    private struct Glyph {
        let texture:MTLTexture
        let size:CGSize
    }
    private struct DrawCaption {
        let glyph:Glyph
        let rect:SIMD4<Float>
        let opacity:Float
    }
    private let device:MTLDevice
    private let guides,labels:MTLRenderPipelineState
    private var previous:MapRenderFrame?
    private var pixels=SIMD2<Float>.zero
    private var previousFontSize:CGFloat=0
    private var previousDisplayScale:CGFloat=0
    private var backdrop,foreground:Batch?
    private var glyphs:[String:Glyph]=[:]
    private var captions:[DrawCaption]=[]

    init?(device:MTLDevice,library:MTLLibrary,pixelFormat:MTLPixelFormat) {
        func pipeline(_ vertex:String,_ fragment:String)->MTLRenderPipelineState? {
            let d=MTLRenderPipelineDescriptor()
            d.vertexFunction=library.makeFunction(name:vertex)
            d.fragmentFunction=library.makeFunction(name:fragment)
            let attachment=d.colorAttachments[0]!
            attachment.pixelFormat=pixelFormat
            attachment.isBlendingEnabled=true
            attachment.sourceRGBBlendFactor = .sourceAlpha
            attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
            attachment.sourceAlphaBlendFactor = .one
            attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try? device.makeRenderPipelineState(descriptor:d)
        }
        guard let guides=pipeline("aphMapGuideVertex",pixelFormat == .rgba16Float ? "aphMapGuideFragmentEDR":"aphMapGuideFragment"),
              let labels=pipeline("aphMapCaptionVertex","aphMapCaptionFragment") else {return nil}
        self.guides=guides;self.labels=labels;self.device=device
    }

    func prepare(_ scene:MapRenderFrame,width:Int,height:Int,traits:UITraitCollection) {
        let size=scene.projection.size
        let baseFont=UIFont.preferredFont(forTextStyle:.caption2,compatibleWith:traits)
        let font=baseFont.withSize(baseFont.pointSize*CGFloat(scene.tuning.value(.labelSize)))
        let labelOpacity=Float(scene.tuning.value(.labelOpacity))
        let captionLimit=scene.tuning.ordinaryCaptionLimit(candidateCount:scene.captions.filter{$0.rank>=2}.count)
        let beltLight=min(1,Float(scene.tuning.value(.beltLight))*0.24)
        let beltRadius=Float(scene.tuning.value(.beltSize))*0.56
        let orbitWidth=Float(scene.tuning.value(.orbitWidth))*0.325
        let displayScale=max(traits.displayScale,1)
        let resolution=SIMD2(Float(width),Float(height))
        guard previous !== scene || pixels != resolution ||
              previousFontSize != font.pointSize || previousDisplayScale != displayScale else {return}
        if previousFontSize != font.pointSize || previousDisplayScale != displayScale {glyphs.removeAll(keepingCapacity:true)}
        previous=scene;pixels=resolution
        previousFontSize=font.pointSize;previousDisplayScale=displayScale
        let sx=Double(width)/size.x,sy=Double(height)/size.y,lineScale=Float(min(sx,sy))
        func pixel(_ xy:SIMD2<Double>)->SIMD2<Float> {SIMD2(Float(xy.x*sx),Float(xy.y*sy))}
        func spot(_ xy:SIMD2<Double>,color:SIMD4<Float>,radius:Float,stroke:Float=0)->Instance {
            let p=pixel(xy)
            return Instance(ends:SIMD4(p.x,p.y,p.x,p.y),color:color,
                            style:SIMD4(stroke>0 ? 2:1,radius*lineScale,stroke*lineScale,0))
        }
        var background:[Instance]=[]
        background.reserveCapacity(scene.belts.count+scene.orbits.count*12)
        for particle in scene.belts {
            let p=scene.projection.point(particle)
            if p.x>=0 && p.y>=0 && p.x<=size.x && p.y<=size.y {
                background.append(spot(p,color:SIMD4(1,1,1,beltLight),radius:beltRadius))
            }
        }
        for orbit in scene.orbits {
            for segment in orbit.path.segments(in:scene.projection) {
                guard let (a,b)=scene.projection.clip(segment.a,segment.b) else {continue}
                let u=pixel(a),v=pixel(b)
                guard u != v else {continue}
                background.append(Instance(ends:SIMD4(u.x,u.y,v.x,v.y),color:SIMD4(1,1,1,orbit.opacity),
                                           style:SIMD4(0,0,orbitWidth*lineScale,0)))
            }
        }
        if scene.missionOpacity>0,let first=scene.mission.first {
            var last=first
            for point in scene.mission.dropFirst() {
                if let (a,b)=scene.projection.projectSegment(last,point) {
                    let u=pixel(a),v=pixel(b)
                    if u != v {
                        background.append(Instance(ends:SIMD4(u.x,u.y,v.x,v.y),
                                                   color:SIMD4(0.32,0.9,0.75,scene.missionOpacity),
                                                   style:SIMD4(0,0,max(0.85,orbitWidth)*lineScale,0)))
                    }
                }
                last=point
            }
        }
        var guides:[Instance]=[]
        for marker in scene.markers {
            switch marker {
            case let .dot(p,color,r):
                guides.append(spot(SIMD2(Double(p.x),Double(p.y)),color:color,radius:r))
            case let .skyDot(p,color,r):
                background.append(spot(SIMD2(Double(p.x),Double(p.y)),color:color,radius:r))
            case let .ring(p,r,color,stroke):
                guides.append(spot(SIMD2(Double(p.x),Double(p.y)),color:color,radius:Float(r),stroke:stroke))
            case let .glow(p,r,color,spread):
                let q=pixel(SIMD2(Double(p.x),Double(p.y)))
                // Under the solid surface, so this does not paint an artificial contour on it.
                background.append(Instance(ends:SIMD4(q.x,q.y,q.x,q.y),color:color,
                                           style:SIMD4(3,Float(r)*lineScale,spread*lineScale,0)))
            }
        }
        backdrop=batch(background)
        foreground=batch(guides)
        // Keep the existing caption priority while measuring the localized text at
        // the actual Dynamic Type size. Rasterize each string once per font/scale.
        var used:[CGRect]=[]
        // Reserve visible opaque model silhouettes before laying out text.
        // The bounded obstacle list excludes nebulous volumes and catalogue dots.
        let obstacles=scene.surfaces.filter{$0.nebulaView==nil && $0.input.nebulaStyle==0 && $0.radius>=1.5}
            .sorted{$0.radius>$1.radius}.prefix(80).map {surface -> (id:String,rect:CGRect) in
                let r=surface.radius*(surface.id=="saturn" ? 2.27:1)
                return (surface.id,CGRect(x:surface.point.x-r,y:surface.point.y-r,width:2*r,height:2*r))
            }
        captions.removeAll(keepingCapacity:true)
        guard labelOpacity>0 else {return}
        let attributes:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:UIColor.white]
        var ordinary=0
        var newCatalogueGlyphs=0
        // Higher density also lets neighboring names sit closer together.
        let gap=CGFloat(max(3,7-3*scene.tuning.value(.labelDensity)))
        for label in scene.captions where label.rank<2 || ordinary<captionLimit {
            let text=label.text as NSString
            let metrics=glyphs[label.text]?.size ?? text.size(withAttributes:attributes)
            let w=ceil(metrics.width),h=ceil(metrics.height)
            let margin:CGFloat=3
            guard w>0,h>0,w+2*margin<=CGFloat(size.x),h+2*margin<=CGFloat(size.y),
                  label.point.x>=0,Double(label.point.x)<=size.x,
                  label.point.y>=0,Double(label.point.y)<=size.y else {continue}
            let width=CGFloat(size.x),height=CGFloat(size.y)
            func placement(_ x:CGFloat,_ y:CGFloat,clamp:Bool)->CGRect? {
                var rect=CGRect(x:x-w/2,y:y-h/2,width:w,height:h)
                if clamp {
                    rect.origin.x=max(margin,min(rect.minX,width-w-margin))
                    rect.origin.y=max(margin,min(rect.minY,height-h-margin))
                } else if rect.minX<margin || rect.maxX>width-margin ||
                          rect.minY<margin || rect.maxY>height-margin {
                    return nil
                }
                guard !used.contains(where:{$0.insetBy(dx:-gap,dy:-gap).intersects(rect)}),
                      !obstacles.contains(where:{ obstacle in
                          // The selected large close-up may contain its own
                          // caption when there is no space outside the disk.
                          if label.rank==0 && label.bodyID==obstacle.id &&
                             obstacle.rect.width>=0.8*min(width,height) {return false}
                          return obstacle.rect.insetBy(dx:-2,dy:-2).intersects(rect)
                      }) else{return nil}
                return rect
            }
            var chosen=placement(label.point.x,label.point.y,clamp:true)
            if chosen==nil,let y=label.bodyY {
                let x=label.point.x
                let lateral=max(4,label.radius)+w/2+7
                chosen=placement(x,2*y-label.point.y,clamp:false)
                    ?? placement(x+lateral,y,clamp:false)
                    ?? placement(x-lateral,y,clamp:false)
                // Don't scatter ambiguous ordinary labels around a dense
                // conjunction. The selected caption may use a little more room.
                if chosen==nil && label.rank<2 {
                    chosen=placement(x+lateral,label.point.y,clamp:false)
                        ?? placement(x-lateral,label.point.y,clamp:false)
                }
            }
            let coldCatalogueGlyph=label.rank>=4 && glyphs[label.text]==nil
            guard let rect=chosen,(!coldCatalogueGlyph || newCatalogueGlyphs<3),
                  let mask=glyph(label.text,size:rect.size,attributes:attributes,scale:displayScale) else {continue}
            if coldCatalogueGlyph {newCatalogueGlyphs+=1}
            if label.rank>=2 {ordinary += 1}
            used.append(rect)
            captions.append(DrawCaption(glyph:mask,rect:SIMD4(Float(Double(rect.minX)*sx),Float(Double(rect.minY)*sy),
                                                              Float(Double(rect.width)*sx),Float(Double(rect.height)*sy)),
                                         opacity:(label.rank<2 ? 1:0.8)*labelOpacity*label.opacity))
        }
    }

    private func batch(_ data:[Instance])->Batch? {
        guard !data.isEmpty else{return nil}
        return data.withUnsafeBufferPointer { ptr in
            guard let address=ptr.baseAddress,
                  let buffer=device.makeBuffer(bytes:address,length:ptr.count*MemoryLayout<Instance>.stride,
                                               options:.storageModeShared) else {return nil}
            return Batch(buffer:buffer,count:ptr.count)
        }
    }

    private func glyph(_ text:String,size:CGSize,attributes:[NSAttributedString.Key:Any],scale:CGFloat)->Glyph? {
        if let entry=glyphs[text] {return entry}
        let format=UIGraphicsImageRendererFormat()
        format.scale=scale;format.opaque=false;format.preferredRange = .standard
        let img=UIGraphicsImageRenderer(size:size,format:format).image { _ in
            (text as NSString).draw(at:.zero,withAttributes:attributes)
        }
        guard let bitmap=img.cgImage,bitmap.width>0,bitmap.height>0 else{return nil}
        let w=bitmap.width,h=bitmap.height
        let descriptor=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:w,height:h,mipmapped:false)
        descriptor.usage = .shaderRead
        descriptor.storageMode = .shared
        guard let texture=device.makeTexture(descriptor:descriptor) else{return nil}
        // Only coverage is uploaded: predictable for SDR and EDR, regardless of
        // UIKit's backing CGImage color format or the loader's alpha swizzle.
        var rgba=[UInt8](repeating:0,count:w*h*4)
        let rasterized=rgba.withUnsafeMutableBytes { bytes -> Bool in
            guard let raw=bytes.baseAddress,
                  let raster=CGContext(data:raw,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                                       space:CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue |
                                                  CGBitmapInfo.byteOrder32Big.rawValue) else{return false}
            raster.setBlendMode(.copy)
            raster.draw(bitmap,in:CGRect(x:0,y:0,width:w,height:h))
            return true
        }
        guard rasterized else{return nil}
        let coverage=stride(from:3,to:rgba.count,by:4).map{rgba[$0]}
        coverage.withUnsafeBytes { bytes in
            if let raw=bytes.baseAddress {
                texture.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:raw,bytesPerRow:w)
            }
        }
        let entry=Glyph(texture:texture,size:size)
        if glyphs.count>=384,let stale=glyphs.keys.first {glyphs.removeValue(forKey:stale)}
        glyphs[text]=entry
        return entry
    }

    func drawBackdrop(_ e:MTLRenderCommandEncoder) { draw(backdrop,e) }
    func drawForeground(_ e:MTLRenderCommandEncoder) {
        draw(foreground,e)
        guard !captions.isEmpty else {return}
        e.setRenderPipelineState(labels)
        var dims=pixels
        e.setVertexBytes(&dims,length:MemoryLayout<SIMD2<Float>>.stride,index:1)
        for caption in captions {
            var rect=caption.rect,opacity=caption.opacity
            e.setVertexBytes(&rect,length:MemoryLayout<SIMD4<Float>>.stride,index:0)
            e.setFragmentBytes(&opacity,length:MemoryLayout<Float>.stride,index:0)
            e.setFragmentTexture(caption.glyph.texture,index:0)
            e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6)
        }
    }
    private func draw(_ batch:Batch?,_ e:MTLRenderCommandEncoder) {
        guard let batch else{return}
        e.setRenderPipelineState(guides)
        e.setVertexBuffer(batch.buffer,offset:0,index:0)
        var dims=pixels
        e.setVertexBytes(&dims,length:MemoryLayout<SIMD2<Float>>.stride,index:1)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:batch.count)
    }
}
