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
    case none, goldStar, silverStar, moon, sun, bow
    var key: String { "holiday.topper." + rawValue }
}

enum HolidayGiftStyle: String, Codable, CaseIterable {
    case scarlet, snow, gold, mint, violet, cosmic, wood, pink
    var key: String { "holiday.gift." + rawValue }
}

struct HolidayGift: Codable, Equatable {
    var style: HolidayGiftStyle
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
    static let maximumOrnaments = 36
    static let maximumGifts = 5

    var room: HolidayRoom = .fireplace
    var fir: HolidayFir = .spruce
    var lights: HolidayLights = .warm
    var topper: HolidayTopper = .goldStar
    private(set) var ornaments: [HolidayOrnament] = [.red, .gold, .silver, .earth, .saturn, .star]
    private(set) var unlocked: Set<HolidayOrnament> = []
    private(set) var gifts: [HolidayGift] = [HolidayGift(style:.scarlet), HolidayGift(style:.gold)]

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

    mutating func addGift(_ style: HolidayGiftStyle, now:Date=Date(), calendar:Calendar = .current) -> Bool {
        guard gifts.count < Self.maximumGifts else { return false }
        gifts.append(HolidayGift(style:style,unlockAt:Self.unlockDate(now:now,calendar:calendar)))
        return true
    }

    @discardableResult mutating func openGift(at index: Int, now:Date=Date()) -> HolidayOrnament? {
        guard gifts.indices.contains(index),gifts[index].canOpen(at:now) else { return nil }
        gifts[index].opened=true
        let reward=gifts[index].reward
        unlocked.insert(reward)
        return reward
    }

    static func unlockDate(now:Date=Date(),calendar:Calendar = .current) -> Date {
        let year=calendar.component(.year,from:now)
        return calendar.date(from:DateComponents(year:year,month:12,day:31)) ?? now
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
        return model
    }

    /// Fixed normalized placement slots. A golden-angle spiral makes the
    /// first few toys appear around the front and evenly fills every tier.
    static func placement(_ index: Int) -> (height: Double, angle: Double) {
        let slot = max(0,min(maximumOrnaments-1,index))
        let row = slot % 6
        let turn = slot / 6
        let height = 0.22 + Double(row)*0.118
        let angle = Double(turn)*Double.pi/3 + Double(row)*0.49 - 0.34
        return (height,angle)
    }
}
