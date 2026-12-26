import SwiftUI
import UniformTypeIdentifiers

private struct DistanceAuditCSV:FileDocument {
    static let readableContentTypes:[UTType]=[.commaSeparatedText]
    let data:Data
    init(_ text:String) {data=Data(text.utf8)}
    init(configuration:ReadConfiguration) throws {
        guard let contents=configuration.file.regularFileContents else{throw CocoaError(.fileReadCorruptFile)}
        data=contents
    }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:data)
    }
}

struct DistanceAuditView:View {
    @ObservedObject var model:SolarModel
    @AppStorage(DistanceAuditRecord.storageKey) private var stored=Data()
    @State private var calculation: Task<Void, Never>?
    @State private var entries: [DistanceAuditRecord] = []
    @State private var unreadable = false
    @State private var export=false
    @State private var exported:DistanceAuditCSV?
    @State private var error=false
    @State private var clear=false

    var body:some View {
        let busy = calculation != nil || unreadable || model.loading || model.objects.isEmpty
        List {
            Group {
                Section {
                    Button("audit.capture",systemImage:"record.circle") {
                        if let record=model.distanceAuditSnapshot() {save([record])}
                        else {error=true}
                    }.disabled(busy)
                    Button("audit.series",systemImage:"calendar.badge.clock",action:startSeries)
                        .disabled(busy)
                    if calculation != nil {
                        HStack {
                            ProgressView("audit.calculating")
                            Spacer()
                            Button("settings.cancel", action: cancelSeries)
                        }
                    }
                } footer: {
                    Text("audit.method")
                }
                Section {
                    if unreadable {
                        Text("audit.unreadable").foregroundStyle(.secondary)
                    } else if entries.isEmpty {
                        Text("audit.empty").foregroundStyle(.secondary)
                    }
                    ForEach(entries) { item in
                        DisclosureGroup {
                            ForEach(item.rows) { row in
                                LabeledContent {
                                    HStack(spacing:4) {
                                        Text(row.distance,format:.number.precision(.fractionLength(2))).monospacedDigit()
                                        Text("audit.unit")
                                    }
                                } label: {
                                    pairName(row)
                                }
                            }
                            Text(verbatim:item.source).font(.caption).foregroundStyle(.secondary)
                        } label: {
                            VStack(alignment:.leading,spacing:3) {
                                Text(item.mode=="map" ? LocalizedStringKey("audit.map"):LocalizedStringKey("audit.forecast"))
                                Text(item.utc,format:.dateTime.day().month().year().hour().minute().second())
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(verbatim:"JD "+String(item.day+2_451_545)+" TDB")
                                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                    }
                } header: {
                    Text("audit.title")
                } footer: {
                    Text("audit.local")
                }
                if unreadable || !entries.isEmpty {
                    Section {
                        if !unreadable {
                            Button("audit.export",systemImage:"square.and.arrow.up") {
                                exported=DistanceAuditCSV(DistanceAuditRecord.csv(entries))
                                export=true
                            }
                        }
                        Button("audit.clear",systemImage:"trash",role:.destructive) {clear=true}
                    }
                }
            }.aphelionWallpaperRows()
        }.aphelionWallpaper()
        .navigationTitle("audit.title")
        .onChange(of: stored, initial: true) { _, data in
            do {
                entries = try DistanceAuditLog.read(data)
                unreadable = false
            } catch {
                entries = []
                unreadable = true
            }
        }
        .onDisappear(perform: cancelSeries)
        .fileExporter(isPresented:$export,document:exported,contentType:.commaSeparatedText,
                      defaultFilename:"Aphelion-distances") { result in
            if case .failure=result {error=true}
        }
        .alert("audit.failed",isPresented:$error) {Button("Готово",role:.cancel) {}}
        .confirmationDialog("audit.clear",isPresented:$clear,titleVisibility:.visible) {
            Button("audit.clear",role:.destructive) {
                cancelSeries()
                stored = Data()
            }
        }
    }

    private func pairName(_ row: DistanceAuditRecord.Row) -> Text {
        let origin = Text(LocalizedStringKey(model.body(row.origin)?.name ?? row.origin))
        let target = Text(LocalizedStringKey(model.body(row.target)?.name ?? row.target))
        return Text("\(origin) · \(target)")
    }

    private func startSeries() {
        guard calculation == nil else { return }
        calculation = Task { @MainActor in
            do {
                let samples = try await model.distanceAuditSeries()
                try Task.checkCancellation()
                save(samples)
            } catch {
                // A cancelled task may resume after a newer series has started.
                guard !Task.isCancelled else { return }
                self.error = true
            }
            calculation = nil
        }
    }

    private func cancelSeries() {
        calculation?.cancel()
        calculation = nil
    }

    private func save(_ fresh: [DistanceAuditRecord]) {
        do {
            stored = try DistanceAuditLog.adding(fresh, to: stored)
        } catch {
            self.error = true
        }
    }
}
