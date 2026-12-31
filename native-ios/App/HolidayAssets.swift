import UIKit
import SceneKit
import SceneKit.ModelIO
import ModelIO
import AVFoundation
import Compression
import CryptoKit

enum HolidayAssets {
    static func url(_ key:String, _ ext:String) -> URL? {
        if key=="holiday-fir",ext=="usdz" { return unpackedFirURL }
        return Bundle.main.url(forResource:key,withExtension:ext,subdirectory:"Holiday")
    }

    // Keep the precise dense needle mesh lossless, but compressed in small
    // bundled parts. The first background scene request reconstructs the
    // ordinary USDZ once, verifies its bytes, and reuses the cached model.
    private struct PackedFir:Decodable {
        struct Part:Decodable { let file:String;let byteSize:Int;let sha256:String }
        struct Packing:Decodable { let format:String;let parts:[Part];let packedByteSize:Int }
        let bytes:Int
        let sha256:String
        let packing:Packing
    }
    private static func digest(_ data:Data)->String {
        SHA256.hash(data:data).map { String(format:"%02x",Int($0)) }.joined()
    }
    private static let unpackedFirURL:URL? = {
        guard let manifestURL=Bundle.main.url(forResource:"fir-source",withExtension:"json",subdirectory:"Holiday"),
              let manifestData=try? Data(contentsOf:manifestURL),
              let info=try? JSONDecoder().decode(PackedFir.self,from:manifestData),
              info.bytes>0,info.bytes<=20*1024*1024,
              info.packing.format=="raw-deflate-rfc1951",
              (1...8).contains(info.packing.parts.count) else {
            NSLog("Holiday fir manifest unavailable");return nil
        }
        let files=FileManager.default
        let folder=files.temporaryDirectory.appendingPathComponent("AphelionHoliday",isDirectory:true)
        let target=folder.appendingPathComponent("fir-"+info.sha256+".usdz")
        if let cached=try? Data(contentsOf:target,options:.mappedIfSafe),
           cached.count==info.bytes,digest(cached)==info.sha256 { return target }
        var packed=Data()
        guard info.packing.packedByteSize>0,info.packing.packedByteSize<=20*1024*1024 else { return nil }
        packed.reserveCapacity(info.packing.packedByteSize)
        for (index,part) in info.packing.parts.enumerated() {
            let name="holiday-fir-part"+String(index)
            guard part.file==name+".deflate",
                  let source=Bundle.main.url(forResource:name,withExtension:"deflate",subdirectory:"Holiday"),
                  let data=try? Data(contentsOf:source,options:.mappedIfSafe),
                  data.count==part.byteSize,digest(data)==part.sha256 else {
                NSLog("Holiday fir archive part unavailable: %@",name);return nil
            }
            packed.append(data)
        }
        guard packed.count==info.packing.packedByteSize else{return nil}
        let capacity=info.bytes+1
        var decoded=Data(count:capacity)
        let count=decoded.withUnsafeMutableBytes { dest in
            packed.withUnsafeBytes { source in
                guard let output=dest.bindMemory(to:UInt8.self).baseAddress,
                      let input=source.bindMemory(to:UInt8.self).baseAddress else{return 0}
                return compression_decode_buffer(output,capacity,input,packed.count,nil,COMPRESSION_ZLIB)
            }
        }
        guard count==info.bytes else { NSLog("Holiday fir decompression failed");return nil }
        decoded.removeLast()
        guard digest(decoded)==info.sha256 else { NSLog("Holiday fir checksum mismatch");return nil }
        do {
            try files.createDirectory(at:folder,withIntermediateDirectories:true,attributes:nil)
            try decoded.write(to:target,options:.atomic)
            return target
        } catch { NSLog("Holiday fir cache write failed: %@",error.localizedDescription);return nil }
    }()

