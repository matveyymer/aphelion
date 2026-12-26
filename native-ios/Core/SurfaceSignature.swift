import Foundation

/// Stable art direction only. No value in this profile is used by ephemerides,
/// planet classification, radii, material evidence, or measured surface maps.
struct SurfaceSignature: Equatable {
    enum Family: Int, Hashable {
        case none=0, basalt=1, strata=2, basins=3, scarps=4, dunes=5, sulphur=6
        case icyMosaic=7, crevasses=8, icePlates=9, frostFields=10, iceBuriedImpacts=11, rubble=12
        case terrestrialWeather=13 // Earth only; overlays the cloud-free observing atlas
        case broadJets=20, quietBelts=21, hazyEnvelope=22, stormLanes=23, filamentClouds=24, hotShear=25, convective=26
        case solarCells=30, deepCells=31, activePatches=32, degenerate=33, patchyDwarf=34, redDwarfCells=35
        case cometTerraces=40, cometPits=41, cometFrost=42
    }
    let family: Family
    let macro: Float  // independent landform/jet scale
    let relief: Float // small-scale prominence, not elevation
    let contrast: Float
    var shader: SIMD4<Float> {SIMD4(Float(family.rawValue),macro,relief,contrast)}

    static func make(for body: Catalog.Body, appearance: ProceduralAppearance) -> Self {
        // Separate streams prevent one seed from making every parameter move in lockstep.
        var state:UInt32=0x811c9dc5
        for byte in body.id.utf8 {state=(state ^ UInt32(byte)) &* 16777619}
        func random() -> Float {
            state=state &+ 0x9e3779b9
            var x=state
            x=(x ^ (x >> 16)) &* 0x7feb352d
            x=(x ^ (x >> 15)) &* 0x846ca68b
            x ^= x >> 16
            return Float(x >> 8)/16777216
        }
        func pick(_ options:[Family])->Family {options[min(options.count-1,Int(random()*Float(options.count)))]}
        let family:Family
        switch appearance.kind {
        case .star:
            if body.id=="sun" {family = .solarCells}
            else if (body.type ?? "").lowercased().contains("гигант") || (body.radius ?? 0)>2_000_000 {family = .deepCells}
            else if (body.type ?? "").lowercased().contains("красный карлик") ||
                    (body.type ?? "").contains("(M") {family = .redDwarfCells}
            else {family=pick([.solarCells,.solarCells,.activePatches])}
        case .whiteDwarf: family = .degenerate
        case .brownDwarf: family = .patchyDwarf
        case .compact: family = .none // pulsar and thermal-star renderers retain their specific models
        case .comet:
            switch body.id {
            case "67p","swift": family = .cometTerraces
            case "halley","encke": family = .cometPits
            default: family = .cometFrost
            }
        case .giant,.exoGiant,.exoNeptune:
            switch body.id {
            case "jupiter": family = .stormLanes
            case "saturn": family = .quietBelts
            case "uranus": family = .hazyEnvelope
            case "neptune": family = .filamentClouds
            default:
                switch appearance.style {
                case .irradiated: family = .hotShear
                case .youngGiant: family = .convective
                case .subNeptune: family=pick([.hazyEnvelope,.filamentClouds])
                case .neptune: family=pick([.quietBelts,.filamentClouds,.stormLanes])
                default: family=pick([.broadJets,.stormLanes,.quietBelts,.convective])
                }
            }
        case .ice,.rock,.exoRock:
            if ["craft","scope","meteor"].contains(body.category) {family = .none}
            else if let local=localSolid[body.id] {family=local}
            else {
                switch appearance.style {
                case .lava: family = .basalt
                case .baked: family=pick([.basalt,.dunes,.strata])
                case .fractured: family=pick([.basalt,.scarps,.strata])
                case .escarpments: family=pick([.strata,.scarps])
                case .frost: family = .frostFields
                case .iceBasin: family = .icyMosaic
                case .iceFractures: family = .crevasses
                case .iceHighlands: family = .icePlates
                case .impacts: family=appearance.kind == .ice ? .iceBuriedImpacts:pick([.basins,.basins,.strata])
                case .rubble: family = .rubble
                default: family=pick([.basalt,.strata,.basins,.scarps])
                }
            }
        }
        return Self(family:family,macro:0.68+0.80*random(),relief:0.40+0.60*random(),
                    contrast:0.64+0.36*random())
    }

    // Used only as fallback or in atlas gaps. These choices are artistic.
    private static let localSolid:[String:Family] = [
        "mercury":.basins,"venus":.basalt,"earth":.terrestrialWeather,"mars":.dunes,"moon":.basins,
        "io":.sulphur,"europa":.crevasses,"enceladus":.crevasses,"dione":.crevasses,
        "ganymede":.icyMosaic,"callisto":.iceBuriedImpacts,"titan":.dunes,"iapetus":.icePlates,
        "miranda":.icePlates,"triton":.icyMosaic,"pluto":.icyMosaic,"charon":.icePlates,
        "ceres":.basins,"eris":.frostFields,"makemake":.frostFields,"haumea":.icePlates,
        "phobos":.scarps,"deimos":.rubble,"amalthea":.rubble,"phoebe":.basins
    ]
}
