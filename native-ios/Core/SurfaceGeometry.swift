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
    /// Artist-facing width in incidence-cosine units, independently of
    /// the decorative shell's size. Never used for eclipse/orbit geometry.
    private static let twilightWidths: [String:Float] = [
        "venus":0.32, "earth":0.115, "mars":0.038, "titan":0.39,
        "jupiter":0.18, "saturn":0.16, "uranus":0.17, "neptune":0.19,
        "pluto":0.024, "triton":0.014
    ]

    static func twilightWidth(for id:String, proceduralAtmosphere:SIMD4<Float>?) -> Float {
        if let envelope=proceduralAtmosphere, envelope.w.isFinite, envelope.w>0 {
            return min(0.28,max(0.09,0.055+1.65*envelope.w))
        }
        return twilightWidths[id] ?? 0
    }

    static let flattening: [String:Double] = ["jupiter":0.06487,"saturn":0.09796,"uranus":0.0229,"neptune":0.0171]
    static let elongation: [String:Double] = ["haumea":1.38,"phobos":1.14,"deimos":1.12,"amalthea":1.3,"hyperion":1.24,"janus":1.08,"epimetheus":1.1,"himalia":1.1,"nix":1.2,"hydra":1.2]

    struct Sphere {
        let position: Vector // in target radii, relative to target centre
        let radius: Double
    }
    struct ExtraLight {
        let direction:Vector
        let ratio:Double
        let tint:SIMD3<Float>
    }
    struct Planetshine {
        /// Direction from satellite to reflector; irradiance relative to an unobstructed primary.
        let direction: Vector
        let irradianceRatio: Double
    }
    struct Lighting {
        var source: Sphere?
        var occluders: [Sphere] = []
        var extraLights: [ExtraLight] = []
        var planetshine: Planetshine?
    }

    // Only explicitly identified multiple systems; no fabricated companions.
    private static let multipleSystems = [
        ["acA","acB","proxima"],["sirius","sirb"],["procyon","procb"],["cyg61","cygb"]
    ]
    static func relativeFlux(radius:Double,temperature:Double,distance:Double,
                             primaryRadius:Double,primaryTemperature:Double,primaryDistance:Double)->Double? {
        let values=[radius,temperature,distance,primaryRadius,primaryTemperature,primaryDistance]
        guard values.allSatisfy({$0.isFinite && $0>0}) else{return nil}
        let ratio=pow(radius/primaryRadius,2)*pow(temperature/primaryTemperature,4)*pow(primaryDistance/distance,2)
        return ratio.isFinite ? ratio:nil
    }

    // Centre-of-target eclipse approximation for secondary stars. The
    // brightest blocked fraction is used, not a sum that double-counts overlap.
    static func visibleFraction(source:Vector,radius:Double,occluders:[Sphere])->Double {
        let distance=norm(source)
        guard radius>0,distance>radius,let direction=RotationModel.unit(source) else{return 1}
        let angular=asin(min(1,radius/distance))
        var blocked=0.0
        for o in occluders {
            let d=norm(o.position)
            guard o.radius>0,d>o.radius,d<distance,let unit=RotationModel.unit(o.position),
                  dot(unit,direction)>0 else{continue}
            let separation=atan2(norm(cross(unit,direction)),dot(unit,direction))
            blocked=max(blocked,blockedFraction(star:angular,occluder:asin(min(1,o.radius/d)),separation:separation))
        }
        return 1-blocked
    }

    static func companionLights(for id:String,catalog:Catalog,positions:[String:Vector],evidence:BodyEvidence?)->[ExtraLight] {
        let sourceID=Illumination.source(for:id,catalog:catalog)
        guard let system=multipleSystems.first(where:{$0.contains(sourceID)}),id != sourceID,
              let p=positions[id],let primary=positions[sourceID],
              let r0=catalog.objects.first(where:{$0.id==sourceID})?.radius,
              let t0=evidence?.bodies[sourceID]?.renderingValue(.temperatureK,allowEstimate:true) else{return []}
        let d0=norm(primary-p)
        return system.filter{$0 != sourceID && $0 != id}.compactMap { key in
            guard let body=catalog.objects.first(where:{$0.id==key}),let radius=body.radius,
                  let pos=positions[key],let direction=RotationModel.unit(pos-p),
                  let temperature=evidence?.bodies[key]?.renderingValue(.temperatureK,allowEstimate:true),
                  let ratio=relativeFlux(radius:radius,temperature:temperature,distance:norm(pos-p),
                                         primaryRadius:r0,primaryTemperature:t0,primaryDistance:d0) else{return nil}
            // All radii and offsets in AU for this disk calculation.
            let kmAU=149597870.7
            let occluders=catalog.objects.compactMap { object -> Sphere? in
                guard object.id != id,object.id != key,
                      !["craft","scope","meteor"].contains(object.category),
                      let q=positions[object.id],let r=object.radius,r>0 else{return nil}
                return Sphere(position:q-p,radius:r/kmAU)
            }
            let visible=visibleFraction(source:pos-p,radius:radius/kmAU,occluders:occluders)
            return ExtraLight(direction:direction,ratio:min(4,ratio*visible),
                              tint:ProceduralAppearance.illuminationTint(for:body,evidence:evidence?.bodies[key]))
        }.sorted{$0.ratio>$1.ratio}
    }

    /// First-order visible-light model: geometric albedo times the Lambert disk phase,
    /// apparent area and the ratio of primary irradiances at reflector and target.
    /// Distances/radius in the same units. The phase angle is measured at the reflector.
    static func reflectedIrradiance(star:Vector,reflector:Vector,target:Vector,radius:Double,albedo:Double)->Double? {
        let toStar=star-reflector,toTarget=target-reflector
        let starDistance=norm(toStar),moonDistance=norm(toTarget),primaryDistance=norm(star-target)
        guard [radius,albedo,starDistance,moonDistance,primaryDistance].allSatisfy({$0.isFinite && $0>0}),
              starDistance>radius,moonDistance>radius else{return nil}
        let cosine=max(-1,min(1,dot(toStar/starDistance,toTarget/moonDistance)))
        let angle=acos(cosine)
        let phase=cosine <= -1+1e-12 ? 0 : max(0,(sin(angle)+(Double.pi-angle)*cosine)/Double.pi)
        let ratio=albedo*phase*pow(radius/moonDistance,2)*pow(primaryDistance/starDistance,2)
        return ratio.isFinite ? ratio:nil
    }

    private static func reflectedLight(for moon:Catalog.Body,lookup:[String:Catalog.Body],positions:[String:Vector],
                                       primary:Vector,primaryID:String,evidence:BodyEvidence?)->Planetshine? {
        guard moon.category == "moon",let host=moon.parent,let planet=lookup[host],
              ["planet","dwarf","exo"].contains(planet.category),
              let p=positions[host],let m=positions[moon.id],let direction=RotationModel.unit(p-m),
              let record=evidence?.bodies[host],
              let albedo=record.renderingValue(.geometricAlbedo,allowEstimate:true),
              let km=record.renderingValue(.radiusKm,allowEstimate:true) ?? planet.radius else{return nil}
        let au=149597870.7,radius=km/au
        guard let ratio=reflectedIrradiance(star:primary,reflector:p,target:m,radius:radius,albedo:albedo),
              ratio>0 else{return nil}
        // Foreground blockers between the satellite and its planet. Do not use a
        // centre-point solar eclipse at the planet to darken its whole hemisphere:
        // a moon transit ordinarily shadows only a small patch of the reflector.
        let blockers=lookup.values.compactMap { body -> Sphere? in
            guard body.id != moon.id,body.id != host,body.id != primaryID,
                  !["craft","scope","meteor"].contains(body.category),
                  let position=positions[body.id],let km=body.radius,km>0 else{return nil}
            return Sphere(position:position-m,radius:km/au)
        }
        let visible=visibleFraction(source:p-m,radius:radius,occluders:blockers)
        guard visible>0 else{return nil}
        return Planetshine(direction:direction,irradianceRatio:ratio*visible)
    }

    static func lighting(for id:String,catalog:Catalog,positions:[String:Vector],evidence:BodyEvidence?=nil)->Lighting {
        let lookup=Dictionary(uniqueKeysWithValues:catalog.objects.map{($0.id,$0)})
        let sourceID=Illumination.source(for:id,catalog:catalog)
        guard id != sourceID,let p=positions[id],let body=lookup[id],let r=body.radius,r>0,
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
        let planetshine=reflectedLight(for:body,lookup:lookup,positions:positions,primary:s,
                                       primaryID:sourceID,evidence:evidence)
        return Lighting(source:source,occluders:candidates.sorted{$0.1<$1.1}.prefix(4).map{$0.0},planetshine:planetshine)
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
