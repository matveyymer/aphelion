import Foundation

/// Use the short edge for framing so the same scene is not heavily cropped in portrait.
enum CosmicProjection {
    /// World-space observer for the render and view-dependent dust. All scenes
    /// orbit the same origin; a galactic-centre reticle is not a physical disc.
    static func orbitEye(distance:Double,yaw:Double,pitch:Double)->Vector {
        distance*Vector(cos(pitch)*sin(yaw),sin(pitch),cos(pitch)*cos(yaw))
    }

    static func focalLength(width: Int, height: Int) -> Double {
        Double(max(1,min(width,height))) / (2*tan(0.4))
    }
}
