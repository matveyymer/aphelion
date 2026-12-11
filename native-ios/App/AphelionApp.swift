import SwiftUI
import Combine

@main
struct AphelionNativeApp: App {
    var body: some Scene {
        WindowGroup { SolarMap().preferredColorScheme(.dark) }
    }
}

@MainActor final class SolarModel: ObservableObject {
    @Published var bodies: [Vector] = []
    @Published var status = "Загрузка DE440s…"
    @Published var date = Date()
    private var engine: NBody?

    func start() async {
        guard engine == nil else { return }
        let url = Bundle.main.url(forResource:"de",withExtension:"json")
        do {
            let target = AstronomicalTime.tdbDays(Date())
            let result = try await Task.detached(priority:.userInitiated) {
                if let url, let ephemeris = try? Ephemeris.load(url) {
                    do { return (try ephemeris.system(at:target),ephemeris.source) }
                    catch PhysicsError.outsideEphemeris { /* same fallback as v205 */ }
                }
                return (try OrbitalElements.fallback(at:target),"Standish · приближённые начальные условия")
            }.value
            engine = result.0
            status = result.1 + " · N-body + 1PN"
            tick()
        } catch { status = "Ошибка эфемерид или интегратора: \(error)" }
    }
    func tick() {
        date = Date()
        guard var n = engine else { return }
        do {
            try n.advance(to:AstronomicalTime.tdbDays(date))
            engine = n
            let sun = n.positions[0]
            bodies = n.positions.map { $0-sun }
        } catch { status = "Ошибка интегратора: \(error)"; engine = nil }
    }
}

struct SolarMap: View {
    @StateObject private var model = SolarModel()
    @State private var scale = 20.0
    @State private var side = false
    @State private var selected: Int?
    @State private var pan: CGSize = .zero
    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @State private var showOrbits = true
    @State private var orbitPaths: [[Vector]] = []
    private let names = ["Солнце","Меркурий","Венера","Земля","Марс","Юпитер","Сатурн","Уран","Нептун","Плутон"]
    private let colors: [Color] = [.yellow,.gray,.orange,.blue,.red,.brown,.yellow,.cyan,.indigo,.gray]
    private let ticker = Timer.publish(every:1,on:.main,in:.common).autoconnect()

    var body: some View {
        VStack(spacing:12) {
            VStack(alignment:.leading,spacing:4) {
                Text("Aphelion").font(.largeTitle.bold())
                Text("Нативный прототип · v205").font(.caption).foregroundStyle(.secondary)
                Text(model.status).font(.caption).foregroundStyle(.cyan)
                Text(model.date,style:.date).font(.caption)
                Text(model.date,style:.time).font(.caption.monospacedDigit())
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal)
            Picker("Камера",selection:$side) {
                Text("Сверху").tag(false)
                Text("Сбоку").tag(true)
            }.pickerStyle(.segmented).padding(.horizontal)
            Toggle("Орбиты (элементы Стэндиша)",isOn:$showOrbits).font(.caption).padding(.horizontal)
            GeometryReader { proxy in
                let center = CGPoint(x:proxy.size.width/2+pan.width+drag.width,y:proxy.size.height/2+pan.height+drag.height)
                let zoom = scale*Double(pinch)
                ZStack {
                    Color.black
                    if showOrbits {
                        Canvas { context,_ in
                            for (i,points) in orbitPaths.enumerated() {
                                var path = Path()
                                for (j,p) in points.enumerated() {
                                    let pt = CGPoint(x:center.x+CGFloat(p.x*zoom),y:center.y-CGFloat((side ? p.z : p.y)*zoom))
                                    if j == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                                }
                                context.stroke(path,with:.color(colors[i+1].opacity(0.35)),lineWidth:0.6)
                            }
                        }.allowsHitTesting(false)
                    }
                    ForEach(Array(model.bodies.enumerated()),id:\.offset) { i,p in
                        let px = center.x+CGFloat(p.x*zoom)
                        let py = center.y-CGFloat((side ? p.z : p.y)*zoom)
                        Button { selected = i } label: {
                            VStack(spacing:2) {
                                Circle().fill(colors[i]).frame(width:i == 0 ? 16 : 8,height:i == 0 ? 16 : 8)
                                if selected == i || i == 0 { Text(names[i]).font(.caption2).fixedSize() }
                            }
                        }.buttonStyle(.plain).position(x:px,y:py)
                    }
                }.clipped()
                    .gesture(DragGesture().updating($drag) { value,state,_ in state = value.translation }
                        .onEnded { value in pan.width += value.translation.width; pan.height += value.translation.height })
                    .simultaneousGesture(MagnifyGesture().updating($pinch) { value,state,_ in state = value.magnification }
                        .onEnded { value in scale = min(20000,max(0.1,scale*Double(value.magnification))) })
            }
            if let i = selected, model.bodies.indices.contains(i) {
                let p = model.bodies[i]
                Text("\(names[i]) · \(norm(p),format:.number.precision(.fractionLength(6))) а.е. от Солнца")
                    .font(.caption).padding(.horizontal)
            }
            HStack {
                Image(systemName:"minus.magnifyingglass")
                Slider(value:$scale,in:0.1...max(280,scale))
                Image(systemName:"plus.magnifyingglass")
            }.padding(.horizontal)
            Text("Перенесены 9 тел вокруг Солнца. Масштаб значков условный; спутники и остальные подсистемы ещё не перенесены.")
                .font(.caption2).foregroundStyle(.secondary).padding()
        }.background(Color.black)
         .task {
            let day = AstronomicalTime.tdbDays(Date())
            orbitPaths = OrbitalElements.planets.map { $0.orbit(at:day) }
            await model.start()
        }
        .onReceive(ticker) { _ in model.tick() }
    }
}
