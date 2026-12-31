import Foundation

enum HolidayRoom: String, Codable, CaseIterable {
    case fireplace, classic, modern, scandinavian, loft, library, pastel, observatory, studio
    var key: String { "holiday.room." + rawValue }
}

enum HolidayFir: String, Codable, CaseIterable {
    case spruce, silver, snowy, slim, alpine, golden, midnight, pink
    var key: String { "holiday.fir." + rawValue }
    var height: Double {
        switch self {
        case .slim: return 2.9
        case .alpine: return 2.42
        case .spruce: return 2.72
        default: return 2.66
        }
    }
    /// Physical radius, not half the camera's old approximate silhouette.
    var width: Double {
        switch self {
        case .slim: return 0.74
        case .alpine: return 1.02
        case .spruce: return 0.94
        default: return 0.91
        }
    }

}

enum HolidayOrnament: String, Codable, CaseIterable {
    case glass0, glass1, glass2, glass3, glass4, glass5, glass6, glass7, glass8, glass9, glass10, glass11, glass12, glass13, glass14, glass15, glass16, glass17, glass18, glass19, glass20, glass21, glass22, glass23, glass24, glass25, glass26, glass27, glass28, glass29
    case realMarble1, realMarble2, realMarble4, realMarble8
    case red, gold, silver, blue, pink, violet, emerald, snowflake, star, bell, candy, bow, heart, moon
    case mercury, venus, earth, mars, jupiter, saturn, uranus, neptune, sun
    case comet, galaxy, crystal, silverRocket, constellation, goldenOrbit, meteor, magicStar
    var key: String { "holiday.ornament." + rawValue }
    var symbol: String {
        switch self {
        case .snowflake: return "snowflake"
        case .star: return "star.fill"
        case .bell: return "bell.fill"
        case .candy: return "circle.lefthalf.filled"
        case .bow: return "gift.fill"
        case .heart: return "heart.fill"
        case .moon: return "moon.fill"
        case .earth: return "globe.americas.fill"
        case .saturn: return "globe"
        case .sun: return "sun.max.fill"
        case .comet, .meteor: return "sparkle"
        case .galaxy, .constellation: return "sparkles"
        case .silverRocket: return "paperplane.fill"
        case .crystal: return "diamond.fill"
        case .magicStar: return "star.fill"
        case .goldenOrbit: return "globe"
        default: return "circle.fill"
        }
    }
    var legacyBlender:Bool { rawValue.hasPrefix("glass") }
    var replacement:HolidayOrnament {
        guard legacyBlender else { return self }
        let options:[HolidayOrnament]=[.realMarble1,.realMarble2,.realMarble4,.realMarble8]
        return options[(Int(rawValue.dropFirst(5)) ?? 0)%options.count]
    }
    var simReadyModel:String? {
        switch self {
        case .realMarble1: return "toy_marble_a01"
        case .realMarble2: return "toy_marble_a02"
        case .realMarble4: return "toy_marble_a04"
        case .realMarble8: return "toy_marble_a08"
        default: return nil
        }
    }
    var exclusive: Bool {
        [.comet,.galaxy,.crystal,.silverRocket,.constellation,.goldenOrbit,.meteor,.magicStar].contains(self)
    }
    var cosmic: Bool {
        switch self {
        case .mercury, .venus, .earth, .mars, .jupiter, .saturn, .uranus, .neptune, .sun, .moon, .comet, .galaxy, .crystal, .silverRocket, .constellation, .goldenOrbit, .meteor, .magicStar: return true
        default: return false
        }
    }
}

enum HolidayLights: String, Codable, CaseIterable {
    case none, warm, multicolor, ice, pink, emerald
    var key: String { "holiday.lights." + rawValue }
}

enum HolidayTopper: String, Codable, CaseIterable {
    case none, goldStar, silverStar, moon, sun, bow, glassSphere
    var key: String { "holiday.topper." + rawValue }
}

enum HolidayGiftStyle: String, Codable, CaseIterable {
    case scarlet, snow, gold, mint, violet, cosmic, wood, pink
    var key: String { "holiday.gift." + rawValue }
}

