import SwiftUI

struct BodyDetails: View {
    @Environment(\.locale) private var cardLocale
    @State private var missionMedia:MissionMediaLink?
    @State private var surfaceLanding=false
    let object: Catalog.Body
    @ObservedObject var model: SolarModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage(WallpaperStore.enabledKey) private var wallpaperEnabled=false
    @AppStorage(WallpaperStore.revisionKey) private var wallpaperRevision=""
    private var hasWallpaper:Bool { wallpaperEnabled && !wallpaperRevision.isEmpty }
    private var canOrbitPreview: Bool {
        ["planet","dwarf","moon","exo","comet","star","nebula"].contains(object.category)
    }
    private var showsAccretionPair: Bool {
        object.id == V3101Binary.primary || object.id == V3101Binary.donor
    }
    private var surfaceColor: SIMD3<Float> {
        BodyColor.rgb(object.color) ?? SIMD3(repeating:0.7)
    }
    private var surfaceDisclosure: String {
        if object.category=="nebula" {return "nebula.model"}
        if object.mode=="nearby" {return "nearby.surfaceModel"}
        if object.pulsarPeriod != nil {
            return object.pulsarRadio == true
                ? "Измеренный радиопериод. Геометрия лучей и голубое свечение условны."
                : "Измеренный рентгеновский период. Тепловые пятна условны; радиолучи не показаны."
        }
        if object.category == "comet" {
            return object.id == "67p" ? "comet.appearance.67p" : "comet.appearance.nucleus"
        }
        if object.id == "earth" {return "surface.earth.disclosure"}
        if object.id == "triton" {
            return "surface.voyager-triton.disclosure"
        }
        if object.id == "pluto" || object.id == "charon" {
            return "surface.new-horizons.disclosure"
        }
        if object.category == "exo" {
            let appearance=ProceduralAppearance.make(for:object,fallback:surfaceColor,
                                    evidence:BodyEvidence.bundled?.bodies[object.id])
            if appearance.style == .terrestrialScenario {return "surface.exo.terrestrialScenario"}
            if object.radius == nil {return "card.exoplanet.illustrativeRadius"}
            return "Визуальная гипотеза по параметрам каталога, не снимок поверхности. Свет от родительской звезды."
        }
        if object.id == "sun" || object.category == "star" {
            return "Процедурная фотосфера. Цвет и зернистость оцениваются по спектральному классу, детали условны."
        }
        return "Исходная карта при наличии; иначе условная процедурная поверхность. Ориентация и направление света берутся из модели."
    }

