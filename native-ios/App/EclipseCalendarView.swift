import SwiftUI

struct EclipseCalendarView: View {
    @State private var showPast=false
    @State private var filter=0
    private var events:[EclipseEvent] {
        EclipseEvent.all.filter{e in (showPast || e.date>=Date()) &&
            (filter==0 || (filter==1 && e.solar) || (filter==2 && !e.solar))}
    }
    var body:some View {
        List {
            Section {
                Toggle("Показать прошедшие",isOn:$showPast)
                Picker("Вид",selection:$filter) {
                    Text("Все").tag(0);Text("Солнечные").tag(1);Text("Лунные").tag(2)
                }.pickerStyle(.segmented)
            }
            Section {
                Text("Максимумы затмений из каталога NASA, включённого в v205. Даты отображаются в UTC. Видимость зависит от местоположения. Не смотрите на Солнце без подходящей защиты.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Затмения · \(events.count)") {
                ForEach(events) {event in
                    VStack(alignment:.leading,spacing:4) {
                        Text(LocalizedStringKey(event.title))
                        Text(event.date.ISO8601Format())
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle("Календарь затмений")
    }
}
