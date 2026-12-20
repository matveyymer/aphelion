import Foundation

/// Editorially curated mission media, not live imagery or render textures.
struct BodyGallery: Decodable {
    enum Kind: String, Decodable {
        case surface, processed, radar, clouds, hardware, launch, flight, illustration, archive
    }

    struct Entry: Decodable, Identifiable {
        let id: String
        let kind: Kind
        let titleRU: String
        let titleEN: String
        let credit: String
        let image: URL?
        let source: URL

        func title(in locale: Locale) -> String {
            locale.identifier.lowercased().split(whereSeparator: { $0 == "_" || $0 == "-" }).first == "ru" ? titleRU : titleEN
        }
    }

    let schema: Int
    let bodies: [String: [Entry]]

    func photos(for bodyID: String) -> [Entry] {
        bodies[bodyID] ?? []
    }

    static let bundled: Self? = {
        guard let file = Bundle.main.url(forResource: "body-gallery", withExtension: "json") else { return nil }
        return try? load(file)
    }()

    static func load(_ file: URL) throws -> Self {
        let gallery = try JSONDecoder().decode(Self.self, from: Data(contentsOf: file))
        guard gallery.schema == 1, !gallery.bodies.isEmpty else { throw LoadError.invalidManifest }
        for (id, entries) in gallery.bodies {
            guard !id.isEmpty, !entries.isEmpty, Set(entries.map(\.id)).count == entries.count else {
                throw LoadError.invalidManifest
            }
            for entry in entries {
                guard !entry.id.isEmpty, !entry.titleEN.isEmpty, !entry.titleRU.isEmpty, !entry.credit.isEmpty,
                      official(entry.source), entry.image.map(official) ?? (entry.kind == .archive),
                      entry.kind != .archive || entry.image == nil else { throw LoadError.invalidManifest }
            }
        }
        return gallery
    }

    private static func official(_ url: URL) -> Bool {
        guard url.scheme == "https", url.user == nil, url.password == nil, url.port == nil,
              let host = url.host?.lowercased() else { return false }
        return ["nasa.gov", "esa.int", "jaxa.jp", "gov.cn"].contains { host == $0 || host.hasSuffix("." + $0) }
    }

    enum LoadError: Error { case invalidManifest }
}