/// Only source-authentic NVIDIA gifts. IDs from the former Blender set and
/// unneeded decor are migrated, not kept as selectable duplicate prizes.
enum HolidayImportedPrize:String,CaseIterable {
    case puzzleCube="toys_rubiksCube_a01"
    case paddle="misc_toy_pongPaddle_bat_a01"
    case headphones="misc_headphones_a01"
    case tower="computer_desktop_tower_a01"
    case keyboard="computer_keyboard_a01"
    case monitor="computer_monitor_office_a01"
    case mouse="computer_mouse_office_b01"
    case cassette="misc_cassette_audioCased_a01"
    case bicycle="vehicle_bicycle_green_a01"
    case baseball="misc_ball_baseball_a01"
    case clutch="personal_clutchBag_chainStrap_a01"
    var key:String { "holiday.imported."+rawValue }
}

struct HolidayGift: Codable, Equatable {
    var style: HolidayGiftStyle
    var wrapID: Int?
    var prizeID: Int?
    var opened = false
    var unlockAt: Date = HolidayTreeState.unlockDate()
    var reward: HolidayOrnament {
        switch style {
        case .scarlet: return .comet
        case .snow: return .crystal
        case .gold: return .goldenOrbit
        case .mint: return .constellation
        case .violet: return .galaxy
        case .cosmic: return .silverRocket
        case .wood: return .meteor
        case .pink: return .magicStar
        }
    }
    func canOpen(at date:Date) -> Bool { !opened && date >= unlockAt }
}

/// Stores selections only, not scene objects or textures. Switching rooms and firs
/// never changes ornament placements or gift state.
struct HolidayTreeState: Codable, Equatable {
    static let storageKey = "holiday.tree.configuration.v1"
    static let enabledKey = "holiday.tree.enabled"
    static let maximumOrnaments = 48
    static let maximumGifts = 8

    static let rotationKey="holiday.tree.rotation.v2"
    static let prizeBase=100
    static let prizeCount=HolidayImportedPrize.allCases.count
    static var availablePrizeIDs:[Int] { (0..<prizeCount).map { prizeBase+$0 } }
    static func giftBoxModel(_ id:Int)->String { id%2 == 0 ? "box_cube_a01" : "box_cube_white_b04" }
    static func importedPrize(_ id:Int)->HolidayImportedPrize? {
        guard id>=prizeBase,id<prizeBase+prizeCount else { return nil }
        return HolidayImportedPrize.allCases[id-prizeBase]
    }
    static func prizeKey(_ id:Int)->String { importedPrize(id)?.key ?? "holiday.reward" }
    static func migratePrize(_ id:Int)->Int? {
        if importedPrize(id) != nil { return id }
        guard (0..<62).contains(id),prizeCount>0 else { return nil }
        if id==55 { return prizeBase }
        if id==61 { return prizeBase+1 }
        return prizeBase+id%prizeCount
    }
    static func normalizedRotation(_ angle:Double)->Double {
        guard angle.isFinite else { return 0 }
        return angle.truncatingRemainder(dividingBy:2*Double.pi)
    }
    private var prizes: Set<Int>?
    private var placements: [Int]?
    var collection:[Int] { (prizes ?? []).filter { Self.importedPrize($0) != nil }.sorted() }
    var displayed:[Int] { Array((placements ?? []).filter { prizes?.contains($0) == true }.prefix(3)) }
    mutating func resetDesign() {
        let keep=prizes, rewards=unlocked
        self=Self()
        prizes=keep;unlocked=rewards
    }
    mutating func toggleDisplay(_ id:Int) {
        guard collection.contains(id) else { return }
        var ids=displayed
        if ids.contains(id) { ids.removeAll { $0==id } }
        else { if ids.count>=3 { ids.removeFirst() }; ids.append(id) }
        placements=ids
    }
    static func rarity(_ id:Int)->Int { [3,2,1,0,0][max(0,id)%5] }
    var room: HolidayRoom = .fireplace
    var fir: HolidayFir = .spruce
    var lights: HolidayLights = .warm
    var topper: HolidayTopper = .goldStar
    private(set) var ornaments: [HolidayOrnament] = [.realMarble1, .realMarble2, .realMarble4, .realMarble8, .earth, .saturn, .star]
    private(set) var unlocked: Set<HolidayOrnament> = []
    private(set) var gifts: [HolidayGift] = [HolidayGift(style:.scarlet,wrapID:3), HolidayGift(style:.gold,wrapID:5)]

