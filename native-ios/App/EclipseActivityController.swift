import ActivityKit
import SwiftUI

@MainActor final class EclipseActivityController: ObservableObject {
    typealias Countdown = Activity<EclipseActivityAttributes>
    @Published private(set) var activeMaximum: Date?
    @Published private(set) var enabled = ActivityAuthorizationInfo().areActivitiesEnabled
    @Published private(set) var busy = false
    @Published private(set) var errorKey: String?

    func observeAuthorization() async {
        for await allowed in ActivityAuthorizationInfo().activityEnablementUpdates {
            enabled = allowed
            if !allowed { activeMaximum = nil }
        }
    }

    /// Restore after a relaunch. OS-stale activities display an elapsed message while suspended.
    func refresh() async {
        guard !busy else { return }
        let now = Date()
        enabled = ActivityAuthorizationInfo().areActivitiesEnabled
        let activities = Countdown.activities
        let expired = activities.filter {
            $0.attributes.maximum <= now && ($0.activityState == .active || $0.activityState == .stale)
        }
        activeMaximum = enabled ? activities.first {
            $0.activityState == .active && $0.attributes.maximum > now
        }?.attributes.maximum : nil
        for activity in expired {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    func start(_ event: EclipseEvent) async {
        guard !busy else { return }
        errorKey = nil
        let now = Date()
        enabled = ActivityAuthorizationInfo().areActivitiesEnabled
        guard enabled else { return }
        guard EclipseSurfaces.canTrack(event.date, at: now) else {
            errorKey = "live.window"
            return
        }
        busy = true
        defer { busy = false }
        let activities = Countdown.activities.filter { $0.activityState == .active || $0.activityState == .stale }
        if activities.contains(where: { $0.activityState == .active && $0.attributes.maximum == event.date }) {
            activeMaximum = event.date
            return
        }
        do {
            let attributes = EclipseActivityAttributes(code: event.code, startedAt: now, maximum: event.date)
            let content = ActivityContent(state: EclipseActivityAttributes.ContentState(), staleDate: event.date)
            _ = try Countdown.request(attributes: attributes, content: content, pushType: nil)
            activeMaximum = event.date
            NativeHaptics.selection()
            for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
        } catch {
            errorKey = "live.failed"
        }
    }

    func stop() async {
        guard !busy else { return }
        errorKey = nil
        busy = true
        defer { busy = false }
        for activity in Countdown.activities where activity.activityState == .active || activity.activityState == .stale {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        activeMaximum = nil
        NativeHaptics.selection()
    }
}
