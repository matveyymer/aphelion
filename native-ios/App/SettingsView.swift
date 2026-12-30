import SwiftUI
import UIKit
import Metal

// Keep the landing page small; each settings category has its own screen.
struct PhysicsSettings:View {
    @ObservedObject var model:SolarModel
    @ObservedObject var liveActivities:EclipseActivityController
    let openEvent:(AstronomicalEvent)->Void
    let openSkyAR:()->Void
    @AppStorage(HolidayTreeState.enabledKey) private var holidayEnabled=true
    var body:some View {
        NavigationStack {
            List {
                Section("settings.group.personalization") {
                    NavigationLink { AppearanceSettings() } label:{SettingsRow("custom.title","paintpalette")}
                    NavigationLink { WallpaperSettings() } label:{SettingsRow("wallpaper.title","photo.on.rectangle")}
                    Toggle("holiday.enabled",isOn:$holidayEnabled)
                }.aphelionWallpaperRows()
                Section("settings.group.app") {
                    NavigationLink { InterfaceSettings() } label:{SettingsRow("Интерфейс","slider.horizontal.3")}
                    NavigationLink { LocalProfileSettings() } label:{SettingsRow("profile.title","person.crop.circle")}
                }.aphelionWallpaperRows()
                Section("settings.group.space") {
                    NavigationLink { GraphicsSettings() } label:{SettingsRow("Графика","sparkles")}
                    NavigationLink { PhysicsOptions(model:model) } label:{SettingsRow("Физика","atom")}
                    NavigationLink { AccuracyView(model:model) } label:{SettingsRow("Математическая точность","function")}
                    NavigationLink {
                        EclipseCalendarView(liveActivities:liveActivities,canOpen:!model.loading && !model.objects.isEmpty,openEvent:openEvent)
                    } label: {
                        SettingsRow("event.calendar.title","moon.stars")
                    }
                }.aphelionWallpaperRows()
                Section("settings.group.info") {
                    NavigationLink { AboutSettings(openSkyAR:openSkyAR) } label:{SettingsRow("О приложении","info.circle")}
                    NavigationLink { DiagnosticsSettings(model:model) } label:{SettingsRow("Диагностика","waveform.path.ecg")}
                }.aphelionWallpaperRows()
            }
            .aphelionWallpaper()
            .listStyle(.insetGrouped)
            .navigationTitle("Настройки")
        }
    }
}

private struct SettingsRow:View {
    let title,symbol:String
    init(_ title:String,_ symbol:String){self.title=title;self.symbol=symbol}
    var body:some View {
        Label(LocalizedStringKey(title),systemImage:symbol)
    }
}

private enum GraphicsCategory: CaseIterable, Hashable {
    case stars, orbits, markers, labels

    var title: String {
        switch self {
        case .stars: return "graphics.map.section.stars"
        case .orbits: return "graphics.map.section.orbits"
        case .markers: return "settings.graphics.markers"
        case .labels: return "settings.graphics.labels"
        }
    }

    var icon: String {
        switch self {
        case .stars: return "sparkles"
        case .orbits: return "circle.dotted"
        case .markers: return "mappin"
        case .labels: return "textformat"
        }
    }
}

private struct GraphicsSettings:View {
    @AppStorage(FirstLaunchPreferences.frameRateKey) private var fps=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    @AppStorage("graphics.orbits") private var orbits=true
    @AppStorage(MapGuideVisibility.preferenceKey) private var orbitBrightness=MapGuideVisibility.defaultBrightness
    @AppStorage("graphics.belts") private var belts=true
    @AppStorage(MapMarkerStyle.strictKey) private var strictScale=false
    @AppStorage("graphics.labels") private var labels=true
    @AppStorage(MapVisualTuning.key) private var mapTuning=Data()
    @AppStorage(MapEDR.preferenceKey) private var mapHDR=false
    @AppStorage(MapOrbitCamera.preferenceKey) private var perspectiveMap=false
    @State private var confirmReset=false

