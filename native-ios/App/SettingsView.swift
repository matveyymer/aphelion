import SwiftUI
import UIKit
import Metal

// Keep the landing page small; each settings category has its own screen.
struct PhysicsSettings:View {
    @ObservedObject var model:SolarModel
    var body:some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { GraphicsSettings() } label:{SettingsRow("Графика","sparkles")}
                    NavigationLink { InterfaceSettings() } label:{SettingsRow("Интерфейс","slider.horizontal.3")}
                    NavigationLink { PhysicsOptions(model:model) } label:{SettingsRow("Физика","atom")}
                }
                Section {
                    NavigationLink { AccuracyView() } label:{SettingsRow("Математическая точность","function")}
                    NavigationLink { EclipseCalendarView() } label:{SettingsRow("Календарь затмений","moon.stars")}
                }
                Section {
                    NavigationLink { DiagnosticsSettings(model:model) } label:{SettingsRow("Диагностика","waveform.path.ecg")}
                    NavigationLink { AboutSettings() } label:{SettingsRow("О приложении","info.circle")}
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
        HStack(spacing:13) {
            Image(systemName:symbol)
                .font(.system(size:17,weight:.medium))
                .foregroundStyle(.cyan)
                .frame(width:32,height:32)
                .background(Color.cyan.opacity(0.1),in:RoundedRectangle(cornerRadius:8))
            Text(LocalizedStringKey(title))
        }.padding(.vertical,2)
    }
}

private struct GraphicsSettings:View {
    @AppStorage("graphics.fps") private var fps=30
    @AppStorage("graphics.textureLimit") private var textureLimit=2048
    @AppStorage("graphics.orbits") private var orbits=true
    @AppStorage("graphics.belts") private var belts=true
    var body:some View {
        Form {
            Section("Карта") {
                Toggle("Орбиты",isOn:$orbits)
                Toggle("Пояса",isOn:$belts)
            }
            Section("Качество") {
                Picker("Частота кадров",selection:$fps) {
                    Text("30 FPS").tag(30)
                    Text("60 FPS").tag(60)
                }
                Picker("Предел текстур карты",selection:$textureLimit) {
                    Text("1K").tag(1024)
                    Text("2K").tag(2048)
                    Text("4K").tag(4096)
                    Text("8K").tag(8192)
                }
            }footer:{
                Text("Используются оригинальные текстуры из комплекта; их фактическое разрешение может быть ниже выбранного предела.")
            }
            Section {
                Button("Сбросить настройки графики") {
                    fps=30;textureLimit=2048;orbits=true;belts=true
                }
            }
        }.navigationTitle("Графика").navigationBarTitleDisplayMode(.inline)
    }
}

private struct InterfaceSettings:View {
    @AppStorage("interface.language") private var language="ru"
    @AppStorage("intro.enabled") private var intro=true
    var body:some View {
        Form {
            Picker("Язык",selection:$language) {
                Text("Русский").tag("ru")
                Text("English").tag("en")
            }
            Toggle("Вступительная анимация",isOn:$intro)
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
            }footer:{
                Text("Все три параметра включены по умолчанию. Отключение меняет физическую модель или режим интегрирования.")
            }
            Section {
                Button("Восстановить параметры физики"){
                    model.relativistic=true;model.adaptive=true;model.j2=true
                }
            }footer:{
                Text("Карта использует реальное время. Ускорение времени недоступно.")
            }
        }.navigationTitle("Физика").navigationBarTitleDisplayMode(.inline)
    }
}

private struct DiagnosticsSettings:View {
    @ObservedObject var model:SolarModel
    @State private var copied=false
    private var gpu:String {MTLCreateSystemDefaultDevice()?.name ?? "—"}
    private var version:String {Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "—"}
    private var build:String {Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "—"}
    private var report:String {
        """
        Aphelion \(version) (\(build))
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
                LabeledContent("Версия",value:version)
                LabeledContent("Сборка",value:build)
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
    private var version:String {Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "—"}
    private var build:String {Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "—"}
    var body:some View {
        List {
            Section {
                VStack(spacing:8) {
                    Image("AboutIcon")
                        .resizable().scaledToFit().frame(width:76,height:76)
                        .clipShape(RoundedRectangle(cornerRadius:17))
                    Text("Aphelion").font(.title2.bold())
                    Text("\(version) (\(build))").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity).padding(.vertical,16)
            }
            Section("Технологии") {
                LabeledContent("Интерфейс",value:"SwiftUI")
                LabeledContent("Графика",value:"Metal")
                LabeledContent("Физика",value:"N-body · Float64")
                LabeledContent("Эфемериды",value:"DE440s · Horizons")
            }
            Section {
                Text("Нативный перенос v205. Пояса астероидов и Койпера — пробные частицы; облако Оорта и космологические симуляции являются иллюстративными моделями.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.navigationTitle("О приложении").navigationBarTitleDisplayMode(.inline)
    }
}
