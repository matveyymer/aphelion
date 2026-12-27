import AVFoundation
import CoreTransferable
import Combine
import ImageIO
import QuartzCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// App-local media, independent of the iOS system wallpaper. Every successful
/// import has an immutable revision, so a playing AVPlayer never reads a newly
/// replaced file. The previous selection stays intact until validation succeeds.
enum WallpaperStore {
    static let enabledKey = "interface.wallpaper.enabled"
    static let revisionKey = "interface.wallpaper.revision"
    static let brightnessKey = "interface.wallpaper.brightness"
    static let opacityKey = "interface.wallpaper.opacity"
    static let adaptiveKey = "interface.wallpaper.adaptive"
    static let mapKey = "interface.wallpaper.map"
    static let defaultOpacity = 0.55
    static let maxImageBytes = 48 * 1024 * 1024
    static let maxVideoBytes = 180 * 1024 * 1024
    static let maxVideoSeconds = 120.0
    private static let cache = NSCache<NSString, UIImage>()

    enum ImportError: Error { case invalidImage, invalidVideo, invalidFile }
    struct Installation: Sendable {
        let revision: String
        let brightness: Double
    }

    private static func root() throws -> URL {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { throw ImportError.invalidFile }
        return support.appendingPathComponent("Wallpaper", isDirectory: true)
    }
    private static func directory(_ revision: String) throws -> URL {
        guard UUID(uuidString: revision) != nil else { throw ImportError.invalidFile }
        return try root().appendingPathComponent(revision, isDirectory: true)
    }
    // Preserve the single-image format from build 410.
    private static func legacyURL() throws -> URL {
        try root().appendingPathComponent("Background.jpg")
    }
    static var hasLegacyImage: Bool {
        guard let url = try? legacyURL() else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }
    static func image(revision: String) -> UIImage? {
        guard !revision.isEmpty || hasLegacyImage else { return nil }
        if let image = cache.object(forKey: revision as NSString) { return image }
        let poster = (try? directory(revision))?.appendingPathComponent("Poster.jpg")
        let image = poster.flatMap { UIImage(contentsOfFile: $0.path) }
            ?? (try? legacyURL()).flatMap { UIImage(contentsOfFile: $0.path) }
        guard let image else { return nil }
        cache.countLimit = 2
        cache.totalCostLimit = 32 * 1024 * 1024
        cache.setObject(image, forKey: revision as NSString,
                        cost: Int(image.size.width * image.size.height * image.scale * image.scale * 4))
        return image
    }
    static func videoURL(revision: String) -> URL? {
        guard let dir = try? directory(revision) else { return nil }
        let url = dir.appendingPathComponent("Motion.mp4")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
    private static func beginInstallation() throws -> (String, URL) {
        let revision = UUID().uuidString
        let folder = try directory(revision)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var storage = try root()
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? storage.setResourceValues(values)
        return (revision, folder)
    }
    private static func savePoster(_ image: CGImage, to url: URL) throws {
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(bytes as CFMutableData,
                                                                  UTType.jpeg.identifier as CFString, 1, nil)
        else { throw ImportError.invalidImage }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ImportError.invalidImage }
        try (bytes as Data).write(to: url, options: [.atomic])
    }
    private static func luminance(_ image: CGImage) -> Double {
        let size = 16
        var rgba = [UInt8](repeating: 0, count: size * size * 4)
        let average = rgba.withUnsafeMutableBytes { buffer -> Double in
            guard let c = CGContext(data: buffer.baseAddress, width: size, height: size,
                                    bitsPerComponent: 8, bytesPerRow: size * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return 0 }
            c.setFillColor(gray: 0, alpha: 1)
            c.fill(CGRect(x: 0, y: 0, width: size, height: size))
            c.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            let pixels = buffer.bindMemory(to: UInt8.self)
            var total = 0.0
            for i in stride(from: 0, to: pixels.count, by: 4) {
                total += (0.2126 * Double(pixels[i]) + 0.7152 * Double(pixels[i+1]) + 0.0722 * Double(pixels[i+2])) / 255
            }
            return total / Double(size * size)
        }
        return min(1, max(0, average))
    }
    static func install(data: Data) throws -> Installation {
        guard !data.isEmpty, data.count <= maxImageBytes,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 2048,
                  kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { throw ImportError.invalidImage }
        let (revision, folder) = try beginInstallation()
        do {
            try savePoster(image, to: folder.appendingPathComponent("Poster.jpg"))
            try Task.checkCancellation()
            return Installation(revision: revision, brightness: luminance(image))
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }
    static func install(from url: URL) async throws -> Installation {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .contentTypeKey])
        guard values.isRegularFile == true, let count = values.fileSize, count > 0
        else { throw ImportError.invalidFile }
        let type = values.contentType ?? UTType(filenameExtension: url.pathExtension)
        if type?.conforms(to: .movie) == true || type?.conforms(to: .video) == true {
            return try await installMovie(from: url)
        }
        guard count <= maxImageBytes else { throw ImportError.invalidImage }
        return try install(data: Data(contentsOf: url, options: .mappedIfSafe))
    }
    /// Import only the video track, preserve its orientation, and transcode to a
    /// compact 720p local MP4. No whole-movie Data load, sound, or source metadata.
    static func installMovie(from url: URL) async throws -> Installation {
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let size = values.fileSize,
              size > 0, size <= maxVideoBytes else { throw ImportError.invalidVideo }
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard try await asset.load(.isPlayable), duration.isFinite,
              duration >= 0.25, duration <= maxVideoSeconds,
              let source = tracks.first else { throw ImportError.invalidVideo }
        let composition = AVMutableComposition()
        guard let track = composition.addMutableTrack(withMediaType: .video,
                                                      preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw ImportError.invalidVideo }
        let range = try await source.load(.timeRange)
        let seconds = CMTimeGetSeconds(range.duration)
        guard seconds.isFinite, seconds >= 0.25, seconds <= maxVideoSeconds else { throw ImportError.invalidVideo }
        try track.insertTimeRange(range, of: source, at: .zero)
        let transform = try await source.load(.preferredTransform)
        let naturalSize = try await source.load(.naturalSize)
        let displayRect = CGRect(origin: .zero, size: naturalSize).applying(transform).standardized
        guard displayRect.width.isFinite, displayRect.height.isFinite,
              displayRect.width > 1, displayRect.height > 1 else { throw ImportError.invalidVideo }

        // Explicit render geometry prevents portrait or rotated clips gaining
        // baked-in black side bars. Round down to even encoder dimensions,
        // preserving aspect and cropping at most a tiny edge for pixel parity.
        let downscale = min(1, 1280 / max(displayRect.width, displayRect.height))
        let width = max(2, floor(displayRect.width * downscale / 2) * 2)
        let height = max(2, floor(displayRect.height * downscale / 2) * 2)
        let scale = max(width / displayRect.width, height / displayRect.height)
        let mapped = transform
            .concatenating(CGAffineTransform(translationX: -displayRect.minX, y: -displayRect.minY))
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(translationX: (width - displayRect.width * scale) / 2,
                                            y: (height - displayRect.height * scale) / 2))
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(mapped, at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: range.duration)
        instruction.layerInstructions = [layer]
        let render = AVMutableVideoComposition()
        render.renderSize = CGSize(width: width, height: height)
        render.frameDuration = CMTime(value: 1, timescale: 30)
        render.instructions = [instruction]

        let (revision, folder) = try beginInstallation()
        let output = folder.appendingPathComponent("Motion.mp4")
        do {
            guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality),
                  exporter.supportedFileTypes.contains(.mp4) else { throw ImportError.invalidVideo }
            exporter.videoComposition = render
            exporter.metadata = []
            try await exporter.export(to: output, as: .mp4)
            try Task.checkCancellation()
            let exported = AVURLAsset(url: output)
            let exportedDuration = try await exported.load(.duration).seconds
            let outputSize = try output.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            let outputVideoTracks = try await exported.loadTracks(withMediaType: .video)
            let outputAudioTracks = try await exported.loadTracks(withMediaType: .audio)
            guard try await exported.load(.isPlayable), exportedDuration.isFinite,
                  exportedDuration >= 0.25, exportedDuration <= maxVideoSeconds + 0.1,
                  outputSize > 0, outputSize <= maxVideoBytes,
                  !outputVideoTracks.isEmpty, outputAudioTracks.isEmpty else { throw ImportError.invalidVideo }
            let generator = AVAssetImageGenerator(asset: exported)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 1280, height: 1280)
            generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 30)
            generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 30)
            let poster = try await generator.image(at: .zero).image
            try savePoster(poster, to: folder.appendingPathComponent("Poster.jpg"))
            // A stable, representative luminance rather than a changing theme
            // every frame prevents UI flicker during playback.
            var samples = [luminance(poster)]
            for fraction in [0.25, 0.5, 0.75] {
                if let sample = try? await generator.image(at: CMTime(seconds: exportedDuration * fraction, preferredTimescale: 600)) {
                    samples.append(luminance(sample.image))
                }
            }
            try Task.checkCancellation()
            return Installation(revision: revision, brightness: samples.reduce(0, +) / Double(samples.count))
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }
    /// Retire the old selection only after activating the new revision, or when
    /// the user explicitly removes their wallpaper.
    static func remove(revision: String) throws {
        if let folder = try? directory(revision), FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.removeItem(at: folder)
        }
        let legacy = try legacyURL()
        if FileManager.default.fileExists(atPath: legacy.path) {
            try FileManager.default.removeItem(at: legacy)
        }
        cache.removeAllObjects()
    }
}

