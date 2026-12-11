import SwiftUI
import Combine

@main
struct AphelionNativeApp: App {
    @AppStorage("interface.language") private var language="ru"
    var body: some Scene {
        WindowGroup { RootView().preferredColorScheme(.dark).environment(\.locale,Locale(identifier:language)) }
    }
}

@MainActor final class SolarModel: ObservableObject {
    @Published private(set) var objects: [Catalog.Body] = []
    @Published private(set) var positions: [String:Vector] = [:]
    @Published private(set) var beltPositions: [Vector] = []
    @Published private(set) var liveOrbits: [String:[Vector]] = [:]
    @Published private(set) var status = "Загрузка эфемерид…"
    @Published private(set) var date = Date()
    @Published private(set) var diagnostics = ""
    @Published private(set) var loading = false
    @Published var relativistic = UserDefaults.standard.object(forKey:"physics.1pn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(relativistic,forKey:"physics.1pn") }
    }
    @Published var adaptive = UserDefaults.standard.object(forKey:"physics.adaptive") as? Bool ?? true {
        didSet { UserDefaults.standard.set(adaptive,forKey:"physics.adaptive") }
    }
    @Published var j2 = UserDefaults.standard.object(forKey:"physics.j2") as? Bool ?? true {
        didSet { UserDefaults.standard.set(j2,forKey:"physics.j2") }
    }
    private var engine: Universe?
    private var tickTask: Task<Void,Never>?
    private var rotation = RotationModel()
    private var belts = Belts()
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
        // Serialize integration in one detached worker. If a calculation takes
        // longer than one timer interval, the next step covers the elapsed wall
        // time instead of skipping physical time or blocking the UI.
        guard tickTask == nil,var u=engine else{return}
        let targetDate=Date(),r=relativistic,a=adaptive,useJ2=j2
        let oblateness=orbitOblateness
        var spin=rotation,particles=belts
        tickTask=Task { [weak self] in
            do {
                let result=try await Task.detached(priority:.userInitiated) {
                    u.solar.relativistic=r;u.solar.adaptive=a
                    for i in u.subsystems.indices {
                        u.subsystems[i].engine.relativistic=r
                        u.subsystems[i].engine.oblateness=useJ2 ? oblateness[u.subsystems[i].host]:nil
                    }
                    try u.advance(to:AstronomicalTime.tdbDays(targetDate))
                    spin.update(u)
                    particles.advance(to:u.day,solar:u.solar)
                    let paths=Dictionary(uniqueKeysWithValues:u.catalog.objects.compactMap { b in
                        u.orbit(for:b.id).map { (b.id,$0.points(count:180)) }
                    })
                    return (u,spin,particles,paths)
                }.value
                guard let self else{return}
                self.engine=result.0;self.rotation=result.1;self.belts=result.2
                self.date=targetDate
                self.positions=result.0.positions
                self.beltPositions=result.2.positions
                self.liveOrbits=result.3
                let model=result.0
                self.diagnostics="\(model.solarIDs.count) тел в главной системе · \(model.stellarIDs.count) звёздных тел · \(model.subsystems.count) локальных систем"
                self.tickTask=nil
            } catch {
                guard let self else{return}
                self.status="Ошибка интеграции: \(error)"
                self.engine=nil;self.tickTask=nil
            }
        }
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
                            radio:object.pulsarRadio ?? false,emissive:object.id == "sun" || object.category == "star",
                            lighting:SurfaceGeometry.lighting(for:object.id,catalog:u.catalog,positions:u.positions),
                            parentDirection:object.parent.flatMap { id in
                                guard let p=u.positions[object.id],let q=u.positions[id] else{return nil}
                                return RotationModel.unit(q-p)
                            })
    }
    func label(_ id: String) -> String { engine?.modelLabel(for:id) ?? "Нет расчёта" }
    func distance(_ id: String, from origin: String = "sun") -> Double? {
        guard let a = positions[id],let b = positions[origin] else { return nil }
        return norm(a-b)
    }
}

