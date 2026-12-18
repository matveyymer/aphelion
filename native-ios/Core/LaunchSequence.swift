import Foundation

/// Timing for the launch intro: white points rise from the bottom, gather into the word
/// "Aphelion", hold with a light sweep, then dissolve upward. Absolute elapsed time means it
/// skips missed frames rather than slowing startup on a busy device. Tapping skips it.
enum LaunchSequence {
    static let duration = 4.5
    static let holdStart = 2.7
    static let dissolveStart = 3.4
    static let gatherSpan = 1.75
    static let maximumDelay = 0.85
    static let reducedDuration = 0.35
    static let framesPerSecond = 60.0

    /// 0 → 1 as one point travels from below the screen to its place in the word.
    static func gather(_ elapsed: Double, delay: Double) -> Double {
        smootherstep((elapsed - delay) / gatherSpan)
    }
    /// 0 → 1 while the finished word lifts away and fades.
    static func dissolve(_ elapsed: Double) -> Double {
        sine((elapsed - dissolveStart) / (duration - dissolveStart))
    }
    /// 0 → 1 across the word: a soft highlight that sweeps left to right.
    static func sweep(_ elapsed: Double) -> Double {
        let x = max(0, min(1, (elapsed - 2.15) / 1.35))
        return x * x * (3 - 2 * x)
    }

    private static func smootherstep(_ k: Double) -> Double {
        let x = max(0, min(1, k))
        return x * x * x * (x * (x * 6 - 15) + 10)
    }
    private static func sine(_ k: Double) -> Double {
        let x = max(0, min(1, k))
        return 0.5 - 0.5 * cos(Double.pi * x)
    }
}