    private static let art:NSCache<NSString,UIImage> = {
        let cache=NSCache<NSString,UIImage>();cache.countLimit=12;cache.totalCostLimit=16*1024*1024;return cache
    }()
    static func image(_ key:String, _ ext:String) -> UIImage? {
        let id=(key+"."+ext) as NSString
        if let image=art.object(forKey:id) { return image }
        guard let path=url(key,ext)?.path,let image=UIImage(contentsOfFile:path) else { return nil }
        art.setObject(image,forKey:id,cost:(image.cgImage?.bytesPerRow ?? Int(image.size.width)*4)*(image.cgImage?.height ?? Int(image.size.height)))
        return image
    }

    // Cache a few source models; geometry is shared by cloned instances.
    private final class ModelTemplate {
        let node:SCNNode
        let bounds:(min:SCNVector3,max:SCNVector3)
        private let lock=NSLock()
        init(node:SCNNode,bounds:(min:SCNVector3,max:SCNVector3)) { self.node=node;self.bounds=bounds }
        func clone()->SCNNode { lock.lock();defer { lock.unlock() };return node.clone() }
    }
    private static let props:NSCache<NSString,ModelTemplate> = {
        let cache=NSCache<NSString,ModelTemplate>();cache.countLimit=12;cache.totalCostLimit=64*1024*1024;return cache
    }()
    // The one visited fir is not evicted by opening a series of prize models.
    private static let firProps:NSCache<NSString,ModelTemplate> = {
        let cache=NSCache<NSString,ModelTemplate>();cache.countLimit=1;cache.totalCostLimit=64*1024*1024;return cache
    }()

    /// Bounds from the actual rendered mesh corners, transformed to the root.
    /// Imported scenes may have enormous empty transform-node extents or off-center pivots.
    static func visualBounds(_ root:SCNNode)->(min:SCNVector3,max:SCNVector3)? {
        var low=SCNVector3(Float.infinity,Float.infinity,Float.infinity)
        var high=SCNVector3(-Float.infinity,-Float.infinity,-Float.infinity)
        var found=false
        func include(_ node:SCNNode) {
            guard !node.isHidden,let geometry=node.geometry else { return }
            let bounds=geometry.boundingBox
            for x in [bounds.min.x,bounds.max.x] { for y in [bounds.min.y,bounds.max.y] { for z in [bounds.min.z,bounds.max.z] {
                let v=node.convertPosition(SCNVector3(x,y,z),to:root)
                guard v.x.isFinite,v.y.isFinite,v.z.isFinite else { continue }
                low=SCNVector3(min(low.x,v.x),min(low.y,v.y),min(low.z,v.z))
                high=SCNVector3(max(high.x,v.x),max(high.y,v.y),max(high.z,v.z));found=true
            } } }
        }
        include(root)
        root.enumerateChildNodes { node,_ in include(node) }
        return found ? (low,high) : nil
    }

