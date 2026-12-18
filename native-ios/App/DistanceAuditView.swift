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
    @State private var running=false
    @State private var export=false
    @State private var exported:DistanceAuditCSV?
    @State private var error=false
    @State private var clear=false

    private var records:[DistanceAuditRecord] {
        (try? JSONDecoder().decode([DistanceAuditRecord].self,from:stored)) ?? []
    }

    var body:some View {
        let entries=records
        List {
            Section {
                Button("audit.capture",systemImage:"record.circle") {
                    if let record=model.distanceAuditSnapshot() {save([record])}
                    else {error=true}
                }.disabled(running || model.loading || model.objects.isEmpty)
                Button("audit.series",systemImage:"calendar.badge.clock") {
                    running=true
                    Task {
                        defer {running=false}
                        do {save(try await model.distanceAuditSeries())}
                        catch {self.error=true}
                    }
                }.disabled(running || model.loading || model.objects.isEmpty)
                if running {ProgressView("audit.calculating")}
            } footer: {
                Text("audit.method")
            }
            Section {
                if entries.isEmpty {Text("audit.empty").foregroundStyle(.secondary)}
                ForEach(entries) { item in
                    DisclosureGroup {
                        ForEach(item.rows) { row in
                            LabeledContent {
                                HStack(spacing:4) {
                                    Text(row.distance,format:.number.precision(.fractionLength(2))).monospacedDigit()
                                    Text("audit.unit")
                                }
                            } label: {
                                Text(pairName(row))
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
            if !entries.isEmpty {
                Section {
                    Button("audit.export",systemImage:"square.and.arrow.up") {
                        exported=DistanceAuditCSV(DistanceAuditRecord.csv(entries))
                        export=true
                    }
                    Button("audit.clear",systemImage:"trash",role:.destructive) {clear=true}
                }
            }
        }
        .navigationTitle("audit.title")
        .fileExporter(isPresented:$export,document:exported,contentType:.commaSeparatedText,
                      defaultFilename:"Aphelion-distances") { result in
            if case .failure=result {error=true}
        }
        .alert("audit.failed",isPresented:$error) {Button("Готово",role:.cancel) {}}
        .confirmationDialog("audit.clear",isPresented:$clear,titleVisibility:.visible) {
            Button("audit.clear",role:.destructive) {stored=Data()}
        }
    }

    private func pairName(_ row:DistanceAuditRecord.Row)->String {
        func name(_ id:String)->String {
            guard let body=model.objects.first(where:{$0.id==id}) else{return id}
            return body.name
        }
        return name(row.origin)+" · "+name(row.target)
    }

    private func save(_ fresh:[DistanceAuditRecord]) {
        let valid=fresh.filter{!$0.rows.isEmpty}
        guard !valid.isEmpty else{error=true;return}
        let result=Array((Array(valid.reversed())+records).prefix(DistanceAuditRecord.maximumRecords))
        if let data=try? JSONEncoder().encode(result) {stored=data}
        else {error=true}
    }
}
