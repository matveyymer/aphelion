import SwiftUI

struct SimulationMenu: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Чёрная дыра · параметры Керра") { KerrParametersView() }
                Section("Ещё не перенесены") {
                    Text("Большой взрыв")
                    Text("Столкновение галактик")
                    Text("Млечный Путь")
                    Text("Рождение Солнечной системы")
                    Text("Пульсары · визуализация")
                }.foregroundStyle(.secondary)
            }.navigationTitle("Симуляции")
        }
    }
}

struct KerrParametersView: View {
    @State private var spin = 0.8
    @State private var kerr = false
    var body: some View {
        let p = Kerr.Parameters(spin:kerr ? spin : 0)
        Form {
            Picker("Модель",selection:$kerr) {
                Text("Шварцшильд").tag(false)
                Text("Керр").tag(true)
            }.pickerStyle(.segmented)
            if kerr {
                Slider(value:$spin,in:0...0.95)
                LabeledContent("Безразмерное вращение",value:spin.formatted(.number.precision(.fractionLength(3))))
            }
            Section("G = c = M = 1") {
                LabeledContent("Горизонт",value:p.horizon.formatted(.number.precision(.fractionLength(6))))
                LabeledContent("ISCO (проградная)",value:p.isco.formatted(.number.precision(.fractionLength(6))))
            }
            Text("Численные геодезические уже перенесены в Swift. Интерактивная трассировка лучей и аккреционный диск ещё не подключены.").font(.caption)
        }.navigationTitle("Чёрная дыра")
    }
}
