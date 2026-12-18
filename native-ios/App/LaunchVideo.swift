import AVFoundation
import Combine
import CryptoKit
import SwiftUI
import UIKit

/// Local-only optional launch video. Imports are never added to the app bundle
/// or sent to a service. Preferences contain no paths to external files.
enum LaunchVideoStore {
    static let styleKey = "intro.style"
    static let creditKey = "intro.importedEyeClip"
    static let particles = "particles"
    static let video = "video"
    static let maximumDuration = 15.0
    private static let maximumBytes = 32 * 1024 * 1024
    private static let eyeClipDigest = "2f338f02d1798606896295b6cefa585d4f5b4469406a281e1d45a494c18b3ed9"

    enum ImportError: Error { case invalidFile, invalidMovie }

    private static func location() throws -> URL {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { throw ImportError.invalidFile }
        return support.appendingPathComponent("LaunchMedia", isDirectory: true)
            .appendingPathComponent("Opening.mp4", isDirectory: false)
    }

    static var installedURL: URL? {
        guard let url = try? location(), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    static func install(from source: URL) async throws -> Bool {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let values = try source.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let count = values.fileSize, count > 0, count <= maximumBytes
        else { throw ImportError.invalidFile }

        let manager = FileManager.default
        let destination = try location()
        let directory = destination.deletingLastPathComponent()
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let staging = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
        defer { try? manager.removeItem(at: staging) }
        try manager.copyItem(at: source, to: staging)
        let asset = AVURLAsset(url: staging)
        let duration = try await asset.load(.duration).seconds
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard try await asset.load(.isPlayable), duration.isFinite,
              duration >= 0.25, duration <= maximumDuration, !tracks.isEmpty
        else { throw ImportError.invalidMovie }
        let bytes = try Data(contentsOf: staging)
        guard bytes.count <= maximumBytes else { throw ImportError.invalidFile }
        let fingerprint = SHA256.hash(data: bytes).map { String(format: "%02x", Int($0)) }.joined()
        try Task.checkCancellation()
        // Replace only after successful validation, keeping the previous clip
        // if the provider, validation or the atomic write fails.
        try bytes.write(to: destination, options: .atomic)
        return fingerprint == eyeClipDigest
    }

    static func remove() throws {
        if let url = installedURL { try FileManager.default.removeItem(at: url) }
    }
}

@MainActor
struct LaunchVideoIntro: View {
    let url: URL
    let onFinish: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var player: AVPlayer?
    @State private var finished = false

    var body: some View {
        Button(action: finish) {
            ZStack {
                Color.black
                if let player {
                    LaunchPlayerSurface(player: player)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Пропустить")
        .ignoresSafeArea()
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
            if let item = note.object as? AVPlayerItem, let current = player?.currentItem, item === current {
                finish()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)) { note in
            if let item = note.object as? AVPlayerItem, let current = player?.currentItem, item === current {
                finish()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && !finished { player?.play() } else { player?.pause() }
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
        .task {
            let asset = AVURLAsset(url: url)
            let duration = (try? await asset.load(.duration))?.seconds ?? 0
            guard !Task.isCancelled, !finished else { return }
            guard duration.isFinite, duration >= 0.25, duration <= LaunchVideoStore.maximumDuration else {
                finish()
                return
            }
            let newPlayer = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            newPlayer.isMuted = true
            newPlayer.actionAtItemEnd = .pause
            player = newPlayer
            if scenePhase == .active { newPlayer.play() }
        }
        .task {
            // Separate from asset loading: an unreadable file must not block launch.
            do {
                try await Task.sleep(for: .seconds(2))
                guard let player, player.currentItem?.status == .readyToPlay else {
                    finish()
                    return
                }
                try await Task.sleep(for: .seconds(LaunchVideoStore.maximumDuration))
            } catch { return }
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        player?.pause()
        onFinish()
    }
}

@MainActor
private struct LaunchPlayerSurface: UIViewRepresentable {
    var player: AVPlayer
    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.backgroundColor = .black
        view.video.videoGravity = .resizeAspect
        view.video.player = player
        return view
    }
    func updateUIView(_ view: Surface, context: Context) { view.video.player = player }

    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var video: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
