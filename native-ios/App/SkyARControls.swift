import SwiftUI

enum SkyARAppearance {
    static let dimmingKey="skyAR.cameraDimming"
    static let nightKey="skyAR.nightInterface"
    static let maximumDimming=0.8
    static let red=Color(red:0.88,green:0.39,blue:0.34)
    static let mutedRed=Color(red:0.67,green:0.32,blue:0.29)

    static func clampedDimming(_ value:Double)->Double {
        guard value.isFinite else {return 0}
        return min(maximumDimming,max(0,value))
    }
}

/// Only the AR camera backdrop is dimmed; this does not change capture exposure,
/// the model texture, sky classification, system brightness, or map graphics.
struct SkyARControls:View {
    @Binding var cameraDimming:Double
    @Binding var nightInterface:Bool
    @Binding var magnitudeLimit:Double
    @Environment(\.dismiss) private var dismiss
    private var primary:Color {nightInterface ? SkyARAppearance.red : .primary}
    private var secondary:Color {nightInterface ? SkyARAppearance.mutedRed : .secondary}
    private var safeDimming:Binding<Double> {
        Binding(get:{SkyARAppearance.clampedDimming(cameraDimming)},set:{cameraDimming=$0})
    }
    private var safeMagnitude:Binding<Double> {
        Binding(get:{SkyARFrame.clampedMagnitudeLimit(magnitudeLimit)},set:{magnitudeLimit=$0})
    }

    var body:some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("skyAR.cameraDim").foregroundStyle(primary)
                        Spacer()
                        Text(SkyARAppearance.clampedDimming(cameraDimming),format:.percent.precision(.fractionLength(0)))
                            .monospacedDigit().foregroundStyle(secondary)
                            .accessibilityHidden(true)
                    }
                    Slider(value:safeDimming,in:0...SkyARAppearance.maximumDimming,step:0.05) {
                        Text("skyAR.cameraDim")
                    }
                    .accessibilityValue(Text(SkyARAppearance.clampedDimming(cameraDimming),
                                             format:.percent.precision(.fractionLength(0))))
                    Toggle(isOn:$nightInterface) {
                        Text("skyAR.nightInterface").foregroundStyle(primary)
                    }
                } footer: {
                    Text("skyAR.cameraDimHint").foregroundStyle(secondary)
                }
                Section {
                    HStack {
                        Text("skyAR.starLimit").foregroundStyle(primary)
                        Spacer()
                        Text(SkyARFrame.clampedMagnitudeLimit(magnitudeLimit),format:.number.precision(.fractionLength(1)))
                            .monospacedDigit().foregroundStyle(secondary)
                            .accessibilityHidden(true)
                    }
                    Slider(value:safeMagnitude,in:SkyARFrame.magnitudeRange,step:0.5) {
                        Text("skyAR.starLimit")
                    }
                    .accessibilityValue(Text(SkyARFrame.clampedMagnitudeLimit(magnitudeLimit),
                                             format:.number.precision(.fractionLength(1))))
                } footer: {
                    Text("skyAR.starLimitHint").foregroundStyle(secondary)
                }
                Section {
                    Button("skyAR.resetARControls") {
                        cameraDimming=0
                        nightInterface=false
                        magnitudeLimit=SkyARFrame.defaultMagnitudeLimit
                    }
                }
            }
            .navigationTitle("skyAR.controls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) {
                    Button("skyAR.done") {dismiss()}
                }
                if nightInterface {
                    ToolbarItem(placement:.principal) {
                        Text("skyAR.controls").font(.headline).foregroundStyle(primary)
                    }
                }
            }
        }
        .tint(nightInterface ? SkyARAppearance.red : .accentColor)
    }
}
