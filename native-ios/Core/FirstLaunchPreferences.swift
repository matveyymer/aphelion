import Foundation

/// A profile is a display name on this installation, not a network account.
enum LocalProfile {
    static let nameKey="profile.local.displayName"
    static let maxNameLength=32

    static func editedName(_ input:String) -> String {
        String(input.filter { !$0.isNewline && !$0.unicodeScalars.allSatisfy {
            CharacterSet.controlCharacters.contains($0)
        } }.prefix(maxNameLength))
    }

    static func normalizedName(_ input:String) -> String? {
        let name=editedName(input.trimmingCharacters(in:.whitespacesAndNewlines))
            .trimmingCharacters(in:.whitespacesAndNewlines)
        return name.isEmpty ? nil:name
    }

    static func name(in defaults:UserDefaults = .standard) -> String? {
        defaults.string(forKey:nameKey).flatMap(normalizedName)
    }

    static func setName(_ draft:String?,in defaults:UserDefaults = .standard) {
        if let draft,let name=normalizedName(draft) {
            defaults.set(name,forKey:nameKey)
        } else {
            defaults.removeObject(forKey:nameKey)
        }
    }
}

struct FirstLaunchPreferences: Equatable {
    enum Language: String,CaseIterable {case ru,en}
    enum FrameRate: Int,CaseIterable {case standard=30,high=60}

    static let completedKey="onboarding.completed.v1"
    static let languageKey="interface.language"
    static let frameRateKey="graphics.fps"
    static let hapticsKey="interface.haptics"

    var language:Language
    var frameRate:FrameRate
    var haptics:Bool

    static func hapticsEnabled(in defaults:UserDefaults = .standard) -> Bool {
        defaults.object(forKey:hapticsKey) as? Bool ?? true
    }

    static func load(from defaults:UserDefaults = .standard) -> Self {
        Self(language:defaults.string(forKey:languageKey).flatMap(Language.init(rawValue:)) ?? .ru,
             frameRate:FrameRate(rawValue:defaults.integer(forKey:frameRateKey)) ?? .standard,
             haptics:hapticsEnabled(in:defaults))
    }

    /// nil choices mean "leave as it is", allowing a quick start without
    /// overwriting existing graphics, language, haptics or profile preferences.
    static func complete(name:String?,preferences:Self?,in defaults:UserDefaults = .standard) {
        if let name=name.flatMap(LocalProfile.normalizedName) {LocalProfile.setName(name,in:defaults)}
        if let preferences {
            defaults.set(preferences.language.rawValue,forKey:languageKey)
            defaults.set(preferences.frameRate.rawValue,forKey:frameRateKey)
            defaults.set(preferences.haptics,forKey:hapticsKey)
        }
        defaults.set(true,forKey:completedKey)
    }
}
