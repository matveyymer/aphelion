import Foundation

enum BlackHoleRaySampling {
    /// Zoom 1× uses the old uniform grid; 0.29× or farther has up to 2.35× local
    /// sample density at the centre, without increasing the geometry buffer.
    static func focus(at cameraDistance:Double)->Double {
        guard cameraDistance.isFinite else {return 0}
        let t=min(1,max(0,(cameraDistance-26)/64))
        return 1.35*t*t*(3-2*t)
    }

    // CPU mirrors of the shader transform, for projection and footprint regression tests.
    static func rayToScreen(_ ray:Double,focus:Double)->Double {
        ray/(1+focus*(1-abs(ray)))
    }

    static func screenToRay(_ screen:Double,focus:Double)->Double {
        (1+focus)*screen/(1+focus*abs(screen))
    }

    static func footprintScale(_ ray:Double,focus:Double)->Double {
        let d=1+focus*(1-abs(ray))
        return (1+focus)/(d*d)
    }
}
