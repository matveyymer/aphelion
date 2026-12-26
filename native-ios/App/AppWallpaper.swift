import SwiftUI
import UIKit
import ImageIO
import UniformTypeIdentifiers

/// One private, downsampled image. Never writes into the photo library.
enum WallpaperStore {
    static let enabledKey = "interface.wallpaper.enabled"
    static let revisionKey = "interface.wallpaper.revision"
    static let brightnessKey = "interface.wallpaper.brightness"
    static let opacityKey = "interface.wallpaper.opacity"
    static let adaptiveKey = "interface.wallpaper.adaptive"
    static let mapKey = "interface.wallpaper.map"
    static let defaultOpacity = 0.55
    private static let cache = NSCache<NSString, UIImage>()

    enum ImportError: Error { case invalidImage }
    private static func location() throws -> URL {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { throw ImportError.invalidImage }
        return support.appendingPathComponent("Wallpaper", isDirectory: true).appendingPathComponent("Background.jpg")
    }

    static func image(revision: String) -> UIImage? {
        guard !revision.isEmpty else { return nil }
        if let image = cache.object(forKey: revision as NSString) { return image }
        guard let url = try? location(), let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.countLimit=1
        cache.setObject(image, forKey: revision as NSString)
        return image
    }

    static func install(data: Data) throws -> Double {
        guard !data.isEmpty, data.count <= 48 * 1024 * 1024,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 2048,
                  kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { throw ImportError.invalidImage }
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(bytes as CFMutableData,
                                                                  UTType.jpeg.identifier as CFString, 1, nil)
        else { throw ImportError.invalidImage }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ImportError.invalidImage }
        let url = try location()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (bytes as Data).write(to: url, options: [.atomic])
        cache.removeAllObjects()
        // Use a tiny thumbnail to classify the whole image, not a single pixel.
        let size = 16
        var rgba = [UInt8](repeating: 0, count: size * size * 4)
        let luminance = rgba.withUnsafeMutableBytes { buffer -> Double in
            guard let c = CGContext(data: buffer.baseAddress, width: size, height: size,
                                    bitsPerComponent: 8, bytesPerRow: size * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return 0 }
            c.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            let pixels = buffer.bindMemory(to: UInt8.self)
            var total = 0.0
            for i in stride(from: 0, to: pixels.count, by: 4) {
                total += (0.2126 * Double(pixels[i]) + 0.7152 * Double(pixels[i+1]) + 0.0722 * Double(pixels[i+2])) / 255
            }
            return total / Double(size * size)
        }
        return min(1, max(0, luminance))
    }

    static func install(from url: URL) throws -> Double {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let count = values.fileSize, count <= 48 * 1024 * 1024
        else { throw ImportError.invalidImage }
        return try install(data: Data(contentsOf: url, options: .mappedIfSafe))
    }

    static func remove() throws {
        let url = try location()
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
        cache.removeAllObjects()
    }
}

/// Keep astronomical screens readable even with an extremely bright image.
/// The map has its own dark contrast scrim; interface screens adapt to their theme.
struct AppWallpaper: View {
    var forMap = false
    @AppStorage(WallpaperStore.enabledKey) private var enabled = false
    @AppStorage(WallpaperStore.revisionKey) private var revision = ""
    @AppStorage(WallpaperStore.opacityKey) private var opacity = WallpaperStore.defaultOpacity
    var body: some View {
        GeometryReader { proxy in
            if enabled, let image = WallpaperStore.image(revision: revision) {
                ZStack {
                    Image(uiImage: image)
                        .resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                        .accessibilityHidden(true)
                    let transparency = opacity.isFinite ? min(1,max(0,opacity)) : WallpaperStore.defaultOpacity
                    if forMap {
                        Color.black.opacity(max(0.60,1-transparency))
                    } else {
                        Color(uiColor: .systemGroupedBackground).opacity(1-transparency)
                    }
                }
            } else {
                (forMap ? Color.black : Color(uiColor: .systemGroupedBackground))
            }
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct WallpaperListBackground: ViewModifier {
    @AppStorage(WallpaperStore.enabledKey) private var enabled = false
    @AppStorage(WallpaperStore.revisionKey) private var revision = ""
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(enabled && !revision.isEmpty ? .hidden : .automatic)
            .background { if enabled && !revision.isEmpty { AppWallpaper() } }
    }
}

extension View {
    func aphelionWallpaper() -> some View { modifier(WallpaperListBackground()) }
}

struct WallpaperRows: ViewModifier {
    @AppStorage(WallpaperStore.enabledKey) private var enabled = false
    @AppStorage(WallpaperStore.revisionKey) private var revision = ""
    @AppStorage(WallpaperStore.opacityKey) private var opacity = WallpaperStore.defaultOpacity
    func body(content: Content) -> some View {
        if enabled && !revision.isEmpty {
            let value = opacity.isFinite ? min(1,max(0,opacity)) : WallpaperStore.defaultOpacity
            content.listRowBackground(Color(uiColor:.secondarySystemGroupedBackground).opacity(1-0.52*value))
        } else {
            content
        }
    }
}

extension View {
    func aphelionWallpaperRows() -> some View { modifier(WallpaperRows()) }
}
