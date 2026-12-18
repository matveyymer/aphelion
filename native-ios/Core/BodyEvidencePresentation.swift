import Foundation

enum BodyEvidenceGroup: String, CaseIterable {
    case physical, orbit, rhythm, location, mission

    static func order(category: String, isPulsar: Bool) -> [Self] {
        if isPulsar { return [.rhythm,.physical,.location,.orbit,.mission] }
        if ["craft","scope"].contains(category) { return [.mission,.orbit,.physical,.location,.rhythm] }
        return allCases
    }
}

extension BodyDatum {
    var presentationGroup: BodyEvidenceGroup {
        switch self {
        case .radiusKm,.radiusEarth,.radiusSolar,.gmKm3S2,.massKg,.massEarth,.massSolar,
             .density,.effectiveGravityMs2,.escapeSpeedKmS,.geometricAlbedo,
             .temperatureK,.temperatureOneBarK,.temperatureTenthBarK,.temperatureLowK,.temperatureHighK:
            return .physical
        case .orbitalDays,.orbitAU,.orbitalEccentricity,.orbitalInclinationDeg,.obliquityDeg:
            return .orbit
        case .rotationDays,.lightCurvePeriodDays,.pulseSeconds,.periodDerivative,.xrayThermalEV,.dipoleGauss:
            return .rhythm
        case .distancePC,.raDeg,.decDeg,.parallaxMas:
            return .location
        case .startJD,.endJD:
            return .mission
        }
    }
}

struct BodyEvidencePresentation {
    let locale: Locale
    var isRussian: Bool {
        locale.identifier.lowercased().split(whereSeparator:{ $0 == "_" || $0 == "-" }).first=="ru"
    }

    func compact(_ value:Double)->String {
        let magnitude=abs(value)
        if magnitude>=1e8 || (magnitude>0 && magnitude<1e-4) {
            let s=value.formatted(.number.notation(.scientific).precision(.significantDigits(1...7)).locale(locale))
            let components=s.uppercased().split(separator:"E",maxSplits:1)
            if components.count==2,let exponent=Int(components[1].replacingOccurrences(of:"−",with:"-")) {
                let superscripts=["⁰","¹","²","³","⁴","⁵","⁶","⁷","⁸","⁹"]
                let digits=String(exponent).map { ch in
                    ch == "-" ? "⁻" : ch.wholeNumberValue.map { superscripts[$0] } ?? String(ch)
                }.joined()
                return "\(components[0]) × 10\(digits)"
            }
            return s
        }
        return value.formatted(.number.precision(.significantDigits(1...7)).locale(locale))
    }

    func decorated(_ number:String,kind:BodyEvidence.Kind)->String {
        switch kind {
        case .measured: return number
        case .estimate: return "≈ "+number
        case .lowerLimit: return "≥ "+number
        case .upperLimit: return "≤ "+number
        }
    }

    func uncertainty(plus:Double?,minus:Double?,scale:Double=1)->String? {
        switch (plus,minus) {
        case let (p?,m?):
            if abs(p-m)<=1e-10*max(p,m) { return "± "+compact(p*scale) }
            return "+"+compact(p*scale)+" / −"+compact(m*scale)
        case let (p?,nil): return "+"+compact(p*scale)
        case let (nil,m?): return "−"+compact(m*scale)
        case (nil,nil): return nil
        }
    }
}
