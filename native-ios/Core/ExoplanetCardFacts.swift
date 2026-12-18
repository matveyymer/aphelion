import Foundation

/// Card labels describe evidence separately from the renderer's artistic priors.
struct ExoplanetCardFacts {
    enum Family: String {
        case rocky, subNeptune, neptune, gasGiant, unknown
    }

    let type: Family
    let visualModel: Family
    let equilibriumTemperatureK: Double?

    init(body:Catalog.Body,record:BodyEvidence.Record?) {
        let usable=record?.status != .controversial && record?.status != .refuted && record?.status != .candidate ? record : nil
        type=Self.infer(radius:Self.measuredRange(usable?[.radiusEarth]),
                        mass:Self.measuredRange(usable?[.massEarth]))
        equilibriumTemperatureK=usable?.renderingValue(.temperatureK,allowEstimate:true)
        let appearance=ProceduralAppearance.make(for:body,fallback:SIMD3<Float>(repeating:0.7),evidence:usable)
        switch appearance.kind {
        case .exoRock: visualModel = .rocky
        case .exoNeptune: visualModel = appearance.style == .subNeptune ? .subNeptune : .neptune
        case .exoGiant: visualModel = .gasGiant
        default: visualModel = .unknown
        }
    }

    /// Conservative display bins, not a published taxonomy or a composition
    /// measurement. Don't use a model radius, an RV minimum mass or overlapping
    /// uncertainty ranges to assign a family.
    static func infer(radius:ClosedRange<Double>?,mass:ClosedRange<Double>?)->Family {
        guard let radius else{return .unknown}
        if radius.upperBound<=1.5,let mass,
           5.51*mass.lowerBound/pow(radius.upperBound,3)>=3.5 {return .rocky}
        if radius.lowerBound>=2 && radius.upperBound<3.3 {return .subNeptune}
        if radius.lowerBound>=3.3 && radius.upperBound<=5.5 {return .neptune}
        if radius.lowerBound>=7,let mass,mass.lowerBound>=60 {return .gasGiant}
        return .unknown
    }

    static func measuredRange(_ fact:BodyEvidence.Value?)->ClosedRange<Double>? {
        guard let fact,fact.kind == .measured else{return nil}
        let lo=fact.value-(fact.minus ?? 0),hi=fact.value+(fact.plus ?? 0)
        guard lo.isFinite,hi.isFinite,lo>0,hi>=lo else{return nil}
        return lo...hi
    }
}
