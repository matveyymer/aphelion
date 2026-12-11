import Foundation

// Atmospheric colours and visible halo heights are the artistic parameters of v205.
enum SurfaceGeometry {
    static let atmosphere: [String:SIMD4<Float>] = [
        "venus": SIMD4(0.95,0.76,0.475,0.09),
        "earth": SIMD4(0.323,0.5525,0.85,0.055),
        "mars": SIMD4(0.38,0.248,0.18,0.026),
        "titan": SIMD4(0.85,0.527,0.187,0.07),
        "jupiter": SIMD4(0.27,0.246,0.21,0.02),
        "saturn": SIMD4(0.304,0.2816,0.208,0.02),
        "uranus": SIMD4(0.3575,0.598,0.637,0.04),
        "neptune": SIMD4(0.26,0.3575,0.65,0.04),
        "pluto": SIMD4(0.1925,0.2275,0.35,0.03),
        "triton": SIMD4(0.144,0.144,0.162,0.015)
    ]
    static let flattening: [String:Double] = ["jupiter":0.06487,"saturn":0.09796,"uranus":0.0229,"neptune":0.0171]
    static let elongation: [String:Double] = ["haumea":1.38,"phobos":1.14,"deimos":1.12,"amalthea":1.3,"hyperion":1.24,"janus":1.08,"epimetheus":1.1,"himalia":1.1,"nix":1.2,"hydra":1.2]

    struct Sphere {
        let position: Vector // in target radii, relative to target centre
        let radius: Double
    }
    struct Lighting {
        var source: Sphere?
        var occluders: [Sphere] = []
    }

    static func lighting(for id:String,catalog:Catalog,positions:[String:Vector])->Lighting {
        let lookup=Dictionary(uniqueKeysWithValues:catalog.objects.map{($0.id,$0)})
        let sourceID=Illumination.source(for:id,catalog:catalog)
        guard id != sourceID,let p=positions[id],let r=lookup[id]?.radius,r>0,
              let s=positions[sourceID],let sr=lookup[sourceID]?.radius,sr>0 else {return Lighting()}
        let kmAU=149597870.7
        let scale=kmAU/r
        let source=Sphere(position:(s-p)*scale,radius:sr/r)
        let dist=norm(source.position)
        guard dist>source.radius,let direction=RotationModel.unit(source.position) else{return Lighting()}
        let angular=asin(min(1,source.radius/dist))
        var candidates:[(Sphere,Double)]=[]
        for object in catalog.objects where object.id != id && object.id != sourceID {
            guard object.category != "craft",object.category != "scope",object.category != "meteor",
                  let q=positions[object.id],let radius=object.radius,radius>0 else{continue}
            let v=(q-p)*scale,length=norm(v),a=radius/r
            guard length>a,length<dist,let unit=RotationModel.unit(v),dot(unit,direction)>0 else{continue}
            let angle=atan2(norm(cross(unit,direction)),dot(unit,direction))
            // Include penumbral passages anywhere on the target's surface.
            let reach=angular+asin(min(1,a/length))+asin(min(1,1/length))+asin(min(1,1/dist))
            if angle<=reach {candidates.append((Sphere(position:v,radius:a),angle/reach))}
        }
        return Lighting(source:source,occluders:candidates.sorted{$0.1<$1.1}.prefix(4).map{$0.0})
    }

    // Fraction of a uniformly bright stellar disk blocked by one circular silhouette.
    // Small-angle disk approximation, also used by the Metal renderer.
    static func blockedFraction(star a:Double,occluder b:Double,separation d:Double)->Double {
        guard a>0,b>0,d>=0 else{return 0}
        if d>=a+b{return 0}
        if d<=abs(a-b){return min(1,(b*b)/(a*a))}
        let aa=a*a,bb=b*b,dd=d*d
        let x=acos(max(-1,min(1,(dd+aa-bb)/(2*d*a))))
        let y=acos(max(-1,min(1,(dd+bb-aa)/(2*d*b))))
        let area=aa*x+bb*y-0.5*sqrt(max(0,(-d+a+b)*(d+a-b)*(d-a+b)*(d+a+b)))
        return max(0,min(1,area/(Double.pi*aa)))
    }
}
