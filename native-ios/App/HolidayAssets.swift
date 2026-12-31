import UIKit
import SceneKit
import AVFoundation

enum HolidayAssets {
    static func url(_ key:String, _ ext:String) -> URL? {
        Bundle.main.url(forResource:key,withExtension:ext,subdirectory:"Holiday")
    }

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
    private static let props:NSCache<NSString,SCNNode> = {
        let cache=NSCache<NSString,SCNNode>();cache.countLimit=12;cache.totalCostLimit=64*1024*1024;return cache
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
        let template:SCNNode
        if let cached=props.object(forKey:key as NSString) { template=cached }
        else {
            guard let assetURL=url(key,"usdz"),let scene=try? SCNScene(url:assetURL,options:nil) else { return nil }
            template=SCNNode()
            for child in scene.rootNode.childNodes { template.addChildNode(child.clone()) }
            guard visualBounds(template) != nil else { return nil }
            let bytes=(try? assetURL.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 1_000_000
            props.setObject(template,forKey:key as NSString,cost:bytes*4)
        }
        let model=template.clone()
        guard let extent else { return model }
        guard let bounds=visualBounds(model) else { return nil }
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
                    guard name.contains("needle") || name.contains("foliage") || name.contains("leaf") else { return mat }
                    let recolored=mat.copy() as? SCNMaterial ?? mat
                    recolored.multiply.contents=tint
                    recolored.metalness.contents=0.0
                    recolored.roughness.contents=0.88
                    recolored.isDoubleSided=true
                    // Explicit alpha from the foliage texture guards SceneKit
                    // importers that do not preserve USD preview transparency.
                    if let texture=recolored.diffuse.contents,!(texture is UIColor) {
                        recolored.transparent.contents=texture
                        recolored.transparencyMode = .aOne
                        recolored.blendMode = .alpha
                    }
                    return recolored
                }
                child.geometry=geo
            }
        }
        return model
    }

}

@MainActor final class HolidayMovieView:UIView {
    override class var layerClass:AnyClass { AVPlayerLayer.self }
    private let queue=AVQueuePlayer()
    private var loop:AVPlayerLooper?
    private var playback=HolidayPlayback()
    private var video:AVPlayerLayer { layer as! AVPlayerLayer }

    func update(_ room:HolidayRoom,active:Bool) {
        switch playback.update(room,active:active) {
        case .replace:
            queue.pause()
            loop?.disableLooping()
            queue.removeAllItems()
            guard let url=HolidayAssets.url(room.rawValue,"mp4") else { return }
            queue.isMuted=true
            video.player=queue
            video.videoGravity = .resizeAspectFill
            loop=AVPlayerLooper(player:queue,templateItem:AVPlayerItem(url:url))
            queue.play()
        case .resume: queue.play()
        case .pause: queue.pause()
        case .unchanged: break
        }
    }
    func releaseMovie() {
        queue.pause()
        loop?.disableLooping()
        loop=nil
        queue.removeAllItems()
        video.player=nil
        playback=HolidayPlayback()
    }
}