struct RootView: View {
    @StateObject private var model = SolarModel()
    @StateObject private var music = NativeMusic()
    @StateObject private var updates = NativeUpdates()
    @AppStorage("native.update.auto") private var autoUpdates=true
    @AppStorage("intro.enabled") private var introEnabled=true
    @State private var introVisible=true
    private let timer = Timer.publish(every:1,on:.main,in:.common).autoconnect()
    var body: some View {
        TabView {
            SolarMap(model:model).tabItem { Label("Космос",systemImage:"globe.americas") }
            SimulationMenu().tabItem { Label("Симуляции",systemImage:"sparkles") }
            NativeMusicView(music:music).tabItem { Label("Музыка",systemImage:"music.note") }
            PhysicsSettings(model:model,updates:updates).tabItem { Label("Настройки",systemImage:"gearshape") }
        }
        .overlay {
            if introEnabled && introVisible {
                IntroView { withAnimation(.easeOut(duration:0.25)) {introVisible=false} }
                    .transition(.opacity).zIndex(100)
            }
        }
        .task { await model.start() }
        .task { if autoUpdates {await updates.check()} }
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
    @State private var showBelts = true
    @AppStorage("graphics.fps") private var mapFPS=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    @State private var showCatalog = false
    @State private var showDetails = false
    @State private var orbitPaths: [[Vector]] = []

    private var current: Catalog.Body? { model.objects.first { $0.id == selected } }

    var body: some View {
        VStack(spacing:10) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text("Aphelion").font(.title.bold())
                    Text(LocalizedStringKey(model.status)).font(.caption).foregroundStyle(.cyan)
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
                        Text(LocalizedStringKey(b.name)).font(.headline)
                        Text(LocalizedStringKey(model.label(b.id))).font(.caption2).foregroundStyle(.secondary)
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
            HStack {
                Toggle("Орбиты",isOn:$showOrbits)
                Toggle("Пояса",isOn:$showBelts)
            }.font(.caption).padding(.horizontal)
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
                    if showBelts {
                        let particles = zoom < 0.08 ? Belts.population.oort : model.beltPositions
                        var dots = Path()
                        for p in particles {
                            let pt = project(p-origin,center:center,zoom:zoom)
                            if pt.x>=0,pt.y>=0,pt.x<=proxy.size.width,pt.y<=proxy.size.height {
                                dots.addRect(CGRect(x:pt.x,y:pt.y,width:1,height:1))
                            }
                        }
                        context.fill(dots,with:.color(.white.opacity(0.24)))
                    }
                    if showOrbits {
                        let visible = Set(displayed.map { $0.body.id })
                        let paths = model.liveOrbits.filter { id,_ in
                            Ephemeris.ids.contains(id) || id == selected || visible.contains(id)
                        }
                        for points in (paths.isEmpty ? orbitPaths : Array(paths.values)) {
                            var path = Path()
                            for (j,p) in points.enumerated() {
                                let pt = project(p-origin,center:center,zoom:zoom)
                                if j == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                            }
                            context.stroke(path,with:.color(.white.opacity(0.16)),lineWidth:0.65)
                        }
                    }
                }.allowsHitTesting(false)
                MapMetalView(surfaces:displayed.filter{$0.body.category != "craft" && $0.body.category != "scope" && $0.body.category != "meteor"}.map { item in
                    MapSurface(id:item.body.id,point:item.point,radius:item.radius,depth:item.depth,
                               input:model.surface(for:item.body),color:rgb(item.body.color))
                },side:side,fps:mapFPS,textureLimit:textureLimit).allowsHitTesting(false)
                ForEach(displayed.sorted(by:{$0.depth<$1.depth}),id:\.body.id) { item in
                    Button { selected = item.body.id } label: {
                        ZStack {
                            Color.clear
                            if ["craft","scope","meteor"].contains(item.body.category) {
                                Circle().fill(color(item.body.color)).frame(width:5,height:5)
                            }
                            if selected == item.body.id {
                                Circle().strokeBorder(.white.opacity(0.7),lineWidth:1)
                                    .frame(width:item.radius*2+5,height:item.radius*2+5)
                            }
                        }.frame(width:max(20,item.radius*2),height:max(20,item.radius*2))
                            .contentShape(Rectangle())
                            .overlay(alignment:.bottom) {
                                if selected == item.body.id || item.body.id == focus || item.body.id == "sun" {
                                    Text(LocalizedStringKey(item.body.name)).font(.caption2).fixedSize().offset(y:14).allowsHitTesting(false)
                                }
                            }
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

    private struct MapItem { let body: Catalog.Body; let point: CGPoint; let radius: CGFloat; let depth: Double }
    private func project(_ p: Vector,center: CGPoint,zoom: Double) -> CGPoint {
        CGPoint(x:center.x+CGFloat(p.x*zoom),y:center.y-CGFloat((side ? p.z : p.y)*zoom))
    }
    private func visibleObjects(center: CGPoint,origin: Vector,zoom: Double,size: CGSize) -> [MapItem] {
        model.objects.compactMap { b in
            guard let p = model.positions[b.id] else { return nil }
            if b.id != focus && b.id != selected, let host = b.parent,let h = model.positions[host],
               norm(p-h)*zoom < 12 { return nil }
            let pt = project(p-origin,center:center,zoom:zoom)
            let physical = (b.radius ?? 0)/149597870.7*zoom
            let radius = CGFloat(min(1e8,max(b.id == "sun" ? 4 : 2,physical)))
            let halo=CGFloat(SurfaceGeometry.atmosphere[b.id]?.w ?? 0)
            let shape=CGFloat(SurfaceGeometry.elongation[b.id] ?? 1)
            let extent = radius*(b.id == "saturn" ? 2.2 : b.pulsarPeriod != nil ? 7 : shape*(1+halo))
            guard pt.x.isFinite,pt.y.isFinite,pt.x+extent >= 0,pt.y+extent >= 0,pt.x-extent <= size.width,pt.y-extent <= size.height else { return nil }
            return MapItem(body:b,point:pt,radius:radius,depth:side ? -(p.y-origin.y) : p.z-origin.z)
        }
    }
    private func fly(to b: Catalog.Body) {
        focus = b.id; pan = .zero
        if let r = b.radius,r > 0.1 { scale = min(1e10,90*149597870.7/r) }
        else if let a = b.axis,a > 0 { scale = min(1e10,100/a) }
        else if let a = b.a,a > 0 { scale = 90/a }
    }
    private func rgb(_ hex: String?) -> SIMD3<Float> {
        guard let hex,hex.hasPrefix("#"),let v = UInt32(hex.dropFirst(),radix:16) else { return SIMD3(repeating:0.7) }
        return SIMD3(Float((v>>16)&255)/255,Float((v>>8)&255)/255,Float(v&255)/255)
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
                        Section(LocalizedStringKey(names[index])) {
                            ForEach(matches) { b in
                                Button { choose(b) } label: {
                                    VStack(alignment:.leading) {
                                        Text(LocalizedStringKey(b.name)).foregroundStyle(.primary)
                                        if let type = b.type { Text(LocalizedStringKey(type)).font(.caption).foregroundStyle(.secondary) }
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
                        Text(LocalizedStringKey(object.pulsarPeriod != nil ? "Измеренный период, условная геометрия и радиолучи." : "Исходная карта при наличии; иначе условная процедурная поверхность. Ориентация и направление света берутся из модели."))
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
            }.navigationTitle(LocalizedStringKey(object.name)).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Готово") { dismiss() } }
        }
    }
}

struct PhysicsSettings: View {
    @ObservedObject var model: SolarModel
    @ObservedObject var updates: NativeUpdates
    @AppStorage("interface.language") private var language="ru"
    @AppStorage("intro.enabled") private var introEnabled=true
    @AppStorage("graphics.fps") private var mapFPS=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    var body: some View {
        NavigationStack {
            Form {
                Section("Физика") {
                    Toggle("Релятивистская поправка 1PN",isOn:$model.relativistic)
                    Toggle("Адаптивный шаг Солнечной системы",isOn:$model.adaptive)
                    Toggle("Сплюснутость J2",isOn:$model.j2)
                    Text("Карта использует реальное время. Радиусы тел в масштабе карты, с минимальным размером меток.").font(.caption)
                }
                Section("Математическая точность") {
                    LabeledContent("Каталог",value:"\(model.objects.count)")
                    LabeledContent("Координат",value:"\(model.positions.count)")
                    Text(LocalizedStringKey(model.status))
                    Text(model.diagnostics)
                    Text("TDB: \(AstronomicalTime.tdbDays(model.date),format:.number.precision(.fractionLength(9))) сут. от J2000")
                    NavigationLink("Запустить самопроверку") { AccuracyView() }
                    Text("Проверка полной численной эквивалентности v205 ещё не завершена.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Астрономические события") {
                    NavigationLink("Календарь затмений") { EclipseCalendarView() }
                }
                Section("Графика") {
                    Picker("Частота кадров",selection:$mapFPS) {
                        Text("30 FPS").tag(30);Text("60 FPS").tag(60)
                    }
                    Picker("Предел текстур карты",selection:$textureLimit) {
                        Text("1K").tag(1024);Text("2K").tag(2048);Text("4K").tag(4096);Text("8K").tag(8192)
                    }
                    Text("Используются оригинальные текстуры из комплекта; их фактическое разрешение может быть ниже выбранного предела.").font(.caption)
                }
                Section("Интерфейс") {
                    Picker("Язык",selection:$language) {
                        Text("Русский").tag("ru");Text("English").tag("en")
                    }
                    Toggle("Вступительная анимация",isOn:$introEnabled)
                }
                Section("Обновления") {
                    NavigationLink("Обновления приложения") {NativeUpdateView(updates:updates)}
                    if updates.release != nil {Text("Доступна новая сборка").foregroundStyle(.cyan)}
                }
                Section("О приложении") {
                    Text("Aphelion Native · перенос v205")
                    Text("Нативный SwiftUI. Metal-поверхности на карте и в карточках. Пояса астероидов и Койпера — пробные частицы; облако Оорта условное.").font(.caption)
                }
            }.navigationTitle("Настройки")
        }
    }
}
