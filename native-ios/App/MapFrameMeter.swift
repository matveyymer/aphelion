import Foundation
import SwiftUI

/// Optional, local-only display measurement. Metal calls on its presentation
/// thread; the HUD is updated on the main queue at most once per second.
final class MapFrameMeter: ObservableObject, @unchecked Sendable {
    static let settingKey = "diagnostics.mapPresentationFPS"
    @Published private(set) var reading: MapPresentationCadence.Reading?
    private let lock = NSLock()
    private var session: UInt64 = 0
    private var cadence = MapPresentationCadence()
    private var lastPublishedAt = 0.0 // main queue only

    func restart() -> UInt64 {
        lock.lock()
        session &+= 1
        let token = session
        cadence = MapPresentationCadence()
        lock.unlock()
        // Avoid publishing from inside updateUIView/dismantleUIView.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isCurrent(token) else { return }
            self.reading = nil
            self.lastPublishedAt = 0
        }
        return token
    }

    private func isCurrent(_ token: UInt64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return session == token
    }

    func didPresent(at timestamp: Double, token: UInt64) {
        lock.lock()
        let next = session == token ? cadence.record(timestamp) : nil
        lock.unlock()
        guard let next else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isCurrent(token), timestamp > self.lastPublishedAt else { return }
            self.lastPublishedAt = timestamp
            self.reading = next
        }
    }
}

struct MapFrameReadout: View {
    @ObservedObject var meter: MapFrameMeter

    var body: some View {
        Group {
            if let reading = meter.reading {
                let fps = Int(min(999, reading.framesPerSecond).rounded())
                let gap = Int(min(99_999, reading.worstGapSeconds * 1000).rounded())
                Text("\(fps) FPS · макс. пауза \(gap) мс")
            } else {
                Text("diagnostics.fps.waiting")
            }
        }
        .font(.caption2.monospacedDigit())
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.thinMaterial, in: Capsule())
        .allowsHitTesting(false)
    }
}
