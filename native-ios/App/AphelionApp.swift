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
    @Published var timeRate = 1.0
    private var engine: Universe?
    private var generation = 0
    private var lastWall = Date()
    private var surfaceCache:[String:SurfaceInput]=[:]
    private var tickTask: Task<Void,Never>?
    private var rotation = RotationModel()
    private var belts = Belts()
    private var orbitOblateness: [String:NBody.Oblateness] = [:]

    func start() async {
        guard engine == nil, !loading else { return }
        loading = true
        defer { loading = false }
        guard let build = Self.builder(day:AstronomicalTime.tdbDays(Date())) else {
            status = "Каталог не найден"; return
        }
        do {
            let result = try await Task.detached(priority:.userInitiated,operation:build).value
            lastWall = Date();date = Date()
            engine = result
            objects = result.catalog.objects
            orbitOblateness = Dictionary(uniqueKeysWithValues:result.subsystems.compactMap { s in
                s.engine.oblateness.map { (s.host,$0) }
            })
            status = result.source
            tick()
        } catch { status = "Ошибка запуска: \(error)" }
    }

    /// Returns a closure that loads resources and builds the universe for a TDB day, or nil without a catalog.
    private static func builder(day: Double) -> (@Sendable () throws -> Universe)? {
        guard let catalogURL = Bundle.main.url(forResource:"catalog",withExtension:"json") else { return nil }
        let ephemerisURL = Bundle.main.url(forResource:"de",withExtension:"json")
        let lunarURL = Bundle.main.url(forResource:"moon",withExtension:"bin")
        let craftURL = Bundle.main.url(forResource:"spacecraft",withExtension:"json")
        return {
            let catalog = try Catalog.load(catalogURL)
            let eph = ephemerisURL.flatMap { try? Ephemeris.load($0) }
            let lunar = lunarURL.flatMap { try? LunarEphemeris(url:$0) }
            let craft = craftURL.flatMap { try? SpacecraftEphemeris.load($0) }
            return try Universe.create(catalog:catalog,ephemeris:eph,lunar:lunar,craft:craft,day:day)
        }
    }

    /// Re-initializes the physical model at an arbitrary date (the integrator only moves forward).
    func jump(to newDate: Date) {
        guard !loading,let build = Self.builder(day:AstronomicalTime.tdbDays(newDate)) else { return }
        generation += 1
        let mine = generation
        tickTask?.cancel();tickTask = nil
        loading = true
        Task { [weak self] in
            do {
                let result = try await Task.detached(priority:.userInitiated,operation:build).value
                guard let self,self.generation == mine else { return }
                self.engine = result
                self.rotation = RotationModel();self.belts = Belts()
                self.surfaceCache.removeAll(keepingCapacity:true)
                self.date = newDate;self.lastWall = Date()
                self.status = result.source
                self.loading = false
                self.tick()
            } catch {
                guard let self,self.generation == mine else { return }
                self.status = "Ошибка запуска: \(error)"
                self.loading = false
            }
        }
    }

    func tick() {
        // Serialize integration in one detached worker. If a calculation takes
        // longer than one timer interval, the next step covers the elapsed wall
        // time instead of skipping physical time or blocking the UI.
        guard tickTask == nil,!loading,var u=engine else{return}
        let wall=Date()
        let targetDate=date.addingTimeInterval(max(0,wall.timeIntervalSince(lastWall))*max(0,timeRate))
        lastWall=wall
        let mine=generation
        let r=relativistic,a=adaptive,useJ2=j2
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
                guard let self,self.generation == mine else{return}
                self.engine=result.0;self.rotation=result.1;self.belts=result.2
                self.surfaceCache.removeAll(keepingCapacity:true)
                self.date=targetDate
                self.positions=result.0.positions
                self.beltPositions=result.2.positions
                self.liveOrbits=result.3
                let model=result.0
                self.diagnostics="\(model.solarIDs.count) тел в главной системе · \(model.stellarIDs.count) звёздных тел · \(model.subsystems.count) локальных систем"
                self.tickTask=nil
            } catch {
                guard let self,self.generation == mine else{return}
                self.status="Ошибка интеграции: \(error)"
                self.tickTask=nil
            }
        }
    }

    func surface(for object: Catalog.Body) -> SurfaceInput {
        if let cached=surfaceCache[object.id]{return cached}
        guard let u = engine else { return SurfaceInput() }
        let axis = rotation.axes[object.id] ?? Vector(0,0,1)
        let source = Illumination.direction(for:object.id,catalog:u.catalog,positions:u.positions) ?? Vector(1,0,0)
        let index = u.catalog.objects.firstIndex(where:{$0.id == object.id}) ?? 0
        let phase = (Double(index+1)*2.399963).truncatingRemainder(dividingBy:6.2832)
        let utcDays = (date.timeIntervalSince1970-946728000)/86400
        let spin = object.rotation.flatMap { $0 == 0 ? nil : OrbitalElements.wrap(2*Double.pi*utcDays/$0) } ?? 0
        let result=SurfaceInput(axis:axis,light:source,spin:spin+phase,period:object.pulsarPeriod ?? 0,
                            radio:object.pulsarRadio ?? false,emissive:object.id == "sun" || object.category == "star",
                            lighting:SurfaceGeometry.lighting(for:object.id,catalog:u.catalog,positions:u.positions),
                            parentDirection:object.parent.flatMap { id in
                                guard let p=u.positions[object.id],let q=u.positions[id] else{return nil}
                                return RotationModel.unit(q-p)
                            })
        surfaceCache[object.id]=result
        return result
    }
    func label(_ id: String) -> String { engine?.modelLabel(for:id) ?? "Нет расчёта" }
    func distance(_ id: String, from origin: String = "sun") -> Double? {
        guard let a = positions[id],let b = positions[origin] else { return nil }
        return norm(a-b)
    }
}