/// PhotosPicker provides movie file promises; retain for the duration of import
/// without loading a potentially large video into a Data buffer.
struct WallpaperMovieTransfer: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie, shouldAttemptToOpenInPlace: false) { received in
            let values = try received.file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            guard values.isRegularFile == true, let size = values.fileSize,
                  size > 0, size <= WallpaperStore.maxVideoBytes else { throw WallpaperStore.ImportError.invalidVideo }
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("WallpaperImport-" + UUID().uuidString)
                .appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: url)
            return Self(url: url)
        }
    }
}

/// The queue and looper belong to the whole app scene, not a particular
/// NavigationStack destination. Moving between pages never clears the queue,
/// changes its time, or suspends it while the app is active.
@MainActor
final class WallpaperPlayback: ObservableObject {
    private final class WeakSurface {
        weak var value: WallpaperSurfaceView?
        init(_ value: WallpaperSurfaceView) { self.value = value }
    }
    private var stack: [WeakSurface] = []
    private var policy = WallpaperPlaybackPolicy()
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    // AVFoundation may display video on only the newest of multiple layers
    // using a player. Move this one layer instead of recreating decoders or
    // depending on which of several attached player layers renders.
    private let video = AVPlayerLayer()

    func configure(url: URL?, shouldPlay: Bool) {
        switch policy.reconcile(url: url, shouldPlay: shouldPlay) {
        case let .replace(url, play):
            video.player = nil
            player?.pause()
            looper?.disableLooping()
            player?.removeAllItems()
            looper = nil
            player = nil
            if let url {
                let queue = AVQueuePlayer()
                queue.isMuted = true
                queue.preventsDisplaySleepDuringVideoPlayback = false
                looper = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: url))
                player = queue
                video.videoGravity = .resizeAspectFill
                video.player = queue
                if play { queue.play() }
            }
        case .resume:
            player?.play()
        case .pause:
            player?.pause()
        case .unchanged:
            break
        }
        presentCurrentSurface()
    }

    fileprivate func register(_ surface: WallpaperSurfaceView) {
        stack.removeAll { $0.value == nil }
        // SwiftUI may update an already-visible background on each tick.
        // Do not make that background outrank the newly pushed screen.
        if !stack.contains(where: { $0.value === surface }) { stack.append(WeakSurface(surface)) }
        presentCurrentSurface()
    }
    fileprivate func unregister(_ surface: WallpaperSurfaceView) {
        stack.removeAll { $0.value == nil || $0.value === surface }
        presentCurrentSurface()
    }
    fileprivate func layout(_ surface: WallpaperSurfaceView) {
        guard video.superlayer === surface.layer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        video.frame = surface.bounds
        CATransaction.commit()
    }
    private func presentCurrentSurface() {
        stack.removeAll { $0.value == nil }
        let target = policy.running ? stack.reversed().compactMap(\.value).first(where: { $0.url == policy.url }) : nil
        if let target, video.superlayer === target.layer {
            layout(target)
            return
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        video.removeFromSuperlayer()
        if let target {
            video.frame = target.bounds
            target.layer.insertSublayer(video, at: 0)
        }
        CATransaction.commit()
    }
}

