import UIKit

/// Explicit actions only. UIKit owns playback and respects device settings.
@MainActor enum NativeHaptics {
    nonisolated static let settingKey = FirstLaunchPreferences.hapticsKey
    private static let controlImpact=UIImpactFeedbackGenerator(style:.light)
    private static let selectionImpact=UIImpactFeedbackGenerator(style:.medium)

    static func control() {
        guard FirstLaunchPreferences.hapticsEnabled() else {return}
        play(controlImpact)
    }

    static func selection() {
        guard FirstLaunchPreferences.hapticsEnabled() else {return}
        play(selectionImpact)
    }

    // In setup, the preview follows the user's draft choice before it's saved.
    static func preview(isEnabled:Bool) {
        guard isEnabled else {return}
        play(selectionImpact)
    }

    private static func play(_ generator:UIImpactFeedbackGenerator) {
        generator.impactOccurred()
        // Reuse the generator and prime it for another nearby interaction.
        generator.prepare()
    }
}
