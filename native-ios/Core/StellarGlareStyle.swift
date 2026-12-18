import Foundation

/// Screen-space display cues, never a change in a star's physical radius or flux.
enum StellarGlareStyle {
    static func extent(radius:Double,shortEdge:Double,pointsToPixels:Double=1,spread:Double=1)->Double {
        guard radius.isFinite,radius>0,shortEdge.isFinite,shortEdge>0,
              pointsToPixels.isFinite,pointsToPixels>0,spread.isFinite,spread>0 else {return 0}
        return radius+min(max(7*pointsToPixels,radius*0.46)*spread,shortEdge*0.17*min(1.5,spread))
    }
    static func strength(kind:Float,radius:Double)->Double {
        guard radius.isFinite,radius>0 else {return 0}
        let prominence=min(1,max(0,(radius-3)/38))
        let intensity=0.33+0.83*prominence
        switch kind {
        case ProceduralAppearance.Kind.star.rawValue:return intensity
        case ProceduralAppearance.Kind.whiteDwarf.rawValue:return intensity*0.86
        case ProceduralAppearance.Kind.brownDwarf.rawValue:return intensity*0.18
        default:return 0
        }
    }
}
