import SwiftUI
import Combine

@main
struct AphelionNativeApp: App {
    var body: some Scene {
        WindowGroup { RootView().preferredColorScheme(.dark) }
    }
}

@MainActor final class SolarModel: ObservableObject {
    @Published private(set) var objects: [Catalog.Body] = []
    @Published private(set) var positions: [String:Vector] = [:]
    @Published private(set) var status = "Загрузка эфемерид…"
    @Published private(set) var date = Date()
    @Published private(set) var diagnostics = ""
    @Published private(set) var loading = false
    @Published var relativistic = true
    @Published var adaptive = true
    @Published var j2 = true
    private var engine: Universe?
    private var rotation = RotationModel()
    private var orbitOblateness: [String:NBody.Oblateness] = [:]

    func start() async {
        guard engine == nil, !loading else { return }
        loading = true
        defer { loading = false }
        guard let catalogURL = Bundle.main.url(forResource:"catalog",withExtension:"json") else {
            status = "Каталог не найден"; return
        }
        let ephemerisURL = Bundle.main.url(forResource:"de",withExtension:"json")
        let lunarURL = Bundle.main.url(forResource:"moon",withExtension:"bin")
        let craftURL = Bundle.main.url(forResource:"spacecraft",withExtension:"json")
        do {
            let target = AstronomicalTime.tdbDays(Date())
            let result = try await Task.detached(priority:.userInitiated) {
                let catalog = try Catalog.load(catalogURL)
                let eph = ephemerisURL.flatMap { try? Ephemeris.load($0) }
                let lunar = lunarURL.flatMap { try? LunarEphemeris(url:$0) }
                let craft = craftURL.flatMap { try? SpacecraftEphemeris.load($0) }
                return try Universe.create(catalog:catalog,ephemeris:eph,lunar:lunar,craft:craft,day:target)
            }.value
            engine = result
            objects = result.catalog.objects
            orbitOblateness = Dictionary(uniqueKeysWithValues:result.subsystems.compactMap { s in
                s.engine.oblateness.map { (s.host,$0) }
            })
            status = result.source
            tick()
        } catch { status = "Ошибка запуска: \(error)" }
    }

    func tick() {
        date = Date()
        guard var u = engine else { return }
        do {
            u.solar.relativistic = relativistic
            u.solar.adaptive = adaptive
            for i in u.subsystems.indices {
                u.subsystems[i].engine.relativistic = relativistic
                u.subsystems[i].engine.oblateness = j2 ? orbitOblateness[u.subsystems[i].host] : nil
            }
            try u.advance(to:AstronomicalTime.tdbDays(date))
            engine = u
            positions = u.positions
            rotation.update(u)
            diagnostics = "\(u.solarIDs.count) тел в главной системе · \(u.stellarIDs.count) звёздных тел · \(u.subsystems.count) локальных систем"
        } catch { status = "Ошибка интеграции: \(error)"; engine = nil }
    }

    func surface(for object: Catalog.Body) -> SurfaceInput {
        guard let u = engine else { return SurfaceInput() }
        let axis = rotation.axes[object.id] ?? Vector(0,0,1)
        let source = Illumination.direction(for:object.id,catalog:u.catalog,positions:u.positions) ?? Vector(1,0,0)
        let index = u.catalog.objects.firstIndex(where:{$0.id == object.id}) ?? 0
        let phase = (Double(index+1)*2.399963).truncatingRemainder(dividingBy:6.2832)
        let utcDays = (date.timeIntervalSince1970-946728000)/86400
        let spin = object.rotation.flatMap { $0 == 0 ? nil : OrbitalElements.wrap(2*Double.pi*utcDays/$0) } ?? 0
        return SurfaceInput(axis:axis,light:source,spin:spin+phase,period:object.pulsarPeriod ?? 0,
                            radio:object.pulsarRadio ?? false,emissive:object.id == "sun" || object.category == "star")
    }
    func label(_ id: String) -> String { engine?.modelLabel(for:id) ?? "Нет расчёта" }
    func distance(_ id: String, from origin: String = "sun") -> Double? {
        guard let a = positions[id],let b = positions[origin] else { return nil }
        return norm(a-b)
    }
}