enum MainPage:Hashable {case space,simulations,music,settings}

@MainActor final class MapCamera:ObservableObject {
    @Published var scale=5.0
    @Published var side=false
    @Published var selected="sun"
    @Published var focus="sun"
    @Published var pan:CGSize = .zero
    func move(_ delta:CGSize) {
        pan.width += delta.width;pan.height += delta.height
    }
    func zoom(by factor:CGFloat,from old:CGPoint,to new:CGPoint,size:CGSize) {
        guard factor.isFinite,factor>0 else{return}
        let next=min(1e10,max(1e-8,scale*Double(factor)))
        let ratio=CGFloat(next/scale),cx=size.width/2,cy=size.height/2
        // Preserve the world point beneath the moving pinch centroid.
        pan=CGSize(width:new.x-cx-(old.x-cx-pan.width)*ratio,
                   height:new.y-cy-(old.y-cy-pan.height)*ratio)
        scale=next
    }
    func home() {focus="sun";selected="sun";scale=5;pan = .zero}
    func fly(to b:Catalog.Body) {
        selected=b.id;focus=b.id;pan = .zero
        if let r=b.radius,r>0.1 {scale=min(1e10,72*149597870.7/r)}
        else if let a=b.axis,a>0 {scale=min(1e10,100/a)}
        else if let a=b.a,a>0 {scale=min(1e10,90/a)}
        else {scale=5}
    }
    func system(of b:Catalog.Body,objects:[Catalog.Body]) {
        focus=b.parent ?? b.id;pan = .zero
        let children=objects.filter{$0.parent==focus}
        let outer=children.compactMap{$0.axis ?? $0.a}.max() ?? 0
        scale=outer>0 ? min(1e10,max(1e-8,130/outer)):5
    }
}

struct RootView: View {
    @StateObject private var model=SolarModel()
    @StateObject private var music=NativeMusic()
    @StateObject private var camera=MapCamera()
    @AppStorage("intro.enabled") private var introEnabled=true
    @State private var introVisible=true
    @State private var page:MainPage = .space
    @State private var search=false
    @State private var hideUI=false
    private let timer=Timer.publish(every:1,on:.main,in:.common).autoconnect()

    var body:some View {
        TabView(selection:$page) {
            SolarMap(model:model,camera:camera,hideUI:$hideUI,showSearch:{search=true})
                .tabItem{Label("Космос",systemImage:"globe.americas")}
                .tag(MainPage.space)
            SimulationMenu()
                .tabItem{Label("Симуляции",systemImage:"sparkles")}
                .tag(MainPage.simulations)
            NativeMusicView(music:music)
                .tabItem{Label("Музыка",systemImage:"music.note")}
                .tag(MainPage.music)
            PhysicsSettings(model:model)
                .tabItem{Label("Настройки",systemImage:"gearshape")}
                .tag(MainPage.settings)
        }
        .sheet(isPresented:$search) {
            ObjectCatalog(objects:model.objects){body in
                camera.fly(to:body);page = .space;search=false
            }
        }
        .overlay {
            if introEnabled && introVisible {
                IntroView {withAnimation(.easeOut(duration:0.25)){introVisible=false}}
                    .transition(.opacity).zIndex(100)
            }
        }
        .task{await model.start()}
        .onReceive(timer){_ in model.tick()}
    }
}

