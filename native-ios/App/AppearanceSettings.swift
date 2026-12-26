import SwiftUI
import UIKit

enum AphelionTheme:String, CaseIterable {
    static let preferenceKey="interface.theme"
    static let defaultValue=Self.dark.rawValue
    case dark, light, system

    var scheme:ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }

    var title:LocalizedStringKey {LocalizedStringKey("custom.theme."+rawValue)}
}

/// Keep system chrome legible above the intentionally dark astronomical scenes.
/// Use the native bar background, not an opaque color over the rendering.
struct AphelionSceneChrome:ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content:Content)->some View {
        content.toolbarBackground(colorScheme == .light ? .visible : .automatic,
                                  for:.navigationBar,.tabBar)
    }
}
import UniformTypeIdentifiers

enum AphelionAccent: String, CaseIterable {
    static let preferenceKey="interface.accent"
    case system, cyan, purple, amber

    var color:Color {
        switch self {
        case .system: return .blue
        case .cyan: return adaptive(UIColor(red:0.00,green:0.40,blue:0.50,alpha:1),.systemCyan)
        case .purple: return adaptive(UIColor(red:0.52,green:0.20,blue:0.65,alpha:1),.systemPurple)
        case .amber: return adaptive(UIColor(red:0.62,green:0.31,blue:0.00,alpha:1),.systemOrange)
        }
    }

    private func adaptive(_ light:UIColor,_ dark:UIColor)->Color {
        Color(uiColor:UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light })
    }

    var title:LocalizedStringKey {LocalizedStringKey("custom.accent."+rawValue)}
}

@MainActor
struct AppearanceSettings:View {
    @AppStorage(AphelionTheme.preferenceKey) private var theme=AphelionTheme.defaultValue
    @AppStorage(AphelionAccent.preferenceKey) private var accent="system"
    @AppStorage("intro.enabled") private var introEnabled=true
    @AppStorage(LaunchVideoStore.styleKey) private var introStyle=LaunchVideoStore.particles
    @AppStorage(LaunchVideoStore.creditKey) private var eyeClip=false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDimFlashingLights) private var dimFlashes
    @State private var movie=LaunchVideoStore.installedURL
    @State private var importer=false
    @State private var importing=false
    @State private var previewing=false
    @State private var importFailed=false
    @AppStorage(WallpaperStore.revisionKey) private var wallpaperRevision=""

    private var selection: Binding<String> {
        Binding(get: { movie == nil ? LaunchVideoStore.particles : introStyle }, set: { style in
            if style == LaunchVideoStore.video && movie == nil { importer=true }
            else { introStyle=style }
        })
    }


    private var selectedAccent: AphelionAccent {
        AphelionAccent(rawValue: accent) ?? .system
    }

    var body:some View {
        Form {
            Section {
                Picker("custom.theme.title",selection:$theme) {
                    ForEach(AphelionTheme.allCases,id:\.self) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                }.pickerStyle(.segmented)
            } header: {
                Text("custom.theme.title")
            } footer: {
                Text("custom.theme.hint")
            }.aphelionWallpaperRows()
            Section {
                NavigationLink {
                    WallpaperSettings()
                } label: {
                    HStack(spacing: 12) {
                        if let image = WallpaperStore.image(revision: wallpaperRevision) {
                            Image(uiImage: image).resizable().scaledToFill()
                                .frame(width: 34,height: 56).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        } else {
                            Image(systemName: "photo.on.rectangle").frame(width: 34)
                        }
                        Text("wallpaper.title")
                    }
                }
            }.aphelionWallpaperRows()
            Section("custom.accent.title") {
                ForEach(AphelionAccent.allCases, id: \.self) { option in
                    Button {
                        accent = option.rawValue
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(option.color)
                                .overlay {
                                    Circle().strokeBorder(.white.opacity(0.20), lineWidth: 1)
                                }
                                .frame(width: 20, height: 20)
                                .accessibilityHidden(true)
                            Text(option.title).foregroundStyle(.primary)
                            Spacer(minLength: 8)
                            if selectedAccent == option {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(option.color)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 30)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedAccent == option ? .isSelected : [])
                }
            }.aphelionWallpaperRows()
            Section {
                Toggle("Вступительная анимация",isOn:$introEnabled)
                Picker("launch.style",selection:selection) {
                    Text("launch.particles").tag(LaunchVideoStore.particles)
                    Text("launch.video").tag(LaunchVideoStore.video)
                }
                .disabled(importing)
                Button {
                    importer=true
                } label: {
                    Label(movie == nil ? LocalizedStringKey("launch.import") : "launch.replace",
                          systemImage:"folder")
                }
                .disabled(importing)
                if importing { ProgressView("launch.loading") }
                if movie != nil {
                    Button { previewing=true } label: {
                        Label("launch.preview",systemImage:"play.circle")
                    }
                    .disabled(reduceMotion || dimFlashes || importing)
                    Button("launch.remove",role:.destructive) { removeMovie() }
                        .disabled(importing)
                }
            } header: {
                Text("launch.title")
            } footer: {
                Text("launch.help")
                if eyeClip && movie != nil { Text("launch.eyeCredit") }
            }.aphelionWallpaperRows()
        }
        .aphelionWallpaper()
        .fileImporter(isPresented:$importer,allowedContentTypes:[.mpeg4Movie]) { result in
            guard case let .success(url) = result else { return }
            importing=true
            Task {
                defer { importing=false }
                do {
                    eyeClip=try await LaunchVideoStore.install(from:url)
                    movie=LaunchVideoStore.installedURL
                    introStyle=LaunchVideoStore.video
                    introEnabled=true
                } catch { importFailed=true }
            }
        }
        .fullScreenCover(isPresented:$previewing) {
            if let movie {
                LaunchVideoIntro(url:movie) { previewing=false }
            }
        }
        .alert("launch.error",isPresented:$importFailed) {
            Button("OK",role:.cancel) {}
        } message: {
            Text("launch.errorDetails")
        }
        .navigationTitle("custom.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func removeMovie() {
        do {
            try LaunchVideoStore.remove()
            movie=nil
            introStyle=LaunchVideoStore.particles
            eyeClip=false
        } catch { importFailed=true }
    }
}