struct RootView: View {
    @StateObject private var model = SolarModel()
    private let timer = Timer.publish(every:1,on:.main,in:.common).autoconnect()
    var body: some View {
        TabView {
            SolarMap(model:model).tabItem { Label("Космос",systemImage:"globe.americas") }
            SimulationMenu().tabItem { Label("Симуляции",systemImage:"sparkles") }
            PhysicsSettings(model:model).tabItem { Label("Настройки",systemImage:"gearshape") }
        }
        .task { await model.start() }
        .onReceive(timer) { _ in model.tick() }
    }
}

struct SolarMap: View {
    @ObservedObject var model: SolarModel
    @State private var scale = 5.0
    @State private var side = false
    @State private var selected = "sun"
    @State private var focus = "sun"
    @State private var pan: CGSize = .zero
    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @State private var showOrbits = true
    @State private var showCatalog = false
    @State private var showDetails = false
    @State private var orbitPaths: [[Vector]] = []

    private var current: Catalog.Body? { model.objects.first { $0.id == selected } }

    var body: some View {
        VStack(spacing:10) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text("Aphelion").font(.title.bold())
                    Text(model.status).font(.caption).foregroundStyle(.cyan)
                    Text(model.date,format:.dateTime.day().month().year().hour().minute().second())
                        .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer()
                Button { showCatalog = true } label: {
                    Image(systemName:"magnifyingglass").font(.title2).padding(10)
                }
            }.padding(.horizontal)
            Picker("Камера",selection:$side) {
                Text("Сверху").tag(false)
                Text("Сбоку").tag(true)
            }.pickerStyle(.segmented).padding(.horizontal)
            map
            if let b = current {
                HStack {
                    VStack(alignment:.leading,spacing:4) {
                        Text(b.name).font(.headline)
                        Text(model.label(b.id)).font(.caption2).foregroundStyle(.secondary)
                        if let d = model.distance(b.id,from:b.parent ?? "sun") {
                            Text("\(d,format:.number.precision(.significantDigits(6))) а.е.").font(.caption.monospacedDigit())
                        }
                    }
                    Spacer()
                    Button("К объекту") { fly(to:b) }.buttonStyle(.bordered)
                    Button { showDetails = true } label: { Image(systemName:"info.circle").font(.title2) }
                }.padding(.horizontal)
            }
            HStack {
                Button { scale = max(1e-8,scale/2) } label: { Image(systemName:"minus.magnifyingglass") }
                Slider(value:Binding(get:{log10(scale)},set:{scale=pow(10.0,$0)}),in:-8...10)
                Button { scale = min(1e10,scale*2) } label: { Image(systemName:"plus.magnifyingglass") }
                Button { focus = "sun"; scale = 5; pan = .zero } label: { Image(systemName:"scope") }
            }.padding(.horizontal)
            Toggle("Орбиты планет (Стэндиш)",isOn:$showOrbits).font(.caption).padding(.horizontal)
        }.background(Color.black)
        .sheet(isPresented:$showCatalog) {
            ObjectCatalog(objects:model.objects) { body in
                selected = body.id; fly(to:body); showCatalog = false
            }
        }
        .sheet(isPresented:$showDetails) {
            if let current { BodyDetails(object:current,model:model) }
        }
        .task {
            let day = AstronomicalTime.tdbDays(Date())
            orbitPaths = OrbitalElements.planets.map { $0.orbit(at:day) }
        }
    }

    private var map: some View {
        GeometryReader { proxy in
            let center = CGPoint(x:proxy.size.width/2+pan.width+drag.width,y:proxy.size.height/2+pan.height+drag.height)
            let zoom = max(1e-8,min(1e10,scale*Double(pinch)))
            let origin = model.positions[focus] ?? .zero
            let displayed = visibleObjects(center:center,origin:origin,zoom:zoom,size:proxy.size)
            ZStack {
                Color.black
                Canvas { context,_ in
                    if showOrbits {
                        for points in orbitPaths {
                            var path = Path()
                            for (j,p) in points.enumerated() {
                                let pt = project(p-origin,center:center,zoom:zoom)
                                if j == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                            }
                            context.stroke(path,with:.color(.white.opacity(0.16)),lineWidth:0.65)
                        }
                    }
                }.allowsHitTesting(false)
                ForEach(displayed,id:\.body.id) { item in
                    Button { selected = item.body.id } label: {
                        VStack(spacing:2) {
                            Circle().fill(color(item.body.color))
                                .frame(width:item.body.id == "sun" ? 15 : 7,height:item.body.id == "sun" ? 15 : 7)
                                .overlay(Circle().strokeBorder(.white,lineWidth:selected == item.body.id ? 1 : 0))
                            if selected == item.body.id || item.body.id == focus || item.body.id == "sun" {
                                Text(item.body.name).font(.caption2).fixedSize()
                            }
                        }.frame(minWidth:20,minHeight:20)
                    }.buttonStyle(.plain).position(item.point)
                }
                if model.loading { ProgressView("Расчёт начального состояния…") }
            }.clipped()
            .gesture(DragGesture().updating($drag) { value,state,_ in state = value.translation }
                .onEnded { value in pan.width += value.translation.width; pan.height += value.translation.height })
            .simultaneousGesture(MagnifyGesture().updating($pinch) { value,state,_ in state = value.magnification }
                .onEnded { value in scale = min(1e10,max(1e-8,scale*Double(value.magnification))) })
        }
    }

    private struct MapItem { let body: Catalog.Body; let point: CGPoint }
    private func project(_ p: Vector,center: CGPoint,zoom: Double) -> CGPoint {
        CGPoint(x:center.x+CGFloat(p.x*zoom),y:center.y-CGFloat((side ? p.z : p.y)*zoom))
    }
    private func visibleObjects(center: CGPoint,origin: Vector,zoom: Double,size: CGSize) -> [MapItem] {
        model.objects.compactMap { b in
            guard let p = model.positions[b.id] else { return nil }
            if b.id != focus && b.id != selected, let host = b.parent,let h = model.positions[host],
               norm(p-h)*zoom < 12 { return nil }
            let pt = project(p-origin,center:center,zoom:zoom)
            guard pt.x.isFinite,pt.y.isFinite,pt.x >= -50,pt.y >= -50,pt.x <= size.width+50,pt.y <= size.height+50 else { return nil }
            return MapItem(body:b,point:pt)
        }
    }
    private func fly(to b: Catalog.Body) {
        focus = b.id; pan = .zero
        if let a = b.axis,a > 0 { scale = min(1e10,100/a) }
        else if b.category == "star" { scale = 3 }
        else if let a = b.a,a > 0 { scale = 90/a }
    }
    private func color(_ hex: String?) -> Color {
        guard let hex,hex.hasPrefix("#"),let v = UInt32(hex.dropFirst(),radix:16) else { return .white }
        return Color(red:Double((v>>16)&255)/255,green:Double((v>>8)&255)/255,blue:Double(v&255)/255)
    }
}

