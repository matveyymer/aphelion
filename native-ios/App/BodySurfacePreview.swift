import SwiftUI

/// Keeps transient camera state isolated from the scrolling details, evidence and image gallery.
struct BodySurfacePreview: View {
    let id: String
    let input: SurfaceInput
    let color: SIMD3<Float>
    let canOrbit: Bool
    let liveClock: Bool
    let sampleSurface: @MainActor (Double)->SurfaceInput
    var previewScale:Float=1
    var transparentBackground=false
    @State private var camera=BodyPreviewCamera()
    @State private var visible=false
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(FirstLaunchPreferences.frameRateKey) private var fps=30

    static func supports(_ object: Catalog.Body) -> Bool {
        !["craft","scope","meteor"].contains(object.category)
    }

    private var animate: Bool {
        visible && scenePhase == .active && (liveClock || input.period>0)
    }

    var body: some View {
        Group { canvas }
            .onAppear { visible=true }
            .onDisappear { visible=false }
    }

    @ViewBuilder private var canvas: some View {
        if canOrbit {
            BodyMetalView(id:id,input:input,baseColor:color,camera:camera,fps:fps,animate:animate,
                          sampleSurface:sampleSurface,onOrbit:{ delta in
                camera.drag(x:Double(delta.width),y:Double(delta.height))
            },previewScale:previewScale,transparentBackground:transparentBackground)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(Text("preview.model"))
            .accessibilityHint(Text("preview.actions"))
            .accessibilityAction(named:Text("preview.left")) { camera.rotate(yawBy:.pi/8) }
            .accessibilityAction(named:Text("preview.right")) { camera.rotate(yawBy:-.pi/8) }
            .accessibilityAction(named:Text("preview.north")) { camera.rotate(pitchBy:.pi/8) }
            .accessibilityAction(named:Text("preview.south")) { camera.rotate(pitchBy:-.pi/8) }
            .accessibilityAction(named:Text("preview.reset")) { camera=BodyPreviewCamera() }
            .overlay(alignment:.bottomTrailing) {
                if camera != BodyPreviewCamera() {
                    Button {
                        camera=BodyPreviewCamera()
                    } label: {
                        Image(systemName:"arrow.counterclockwise")
                            .font(.body.weight(.medium))
                            .frame(width:44,height:44)
                            .background(.regularMaterial,in:Circle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("preview.reset"))
                    .padding(8)
                }
            }
        } else {
            BodyMetalView(id:id,input:input,baseColor:color,camera:BodyPreviewCamera(),fps:fps,animate:animate,
                          sampleSurface:sampleSurface,onOrbit:nil,previewScale:previewScale,
                          transparentBackground:transparentBackground)
        }
    }
}
