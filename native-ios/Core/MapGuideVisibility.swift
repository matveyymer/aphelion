import Foundation

enum MapGuideVisibility {
    static let preferenceKey="graphics.orbitBrightness"
    static let defaultBrightness=1.0
    static let brightnessRange=0.25...2.0

    static func opacity(apparentDistance:Double,important:Bool,brightness:Double)->Double {
        let value=brightness.isFinite ? brightness : defaultBrightness
        let base=0.16*max(brightnessRange.lowerBound,min(brightnessRange.upperBound,value))
        if important || apparentDistance>=20 {return base}
        guard apparentDistance>5 else{return 0}
        let t=(apparentDistance-5)/15
        return base*t*t*(3-2*t)
    }
}

enum MapDetailVisibility {
    private static func smooth(_ value:Double)->Double {
        let t=min(1,max(0,value))
        return t*t*(3-2*t)
    }

    // World range, not distance between two points on the screen.
    static func rangeOpacity(distance:Double,reference:Double,strength:Double,priority:Bool)->Double {
        if priority || strength<=0 {return 1}
        guard distance.isFinite,reference.isFinite,reference>0 else{return 0}
        return 1-min(1,strength)*smooth((distance/reference-1.8)/3.2)
    }

    // Both projections store depth increasing toward the eye.
    static func limbOpacity(separation:Double,opaqueRadius:Double,pointDepth:Double,
                            bodyDepth:Double,padding:Double)->Double {
        guard pointDepth<bodyDepth,opaqueRadius>0 else{return 1}
        return smooth((separation-opaqueRadius-max(0,padding))/3)
    }
}
