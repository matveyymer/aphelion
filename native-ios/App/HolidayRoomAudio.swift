import Foundation
import SwiftUI
import AVFoundation
import os

/// Original, non-musical room ambience. The explicit speaker switch controls
/// sound, including when the iPhone's ringer is silent. It mixes with other
/// audio (e.g. Apple Music), never requests the microphone, and never ducks.
@MainActor final class HolidayRoomAudio: ObservableObject {
    private let session = AVAudioSession.sharedInstance()
    private let logger = Logger(subsystem: "app.aphelion.sim.native", category: "HolidayAudio")
    private var player: AVAudioPlayer?
    private var effect: AVAudioPlayer?
    private var desiredRoom: HolidayRoom?
    private var currentRoom: HolidayRoom?
    private var loadingRoom: HolidayRoom?
    private var generation: Task<Data, Never>?
    private var completion: Task<Void, Never>?
    private var request = 0
    private var interrupted = false
    private var waitingForRoute = false
    private var sessionPrepared = false
    private var canDeactivateSession = false
    private var ownsMixingCategory = false
    private var observers: [NSObjectProtocol] = []
    private var loops: [HolidayRoom: Data] = [:]
    private var loopOrder: [HolidayRoom] = []

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { [weak self] note in
            // Copy primitive values before hopping actors.
            guard let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt else { return }
            let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor [weak self] in self?.handleInterruption(type, options: options) }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { [weak self] note in
            guard let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt else { return }
            Task { @MainActor [weak self] in self?.handleRouteChange(reason) }
        })
        observers.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.handleMediaServicesReset() }
        })
    }

    deinit {
        generation?.cancel()
        completion?.cancel()
        for token in observers { NotificationCenter.default.removeObserver(token) }
    }

    func play(room: HolidayRoom) {
        desiredRoom = room
        // Avoid restarting PCM generation, changing the category, or resetting
        // playback on ordinary SwiftUI updates.
        guard !interrupted, !waitingForRoute else { return }
        startDesiredLoop()
    }

    /// Called when the user turns off the speaker switch or leaves the tab.
    func stop() {
        desiredRoom = nil
        cancelLoad()
        effect?.stop(); effect = nil
        player?.stop(); player = nil; currentRoom = nil; waitingForRoute = false
        if sessionPrepared, canDeactivateSession,
           session.category == .playback, session.categoryOptions.contains(.mixWithOthers) {
            // The native music controller uses a non-mixing category. Do not
            // deactivate someone else's session if it was reconfigured.
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
        sessionPrepared = false
        canDeactivateSession = false
    }

    /// Existing optional tap accent. Never synthesize synchronously on a tap.
    func accent(fire: Bool) {
        guard player?.isPlaying == true,
              let data = loops[fire ? .fireplace : .modern] else { return }
        effect?.stop()
        effect = try? AVAudioPlayer(data: data)
        effect?.volume = 0.30
        effect?.play()
        effect?.setVolume(0, fadeDuration: 1.5)
    }

    private func startDesiredLoop() {
        guard let room = desiredRoom, !interrupted, !waitingForRoute else { return }
        if currentRoom == room, let existing = player {
            if !existing.isPlaying {
                do {
                    try ensureSession()
                    if !existing.play() { logger.error("Could not resume room ambience") }
                } catch { logger.error("Room audio resume failed: \(error.localizedDescription, privacy: .public)") }
            }
            return
        }
        guard loadingRoom != room else { return }
        cancelLoad()
        if let data = loops[room] {
            install(data, for: room)
            return
        }
        // Keep the previous quiet ambience playing while a new room's audio
        // is prepared. PCM synthesis and encoding are deliberately off-main.
        loadingRoom = room
        let token = request
        let worker = Task.detached(priority: .utility) { Self.makeLoop(room) }
        generation = worker
        completion = Task { [weak self] in
            let data = await worker.value
            guard let self, self.request == token else { return }
            self.generation = nil; self.completion = nil; self.loadingRoom = nil
            guard !data.isEmpty else { return }
            self.cache(data, for: room)
            guard self.desiredRoom == room, !self.interrupted, !self.waitingForRoute else { return }
            self.install(data, for: room)
        }
    }

    private func cancelLoad() {
        request &+= 1
        generation?.cancel(); generation = nil
        completion?.cancel(); completion = nil
        loadingRoom = nil
    }

    private func cache(_ data: Data, for room: HolidayRoom) {
        loops[room] = data
        loopOrder.removeAll { $0 == room }; loopOrder.append(room)
        // Eight 12-second loops would be ~4.6 MiB; cap at four recent rooms.
        if loopOrder.count > 4 { loops.removeValue(forKey: loopOrder.removeFirst()) }
    }

    private func ensureSession() throws {
        let mixes = session.category == .playback && session.categoryOptions.contains(.mixWithOthers)
        if !mixes {
            // If the app's own music player already owns playback, do not
            // deactivate its global session on leaving the holiday tab.
            if !sessionPrepared { canDeactivateSession = session.category != .playback }
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            ownsMixingCategory = canDeactivateSession
        } else if !sessionPrepared {
            canDeactivateSession = ownsMixingCategory
        }
        if !sessionPrepared || !mixes {
            try session.setActive(true)
            sessionPrepared = true
        }
    }

    private func install(_ data: Data, for room: HolidayRoom) {
        guard desiredRoom == room, !interrupted, !waitingForRoute else { return }
        do {
            // Create the next player before stopping the existing one, so a
            // load failure cannot silence an already playing room.
            let next = try AVAudioPlayer(data: data)
            next.numberOfLoops = -1
            next.volume = 0
            next.prepareToPlay()
            try ensureSession()
            guard next.play() else { logger.error("Could not start room ambience"); return }
            let previous = player
            player = next; currentRoom = room
            next.setVolume(room == .library ? 0.52 : 0.55, fadeDuration: 0.42)
            previous?.stop()
        } catch {
            logger.error("Room audio failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func handleInterruption(_ rawType: UInt, options: UInt) {
        guard let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
        switch type {
        case .began:
            interrupted = true; sessionPrepared = false
            player?.pause(); effect?.stop(); effect = nil
        case .ended:
            interrupted = false
            let resume = AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume)
            if resume { startDesiredLoop() }
        @unknown default: break
        }
    }

    private func handleRouteChange(_ rawReason: UInt) {
        guard let reason = AVAudioSession.RouteChangeReason(rawValue: rawReason) else { return }
        switch reason {
        case .oldDeviceUnavailable:
            // Never spill ambient sound onto the phone speaker when headphones
            // are unplugged. A reconnect or leaving/reopening the tab resumes.
            guard desiredRoom != nil else { return }
            waitingForRoute = true
            player?.pause(); effect?.stop(); effect = nil
        case .newDeviceAvailable:
            waitingForRoute = false
            startDesiredLoop()
        default: break
        }
    }

    private func handleMediaServicesReset() {
        player = nil; currentRoom = nil; effect = nil
        sessionPrepared = false; canDeactivateSession = false; ownsMixingCategory = false
        startDesiredLoop()
    }

    /// Generate audible, room-specific PCM: band-limited winter wind, room
    /// tone and organic fireplace crackle. No musical material. Normalize RMS
    /// with soft clipping and crossfade the loop seam (no periodic silence).
    nonisolated private static func makeLoop(_ room: HolidayRoom) -> Data {
        let rate = 24_000, count = 24_000 * 12, overlap = 4_800, preroll = 12_000
        let roomSeed = HolidayRoom.allCases.firstIndex(of: room) ?? 0
        var seed: UInt32 = 0xA27B801D &+ UInt32(roomSeed) &* 7919
        @inline(__always) func noise() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed >> 8) / 8388608 - 1
        }
        var samples = [Double](); samples.reserveCapacity(count + overlap)
        var low = 0.0, middle = 0.0, slow = 0.0, high = 0.0
        var crackle = 0.0, tick = 0.0, tickFilter = 0.0
        var nextCrackle = 0
        let target: Double
        switch room {
        case .fireplace, .classic, .studio: target = 0.15
        case .modern, .loft, .observatory: target = 0.12
        case .scandinavian, .pastel: target = 0.10
        case .library: target = 0.09
        }
        for i in 0..<(count + overlap + preroll) {
            if i % 4096 == 0, Task.isCancelled { return Data() }
            let n = noise()
            low += (n - low) * 0.038
            middle += (n - middle) * 0.18
            slow += (n - slow) * 0.0038
            high += (n - high) * 0.44
            let t = Double(i - preroll) / Double(rate)
            let swell = 0.76 + 0.16 * sin(t * 0.72) + 0.08 * sin(t * 1.63 + 0.4)
            // More mid frequencies than the old almost inaudible rumble. The
            // 600–2500 Hz band survives a small phone speaker's rolloff.
            let air = (middle - low) * 0.62 + (high - middle) * 0.12 + low * 0.28
            let hush = (middle - slow) * 0.25 + low * 0.22 + (high - middle) * 0.04
            let sample: Double
            switch room {
            case .fireplace, .classic, .studio:
                if nextCrackle <= 0 {
                    let random = (noise() + 1) * 0.5
                    crackle = 0.38 + random * 0.60
                    tick = 0.2 + random * 0.48
                    nextCrackle = Int(700 + (noise() + 1) * 2_300)
                }
                nextCrackle -= 1
                crackle *= 0.981
                tick *= 0.83
                tickFilter += (n - tickFilter) * 0.55
                sample = air * 0.42 + low * 0.35 + n * crackle * 0.34 + (n - tickFilter) * tick * 0.52
            case .modern, .loft:
                sample = air * swell + slow * 0.16 + hush * 0.12
            case .observatory:
                sample = air * (0.5 + 0.4 * swell) + low * 0.22 + slow * 0.13
            case .library:
                sample = hush * 0.88 + low * 0.09
            case .scandinavian, .pastel:
                sample = hush * 0.60 + air * swell * 0.38
            }
            if i >= preroll { samples.append(tanh(sample * 2.0)) }
        }
        // Tail-to-head raised-cosine crossfade. The boundary starts from the
        // natural continuation of the final sample, instead of fading to zero.
        for i in 0..<overlap {
            let alpha = 0.5 - 0.5 * cos(.pi * Double(i) / Double(overlap - 1))
            samples[i] = samples[count + i] * (1 - alpha) + samples[i] * alpha
        }
        let rms = sqrt(samples.prefix(count).reduce(0.0) { $0 + $1 * $1 } / Double(count))
        let gain = target / max(rms, 0.0001)
        // Blend clipping is bounded and click-free; nominal RMS is audible
        // without matching or drowning full-scale music.
        var data = Data(); data.reserveCapacity(44 + count * 2)
        func tag(_ value: String) { data.append(contentsOf: value.utf8) }
        func u16(_ value: UInt16) { var little = value.littleEndian; withUnsafeBytes(of: &little) { data.append(contentsOf: $0) } }
        func u32(_ value: UInt32) { var little = value.littleEndian; withUnsafeBytes(of: &little) { data.append(contentsOf: $0) } }
        tag("RIFF"); u32(UInt32(36 + count * 2)); tag("WAVEfmt "); u32(16)
        u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
        tag("data"); u32(UInt32(count * 2))
        for sample in samples.prefix(count) {
            let value = Int16(max(-32760, min(32760, tanh(sample * gain) * 32760)))
            u16(UInt16(bitPattern: value))
        }
        return data
    }
}
