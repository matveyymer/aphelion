import SwiftUI
import UIKit
import Combine

/// Root-owned session: switching tabs and temporarily covering the dock never
/// recreates the snow bank. None of the per-frame changes publish SwiftUI updates.
final class DockSnowSession: ObservableObject {
    static let preferenceKey = "interface.dockSnow"
    fileprivate var bank = DockSnowBank()
    fileprivate var flakes: [DockSnowFlake] = []
    fileprivate var spawnRemainder = 0.0
}

fileprivate struct DockSnowFlake {
    var x: CGFloat
    var y: CGFloat
    let speed: CGFloat
    let radius: CGFloat
    let phase: CGFloat
    let opacity: CGFloat
}

struct DockSnowOverlay: UIViewRepresentable {
    let session: DockSnowSession
    let active: Bool

    func makeUIView(context: Context) -> DockSnowSurface {
        DockSnowSurface(session: session)
    }

    func updateUIView(_ uiView: DockSnowSurface, context: Context) {
        uiView.setActive(active)
    }

    static func dismantleUIView(_ uiView: DockSnowSurface, coordinator: ()) {
        uiView.setActive(false)
    }
}

/// A noninteractive, low-cost overlay above the existing native tab bar.
/// Public UIKit tab-bar geometry is used rather than guessing a fixed screen Y.
final class DockSnowSurface: UIView {
    private let session: DockSnowSession
    private var displayLink: CADisplayLink?
    private var active = false
    private var lastTimestamp: CFTimeInterval?
    private var lastSearch: CFTimeInterval = -1
    private weak var tabBar: UITabBar?
    private var dock: CGRect?
    private var clock: CGFloat = 0

