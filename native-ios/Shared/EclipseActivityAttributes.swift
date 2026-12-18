import ActivityKit
import Foundation

struct EclipseActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {}

    let code: String
    let startedAt: Date
    let maximum: Date

    var event: EclipseEvent {
        EclipseEvent(seconds: maximum.timeIntervalSince1970, code: code)
    }
}
