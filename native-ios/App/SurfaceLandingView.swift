import SwiftUI
import MetalKit
import UIKit

/// A separate, bounded on-demand renderer. Opening a landing site does not
/// change map time, camera, orbital physics or the planet texture pipeline.
struct SurfaceLandingView: View {
    let object:Catalog.Body
    let profile:SurfaceLandingProfile
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var camera=SurfaceLandingCamera()
    @State private var sunElevation=23.0
    @State private var dragOffset=CGSize.zero
    @State private var descent:Task<Void,Never>?
    @State private var info=false

    private func tr(_ ru:String,_ en:String)->String {
        locale.identifier.lowercased().hasPrefix("ru") ? ru:en
    }

    private var logAltitude:Binding<Double> {
        Binding(get:{log10(camera.altitudeM)},set:{value in
            descent?.cancel();descent=nil
            camera.setAltitude(pow(10,value))
        })
    }

    var body:some View {
        NavigationStack {
            VStack(spacing:0) {
                SurfaceLandingMetalCanvas(profile:profile,camera:camera,sunElevation:sunElevation,
                                          unavailable:tr("Metal недоступен","Metal is unavailable"))
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(.black)
                    .overlay(alignment:.topLeading) {
                        VStack(alignment:.leading,spacing:3) {
                            Text(verbatim:tr("УСЛОВНАЯ ПОВЕРХНОСТЬ","ILLUSTRATIVE TERRAIN"))
                                .font(.caption2.weight(.semibold)).tracking(1)
                            Text(verbatim:tr("Высота над рельефом","Height above terrain")+" "+camera.altitudeM.formatted(.number.precision(.fractionLength(0)))+" m")
                                .font(.caption.monospacedDigit())
                        }.padding(10)
                            .foregroundStyle(.white)
                            .background(.black.opacity(0.45),in:RoundedRectangle(cornerRadius:12))
                            .padding(12)
                            .allowsHitTesting(false)
                    }
                    .gesture(DragGesture(minimumDistance:0).onChanged { value in
                        let dx=value.translation.width-dragOffset.width
                        let dy=value.translation.height-dragOffset.height
                        dragOffset=value.translation
                        camera.look(yawBy:-Double(dx)*0.005,pitchBy:Double(dy)*0.004)
                    }.onEnded { _ in dragOffset = .zero })
                    .accessibilityLabel(Text(verbatim:tr("Поверхность небесного тела","Planetary terrain")))
                    .accessibilityHint(Text(verbatim:tr("Сдвигайте изображение для обзора","Drag to look around")))
                    .accessibilityAction(named:Text(verbatim:tr("Повернуть влево","Turn left"))) {
                        camera.look(yawBy:-0.35,pitchBy:0)
                    }
                    .accessibilityAction(named:Text(verbatim:tr("Повернуть вправо","Turn right"))) {
                        camera.look(yawBy:0.35,pitchBy:0)
                    }
                controls
            }
            .navigationTitle(LocalizedStringKey(object.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    Button(tr("Назад","Close")) { dismiss() }
                }
                ToolbarItem(placement:.topBarTrailing) {
                    Button { info=true } label:{Image(systemName:"info.circle")}
                        .accessibilityLabel(Text(verbatim:tr("О модели","About the model")))
                }
            }
            .alert(tr("Модель посадки","Landing model"),isPresented:$info) {
                Button(tr("Готово","Done"),role:.cancel){}
            } message: {
                Text(verbatim:tr("Это процедурная локальная местность, а не реальные координаты, фотографии или высотная карта. Рельеф, цвета и приближённое рассеяние света условны. Высота считается над синтетической поверхностью; погодные параметры и направление Солнца задаются для демонстрации. Движение не моделирует физику аппарата.",
                                  "This is a procedural local site, not real coordinates, imagery or elevation data. Terrain, colours and approximate atmospheric scattering are illustrative. Height is measured above the synthetic ground; weather and solar angle are demonstration settings. Movement is not a spacecraft dynamics simulation."))
            }
        }
        .onDisappear {
            descent?.cancel();descent=nil
        }
    }