    mutating func add(_ ornament: HolidayOrnament) -> Bool {
        guard ornaments.count < Self.maximumOrnaments && (!ornament.exclusive || unlocked.contains(ornament)) else { return false }
        ornaments.append(ornament.replacement)
        return true
    }

    mutating func removeOrnament(at index: Int) {
        guard ornaments.indices.contains(index) else { return }
        ornaments.remove(at:index)
    }

    mutating func removeLastOrnament() {
        guard !ornaments.isEmpty else { return }
        ornaments.removeLast()
    }

    mutating func clearOrnaments() { ornaments.removeAll() }

    mutating func addGift(_ style: HolidayGiftStyle, now:Date=Date(), calendar:Calendar = .current, wrap:Int?=nil) -> Bool {
        guard gifts.count < Self.maximumGifts else { return false }
        let id=wrap ?? (0..<Self.prizeCount).first { i in !gifts.contains { $0.wrapID==i } } ?? 0
        guard (0..<Self.prizeCount).contains(id) else { return false }
        gifts.append(HolidayGift(style:style,wrapID:id,unlockAt:Self.unlockDate(now:now,calendar:calendar)))
        return true
    }

    @discardableResult mutating func openGift(at index: Int, now:Date=Date()) -> HolidayOrnament? {
        guard gifts.indices.contains(index),gifts[index].canOpen(at:now) else { return nil }
        let tier=Self.rarity(gifts[index].wrapID ?? 3)
        let unseen=Self.availablePrizeIDs.filter { !collection.contains($0) }
        let tierMatches=unseen.filter { Self.rarity($0)==tier }
        let id=tierMatches.randomElement() ?? unseen.randomElement() ?? collection.randomElement()
        if let id { gifts[index].prizeID=id;prizes=(prizes ?? []).union([id]) }
        gifts[index].opened=true
        let reward=gifts[index].reward
        unlocked.insert(reward)
        return reward
    }

    static func unlockDate(now:Date=Date(),calendar:Calendar = .current) -> Date {
        let parts=calendar.dateComponents([.year,.month,.day],from:now)
        let year=parts.year ?? calendar.component(.year,from:now)
        let seasonYear=(parts.month == 1 && (parts.day ?? 32) <= 7) ? year-1 : year
        return calendar.date(from:DateComponents(year:seasonYear,month:12,day:31)) ?? now
    }

    mutating func removeGift(at index: Int) {
        guard gifts.indices.contains(index) else { return }
        gifts.remove(at:index)
    }

    func encoded() -> Data { (try? JSONEncoder().encode(self)) ?? Data() }

    init() {}
    static func restored(from data: Data) -> Self {
        guard var model = try? JSONDecoder().decode(Self.self, from:data) else { return Self() }
        model.ornaments = Array(model.ornaments.prefix(maximumOrnaments)).map(\.replacement)
        model.gifts = Array(model.gifts.prefix(maximumGifts))
        if let saved=model.prizes { model.prizes=Set(saved.compactMap(migratePrize)) }
        if let saved=model.placements {
            var visited=Set<Int>()
            model.placements=Array(saved.compactMap(migratePrize).filter { visited.insert($0).inserted }.prefix(3))
        }
        for i in model.gifts.indices {
            if !(0..<prizeCount).contains(model.gifts[i].wrapID ?? -1) { model.gifts[i].wrapID=(i*9+3)%prizeCount }
            if let old=model.gifts[i].prizeID {
                model.gifts[i].prizeID=migratePrize(old)
                if let id=model.gifts[i].prizeID { model.prizes=(model.prizes ?? []).union([id]) }
            }
        }
        return model
    }

    /// Fixed normalized placement slots. A golden-angle spiral makes the
    /// first few toys appear around the front and evenly fills every tier.
    static func placement(_ index: Int) -> (height: Double, angle: Double) {
        let slot = max(0,min(maximumOrnaments-1,index))
        let row = slot % 6
        let turn = slot / 6
        let extra = slot >= 36
        let height = 0.22 + Double(row)*0.118 + (extra ? 0.043 : 0)
        let angle = Double(turn%6)*Double.pi/3 + Double(row)*0.49 - 0.34 + (extra ? Double.pi/6 : 0)
        return (height,angle)
    }
}

