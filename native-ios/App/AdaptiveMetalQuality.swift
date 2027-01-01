import Foundation
import MetalKit

/// Metal reports real completed GPU timings on its callback queue. The
/// small lock protects only the quality policy, never drawable acquisition.
final class AdaptiveMetalQuality: @unchecked Sendable {
    private let lock=NSLock()
    private var policy=AdaptiveRasterScale()

    @MainActor func prepare(_ view:MTKView,adaptive:Bool,canResize:Bool=true,nativePixelScale:CGFloat?=nil)->Double? {
        let fps=view.preferredFramesPerSecond
        lock.lock()
        policy.setTargetFPS(fps)
        let quality=adaptive ? policy.scale:1
        lock.unlock()
        let pixelScale=Double(nativePixelScale ?? view.contentScaleFactor)
        let width=Double(view.bounds.width)*pixelScale*quality
        let height=Double(view.bounds.height)*pixelScale*quality
        guard width.isFinite,height.isFinite,width>0,height>0 else{return nil}
        let desired=CGSize(width:CGFloat(max(1,Int(width.rounded()))),
                           height:CGFloat(max(1,Int(height.rounded()))))
        // Both axes use the same scale. World-space projection and gesture
        // coordinates remain in points; the renderer handles pixel conversion.
        if view.drawableSize != desired {
            // Never resize a drawable pool while a previous frame is using it.
            guard canResize else{return nil}
            view.drawableSize=desired
        }
        return quality
    }

    func track(_ command:MTLCommandBuffer,scale:Double,fps:Int,adaptive:Bool) {
        guard adaptive else { return }
        command.addCompletedHandler { [weak self] result in
            guard let self,result.status == .completed else{return}
            let seconds=result.gpuEndTime-result.gpuStartTime
            self.lock.lock()
            self.policy.observe(gpuSeconds:seconds,renderedScale:scale,fps:fps)
            self.lock.unlock()
        }
    }
}