    private var controls:some View {
        VStack(spacing:10) {
            VStack(spacing:3) {
                HStack {
                    Label(tr("Высота","Altitude"),systemImage:"arrow.up.and.down")
                    Spacer()
                    Text(camera.altitudeM,format:.number.precision(.fractionLength(0))) + Text(" m")
                }.font(.caption)
                Slider(value:logAltitude,in:log10(SurfaceLandingCamera.altitudeRange.lowerBound)...log10(SurfaceLandingCamera.altitudeRange.upperBound))
                    .accessibilityLabel(Text(verbatim:tr("Высота камеры над поверхностью","Camera height above terrain")))
            }
            VStack(spacing:3) {
                HStack {
                    Label(tr("Солнце над горизонтом","Solar elevation"),systemImage:"sun.horizon")
                    Spacer()
                    Text(sunElevation,format:.number.precision(.fractionLength(0))) + Text("°")
                }.font(.caption)
                Slider(value:$sunElevation,in:-12...75)
                    .accessibilityLabel(Text(verbatim:tr("Высота Солнца","Solar elevation")))
            }
            HStack(spacing:10) {
                moveButton("arrow.left",tr("Шаг влево","Step left"),right:-1)
                moveButton("arrow.up",tr("Шаг вперёд","Step forward"),forward:1)
                moveButton("arrow.down",tr("Шаг назад","Step back"),forward:-1)
                moveButton("arrow.right",tr("Шаг вправо","Step right"),right:1)
                Spacer(minLength:2)
                Button {
                    descent?.cancel();descent=nil
                    camera=SurfaceLandingCamera()
                    sunElevation=23
                } label: {
                    Image(systemName:"arrow.counterclockwise").frame(minWidth:34,minHeight:36)
                }
                .accessibilityLabel(Text(verbatim:tr("Сбросить обзор","Reset view")))
            }.buttonStyle(.bordered)
            Button {
                if camera.altitudeM<=3 { camera.setAltitude(600) }
                else { land() }
            } label: {
                Label(camera.altitudeM<=3 ? tr("Подняться","Ascend") : tr("Приземлиться","Land"),
                      systemImage:camera.altitudeM<=3 ? "arrow.up.to.line" : "arrow.down.to.line")
                    .frame(maxWidth:.infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal,18).padding(.vertical,12)
        .background(.regularMaterial)
    }

    private func moveButton(_ icon:String,_ title:String,forward:Double=0,right:Double=0)->some View {
        Button {
            let step=min(0.35,max(0.012,camera.altitudeM/900))
            camera.move(forwardKM:forward*step,rightKM:right*step)
        } label: {
            Image(systemName:icon).frame(minWidth:24,minHeight:36)
        }.accessibilityLabel(Text(verbatim:title))
    }

    private func land() {
        descent?.cancel()
        if reduceMotion {camera.setAltitude(2);return}
        let start=log(camera.altitudeM)
        descent=Task { @MainActor in
            for tick in 1...24 {
                guard !Task.isCancelled else{return}
                let x=Double(tick)/24
                let ease=x*x*(3-2*x)
                camera.setAltitude(exp(start+(log(2.0)-start)*ease))
                do {try await Task.sleep(nanoseconds:50_000_000)}
                catch {return}
            }
            camera.setAltitude(2)
            descent=nil
        }
    }
}

// Metal layout matches seven float4 fields (16-byte aligned) in SurfaceLanding.metal.
private struct SurfaceLandingUniforms {
    var viewport:SIMD4<Float>
    var camera:SIMD4<Float>
    var scene:SIMD4<Float>
    var low:SIMD4<Float>
    var high:SIMD4<Float>
    var air:SIMD4<Float>
    var lighting:SIMD4<Float>

    init(profile:SurfaceLandingProfile,camera c:SurfaceLandingCamera,sunElevation:Double) {
        viewport=SIMD4(1,1,0,0)
        camera=SIMD4(Float(c.eastKM),Float(c.northKM),Float(c.altitudeM/1000),Float(c.yaw))
        scene=SIMD4(Float(c.pitch),Float(sunElevation * .pi / 180),profile.radiusKM,profile.reliefKM)
        low=SIMD4(profile.lowColor,Float(profile.ground.rawValue))
        high=SIMD4(profile.highColor,profile.seed)
        air=SIMD4(profile.rayleigh,profile.mie)
        lighting=SIMD4(profile.scaleHeightKM,profile.sunRadius,0,0)
    }
}

private final class SurfaceLandingMTKView:MTKView {
    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width>0,bounds.height>0 else{return}
        // A capped drawable prevents Retina pixel count from multiplying the
        // raymarch cost. Rendering is on demand, never a persistent 60 Hz loop.
        let desired=min(2.0,900.0/max(bounds.width,bounds.height))
        let size=CGSize(width:max(1,(bounds.width*desired).rounded()),
                        height:max(1,(bounds.height*desired).rounded()))
        if drawableSize != size { drawableSize=size }
        setNeedsDisplay()
    }
}

private struct SurfaceLandingMetalCanvas:UIViewRepresentable {
    let profile:SurfaceLandingProfile
    let camera:SurfaceLandingCamera
    let sunElevation:Double
    let unavailable:String

