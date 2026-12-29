import Foundation

/// Rendering priors, never inputs to orbital calculations. Spectral-class temperatures
/// are coarse look-up ranges, not measured effective temperatures for individual stars.
struct ProceduralAppearance {
    // Keep the material codes in sync with Surface.metal.
    enum Kind: Float {
        case rock = 0, ice = 1, giant = 2, star = 3, exoRock = 4, exoGiant = 5
        case whiteDwarf = 6, brownDwarf = 7, compact = 8, exoNeptune = 9, comet = 20

        var hasExoplanetEnvelope: Bool { self == .exoGiant || self == .exoNeptune }
    }
    /// Artistic regimes only. Identical codes are used in Surface.metal.
    enum Style: Float {
        case plain=0, fractured=1, frost=2, baked=3, lava=4
        case subNeptune=5, neptune=6, banded=7, irradiated=8, youngGiant=9, rubble=10
        case iceHighlands=11, iceFractures=12, iceBasin=13, impacts=14, escarpments=15, terrestrialScenario=16
    }
    let kind: Kind
    let style: Style
    let seed: Float
    let thermal: Float  // Exoplanets: equilibrium temperature (K); compact objects: 2GM/(Rc²).
    let traits: SIMD4<Float> // scale, contrast, band multiplier (giants) / lava prior (rock), gravity proxy
    let tint: SIMD3<Float>?  // nil = catalog color
    let terrainArt: PlanetArtParameters?
    var excludesAtlas: Bool { kind != .comet && kind.rawValue >= Kind.star.rawValue }

    init(kind:Kind,seed:Float,thermal:Float,traits:SIMD4<Float>,tint:SIMD3<Float>?,style:Style = .plain,terrainArt:PlanetArtParameters? = nil) {
        self.kind=kind;self.style=style;self.seed=seed;self.thermal=thermal;self.traits=traits;self.tint=tint;self.terrainArt=terrainArt
    }

    /// Display-only limb color and fractional extension past the disk.
    /// Swift sends one value to both the shader and the map's clipping rectangle.
    var envelopeAtmosphere: SIMD4<Float>? {
        // This pale limb belongs to the explicit hypothetical terrestrial scenario only.
        if style == .terrestrialScenario { return SIMD4<Float>(0.22,0.43,0.68,0.027) }
        guard kind.hasExoplanetEnvelope, let tint else { return nil }
        if kind == .exoNeptune {
            let temperatureMix = thermal > 0 ? min(1,max(0,(thermal-160)/1050)) : 0.25
            let cool = SIMD3<Float>(0.45,0.68,0.85), warm = SIMD3<Float>(0.75,0.64,0.61)
            let veil = cool+(warm-cool)*temperatureMix
            let diffuse:Float=style == .subNeptune ? 0.012:0
            return SIMD4((0.44*tint+0.56*veil)*0.42, max(0.043,0.084+diffuse-0.013*traits.w))
        }
        let reference=style == .irradiated ? SIMD3<Float>(0.70,0.53,0.43):SIMD3<Float>(0.53,0.61,0.69)
        let haze=tint+(reference-tint)*0.48
        return SIMD4(haze*0.50, max(0.015,0.049-0.009*traits.w))
    }

    /// Illustrative high cloud opacity, independent of the base bands and limb haze.
    /// Unknown solid-planet atmospheres do not receive clouds or fog by default.
    var upperCloudOpacity: Float {
        switch style {
        case .terrestrialScenario: return terrainArt?.cloud ?? 0.5
        case .subNeptune: return 0.49+0.25*seed
        case .neptune: return 0.23+0.24*seed
        case .banded: return 0.08+0.44*seed
        case .irradiated, .youngGiant: return 0.0 // keep their separate aerosol/patch models
        default: return 0.0
        }
    }