    static func decorativeModel(_ key:String,extent:Float?=nil,centered:Bool=false) -> SCNNode? {
        let template:ModelTemplate
        let cache=key=="holiday-fir" ? firProps : props
        if let cached=cache.object(forKey:key as NSString) { template=cached }
        else {
            guard let assetURL=url(key,"usdz") else {
                NSLog("Holiday USDZ missing: %@",key);return nil
            }
            func makeTemplate(_ scene:SCNScene)->ModelTemplate? {
                let root=SCNNode()
                // Keep the imported root's transform and geometry, not just its children.
                root.addChildNode(scene.rootNode.clone())
                guard let b=visualBounds(root) else { return nil }
                let extent=Swift.max(b.max.x-b.min.x,Swift.max(b.max.y-b.min.y,b.max.z-b.min.z))
                guard extent.isFinite,extent>0.00001 else { return nil }
                return ModelTemplate(node:root,bounds:b)
            }
            var imported:ModelTemplate?
            do {
                imported=makeTemplate(try SCNScene(url:assetURL,options:nil))
                if imported == nil { NSLog("Holiday USDZ has no renderable SceneKit geometry: %@",key) }
            } catch {
                NSLog("Holiday USDZ SceneKit load failed %@: %@",key,error.localizedDescription)
            }
            // Independent Apple importer for USDZ variants rejected by SceneKit's URL loader.
            if imported == nil,MDLAsset.canImportFileExtension("usdz") {
                let asset=MDLAsset(url:assetURL)
                if asset.count>0 { imported=makeTemplate(SCNScene(mdlAsset:asset)) }
                if imported != nil { NSLog("Holiday USDZ loaded using ModelIO: %@",key) }
            }
            guard let loaded=imported else {
                NSLog("Holiday USDZ unavailable: %@",key);return nil
            }
            template=loaded
            let bytes=(try? assetURL.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 1_000_000
            cache.setObject(template,forKey:key as NSString,cost:bytes*4)
        }
        let model=template.clone()
        guard let extent else { return model }
        let bounds=template.bounds
        let min=bounds.min,max=bounds.max
        let largest=Swift.max(max.x-min.x,Swift.max(max.y-min.y,max.z-min.z))
        guard largest.isFinite,largest>0.00001,extent.isFinite,extent>0 else { return nil }
        model.position=SCNVector3(-(min.x+max.x)/2,centered ? -(min.y+max.y)/2 : -min.y,-(min.z+max.z)/2)
        let normalized=SCNNode();normalized.addChildNode(model)
        let scale=extent/largest
        normalized.scale=SCNVector3(scale,scale,scale)
        let result=SCNNode();result.addChildNode(normalized)
        return result
    }

    // Neutral wide environment map at moderate luminance. Room photographs are
    // not HDR light probes and must never be sampled as such.
    static let studioEnvironment:UIImage = UIGraphicsImageRenderer(size:CGSize(width:256,height:128)).image { context in
        let cg=context.cgContext
        let colors=[UIColor(white:0.52,alpha:1).cgColor,UIColor(white:0.24,alpha:1).cgColor,UIColor(white:0.13,alpha:1).cgColor] as CFArray
        if let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,0.52,1]) {
            cg.drawLinearGradient(gradient,start:CGPoint(x:128,y:0),end:CGPoint(x:128,y:128),options:[])
        }
    }

    static func firModel(_ style:HolidayFir)->SCNNode? {
        guard let model=decorativeModel("holiday-fir",extent:Float(style.height)),let bounds=visualBounds(model) else { return nil }
        let scaleY=Float(style.height)/max(0.001,bounds.max.y-bounds.min.y)
        let radius=Float(style.height)*Float(HolidayTreeLayout.sourceRadiusRatio)
        let horizontal=Float(style.width)/max(0.001,radius)
        model.scale=SCNVector3(horizontal,scaleY,horizontal)
        // Source geometry retains its detailed needle and bark textures. Tints
        // change foliage only and never brighten the tree to pure white.
        let tint:UIColor
        switch style {
        case .spruce,.alpine,.slim: tint = .white
        case .silver: tint = UIColor(red:0.70,green:0.89,blue:0.96,alpha:1)
        case .snowy: tint = UIColor(red:0.85,green:0.95,blue:1,alpha:1)
        case .golden: tint = UIColor(red:0.99,green:0.90,blue:0.52,alpha:1)
        case .midnight: tint = UIColor(red:0.66,green:0.78,blue:1,alpha:1)
        case .pink: tint = UIColor(red:1,green:0.69,blue:0.78,alpha:1)
        }
        do {
            model.enumerateChildNodes { child,_ in
                guard let geo=child.geometry?.copy() as? SCNGeometry else { return }
                geo.materials=geo.materials.map { mat in
                    let name=((child.name ?? "")+" "+(mat.name ?? "")).lowercased()
                    guard name.contains("needle") || name.contains("foliage") || name.contains("leaf") || name.contains("brunch") else { return mat }
                    let recolored=mat.copy() as? SCNMaterial ?? mat
                    recolored.multiply.contents=tint
                    recolored.metalness.contents=0.0
                    recolored.roughness.contents=0.88
                    recolored.isDoubleSided=true
                    // Original cutout silhouette is now physical mesh
                    // geometry with RGB textures. Never reintroduce alpha
                    // blending: it caused see-through needles in build 425.
                    recolored.transparent.contents=nil
                    recolored.transparency=1
                    recolored.blendMode = .replace
                    recolored.writesToDepthBuffer=true
                    recolored.readsFromDepthBuffer=true
                    return recolored
                }
                child.geometry=geo
            }
        }
        return model
    }

}