/// Install once around RootView, outside its TabView and sheets. The media
/// clock does not depend on whether one wallpaper surface is being replaced
/// by another, including navigation transitions which briefly have no host.
@MainActor
struct WallpaperPlaybackHost: ViewModifier {
    @StateObject private var playback = WallpaperPlayback()
    @AppStorage(WallpaperStore.enabledKey) private var enabled = false
    @AppStorage(WallpaperStore.revisionKey) private var revision = ""
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDimFlashingLights) private var dimFlashes

    private struct Configuration: Equatable {
        let url: URL?
        let play: Bool
    }
    private var configuration: Configuration {
        Configuration(url: enabled ? WallpaperStore.videoURL(revision: revision) : nil,
                      play: scenePhase == .active && !reduceMotion && !dimFlashes)
    }
    func body(content: Content) -> some View {
        content
            .environmentObject(playback)
            .onChange(of: configuration, initial: true) { _, next in
                playback.configure(url: next.url, shouldPlay: next.play)
            }
    }
}

@MainActor
private final class WallpaperSurfaceView: UIView {
    private weak var playback: WallpaperPlayback?
    fileprivate var url: URL?
    private var visible = false
    private var registered = false

    func configure(playback: WallpaperPlayback, url: URL, visible: Bool) {
        if self.playback !== playback || self.url != url {
            disconnect()
            self.playback = playback
            self.url = url
        }
        self.visible = visible
        reconcile()
    }
    func disconnect() {
        if registered { playback?.unregister(self) }
        registered = false
        visible = false
        playback = nil
        url = nil
    }
    private func reconcile() {
        let next = visible && window != nil && playback != nil
        guard next != registered else { return }
        registered = next
        if next { playback?.register(self) }
        else { playback?.unregister(self) }
    }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        reconcile()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        playback?.layout(self)
    }
}

