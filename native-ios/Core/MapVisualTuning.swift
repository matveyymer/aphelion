import Foundation

/// One settings snapshot per render frame; bounded even for invalid saved values.
struct MapVisualTuning {
    static let key="graphics.mapTuning.v1"
    enum Control:String,CaseIterable {
        case glow,glowSize,rays,starColor,orbitWidth,beltLight,beltSize
        case markerLight,telescopeLight,meteorLight,markerSize,planetGuide,labelOpacity,labelSize,labelDensity,distanceFade

        var key:String {"graphics.map."+rawValue}
        var range:ClosedRange<Double> {
            switch self {
            case .glowSize:return 0.35...2
            case .orbitWidth,.beltSize,.markerSize:return 0.5...2.5
            case .labelSize:return 0.75...1.6
            case .labelDensity:return 0.3...1.5
            case .starColor:return 0...1.6
            case .labelOpacity,.distanceFade:return 0...1
            default:return 0...2
            }
        }
    }

    private var saved:[String:Double]
    init(data:Data=Data()) {
        saved=(try? JSONDecoder().decode([String:Double].self,from:data)) ?? [:]
    }
    func value(_ control:Control)->Double {
        let v=saved[control.rawValue] ?? 1
        return v.isFinite ? min(control.range.upperBound,max(control.range.lowerBound,v)):1
    }
    mutating func set(_ control:Control,to v:Double) {
        saved[control.rawValue] = v.isFinite ? min(control.range.upperBound,max(control.range.lowerBound,v)):1
    }
    /// Priority captions do not consume the ordinary-label budget.
    func ordinaryCaptionLimit(candidateCount: Int) -> Int {
        let density=value(.labelDensity)
        let population=min(max(0,candidateCount),256)
        return min(Int(90*density),Int(ceil(Double(population)*min(1,density))))
    }

    /// The default is below saturation so the full slider range matters,
    /// including on a selected spacecraft. True surface sizes are unaffected.
    func markerAppearance(_ control:Control,focused:Bool)->(opacity:Double,radius:Double) {
        ((focused ? 0.5:0.42)*value(control),(focused ? 2.5:1.5)*value(.markerSize))
    }

    var data:Data {(try? JSONEncoder().encode(saved)) ?? Data()}
}