struct HolidayPlayback: Equatable {
    private(set) var room: HolidayRoom?
    private(set) var playing = false
    enum Change: Equatable { case replace, resume, pause, unchanged }
    mutating func update(_ next: HolidayRoom, active: Bool) -> Change {
        guard active else {
            defer { playing = false }
            return playing ? .pause : .unchanged
        }
        defer { room = next; playing = true }
        if room != next { return .replace }
        return playing ? .unchanged : .resume
    }
}

/// Stable clearance around the rotating tree. Gifts and displayed prizes are
/// placed in front of its full radial envelope, rather than under the branches.
enum HolidayTreeLayout {
    struct GroundSlot:Equatable {
        let x:Double
        let z:Double
        let extent:Double
        var radius:Double { hypot(x,z) }
    }
    static func gift(_ index:Int,canopyRadius:Double)->GroundSlot {
        let i=max(0,min(HolidayTreeState.maximumGifts-1,index))
        let angles=[-0.84,0.84,-0.42,0.42,0.0,-0.64,0.64,0.0]
        let extent=i<5 ? 0.29 : 0.23
        let radial=max(0.72,canopyRadius)+0.28+(i>=5 ? 0.34 : 0)
        return GroundSlot(x:sin(angles[i])*radial,z:cos(angles[i])*radial,extent:extent)
    }
    static func prize(_ index:Int,canopyRadius:Double)->GroundSlot {
        let i=max(0,min(2,index)),r=max(0.72,canopyRadius)+0.92
        let angle=Double(i-1)*0.22
        return GroundSlot(x:sin(angle)*r,z:cos(angle)*r,extent:0.18)
    }
    // Measured opaque needle geometry of the adapted Poly Haven fir.
    // Each row samples height h=0,.05,...1 and 16 azimuth sectors.
    // Full radius keeps gifts clear; local surface radius places decorations.
    static let sourceRadiusRatio:Double=0.38461832
    static let tipXRatio:Double=0.08571131
    static let tipZRatio:Double=0.08996439
    static let angularProfile:[[Double]]=[
        [0.4712, 0.7331, 0.7288, 0.4580, 0.6905, 0.7125, 0.7466, 0.7972, 0.7660, 0.6935, 0.4356, 0.7716, 0.5296, 0.6285, 0.5309, 0.6325],
        [0.6313, 0.7435, 0.6957, 0.5206, 0.7059, 0.7094, 0.7523, 0.8325, 0.5820, 0.7062, 0.6831, 0.7573, 0.7890, 0.7297, 0.7755, 0.6338],
        [0.7471, 0.7077, 0.7208, 0.7547, 0.6097, 0.7127, 0.7654, 0.7959, 0.7936, 0.8242, 0.6609, 0.7255, 0.7576, 0.7216, 0.8039, 0.7244],
        [0.7075, 0.6988, 0.7888, 0.8149, 0.7318, 0.6751, 0.6038, 0.6506, 0.7375, 0.7442, 0.4767, 0.7403, 0.7284, 0.7276, 0.7924, 0.7809],
        [0.7661, 0.7498, 0.8178, 0.8211, 0.7581, 0.6943, 0.6208, 0.6643, 0.6956, 0.6680, 0.3803, 0.7225, 0.6332, 0.7016, 0.7317, 0.7697],
        [0.6941, 0.7204, 0.7675, 0.7596, 0.7129, 0.6998, 0.7170, 0.7516, 0.7023, 0.5234, 0.5026, 0.5590, 0.4695, 0.6160, 0.6554, 0.7068],
        [0.5377, 0.5849, 0.5481, 0.6349, 0.6551, 0.7225, 0.7231, 0.6824, 0.6114, 0.6205, 0.7292, 0.6170, 0.6382, 0.5992, 0.5447, 0.5812],
        [0.5452, 0.5254, 0.5288, 0.5845, 0.6120, 0.5612, 0.6201, 0.6017, 0.5846, 0.5756, 0.7670, 0.6262, 0.6695, 0.5946, 0.4851, 0.4771],
        [0.5750, 0.4850, 0.4540, 0.6181, 0.6100, 0.5928, 0.5906, 0.5817, 0.5959, 0.4853, 0.4583, 0.4576, 0.5053, 0.4959, 0.4326, 0.4498],
        [0.4946, 0.5315, 0.5599, 0.5788, 0.5773, 0.4933, 0.5203, 0.5716, 0.5319, 0.4525, 0.4283, 0.4666, 0.4818, 0.4666, 0.5533, 0.5497],
        [0.5450, 0.4768, 0.6140, 0.6269, 0.5614, 0.4894, 0.4586, 0.4850, 0.5073, 0.4840, 0.5049, 0.5531, 0.4835, 0.5060, 0.5857, 0.5644],
        [0.4258, 0.4536, 0.4787, 0.4367, 0.4486, 0.4560, 0.4493, 0.4251, 0.4308, 0.4504, 0.4393, 0.4100, 0.4674, 0.4719, 0.5584, 0.4331],
        [0.4766, 0.4825, 0.4395, 0.4370, 0.4830, 0.4232, 0.4097, 0.4275, 0.4378, 0.3952, 0.3617, 0.3004, 0.3150, 0.3995, 0.3869, 0.4635],
        [0.4913, 0.4590, 0.4414, 0.4724, 0.4860, 0.3782, 0.3787, 0.4134, 0.3896, 0.3389, 0.3217, 0.2904, 0.3161, 0.3990, 0.3861, 0.4647],
        [0.3337, 0.3399, 0.3706, 0.4904, 0.4068, 0.3470, 0.3455, 0.3017, 0.3401, 0.3278, 0.2778, 0.2688, 0.2761, 0.2882, 0.3219, 0.4062],
        [0.3270, 0.3278, 0.3319, 0.3503, 0.3432, 0.3394, 0.3176, 0.3110, 0.3075, 0.2975, 0.2622, 0.2591, 0.2493, 0.2722, 0.2890, 0.2954],
        [0.2977, 0.3143, 0.3036, 0.3515, 0.2991, 0.3075, 0.2638, 0.2494, 0.2345, 0.2521, 0.2305, 0.2293, 0.2541, 0.2813, 0.2919, 0.3044],
        [0.2397, 0.2565, 0.2518, 0.2608, 0.2607, 0.2638, 0.2331, 0.2367, 0.1562, 0.2206, 0.2039, 0.1840, 0.1593, 0.1762, 0.2122, 0.2218],
        [0.1516, 0.2211, 0.2054, 0.1725, 0.1576, 0.2241, 0.2216, 0.1666, 0.1371, 0.1057, 0.1335, 0.1362, 0.1295, 0.1351, 0.1453, 0.1486],
        [0.0917, 0.1464, 0.1702, 0.1662, 0.0844, 0.1355, 0.1070, 0.1093, 0.0686, 0.0364, 0.0858, 0.0854, 0.0594, 0.0713, 0.1266, 0.1317],
        [0.1003, 0.1449, 0.1237, 0.0766, 0.0791, 0.1081, 0.1070, 0.0265, 0.0354, 0.0356, 0.0871, 0.0871, 0.0654, 0.0679, 0.1030, 0.1320]
    ]
    static func radius(_ heightFraction:Double,width:Double,angle:Double=0)->Double {
        let height=heightFraction.isFinite ? heightFraction : 0.5
        let azimuth=angle.isFinite ? angle : 0
        let p=max(0,min(1,height))*Double(angularProfile.count-1)
        let lo=Int(p),hi=min(angularProfile.count-1,lo+1),t=p-Double(lo)
        // Scene placement uses x=sin(angle), z=cos(angle), while the measured
        // mesh uses atan2(z,x). Convert and interpolate around the full circle.
        let turns=(Double.pi/2-azimuth)/(2*Double.pi)
        let sector=(turns-floor(turns))*16
        let a=Int(sector)%16,b=(a+1)%16,u=sector-floor(sector)
        func sample(_ row:Int)->Double {
            angularProfile[row][a]*(1-u)+angularProfile[row][b]*u
        }
        return max(0.025,(sample(lo)*(1-t)+sample(hi)*t)*width)
    }

}
