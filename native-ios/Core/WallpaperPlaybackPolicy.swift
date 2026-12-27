import Foundation

/// The media lifecycle is independent of any individual page. A new render
/// surface has no effect on this state; only a different source or the app's
/// foreground/accessibility conditions are allowed to change playback.
struct WallpaperPlaybackPolicy {
    enum Action: Equatable {
        case unchanged, pause, resume
        case replace(URL?, play: Bool)
    }
    private(set) var url: URL?
    private(set) var running = false

    mutating func reconcile(url nextURL: URL?, shouldPlay: Bool) -> Action {
        let nextRunning = nextURL != nil && shouldPlay
        defer {
            url = nextURL
            running = nextRunning
        }
        if url != nextURL { return .replace(nextURL, play: nextRunning) }
        if running != nextRunning { return nextRunning ? .resume : .pause }
        return .unchanged
    }
}