    // Art direction for unmapped surfaces. Icy classification is based on the
    // broad composition, not on the seed, surface color, or a known elevation map.
    private static let localIceStyles: [String:Style] = [
        "pluto":.iceBasin, "triton":.iceFractures, "eris":.frost,
        "makemake":.iceBasin, "haumea":.iceHighlands, "gonggong":.iceHighlands,
        "quaoar":.iceFractures, "sedna":.iceHighlands,
        "europa":.iceFractures, "enceladus":.iceFractures, "ariel":.iceFractures,
        "miranda":.iceHighlands, "ganymede":.iceHighlands,
        "dione":.iceFractures, "iapetus":.iceHighlands,
        "charon":.iceHighlands, "callisto":.impacts, "mimas":.impacts,
        "tethys":.impacts, "rhea":.impacts, "umbriel":.impacts,
        "titania":.impacts, "oberon":.impacts, "hyperion":.impacts
    ]

    private struct Spectrum {
        let color: SIMD3<Float>
        let scale, contrast: Float
    }

    /// Display-only three-wavelength Planck approximation, white-balanced at 5772 K.
    /// This is not a CIE colour matching integration or measured stellar spectrum.
    static func blackbodyTint(kelvin: Double) -> SIMD3<Float> {
        let t = min(40000,max(1000,kelvin.isFinite ? kelvin : 5772))
        func sample(_ nm: Double) -> Double {
            expm1(14387769/(nm*5772))/expm1(14387769/(nm*t))
        }
        let r=sample(650), g=sample(550), b=sample(450)
        let m=max(r,max(g,b))
        return SIMD3(Float(r/m),Float(g/m),Float(b/m))
    }

    /// GM in km³/s², radius in km. Keep the prior for missing or invalid data.
    /// The bounded interval is the renderer's validity domain, not a physical mass bound.
    static func compactness(gm: Double?, radius: Double?, radio: Bool) -> Float {
        let prior: Float = radio ? 0.36 : 0.34
        guard let gm,let radius,gm.isFinite,radius.isFinite,gm>0,radius>0 else {return prior}
        let u=2*gm/(radius*299792.458*299792.458)
        guard u.isFinite,u>0,u<1 else {return prior}
        return Float(min(0.55,max(0.15,u)))
    }

    /// Days per turn; only a rendering prior for jet/band spacing, not fluid dynamics.
    static func bandMultiplier(rotation: Double?) -> Float {
        guard let rotation,rotation.isFinite,abs(rotation)>0 else {return 1}
        return Float(min(1.55,max(0.65,1+0.22*log2(0.6/max(0.05,abs(rotation))))))
    }

    // OBAFGKMLT sequence + coarse luminosity class, using class ranges only.
    // Do not infer stellar activity or an unseen atmosphere from the type alone.
    private static func spectrum(_ type: String?, radius: Double?, temperature: Double?) -> Spectrum? {
        let t = type ?? ""
        if t.contains("Белый карлик") {
            let t = temperature.flatMap { $0.isFinite && $0>0 ? $0:nil } ?? 10000
            return Spectrum(color:blackbodyTint(kelvin:t),scale:0.65,contrast:0.05)
        }
        let letter = t.split(separator:"(",maxSplits:1).dropFirst().first?.first
        let subclass = t.split(separator:"(",maxSplits:1).dropFirst().first?.dropFirst().first?.wholeNumberValue ?? 5
        let f = Float(subclass)/10
        let estimate: Double
        let micro: Float
        let sub=Double(f)
        switch letter {
        case "O": estimate=40000-10000*sub; micro=0.12
        case "B": estimate=30000-20000*sub; micro=0.17
        case "A": estimate=10000-2500*sub; micro=0.28
        case "F": estimate=7500-1500*sub; micro=0.70
        case "G": estimate=6000-800*sub; micro=0.87
        case "K": estimate=5200-1500*sub; micro=0.95
        case "M": estimate=3700-1300*sub; micro=1.0
        case "L": estimate=2400-1000*sub; micro=0.9
        case "T","Y": estimate=1400-400*sub; micro=0.9
        default:
            guard let temperature,temperature.isFinite,temperature>0 else {return nil}
            estimate=temperature; micro=0.55
        }
        let kelvin=temperature.flatMap { $0.isFinite && $0>0 ? $0:nil } ?? estimate
        let c=blackbodyTint(kelvin:kelvin)
        let r = radius ?? 696_340
        let radiusScale = Float(min(1.5,max(0.22,1.0/pow(max(r/696_340,0.07),0.42))))
        return Spectrum(color:c,scale:radiusScale,contrast:micro)
    }