    func makeCoordinator()->Renderer {
        Renderer(uniforms:SurfaceLandingUniforms(profile:profile,camera:camera,sunElevation:sunElevation))
    }

    func makeUIView(context:Context)->UIView {
        guard let device=MTLCreateSystemDefaultDevice(),context.coordinator.configure(device:device) else{
            let label=UILabel()
            label.text=unavailable;label.textColor = .white;label.backgroundColor = .black
            label.textAlignment = .center;label.numberOfLines=0
            return label
        }
        let view=SurfaceLandingMTKView(frame:.zero,device:device)
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor=MTLClearColor(red:0,green:0,blue:0,alpha:1)
        view.framebufferOnly=true
        view.autoResizeDrawable=false
        view.isPaused=true
        view.enableSetNeedsDisplay=true
        view.preferredFramesPerSecond=24
        view.delegate=context.coordinator
        return view
    }

    func updateUIView(_ view:UIView,context:Context) {
        guard let metal=view as? MTKView else{return}
        context.coordinator.uniforms=SurfaceLandingUniforms(profile:profile,camera:camera,sunElevation:sunElevation)
        metal.setNeedsDisplay()
    }

    static func dismantleUIView(_ view:UIView,coordinator:Renderer) {
        if let metal=view as? MTKView {
            metal.isPaused=true
            metal.delegate=nil
        }
        coordinator.queue=nil;coordinator.pipeline=nil
    }

    final class Renderer:NSObject,MTKViewDelegate {
        var uniforms:SurfaceLandingUniforms
        var queue:MTLCommandQueue?
        var pipeline:MTLRenderPipelineState?
        private let inFlight=DispatchSemaphore(value:1)
        private var needsRetry=false

        init(uniforms:SurfaceLandingUniforms) {self.uniforms=uniforms}
        func configure(device:MTLDevice)->Bool {
            guard MemoryLayout<SurfaceLandingUniforms>.stride == 112,
                  let library=device.makeDefaultLibrary(),
                  let vertex=library.makeFunction(name:"aphLandingVertex"),
                  let fragment=library.makeFunction(name:"aphLandingFragment") else{return false}
            let descriptor=MTLRenderPipelineDescriptor()
            descriptor.vertexFunction=vertex;descriptor.fragmentFunction=fragment
            descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
            queue=device.makeCommandQueue()
            pipeline=try? device.makeRenderPipelineState(descriptor:descriptor)
            return queue != nil && pipeline != nil
        }
        func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
        func draw(in view:MTKView) {
            guard let queue,let pipeline else{return}
            guard inFlight.wait(timeout:.now()) == .success else {needsRetry=true;return}
            needsRetry=false
            guard let pass=view.currentRenderPassDescriptor,let drawable=view.currentDrawable,
                  let command=queue.makeCommandBuffer(),
                  let encoder=command.makeRenderCommandEncoder(descriptor:pass) else {
                inFlight.signal();return
            }
            var frame=uniforms
            frame.viewport=SIMD4(Float(view.drawableSize.width),Float(view.drawableSize.height),0,0)
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&frame,length:MemoryLayout<SurfaceLandingUniforms>.stride,index:0)
            encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.endEncoding()
            command.present(drawable)
            let semaphore=inFlight
            command.addCompletedHandler { [weak self,weak view] _ in
                semaphore.signal()
                DispatchQueue.main.async {
                    if self?.needsRetry == true {view?.setNeedsDisplay()}
                }
            }
            command.commit()
        }
    }
}
