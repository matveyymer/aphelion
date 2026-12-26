import ARKit
import CoreImage
import CoreVideo
import Metal
import QuartzCore
import UIKit

/// Optional GPU-rendered camera preview; never modifies ARKit's pose or camera
/// buffers. The underlying ARSCNView remains the raw-camera fallback.
@MainActor final class SkyARCityPreview: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    private weak var source: ARSCNView?
    private let context: CIContext?
    private let queue: MTLCommandQueue?
    private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
    private var link: CADisplayLink?
    private var active = false
    private var manual = 0.0
    private var busy = false
    private var lastFrame = -Double.infinity
    private var lastFresh = -Double.infinity
    private var lastSample = -Double.infinity
    private var luminance: Double?
    private var generation = 0

    init(source: ARSCNView) {
        self.source = source
        let device = MTLCreateSystemDefaultDevice()
        queue = device?.makeCommandQueue()
        context = device.map { CIContext(mtlDevice: $0,
            options: [.cacheIntermediates: false, .workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!]) }
        super.init(frame: source.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        isOpaque = false
        backgroundColor = .clear
        metalLayer.device = device
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.colorspace = rgb
        metalLayer.framebufferOnly = false
        metalLayer.isOpaque = false
        metalLayer.maximumDrawableCount = 2
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(enabled: Bool, manualDimming: Double) {
        manual = manualDimming
        guard enabled != active else { return }
        active = enabled
        if enabled { begin() } else { end() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil && active { begin() } else { end() }
    }

    private func begin() {
        guard link == nil, window != nil, context != nil, queue != nil else { return }
        lastFrame = -.infinity
        lastFresh = -.infinity
        lastSample = -.infinity
        luminance = nil
        let displayLink = CADisplayLink(target: self, selector: #selector(drawFrame(_:)))
        displayLink.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
        displayLink.add(to: .main, forMode: .common)
        link = displayLink
    }

    func end() {
        generation += 1
        link?.invalidate()
        link = nil
        isHidden = true
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        resizeDrawable()
    }

    private func resizeDrawable() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        // Keep a high-resolution preview while bounding GPU work on new phones.
        let scale = min(window?.screen.scale ?? 2, 1536 / max(bounds.width, bounds.height))
        let size = CGSize(width: max(1, (bounds.width*scale).rounded()),
                          height: max(1, (bounds.height*scale).rounded()))
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
    }

    @objc private func drawFrame(_ tick: CADisplayLink) {
        guard active, UIApplication.shared.applicationState == .active,
              let source, let frame = source.session.currentFrame, let context, let queue,
              bounds.width > 0, bounds.height > 0 else {
            isHidden = true
            return
        }
        guard frame.timestamp != lastFrame else {
            // Never leave yesterday's camera image in place if tracking pauses.
            if tick.timestamp-lastFresh > 0.3 { isHidden = true }
            return
        }
        guard !busy else { return }
        lastFrame = frame.timestamp
        lastFresh = tick.timestamp
        let orientationValue = source.window?.windowScene?.interfaceOrientation ?? .portrait
        let orientation = orientationValue == .unknown ? UIInterfaceOrientation.portrait : orientationValue
        let display = frame.displayTransform(for: orientation, viewportSize: source.bounds.size)

        if frame.timestamp-lastSample >= 0.25 {
            lastSample = frame.timestamp
            if let sample = Self.sampleBackground(frame.capturedImage, display: display) {
                luminance = luminance.map { $0*0.72 + sample*0.28 } ?? sample
            }
        }
        let strength = SkyARCameraTone.strength(background: luminance ?? 0, manual: manual)
        // The raw camera is ideal when the filter has nothing to correct;
        // avoid a second GPU camera pass in daylight or a very dark sky.
        guard strength > 0.015 else { isHidden = true; return }

        // Hidden views can defer layout; ensure the first frame also has a
        // correctly-sized drawable before enabling the filtered surface.
        resizeDrawable()
        let original = CIImage(cvPixelBuffer: frame.capturedImage)
        let srcWidth = original.extent.width, srcHeight = original.extent.height
        let size = metalLayer.drawableSize
        guard srcWidth > 0, srcHeight > 0, size.width > 0, size.height > 0 else { return }

        // Exactly the same normalized top-left → bottom-left transformation
        // used by the classifier; use render-target pixel dimensions rather
        // than screen points. The existing SwiftUI zoom scales both previews.
        let transform = CGAffineTransform(a: size.width*display.a/srcWidth,
                                         b: -size.height*display.b/srcWidth,
                                         c: -size.width*display.c/srcHeight,
                                         d: size.height*display.d/srcHeight,
                                         tx: size.width*(display.c+display.tx),
                                         ty: size.height*(1-display.d-display.ty))
        let s = CGFloat(strength)
        let coefficients = CIVector(x: 0, y: 1-s, z: 2*s, w: -s)
        let corrected = original.applyingFilter("CIColorPolynomial", parameters: [
            "inputRedCoefficients": coefficients, "inputGreenCoefficients": coefficients,
            "inputBlueCoefficients": coefficients,
            "inputAlphaCoefficients": CIVector(x: 0, y: 1, z: 0, w: 0)
        ]).transformed(by: transform)
        let rect = CGRect(origin: .zero, size: size)

        isHidden = false
        guard let drawable = metalLayer.nextDrawable(), let command = queue.makeCommandBuffer() else {
            isHidden = true
            return
        }
        busy = true
        let epoch = generation
        context.render(corrected.cropped(to: rect), to: drawable.texture,
                       commandBuffer: command, bounds: rect, colorSpace: rgb)
        command.present(drawable)
        command.addCompletedHandler { [weak self] result in
            let failed = result.status != .completed
            Task { @MainActor in
                guard let self else { return }
                self.busy = false
                if failed && self.generation == epoch { self.isHidden = true }
            }
        }
        command.commit()
    }

    /// Sample only the upper sky-ish portion visible in the *actual* crop.
    /// The percentile ignores isolated highlights (e.g. Moon, lamps).
    private static func sampleBackground(_ pixel: CVPixelBuffer, display: CGAffineTransform) -> Double? {
        let format = CVPixelBufferGetPixelFormatType(pixel)
        let full = format == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        guard full || format == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
              CVPixelBufferGetPlaneCount(pixel) > 0,
              abs(display.a*display.d-display.b*display.c) > 0.00001,
              CVPixelBufferLockBaseAddress(pixel, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pixel, .readOnly) }
        let w = CVPixelBufferGetWidthOfPlane(pixel, 0)
        let h = CVPixelBufferGetHeightOfPlane(pixel, 0)
        let stride = CVPixelBufferGetBytesPerRowOfPlane(pixel, 0)
        guard w > 0, h > 0, let bytes = CVPixelBufferGetBaseAddressOfPlane(pixel, 0)?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let inverse = display.inverted()
        var samples: [Double] = []
        samples.reserveCapacity(480)
        for row in 0..<20 {
            for col in 0..<24 {
                let p = CGPoint(x: (CGFloat(col)+0.5)/24,
                                y: 0.08+0.62*(CGFloat(row)+0.5)/20).applying(inverse)
                guard p.x >= 0, p.x < 1, p.y >= 0, p.y < 1 else { continue }
                let value = Double(bytes[Int(p.y*CGFloat(h))*stride + Int(p.x*CGFloat(w))])
                samples.append(SkyARCameraTone.clamp(full ? value/255 : (value-16)/219))
            }
        }
        return SkyARCameraTone.backgroundSample(samples)
    }
}