    init(session: DockSnowSession) {
        self.session = session
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { return nil }

    func setActive(_ value: Bool) {
        guard active != value else { return }
        active = value
        refreshLink()
        setNeedsDisplay()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        tabBar = nil
        lastSearch = -1
        refreshLink()
    }

    private func refreshLink() {
        if active && window != nil {
            if displayLink == nil {
                let link = CADisplayLink(target: self, selector: #selector(step(_:)))
                link.preferredFramesPerSecond = 30
                link.add(to: .main, forMode: .common)
                displayLink = link
            }
        } else {
            displayLink?.invalidate()
            displayLink = nil
            lastTimestamp = nil
            dock = nil
        }
    }

    private func visible(_ view: UIView) -> Bool {
        var current: UIView? = view
        while let node = current {
            if node.isHidden || node.alpha < 0.05 { return false }
            current = node.superview
        }
        return true
    }

    private func findBar(in root: UIView) -> UITabBar? {
        if let bar = root as? UITabBar, visible(bar), bar.bounds.width > 40,
           bar.bounds.height > 15 { return bar }
        for child in root.subviews.reversed() {
            if child === self || child.isHidden || child.alpha < 0.05 { continue }
            if let bar = findBar(in: child) { return bar }
        }
        return nil
    }

    private func dockFrame(at timestamp: CFTimeInterval) -> CGRect? {
        guard let window else { return nil }
        if timestamp - lastSearch >= 0.5 || lastSearch < 0 {
            tabBar = findBar(in: window)
            lastSearch = timestamp
        }
        guard let bar = tabBar, visible(bar), bar.window === window else { return nil }
        let frame = convert(bar.bounds, from: bar).intersection(bounds)
        guard !frame.isNull, frame.width > 40, frame.height > 15,
              frame.midY >= bounds.midY else { return nil }
        // In the floating-bar layout UIKit can report a full-width container.
        // Match the glass capsule's side margins rather than collecting in the
        // empty area beside it. Already-inset native frames need no extra margin.
        var edge: CGFloat = 0
        if #available(iOS 26.0, *) {
            if frame.width >= bounds.width - 8 { edge = frame.width * 0.053 }
            edge += 4
        }
        return CGRect(x: frame.minX + edge, y: frame.minY + 1,
                      width: frame.width - 2 * edge, height: frame.height)
    }

    private func surfaceY(_ fraction: CGFloat, in dock: CGRect) -> CGFloat {
        guard #available(iOS 26.0, *) else { return dock.minY }
        // Snow follows the round shoulder at each end of the floating capsule.
        let radius = min(24, dock.height * 0.40)
        let distance = min(fraction, 1 - fraction) * dock.width
        let horizontal = max(0, radius - max(0, distance))
        return dock.minY + radius - sqrt(max(0, radius * radius - horizontal * horizontal))
    }

    @objc private func step(_ link: CADisplayLink) {
        let dt = min(0.05, max(0, link.timestamp - (lastTimestamp ?? link.timestamp)))
        lastTimestamp = link.timestamp
        guard bounds.width > 0, bounds.height > 0 else { return }
        dock = dockFrame(at: link.timestamp)
        guard let dock else {
            setNeedsDisplay()
            return
        }
        clock += CGFloat(dt)
        session.spawnRemainder += dt * 13
        while session.spawnRemainder >= 1 {
            session.spawnRemainder -= 1
            if session.flakes.count < 90 {
                session.flakes.append(DockSnowFlake(
                    x: CGFloat.random(in: 0...bounds.width), y: -7,
                    speed: CGFloat.random(in: 48...104),
                    radius: CGFloat.random(in: 1.0...3.2),
                    phase: CGFloat.random(in: 0...6.28),
                    opacity: CGFloat.random(in: 0.32...0.86)))
            }
        }

        for index in session.flakes.indices.reversed() {
            var flake = session.flakes[index]
            let previousY = flake.y
            flake.y += flake.speed * CGFloat(dt)
            flake.x += sin(clock * 0.9 + flake.phase) * 13 * CGFloat(dt)
            let fraction = Double((flake.x - dock.minX) / dock.width)
            if session.bank.land(fraction: fraction, previousY: Double(previousY),
                                 nextY: Double(flake.y), surfaceY: Double(surfaceY(CGFloat(fraction), in: dock)),
                                 radius: Double(flake.radius)) ||
                flake.y - flake.radius > bounds.height ||
                flake.x < -18 || flake.x > bounds.width + 18 {
                session.flakes.remove(at: index)
            } else {
                session.flakes[index] = flake
            }
        }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard active, let dock, let context = UIGraphicsGetCurrentContext() else { return }
        let light = traitCollection.userInterfaceStyle == .light
        if session.bank.hasSnow {
            let path = CGMutablePath()
            let heights = session.bank.heights
            path.move(to: CGPoint(x: dock.minX, y: surfaceY(0, in: dock)))
            for (index, height) in heights.enumerated() {
                let fraction = CGFloat(index) / CGFloat(heights.count - 1)
                path.addLine(to: CGPoint(x: dock.minX + fraction * dock.width,
                                         y: surfaceY(fraction, in: dock) - CGFloat(height)))
            }
            for index in heights.indices.reversed() {
                let fraction = CGFloat(index) / CGFloat(heights.count - 1)
                path.addLine(to: CGPoint(x: dock.minX + fraction * dock.width,
                                         y: surfaceY(fraction, in: dock) + 1))
            }
            path.closeSubpath()
            context.saveGState()
            context.setShadow(offset: CGSize(width: 0, height: 1), blur: 2,
                              color: UIColor.black.withAlphaComponent(light ? 0.28 : 0.18).cgColor)
            context.setFillColor(UIColor.white.withAlphaComponent(0.91).cgColor)
            context.addPath(path)
            context.fillPath()
            context.restoreGState()
        }
        for flake in session.flakes {
            let box = CGRect(x: flake.x - flake.radius, y: flake.y - flake.radius,
                             width: flake.radius * 2, height: flake.radius * 2)
            context.setFillColor(UIColor.white.withAlphaComponent(flake.opacity).cgColor)
            context.fillEllipse(in: box)
            if light {
                context.setStrokeColor(UIColor.systemGray.withAlphaComponent(0.34).cgColor)
                context.setLineWidth(0.45)
                context.strokeEllipse(in: box)
            }
        }
    }
}
