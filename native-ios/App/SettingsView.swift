import SwiftUI
import UIKit
import Metal

// Keep the landing page small; each settings category has its own screen.
struct PhysicsSettings:View {
    @ObservedObject var model:SolarModel
    @ObservedObject var liveActivities:EclipseActivityController
    let openEvent:(AstronomicalEvent)->Void
    let openSkyAR:()->Void
    var body:some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { LocalProfileSettings() } label:{SettingsRow("profile.title","person.crop.circle")}
                }
                Section {
                    NavigationLink { GraphicsSettings() } label:{SettingsRow("Графика","sparkles")}
                    NavigationLink { InterfaceSettings() } label:{SettingsRow("Интерфейс","slider.horizontal.3")}
                    NavigationLink { AppearanceSettings() } label:{SettingsRow("custom.title","paintpalette")}
                    NavigationLink { PhysicsOptions(model:model) } label:{SettingsRow("Физика","atom")}
                }
                Section {
                    NavigationLink { AccuracyView(model:model) } label:{SettingsRow("Математическая точность","function")}
                    NavigationLink {
                        EclipseCalendarView(liveActivities:liveActivities,canOpen:!model.loading && !model.objects.isEmpty,openEvent:openEvent)
                    } label: {
                        SettingsRow("event.calendar.title","moon.stars")
                    }
                }
                Section {
                    NavigationLink { DiagnosticsSettings(model:model) } label:{SettingsRow("Диагностика","waveform.path.ecg")}
                    NavigationLink { AboutSettings(openSkyAR:openSkyAR) } label:{SettingsRow("О приложении","info.circle")}
                }
            }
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

private struct GraphicsSettings:View {
    @AppStorage(FirstLaunchPreferences.frameRateKey) private var fps=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    @AppStorage("graphics.orbits") private var orbits=true
    @AppStorage(MapGuideVisibility.preferenceKey) private var orbitBrightness=MapGuideVisibility.defaultBrightness
    @AppStorage("graphics.belts") private var belts=true
    @AppStorage("graphics.labels") private var labels=true
    @AppStorage(MapVisualTuning.key) private var mapTuning=Data()
    @AppStorage(MapEDR.preferenceKey) private var mapHDR=false
    var body:some View {
        Form {
            Section {
                Toggle("graphics.map.hdr",isOn:$mapHDR)
            } footer: {
                Text("graphics.map.hdr.note")
            }
            Section("graphics.map.section.stars") {
                mapSlider(.glow)
                mapSlider(.glowSize)
                mapSlider(.rays)
                mapSlider(.starColor)
            }
            Section("graphics.map.section.orbits") {
                Toggle("Орбиты",isOn:$orbits)
                VStack(alignment:.leading,spacing:6) {
                    LabeledContent {
                        Text(orbitBrightness,format:.percent.precision(.fractionLength(0)))
                    } label: { Text("graphics.orbitBrightness") }
                    Slider(value:$orbitBrightness,in:MapGuideVisibility.brightnessRange,step:0.05)
                        .accessibilityLabel(Text("graphics.orbitBrightness"))
                }.disabled(!orbits)
                mapSlider(.orbitWidth).disabled(!orbits)
                Toggle("Пояса",isOn:$belts)
                mapSlider(.beltLight).disabled(!belts)
                mapSlider(.beltSize).disabled(!belts)
            }
            Section("graphics.map.section.markers") {
                mapSlider(.markerLight)
                mapSlider(.telescopeLight)
                mapSlider(.meteorLight)
                mapSlider(.markerSize)
                mapSlider(.planetGuide)
                mapSlider(.distanceFade)
                Toggle("Подписи объектов",isOn:$labels)
                mapSlider(.labelOpacity).disabled(!labels)
                mapSlider(.labelSize).disabled(!labels)
                mapSlider(.labelDensity).disabled(!labels)
            }
            Section {
                NavigationLink {
                    TextureCreditsView()
                } label: {
                    SettingsRow("Источники карт","globe")
                }
            } header: {
                Text("Текстуры планет")
            }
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
            }header:{
                Text("Качество")
            }
            Section {
                Button("Сбросить настройки графики") {
                    fps=30;textureLimit=2048;orbits=true;belts=true;labels=true
                    orbitBrightness=MapGuideVisibility.defaultBrightness
                    mapTuning=Data()
                    mapHDR=false
                }
            }
        }.navigationTitle("Графика").navigationBarTitleDisplayMode(.inline)
            .onAppear { if ![1024,2048,4096].contains(textureLimit) { textureLimit=4096 } }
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
    @AppStorage("intro.enabled") private var intro=true
    @AppStorage(NativeHaptics.settingKey) private var haptics=true
    var body:some View {
        Form {
            Picker("Язык",selection:$language) {
                Text("Русский").tag("ru")
                Text("English").tag("en")
            }
            Toggle("Вступительная анимация",isOn:$intro)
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
        }.navigationTitle("Интерфейс").navigationBarTitleDisplayMode(.inline)
    }
}

private struct PhysicsOptions:View {
    @ObservedObject var model:SolarModel
    var body:some View {
        Form {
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
        }.navigationTitle("Физика").navigationBarTitleDisplayMode(.inline)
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
        Catalog: \(model.objects.count)
        Positions: \(model.positions.count)
        Ephemerides: \(model.status)
        \(model.diagnostics)
        TDB J2000 + \(AstronomicalTime.tdbDays(model.date))
        1PN: \(model.relativistic); adaptive: \(model.adaptive); J2: \(model.j2)
        """
    }
    var body:some View {
        Form {
            Section("Модель") {
                LabeledContent("Каталог",value:String(model.objects.count))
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
        }.navigationTitle("Диагностика").navigationBarTitleDisplayMode(.inline)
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
            Section {
                VStack(spacing:8) {
                    Image("AboutIcon")
                        .resizable().scaledToFit().frame(width:76,height:76)
                        .clipShape(RoundedRectangle(cornerRadius:17))
                    Text("Aphelion").font(.title2.bold())
                }.frame(maxWidth:.infinity).padding(.vertical,16)
            }
            Section("Технологии") {
                LabeledContent("Интерфейс",value:"SwiftUI")
                LabeledContent("Графика",value:"Metal")
                LabeledContent("Физика",value:"N-body · Float64")
                LabeledContent("Эфемериды",value:"DE440s · Horizons")
            }
            Section {
                NavigationLink {AppSourceCreditsView()} label: {
                    Label("credits.title",systemImage:"books.vertical")
                }
                LabeledContent("settings.installed-version",value:installed.displayVersion)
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
            } footer: {
                Text("easter.codeHint")
            }
        }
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
