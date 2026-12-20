import Foundation
import Metal
import MetalKit
import ImageIO
import CoreGraphics

/// Loads the single, offline Solar System atlas. No map means procedural rendering.
enum TextureStore {
    // Native dimensions in texture-manifest.json; do not request a higher tier
    // than exists. The companion textures are at most 2048 px wide.
    static let pairedAtlasWidths = ["pluto":4096,"charon":3072,"triton":3072]
    private static let decoder=DispatchQueue(label:"app.aphelion.atlas",qos:.userInitiated)

    struct Pair {
        let albedo:MTLTexture
        let relief:MTLTexture
        var estimatedBytes:Int {
            func bytes(_ t:MTLTexture)->Int {t.width*t.height*4*4/3}
            return bytes(albedo)+bytes(relief)
        }
    }

    /// The source textures include deliberately unmapped regions. The albedo
    /// alone is never render-ready: those regions need the companion coverage.
    /// Decode serially off the UI thread; publish both together on the main queue.
    static func loadPair(id:String,device:MTLDevice,width:Int,completion:@escaping (Pair?)->Void) {
        decoder.async {
            let pair:Pair? = autoreleasepool {
                guard let albedoURL=url(id:id),let reliefURL=url(id:id+"relief"),
                      let a=make(device:device,url:albedoURL,maxSize:width),
                      let r=make(device:device,url:reliefURL,maxSize:SurfaceTextureLOD.pairedReliefWidth(albedoWidth:width))
                else{return nil}
                return Pair(albedo:a,relief:r)
            }
            DispatchQueue.main.async {completion(pair)}
        }
    }

    /// Serialize large JPEG decodes to limit temporary memory during fast
    /// camera flights. Only the renderer that requested a texture can install it.
    static func load(device:MTLDevice,url:URL,width:Int,completion:@escaping (MTLTexture?)->Void) {
        decoder.async {
            let texture=autoreleasepool { make(device:device,url:url,maxSize:width) }
            DispatchQueue.main.async {completion(texture)}
        }
    }

    static func url(id: String) -> URL? {
        Bundle.main.url(forResource:id,withExtension:"jpg",subdirectory:"Textures")
    }

    /// Decodes into a known sRGB RGBA8 layout first, so gray, CMYK or wide-gamut JPEGs
    /// can never be sampled with swapped or missing channels.
    static func make(device: MTLDevice,url: URL,maxSize: Int) -> MTLTexture? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceThumbnailMaxPixelSize:maxSize
              ] as CFDictionary) else { return nil }
        let w = thumb.width,h = thumb.height
        guard w > 0,h > 0,let space = CGColorSpace(name:CGColorSpace.sRGB),
              let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:space,
                                  bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(thumb,in:CGRect(x:0,y:0,width:w,height:h))
        guard let image = ctx.makeImage() else { return nil }
        return try? MTKTextureLoader(device:device).newTexture(cgImage:image,options:[.SRGB:false,.generateMipmaps:true])
    }
}

/// Catalog colours are either "#rrggbb" or "rgb(r,g,b)".
enum BodyColor {
    static func rgb(_ text: String?) -> SIMD3<Float>? {
        guard let text = text?.trimmingCharacters(in:.whitespaces) else { return nil }
        if text.hasPrefix("#"),let v = UInt32(text.dropFirst(),radix:16) {
            return SIMD3(Float((v>>16)&255)/255,Float((v>>8)&255)/255,Float(v&255)/255)
        }
        if text.lowercased().hasPrefix("rgb(") {
            let parts = text.dropFirst(4).dropLast().split(separator:",").compactMap { Float($0.trimmingCharacters(in:.whitespaces)) }
            if parts.count >= 3 { return SIMD3(parts[0]/255,parts[1]/255,parts[2]/255) }
        }
        return nil
    }
}