struct SolarMap: View {
    @ObservedObject var model: SolarModel
    @ObservedObject var camera: MapCamera
    @Binding var hideUI:Bool
    let showSearch:()->Void
    @AppStorage("graphics.orbits") private var showOrbits=true
    @AppStorage("graphics.belts") private var showBelts=true
    @AppStorage("graphics.fps") private var mapFPS=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    @State private var showDetails=false
    @State private var showTrip=false
    @State private var showDate=false
    @State private var showEclipses=false
    @State private var tour:Task<Void,Never>?
    @State private var orbitPaths:[[Vector]]=[]
    private var current:Catalog.Body? {model.objects.first{$0.id==camera.selected}}
    var body:some View {
        NavigationStack {
            map
                .ignoresSafeArea(.container,edges:.all)
                .navigationTitle(LocalizedStringKey(current?.name ?? "Космос"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.topBarLeading) {
                        Menu {
                            Button("Поиск",systemImage:"magnifyingglass",action:showSearch)
                            Divider()
                            Button("Вся система",systemImage:"scope"){camera.home()}
                            Button("Вид сверху",systemImage:"arrow.down.to.line"){camera.side=false}
                            Button("Вид сбоку",systemImage:"arrow.right.to.line"){camera.side=true}
                            Divider()
                            Menu {
                                Picker("Скорость времени",selection:$model.timeRate) {
                                    Text("×1 (реальное время)").tag(1.0)
                                    Text("1 мин/с").tag(60.0)
                                    Text("1 час/с").tag(3600.0)
                                    Text("1 сутки/с").tag(86400.0)
                                    Text("7 суток/с").tag(604800.0)
                                }
                            } label: { Label("Скорость времени",systemImage:"speedometer") }
                            Button("Дата и время",systemImage:"calendar"){showDate=true}
                            Button("Сколько лететь",systemImage:"airplane"){showTrip=true}
                            Button("Календарь затмений",systemImage:"moon.stars"){showEclipses=true}
                            Button(LocalizedStringKey(tour == nil ? "Экскурсия":"Остановить экскурсию"),systemImage:tour == nil ? "play.circle":"stop.circle"){toggleTour()}
                            Button("Скрыть интерфейс",systemImage:"eye.slash"){stopTour();hideUI=true}
                            if let current {
                                Divider()
                                Button("К объекту",systemImage:"location.fill"){camera.fly(to:current)}
                                Button("Система",systemImage:"circle.dotted"){camera.system(of:current,objects:model.objects)}
                            }
                        }label:{Image(systemName:"ellipsis")}
                        .accessibilityLabel(Text("Меню"))
                    }
                    ToolbarItem(placement:.topBarTrailing) {
                        Button {
                            if let current{camera.fly(to:current)}
                        }label:{Image(systemName:"location.fill")}
                        .disabled(current==nil)
                        .accessibilityLabel(Text("К объекту"))
                    }
                    ToolbarItem(placement:.topBarTrailing) {
                        Button{showDetails=true}label:{Image(systemName:"info.circle")}
                            .disabled(current==nil)
                            .accessibilityLabel(Text("Объект"))
                    }
                }
                .safeAreaInset(edge:.bottom,spacing:0) {
                    if !hideUI {
                        Text("\(model.date.formatted(.dateTime.year().month().day().hour().minute().second()))\(model.timeRate == 1 ? "":" · ×\(Int(model.timeRate))")")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(maxWidth:.infinity)
                            .padding(.vertical,4)
                            .background(.bar)
                            .allowsHitTesting(false)
                    }
                }
                .toolbar(hideUI ? .hidden:.visible,for:.navigationBar)
                .toolbar(hideUI ? .hidden:.visible,for:.tabBar)
                .statusBarHidden(hideUI)
                .overlay(alignment:.topTrailing) {
                    if hideUI {
                        Button { hideUI=false } label: { Image(systemName:"eye") }
                            .buttonStyle(.borderedProminent).buttonBorderShape(.circle).controlSize(.regular)
                            .padding(12)
                            .accessibilityLabel(Text("Показать интерфейс"))
                    }
                }
        }
        .sheet(isPresented:$showDetails){if let current{BodyDetails(object:current,model:model)}}
        .sheet(isPresented:$showDate){TimeJumpView(model:model)}
        .sheet(isPresented:$showTrip){TripCalculatorView(model:model)}
        .sheet(isPresented:$showEclipses){NavigationStack{EclipseCalendarView().toolbar{Button("Готово"){showEclipses=false}}}}
        .onDisappear{stopTour()}
        .task{orbitPaths=OrbitalElements.planets.map{$0.orbit(at:AstronomicalTime.tdbDays(Date()))}}
    }

