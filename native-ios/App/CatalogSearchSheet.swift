import SwiftUI

/// Native search is confined to the overlay; the main tabs never inherit its search field.
struct CatalogSearchSheet:View {
    let index:CatalogSearchIndex
    let choose:(Catalog.Body)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var query=""
    @State private var searchPresented=true
    private let categories=[
        ("planet","Планеты"), ("dwarf","Карликовые планеты"), ("moon","Спутники"),
        ("star","Звёзды"), ("exo","Экзопланеты"), ("comet","Кометы"),
        ("craft","Аппараты"), ("scope","Телескопы"), ("meteor","Метеоры"), ("nebula","Туманности")
    ]

    var body:some View {
        let term=query.trimmingCharacters(in:.whitespacesAndNewlines)
        let matches=index.results(for:term)
        let grouped=Dictionary(grouping:matches,by:{ $0.category })
        NavigationStack {
            List {
                ForEach(categories.indices,id:\.self) { i in
                    if let entries=grouped[categories[i].0],!entries.isEmpty {
                        Section(LocalizedStringKey(categories[i].1)) {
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
                        }.aphelionWallpaperRows()
                    }
                }
            }
            .aphelionWallpaper()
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
