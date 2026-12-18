import Foundation

/// Routes used by our iOS widgets and Live Activity. No input from the URL is used as a body ID.
enum SystemSurfaceRoute: String, CaseIterable {
    static let scheme = "aphelion-native"
    case map, moon, eclipses
    case mercury, venus, earth, mars, jupiter, saturn, uranus, neptune

    var url: URL { URL(string: "\(Self.scheme)://\(rawValue)")! }

    init?(url: URL) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme?.lowercased() == Self.scheme,
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.path.isEmpty, parts.fragment == nil, parts.query == nil,
              let host = parts.host?.lowercased() else { return nil }
        self.init(rawValue: host)
    }
}

enum EclipseSurfaces {
    // ActivityKit keeps an activity active for up to eight hours.
    static let liveWindow: TimeInterval = 8 * 60 * 60

    static func next(after now: Date) -> EclipseEvent? {
        EclipseEvent.all.first { $0.date > now }
    }

    static func canTrack(_ maximum: Date, at now: Date) -> Bool {
        let remaining = maximum.timeIntervalSince(now)
        return remaining > 0 && remaining <= liveWindow
    }

    /// When the current maximum is reached, the widget switches to the next event.
    /// The final transition renders the empty state when the bundled catalog runs out.
    static func timelineDates(from now: Date, transitions: Int = 4) -> [Date] {
        [now] + Array(EclipseEvent.all.lazy.map(\.date).filter { $0 > now }.prefix(max(0, transitions)))
    }
}
