import SwiftUI

// "How long would it take to fly there": standard Form with pickers only.
struct TripCalculatorView: View {
    @ObservedObject var model: SolarModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var from = "earth"
    @State private var to = "mars"
    @State private var speedIndex = 3

    private struct Speed: Identifiable {
        let id: Int
        let name: String
        let kmPerSecond: Double
    }
    private let speeds: [Speed] = [
        Speed(id:0,name:"Пешком",kmPerSecond:5.0/3600),
        Speed(id:1,name:"Автомобиль",kmPerSecond:100.0/3600),
        Speed(id:2,name:"Самолёт",kmPerSecond:900.0/3600),
        Speed(id:3,name:"Ракета (первая космическая)",kmPerSecond:7.8),
        Speed(id:4,name:"Вояджер-1",kmPerSecond:17),
        Speed(id:5,name:"Parker Solar Probe",kmPerSecond:190),
        Speed(id:6,name:"Свет",kmPerSecond:299792.458)
    ]
    private let kmPerAU = 149597870.7
    private let kmPerLightYear = 9460730472580.8

    private var speed: Speed { speeds[min(max(speedIndex,0),speeds.count-1)] }

    private func number(_ v: Double) -> String {
        if v >= 1e7 { return v.formatted(.number.notation(.scientific).precision(.significantDigits(3)).locale(locale)) }
        return v.formatted(.number.precision(.significantDigits(4)).locale(locale))
    }

    @ViewBuilder private func duration(_ seconds: Double) -> some View {
        let years = seconds/31_557_600
        if years >= 1 {
            Text("\(number(years)) лет")
        } else {
            Text(Duration.seconds(seconds).formatted(.units(allowed:[.days,.hours,.minutes,.seconds],width:.wide,maximumUnitCount:2).locale(locale)))
        }
    }

    var body: some View {
        // One presentation time for both endpoints. Re-sampling for each picker
        // row was expensive and could mix two epochs during accelerated playback.
        let positions=model.positions
        let choices=model.objects.filter { $0.category != "meteor" && positions[$0.id] != nil }
        NavigationStack {
            Form {
                Group {
                    Section {
                        Picker("Откуда",selection:$from) {
                            ForEach(choices) { Text(LocalizedStringKey($0.name)).tag($0.id) }
                        }
                        Picker("Куда",selection:$to) {
                            ForEach(choices) { Text(LocalizedStringKey($0.name)).tag($0.id) }
                        }
                        Picker("Скорость",selection:$speedIndex) {
                            ForEach(speeds) { Text(LocalizedStringKey($0.name)).tag($0.id) }
                        }
                    }
                    Section("Результат") {
                        if from != to,let a=positions[from],let b=positions[to] {
                            let km=norm(a-b)*kmPerAU
                            LabeledContent("Расстояние") {
                                VStack(alignment:.trailing) {
                                    Text("\(number(km/kmPerAU)) а.е.")
                                    Text("\(number(km)) км").font(.caption).foregroundStyle(.secondary)
                                    if km/kmPerLightYear >= 0.001 {
                                        Text("\(number(km/kmPerLightYear)) св. лет").font(.caption).foregroundStyle(.secondary)
                                    }
                                }.font(.body.monospacedDigit())
                            }
                            LabeledContent("Время в пути") { duration(km/speed.kmPerSecond).font(.body.monospacedDigit()) }
                        } else {
                            Text("Выберите два разных объекта").foregroundStyle(.secondary)
                        }
                    }
                    Section {
                        Text("Расстояние — прямая линия по текущим координатам модели. Орбитальные манёвры, разгон и торможение не учитываются.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }.aphelionWallpaperRows()
            }.aphelionWallpaper()
            .onChange(of:choices.map(\.id)) { _,ids in
                if !ids.contains(from) {from="earth"}
                if !ids.contains(to) {to="mars"}
            }
            .navigationTitle("Сколько лететь")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Готово") { dismiss() } }
        }
    }
}