    private func stopTour() { tour?.cancel();tour=nil }
    private func toggleTour() {
        if tour != nil { stopTour();return }
        let stops = model.objects.filter { $0.id == "sun" || $0.category == "planet" }
        guard !stops.isEmpty else { return }
        tour = Task { @MainActor in
            while !Task.isCancelled {
                for body in stops {
                    if Task.isCancelled { return }
                    camera.fly(to:body)
                    try? await Task.sleep(nanoseconds:6_000_000_000)
                }
            }
        }
    }

    private var map: some View {
        GeometryReader { proxy in
            let center = CGPoint(x:proxy.size.width/2+camera.pan.width,y:proxy.size.height/2+camera.pan.height)
            let zoom = camera.scale
            let origin = model.positions[camera.focus] ?? .zero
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
                            Ephemeris.ids.contains(id) || id == camera.selected || visible.contains(id)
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
                },side:camera.side,fps:mapFPS,textureLimit:textureLimit).allowsHitTesting(false)
                Canvas { context,_ in
                    for item in displayed {
                        let r=item.radius
                        if ["craft","scope","meteor"].contains(item.body.category) {
                            context.fill(Path(ellipseIn:CGRect(x:item.point.x-2.5,y:item.point.y-2.5,width:5,height:5)),with:.color(color(item.body.color)))
                        }
                        if item.body.id == camera.selected && r<max(proxy.size.width,proxy.size.height) {
                            let marker=max(7,r+3)
                            context.stroke(Path(ellipseIn:CGRect(x:item.point.x-marker,y:item.point.y-marker,width:2*marker,height:2*marker)),with:.color(.white.opacity(0.65)),lineWidth:1)
                        }
                        if item.body.id == camera.selected || item.body.id == camera.focus || item.body.id == "sun" {
                            let label=Text(LocalizedStringKey(item.body.name)).font(.caption2).foregroundColor(.white)
                            context.draw(label,at:CGPoint(x:item.point.x,y:item.point.y+min(r+13,proxy.size.height/3)))
                        }
                    }
                }.allowsHitTesting(false)
                MapGestureSurface(
                    pan:{delta in stopTour();camera.move(delta)},
                    pinch:{old,new,factor,size in camera.zoom(by:factor,from:old,to:new,size:size)},
                    tap:{point in
                        let matches=displayed.filter {
                            hypot($0.point.x-point.x,$0.point.y-point.y)<=max(22,$0.radius)
                        }
                        if let item=matches.min(by:{
                            let x=hypot($0.point.x-point.x,$0.point.y-point.y)
                            let y=hypot($1.point.x-point.x,$1.point.y-point.y)
                            if abs(x-y)<1{return $0.depth>$1.depth}
                            return x<y
                        }){camera.selected=item.body.id}
                    },
                    doubleTap:{point,size in camera.zoom(by:2,from:point,to:point,size:size)})
                if model.loading { ProgressView("Расчёт начального состояния…").allowsHitTesting(false) }
            }
            .frame(width:proxy.size.width,height:proxy.size.height)
            .clipped()
        }
    }

    private struct MapItem { let body: Catalog.Body; let point: CGPoint; let radius: CGFloat; let depth: Double }
    private func project(_ p: Vector,center: CGPoint,zoom: Double) -> CGPoint {
        CGPoint(x:center.x+CGFloat(p.x*zoom),y:center.y-CGFloat((camera.side ? p.z : p.y)*zoom))
    }
    private func visibleObjects(center: CGPoint,origin: Vector,zoom: Double,size: CGSize) -> [MapItem] {
        model.objects.compactMap { b in
            guard let p = model.positions[b.id] else { return nil }
            if b.id != camera.focus && b.id != camera.selected, let host = b.parent,let h = model.positions[host],
               norm(p-h)*zoom < 12 { return nil }
            let pt = project(p-origin,center:center,zoom:zoom)
            let physical = (b.radius ?? 0)/149597870.7*zoom
            let radius = CGFloat(min(1e8,max(b.id == "sun" ? 4 : 2,physical)))
            let halo=CGFloat(SurfaceGeometry.atmosphere[b.id]?.w ?? 0)
            let shape=CGFloat(SurfaceGeometry.elongation[b.id] ?? 1)
            let extent = radius*(b.id == "saturn" ? 2.2 : b.pulsarPeriod != nil ? 7 : shape*(1+halo))
            guard pt.x.isFinite,pt.y.isFinite,pt.x+extent >= 0,pt.y+extent >= 0,pt.x-extent <= size.width,pt.y-extent <= size.height else { return nil }
            return MapItem(body:b,point:pt,radius:radius,depth:camera.side ? -(p.y-origin.y) : p.z-origin.z)
        }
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
                    Text(LocalizedStringKey(object.type ?? object.category))
                    Text(object.description ?? "")
                    Text(LocalizedStringKey(model.label(object.id)))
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

