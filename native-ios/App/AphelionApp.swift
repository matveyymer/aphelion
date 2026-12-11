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
        guard let url = Bundle.main.url(forResource:"de",withExtension:"json") else {
            status = "Эфемериды отсутствуют"; return
        }
        do {
            let target = AstronomicalTime.tdbDays(Date())
            let result = try await Task.detached(priority:.userInitiated) {
                let ephemeris = try Ephemeris.load(url)
                return (try ephemeris.system(at:target),ephemeris.source)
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
            GeometryReader { proxy in
                let center = CGPoint(x:proxy.size.width/2,y:proxy.size.height/2)
                ZStack {
                    Color.black
                    ForEach(Array(model.bodies.enumerated()),id:\.offset) { i,p in
                        let px = center.x+CGFloat(p.x*scale)
                        let py = center.y-CGFloat((side ? p.z : p.y)*scale)
                        Button { selected = i } label: {
                            VStack(spacing:2) {
                                Circle().fill(colors[i]).frame(width:i == 0 ? 16 : 8,height:i == 0 ? 16 : 8)
                                if selected == i || i == 0 { Text(names[i]).font(.caption2).fixedSize() }
                            }
                        }.buttonStyle(.plain).position(x:px,y:py)
                    }
                }.clipped()
            }
            if let i = selected, model.bodies.indices.contains(i) {
                let p = model.bodies[i]
                Text("\(names[i]) · \(norm(p),format:.number.precision(.fractionLength(6))) а.е. от Солнца")
                    .font(.caption).padding(.horizontal)
            }
            HStack {
                Image(systemName:"minus.magnifyingglass")
                Slider(value:$scale,in:5...280)
                Image(systemName:"plus.magnifyingglass")
            }.padding(.horizontal)
            Text("Перенесены 9 тел вокруг Солнца. Масштаб значков условный; спутники и остальные подсистемы ещё не перенесены.")
                .font(.caption2).foregroundStyle(.secondary).padding()
        }.background(Color.black)
        .task { await model.start() }
        .onReceive(ticker) { _ in model.tick() }
    }
}