    var body: some View {
        let setup=model.bodyOrbitSetup(object.id)
        NavigationStack {
            List {
                if showsAccretionPair {
                    Section("v3101.accretion") {
                        AccretionPairView().id(object.id).listRowInsets(EdgeInsets())
                        Text("v3101.disclosure")
                            .font(.caption).foregroundStyle(.secondary)
                    }.aphelionWallpaperRows()
                }
                if !surfaceLanding && !showsAccretionPair && BodySurfacePreview.supports(object) {
                    let surface=model.surface(for:object)
                    Section("card.appearance") {
                        BodySurfacePreview(id:object.id,input:surface,color:surfaceColor,
                                           canOrbit:canOrbitPreview,liveClock:object.category != "nebula" && !model.loading && model.timeRate>1,
                                           sampleSurface:{ wall in model.previewSurface(for:object,at:wall) },
                                           transparentBackground:true)
                            .id(object.id)
                            .frame(height:300)
                            .listRowInsets(EdgeInsets())
                            // The Metal layer and this row must both be transparent
                            // to reveal the wallpaper. Preserve the dark space canvas
                            // when no wallpaper is selected, including in light mode.
                            .listRowBackground(hasWallpaper ? Color.clear:Color.black)
                            .listRowSeparator(.hidden)
                        VStack(alignment:.leading,spacing:6) {
                            if canOrbitPreview {
                                Label("preview.drag",systemImage:"hand.draw").accessibilityHidden(true)
                            }
                            Text(LocalizedStringKey(surfaceDisclosure))
                            if object.category == "exo" {
                                Text(LocalizedStringKey(model.usesGeneratedPlanetArt(for:object.id) ? "surface.exo.aiGeneration" : "surface.exo.proceduralGeneration"))
                            }
                        }.font(.caption).foregroundStyle(.secondary)
                            .aphelionWallpaperRows()
                        if object.category != "nebula" {
                            SurfaceAttribution(bodyID:object.id,usesAtlas:surface.usesAtlas)
                                .aphelionWallpaperRows()
                        }
                    }
                }
                if SurfaceLandingProfile.supports(object) {
                    Section {
                        Button {
                            surfaceLanding=true
                        } label: {
                            Label(cardLocale.identifier.lowercased().hasPrefix("ru") ? "Спуститься на поверхность" : "Explore the surface",
                                  systemImage:"mountain.2.fill")
                        }
                        Text(verbatim:cardLocale.identifier.lowercased().hasPrefix("ru")
                             ? "Условная местность · интерактивная модель"
                             : "Illustrative terrain · interactive model")
                            .font(.caption).foregroundStyle(.secondary)
                    }.aphelionWallpaperRows()
                }
                Group {
                    Section("card.overview") {
                        if object.category == "exo" {
                            let record=BodyEvidence.bundled?.bodies[object.id]
                            let facts=ExoplanetCardFacts(body:object,record:record)
                            Text(LocalizedStringKey(record?.status == .candidate ? "catalog.candidate.title" : "card.exoplanet"))
                            LabeledContent {
                                Text(facts.type.typeTitle)
                            } label: {
                                Text("card.exoplanet.type")
                            }
                            if facts.type == .unknown,facts.visualModel != .unknown {
                                LabeledContent {
                                    Text(facts.visualModel.visualTitle)
                                } label: {
                                    Text("card.exoplanet.visual")
                                }
                            }
                            LabeledContent {
                                if let temperature=facts.equilibriumTemperatureK {
                                    Text(verbatim:temperature.formatted(.number.precision(.fractionLength(0...1)).locale(cardLocale))+" K")
                                } else {
                                    Text("card.exoplanet.noData")
                                }
                            } label: {
                                Text("card.exoplanet.temperature")
                            }
                        }
                        else { Text(LocalizedStringKey(object.type ?? object.category)) }
                        if object.category != "exo",object.pulsarPeriod == nil,
                           let description=object.description,!description.isEmpty {
                            Text(LocalizedStringKey(description)).font(.subheadline).foregroundStyle(.secondary)
                        }
                        VStack(alignment:.leading,spacing:3) {
                            Text("card.motionModel").font(.caption).foregroundStyle(.secondary)
                            Text(LocalizedStringKey(model.label(object.id)))
                        }.accessibilityElement(children:.combine)
                    }
                    if let nebula=NebulaCatalog.records[object.id] {
                        Section("nebula.observations") {
                            LabeledContent("nebula.distance") {
                                Text(nebula.distanceLY,format:.number.precision(.fractionLength(0))) + Text("nearby.ly")
                            }
                            LabeledContent("nebula.stars") {Text(LocalizedStringKey(nebula.stellarKey))}
                            if let previewURL=URL(string:nebula.imagePreview) {
                                AsyncImage(url:previewURL) { phase in
                                    switch phase {
                                    case .success(let photo):
                                        photo.resizable().scaledToFit()
                                            .frame(maxWidth:.infinity,maxHeight:260)
                                            .clipShape(.rect(cornerRadius:10))
                                            .accessibilityLabel(Text("nebula.nasaPhoto"))
                                    case .failure:
                                        Label("gallery.unavailable",systemImage:"photo")
                                            .font(.footnote).foregroundStyle(.secondary)
                                    default:
                                        ProgressView()
                                            .frame(maxWidth:.infinity,minHeight:90)
                                            .accessibilityLabel(Text("gallery.loading"))
                                    }
                                }
                            }
                            if let imageURL=URL(string:nebula.imagePage) {
                                Link(destination:imageURL) {Label("nebula.nasaPhoto",systemImage:"photo")}
                                Text(verbatim:nebula.credits).font(.caption).foregroundStyle(.secondary)
                            }
                            if let coordinateURL=URL(string:"https://simbad.cds.unistra.fr/simbad/sim-id?Ident=\(object.id)") {
                                Link("nebula.coordinates",destination:coordinateURL)
                            }
                        }
                    }
                    if object.mode=="nearby",let position=model.position(object.id) {
                        Section("nearby.source") {
                            LabeledContent("nearby.distance") {
                                Text(norm(position)/63241.077,format:.number.precision(.fractionLength(2))) + Text("nearby.ly")
                            }
                            Link("nearby.catalog",destination:URL(string:"https://doi.org/10.26093/cds/vizier.36700019")!)
                        }
                    }
                    Section {
                        if BodyGallery.bundled?.photos(for:object.id).isEmpty == false {
                            let galleryTitle:LocalizedStringKey = (object.category=="scope" || object.category=="craft")
                                ? "mission.media.hardware":"card.gallery"
                            NavigationLink {
                                List { BodyGallerySection(bodyID:object.id) }
                                    .navigationTitle(galleryTitle).navigationBarTitleDisplayMode(.inline)
                            } label: {
                                Label(galleryTitle,systemImage:"photo.on.rectangle")
                            }
                        }
                        NavigationLink {
                            BodyCalculationDetails(object:object,setup:setup,position:model.position(object.id))
                        } label: {
                            Label("card.calculation",systemImage:"function")
                        }
                    }
                    if let motion=model.missionMetrics(object.id) {
                        Section("missions.position") {
                            LabeledContent(LocalizedStringKey(motion.local ? "missions.speed.mercury" : "missions.speed.sun")) {
                                Text(motion.speed,format:.number.precision(.fractionLength(1...2))) + Text("missions.kms")
                            }
                            if let distance=motion.distance {
                                LabeledContent(LocalizedStringKey(motion.local ? "missions.distance.mercury" : "missions.distance.jupiter")) {
                                    Text(distance,format:.number.precision(.fractionLength(0))) + Text("missions.km")
                                }
                            }
                        }
                    }
                    MissionMediaSection(sources:MissionMediaLink.sources(for:object.id)) { missionMedia=$0 }
                    BodyEvidenceView(object:object,usesPublishedPeriod:setup?.circular != nil)
                }.aphelionWallpaperRows()
            }
            .aphelionWallpaper()
            .navigationTitle(LocalizedStringKey(object.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Готово") { dismiss() } }
        }
        .task(id:object.id) { await model.preparePlanetArt(for:object.id) }
        .fullScreenCover(item:$missionMedia) { source in
            MissionMediaBrowser(url:source.url)
        }
        .fullScreenCover(isPresented:$surfaceLanding) {
            if let profile=SurfaceLandingProfile.forBody(id:object.id) {
                SurfaceLandingView(object:object,profile:profile)
            }
        }
    }
}

private struct BodyCalculationDetails: View {
    let object:Catalog.Body
    let setup:Universe.BodyOrbitSetup?
    let position:Vector?
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            if let setup {
                Section("В расчёте орбиты") {
                    if let orbit = setup.circular {
                        LabeledContent("Начальный период, сут.", value: orbitNumber(orbit.period))
                        LabeledContent(orbit.eccentricity>0 ? "a (AU)" : "Начальный радиус, а.е.", value: orbitNumber(orbit.radius))
                        if let inclination=orbit.inclination {
                            LabeledContent("i (sky), °",value:orbitNumber(inclination))
                            if let node=orbit.nodeDegrees {
                                LabeledContent("Ω, °",value:orbitNumber(node))
                            }
                            Text(verbatim:!orbit.inclinationKnown ? "i, Ω: assumed model" : (orbit.nodeKnown ? "i, Ω: published" : "i: published; Ω: model"))
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            Text("Плоскость орбиты — условная; измеренное наклонение не подключено.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        LabeledContent("e (model)",value:orbitNumber(orbit.eccentricity))
                        if let observed=orbit.publishedEccentricity {
                            LabeledContent("e (published)",value:orbitNumber(observed))
                        }
                        if let limit=orbit.eccentricityUpperLimit {
                            LabeledContent("e (upper limit)",value:orbitNumber(limit))
                        }
                        if orbit.publishedCircularFit {
                            Text("В опубликованном решении эксцентриситет принят равным нулю; это не измерение нулевого эксцентриситета.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.usesCircularScenario {
                            Text("Круговая модель согласуется с наблюдениями; опубликованные оценки не считаются точными значениями.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.periapsisKnown && orbit.eccentricity>0 {
                            Text(verbatim:"ω: published").font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.eccentricity>0 {
                            Text(verbatim:"ω: model").font(.footnote).foregroundStyle(.secondary)
                        } else if orbit.publishedEccentricity == nil {
                            Text("Круговая орбита — начальное приближение модели.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        if let epoch=orbit.phaseEpochJD {
                            LabeledContent(orbit.conjunctionAnchor ? "JD₀ (conjunction)" : "JD₀ (epoch)",value:epoch.formatted(.number.precision(.fractionLength(4...6)).locale(locale)))
                            if orbit.earlierFitPhase {
                                Text("Фаза приближённая: опорная эпоха и фазовый угол из более раннего орбитального решения; остальные элементы из более позднего решения.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            } else {
                                Text(verbatim:orbit.independentlyFittedPhase ? "Phase: independent approximate fit to published RV observations" : "Phase: approximate propagation from published epoch")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        } else {
                            Text(verbatim:"Phase: illustrative")
                                .font(.footnote).foregroundStyle(.secondary)
                            if let longitude=orbit.pendingMeanLongitudeDeg {
                                LabeledContent("λ (published), °",value:orbitNumber(longitude))
                                Text("Опорная эпоха средней долготы пока не подтверждена; значение не используется для начальной фазы.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            if let pending=orbit.pendingEpochJD {
                                LabeledContent("JD (published)",value:pending.formatted(.number.precision(.fractionLength(4...6)).locale(locale)))
                                Text("Соглашение об отсчёте фазы круговой орбиты пока не проверено; эпоха не используется в расчёте.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    } else if object.category == "exo" {
                        Text("Для начальной орбиты используются параметры исходной модели.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    LabeledContent("GM в расчёте, км³/с²", value: orbitNumber(setup.gmKm3S2))
                    if setup.minimumMass {
                        Text("Используется нижняя оценка массы, а не измеренная полная масса.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else if setup.gmKm3S2 == 0 {
                        Text("Пробное тело: движется под действием гравитации, но само её не создаёт в модели.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Параметры исходного каталога") {
                if !["craft","scope","meteor"].contains(object.category), let r = object.radius {
                    LabeledContent("Радиус",value:"\(r) км")
                }
                if let p = object.period { LabeledContent("Период в каталоге, сут.", value: orbitNumber(p)) }
                if let r = object.rotation { LabeledContent("Вращение",value:"\(r) сут.") }
                if let p = object.pulsarPeriod { LabeledContent("Период",value:"\(p) с") }
                if let m = object.massText { LabeledContent("Масса",value:m) }
                if let t = object.temperature { LabeledContent("Оценка температуры",value:"\(t) K") }
            }
            if let p=position {
                Section("ECLIPJ2000 · а.е.") {
                    Text("X: \(p.x,format:.number.precision(.significantDigits(12)))")
                    Text("Y: \(p.y,format:.number.precision(.significantDigits(12)))")
                    Text("Z: \(p.z,format:.number.precision(.significantDigits(12)))")
                }.font(.caption.monospacedDigit())
            }
        }
        .navigationTitle("card.calculation").navigationBarTitleDisplayMode(.inline)
    }

    private func orbitNumber(_ value:Double)->String {
        BodyEvidencePresentation(locale:locale).compact(value)
    }
}

private extension ExoplanetCardFacts.Family {
    // Use explicit keys: interpolating a LocalizedStringKey creates a format key.
    var typeTitle: LocalizedStringKey {
        switch self {
        case .rocky: return "card.exoplanet.type.rocky"
        case .subNeptune: return "card.exoplanet.type.subNeptune"
        case .neptune: return "card.exoplanet.type.neptune"
        case .gasGiant: return "card.exoplanet.type.gasGiant"
        case .unknown: return "card.exoplanet.type.unknown"
        }
    }

    var visualTitle: LocalizedStringKey {
        switch self {
        case .rocky: return "card.exoplanet.visual.rocky"
        case .subNeptune: return "card.exoplanet.visual.subNeptune"
        case .neptune: return "card.exoplanet.visual.neptune"
        case .gasGiant: return "card.exoplanet.visual.gasGiant"
        case .unknown: return "card.exoplanet.noData"
        }
    }
}
