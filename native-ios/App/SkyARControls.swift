import SwiftUI

enum SkyARAppearance {
    static let dimmingKey="skyAR.cameraDimming"
    static let adaptiveCameraKey="skyAR.adaptiveCameraTone"
    static let nightKey="skyAR.nightInterface"
    static let zoomKey="skyAR.cameraZoom"
    static let compassKey="skyAR.showCompass"
    static let skyFilterKey="skyAR.filterObstructions"
    static let labelSizeKey="skyAR.labelSize"
    static let labelBackgroundKey="skyAR.labelBackground"
    static let labelOutlineKey="skyAR.labelOutline"
    static let defaultLabelBackground=0.48
    static let labelScaleRange=0.8...1.5

    static func unit(_ value:Double)->Double {
        value.isFinite ? min(1,max(0,value)) : 0
    }

    static func safeLabelScale(_ value:Double)->Double {
        value.isFinite ? min(labelScaleRange.upperBound,max(labelScaleRange.lowerBound,value)) : 1
    }

    static let maximumDimming=0.8
    static let red=Color(red:0.88,green:0.39,blue:0.34)
    static let mutedRed=Color(red:0.67,green:0.32,blue:0.29)

    static func clampedDimming(_ value:Double)->Double {
        guard value.isFinite else {return 0}
        return min(maximumDimming,max(0,value))
    }
}

/// These preferences affect only the AR tab, not the sky map or 3D models.
struct SkyARControls:View {
    @Binding var directionOnly:Bool
    @Binding var cameraZoom:Double
    @Binding var cameraDimming:Double
    @Binding var adaptiveCamera:Bool
    @Binding var nightInterface:Bool
    @Binding var showCompass:Bool
    @Binding var filterObstructions:Bool
    @Binding var magnitudeLimit:Double
    @Binding var labelScale:Double
    @Binding var labelBackground:Double
    @Binding var labelOutline:Double
    @Environment(\.dismiss) private var dismiss
    private var primary:Color {nightInterface ? SkyARAppearance.red : .primary}
    private var secondary:Color {nightInterface ? SkyARAppearance.mutedRed : .secondary}

    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Picker("skyAR.mode",selection:$directionOnly) {
                        Text("skyAR.cameraMode").tag(false)
                        Text("skyAR.directionMode").tag(true)
                    }.pickerStyle(.segmented)
                    VStack(alignment:.leading,spacing:8) {
                        HStack {
                            Text("skyAR.cameraZoom")
                            Spacer()
                            Text(SkyARZoom(cameraZoom).factor,format:.number.precision(.fractionLength(0...1)))
                                .monospacedDigit().foregroundStyle(secondary)
                        }.accessibilityHidden(true)
                        Slider(value:safe($cameraZoom,{SkyARZoom($0).factor}),in:SkyARZoom.range,step:0.1) {
                            Text("skyAR.cameraZoom")
                        }
                    }.disabled(directionOnly)
                    Toggle("skyAR.adaptiveCamera",isOn:$adaptiveCamera).disabled(directionOnly)
                    Text("skyAR.adaptiveCameraHint").font(.footnote).foregroundStyle(secondary)
                    percent("skyAR.cameraDim",value:safe($cameraDimming,SkyARAppearance.clampedDimming),
                            range:0...SkyARAppearance.maximumDimming).disabled(directionOnly)
                } header: {
                    Text("skyAR.cameraMode")
                } footer: {
                    Text("skyAR.cameraOptionsHint").foregroundStyle(secondary)
                }
                Section {
                    Toggle("skyAR.nightInterface",isOn:$nightInterface)
                    Toggle("skyAR.showCompass",isOn:$showCompass).disabled(directionOnly)
                    Toggle("skyAR.filterObstructions",isOn:$filterObstructions).disabled(directionOnly)
                    Text("skyAR.filterObstructionsHint").font(.footnote).foregroundStyle(secondary)
                    percent("skyAR.labelSize",value:safe($labelScale,SkyARAppearance.safeLabelScale),
                            range:SkyARAppearance.labelScaleRange).disabled(directionOnly)
                    percent("skyAR.labelBackground",value:safe($labelBackground,SkyARAppearance.unit)).disabled(directionOnly)
                    percent("skyAR.labelOutline",value:safe($labelOutline,SkyARAppearance.unit)).disabled(directionOnly)
                } header: {
                    Text("skyAR.labelsSettings")
                } footer: {
                    Text("skyAR.outlineHint").foregroundStyle(secondary)
                }
                Section {
                    let limit=safe($magnitudeLimit,SkyARFrame.clampedMagnitudeLimit)
                    HStack {
                        Text("skyAR.starLimit").foregroundStyle(primary)
                        Spacer()
                        Text(limit.wrappedValue,format:.number.precision(.fractionLength(1)))
                            .monospacedDigit().foregroundStyle(secondary)
                    }.accessibilityHidden(true)
                    Slider(value:limit,in:SkyARFrame.magnitudeRange,step:0.5) {
                        Text("skyAR.starLimit")
                    }.accessibilityValue(Text(limit.wrappedValue,format:.number.precision(.fractionLength(1))))
                } header: {
                    Text("skyAR.catalogSettings")
                } footer: {
                    Text("skyAR.starLimitHint").foregroundStyle(secondary)
                }
                Section {
                    Button("skyAR.resetARControls") {
                        directionOnly=false
                        cameraZoom=1
                        cameraDimming=0
                        adaptiveCamera=true
                        nightInterface=false
                        showCompass=true
                        filterObstructions=true
                        labelScale=1
                        labelBackground=SkyARAppearance.defaultLabelBackground
                        labelOutline=0
                        magnitudeLimit=SkyARFrame.defaultMagnitudeLimit
                    }
                }
            }
            .foregroundStyle(primary)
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

    private func safe(_ binding:Binding<Double>,_ clamp:@escaping (Double)->Double)->Binding<Double> {
        Binding(get:{clamp(binding.wrappedValue)},set:{binding.wrappedValue=clamp($0)})
    }

    private func percent(_ title:LocalizedStringKey,value:Binding<Double>,range:ClosedRange<Double> = 0...1)->some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(title).foregroundStyle(primary)
                Spacer()
                Text(value.wrappedValue,format:.percent.precision(.fractionLength(0)))
                    .monospacedDigit().foregroundStyle(secondary)
            }.accessibilityHidden(true)
            Slider(value:value,in:range,step:0.05) {
                Text(title)
            }.accessibilityValue(Text(value.wrappedValue,format:.percent.precision(.fractionLength(0))))
        }
    }
}
