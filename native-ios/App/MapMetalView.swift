import SwiftUI
import MetalKit
import ImageIO

// One GPU view for the entire map. Positions remain Double in the world model
// and are projected on CPU before conversion to Float pixel coordinates.
struct MapSurface {
    let id: String
    let point: CGPoint
    let radius: CGFloat
    let depth: Double
    let input: SurfaceInput
    let color: SIMD3<Float>
    var nebulaView:NebulaMapProjection?=nil
    var miniature:Float=0
}
struct MapMetalView: UIViewRepresentable {
    let frame: MapRenderFrame
    let fps:Int
    let textureLimit:Int
    let hdrEnabled:Bool
    let presentationMeter: MapFrameMeter?
    var selectedID=""
    var transparent=false
    var drawTransparentMapGuides=false
    var animate=true

    private final class Canvas: MTKView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil,isPaused {setNeedsDisplay()}
        }
    }

    func makeCoordinator() -> Renderer { Renderer() }
    func makeUIView(context: Context) -> MTKView {
        let view = Canvas(frame:.zero,device:MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = hdrEnabled ? .rgba16Float : .bgra8Unorm
        if hdrEnabled,let layer=view.layer as? CAMetalLayer {
            layer.colorspace=CGColorSpace(name:CGColorSpace.extendedLinearSRGB)
            layer.wantsExtendedDynamicRangeContent=true
        }
        view.clearColor = MTLClearColorMake(0,0,0,transparent ? 0:1)
        view.isOpaque = !transparent
        view.backgroundColor = transparent ? .clear:.black
        view.layer.isOpaque = !transparent
        view.isUserInteractionEnabled = false
        view.preferredFramesPerSecond = fps
        view.framebufferOnly = true
        view.autoResizeDrawable=false
        context.coordinator.transparent=transparent
        context.coordinator.drawTransparentMapGuides=drawTransparentMapGuides
        context.coordinator.configure(view)
        view.delegate = context.coordinator
        context.coordinator.selectedID=selectedID
        context.coordinator.frame=frame
        context.coordinator.textureLimit=textureLimit
        context.coordinator.setPresentationMeter(presentationMeter)
        view.enableSetNeedsDisplay = false;view.isPaused = !animate
        return view
    }
    func updateUIView(_ view: MTKView,context: Context) {
        if view.preferredFramesPerSecond != fps {view.preferredFramesPerSecond=fps}
        context.coordinator.selectedID=selectedID
        context.coordinator.frame=frame
        context.coordinator.textureLimit=textureLimit
        context.coordinator.setPresentationMeter(presentationMeter)
        view.enableSetNeedsDisplay = false;view.isPaused = !animate
        if !animate {context.coordinator.releaseCloudTargets()}
    }
    static func dismantleUIView(_ view: MTKView,coordinator: Renderer) {
        view.isPaused = true;view.delegate = nil
        coordinator.setPresentationMeter(nil)
    }
    @MainActor final class Renderer: NSObject, MTKViewDelegate {
        var selectedID=""
        var frame:MapRenderFrame?
        var textureLimit=2048
        var transparent=false
        var drawTransparentMapGuides=false
        private var device: MTLDevice?
        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var nebulaPipeline: MTLRenderPipelineState?
        private var cloudCompositePipeline: MTLRenderPipelineState?
        func releaseCloudTargets() {cloudTextures.removeAll()}
        private var cloudTextures: [String:MTLTexture] = [:]
        private var stellarGlarePipeline: MTLRenderPipelineState?
        private struct StellarGlareUniforms {
            var geometry,spectral,optics:SIMD4<Float>
        }
        private var overlay: MapOverlayRenderer?
        private var accretion: AccretionCardRenderer?
        private var triedAccretion=false
        private var white: MTLTexture?
        private weak var canvas:MTKView?
        private var pending=Set<String>()
        private var coarseCache: [String:MTLTexture] = [:]
        private var cache: [String:MTLTexture] = [:]
        private var order: [String] = []
        private var missing = Set<String>()
        private var textureRetry=MapTextureRetry()
        private var cacheBytes=0
        private struct IcyTier {
            let width:Int
            let pair:TextureStore.Pair
        }
        private var icyCoarse: [String:TextureStore.Pair] = [:]
        private var icyFine: [String:IcyTier] = [:]
        private var icyOrder: [String] = []
        private var icyPending = Set<String>()
        private var icyFailed = Set<String>()
        private var icyRetry: [String:TimeInterval] = [:]
        private var icyBytes=0
        private let icyFineBudget=64*1024*1024
        private var frameProbe=GPUFrameProbe()
        private let quality=AdaptiveMetalQuality()
        private let flightLimit=DispatchSemaphore(value:2)
        private var presentationMeter: MapFrameMeter?
        private var presentationToken: UInt64 = 0
        #if targetEnvironment(simulator)
        private var lastNativeFrameLog=""
        #endif

        func setPresentationMeter(_ meter: MapFrameMeter?) {
            guard presentationMeter !== meter else { return }
            _ = presentationMeter?.restart()
            presentationMeter = meter
            presentationToken = meter?.restart() ?? 0
        }
        private let cacheBudget=96*1024*1024

        func configure(_ view: MTKView) {
            canvas=view
            guard let d = view.device,let library = d.makeDefaultLibrary() else { return }
            device = d;queue = d.makeCommandQueue()
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name:"aphSurfaceVertex")
            let usesEDR=view.colorPixelFormat == .rgba16Float
            desc.fragmentFunction = library.makeFunction(name:usesEDR ? "aphSurfaceFragmentEDR":"aphSurfaceFragment")
            desc.colorAttachments[0].pixelFormat = view.colorPixelFormat
            // All map fragments use straight alpha. A real body is opaque,
            // but its atmosphere, corona, rings and soft limb must not erase
            // the already drawn sky/wallpaper behind it.
            if let attachment=desc.colorAttachments[0] {
                attachment.isBlendingEnabled=true
                attachment.sourceRGBBlendFactor = .sourceAlpha
                attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
                attachment.sourceAlphaBlendFactor = .one
                attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            pipeline = try? d.makeRenderPipelineState(descriptor:desc)
            nebulaPipeline = pipeline
            let composite=MTLRenderPipelineDescriptor()
            composite.label="Premultiplied diffuse cloud composite"
            composite.vertexFunction=desc.vertexFunction
            composite.fragmentFunction=library.makeFunction(name:"aphCloudComposite")
            if let attachment=composite.colorAttachments[0] {
                attachment.pixelFormat=view.colorPixelFormat
                attachment.isBlendingEnabled=true
                attachment.sourceRGBBlendFactor = .one
                attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
                attachment.sourceAlphaBlendFactor = .one
                attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            cloudCompositePipeline=try? d.makeRenderPipelineState(descriptor:composite)
            let glow=MTLRenderPipelineDescriptor()
            glow.label="Bounded stellar camera glare"
            glow.vertexFunction=desc.vertexFunction
            glow.fragmentFunction=library.makeFunction(name:usesEDR ? "aphStellarGlareEDR":"aphStellarGlare")
            if let attachment=glow.colorAttachments[0] {
                attachment.pixelFormat=view.colorPixelFormat
                attachment.isBlendingEnabled=true
                attachment.sourceRGBBlendFactor = .one
                attachment.destinationRGBBlendFactor = .one
                attachment.sourceAlphaBlendFactor = .zero
                attachment.destinationAlphaBlendFactor = .one
            }
            stellarGlarePipeline=try? d.makeRenderPipelineState(descriptor:glow)
            overlay = MapOverlayRenderer(device:d,library:library,pixelFormat:view.colorPixelFormat)
            let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:1,height:1,mipmapped:false)
            td.usage = .shaderRead
            white = d.makeTexture(descriptor:td)
            let bytes: [UInt8] = [255,255,255,255]
            bytes.withUnsafeBytes { p in
                if let b = p.baseAddress { white?.replace(region:MTLRegionMake2D(0,0,1,1),mipmapLevel:0,withBytes:b,bytesPerRow:4) }
            }
        }
        private func texture(_ id:String,radius:CGFloat)->MTLTexture? {
            let requested=SurfaceTextureLOD.mapWidth(radiusPixels:Double(radius),maxWidth:textureLimit)
            // Bootstrap a small, permanent fallback. At most one request per
            // body can be in flight even if a gesture crosses several tiers.
            let coarse=SurfaceTextureLOD.coarseWidth
            if coarseCache[id]==nil && !missing.contains("\(id):\(coarse)") {
                return texture(id,width:coarse)
            }
            if let exact=texture(id,width:requested) {return exact}
            // Keep drawing the best available tier during upgrades or failures.
            for width in SurfaceTextureLOD.fallbackWidths(below:requested) {
                if width == SurfaceTextureLOD.coarseWidth,let retained=coarseCache[id] {return retained}
                let key="\(id):\(width)"
                if let retained=cache[key] {
                    order.removeAll{$0==key};order.append(key)
                    return retained
                }
            }
            return nil
        }

        private func texture(_ id:String,width requested:Int)->MTLTexture? {
            let key="\(id):\(requested)"
            if let t=coarseCache[id],requested==SurfaceTextureLOD.coarseWidth {return t}
            if let t=cache[key] {if order.last != key {order.removeAll{$0==key};order.append(key)};return t}
            let now=ProcessInfo.processInfo.systemUptime
            guard !missing.contains(key),!pending.contains(id),textureRetry.permits(key,at:now),let device else {return nil}
            guard let url=TextureStore.url(id:id) else {missing.insert(key);return nil}
            pending.insert(id)
            TextureStore.load(device:device,url:url,width:requested) { [weak self] texture in
                guard let self else {return}
                self.pending.remove(id)
                guard let texture else {
                    self.textureRetry.failed(key,at:ProcessInfo.processInfo.systemUptime)
                    return
                }
                self.textureRetry.succeeded(key)
                if requested==SurfaceTextureLOD.coarseWidth {
                    self.coarseCache[id]=texture
                } else {
                    guard requested<=self.textureLimit else {return}
                    let bytes=texture.width*texture.height*4*4/3
                    self.trimRegularCache(adding:bytes)
                    self.cache[key]=texture
                    self.order.append(key)
                    self.cacheBytes+=bytes
                }

            }
            return nil
        }

        private func trimRegularCache(adding bytes:Int) {
            while !order.isEmpty && (cacheBytes+bytes+icyBytes>cacheBudget || order.count>=12) {
                guard let victim=MapResidency.victim(order,protectedID:selectedID) else{break}
                order.removeAll{$0==victim}
                if let old=cache.removeValue(forKey:victim) {cacheBytes-=old.width*old.height*4*4/3}
            }
        }

        private func icyTexture(_ id:String,radius:CGFloat,nativeWidth:Int,now:TimeInterval)->TextureStore.Pair? {
            let cap=SurfaceTextureLOD.icyMapLimit(maxWidth:textureLimit,nativeWidth:nativeWidth)
            if let resident=icyFine[id],resident.width>cap {
                icyBytes-=resident.pair.estimatedBytes
                icyFine.removeValue(forKey:id);icyOrder.removeAll{$0==id}
            }
            let resident=icyFine[id]
            if resident != nil {
                icyOrder.removeAll{$0==id};icyOrder.append(id)
            }
            let base=icyCoarse[id]
            // Bootstrap with a cheap pair; later tiers can decode while the
            // settled smaller pair remains visible. No new decode on downzoom.
            guard let requested=SurfaceTextureLOD.icyRequestWidth(radiusPixels:Double(radius),maxWidth:textureLimit,
                      nativeWidth:nativeWidth,hasCoarsePair:base != nil,loadedFineWidth:resident?.width)
            else{return resident?.pair ?? base}
            let key="\(id):\(requested)"
            let retryKey="pair:"+key
            if !icyPending.contains(id), !icyFailed.contains(key),
                textureRetry.permits(retryKey,at:now),now >= (icyRetry[id] ?? 0), let device {
                guard TextureStore.url(id:id) != nil,TextureStore.url(id:id+"relief") != nil else {
                    icyFailed.insert(key)
                    return resident?.pair ?? base
                }
                icyPending.insert(id)
                TextureStore.loadPair(id:id,device:device,width:requested) { [weak self] pair in
                    guard let self else{return}
                    self.icyPending.remove(id)
                    guard let pair else {
                        self.textureRetry.failed(retryKey,at:ProcessInfo.processInfo.systemUptime)
                        return
                    }
                    self.textureRetry.succeeded(retryKey)
                    self.storeIcyPair(id:id,nativeWidth:nativeWidth,width:requested,pair:pair)

                }
            }
            return resident?.pair ?? base
        }

        private func storeIcyPair(id:String,nativeWidth:Int,width:Int,pair:TextureStore.Pair) {
            if width == SurfaceTextureLOD.coarseWidth {icyCoarse[id]=pair;return}
            guard width<=SurfaceTextureLOD.icyMapLimit(maxWidth:textureLimit,nativeWidth:nativeWidth) else{return}
            if let old=icyFine.removeValue(forKey:id) {icyBytes-=old.pair.estimatedBytes}
            icyOrder.removeAll{$0==id}
            // Bound the extra residency. Retain the coarse coverage pair
            // even on eviction, so distant bodies never switch to raw gaps.
            while icyBytes+pair.estimatedBytes>icyFineBudget,!icyOrder.isEmpty {
                let key=icyOrder.removeFirst()
                if let old=icyFine.removeValue(forKey:key) {icyBytes-=old.pair.estimatedBytes}
                // Prevent immediate re-decodes if two huge disks contend.
                icyRetry[key]=ProcessInfo.processInfo.systemUptime+1.5
            }
            icyFine[id]=IcyTier(width:width,pair:pair);icyOrder.append(id)
            icyBytes+=pair.estimatedBytes
            trimRegularCache(adding:0)
        }
        private func closeCloud(_ surface:MapSurface,size:SIMD2<Double>)->Bool {
            guard surface.input.nebulaStyle>0 else{return false}
            return surface.nebulaView.map{norm($0.eye)<1.6} == true || NebulaMapProjection.coversDisplay(
                point:SIMD2(Double(surface.point.x),Double(surface.point.y)),
                radius:Double(surface.radius),size:size)
        }

        private func renderCloseCloud(_ surface:MapSurface,frame:MapRenderFrame,
                                      command:MTLCommandBuffer,width:Int,height:Int,headroom:Float,
                                      fps:Int,pixelFormat:MTLPixelFormat,white:MTLTexture)->MTLTexture? {
            guard let device,let nebulaPipeline,cloudCompositePipeline != nil else{return nil}
            let extent=NebulaMapProjection.volumeRasterSize(width:width,height:height)
            let texture:MTLTexture
            if let existing=cloudTextures[surface.id],existing.width==extent.x,existing.height==extent.y,
               existing.pixelFormat==pixelFormat {
                texture=existing
            } else {
                let descriptor=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:pixelFormat,
                    width:extent.x,height:extent.y,mipmapped:false)
                descriptor.usage=[.renderTarget,.shaderRead]
                descriptor.storageMode = .private
                guard let made=device.makeTexture(descriptor:descriptor) else{return nil}
                texture=made;cloudTextures[surface.id]=made
            }
            let sx=Double(extent.x)/frame.projection.size.x,sy=Double(extent.y)/frame.projection.size.y
            let cx=Double(surface.point.x)*sx,cy=Double(surface.point.y)*sy,r=Double(surface.radius)*min(sx,sy)
            guard cx.isFinite,cy.isFinite,r.isFinite,r>0 else{return nil}
            func screen(_ v:Vector)->SIMD3<Float> {
                let p=frame.projection.viewCoordinates(v)
                return SIMD3(Float(p.x),Float(p.y),Float(p.z))
            }
            let axis=screen(surface.input.axis)
            let offset=NebulaMapProjection.normalizedOffset(point:SIMD2(cx,cy),radius:r)
            var u=SurfaceShaderUniforms(
                axis:SIMD4(axis,surface.input.projectedSpin(axis:axis,project:screen)),light:.zero,
                color:SIMD4(surface.color,0),options:SIMD4(0,0,Float(r),0),
                viewport:SIMD4(Float(extent.x),Float(extent.y),Float(cx),Float(cy)),
                atmosphere:.zero,shape:SIMD4(1,0,0,0),source:.zero,occluder0:.zero,occluder1:.zero,
                occluder2:SIMD4(Float(offset.x),Float(offset.y),0,1),
                occluder3:SIMD4(0,0,0,fps>=60 ? 9:12),
                procedural:.zero,traits:.zero,sourceTint:.zero,extraLight0:.zero,extraTint0:.zero,
                extraLight1:.zero,extraTint1:.zero,planetshine:.zero,
                display:SIMD4(0,0,0,surface.input.nebulaStyle))
            if let ray=surface.nebulaView {
                u.occluder0=SIMD4(Float(ray.eye.x),Float(ray.eye.y),Float(ray.eye.z),1)
                u.occluder1=SIMD4(Float(ray.center.x*sx),Float(ray.center.y*sy),Float(ray.focal*sx),Float(ray.focal*sy))
            }
            let pass=MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture=texture
            pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,0)
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            guard let encoder=command.makeRenderCommandEncoder(descriptor:pass) else{return nil}
            encoder.setViewport(MTLViewport(originX:0,originY:0,width:Double(extent.x),height:Double(extent.y),znear:0,zfar:1))
            encoder.setScissorRect(MTLScissorRect(x:0,y:0,width:extent.x,height:extent.y))
            encoder.setRenderPipelineState(nebulaPipeline)
            encoder.setFragmentBytes(&u,length:MemoryLayout<SurfaceShaderUniforms>.stride,index:0)
            if pixelFormat == .rgba16Float {
                var available=headroom
                encoder.setFragmentBytes(&available,length:MemoryLayout<Float>.stride,index:1)
            }
            for index in 0..<3 {encoder.setFragmentTexture(white,index:index)}
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.endEncoding()
            return texture
        }

        func mtkView(_ view: MTKView,drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard !view.isPaused,view.window != nil,let frame else { return }
            // Match the GPU's throughput instead of blocking gestures on a
            // growing queue of drawables. The latest map frame supersedes a
            // dropped submission; its physics date is not advanced here.
            guard flightLimit.wait(timeout:.now()) == .success else {
                return
            }
            let now=ProcessInfo.processInfo.systemUptime
            var submitted=false
            defer {if !submitted {flightLimit.signal()}}
            let size=frame.projection.size
            let closeClouds=frame.surfaces.filter{closeCloud($0,size:size)}
            // Command buffers retain textures until completion. Drop obsolete
            // cloud targets from the cache so ordinary body atlases can recover.
            if !cloudTextures.isEmpty && (cloudTextures.count != closeClouds.count || closeClouds.contains(where:{cloudTextures[$0.id] == nil})) {
                let activeIDs=Set(closeClouds.map(\.id))
                cloudTextures=cloudTextures.filter {activeIDs.contains($0.key)}
            }
            // Keep the entire map at the attached screen's native resolution.
            // Adaptive quality must never resize the shared map drawable: only
            // the diffuse cloud volume has its own independently bounded raster.
            let nativeScale=view.window?.windowScene?.screen.scale ?? view.contentScaleFactor
            let idle=flightLimit.wait(timeout:.now()) == .success
            if idle {flightLimit.signal()}
            guard quality.prepare(view,adaptive:false,canResize:idle,nativePixelScale:nativeScale) != nil else {
                return
            }
            if frame.accretion != nil,!triedAccretion,let device {
                triedAccretion=true
                accretion=AccretionCardRenderer(device:device,pixelFormat:view.colorPixelFormat)
            }
            guard let pipeline,let queue,let white,let drawable = view.currentDrawable,
                  let pass = view.currentRenderPassDescriptor,let command = queue.makeCommandBuffer() else { return }
            let width = Int(drawable.texture.width),height = Int(drawable.texture.height)
            guard size.x>0,size.y>0,width>0,height>0,
                  Double(width)==Double(view.drawableSize.width),Double(height)==Double(view.drawableSize.height),
                  let attachment=pass.colorAttachments[0].texture,
                  attachment.width==width,attachment.height==height else{return}
            let usesEDR=view.colorPixelFormat == .rgba16Float
            let screenHeadroom=view.window?.windowScene?.screen.currentEDRHeadroom ?? 1
            var headroom=MapEDR.usableHeadroom(Double(screenHeadroom))
            // A cloud's own texture is reused in order on the same Metal
            // command queue. It is cleared each frame, so no cloud pixels
            // survive when the next frame focuses on another object.
            var cloudLayers:[String:MTLTexture]=[:]
            for cloud in closeClouds {
                cloudLayers[cloud.id]=renderCloseCloud(cloud,frame:frame,command:command,width:width,height:height,
                    headroom:headroom,fps:view.preferredFramesPerSecond,pixelFormat:view.colorPixelFormat,white:white)
            }
            #if targetEnvironment(simulator)
            let nativeLine="MAP_NATIVE_FRAME \(selectedID) \(width)x\(height) points=\(view.bounds.width)x\(view.bounds.height) scale=\(nativeScale)"
            if nativeLine != lastNativeFrameLog {
                lastNativeFrameLog=nativeLine
                if let data=(nativeLine+"\n").data(using:.utf8) {FileHandle.standardOutput.write(data)}
            }
            #endif
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,transparent ? 0:1)
            pass.colorAttachments[0].storeAction = .store
            guard let encoder=command.makeRenderCommandEncoder(descriptor:pass) else{return}
            encoder.setViewport(MTLViewport(originX:0,originY:0,width:Double(width),height:Double(height),znear:0,zfar:1))
            let sx=CGFloat(Double(width)/size.x),sy=CGFloat(Double(height)/size.y)
            let full=MTLScissorRect(x:0,y:0,width:width,height:height)
            encoder.setScissorRect(full)
            overlay?.prepare(frame,width:width,height:height,traits:view.traitCollection)
            if !transparent || drawTransparentMapGuides { overlay?.drawBackdrop(encoder) }
            encoder.setRenderPipelineState(pipeline)
            func screen(_ v: Vector) -> SIMD3<Float> {
                let p=frame.projection.viewCoordinates(v)
                return SIMD3(Float(p.x),Float(p.y),Float(p.z))
            }
            // Queue the selected atlas before background requests without changing painter order.
            if let focus=frame.surfaces.first(where:{$0.id==selectedID}),focus.input.usesAtlas,
               coarseCache[selectedID]==nil,TextureStore.pairedAtlasWidths[selectedID]==nil {
                _=texture(selectedID,width:SurfaceTextureLOD.coarseWidth)
            }
            for s in frame.surfaces {
                if let cloud=cloudLayers[s.id],let composite=cloudCompositePipeline {
                    encoder.setRenderPipelineState(composite)
                    encoder.setScissorRect(full)
                    var viewport=SIMD2(Float(width),Float(height))
                    encoder.setFragmentBytes(&viewport,length:MemoryLayout<SIMD2<Float>>.stride,index:0)
                    encoder.setFragmentTexture(cloud,index:0)
                    encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
                    continue
                }
                let isNebula=s.input.nebulaStyle>0
                if isNebula {
                    guard let nebulaPipeline else {continue}
                    encoder.setRenderPipelineState(nebulaPipeline)
                } else {encoder.setRenderPipelineState(pipeline)}
                let r = s.radius*min(sx,sy),cx=s.point.x*sx,cy=s.point.y*sy
                let pulsar = s.input.period>0
                let geometry = SurfaceRenderGeometry.make(id:s.id,input:s.input,project:screen)
                let halo: CGFloat = s.input.emissive && !s.input.usesAtlas ? 0.5 : 0
                let isComet=s.input.procedural.x == ProceduralAppearance.Kind.comet.rawValue
                let extentMultiplier:CGFloat
                if isNebula {extentMultiplier=1.18}
                else if isComet {extentMultiplier=CGFloat(CometAppearance.maximumExtent)}
                else if pulsar {extentMultiplier=s.input.radio ? 6.5 : 2.2}
                else if s.id == "saturn" {extentMultiplier=2.37}
                else {extentMultiplier=CGFloat(geometry.shape.x)*(1+max(halo,CGFloat(geometry.atmosphere.w)))}
                let kind=s.input.procedural.x
                let glare=s.input.emissive && !pulsar && r>=0.5
                    ? StellarGlareStyle.strength(kind:kind,radius:Double(s.radius))*frame.tuning.value(.glow)*(1-0.30*Double(s.miniature)):0
                let glareExtent=glare>0 && stellarGlarePipeline != nil
                    ? CGFloat(StellarGlareStyle.extent(radius:Double(r),shortEdge:Double(min(width,height)),pointsToPixels:Double(min(sx,sy)),spread:frame.tuning.value(.glowSize))):0
                let extent=max(r*extentMultiplier,glareExtent)+2
                guard r.isFinite,r>0,cx.isFinite,cy.isFinite,extent.isFinite else{continue}
                // Clamp on both sides before converting to integers; huge
                // offscreen positions can otherwise overflow Int even though
                // all rasterization happens within the viewport.
                let x0=s.nebulaView != nil ? 0:Int(floor(max(0,min(CGFloat(width),cx-extent))))
                let y0=s.nebulaView != nil ? 0:Int(floor(max(0,min(CGFloat(height),cy-extent))))
                let x1=s.nebulaView != nil ? width:Int(ceil(max(0,min(CGFloat(width),cx+extent))))
                let y1=s.nebulaView != nil ? height:Int(ceil(max(0,min(CGFloat(height),cy+extent))))
                guard x1>x0,y1>y0 else { continue }
                let nativeWidth=TextureStore.pairedAtlasWidths[s.id]
                // Atlas selection must not drop a tier when GPU timings fluctuate.
                let atlasRadius=r
                let paired=nativeWidth.flatMap { s.input.usesAtlas ? icyTexture(s.id,radius:atlasRadius,nativeWidth:$0,now:now):nil }
                let tx = nativeWidth != nil ? paired?.albedo : (s.input.usesAtlas ? texture(s.id,radius:atlasRadius):nil)
                let hasEarthAtlas = s.id == "earth" && tx != nil
                let clouds = hasEarthAtlas ? texture("clouds",radius:atlasRadius) : nil
                let night = hasEarthAtlas ? texture("earthnight",radius:atlasRadius) : nil
                let relief = paired?.relief
                var procedural = s.input.procedural
                if tx != nil { procedural.z = Float((clouds != nil ? 1:0) + (night != nil ? 2:0)) }
                let pulse=s.input.pulsarFrame(at:now)
                let a=pulse?.magneticAxis ?? s.input.axis
                let axis = pulsar ? SIMD3<Float>(Float(a.x),Float(a.y),Float(a.z)) : screen(a)
                var u = SurfaceShaderUniforms(axis:SIMD4(axis,pulse.map{Float($0.phase.x)} ?? s.input.projectedSpin(axis:axis,project:screen)),
                    light:SIMD4(screen(s.input.light),s.input.emissive ? 1:0),
                    color:SIMD4(s.input.tint ?? s.color,tx == nil ? 0:(relief == nil ? 1:2)),
                    options:SIMD4(pulsar ? 1:0,s.input.radio ? 1:0,Float(r),s.id == "saturn" ? 1:0),
                    viewport:SIMD4(Float(width),Float(height),Float(cx),Float(cy)),
                    atmosphere:geometry.atmosphere,shape:geometry.shape,source:geometry.source,
                    occluder0:geometry.occluders[0],occluder1:geometry.occluders[1],occluder2:geometry.occluders[2],occluder3:geometry.occluders[3],procedural:procedural,
                    traits:s.input.renderTraits(fps:view.preferredFramesPerSecond),
                    sourceTint:SIMD4(s.input.sourceTint,pulse.map { Float($0.phase.y) } ?? s.input.appearanceStyle),
                    extraLight0:geometry.extraLight0,extraTint0:geometry.extraTint0,
                    extraLight1:geometry.extraLight1,extraTint1:geometry.extraTint1,
                    planetshine:geometry.planetshine,
                    display:SIMD4(max(s.miniature*0.26,MapBodyPresentation.nightFloor(isComet:isComet,isIo:s.id=="io")),s.id=="earth" ? 1 : (s.id=="jupiter" ? 2:0),0,s.input.nebulaStyle),
                    signature:s.input.signature)
                if isNebula {
                    // These occluder slots are unused for cloud volumes. Keep
                    // coordinates dimensionless, and divide in Double first.
                    let offset=NebulaMapProjection.normalizedOffset(
                        point:SIMD2(Double(cx),Double(cy)),radius:Double(r))
                    u.occluder2=SIMD4(Float(offset.x),Float(offset.y),0,1)
                    u.occluder3=SIMD4(0,0,0,closeCloud(s,size:size) ? (view.preferredFramesPerSecond>=60 ? 4:6):0)
                    if let ray=s.nebulaView {
                        u.occluder0=SIMD4(Float(ray.eye.x),Float(ray.eye.y),Float(ray.eye.z),1)
                        u.occluder1=SIMD4(Float(ray.center.x*Double(sx)),Float(ray.center.y*Double(sy)),
                                         Float(ray.focal*Double(sx)),Float(ray.focal*Double(sy)))
                    } else {u.occluder0 = .zero}
                }
                encoder.setScissorRect(MTLScissorRect(x:x0,y:y0,width:x1-x0,height:y1-y0))
                encoder.setFragmentBytes(&u,length:MemoryLayout<SurfaceShaderUniforms>.stride,index:0)
                if usesEDR {
                    encoder.setFragmentBytes(&headroom,length:MemoryLayout<Float>.stride,index:1)
                }
                encoder.setFragmentTexture(tx ?? white,index:0)
                encoder.setFragmentTexture(relief ?? clouds ?? white,index:1)
                encoder.setFragmentTexture(night ?? white,index:2)
                encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
                if !transparent,let stellarGlarePipeline,glareExtent>r {
                    let color=s.input.tint ?? s.color
                    let neutral=SIMD3<Float>(repeating:max(color.x,max(color.y,color.z)))
                    let spectral=neutral+Float(frame.tuning.value(.starColor))*(color-neutral)
                    var glow=StellarGlareUniforms(geometry:SIMD4(Float(cx),Float(cy),Float(r),Float(glareExtent)),
                                                   spectral:SIMD4(spectral,Float(glare)),
                                                   optics:SIMD4(Float(frame.tuning.value(.rays)),0,0,0))
                    encoder.setRenderPipelineState(stellarGlarePipeline)
                    encoder.setFragmentBytes(&glow,length:MemoryLayout<StellarGlareUniforms>.stride,index:0)
                    encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
                    encoder.setRenderPipelineState(pipeline)
                }
            }
            if let gas=frame.accretion {
                accretion?.draw(encoder,frame:gas,projection:frame.projection,width:width,height:height)
            }
            encoder.setScissorRect(full)
            overlay?.drawForeground(encoder)
            encoder.endEncoding()
            if let meter = presentationMeter {
                let token = presentationToken
                drawable.addPresentedHandler { [weak meter] shown in
                    meter?.didPresent(at: shown.presentedTime, token: token)
                }
            }
            command.present(drawable)
            let semaphore=flightLimit
            command.addCompletedHandler { _ in semaphore.signal() }
            frameProbe.sample(command,tag:"map",start:now)
            submitted=true
            command.commit()
        }
    }
}
