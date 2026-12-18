import ActivityKit
import SwiftUI
import WidgetKit

@main
struct AphelionWidgets: WidgetBundle {
    var body: some Widget {
        NextEclipseWidget()
        SpaceMapWidget()
        PlanetWidget()
        EclipseCountdownWidget()
    }
}

private struct EclipseEntry: TimelineEntry {
    let date: Date
    let event: EclipseEvent?
}

private struct EclipseProvider: TimelineProvider {
    func placeholder(in context: Context) -> EclipseEntry {
        let now = Date()
        return EclipseEntry(date: now, event: EclipseSurfaces.next(after: now))
    }

    func getSnapshot(in context: Context, completion: @escaping (EclipseEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EclipseEntry>) -> Void) {
        let dates = EclipseSurfaces.timelineDates(from: Date())
        let entries = dates.map { EclipseEntry(date: $0, event: EclipseSurfaces.next(after: $0)) }
        completion(Timeline(entries: entries, policy: dates.count > 1 ? .atEnd : .never))
    }
}

private struct MapEntry: TimelineEntry { let date: Date }

private struct MapProvider: TimelineProvider {
    func placeholder(in context: Context) -> MapEntry { MapEntry(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (MapEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MapEntry>) -> Void) {
        completion(Timeline(entries: [placeholder(in: context)], policy: .never))
    }
}

private let frost = Color(red: 0.49, green: 0.88, blue: 0.96)
private let orbitalBackground = LinearGradient(
    colors: [Color(red: 0.025, green: 0.10, blue: 0.17), Color(red: 0.015, green: 0.025, blue: 0.045)],
    startPoint: .topLeading, endPoint: .bottomTrailing
)

private struct NextEclipseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "aphelion.next-eclipse", provider: EclipseProvider()) { entry in
            NextEclipseFace(event: entry.event)
        }
        .configurationDisplayName(Text("widget.eclipse.title"))
        .description(Text("widget.eclipse.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct NextEclipseFace: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let event: EclipseEvent?

    private var accessory: Bool { family == .accessoryRectangular }
    private var inColor: Bool { !accessory && mode == .fullColor }

    var body: some View {
        VStack(alignment: .leading, spacing: accessory ? 2 : 7) {
            Label("widget.eclipse.title", systemImage: event?.solar == true ? "sun.max" : "moon.stars")
                .font(.caption.weight(.semibold))
                .foregroundStyle(inColor ? frost : Color.primary)
                .widgetAccentable()
                .lineLimit(1)
            if let event {
                Text(LocalizedStringKey(event.title))
                    .font(accessory ? .caption : .headline)
                    .lineLimit(accessory ? 1 : 3)
                Text(event.date, format: .dateTime.day().month(.abbreviated).hour().minute())
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(inColor ? Color.white.opacity(0.85) : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Text("widget.eclipse.empty").font(.caption)
            }
        }
        .foregroundStyle(inColor ? Color.white : Color.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { if !accessory { orbitalBackground } }
        .widgetURL(SystemSurfaceRoute.eclipses.url)
    }
}

private struct SpaceMapWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "aphelion.space-map", provider: MapProvider()) { _ in SpaceMapFace() }
            .configurationDisplayName(Text("widget.map.title"))
            .description(Text("widget.map.description"))
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct SpaceMapFace: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    private var inColor: Bool { mode == .fullColor }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 7) {
                Image(systemName: "globe.americas")
                    .font(.title2)
                    .foregroundStyle(inColor ? frost : Color.primary)
                    .widgetAccentable()
                    .accessibilityHidden(true)
                Text("Aphelion").font(.headline)
                Text("widget.map.title").font(.caption).foregroundStyle(inColor ? Color.white.opacity(0.85) : Color.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if family == .systemMedium {
                Link(destination: SystemSurfaceRoute.moon.url) {
                    VStack(spacing: 6) {
                        Image(systemName: "moon").font(.title2).accessibilityHidden(true)
                        Text("widget.map.moon").font(.caption.weight(.medium))
                    }
                    .padding(10)
                    .frame(minWidth: 68, minHeight: 54)
                    .foregroundStyle(inColor ? frost : Color.primary)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel(Text("widget.map.openMoon"))
            }
        }
        .foregroundStyle(inColor ? Color.white : Color.primary)
        .containerBackground(for: .widget) { orbitalBackground }
        .widgetURL(SystemSurfaceRoute.map.url)
    }
}

private struct EclipseCountdownWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: EclipseActivityAttributes.self) { context in
            HStack(spacing: 12) {
                Image(systemName: symbol(context)).font(.title2).foregroundStyle(frost).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(LocalizedStringKey(context.attributes.event.title)).font(.headline)
                    Text(LocalizedStringKey(context.isStale ? "live.elapsed" : "live.untilMaximum"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                countdown(context).frame(width: 78, alignment: .trailing)
            }
            .padding(14)
            .foregroundStyle(.white)
            .activityBackgroundTint(Color(red: 0.035, green: 0.09, blue: 0.14))
            .activitySystemActionForegroundColor(frost)
            .widgetURL(SystemSurfaceRoute.eclipses.url)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: symbol(context)).font(.title2).foregroundStyle(frost).accessibilityHidden(true)
                }
                DynamicIslandExpandedRegion(.trailing) { countdown(context).frame(width: 78, alignment: .trailing) }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(LocalizedStringKey(context.attributes.event.title)).font(.headline)
                        Text(LocalizedStringKey(context.isStale ? "live.elapsed" : "live.untilMaximum")).font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: symbol(context)).foregroundStyle(frost).accessibilityLabel(Text("widget.eclipse.title"))
            } compactTrailing: {
                countdown(context).frame(width: 59, alignment: .trailing)
            } minimal: {
                Image(systemName: symbol(context)).foregroundStyle(frost).accessibilityLabel(Text("widget.eclipse.title"))
            }
            .widgetURL(SystemSurfaceRoute.eclipses.url)
        }
    }

    private func symbol(_ context: ActivityViewContext<EclipseActivityAttributes>) -> String {
        context.attributes.event.solar ? "sun.max" : "moon.stars"
    }

    @ViewBuilder
    private func countdown(_ context: ActivityViewContext<EclipseActivityAttributes>) -> some View {
        if context.isStale {
            Image(systemName: "clock.badge.checkmark")
                .accessibilityLabel(Text("live.elapsed"))
        } else {
            Text(timerInterval: context.attributes.startedAt...context.attributes.maximum,
                 pauseTime: context.attributes.maximum, countsDown: true, showsHours: true)
                .multilineTextAlignment(.trailing)
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .accessibilityHint(Text("live.untilMaximum"))
        }
    }
}
