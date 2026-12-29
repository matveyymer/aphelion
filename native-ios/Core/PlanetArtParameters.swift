import Foundation

/// A purely visual recipe. It is not a measurement, atmosphere prediction,
/// habitability score, orbital parameter, or evidence of water or life.
struct PlanetArtParameters: Codable, Equatable, Sendable {
    let terrainScale: Float
    let relief: Float
    let ocean: Float
    let cloud: Float

    init?(terrainScale: Double, relief: Double, ocean: Double, cloud: Double) {
        guard [terrainScale, relief, ocean, cloud].allSatisfy(\.isFinite) else { return nil }
        self.terrainScale=Float(min(1.65,max(0.65,terrainScale)))
        self.relief=Float(min(1.12,max(0.64,relief)))
        self.ocean=Float(min(0.79,max(0.42,ocean)))
        self.cloud=Float(min(0.78,max(0.26,cloud)))
    }

    /// Reject invalid cached data (including old schemas). No model result is
    /// allowed to change a planet's material family or evidence.
    var validated: Self? {
        Self(terrainScale:Double(terrainScale),relief:Double(relief),
             ocean:Double(ocean),cloud:Double(cloud))
    }

    static func fallback(seed:Float,temperature:Float) -> Self {
        let s=Double(min(1,max(0,seed.isFinite ? seed : 0.5)))
        let t=Double(min(320,max(190,temperature.isFinite && temperature>0 ? temperature : 250)))
        // The colder alternatives have more ice in the shader. Vary continent
        // count and weather independently rather than repeating Earth's image.
        let detail=0.5+0.5*sin(s*25.39+0.7)
        let clouds=0.5+0.5*sin(s*14.23+1.6)
        return Self(terrainScale:0.72+0.86*s,relief:0.71+0.40*detail,
                    ocean:0.51+0.24*(0.5+0.5*sin(s*17.27)),
                    cloud:0.36+0.27*clouds+0.05*(t-190)/130)!
    }
}

/// A curated visual scenario for catalogued potentially rocky temperate /
/// habitable-zone worlds. This deliberately is NOT an automatic HZ calculator:
/// equilibrium temperature alone is insufficient and disputed detections,
/// giants, and uncertain envelope-sized objects should not acquire oceans.
enum TerrestrialScenario {
    static let worldIDs:Set<String> = [
        "proximab","t1e","t1f","t1g","tgb","tgc",
        "r128b","g1061c","g1061d","w1061c"
    ]
    static func supports(_ body:Catalog.Body,evidence:BodyEvidence.Record?,
                         material:ProceduralAppearance.Kind) -> Bool {
        guard body.category=="exo",worldIDs.contains(body.id),material == .exoRock,
              evidence?.status != .refuted,evidence?.status != .controversial,
              evidence?.status != .candidate else { return false }
        let radius=evidence?.renderingValue(.radiusEarth,allowEstimate:true)
            ?? body.radius.map{$0/6371}
        if let radius,(!radius.isFinite || radius>2.05) { return false }
        let mass=evidence?[.massEarth]
        if let mass,mass.value.isFinite,mass.value>8 {return false}
        let temperature=evidence?.renderingValue(.temperatureK,allowEstimate:true) ?? body.temperature
        if let temperature,temperature.isFinite,temperature>0,
           !(175...330).contains(temperature) {return false}
        return true
    }
}