/// One paused/reusable decoder owned by the tab session; async asset I/O
/// keeps AVFoundation out of initial SwiftUI/SceneKit construction.
@MainActor final class HolidayMovieSession {
    private let queue=AVQueuePlayer()
    private var loop:AVPlayerLooper?
    private var loadedRoom:HolidayRoom?
    private var loadingRoom:HolidayRoom?
    private var requestedRoom:HolidayRoom?
    private var load:Task<Void,Never>?
    private var requestID=0
    private var active=false
    private weak var owner:HolidayMovieView?

    init() { queue.isMuted=true }

    func update(_ room:HolidayRoom,active:Bool,owner:HolidayMovieView) {
        self.owner=owner;self.active=active;requestedRoom=room
        guard active else { queue.pause();return }
        if loadedRoom==room {
            owner.connect(queue)
            if queue.rate==0 { queue.play() }
            return
        }
        owner.hideFrame();queue.pause()
        if loadingRoom==room { return }
        load?.cancel();requestID += 1
        let token=requestID
        loadingRoom=room
        guard let url=HolidayAssets.url(room.rawValue,"mp4") else { loadingRoom=nil;return }
        let asset=AVURLAsset(url:url)
        load=Task { [weak self] in
            let playable=(try? await asset.load(.isPlayable)) ?? false
            let duration=try? await asset.load(.duration)
            guard let self,self.requestID==token else{return}
            self.loadingRoom=nil;self.load=nil
            guard playable,let duration,duration.isNumeric,CMTimeGetSeconds(duration)>0,!Task.isCancelled,self.requestedRoom==room else{return}
            self.queue.pause();self.loop?.disableLooping();self.loop=nil
            self.queue.removeAllItems()
            self.loop=AVPlayerLooper(player:self.queue,templateItem:AVPlayerItem(asset:asset))
            self.loadedRoom=room
            if self.active {
                self.owner?.connect(self.queue)
                self.queue.play()
            }
        }
    }

    func pause() { active=false;queue.pause() }

    func detach(_ view:HolidayMovieView) {
        guard owner===view else{return}
        owner=nil;pause()
    }
}

@MainActor final class HolidayMovieView:UIView {
    override class var layerClass:AnyClass { AVPlayerLayer.self }
    private var video:AVPlayerLayer { layer as! AVPlayerLayer }
    private weak var session:HolidayMovieSession?
    private var ready:NSKeyValueObservation?

    override init(frame:CGRect) {
        super.init(frame:frame)
        isOpaque=false;backgroundColor = .clear
        video.backgroundColor=UIColor.clear.cgColor
        video.videoGravity = .resizeAspectFill
        video.opacity=0
        // Keep the poster visible until AVPlayerLayer has an actual frame.
        ready=video.observe(\.isReadyForDisplay,options:[.new]) { [weak self] _,_ in
            DispatchQueue.main.async { [weak self] in
                guard let self else{return}
                self.video.opacity=self.video.isReadyForDisplay && self.video.player != nil ? 1 : 0
            }
        }
    }
    required init?(coder:NSCoder) { fatalError("init(coder:) has not been implemented") }

    func connect(_ player:AVQueuePlayer) {
        guard video.player !== player else{return}
        video.opacity=0;video.player=player
        if video.isReadyForDisplay { video.opacity=1 }
    }

    func hideFrame() { video.opacity=0;video.player=nil }

    func update(_ room:HolidayRoom,active:Bool,session:HolidayMovieSession) {
        if self.session !== session { self.session?.detach(self);self.session=session }
        session.update(room,active:active,owner:self)
    }

    func releaseMovie() {
        session?.detach(self);session=nil;hideFrame()
    }
}
