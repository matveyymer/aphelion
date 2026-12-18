import SwiftUI

enum AphelionAccent: String, CaseIterable {
    static let preferenceKey="interface.accent"
    case system, cyan, purple, amber

    var color:Color {
        switch self {
        case .system: return .blue
        case .cyan: return .cyan
        case .purple: return .purple
        case .amber: return .orange
        }
    }

    var title:LocalizedStringKey {LocalizedStringKey("custom.accent."+rawValue)}
}

@MainActor
struct AppearanceSettings:View {
    @AppStorage(AphelionAccent.preferenceKey) private var accent="system"

    private var selectedAccent: AphelionAccent {
        AphelionAccent(rawValue: accent) ?? .system
    }

    var body:some View {
        Form {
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
            }
        }
        .navigationTitle("custom.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}
