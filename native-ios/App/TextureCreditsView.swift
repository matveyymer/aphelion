import SwiftUI

enum TextureCreditCatalog {
    private struct Atlas: Decodable {
        let textures: [Entry]
    }

    struct Entry: Decodable, Identifiable {
        let id: String
        let kind: String
        let source: URL
        let credit: String
        let license: String?
        let licenseURL: URL?
        let notes: String?

        var kindLabel: LocalizedStringKey {
            switch kind {
            case "observed": return "Карта по наблюдениям"
            case "composite": return "Комбинированная карта"
            default: return "Иллюстративная карта"
            }
        }
    }

    static let rows: [Entry] = {
        guard let url = Bundle.main.url(forResource: "texture-manifest", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let atlas = try? JSONDecoder().decode(Atlas.self, from: data) else { return [] }
        return atlas.textures
    }()


    static func entries(for id:String)->[Entry] {
        let ids:[String]
        switch id {
        case "earth": ids=["earth","earthnight"]
        case "pluto": ids=["pluto","plutorelief"]
        case "charon": ids=["charon","charonrelief"]
        case "triton": ids=["triton","tritonrelief"]
        default: ids=[id]
        }
        return ids.compactMap { id in rows.first{$0.id==id} }
    }
}

struct TextureCreditsView:View {
    var body:some View {
        List {
            if TextureCreditCatalog.rows.isEmpty {Text("Источники недоступны").foregroundStyle(.secondary)}
            ForEach(TextureCreditCatalog.rows) { entry in
                TextureCreditRow(entry:entry)
            }
            Section("credits.saturn.rings") {
                RingProfileCredit()
            }
        }
        .navigationTitle("Источники карт")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct TextureCreditRow:View {
    let entry:TextureCreditCatalog.Entry
    var body:some View {
        VStack(alignment:.leading,spacing:5) {
            Text(verbatim:entry.id).font(.headline)
            Text(entry.kindLabel).font(.subheadline)
            Text(verbatim:entry.credit).font(.footnote)
            if let notes=entry.notes {
                Text(verbatim:notes).font(.footnote).foregroundStyle(.secondary)
            }
            Link("Оригинальный источник",destination:entry.source)
            if let licenseURL=entry.licenseURL,let license=entry.license {
                Link(destination:licenseURL) { Text(verbatim:license) }.font(.caption)
            } else if let license=entry.license {
                Text(verbatim:license).font(.caption)
            }
        }
    }
}

private struct RingProfileCredit:View {
    var body:some View {
        VStack(alignment:.leading,spacing:4) {
            Text(verbatim:"NASA PDS Ring-Moon Systems Node · Cassini UVIS · Voyager UVS")
            Link("credits.cassini",destination:URL(string:"https://pds.nasa.gov/ds-view/pds/viewProfile.jsp?dsid=CO-SR-UVIS-2%2F4-OCC-V2.1")!)
            Link("credits.voyager",destination:URL(string:"https://opus.pds-rings.seti.org/holdings/volumes/VG_28xx/VG_2801/VG_2802/EASYDATA/KM005/")!)
        }
    }
}

struct SurfaceAttribution:View {
    let bodyID:String
    let usesAtlas:Bool

    var body:some View {
        let entries=usesAtlas ? TextureCreditCatalog.entries(for:bodyID):[]
        if entries.isEmpty && bodyID != "saturn" {
            Text("credits.procedural").font(.caption).foregroundStyle(.secondary)
        } else {
            NavigationLink {
                List {
                    ForEach(entries) { entry in
                        TextureCreditRow(entry:entry)
                    }
                    if bodyID=="saturn" {
                        Section("credits.saturn.rings") {RingProfileCredit()}
                    }
                }
                .navigationTitle("credits.surface").navigationBarTitleDisplayMode(.inline)
            } label: {
                VStack(alignment:.leading,spacing:4) {
                    Text("credits.surface")
                    ForEach(entries.prefix(1)) { entry in
                        Text(verbatim:entry.credit).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

struct AppSourceCreditsView:View {
    var body:some View {
        List {
            Section {
                contributor("Claude",role:"credits.claude.contribution")
                contributor("ChatGPT (OpenAI)",role:"credits.dot.contribution")
            } header: {
                Text("credits.contributors")
            } footer: {
                Text("credits.github.disclaimer")
            }
            Section {
                NavigationLink {TextureCreditsView()} label: {
                    Label("Источники карт",systemImage:"globe")
                }
            }
            Section("credits.simready.title") {
                Link("NVIDIA SimReady Assets",destination:URL(string:"https://huggingface.co/datasets/nvidia/simready-assets")!)
                ForEach(SimReadyCreditCatalog.entries) { entry in
                    Link(entry.asset,destination:entry.source)
                }
                Link("CC BY 4.0",destination:URL(string:"https://creativecommons.org/licenses/by/4.0/")!)
                Text("credits.simready.changes").font(.caption).foregroundStyle(.secondary)
                Text("credits.holiday.backgrounds").font(.caption).foregroundStyle(.secondary)
                Link("Poly Haven · Christmas Photo Studio 01 · Sergej Majboroda · CC0",destination:URL(string:"https://polyhaven.com/a/christmas_photo_studio_01")!)
                Link("Rob Tuytel · Poly Haven · Fir Sapling Medium · CC0",destination:URL(string:"https://polyhaven.com/a/fir_sapling_medium")!)
                Text("credits.holiday.fir").font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Link("NASA/JPL · DE440 — Park et al. (2021)",destination:URL(string:"https://ssd.jpl.nasa.gov/doc/de440_de441.html")!)
                Link("NASA/JPL · Horizons",destination:URL(string:"https://ssd.jpl.nasa.gov/horizons/")!)
                Link("NASA Exoplanet Archive · Caltech/IPAC",destination:URL(string:"https://exoplanetarchive.ipac.caltech.edu/")!)
                Link("CDS · SIMBAD",destination:URL(string:"https://simbad.cds.unistra.fr/simbad/")!)
                Link("ESA · Hipparcos (Johnson V)",destination:URL(string:"https://vizier.cfa.harvard.edu/cgi-bin/VizieR-3?-source=I%2F239")!)
                Link("credits.skySegmentation",destination:URL(string:"https://huggingface.co/melmass/skyseg-coreml")!)
                Text("credits.details").font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("credits.data")
            } footer: {
                Text("credits.endorsement")
            }
        }
        .navigationTitle("credits.title").navigationBarTitleDisplayMode(.inline)
    }

    private func contributor(_ name:String,role:LocalizedStringKey)->some View {
        VStack(alignment:.leading,spacing:4) {
            Text(verbatim:name).font(.headline)
            Text(role).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}


private enum SimReadyCreditCatalog {
    struct Entry:Decodable,Identifiable {
        let asset:String
        let source:URL
        var id:String { asset }
    }
    static let entries:[Entry] = {
        guard let url=Bundle.main.url(forResource:"simready-decor-credits",withExtension:"json",subdirectory:"Holiday"),
              let data=try? Data(contentsOf:url),
              let entries=try? JSONDecoder().decode([Entry].self,from:data) else { return [] }
        return entries
    }()
}
