import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0,*)
@Generable
private struct GeneratedPlanetArt {
    @Guide(description:"Illustrative continent, terrain or cloud pattern scale, from 0.65 to 1.65")
    var terrainScale: Double
    @Guide(description:"Illustrative local texture contrast, from 0.64 to 1.12")
    var relief: Double
    @Guide(description:"Imagined ocean fraction from 0.42 to 0.79, only used in a hypothetical terrestrial model")
    var ocean: Double
    @Guide(description:"Imagined cloud coverage from 0.26 to 0.78, only used in a hypothetical terrestrial model")
    var cloud: Double
}
#endif

/// Generates a small art recipe on-device, asynchronously and never per frame.
/// Metal still renders the entire sphere in real time. A disabled or missing
/// system model, older iOS version, cancellation, or error keeps the fallback.
@MainActor
enum PlanetArtAI {
    static var available:Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0,*) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    static func generate(for body:Catalog.Body,profile:ProceduralAppearance) async -> PlanetArtParameters? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0,*),available {
            do {
                let session=LanguageModelSession(instructions:"You are a procedural planet texture artist. Return only artistic variation parameters within the schema. Never infer observations, composition, liquid water or life. The material family is fixed externally.")
                // Only bundled catalog metadata, no user information or cloud calls.
                let prompt=Prompt("Create a visually distinct illustrative rendering recipe. Material code: \(profile.kind.rawValue); artistic regime: \(profile.style.rawValue); stable variation seed: \(profile.seed); estimated equilibrium temperature in kelvin (0 means unknown): \(profile.thermal). Produce scales and contrast within the requested ranges, and plausible varied hypothetical ocean and cloud fractions only for an illustrative Earth-like scene.")
                let response=try await session.respond(to:prompt,generating:GeneratedPlanetArt.self)
                try Task.checkCancellation()
                let result=response.content
                return PlanetArtParameters(terrainScale:result.terrainScale,relief:result.relief,
                                           ocean:result.ocean,cloud:result.cloud)
            } catch { return nil }
        }
        #endif
        return nil
    }
}
