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
    var body:some View {
        ZStack(alignment:.top) {
            Group {
                switch choice {
                case .blackHole:KerrParametersView(showInfo:$info)
                case .bang:CosmicSceneView(kind:.bang,showInfo:$info)
                case .galaxy:CosmicSceneView(kind:.galaxy,showInfo:$info)
                case .milkyWay:CosmicSceneView(kind:.milkyWay,showInfo:$info)
                case .formation:CosmicSceneView(kind:.formation,showInfo:$info)
                }
            }.id(choice)
            HStack {
                Menu {
                    ForEach(SimulationChoice.allCases){item in
                        Button {
                            info=false;choice=item
                        } label: {
                            if item==choice {Label(LocalizedStringKey(item.title),systemImage:"checkmark")}
                            else {Label(LocalizedStringKey(item.title),systemImage:item.symbol)}
                        }
                    }
                }label:{HUDIcon(symbol:"ellipsis")}
                    .accessibilityLabel(Text("Выбрать симуляцию"))
                Spacer()
                Text(LocalizedStringKey(choice.title)).font(.headline)
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .padding(.horizontal,12).padding(.vertical,10)
                    .background(.ultraThinMaterial,in:Capsule()).allowsHitTesting(false)
                Spacer()
                Button{info=true}label:{HUDIcon(symbol:"info.circle")}
                    .accessibilityLabel(Text("О симуляции"))
            }.padding(.horizontal,14).padding(.top,6)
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
                        .frame(width:36,height:36)
                }.accessibilityLabel(Text(LocalizedStringKey(paused ? "Продолжить":"Пауза")))
                Slider(value:$speed,in:0.1...maxSpeed)
                    .accessibilityLabel(Text("Скорость симуляции"))
                Text(speed,format:.number.precision(.fractionLength(1))).font(.caption.monospacedDigit())
                Button(action:reset){Image(systemName:"arrow.counterclockwise").frame(width:36,height:36)}
                    .accessibilityLabel(Text("С начала"))
            }
            .buttonStyle(.plain)
        }
        .padding(12).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:22))
        .overlay(RoundedRectangle(cornerRadius:22).strokeBorder(.white.opacity(0.1)))
        .padding(.horizontal,14).padding(.bottom,80)
    }
}

struct KerrParametersView: View {
    @Binding var showInfo:Bool
    @State private var spin = 0.8
    @State private var kerr = false
    @State private var yaw = 0.9
    @State private var pitch = 0.2
    @State private var distance = 26.0
    @State private var paused = false
    @State private var speed = 1.0
    @State private var revision=0
    var body: some View {
        ZStack(alignment:.bottom) {
            ZStack {
                BlackHoleMetalView(spin:spin,kerr:kerr,yaw:yaw,pitch:pitch,distance:distance,paused:paused,speed:speed).id(revision)
                MapGestureSurface(pan:{d in
                    yaw -= Double(d.width)*0.006
                    pitch=min(1.5,max(-1.5,pitch+Double(d.height)*0.006))
                },pinch:{_,_,factor,_ in
                    distance=min(100,max(8,distance/Double(factor)))
                },tap:{_ in},doubleTap:{_,_ in distance=max(8,distance/1.5)})
            }.ignoresSafeArea()
            SimulationControls(paused:$paused,speed:$speed,maxSpeed:3,reset:{
                yaw=0.9;pitch=0.2;distance=26;revision+=1
            }) {
                Picker("Модель",selection:$kerr) {
                    Text("Шварцшильд").tag(false)
                    Text("Керр").tag(true)
                }.pickerStyle(.segmented)
                if kerr {
                    HStack {
                        Text("a*").font(.caption)
                        Slider(value:$spin,in:0...0.95)
                        Text(spin,format:.number.precision(.fractionLength(2))).font(.caption.monospacedDigit())
                    }
                }
            }
        }
        .sheet(isPresented:$showInfo){
            NavigationStack {
                List {
                    let p=Kerr.Parameters(spin:kerr ? spin:0)
                    Section("Модель") {
                        Text(LocalizedStringKey(kerr ? "Численные геодезические Керра. Свечение диска условное.":"Приближённая трассировка Шварцшильда из v205. Свечение диска условное."))
                        LabeledContent("Горизонт (G=c=M=1)",value:p.horizon.formatted(.number.precision(.fractionLength(6))))
                        LabeledContent("ISCO",value:p.isco.formatted(.number.precision(.fractionLength(6))))
                    }
                }.navigationTitle("О симуляции").toolbar{Button("Готово"){showInfo=false}}
            }.presentationDetents([.medium,.large])
        }
    }
}
