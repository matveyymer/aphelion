import Foundation

/// A bounded snow layer in dock-relative coordinates, independent of the screen
/// or tab that is currently displayed. Each sample stores height in points.
struct DockSnowBank {
    static let maximumHeight = 12.0
    private(set) var heights = Array(repeating: 0.0, count: 48)

    var hasSnow: Bool { heights.contains { $0 > 0.05 } }

    func height(at fraction: Double) -> Double {
        guard fraction.isFinite, (0...1).contains(fraction) else { return 0 }
        let position = fraction * Double(heights.count - 1)
        let left = Int(position)
        let right = min(left + 1, heights.count - 1)
        let blend = position - Double(left)
        return heights[left] * (1 - blend) + heights[right] * blend
    }

    /// Check a swept downward collision against the current pile's upper surface.
    /// A flake falling beside the dock or already below it must not deposit.
    mutating func land(fraction: Double, previousY: Double, nextY: Double,
                       surfaceY: Double, radius: Double) -> Bool {
        guard fraction.isFinite, (0...1).contains(fraction),
              previousY.isFinite, nextY.isFinite, surfaceY.isFinite,
              radius.isFinite, radius > 0, nextY >= previousY else { return false }
        let top = surfaceY - height(at: fraction) - radius
        // A neighboring deposit can raise the pile since the previous frame.
        guard previousY <= surfaceY - radius, nextY >= top else { return false }
        let center = Int((fraction * Double(heights.count - 1)).rounded())
        let amount = min(1.0, max(0.35, radius * 0.32))
        for index in max(0, center - 2)...min(heights.count - 1, center + 2) {
            let weight = 1 - Double(abs(index - center)) * 0.30
            heights[index] = min(Self.maximumHeight, heights[index] + amount * weight)
        }
        return true
    }
}