    static func illuminationTint(for host: Catalog.Body?, evidence: BodyEvidence.Record? = nil) -> SIMD3<Float> {
        guard let host,host.id != "sun",
              let s=spectrum(host.type,radius:host.radius,temperature:evidence?.renderingValue(.temperatureK,allowEstimate:true) ?? host.temperature) else {return SIMD3(repeating:1)}
        // White-balanced display, not a photometric RGB prediction.
        return SIMD3(repeating:0.43)+0.57*s.color
    }

    static func make(for b: Catalog.Body, fallback: SIMD3<Float>, evidence: BodyEvidence.Record? = nil, art: PlanetArtParameters? = nil) -> Self {
        var hash: UInt32 = 2166136261
        for byte in b.id.utf8 { hash = (hash ^ UInt32(byte)) &* 16777619 }
        // Avalanche the FNV hash before mapping its top 24 bits to Float.
        hash ^= hash >> 16; hash = hash &* 0x7feb352d
        hash ^= hash >> 15; hash = hash &* 0x846ca68b; hash ^= hash >> 16
        let seed=Float(hash >> 8)/16777216
        let radius=b.radius.flatMap { $0.isFinite && $0>0 ? $0:nil } ?? 0
        if b.category == "comet" {
            return Self(kind:.comet,seed:seed,thermal:0,
                        traits:CometAppearance.nucleusTraits(id:b.id,radiusKm:radius,seed:seed),tint:nil)
        }
        if let period=b.pulsarPeriod,period>0 {
            return Self(kind:.compact,seed:seed,
                        thermal:compactness(gm:b.gm,radius:b.radius,radio:b.pulsarRadio ?? false),
                        traits:.zero,tint:nil)
        }
        if b.id == "sun" {
            let temperature=evidence?.renderingValue(.temperatureK,allowEstimate:true) ?? 5772
            let solar=spectrum("Звезда (G2V)",radius:b.radius,temperature:temperature)
            return Self(kind:.star,seed:seed,thermal:0,
                        traits:SIMD4(solar?.scale ?? 1,solar?.contrast ?? 0.87,0,0),
                        tint:solar?.color ?? blackbodyTint(kelvin:5772))
        }
        if b.category == "star" && b.pulsarPeriod == nil {
            let wd=b.type?.contains("Белый карлик") == true
            let bd=b.type?.contains("Коричневый карлик") == true
            let p=spectrum(b.type,radius:b.radius,temperature:evidence?.renderingValue(.temperatureK,allowEstimate:true) ?? b.temperature)
            return Self(kind:wd ? .whiteDwarf:bd ? .brownDwarf:.star,seed:seed,thermal:0,
                        traits:SIMD4(p?.scale ?? 0.8,p?.contrast ?? 0.55,0,0),tint:p?.color)
        }
        if b.category == "exo" {
            // Measured quantities take priority. A mass lower limit may
            // rule out a smaller family, but is not a measured gravity.
            let publishedMass=evidence?.renderingValue(.massEarth)
            let lowerMass=evidence.flatMap { record -> Double? in
                guard record.status != .refuted,record.status != .controversial,record.status != .candidate,
                      let m=record[.massEarth],m.kind == .lowerLimit,m.value>0,m.value.isFinite
                else{return nil}
                return m.value
            }
            let catalogMass=(b.gm.flatMap { $0.isFinite && $0>0 ? $0:nil } ?? 0)/398600.435
            let knownMass=publishedMass ?? (lowerMass == nil && catalogMass>0 ? catalogMass:nil)
            let massForClass=knownMass ?? lowerMass ?? 0
            let measuredRadius=evidence?.renderingValue(.radiusEarth)
            let estimatedRadius=evidence?.renderingValue(.radiusEarth,allowEstimate:true)
            let radiusForClass=measuredRadius ?? radius/6371
            let hasEnvelope=radiusForClass >= 2.51 || massForClass >= 12
            // An estimated or placeholder radius cannot turn a measured
            // intermediate-mass planet into a Jupiter-size gas giant.
            let large=massForClass >= 65 || (measuredRadius ?? (massForClass == 0 ? radiusForClass:0)) >= 6.5
            let kind:Kind=hasEnvelope ? (large ? .exoGiant:.exoNeptune):.exoRock
            let temperature=evidence?.renderingValue(.temperatureK,allowEstimate:true) ?? b.temperature
            let t=Float(min(3000,max(0,temperature.flatMap { $0.isFinite ? $0:nil } ?? 0)))
            let r=max(0.25,measuredRadius ?? estimatedRadius ?? radius/6371)
            let gravity=Float(min(3.1,max(0.22,knownMass.map{$0/(r*r)} ?? pow(r,0.55))))
            let scale=Float(min(1.65,max(0.58,pow(r,0.20))))
            let type=b.type?.lowercased() ?? ""
            let terrestrial=TerrestrialScenario.supports(b,evidence:evidence,material:kind)
            let terrain=art?.validated ?? PlanetArtParameters.fallback(seed:seed,temperature:t)
            let style:Style
            if terrestrial {
                style = .terrestrialScenario
            } else if kind == .exoGiant {
                let shortPeriod=b.period.map{ $0.isFinite && abs($0)>0 && abs($0)<15 } ?? false
                if t>=900 && (shortPeriod || type.contains("горячий юпитер")) {
                    style = .irradiated
                } else {
                    // A directly imaged young giant can be hot from its own
                    // evolution. High catalog temperature alone isn't irradiation.
                    style = t>=850 && b.parent == "betapic" ? .youngGiant:.banded
                }
            } else if kind == .exoNeptune {
                let modestRadius=measuredRadius ?? estimatedRadius ?? radiusForClass
                style=(2.0...4.15).contains(modestRadius) && massForClass<24 ? .subNeptune:.neptune
            } else if t>=1400 && type.contains("лав") {
                style = .lava
            } else if t>=600 {
                style = .baked
            } else if t>0 && t<=245 {
                // Equilibrium temperature only selects a visual hypothesis.
                // Broad plains, raised terrain and rift systems are alternate art,
                // not a claim about exoplanet ice, tectonics, or an atmosphere.
                style = t<=190 ? .frost : (seed<0.43 ? .iceFractures:.iceHighlands)
            } else if t>0 {
                style = seed<0.32 ? .impacts : (seed<0.66 ? .escarpments:.fractured)
            } else {
                style = .fractured
            }
            if terrestrial {
                let blue=SIMD3<Float>(0.20,0.37,0.57)
                return Self(kind:kind,seed:seed,thermal:t,
                            traits:SIMD4(terrain.terrainScale,terrain.relief,terrain.ocean,gravity),
                            tint:blue,style:style,terrainArt:terrain)
            }
            let color=hasEnvelope ? fallback:fallback*0.76+SIMD3<Float>(0.19,0.16,0.13)
            let control:Float=hasEnvelope ? bandMultiplier(rotation:evidence?.renderingValue(.rotationDays) ?? b.rotation):(style == .lava ? 1:0)
            return Self(kind:kind,seed:seed,thermal:t,traits:SIMD4(art?.validated?.terrainScale ?? scale,art?.validated?.relief ?? (0.72+0.4*seed),control,gravity),
                        tint:color,style:style)
        }
        if let style=localIceStyles[b.id] {
            let scale=Float(min(1.45,max(0.74,pow(max(radius,100)/700,0.23))))
            let gravity=Float(min(1,max(0.22,(b.gm ?? 0)/(max(radius,100)*max(radius,100)*0.00981))))
            return Self(kind:.ice,seed:seed,thermal:0,traits:SIMD4(scale,0.8,0,gravity),tint:nil,style:style)
        }
        let kind:Kind=radius>20000 ? .giant:.rock
        let rock = b.category == "moon" || b.category == "dwarf" || b.category == "planet"
        let style:Style = !rock || kind == .giant ? .plain : radius<450 ? .rubble : .impacts
        let traits:SIMD4<Float> = style == .impacts ? SIMD4(1,0.8,0,0.55):.zero
        return Self(kind:kind,seed:seed,thermal:0,traits:traits,tint:nil,style:style)
    }
}
