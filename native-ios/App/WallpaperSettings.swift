import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Dedicated editor: unlike the launch-video picker, this importer remains on
/// its own screen so the two fileImporter modifiers cannot conflict.
@MainActor
struct WallpaperSettings: View {
    @AppStorage(WallpaperStore.enabledKey) private var enabled = false
    @AppStorage(WallpaperStore.revisionKey) private var revision = ""
    @AppStorage(WallpaperStore.brightnessKey) private var brightness = 0.0
    @AppStorage(WallpaperStore.opacityKey) private var opacity = WallpaperStore.defaultOpacity
    @AppStorage(WallpaperStore.adaptiveKey) private var adaptive = true
    @AppStorage(WallpaperStore.mapKey) private var map = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var files = false
    @State private var loading = false
    @State private var importErrorPresented = false

    // The remove action also works for a stale/missing asset or one disabled
    // with the switch, rather than hiding whenever the image can't be decoded.
    private var hasSelection: Bool { !revision.isEmpty || WallpaperStore.hasLegacyImage }
    private var isMovie: Bool { WallpaperStore.videoURL(revision: revision) != nil }

    var body: some View {
        Form {
            Section {
                preview
                PhotosPicker(selection: $selectedPhoto, matching: .any(of: [.images, .videos]),
                             preferredItemEncoding: .current) {
                    Label(hasSelection ? LocalizedStringKey("wallpaper.replace") : "wallpaper.add",
                          systemImage: "photo.on.rectangle.angled")
                }
                .disabled(loading)
                Button { files = true } label: {
                    Label("wallpaper.files", systemImage: "folder")
                }
                .disabled(loading)
                Button(role: .destructive, action: remove) {
                    Label("wallpaper.remove", systemImage: "trash")
                }
                .disabled(!hasSelection || loading)
                if loading { ProgressView("wallpaper.loading") }
            } header: { Text("wallpaper.current") }
            .aphelionWallpaperRows()

            Section {
                Toggle("wallpaper.enabled", isOn: $enabled).disabled(!hasSelection || loading)
                Toggle("wallpaper.adaptive", isOn: $adaptive).disabled(!enabled || loading)
                Toggle("wallpaper.map", isOn: $map).disabled(!enabled || loading)
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent {
                        Text(opacity, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit()
                    } label: { Text("wallpaper.opacity") }
                    Slider(value: $opacity, in: 0...1, step: 0.05)
                        .accessibilityLabel(Text("wallpaper.opacity"))
                }
                .disabled(!enabled || loading)
            } footer: {
                Text("wallpaper.help")
            }
            .aphelionWallpaperRows()
        }
        .aphelionWallpaper()
        .navigationTitle("wallpaper.title")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Recover earlier image-only preference if it was saved with a
            // legacy filename but somehow lost its revision.
            if revision.isEmpty && WallpaperStore.hasLegacyImage { revision = UUID().uuidString }
            if !opacity.isFinite || opacity < 0 || opacity > 1 { opacity = WallpaperStore.defaultOpacity }
        }
        .onChange(of: selectedPhoto) { _, item in
            guard let item, !loading else { return }
            loading = true
            Task {
                defer { loading = false; selectedPhoto = nil }
                do {
                    let isVideo = item.supportedContentTypes.contains(where: { (type: UTType) in
                        type.conforms(to: UTType.movie) || type.conforms(to: UTType.video)
                    })
                    let result: WallpaperStore.Installation
                    if isVideo {
                        guard let movie = try await item.loadTransferable(type: WallpaperMovieTransfer.self)
                        else { throw WallpaperStore.ImportError.invalidVideo }
                        defer { try? FileManager.default.removeItem(at: movie.url) }
                        result = try await Task.detached(priority: .userInitiated) {
                            try await WallpaperStore.installMovie(from: movie.url)
                        }.value
                    } else {
                        guard let data = try await item.loadTransferable(type: Data.self)
                        else { throw WallpaperStore.ImportError.invalidImage }
                        result = try await Task.detached(priority: .userInitiated) {
                            try WallpaperStore.install(data: data)
                        }.value
                    }
                    finish(result)
                } catch { importErrorPresented = true }
            }
        }
        .fileImporter(isPresented: $files, allowedContentTypes: [.image, .movie]) { result in
            guard case let .success(url) = result, !loading else { return }
            loading = true
            Task {
                defer { loading = false }
                do {
                    let installation = try await Task.detached(priority: .userInitiated) {
                        try await WallpaperStore.install(from: url)
                    }.value
                    finish(installation)
                } catch { importErrorPresented = true }
            }
        }
        .alert("wallpaper.error", isPresented: $importErrorPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("wallpaper.errorDetails")
        }
    }
    private var preview: some View {
        HStack(spacing: 16) {
            GeometryReader { proxy in
                ZStack {
                    Color(uiColor: .systemGroupedBackground)
                    if let image = WallpaperStore.image(revision: revision) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: proxy.size.width,height: proxy.size.height).clipped()
                    } else {
                        Image(systemName: "photo.on.rectangle")
                            .font(.largeTitle).foregroundStyle(.tertiary)
                    }
                    if hasSelection {
                        VStack {
                            Spacer()
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color(uiColor: .secondarySystemGroupedBackground)
                                    .opacity(1 - 0.65 * (opacity.isFinite ? min(1,max(0,opacity)) : WallpaperStore.defaultOpacity)))
                                .frame(height: 38)
                                .overlay { VStack(alignment: .leading, spacing: 4) {
                                    Capsule().fill(.primary.opacity(0.65)).frame(width: 38,height: 3)
                                    Capsule().fill(.secondary.opacity(0.5)).frame(width: 56,height: 3)
                                } }
                                .padding(7)
                        }
                    }
                }
            }
            .frame(width: 100,height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.secondary.opacity(0.2),lineWidth: 1) }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Label(hasSelection ? (isMovie ? LocalizedStringKey("wallpaper.video") : "wallpaper.image") : "wallpaper.none",
                      systemImage: isMovie ? "play.rectangle" : "photo")
                    .font(.headline)
                Text(hasSelection ? (enabled ? LocalizedStringKey("wallpaper.active") : "wallpaper.inactive") : "wallpaper.noSelection")
                    .font(.subheadline).foregroundStyle(.secondary)
                if isMovie {
                    Text("wallpaper.videoHint").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("wallpaper.preview"))
    }

    private func finish(_ installation: WallpaperStore.Installation) {
        let previous = revision
        brightness = installation.brightness
        revision = installation.revision
        enabled = true
        // Failure to retire an old cache must not lose the newly chosen media.
        try? WallpaperStore.remove(revision: previous)
    }
    private func remove() {
        do {
            try WallpaperStore.remove(revision: revision)
            enabled = false
            revision = ""
            brightness = 0
        } catch { importErrorPresented = true }
    }
}
