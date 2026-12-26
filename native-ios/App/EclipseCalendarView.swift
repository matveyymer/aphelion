import SwiftUI

struct EclipseCalendarView: View {
    @ObservedObject var liveActivities:EclipseActivityController
    let canOpen:Bool
    let openEvent:(AstronomicalEvent)->Void
    @State private var openedAt=Date()
    @State private var showPast=false
    @State private var filter=0
    @State private var ioEvents:[AstronomicalEvent]?
    private func eclipses(at now:Date)->[AstronomicalEvent] {
        EclipseEvent.all.filter{e in (showPast || e.date>=now) &&
            (filter==0 || (filter==1 && e.solar) || (filter==2 && !e.solar))}.map {AstronomicalEvent($0)}
    }
    var body:some View {
        let events=eclipses(at:Date())
        List {
            Group {
                Section {
                    // This clock only renders. The root owns ActivityKit refresh on
                    // foreground and expiry, so list updates don't restart it.
                    TimelineView(.periodic(from:openedAt,by:30)) { context in
                        countdownControls(at:context.date)
                    }
                } header: {
                    Text("live.title")
                }
                Section {
                    Picker("Вид",selection:$filter) {
                        Text("Все").tag(0);Text("Солнечные").tag(1);Text("Лунные").tag(2)
                        Text("event.io.filter").tag(3)
                    }.pickerStyle(.segmented)
                    if filter != 3 {Toggle("Показать прошедшие",isOn:$showPast)}
                }
                if filter==0 || filter==3 {
                    Section {
                        if let ioEvents {
                            if ioEvents.isEmpty {Text("event.io.empty").foregroundStyle(.secondary)}
                            else {ForEach(ioEvents) {event in eventRow(event)}}
                        } else {
                            ProgressView("event.io.calculating")
                        }
                    } header: {
                        Text("event.io.title")
                    } footer: {
                        Text("event.io.model-note")
                    }
                }
                if filter != 3 {
                    Section {
                        Text("Максимумы затмений из каталога NASA, включённого в v205. Даты отображаются в UTC. Видимость зависит от местоположения. Не смотрите на Солнце без подходящей защиты.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Section("Затмения · \(events.count)") {
                        ForEach(events) {event in eventRow(event)}
                    }
                }
            }.aphelionWallpaperRows()
        }.aphelionWallpaper().navigationTitle("event.calendar.title")
        .task {
            guard ioEvents==nil else{return}
            let from=Date()
            let catalogURL=Bundle.main.url(forResource:"catalog",withExtension:"json")
            let ephURL=Bundle.main.url(forResource:"de",withExtension:"json")
            let job=Task.detached(priority:.utility) {
                guard let catalogURL,let catalog=try? Catalog.load(catalogURL) else{return [AstronomicalEvent]()}
                return IoShadowCalendar.upcoming(from:from,catalog:catalog,ephemeris:ephURL.flatMap{try? Ephemeris.load($0)})
            }
            let result=await withTaskCancellationHandler(operation:{await job.value},onCancel:{job.cancel()})
            if !Task.isCancelled {ioEvents=result}
        }
    }

    private func eventRow(_ event:AstronomicalEvent)->some View {
        Button {openEvent(event)} label: {
            HStack {
                VStack(alignment:.leading,spacing:4) {
                    Text(LocalizedStringKey(event.title)).foregroundStyle(.primary)
                    Text(event.date.ISO8601Format())
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName:"location.viewfinder")
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }.disabled(!canOpen)
        .accessibilityHint(Text("event.map-hint"))
    }

    @ViewBuilder
    private func countdownControls(at now: Date) -> some View {
        let next=EclipseSurfaces.next(after:now)
        VStack(alignment:.leading,spacing:12) {
            if let next {
                VStack(alignment:.leading,spacing:4) {
                    Text(LocalizedStringKey(next.title)).font(.headline)
                    Text(next.date,format:.dateTime.day().month().year().hour().minute())
                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }.accessibilityElement(children:.combine)
            }
            if liveActivities.enabled {
                if liveActivities.activeMaximum != nil {
                    Button(role:.destructive) {
                        Task { await liveActivities.stop() }
                    } label: {
                        Label("live.stop",systemImage:"stop.circle")
                    }
                    .disabled(liveActivities.busy)
                } else if let next {
                    Button {
                        Task { await liveActivities.start(next) }
                    } label: {
                        Label("live.start",systemImage:"timer")
                    }
                    .disabled(liveActivities.busy || !EclipseSurfaces.canTrack(next.date,at:now))
                }
            } else {
                Text("live.disabled").font(.footnote).foregroundStyle(.secondary)
            }
            if let errorKey=liveActivities.errorKey {
                Text(LocalizedStringKey(errorKey)).font(.footnote).foregroundStyle(.secondary)
            }
            Text("live.note").font(.footnote).foregroundStyle(.secondary)
        }.padding(.vertical,4)
    }
}