    var body:some View {
        Form {
            Group {
                Section {
                    Picker("Частота кадров",selection:$fps) {
                        Text("30 FPS").tag(30)
                        Text("60 FPS").tag(60)
                    }
                    Picker("Предел текстур карты",selection:$textureLimit) {
                        Text("1K").tag(1024)
                        Text("2K").tag(2048)
                        Text("4K").tag(4096)
                    }
                    Toggle("graphics.map.hdr",isOn:$mapHDR)
                } header: {
                    Text("Качество")
                } footer: {
                    Text("graphics.map.hdr.note")
                }
                Section("settings.graphics.map") {
                    Picker("map.camera.mode",selection:$perspectiveMap) {
                        Text("2D").tag(false)
                        Text("3D").tag(true)
                    }
                    .pickerStyle(.segmented)
                    if perspectiveMap {
                        Text("map.camera.hint").font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(GraphicsCategory.allCases,id:\.self) { category in
                        NavigationLink {
                            MapGraphicsSettings(category:category)
                        } label: {
                            SettingsRow(category.title,category.icon)
                        }
                    }
                }
                Section {
                    Button("Сбросить настройки графики",role:.destructive) { confirmReset=true }
                }
            }.aphelionWallpaperRows()
        }
        .aphelionWallpaper()
        .navigationTitle("Графика").navigationBarTitleDisplayMode(.inline)
        .onAppear { if ![1024,2048,4096].contains(textureLimit) { textureLimit=4096 } }
        .confirmationDialog("Сбросить настройки графики",isPresented:$confirmReset,titleVisibility:.visible) {
            Button("settings.graphics.restore",role:.destructive,action:resetGraphics)
            Button("settings.cancel",role:.cancel) {}
        } message: {
            Text("settings.graphics.resetNote")
        }
    }

    private func resetGraphics() {
        strictScale=false;fps=30;textureLimit=2048;orbits=true;belts=true;labels=true
        orbitBrightness=MapGuideVisibility.defaultBrightness
        mapTuning=Data()
        mapHDR=false
        perspectiveMap=false
    }
}

private struct MapGraphicsSettings: View {
    let category: GraphicsCategory
    @AppStorage("graphics.orbits") private var orbits=true
    @AppStorage(MapGuideVisibility.preferenceKey) private var orbitBrightness=MapGuideVisibility.defaultBrightness
    @AppStorage("graphics.belts") private var belts=true
    @AppStorage(MapMarkerStyle.strictKey) private var strictScale=false
    @AppStorage("graphics.labels") private var labels=true
    @AppStorage(MapVisualTuning.key) private var mapTuning=Data()

