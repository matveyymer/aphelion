import SwiftUI

enum SimulationChoice:String,CaseIterable,Identifiable {
    case blackHole,bang,galaxy,milkyWay,formation
    var id:String{rawValue}
    var title:String {
        switch self {
        case .blackHole:return "Чёрная дыра"
        case .bang:return "Большой взрыв"
        case .galaxy:return "Столкновение галактик"
        case .milkyWay:return "Млечный Путь"
        case .formation:return "Рождение Солнечной системы"
        }
    }
    var symbol:String {
        switch self {
        case .blackHole:return "circle.circle"
        case .bang:return "sparkles"
        case .galaxy:return "circle.grid.cross"
        case .milkyWay:return "moon.stars"
        case .formation:return "sun.max"
        }
    }
}
struct SimulationMenu:View {
    @AppStorage("simulation.choice") private var choice=SimulationChoice.blackHole
    @State private var info=false
    @State private var blackHoleSettings=false
    var body:some View {
        NavigationStack {
            Group {
                switch choice {
                case .blackHole:KerrParametersView(showInfo:$info,showParameters:$blackHoleSettings)
                case .bang:CosmicSceneView(kind:.bang,showInfo:$info)
                case .galaxy:CosmicSceneView(kind:.galaxy,showInfo:$info)
                case .milkyWay:CosmicSceneView(kind:.milkyWay,showInfo:$info)
                case .formation:CosmicSceneView(kind:.formation,showInfo:$info)
                }
            }
            .id(choice)
            .modifier(AphelionSceneChrome())
            .navigationTitle(LocalizedStringKey(choice.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    Menu {
                        if choice == .blackHole {
                            Button("simulation.blackHole.settings",systemImage:"slider.horizontal.3") {
                                blackHoleSettings=true
                            }
                            Divider()
                        }
                        Picker("Выбрать симуляцию",selection:$choice) {
                            ForEach(SimulationChoice.allCases){item in
                                Label(LocalizedStringKey(item.title),systemImage:item.symbol).tag(item)
                            }
                        }
                    }label:{Image(systemName:"ellipsis")}
                    .accessibilityLabel(Text("simulation.menu"))
                }
                ToolbarItem(placement:.topBarTrailing) {
                    Button{info=true}label:{Image(systemName:"info.circle")}
                        .accessibilityLabel(Text("О симуляции"))
                }
            }
            .onChange(of:choice){_,_ in
                info=false
                blackHoleSettings=false
            }
        }
    }
}
struct SimulationControls<Extra:View>:View {
    @Binding var paused:Bool
    @Binding var speed:Double
    var maxSpeed:Double=4
    let reset:()->Void
    @ViewBuilder var extra:()->Extra
    var body:some View {
        VStack(spacing:9) {
            extra()
            HStack(spacing:14) {
                Button{paused.toggle()}label:{
                    Image(systemName:paused ? "play.fill":"pause.fill")

                }.accessibilityLabel(Text(LocalizedStringKey(paused ? "Продолжить":"Пауза")))
                Slider(value:$speed,in:0.1...maxSpeed)
                    .accessibilityLabel(Text("Скорость симуляции"))
                Text(speed,format:.number.precision(.fractionLength(1))).font(.caption.monospacedDigit())
                Button(action:reset){Image(systemName:"arrow.counterclockwise")}
                    .accessibilityLabel(Text("С начала"))
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal,16).padding(.vertical,10)
        .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22,style:.continuous))
        .padding(.horizontal,12).padding(.bottom,4)
    }
}

struct KerrParametersView: View {
    @Environment(\.scenePhase) private var phase
    @State private var visible=false
    @Binding var showInfo:Bool
    @Binding var showParameters:Bool
    @AppStorage(MapFrameMeter.settingKey) private var showFrameMeter=false
    @StateObject private var meter=MapFrameMeter()
    @State private var spin = 0.8
    @State private var kerr = false
    @State private var yaw = KerrParametersView.homeYaw
    @State private var pitch = KerrParametersView.homePitch
    @State private var distance = KerrParametersView.homeDistance
    @State private var paused = false
    @State private var speed = 1.0
    @State private var revision=0
    private static let homeYaw=0.9
    private static let homePitch=0.31
    private static let homeDistance=26.0
    private static let distanceRange=8.0...100.0

    private var magnification:Binding<Double> {
        Binding(get:{Self.homeDistance/distance},set:{ value in
            guard value.isFinite,value>0 else{return}
            distance=Self.clampedDistance(Self.homeDistance/value)
        })
    }

