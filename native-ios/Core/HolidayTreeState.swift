import Foundation

enum HolidayRoom: String, Codable, CaseIterable {
    case fireplace, classic, modern, scandinavian, loft, library, pastel, observatory
    var key: String { "holiday.room." + rawValue }
}

enum HolidayFir: String, Codable, CaseIterable {
    case spruce, silver, snowy, slim, alpine, golden, midnight, pink
    var key: String { "holiday.fir." + rawValue }
    var height: Double {
        switch self {
        case .slim: return 3.22
        case .alpine: return 2.65
        case .spruce: return 3
        default: return 2.92
        }
    }
    var width: Double {
        switch self {
        case .slim: return 0.82
        case .alpine: return 1.37
        case .spruce: return 1.23
        default: return 1.13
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

/// Stable new IDs are appended after the original fifty collectible IDs.
/// Adding another real asset must not change a previously assigned model ID.
enum HolidayImportedPrize:String,CaseIterable {
    case glassPersimmon="decor_persimmon_ornamentGlass_a01"
    case marble1="toy_marble_a01"
    case marble2="toy_marble_a02"
    case marble4="toy_marble_a04"
    case marble8="toy_marble_a08"
    case puzzleCube="toys_rubiksCube_a01"
    case candle="simready-candle"
    case lavenderCandle="decor_candle_b01"
    case greenCandle="decor_candle_c01"
    case blackCandle="decor_candle_j01"
    case lion="decor_figure_lionBronze_a01"
    case paddle="misc_toy_pongPaddle_bat_a01"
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

    static let legacyPrizeCount=50
    static let prizeCount=legacyPrizeCount+HolidayImportedPrize.allCases.count
    static func giftBoxModel(_ id:Int)->String { id%2 == 0 ? "box_cube_a01" : "box_cube_white_b04" }
    static func importedPrize(_ id:Int)->HolidayImportedPrize? {
        guard id>=legacyPrizeCount,id<prizeCount else { return nil }
        let index=id-legacyPrizeCount
        return HolidayImportedPrize.allCases.indices.contains(index) ? HolidayImportedPrize.allCases[index] : nil
    }
    static func prizeKey(_ id:Int)->String {
        importedPrize(id)?.key ?? "holiday.family."+String(max(0,min(legacyPrizeCount-1,id))/5)
    }
    private var prizes: Set<Int>?
    private var placements: [Int]?
    var collection:[Int] { (prizes ?? []).filter { (0..<Self.prizeCount).contains($0) }.sorted() }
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
    static func rarity(_ id:Int)->Int { [3,2,1,0,0][id%5] }
    var room: HolidayRoom = .fireplace
    var fir: HolidayFir = .spruce
    var lights: HolidayLights = .warm
    var topper: HolidayTopper = .goldStar
    private(set) var ornaments: [HolidayOrnament] = [.realMarble1, .realMarble2, .realMarble4, .realMarble8, .earth, .saturn, .star]
    private(set) var unlocked: Set<HolidayOrnament> = []
    private(set) var gifts: [HolidayGift] = [HolidayGift(style:.scarlet,wrapID:3), HolidayGift(style:.gold,wrapID:12)]

    mutating func add(_ ornament: HolidayOrnament) -> Bool {
        guard ornaments.count < Self.maximumOrnaments && (!ornament.exclusive || unlocked.contains(ornament)) else { return false }
        ornaments.append(ornament)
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
        let unseen=(0..<Self.prizeCount).filter { !collection.contains($0) }
        let tierMatches=unseen.filter { Self.rarity($0)==tier }
        let realMatches=tierMatches.filter { Self.importedPrize($0) != nil }
        let id=realMatches.randomElement() ?? tierMatches.randomElement() ?? unseen.randomElement() ?? collection.randomElement()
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
        model.ornaments = Array(model.ornaments.prefix(maximumOrnaments))
        model.gifts = Array(model.gifts.prefix(maximumGifts))
        for i in model.gifts.indices {
            if !(0..<prizeCount).contains(model.gifts[i].wrapID ?? -1) { model.gifts[i].wrapID=(i*9+3)%prizeCount }
            if !(0..<prizeCount).contains(model.gifts[i].prizeID ?? -1) { model.gifts[i].prizeID=nil }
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
