import Foundation

/// Presentation times (not render submissions or display-link ticks) in seconds.
struct MapPresentationCadence {
    struct Reading: Equatable, Sendable {
        let framesPerSecond: Double
        let worstGapSeconds: Double
    }
    private var start: Double?
    private var previous: Double?
    private var intervals = 0
    private var worstGap: Double = 0

    /// A dropped drawable has a zero presentation time. Its cost is reflected in
    /// the gap to the next visible frame, never counted as a displayed frame.
    mutating func record(_ timestamp: Double) -> Reading? {
        guard timestamp.isFinite, timestamp > 0 else { return nil }
        guard let start, let previous else {
            self.start = timestamp
            self.previous = timestamp
            return nil
        }
        guard timestamp > previous else { return nil }
        worstGap = max(worstGap, timestamp - previous)
        self.previous = timestamp
        intervals += 1
        let elapsed = timestamp - start
        guard elapsed >= 1 else { return nil }
        let reading = Reading(framesPerSecond: Double(intervals) / elapsed, worstGapSeconds: worstGap)
        self.start = timestamp
        intervals = 0
        return reading
    }
}