    private static func clampedDistance(_ value:Double)->Double {
        min(distanceRange.upperBound,max(distanceRange.lowerBound,value))
    }

    private func resetCamera() {
        yaw=Self.homeYaw;pitch=Self.homePitch;distance=Self.homeDistance
    }

    private func orbit(_ delta: CGSize) {
        guard delta.width.isFinite,delta.height.isFinite else{return}
        yaw=(yaw-Double(delta.width)*0.006).truncatingRemainder(dividingBy:2*Double.pi)
        pitch=min(1.5,max(-1.5,pitch+Double(delta.height)*0.006))
    }

    private func zoom(by factor: Double) {
        guard factor.isFinite,factor>0 else{return}
        distance=Self.clampedDistance(distance/factor)
    }

    var body: some View {
        ZStack {
                BlackHoleMetalView(spin:spin,kerr:kerr,yaw:yaw,pitch:pitch,distance:distance,paused:paused || !visible || phase != .active,speed:speed,
                                   meter:showFrameMeter ? meter : nil).id(revision)
                MapGestureSurface(pan:orbit,pinch:{_,_,factor,_ in
                    zoom(by:Double(factor))
                },tap:{_ in},doubleTap:{_,_ in zoom(by:1.5)})
        }
        .ignoresSafeArea(.container,edges:.all)
        .safeAreaInset(edge:.bottom,spacing:0) {
            SimulationControls(paused:$paused,speed:$speed,maxSpeed:3,reset:{revision+=1}) {
                if showFrameMeter && !paused { MapFrameReadout(meter:meter) }
            }
            .padding(.bottom,6)
        }
        .onAppear { visible=true }
        .onDisappear { visible=false }
        .sheet(isPresented:$showParameters) {
            parameterSheet
                .presentationDetents([.medium,.large])
        }
        .sheet(isPresented:$showInfo){
            NavigationStack {
                List {
                    let p=Kerr.Parameters(spin:kerr ? spin:0)
                    Section("Модель") {
                        Text(LocalizedStringKey(kerr ? "Численные геодезические Керра.":"Приближённая трассировка в метрике Шварцшильда."))
                        LabeledContent("Горизонт (G=c=M=1)",value:p.horizon.formatted(.number.precision(.fractionLength(6))))
                        LabeledContent("ISCO",value:p.isco.formatted(.number.precision(.fractionLength(6))))
                    }
                    Section("Что видно") {
                        Text("Тёмная область на изображении — видимая тень, а не поверхность горизонта. Гравитационная линза изгибает свет диска и фоновых звёзд.")
                        Text("Диск иллюстративный: его яркость меняется по приближённому профилю тонкого диска, а цвет и потоки газа заданы моделью. Это не снимок и не расчёт эволюции плазмы.")
                        Link("Визуализация NASA",destination:URL(string:"https://science.nasa.gov/svs/black-hole-accretion-disk-visualization/")!)
                    }
                }.navigationTitle("О симуляции").toolbar{Button("Готово"){showInfo=false}}
            }.presentationDetents([.medium,.large])
        }
    }

    private var parameterSheet:some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Модель",selection:$kerr) {
                        Text("Шварцшильд").tag(false)
                        Text("Керр").tag(true)
                    }
                    .pickerStyle(.inline)
                    if kerr {
                        VStack(alignment:.leading,spacing:6) {
                            HStack {
                                Text("simulation.blackHole.spin")
                                Spacer()
                                Text(spin,format:.number.precision(.fractionLength(2))).monospacedDigit()
                            }
                            Slider(value:$spin,in:0...0.95) {Text("simulation.blackHole.spin")}
                        }
                    }
                }
                Section {
                    VStack(alignment:.leading,spacing:6) {
                        HStack {
                            Text("simulation.blackHole.zoom")
                            Spacer()
                            Text(magnification.wrappedValue.formatted(.number.precision(.fractionLength(2)))+"×")
                                .monospacedDigit()
                        }
                        Slider(value:magnification,
                               in:(Self.homeDistance/Self.distanceRange.upperBound)...(Self.homeDistance/Self.distanceRange.lowerBound)) {
                            Text("simulation.blackHole.zoom")
                        }
                    }
                    Button("simulation.blackHole.resetCamera",systemImage:"viewfinder",action:resetCamera)
                } footer: {
                    Text("simulation.blackHole.gestures")
                }
            }
            .navigationTitle("simulation.blackHole.settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) {
                    Button("Готово"){showParameters=false}
                }
            }
        }
    }

}
