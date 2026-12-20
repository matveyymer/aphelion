import SwiftUI

/// A curated list independent of marker thinning and visibility on the map.
struct ScienceMissionsView: View {
    @ObservedObject var model: SolarModel
    let open: (Catalog.Body, Bool) -> Void
    let details: (Catalog.Body) -> Void
    @Environment(\.dismiss) private var dismiss

    private let groups: [(title: String, ids: [String])] = [
        ("missions.jupiter", ["europaclipper","juice"]),
        ("missions.mercury", ["bepi-mpo","bepi-mio"]),
        ("missions.asteroids", ["lucy","psychecraft","hera","osirisapex","hayabusa2"]),
        ("missions.distant", ["newhorizons","voyager1","voyager2","pioneer10","pioneer11"])
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups.indices, id: \.self) { index in
                    let group=groups[index]
                    Section(LocalizedStringKey(group.title)) {
                        ForEach(group.ids.compactMap { id in model.objects.first { $0.id==id } }) { body in
                            let available=model.missionIsCovered(body.id,at:model.date)
                            let today=model.missionIsCovered(body.id,at:Date())
                            HStack {
                                Button { open(body,!available) } label: {
                                    VStack(alignment:.leading,spacing:4) {
                                        Text(LocalizedStringKey(body.name)).foregroundStyle(.primary)
                                        Text(LocalizedStringKey(!available && today ? "missions.today" : available ? "missions.follow" : "missions.noPosition"))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth:.infinity,alignment:.leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                                .disabled(model.loading || (!available && !today))
                                Button { details(body) } label: { Image(systemName:"info.circle").font(.title3) }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel(Text("missions.details"))
                            }
                        }
                    }
                }
                Section {
                    Text("missions.disclosure").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("missions.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Готово") { dismiss() } }
        }
    }
}
