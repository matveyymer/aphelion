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
    @AppStorage(DockSnowSession.preferenceKey) private var dockSnowEnabled=true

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
                Toggle("custom.snow.title",isOn:$dockSnowEnabled)
            } footer: {
                Text("custom.snow.hint")
            }.aphelionWallpaperRows()
        }
        .aphelionWallpaper()
        .navigationTitle("custom.title")
        .navigationBarTitleDisplayMode(.inline)
    }

}
