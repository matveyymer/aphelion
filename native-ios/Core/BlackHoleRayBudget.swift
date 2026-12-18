import Foundation

/// Limits expensive lensing samples, not the resolution of the final image.
struct BlackHoleRayBudget {
    let kerr: Bool
    private(set) var samples: Double
    private var elapsedEMA: Double?
    private var fastFrames = 0
    private var slowFrames = 0

    init(kerr:Bool) {
        self.kerr=kerr
        samples=kerr ? 315_000 : 430_000
    }

    func size(width:Int,height:Int,moving:Bool)->(Int,Int) {
        let budget = moving ? min(samples,kerr ? 210_000:315_000) : samples
        let factor=min(1,sqrt(budget/(Double(width)*Double(height))))
        func dimension(_ native:Int)->Int {
            min(native,max(2,Int((Double(native)*factor/8).rounded())*8))
        }
        return (dimension(width),dimension(height))
    }

    /// Only charge frames that actually traced the expensive geometry.
    mutating func recordGPUTime(_ seconds:Double) {
        guard seconds.isFinite,seconds>0 else {return}
        let mean=elapsedEMA.map{$0*0.63+min(0.30,seconds)*0.37} ?? seconds
        elapsedEMA=mean
        if mean>0.032 {
            slowFrames+=1; fastFrames=0
            if slowFrames>=2 {
                samples=max(105_000,samples*max(0.52,min(0.85,0.024/mean)))
                slowFrames=0; elapsedEMA=nil
            }
        } else if mean<0.016 {
            fastFrames+=1; slowFrames=0
            if fastFrames>=22 {
                samples=min(kerr ? 670_000:950_000,samples*1.08)
                fastFrames=0
            }
        } else {
            fastFrames=0; slowFrames=0
        }
    }
}
