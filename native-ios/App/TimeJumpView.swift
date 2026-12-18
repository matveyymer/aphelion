import SwiftUI

// Jump to any date; the model is re-initialized from the ephemeris at that moment.
struct TimeJumpView: View {
    @ObservedObject var model: SolarModel
    @Environment(\.dismiss) private var dismiss
    @State private var chosen = Date()
    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Дата и время",selection:$chosen,in:Self.range,displayedComponents:[.date,.hourAndMinute])
                    .datePickerStyle(.graphical)
                Section {
                    Button("Применить") { model.jump(to:chosen);dismiss() }
                    Button("Сейчас") { model.jump(to:Date());dismiss() }
                }
                Section {
                    Text("Вне диапазона эфемерид используется приближённая модель Standish.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Дата и время")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Готово") { dismiss() } }
            .onAppear { chosen = model.date }
        }
    }
    private static let range: ClosedRange<Date> = {
        let c = Calendar(identifier:.gregorian)
        return (c.date(from:DateComponents(year:1600,month:1,day:1)) ?? .distantPast)...(c.date(from:DateComponents(year:2600,month:12,day:31)) ?? .distantFuture)
    }()
}
