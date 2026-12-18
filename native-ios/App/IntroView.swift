import MetalKit
import QuartzCore
import SwiftUI
import UIKit

/// Local, display-synchronized particle bumper. The glyph mask is made once, then
/// the GPU computes every position, the sweep and antialiased dots in one draw.
struct IntroView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 48
    @State private var renderer: IntroMetalRenderer?
    @State private var finished = false

    // Width/height match the wordmark aspect ratio in IntroParticles.metal.
    private static let maskWidth = 480, maskHeight = 120

    private static let points: [IntroParticle] = {
        let width = maskWidth, height = maskHeight
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            return format
        }())
        let image = renderer.image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            let text = "Aphelion" as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 84, weight: .semibold),
                .foregroundColor: UIColor.white,
            ]
            let size = text.size(withAttributes: attributes)
            text.draw(at: CGPoint(x: (Double(width) - size.width) / 2, y: (Double(height) - size.height) / 2),
                      withAttributes: attributes)
        }
        guard let cgImage = image.cgImage else { return [] }
        var bytes = [UInt8](repeating: 0, count: width * height)
        let drawn = bytes.withUnsafeMutableBytes { data -> Bool in
            guard let context = CGContext(data: data.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)
            else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return [] }

        // Draw the quiet background first, then the brighter letter particles.
        var moteRandom = SceneRandom(state: 7)
        var result: [IntroParticle] = (0..<90).map { _ in
            let x = Float(moteRandom.next()), y = Float(moteRandom.next())
            let speed = 0.3 + Float(moteRandom.next()) * 0.6
            let size = 0.5 + Float(moteRandom.next())
            return IntroParticle(geometry: SIMD4(x, y, speed, 0), motion: SIMD4(0, 0, size, 1))
        }
        var rng = SceneRandom(state: 205)
        for y in stride(from: 1, to: height, by: 2) {
            for x in stride(from: 1, to: width, by: 2) where bytes[y * width + x] > 128 {
                let originX = Float(rng.next()), originY = 1 + Float(rng.next()) * 0.35
                let delay = Float(rng.next() * LaunchSequence.maximumDelay)
                let phase = Float(rng.next()), size = 0.8 + Float(rng.next()) * 0.8
                result.append(IntroParticle(geometry: SIMD4(Float(x) / Float(width), Float(y) / Float(height),
                                                           originX, originY),
                                            motion: SIMD4(delay, phase, size, 0)))
            }
        }
        return result.count > 90 ? result : []
    }()

    var body: some View {
        Button(action: finish) {
            ZStack {
                Color.black
                if !reduceMotion, let renderer {
                    IntroMetalCanvas(renderer: renderer)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                } else {
                    Text(verbatim: "Aphelion")
                        .font(.system(size: titleSize, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .padding(.horizontal, 12)
                        .opacity(reduceMotion || metalUnavailable ? 1 : 0)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Пропустить")
        .ignoresSafeArea()
        .onDisappear { renderer = nil }
        .task {
            if !reduceMotion {
                renderer = IntroMetalRenderer(points: Self.points, onFinish: finish)
                metalUnavailable = renderer == nil
            }
            // Normally the renderer completes at 4.5 s from its first displayed
            // frame. Don't trap the user if rendering is suspended by the system.
            let duration = renderer == nil ? LaunchSequence.reducedDuration : LaunchSequence.duration + 1
            do { try await Task.sleep(for: .seconds(duration)) } catch { return }
            finish()
        }
    }

    @State private var metalUnavailable = false

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}

private struct IntroParticle {
    let geometry: SIMD4<Float>
    let motion: SIMD4<Float>
}

private struct IntroFrame {
    let surface: SIMD4<Float>
    let motion: SIMD4<Float>
}

private struct IntroMetalCanvas: UIViewRepresentable {
    let renderer: IntroMetalRenderer

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.device)
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.clearColor = MTLClearColorMake(0, 0, 0, 1)
        view.backgroundColor = .black
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.preferredFramesPerSecond = Int(LaunchSequence.framesPerSecond)
        view.enableSetNeedsDisplay = false
        view.delegate = renderer
        view.isPaused = false
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {}

    static func dismantleUIView(_ view: MTKView, coordinator: ()) {
        view.isPaused = true
        view.delegate = nil
    }
}

private final class IntroMetalRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let pointBuffer: MTLBuffer
    private let pointCount: Int
    private let onFinish: () -> Void
    private let inFlight = DispatchSemaphore(value: 2)
    private var firstFrame: CFTimeInterval?

    init?(points: [IntroParticle], onFinish: @escaping () -> Void) {
        guard !points.isEmpty, let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(), let library = device.makeDefaultLibrary(),
              let vertex = library.makeFunction(name: "aphelionIntroVertex"),
              let fragment = library.makeFunction(name: "aphelionIntroFragment")
        else { return nil }
        let buffer = points.withUnsafeBufferPointer { pointer -> MTLBuffer? in
            guard let base = pointer.baseAddress else { return nil }
            return device.makeBuffer(bytes: base, length: MemoryLayout<IntroParticle>.stride * pointer.count,
                                     options: .storageModeShared)
        }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.label = "Aphelion Intro Particles"
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        let color = descriptor.colorAttachments[0]!
        color.pixelFormat = .bgra8Unorm
        color.isBlendingEnabled = true
        color.sourceRGBBlendFactor = .one
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.sourceAlphaBlendFactor = .one
        color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor),
              let buffer else { return nil }
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
        self.pointBuffer = buffer
        self.pointCount = points.count
        self.onFinish = onFinish
        super.init()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let size = view.bounds.size
        guard size.width > 0, size.height > 0, inFlight.wait(timeout: .now()) == .success else { return }
        guard let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass)
        else { inFlight.signal(); return }

        let now = CACurrentMediaTime()
        if firstFrame == nil { firstFrame = now }
        let elapsed = max(0, now - (firstFrame ?? now))
        let wordmarkWidth = Float(min(size.width * 0.92, 470))
        var frame = IntroFrame(
            surface: SIMD4(Float(size.width), Float(size.height), wordmarkWidth, Float(elapsed)),
            motion: SIMD4(Float(LaunchSequence.gatherSpan), Float(LaunchSequence.dissolve(elapsed)),
                          Float(-0.15 + 1.3 * LaunchSequence.sweep(elapsed)), max(1, wordmarkWidth / 360)))
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(pointBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&frame, length: MemoryLayout<IntroFrame>.stride, index: 1)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: pointCount)
        encoder.endEncoding()
        commands.addCompletedHandler { [inFlight] _ in inFlight.signal() }
        commands.present(drawable)
        commands.commit()

        if elapsed >= LaunchSequence.duration {
            view.isPaused = true
            DispatchQueue.main.async { [onFinish] in onFinish() }
        }
    }
}
