import SwiftUI

struct SimulationMenu: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Чёрная дыра") { KerrParametersView() }
                NavigationLink("Большой взрыв") { CosmicSceneView(kind:.bang) }
                NavigationLink("Млечный Путь") { CosmicSceneView(kind:.milkyWay) }
                NavigationLink("Столкновение галактик") { CosmicSceneView(kind:.galaxy) }
                NavigationLink("Рождение Солнечной системы") { CosmicSceneView(kind:.formation) }
            }.navigationTitle("Симуляции")
        }
    }
}

struct KerrParametersView: View {
    @State private var spin = 0.8
    @State private var kerr = false
    @State private var yaw = 0.9
    @State private var pitch = 0.2
    @State private var distance = 26.0
    @State private var paused = false
    @State private var speed = 1.0
    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        let p = Kerr.Parameters(spin:kerr ? spin : 0)
        ScrollView {
            VStack(spacing:16) {
                BlackHoleMetalView(spin:spin,kerr:kerr,yaw:yaw-Double(drag.width)*0.006,
                                   pitch:min(1.5,max(-1.5,pitch+Double(drag.height)*0.006)),
                                   distance:min(70,max(18,distance/Double(pinch))),paused:paused,speed:speed)
                    .frame(height:360)
                    .gesture(DragGesture().updating($drag) { v,s,_ in s=v.translation }
                        .onEnded { v in yaw -= Double(v.translation.width)*0.006;pitch=min(1.5,max(-1.5,pitch+Double(v.translation.height)*0.006)) })
                    .simultaneousGesture(MagnifyGesture().updating($pinch) { v,s,_ in s=v.magnification }
                        .onEnded { v in distance=min(70,max(18,distance/Double(v.magnification))) })
                Picker("Модель",selection:$kerr) {
                    Text("Шварцшильд").tag(false)
                    Text("Керр").tag(true)
                }.pickerStyle(.segmented)
                if kerr {
                    Slider(value:$spin,in:0...0.95)
                    LabeledContent("Безразмерное вращение",value:spin.formatted(.number.precision(.fractionLength(3))))
                }
                HStack {
                    Button(LocalizedStringKey(paused ? "Продолжить":"Пауза")) { paused.toggle() }
                    Spacer()
                    Button("Сброс камеры") { yaw=0.9;pitch=0.2;distance=26 }
                }
                Text("Скорость художественного диска").font(.caption)
                Slider(value:$speed,in:0.1...3)
                LabeledContent("Горизонт (G=c=M=1)",value:p.horizon.formatted(.number.precision(.fractionLength(6))))
                LabeledContent("ISCO",value:p.isco.formatted(.number.precision(.fractionLength(6))))
                Text(LocalizedStringKey(kerr ? "Численные геодезические Керра. Свечение диска условное.":"Приближённая трассировка Шварцшильда из v205. Свечение диска условное."))
                    .font(.caption).foregroundStyle(.secondary)
            }.padding()
        }.navigationTitle("Чёрная дыра").navigationBarTitleDisplayMode(.inline)
    }
}
