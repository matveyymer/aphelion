import SwiftUI
import UIKit
import PhotosUI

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
    @AppStorage(WallpaperStore.enabledKey) private var wallpaperEnabled=false
    @AppStorage(WallpaperStore.revisionKey) private var wallpaperRevision=""
    @AppStorage(WallpaperStore.brightnessKey) private var wallpaperBrightness=0.0
    @AppStorage(WallpaperStore.opacityKey) private var wallpaperOpacity=WallpaperStore.defaultOpacity
    @AppStorage(WallpaperStore.adaptiveKey) private var wallpaperAdaptive=true
    @AppStorage(WallpaperStore.mapKey) private var wallpaperMap=false
    @State private var wallpaperPhoto: PhotosPickerItem?
    @State private var wallpaperFiles=false
    @State private var wallpaperLoading=false
    @State private var wallpaperError=false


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
                if let image=WallpaperStore.image(revision:wallpaperRevision) {
                    Image(uiImage:image)
                        .resizable().scaledToFill().frame(height:156).clipped()
                        .clipShape(RoundedRectangle(cornerRadius:12))
                        .accessibilityLabel(Text("wallpaper.preview"))
                    Toggle("wallpaper.enabled",isOn:$wallpaperEnabled)
                    Toggle("wallpaper.adaptive",isOn:$wallpaperAdaptive).disabled(!wallpaperEnabled)
                    Toggle("wallpaper.map",isOn:$wallpaperMap).disabled(!wallpaperEnabled)
                    VStack(alignment:.leading,spacing:6) {
                        LabeledContent {
                            Text(wallpaperOpacity,format:.percent.precision(.fractionLength(0)))
                        } label: { Text("wallpaper.opacity") }
                        Slider(value:$wallpaperOpacity,in:0...1,step:0.05)
                            .accessibilityLabel(Text("wallpaper.opacity"))
                    }.disabled(!wallpaperEnabled)
                }
                PhotosPicker(selection:$wallpaperPhoto,matching:.images) {
                    Label("wallpaper.photos",systemImage:"photo.on.rectangle")
                }.disabled(wallpaperLoading)
                Button { wallpaperFiles=true } label: {
                    Label("wallpaper.files",systemImage:"folder")
                }.disabled(wallpaperLoading)
                .fileImporter(isPresented:$wallpaperFiles,allowedContentTypes:[.image]) { result in
                    guard case let .success(url) = result else {return}
                    wallpaperLoading=true
                    Task {
                        defer {wallpaperLoading=false}
                        do {
                            let brightness=try await Task.detached(priority:.userInitiated) { try WallpaperStore.install(from:url) }.value
                            finishWallpaper(brightness)
                        } catch { wallpaperError=true }
                    }
                }
                if wallpaperLoading { ProgressView() }
                if !wallpaperRevision.isEmpty {
                    Button("wallpaper.remove",role:.destructive) {
                        do {
                            try WallpaperStore.remove()
                            wallpaperEnabled=false; wallpaperRevision=""
                        } catch { wallpaperError=true }
                    }.disabled(wallpaperLoading)
                }
            } header: { Text("wallpaper.title") }
              footer: { Text("wallpaper.help") }
              .aphelionWallpaperRows()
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
        .onChange(of:wallpaperPhoto) { _, item in
            guard let item else {return}
            wallpaperLoading=true
            Task {
                defer {wallpaperLoading=false;wallpaperPhoto=nil}
                do {
                    guard let data=try await item.loadTransferable(type:Data.self) else {throw WallpaperStore.ImportError.invalidImage}
                    let brightness=try await Task.detached(priority:.userInitiated) { try WallpaperStore.install(data:data) }.value
                    finishWallpaper(brightness)
                } catch { wallpaperError=true }
            }
        }
        .alert("wallpaper.error",isPresented:$wallpaperError) {
            Button("OK",role:.cancel) {}
        }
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

    private func finishWallpaper(_ brightness:Double) {
        wallpaperBrightness=brightness
        wallpaperRevision=UUID().uuidString
        wallpaperEnabled=true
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
