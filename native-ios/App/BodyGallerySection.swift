import SwiftUI

struct BodyGallerySection: View {
    let bodyID: String

    var body: some View {
        let entries = BodyGallery.bundled?.photos(for: bodyID) ?? []
        if !entries.isEmpty {
            Section {
                ForEach(entries) { entry in
                    GalleryRow(entry: entry)
                }
            } header: {
                Text("gallery.heading")
            } footer: {
                if entries.contains(where: { $0.image != nil }) {
                    Text("gallery.network")
                }
            }
        }
    }
}

private struct GalleryRow: View {
    let entry: BodyGallery.Entry
    @Environment(\.locale) private var locale
    @State private var retry = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let url = entry.image {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 260)
                            .clipShape(.rect(cornerRadius: 10))
                            .accessibilityLabel(Text(verbatim: entry.title(in: locale)))
                    case .failure:
                        VStack(alignment: .leading, spacing: 6) {
                            Label("gallery.unavailable", systemImage: "photo")
                                .font(.footnote).foregroundStyle(.secondary)
                            Button("gallery.retry") { retry += 1 }.buttonStyle(.borderless)
                        }
                    default:
                        ProgressView().frame(maxWidth: .infinity, minHeight: 88)
                            .accessibilityLabel(Text("gallery.loading"))
                    }
                }.id(retry)
            }
            Text(verbatim: entry.title(in: locale)).font(.subheadline.weight(.semibold))
            Text(LocalizedStringKey("gallery.kind." + entry.kind.rawValue)).font(.caption)
                .foregroundStyle(.secondary)
            Text(verbatim: entry.credit).font(.caption2).foregroundStyle(.secondary)
            Link(destination: entry.source) {
                Label("gallery.source", systemImage: "arrow.up.right")
            }.font(.caption)
        }
        .padding(.vertical, 5)
    }
}