    var body: some View {
        Form {
            Group {
                switch category {
                case .stars:
                    Section {
                        mapSlider(.glow)
                        mapSlider(.glowSize)
                        mapSlider(.rays)
                        mapSlider(.starColor)
                    }
                case .orbits:
                    Section("Орбиты") {
                        Toggle("Орбиты",isOn:$orbits)
                        VStack(alignment:.leading,spacing:6) {
                            LabeledContent {
                                Text(orbitBrightness,format:.percent.precision(.fractionLength(0)))
                            } label: { Text("graphics.orbitBrightness") }
                            Slider(value:$orbitBrightness,in:MapGuideVisibility.brightnessRange,step:0.05)
                                .accessibilityLabel(Text("graphics.orbitBrightness"))
                        }.disabled(!orbits)
                        mapSlider(.orbitWidth).disabled(!orbits)
                    }
                    Section("Пояса") {
                        Toggle("Пояса",isOn:$belts)
                        mapSlider(.beltLight).disabled(!belts)
                        mapSlider(.beltSize).disabled(!belts)
                    }
                case .markers:
                    Section {
                        mapSlider(.markerLight)
                        mapSlider(.telescopeLight)
                        mapSlider(.meteorLight)
                        mapSlider(.markerSize)
                        Toggle("graphics.strictPlanetScale",isOn:$strictScale)
                        mapSlider(.planetGuide).disabled(strictScale)
                        mapSlider(.distanceFade)
                    }
                case .labels:
                    Section {
                        Toggle("Подписи объектов",isOn:$labels)
                        mapSlider(.labelOpacity).disabled(!labels)
                        mapSlider(.labelSize).disabled(!labels)
                        mapSlider(.labelDensity).disabled(!labels)
                    }
                }
            }.aphelionWallpaperRows()
        }
        .aphelionWallpaper()
        .navigationTitle(LocalizedStringKey(category.title))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func mapSlider(_ control:MapVisualTuning.Control)->some View {
        let title=LocalizedStringKey(control.key)
        let value=Binding(get:{MapVisualTuning(data:mapTuning).value(control)},set:{ next in
            var tuning=MapVisualTuning(data:mapTuning)
            tuning.set(control,to:next)
            mapTuning=tuning.data
        })
        return VStack(alignment:.leading,spacing:6) {
            LabeledContent {
                Text(value.wrappedValue,format:.percent.precision(.fractionLength(0)))
            } label: { Text(title) }
            Slider(value:value,in:control.range,step:0.05)
                .accessibilityLabel(Text(title))
        }
    }
}

private struct InterfaceSettings:View {
    @AppStorage(FirstLaunchPreferences.languageKey) private var language="ru"
    @AppStorage(NativeHaptics.settingKey) private var haptics=true
    var body:some View {
        Form {
            Group {
                Picker("Язык",selection:$language) {
                    Text("Русский").tag("ru")
                    Text("English").tag("en")
                }
                Section {
                    Toggle("haptics.toggle",isOn:$haptics)
                        .onChange(of:haptics) { _,enabled in NativeHaptics.preview(isEnabled:enabled) }
                    Button {
                        NativeHaptics.preview(isEnabled:haptics)
                    } label: {
                        Label("haptics.test",systemImage:"waveform.path")
                    }
                    .disabled(!haptics)
                }
            }.aphelionWallpaperRows()
        }.aphelionWallpaper().navigationTitle("Интерфейс").navigationBarTitleDisplayMode(.inline)
    }
}

private struct PhysicsOptions:View {
    @ObservedObject var model:SolarModel
    var body:some View {
        Form {
            Group {
                Section {
                    Toggle("Релятивистская поправка 1PN",isOn:$model.relativistic)
                    Toggle("Адаптивный шаг Солнечной системы",isOn:$model.adaptive)
                    Toggle("Сплюснутость J2",isOn:$model.j2)
                }
                Section {
                    Button("Восстановить параметры физики"){
                        model.relativistic=true;model.adaptive=true;model.j2=true
                    }
                }
            }.aphelionWallpaperRows()
        }.aphelionWallpaper().navigationTitle("Физика").navigationBarTitleDisplayMode(.inline)
    }
}

private struct DiagnosticsSettings:View {
    @ObservedObject var model:SolarModel
    @State private var copied=false
    @AppStorage(MapFrameMeter.settingKey) private var showFrameMeter=false
    private let installed=InstalledAppVersion()
    private var gpu:String {MTLCreateSystemDefaultDevice()?.name ?? "—"}
    private var report:String {
        """
        Aphelion \(installed.displayVersion) (\(installed.build))
        Commit: \(installed.commit ?? "—")
        iOS \(UIDevice.current.systemVersion)
        GPU: \(gpu)
        Catalog: \(model.searchIndex.count) (main: \(model.objects.count); CNS5: \(model.searchIndex.count-model.objects.count))
        Positions: \(model.positions.count)
        Ephemerides: \(model.status)
        \(model.diagnostics)
        TDB J2000 + \(AstronomicalTime.tdbDays(model.date))
        1PN: \(model.relativistic); adaptive: \(model.adaptive); J2: \(model.j2)
        """
    }
    var body:some View {
        Form {
            Group {
                Section("Модель") {
                    LabeledContent("Каталог",value:model.searchIndex.count.formatted())
                    LabeledContent("CNS5",value:(model.searchIndex.count-model.objects.count).formatted())
                    LabeledContent("Координат",value:String(model.positions.count))
                    Text(LocalizedStringKey(model.status))
                    Text(model.diagnostics)
                    Text("TDB: \(AstronomicalTime.tdbDays(model.date),format:.number.precision(.fractionLength(9))) сут. от J2000").font(.caption.monospacedDigit())
                }
                Section("Устройство") {
                    LabeledContent("iOS",value:UIDevice.current.systemVersion)
                    LabeledContent("GPU",value:gpu)
                }
                Section {
                    Toggle("diagnostics.fps.toggle",isOn:$showFrameMeter)
                }
                Section {
                    Button {
                        UIPasteboard.general.string=report;copied=true
                    }label:{Label(copied ? "Скопировано":"Копировать",systemImage:"doc.on.doc")}
                }
            }.aphelionWallpaperRows()
        }.aphelionWallpaper().navigationTitle("Диагностика").navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutSettings:View {
    private let installed=InstalledAppVersion()
    let openSkyAR:()->Void
    @State private var code=""
    @State private var wrongCode=false
    @State private var easterEgg:AphelionEasterEgg?
    @FocusState private var codeFocused:Bool
    var body:some View {
        List {
            Group {
                Section {
                    VStack(spacing:8) {
                        Image("AboutIcon")
                            .resizable().scaledToFit().frame(width:76,height:76)
                            .clipShape(RoundedRectangle(cornerRadius:17))
                        Text("Aphelion").font(.title2.bold())
                    }.frame(maxWidth:.infinity).padding(.vertical,16)
                }
                Section {
                    NavigationLink {AppSourceCreditsView()} label: {
                        Label("credits.title",systemImage:"books.vertical")
                    }
                    LabeledContent("settings.installed-version",value:installed.displayVersion)
                }
                Section("Технологии") {
                    LabeledContent("Интерфейс",value:"SwiftUI")
                    LabeledContent("Графика",value:"Metal")
                    LabeledContent("Физика",value:"N-body · Float64")
                    LabeledContent("Эфемериды",value:"DE440s · Horizons")
                }
                Section {
                    TextField("skyAR.code",text:$code)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .focused($codeFocused)
                        .onChange(of:code) {_,_ in wrongCode=false}
                        .submitLabel(.go).onSubmit(submit)
                    Button("skyAR.activate",action:submit)
                        .disabled(code.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    if wrongCode { Text("skyAR.wrongCode").font(.footnote).foregroundStyle(.secondary) }
                } header: {
                    Text("settings.about.codes")
                } footer: {
                    Text("easter.codeHint")
                }
            }.aphelionWallpaperRows()
        }
        .aphelionWallpaper()
        .navigationTitle("О приложении").navigationBarTitleDisplayMode(.inline)
        .sheet(item:$easterEgg) { kind in
            AphelionEasterEggView(kind:kind)
        }
    }
    private func submit() {
        if let kind=AphelionEasterEgg.match(code) {
            codeFocused=false
            wrongCode=false
            code=""
            easterEgg=kind
        } else if SkyARFrame.accepts(code) {
            // Keep the old shortcut working, even though AR no longer needs a code.
            codeFocused=false
            wrongCode=false
            code=""
            openSkyAR()
        } else if !code.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
            wrongCode=true
        }
    }
}
