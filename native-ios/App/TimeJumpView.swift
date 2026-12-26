import SwiftUI

// Jump to any date; the model is re-initialized from the ephemeris at that moment.
struct TimeJumpView: View {
    @ObservedObject var model: SolarModel
    let didJump:()->Void
    @State private var failed=false
    @Environment(\.dismiss) private var dismiss
    @State private var chosen = Date()
    var body: some View {
        NavigationStack {
            Form {
                Group {
                    DatePicker("Дата и время",selection:$chosen,in:Self.range,displayedComponents:[.date,.hourAndMinute])
                        .datePickerStyle(.graphical)
                    Section {
                        Button("Применить") { apply(chosen) }
                        Button("Сейчас") { apply(Date()) }
                        if model.loading {ProgressView("Расчёт начального состояния…")}
                    }
                    Section {
                        Text("Вне диапазона эфемерид используется приближённая модель Standish.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }.aphelionWallpaperRows()
            }.aphelionWallpaper()
            .navigationTitle("Дата и время")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Готово") { dismiss() } }
            .disabled(model.loading)
            .interactiveDismissDisabled(model.loading)
            .alert("map.time.failed",isPresented:$failed) { Button("Готово",role:.cancel) {} }
            .onAppear { chosen=min(Self.range.upperBound,max(Self.range.lowerBound,model.date)) }
        }
    }
    private func apply(_ date:Date) {
        guard model.jump(to:date,afterInstall:{
            didJump()
            dismiss()
        },onFailure:{failed=true}) else {failed=true;return}
    }

    private static let range: ClosedRange<Date> = {
        let c = Calendar(identifier:.gregorian)
        return (c.date(from:DateComponents(year:1600,month:1,day:1)) ?? .distantPast)...(c.date(from:DateComponents(year:2600,month:12,day:31,hour:23,minute:59)) ?? .distantFuture)
    }()
}
