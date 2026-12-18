import AppIntents
import SwiftUI
import WidgetKit

extension WidgetPlanet: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "planet.picker" }
    static var caseDisplayRepresentations: [WidgetPlanet: DisplayRepresentation] {
        [.mercury:"planet.mercury", .venus:"planet.venus", .earth:"planet.earth", .mars:"planet.mars",
         .jupiter:"planet.jupiter", .saturn:"planet.saturn", .uranus:"planet.uranus", .neptune:"planet.neptune"]
    }
}

struct PlanetWidgetConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "planet.picker"
    static let description = IntentDescription("planet.widget.description")

    @Parameter(title: "planet.picker", default: .earth)
    var planet: WidgetPlanet
}

private struct PlanetEntry: TimelineEntry {
    let date: Date
    let planet: WidgetPlanet
    let snapshot: PlanetOrbitSnapshot
    let portrait: CGImage?
}

private struct PlanetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PlanetEntry {
        let date = Date()
        let preview = PlanetWidgetOrbit.snapshots(for: .earth, dates: [date], ephemeris: nil)[0]
        return PlanetEntry(date: date, planet: .earth, snapshot: preview, portrait: nil)
    }

    func snapshot(for configuration: PlanetWidgetConfiguration, in context: Context) async -> PlanetEntry {
        makeEntries(planet: configuration.planet, dates: [Date()])[0]
    }

    func timeline(for configuration: PlanetWidgetConfiguration, in context: Context) async -> Timeline<PlanetEntry> {
        Timeline(entries: makeEntries(planet: configuration.planet,
                                      dates: PlanetWidgetOrbit.timelineDates(from: Date())),
                 policy: .atEnd)
    }

    private func makeEntries(planet: WidgetPlanet, dates: [Date]) -> [PlanetEntry] {
        let ephemeris = Bundle.main.url(forResource: "de", withExtension: "json").flatMap { try? Ephemeris.load($0) }
        let snapshots = PlanetWidgetOrbit.snapshots(for: planet, dates: dates, ephemeris: ephemeris)
        let portrait = PlanetPortrait.render(planet)
        return zip(dates, snapshots).map { date, snapshot in
            PlanetEntry(date: date, planet: planet, snapshot: snapshot, portrait: portrait)
        }
    }
}

struct PlanetWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "aphelion.planet-closeup", intent: PlanetWidgetConfiguration.self,
                               provider: PlanetProvider()) { entry in
            PlanetWidgetFace(entry: entry)
        }
        .configurationDisplayName(Text("planet.widget.title"))
        .description(Text("planet.widget.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct PlanetWidgetFace: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    let entry: PlanetEntry
    private var accent: Color { mode == .fullColor ? Color(red: 0.50, green: 0.88, blue: 0.97) : .primary }

    var body: some View {
        Group {
            if family == .systemMedium {
                HStack(spacing: 12) {
                    portrait.frame(maxWidth: .infinity, maxHeight: .infinity)
                    VStack(alignment: .leading, spacing: 4) {
                        planetName
                        HStack(spacing: 7) {
                            orbit.frame(width: 41, height: 41)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(entry.snapshot.distanceAU.formatted(.number.precision(.fractionLength(2)))) \(Text("planet.au"))")
                                displacement
                            }.font(.caption.monospacedDigit())
                        }
                        HStack(spacing: 4) {
                            Text(LocalizedStringKey(entry.snapshot.fromDE440 ? "planet.source.de" : "planet.source.estimate"))
                            Text("·").accessibilityHidden(true)
                            Text(entry.date, format: .dateTime.day().month(.abbreviated).hour().minute())
                        }.font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if family == .systemLarge {
                VStack(alignment: .leading, spacing: 8) {
                    planetName
                    portrait.frame(maxWidth: .infinity, maxHeight: .infinity)
                    HStack(spacing: 8) {
                        orbit.frame(width: 38, height: 38)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(entry.snapshot.distanceAU.formatted(.number.precision(.fractionLength(2)))) \(Text("planet.au"))")
                            displacement
                        }.font(.caption.monospacedDigit())
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(LocalizedStringKey(entry.snapshot.fromDE440 ? "planet.source.de" : "planet.source.estimate"))
                            Text(entry.date, format: .dateTime.day().month(.abbreviated).hour().minute())
                        }.font(.caption2).foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    planetName
                    portrait.frame(maxWidth: .infinity, maxHeight: .infinity)
                    HStack(spacing: 5) {
                        orbit.frame(width: 21, height: 21)
                        displacement.font(.caption2.monospacedDigit())
                    }
                }
            }
        }
        .environment(\.colorScheme, .dark)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [Color(red: 0.035, green: 0.09, blue: 0.16), .black],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .widgetURL(entry.planet.route.url)
    }

    private var planetName: some View {
        Text(LocalizedStringKey(entry.planet.nameKey)).font(.headline).lineLimit(1).widgetAccentable()
    }

    private var portrait: some View {
        Group {
            if let image = entry.portrait {
                Image(decorative: image, scale: 1)
                    .resizable().interpolation(.high).scaledToFit()
            } else {
                Image(systemName: "globe.europe.africa").resizable().scaledToFit().foregroundStyle(accent)
            }
        }
        .accessibilityHidden(true)
    }

    private var displacement: some View {
        let degrees = entry.snapshot.dailyDegrees.formatted(.number.precision(.fractionLength(3)))
        return Text("\(degrees)° / \(Text("planet.day"))")
            .foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.8)
            .accessibilityLabel(Text("planet.displacement"))
            .accessibilityValue(Text("\(degrees)° / \(Text("planet.day"))"))
    }

    private var orbit: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 4
            func location(_ p: SIMD2<Double>) -> CGPoint {
                CGPoint(x: center.x + CGFloat(p.x) * radius, y: center.y - CGFloat(p.y) * radius)
            }
            var path = Path()
            for (i, point) in entry.snapshot.orbit.enumerated() {
                if i == 0 { path.move(to: location(point)) }
                else { path.addLine(to: location(point)) }
            }
            context.stroke(path, with: .color(accent.opacity(0.45)), lineWidth: 1)
            context.fill(Path(ellipseIn: CGRect(x: center.x-1.3,y:center.y-1.3,width:2.6,height:2.6)), with:.color(accent.opacity(0.55)))
            let marker = location(entry.snapshot.position)
            context.fill(Path(ellipseIn: CGRect(x:marker.x-2.2,y:marker.y-2.2,width:4.4,height:4.4)), with:.color(accent))
        }
        .accessibilityLabel(Text("planet.orbit"))
    }
}
