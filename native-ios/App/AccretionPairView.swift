import AVFoundation
import SwiftUI
import UIKit

/// One bundled silent illustration shared by the two V3101 Cyg components.
/// Uses AVPlayerLayer rather than VideoPlayer, so it never exposes transport
/// controls, scrubbing, a draggable camera or an audio session request.
@MainActor
struct AccretionPairView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    @State private var poster: UIImage?
    @State private var visible = false

    private var shouldPlay: Bool {
        visible && scenePhase == .active && !reduceMotion
    }

    var body: some View {
        Color.black
            .aspectRatio(960.0 / 600.0, contentMode: .fit)
            .overlay {
                ZStack {
                    if let poster {
                        Image(uiImage: poster)
                            .resizable()
                            .scaledToFill()
                    }
                    if let player, !reduceMotion {
                        AccretionVideoSurface(player: player)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            }
        .frame(maxWidth: .infinity)
        .clipped()
        .listRowSeparator(.hidden)
        .onAppear {
            visible = true
            if poster == nil,
               let url = Bundle.main.url(forResource: "V3101Accretion", withExtension: "jpg") {
                poster = UIImage(contentsOfFile: url.path)
            }
            reconcilePlayback()
        }
        .onDisappear {
            visible = false
            player?.pause()
            looper?.disableLooping()
            player?.removeAllItems()
            looper = nil
            player = nil
        }
        .onChange(of: shouldPlay) { _, _ in reconcilePlayback() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("v3101.diagram"))
    }

    private func reconcilePlayback() {
        guard shouldPlay else {
            player?.pause()
            return
        }
        if let player {
            player.play()
            return
        }
        guard let url = Bundle.main.url(forResource: "V3101Accretion", withExtension: "mp4") else {
            // The poster remains visible if an asset is unexpectedly absent.
            return
        }
        let queue = AVQueuePlayer()
        queue.isMuted = true
        queue.preventsDisplaySleepDuringVideoPlayback = false
        let item = AVPlayerItem(url: url)
        // Retain the looper for the lifetime of the queue. It prepares the next
        // item ahead of time instead of seeking at the end notification.
        looper = AVPlayerLooper(player: queue, templateItem: item)
        player = queue
        queue.play()
    }
}

@MainActor
private struct AccretionVideoSurface: UIViewRepresentable {
    let player: AVQueuePlayer

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.video.videoGravity = .resizeAspectFill
        view.video.player = player
        return view
    }

    func updateUIView(_ view: Surface, context: Context) {
        if view.video.player !== player { view.video.player = player }
    }

    static func dismantleUIView(_ uiView: Surface, coordinator: ()) {
        uiView.video.player = nil
    }

    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var video: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
