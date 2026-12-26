import SwiftUI

struct AccuracyView: View {
    let model:SolarModel
    @State private var results:[Accuracy.Result]=[]
    @State private var running=false
    @State private var error:String?
    static let groupOrder=["Время","Константы и математика","Законы сохранения","Релятивность","Вращение","DE440: остатки прогноза за год","Ресурсы"]
    private var groups:[String] {
        let present=Set(results.map(\.group))
        let ordered=AccuracyView.groupOrder.filter{present.contains($0)}
        return ordered+present.subtracting(ordered).sorted()
    }
    var body:some View {
        List {
            Group {
                Section {
                    NavigationLink {
                        DistanceAuditView(model:model)
                    } label: {
                        Label("audit.title",systemImage:"ruler")
                    }
                }
                Section {
                    Button(LocalizedStringKey(running ? "Проверяю…" : "Проверить заново")) {
                        running=true;error=nil;results=[]
                        Task {
                            do { results=try await Task.detached(priority:.userInitiated) { try Accuracy.run() }.value }
                            catch { self.error=String(describing:error) }
                            running=false
                        }
                    }.disabled(running)
                    if running { ProgressView("Численные тесты, включая интеграцию за 200 лет") }
                    if let error { Text(verbatim:error).foregroundStyle(.red) }
                    if !results.isEmpty { Text("Пройдено \(results.filter(\.passed).count) из \(results.count)") }
                }
                ForEach(groups,id:\.self) { g in
                  Section(LocalizedStringKey(g)) {
                    ForEach(results.filter{$0.group==g}) { r in
                        VStack(alignment:.leading,spacing:5) {
                            Label(LocalizedStringKey(r.id),systemImage:r.passed ? "checkmark.circle":"xmark.circle")
                                .foregroundStyle(r.passed ? Color.green:Color.red)
                            Text("Результат: \(r.measured.formatted(.number.precision(.significantDigits(10))))")
                            Text("Ожидание: \(String(r.expected)) · допуск: \(String(r.tolerance))")
                        }.font(.caption)
                    }
                  }
                }
                Text("Частичный перенос набора v205. Тесты не доказывают полное совпадение всех координат и визуализации.").font(.caption)
            }.aphelionWallpaperRows()
        }.aphelionWallpaper().navigationTitle("Математическая точность")
    }
}
