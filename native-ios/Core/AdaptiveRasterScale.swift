import Foundation

/// Render-only pixel budget. Never changes simulation time, world coordinates,
/// particle counts, camera projection, or the user's chosen target FPS.
struct AdaptiveRasterScale {
    static let tiers: [Double] = [1, 0.85, 0.72, 0.62]
    private(set) var targetFPS = 30
    private var tier = 0
    private var smoothedGPUSeconds: Double?
    private var slow = 0
    private var fast = 0
    var scale: Double { Self.tiers[tier] }

    mutating func setTargetFPS(_ fps:Int) {
        let value=max(1,fps)
        guard value != targetFPS else { return }
        targetFPS=value
        tier=0
        resetSamples()
    }

    /// Ignore obsolete submissions (for example queued frames from the
    /// previous tier or frame-rate setting) as well as missing Metal timings.
    mutating func observe(gpuSeconds:Double,renderedScale:Double,fps:Int) {
        guard fps == targetFPS, renderedScale == scale,
              gpuSeconds.isFinite,gpuSeconds>0 else { return }
        let average=smoothedGPUSeconds.map { $0*0.8+gpuSeconds*0.2 } ?? gpuSeconds
        smoothedGPUSeconds=average
        let budget=1/Double(targetFPS)
        if average > budget*0.94 && tier < Self.tiers.count-1 {
            slow += 1;fast=0
            if slow>=10 {
                tier+=1
                resetSamples()
            }
        } else if tier>0 {
            // Estimate the *next* tier's pixel cost, not the current tier's.
            // Recover more slowly than dropping, to avoid thrashing or blur.
            let next=Self.tiers[tier-1]/scale
            if average*next*next < budget*0.70 {
                fast+=1;slow=0
                if fast>=90 {
                    tier-=1
                    resetSamples()
                }
            } else {slow=0;fast=0}
        } else {slow=0;fast=0}
    }

    private mutating func resetSamples() {
        smoothedGPUSeconds=nil;slow=0;fast=0
    }
}
