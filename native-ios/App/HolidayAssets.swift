import UIKit
import SceneKit
import AVFoundation

enum HolidayAssets {
    static func url(_ key:String, _ ext:String) -> URL? {
        Bundle.main.url(forResource:key,withExtension:ext,subdirectory:"Holiday")
    }

    static func image(_ key:String, _ ext:String) -> UIImage? {
        guard let path=url(key,ext)?.path else { return nil }
        return UIImage(contentsOfFile:path)
    }

    // Converted CC BY 4.0 SimReady prop. No network requests or simulation SDK.
    static func decorativeModel(_ key:String) -> SCNNode? {
        guard let url=url(key,"usdz"),
              let scene=try? SCNScene(url:url,options:nil) else { return nil }
        let node=SCNNode()
        for child in scene.rootNode.childNodes { node.addChildNode(child.clone()) }
        return node.childNodes.isEmpty ? nil : node
    }

    // Blender writes little-endian XYZ, signed unit normals and a palette index.
    static func mesh(_ name:String, palette:[UIColor], glass:Bool=false) -> SCNGeometry? {
        guard let path=url(name,"fir"), let data=try? Data(contentsOf:path,options:.mappedIfSafe),
              !data.isEmpty, data.count % 30 == 0, data.count <= 3_000_000 else { return nil }
        let count=data.count/10
        var vertices=[SCNVector3](), normals=[SCNVector3](), colors=[Float]()
        let values=palette.map { c -> [Float] in
            var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0
            c.getRed(&r,green:&g,blue:&b,alpha:&a)
            return [Float(r),Float(g),Float(b),1]
        }
        vertices.reserveCapacity(count); normals.reserveCapacity(count); colors.reserveCapacity(count*4)
        data.withUnsafeBytes { (p:UnsafeRawBufferPointer) in
            for i in stride(from:0,to:p.count,by:10) {
                func coord(_ j:Int)->Float { Float(p.loadUnaligned(fromByteOffset:i+j,as:Int16.self))/8192 }
                func normal(_ j:Int)->Float { Float(Int8(bitPattern:p[i+j]))/126 }
                vertices.append(SCNVector3(coord(0),coord(2),coord(4)))
                normals.append(SCNVector3(normal(6),normal(7),normal(8)))
                colors.append(contentsOf:values[min(Int(p[i+9]),values.count-1)])
            }
        }
        let source=SCNGeometrySource(data:colors.withUnsafeBytes { Data($0) },semantic:.color,vectorCount:count,usesFloatComponents:true,componentsPerVector:4,bytesPerComponent:4,dataOffset:0,dataStride:16)
        let triangles=SCNGeometryElement(data:nil,primitiveType:.triangles,primitiveCount:count/3,bytesPerIndex:4)
        let geometry=SCNGeometry(sources:[SCNGeometrySource(vertices:vertices),SCNGeometrySource(normals:normals),source],elements:[triangles])
        let m=SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents=UIColor.white
        m.isDoubleSided=true
        m.roughness.contents=glass ? 0.14 : 0.82
        m.metalness.contents=glass ? 0.54 : 0.02
        geometry.materials=[m]
        return geometry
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
