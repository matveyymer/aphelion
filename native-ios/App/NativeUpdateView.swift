import SwiftUI
import Foundation
import Combine

struct NativeRelease:Decodable,Identifiable {
    let tag_name:String
    let html_url:URL
    let body:String?
    let draft,prerelease:Bool
    var id:String {tag_name}
    var build:Int? {
        guard tag_name.hasPrefix("native-") else{return nil}
        return Int(tag_name.dropFirst(7))
    }
}
@MainActor final class NativeUpdates:ObservableObject {
    @Published private(set) var release:NativeRelease?
    @Published private(set) var checking=false
    @Published private(set) var message=""
    static var installedBuild:Int {Int(Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "") ?? 0}
    func check() async {
        guard !checking else{return}
        checking=true;message=""
        defer{checking=false}
        do {
            var request=URLRequest(url:URL(string:"https://api.github.com/repos/matveyymer/aphelion/releases?per_page=100")!)
            request.timeoutInterval=15
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("application/vnd.github+json",forHTTPHeaderField:"Accept")
            let (data,response)=try await URLSession.shared.data(for:request)
            guard let http=response as? HTTPURLResponse,http.statusCode==200 else{throw URLError(.badServerResponse)}
            let releases=try JSONDecoder().decode([NativeRelease].self,from:data)
            let native=releases.filter{!$0.draft && !$0.prerelease && $0.build != nil}
            release=native.filter{($0.build ?? 0)>Self.installedBuild}.max{($0.build ?? 0)<($1.build ?? 0)}
            if release != nil {message="Доступна новая сборка."}
            else if native.isEmpty {message="Опубликованных нативных релизов пока нет."}
            else {message="Установлена актуальная опубликованная сборка."}
        } catch {
            message="Не удалось проверить GitHub: \(error.localizedDescription)"
        }
    }
}
struct NativeUpdateView:View {
    @ObservedObject var updates:NativeUpdates
    @AppStorage("native.update.auto") private var auto=true
    var body: some View {
        Form {
            Section("Версия") {
                LabeledContent("Установленная сборка",value:String(NativeUpdates.installedBuild))
                Toggle("Проверять при запуске",isOn:$auto)
                Button("Проверить обновления"){Task{await updates.check()}}.disabled(updates.checking)
                if updates.checking {ProgressView()}
                if !updates.message.isEmpty {Text(LocalizedStringKey(updates.message)).font(.caption)}
            }
            if let release=updates.release {
                Section("Новая сборка \(release.build ?? 0)") {
                    if let body=release.body,!body.isEmpty {Text(body).font(.caption)}
                    Link("Открыть релиз GitHub",destination:release.html_url)
                }
            }
            Section {
                Link("Сборки GitHub Actions",destination:URL(string:"https://github.com/matveyymer/aphelion/actions/workflows/native-swift.yml")!)
                Text("Скачайте IPA, подпишите и установите через используемый инструмент, например AltStore. Проверка не выполняет установку автоматически.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.navigationTitle("Обновления")
    }
}