@MainActor
private struct WallpaperMovieSurface: UIViewRepresentable {
    let playback: WallpaperPlayback
    let url: URL
    let visible: Bool
    func makeUIView(context: Context) -> WallpaperSurfaceView {
        let view = WallpaperSurfaceView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.layer.masksToBounds = true
        view.configure(playback: playback, url: url, visible: visible)
        return view
    }
    func updateUIView(_ view: WallpaperSurfaceView, context: Context) {
        view.configure(playback: playback, url: url, visible: visible)
    }
    static func dismantleUIView(_ view: WallpaperSurfaceView, coordinator: ()) {
        view.disconnect()
    }
}

@MainActor
private struct WallpaperLoop: View {
    let url: URL
    @EnvironmentObject private var playback: WallpaperPlayback
    @State private var visible = false
    var body: some View {
        WallpaperMovieSurface(playback: playback, url: url, visible: visible)
            .onAppear { visible = true }
            .onDisappear { visible = false }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Stationary, full-bleed wallpaper behind scrolling content. The image is
/// not washed out by the interface opacity slider; only the grouped panels
/// become transparent. The astronomy map keeps its separate contrast scrim.
@MainActor
struct AppWallpaper: View {
    var forMap = false
    @AppStorage(WallpaperStore.enabledKey) private var enabled = false
    @AppStorage(WallpaperStore.revisionKey) private var revision = ""
    @AppStorage(WallpaperStore.opacityKey) private var opacity = WallpaperStore.defaultOpacity
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        GeometryReader { proxy in
            if enabled, let image = WallpaperStore.image(revision: revision) {
                ZStack {
                    Image(uiImage: image)
                        .resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    if let url = WallpaperStore.videoURL(revision: revision) {
                        WallpaperLoop(url: url)
                            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    }
                    let transparency = opacity.isFinite ? min(1,max(0,opacity)) : WallpaperStore.defaultOpacity
                    if forMap {
                        Color.black.opacity(max(0.60,1-transparency))
                    } else {
                        let edge = colorScheme == .dark ? Color.black : Color.white
                        LinearGradient(stops: [
                            .init(color: edge.opacity(0.24), location: 0),
                            .init(color: .clear, location: 0.14),
                            .init(color: .clear, location: 0.86),
                            .init(color: edge.opacity(0.24), location: 1)
                        ], startPoint: .top, endPoint: .bottom)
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
            .toolbarBackground(enabled && !revision.isEmpty ? .hidden : .automatic, for: .tabBar)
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
            content.listRowBackground(Color(uiColor:.secondarySystemGroupedBackground).opacity(1-0.65*value))
        } else {
            content
        }
    }
}

extension View {
    func aphelionWallpaperRows() -> some View { modifier(WallpaperRows()) }
}
