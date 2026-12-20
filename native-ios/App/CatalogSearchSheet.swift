import SwiftUI

/// Native search is confined to the overlay; the main tabs never inherit its search field.
struct CatalogSearchSheet:View {
    let objects:[Catalog.Body]
    let choose:(Catalog.Body)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var query=""
    @State private var searchPresented=true
    private let categories=["planet","dwarf","moon","star","exo","comet","craft","scope","meteor","nebula"]
    private let names=["Планеты","Карликовые планеты","Спутники","Звёзды","Экзопланеты","Кометы","Аппараты","Телескопы","Метеоры","Туманности"]

    private let missionAliases = [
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

    var body:some View {
        let term=query.trimmingCharacters(in:.whitespacesAndNewlines)
        let matches=objects.filter {
            if term.isEmpty {return $0.mode != "nearby"}
            return $0.name.localizedCaseInsensitiveContains(term) || $0.id.localizedCaseInsensitiveContains(term)
                || missionAliases[$0.id]?.localizedCaseInsensitiveContains(term) == true
                || NebulaCatalog.records[$0.id]?.aliases.localizedCaseInsensitiveContains(term) == true
        }
        let grouped=Dictionary(grouping:matches,by:{ $0.category })
        NavigationStack {
            List {
                ForEach(categories.indices,id:\.self) { i in
                    if let entries=grouped[categories[i]],!entries.isEmpty {
                        Section(LocalizedStringKey(names[i])) {
                            ForEach(entries) { body in
                                Button {
                                    choose(body)
                                } label: {
                                    VStack(alignment:.leading,spacing:3) {
                                        Text(LocalizedStringKey(body.name)).foregroundStyle(.primary)
                                        if let type=body.type {
                                            Text(LocalizedStringKey(type)).font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .overlay {
                if matches.isEmpty,!term.isEmpty { ContentUnavailableView.search(text:term) }
            }
            .searchable(text:$query,isPresented:$searchPresented,prompt:"Небесное тело")
            .navigationTitle("Поиск").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !searchPresented {
                    ToolbarItem(placement:.confirmationAction) { Button("Готово") { dismiss() } }
                }
            }
            .onChange(of:searchPresented) { wasActive,isActive in
                if wasActive && !isActive { dismiss() }
            }
        }
    }
}