struct ObjectCatalog: View {
    let objects: [Catalog.Body]
    let choose: (Catalog.Body)->Void
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss
    private let categories = ["planet","dwarf","moon","star","exo","comet","craft","scope","meteor"]
    private let names = ["Планеты","Карликовые планеты","Спутники","Звёзды","Экзопланеты","Кометы","Аппараты","Телескопы","Метеоры"]
    var body: some View {
        NavigationStack {
            List {
                ForEach(categories.indices,id:\.self) { index in
                    let matches = objects.filter { $0.category == categories[index] && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.id.localizedCaseInsensitiveContains(search)) }
                    if !matches.isEmpty {
                        Section(names[index]) {
                            ForEach(matches) { b in
                                Button { choose(b) } label: {
                                    VStack(alignment:.leading) {
                                        Text(b.name).foregroundStyle(.primary)
                                        if let type = b.type { Text(type).font(.caption).foregroundStyle(.secondary) }
                                    }
                                }
                            }
                        }
                    }
                }
            }.searchable(text:$search,prompt:"Небесное тело")
                .navigationTitle("Каталог · \(objects.count)")
                .toolbar { Button("Готово") { dismiss() } }
        }
    }
}

struct BodyDetails: View {
    let object: Catalog.Body
    @ObservedObject var model: SolarModel
    @Environment(\.dismiss) private var dismiss
    private var surfaceColor: SIMD3<Float> {
        guard let h = object.color,h.hasPrefix("#"),let v = UInt32(h.dropFirst(),radix:16) else { return SIMD3(repeating:0.7) }
        return SIMD3(Float((v>>16)&255)/255,Float((v>>8)&255)/255,Float(v&255)/255)
    }
    var body: some View {
        NavigationStack {
            List {
                if object.category != "craft" && object.category != "scope" && object.category != "meteor" {
                    Section("Поверхность · Metal") {
                        BodyMetalView(id:object.id,input:model.surface(for:object),baseColor:surfaceColor)
                            .frame(height:300)
                            .listRowInsets(EdgeInsets())
                        Text(object.pulsarPeriod != nil ? "Измеренный период, условная геометрия и радиолучи." : "Исходная карта при наличии; иначе условная процедурная поверхность. Ориентация и направление света берутся из модели.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("Объект") {
                    Text(object.type ?? object.category)
                    Text(object.description ?? "")
                    Text(model.label(object.id))
                }
                Section("Параметры") {
                    if let r = object.radius { LabeledContent("Радиус",value:"\(r) км") }
                    if let p = object.period { LabeledContent("Орбита",value:"\(p) сут.") }
                    if let r = object.rotation { LabeledContent("Вращение",value:"\(r) сут.") }
                    if let p = object.pulsarPeriod { LabeledContent("Период",value:"\(p) с") }
                    if let m = object.massText { LabeledContent("Масса",value:m) }
                    if let t = object.temperature { LabeledContent("Оценка температуры",value:"\(t) K") }
                }
                if let p = model.positions[object.id] {
                    Section("ECLIPJ2000 · а.е.") {
                        Text("X: \(p.x,format:.number.precision(.significantDigits(12)))")
                        Text("Y: \(p.y,format:.number.precision(.significantDigits(12)))")
                        Text("Z: \(p.z,format:.number.precision(.significantDigits(12)))")
                    }.font(.caption.monospacedDigit())
                }
            }.navigationTitle(object.name).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Готово") { dismiss() } }
        }
    }
}

struct PhysicsSettings: View {
    @ObservedObject var model: SolarModel
    var body: some View {
        NavigationStack {
            Form {
                Section("Физика") {
                    Toggle("Релятивистская поправка 1PN",isOn:$model.relativistic)
                    Toggle("Адаптивный шаг Солнечной системы",isOn:$model.adaptive)
                    Toggle("Сплюснутость J2",isOn:$model.j2)
                    Text("Карта использует реальное время. Масштаб значков условный.").font(.caption)
                }
                Section("Математическая точность") {
                    LabeledContent("Каталог",value:"\(model.objects.count)")
                    LabeledContent("Координат",value:"\(model.positions.count)")
                    Text(model.status)
                    Text(model.diagnostics)
                    Text("TDB: \(AstronomicalTime.tdbDays(model.date),format:.number.precision(.fractionLength(9))) сут. от J2000")
                    Text("Проверка полной численной эквивалентности v205 ещё не завершена.").font(.caption).foregroundStyle(.secondary)
                }
                Section("О приложении") {
                    Text("Aphelion Native · перенос v205")
                    Text("Нативный SwiftUI. Metal-поверхности в карточках. Графика основной карты и остальные симуляции ещё не полностью перенесены.").font(.caption)
                }
            }.navigationTitle("Настройки")
        }
    }
}
