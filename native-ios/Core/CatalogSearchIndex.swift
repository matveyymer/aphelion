import Foundation

/// Index both display languages and published designations. A field separator
/// keeps a query from matching the end of a name plus the start of an ID.
struct CatalogSearchIndex {
    private struct Entry {
        let body: Catalog.Body
        let terms: String
    }
    private let main, nearby: [Entry]
    var count: Int { main.count + nearby.count }

    private static let aliases = [
        "betelgeuse":"Betelgeuse Alpha Orionis α Orionis alf Ori HD 39801 HIP 27989 Альфа Ориона",
        "v3101cyg":"V3101 Cyg TCP J21040470+4631129 3101 Лебедя",
        "v3101cyg-b":"V3101 Cyg TCP J21040470+4631129 3101 Лебедя",
        "lacaille":"GJ 887 Gliese 887 Глизе 887",
        "europaclipper":"Европа Клиппер Юпитер Europa Jupiter",
        "juice":"Джус Юпитер Европа Ганимед Jupiter Europa Ganymede",
        "bepi-mpo":"БепиКоломбо Бепи Коломбо Меркурий Mercury MPO",
        "bepi-mio":"БепиКоломбо Бепи Коломбо Меркурий Mercury Мио Mio MMO",
        "osirisapex":"Апофис Apophis OSIRIS-REx Осирис",
        "hera":"Гера Дидим Диморф Didymos Dimorphos",
        "hayabusa2":"Хаябуса Хаябуса-2"
    ]

    private static func normalized(_ text:String)->String {
        text.lowercased()
            .replacingOccurrences(of:"ё",with:"е")
            .replacingOccurrences(of:"’",with:"'")
            .replacingOccurrences(of:"–",with:"-")
            .filter { !$0.isWhitespace }
    }

    init(objects:[Catalog.Body], englishName:(String)->String = { $0 },
         evidence:BodyEvidence? = nil, neighbors:CatalogSearchIndex? = nil) {
        var ordinary=[Entry](),stars=[Entry]()
        for body in objects {
            var fields=[body.name,body.id]
            if body.mode != "nearby" {
                let translated=englishName(body.name)
                if translated != body.name {fields.append(translated)}
                if let name=evidence?.bodies[body.id]?.externalName {fields.append(name)}
                if let aliases=Self.aliases[body.id] {fields.append(aliases)}
                if let aliases=NebulaCatalog.records[body.id]?.aliases {fields.append(aliases)}
            }
            let entry=Entry(body:body,terms:Self.normalized(fields.joined(separator:"\u{1f}")))
            if body.mode=="nearby" {stars.append(entry)}
            else {ordinary.append(entry)}
        }
        main=ordinary
        nearby=neighbors?.nearby ?? stars
    }

    func results(for query:String)->[Catalog.Body] {
        let term=Self.normalized(query)
        guard !term.isEmpty else {return main.map(\.body)}
        var result=[Catalog.Body]()
        for group in [main,nearby] {
            for entry in group where entry.terms.contains(term) {result.append(entry.body)}
        }
        return result
    }
}
