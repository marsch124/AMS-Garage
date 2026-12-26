import Foundation

// The icon and the colour of a thing: his own choice when he made one, else one found from what the thing is.

/// The paint box. A record keeps the NUMBER of a colour: never change the order, only add at the end.
/// No red and no coral (they mean late and alarms) and no teal.
public enum Paint {
    public struct Pot: Sendable, Equatable { public let name: String; public let hex: String }
    public static let pots: [Pot] = [
        Pot(name: "Blue", hex: "2563EB"), Pot(name: "Violet", hex: "7C3AED"), Pot(name: "Plum", hex: "BF2E9C"), Pot(name: "Brown", hex: "8B5E34"),
        Pot(name: "Indigo", hex: "4F46E5"), Pot(name: "Slate", hex: "5B6B7F"), Pot(name: "Green", hex: "1F9D55"), Pot(name: "Amber", hex: "F59E0B"),
        Pot(name: "Orange", hex: "F97316"), Pot(name: "Yellow", hex: "FACC15"), Pot(name: "Lime", hex: "84CC16"), Pot(name: "Sky", hex: "0EA5E9"),
        Pot(name: "Pink", hex: "EC4899"), Pot(name: "Magenta", hex: "C026D3"), Pot(name: "Lavender", hex: "A78BFA"), Pot(name: "Navy", hex: "1E3A8A"),
        Pot(name: "Forest", hex: "166534"), Pot(name: "Olive", hex: "6B7A1E"), Pot(name: "Gold", hex: "B7860B"), Pot(name: "Caramel", hex: "C2703D"),
        Pot(name: "Grape", hex: "6B21A8"), Pot(name: "Cornflower", hex: "60A5FA"), Pot(name: "Peach", hex: "FDBA74"), Pot(name: "Light green", hex: "4ADE80"),
        Pot(name: "Chocolate", hex: "5C3A21"), Pot(name: "Light pink", hex: "F9A8D4"), Pot(name: "Graphite", hex: "374151"), Pot(name: "Periwinkle", hex: "818CF8"),
    ]
    public static let blue = 0, violet = 1, plum = 2, brown = 3, indigo = 4, slate = 5, green = 6, amber = 7, orange = 8, yellow = 9, lime = 10, sky = 11,
                      pink = 12, magenta = 13, lavender = 14, navy = 15, forest = 16, olive = 17, gold = 18, caramel = 19, grape = 20, cornflower = 21,
                      peach = 22, lightGreen = 23, chocolate = 24, lightPink = 25, graphite = 26, periwinkle = 27
    /// Any number gives a pot (a newer version may have more of them).
    public static func index(_ i: Int) -> Int { ((i % pots.count) + pots.count) % pots.count }
    public static func hex(_ i: Int) -> String { pots[index(i)].hex }
    /// A steady colour for a name or an id, so a list of like things is not all one colour.
    public static func spread(_ key: String) -> Int {
        let round = [sky, orange, green, magenta, cornflower, violet, blue, lime, pink, indigo, gold, grape]
        let sum = key.lowercased().unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 100_003 }
        return round[sum % round.count]
    }
}

/// An SF Symbol and the number of a colour.
public struct Look: Equatable, Sendable {
    public var symbol: String
    public var hue: Int
    public init(_ symbol: String, _ hue: Int) { self.symbol = symbol; self.hue = hue }
    public var hex: String { Paint.hex(hue) }

    /// What a line of the vehicle card gets from its name. His own lines find one too ("Key number", "Battery").
    public static func fact(_ label: String) -> Look {
        let l = " " + label.lowercased()
        for (words, look) in facts where words.contains(where: { l.contains(" " + $0) }) { return look }
        return Look("tag.fill", Paint.spread(label))
    }
    private static let facts: [([String], Look)] = [
        (["pressure front"], Look("gauge.with.dots.needle.50percent", Paint.orange)),
        (["pressure"], Look("gauge.with.dots.needle.67percent", Paint.magenta)),
        (["tyre", "tire", "wheel", "rim"], Look("tire", Paint.brown)),
        (["oil"], Look("oilcan.fill", Paint.gold)),
        (["wiper"], Look("windshield.front.and.wiper", Paint.sky)),
        (["bulb", "lamp", "light", "headl"], Look("lightbulb.fill", Paint.yellow)),
        (["fuel", "petrol", "diesel", "adblue"], Look("fuelpump.fill", Paint.green)),
        (["first in", "year", "date", "bought"], Look("calendar", Paint.pink)),
        (["chassis", "vin", "number", "code"], Look("number", Paint.indigo)),
        (["height"], Look("arrow.up.and.down", Paint.violet)),
        (["length", "width"], Look("arrow.left.and.right", Paint.blue)),
        (["weight", "load"], Look("scalemass.fill", Paint.olive)),
        (["gas", "bottle"], Look("flame.fill", Paint.orange)),
        (["key"], Look("key.fill", Paint.caramel)),
        (["battery"], Look("minus.plus.batteryblock.fill", Paint.lime)),
        (["coolant", "water", "fluid", "washer"], Look("drop.fill", Paint.cornflower)),
        (["insurance"], Look("umbrella.fill", Paint.plum)),
        (["engine", "motor"], Look("engine.combustion.fill", Paint.graphite)),
        (["paint", "colour", "color"], Look("paintpalette.fill", Paint.pink)),
    ]
}

/// A thing whose icon and colour he can choose; nil = the usual one.
public protocol Looked {
    var icon: String? { get set }
    var hue: Int? { get set }
    var usualLook: Look { get }
}
public extension Looked {
    var look: Look { Look(icon ?? usualLook.symbol, hue ?? usualLook.hue) }
    var hasOwnLook: Bool { icon != nil || hue != nil }
    /// Keeps only what differs from the usual one.
    mutating func setLook(_ l: Look) { setLook(OwnLook(l, over: usualLook)) }
}

/// What he chose by hand on a form, the icon and the colour each for itself: the other one stays the usual.
public struct OwnLook: Equatable, Sendable {
    public var icon: String?
    public var hue: Int?
    public init(icon: String? = nil, hue: Int? = nil) { self.icon = icon; self.hue = hue }
    public init(of thing: some Looked) { self.init(icon: thing.icon, hue: thing.hue) }
    public init(_ l: Look, over usual: Look) {
        icon = l.symbol == usual.symbol ? nil : l.symbol
        hue = Paint.index(l.hue) == Paint.index(usual.hue) ? nil : Paint.index(l.hue)
    }
    /// Unchanged on this form: keep what the record has now (another device may have chosen meanwhile).
    public func keeping(_ now: OwnLook, unlessChangedFrom opened: OwnLook) -> OwnLook {
        OwnLook(icon: icon == opened.icon ? now.icon : icon, hue: hue == opened.hue ? now.hue : hue)
    }
    public func look(over usual: Look) -> Look { Look(icon ?? usual.symbol, hue ?? usual.hue) }
}
public extension Looked {
    mutating func setLook(_ own: OwnLook) { icon = own.icon; hue = own.hue }
}

public extension CostKind {
    var look: Look {
        let hue = switch self {
        case .service: Paint.blue
        case .repair: Paint.violet
        case .tyres: Paint.brown
        case .inspection: Paint.green
        case .insurance: Paint.plum
        case .tax: Paint.gold
        case .gas: Paint.orange
        case .damp: Paint.sky
        case .other: Paint.pink
        }
        return Look(symbol, hue)
    }
    /// The slice's colour in the cost chart. Never red (alarms only), never teal.
    var hex: String { look.hex }
}
public extension ItemKind {
    var look: Look { Look(symbol, self == .winterTyres ? Paint.cornflower : self == .summerTyres ? Paint.yellow : cost.look.hue) }
}
public extension TyreSeason {
    var look: Look { Look(symbol, self == .winter ? Paint.cornflower : self == .summer ? Paint.yellow : Paint.lime) }
}

extension Vehicle: Looked {
    /// A vehicle's colour has always been a number of its own; it is the hue here.
    public var hue: Int? { get { colour } set { if let newValue { colour = newValue } } }
    public var usualLook: Look { Look(knownKind.symbol, colour) }
    /// A colour an older version does not know counts as chosen: 0.2 would show another one and write that back.
    public var hasOwnLook: Bool { icon != nil || !(0..<Vehicle.oldColours).contains(colour) }
    static let oldColours = 6
}
extension Item: Looked { public var usualLook: Look { knownKind == .other ? Look("arrow.clockwise.circle.fill", Paint.spread(id)) : knownKind.look } }
extension Visit: Looked { public var usualLook: Look { knownKind.look } }
extension TyreSet: Looked { public var usualLook: Look { knownSeason.look } }
extension Workshop: Looked { public var usualLook: Look { Look("wrench.adjustable.fill", Paint.spread(id)) } }
extension Mention: Looked { public var usualLook: Look { Look("text.bubble.fill", Paint.spread(id)) } }
extension Fact: Looked { public var usualLook: Look { Look.fact(label) } }

/// Finding a symbol by an everyday word: Apple's names are American and technical ("tire", "fuelpump").
public enum SymbolSearch {
    static let words: [String: [String]] = [
        "tyre": ["tire"], "wheel": ["tire", "steeringwheel"], "motorhome": ["bus", "tent", "suv", "truck"], "camper": ["bus", "tent", "suv", "truck"], "caravan": ["bus", "tent"], "van": ["bus", "truck", "suv"],
        "lorry": ["truck"], "motorbike": ["motorcycle"], "bike": ["bicycle", "motorcycle"], "petrol": ["fuelpump"], "diesel": ["fuelpump"], "fuel": ["fuelpump"], "gas": ["fuelpump", "flame"],
        "garage": ["car", "door.garage"], "workshop": ["wrench", "hammer", "screwdriver"], "repair": ["wrench", "hammer", "screwdriver"], "service": ["wrench", "gearshape"], "tool": ["wrench", "hammer", "screwdriver"], "tools": ["wrench", "hammer", "screwdriver"],
        "money": ["banknote", "creditcard", "kronasign", "eurosign"], "cost": ["banknote", "creditcard", "kronasign"], "krona": ["kronasign"], "tax": ["banknote", "building.columns"], "insurance": ["umbrella", "shield"],
        "winter": ["snowflake"], "snow": ["snowflake"], "ice": ["snowflake"], "summer": ["sun.max"], "damp": ["drop", "humidity"], "water": ["drop"], "rain": ["cloud.rain", "umbrella"], "wiper": ["wiper"],
        "lamp": ["lightbulb", "lamp", "headlight"], "bulb": ["lightbulb"], "light": ["light", "sun"], "horn": ["horn", "speaker"], "brake": ["brakesignal", "abs"], "seat": ["carseat", "chair"], "belt": ["seatbelt"],
        "phone": ["phone"], "call": ["phone"], "home": ["house"], "parking": ["parkingsign"], "road": ["road"], "trip": ["road", "map", "suitcase"], "holiday": ["beach", "suitcase", "airplane"], "camping": ["tent"], "bed": ["bed"], "toilet": ["toilet"], "kitchen": ["fork.knife", "stove", "refrigerator"],
        "fridge": ["refrigerator"], "picture": ["photo"], "paper": ["doc"], "invoice": ["doc", "scroll"], "colour": ["paintpalette", "paintbrush"], "paint": ["paintbrush", "paintpalette"], "warning": ["exclamationmark"], "clean": ["bubbles", "sparkles"], "wash": ["wash", "bubbles"],
        "dog": ["dog", "pawprint"], "friend": ["person"], "people": ["person"], "date": ["calendar"], "time": ["clock"], "speed": ["gauge", "speedometer"], "pressure": ["gauge"], "electric": ["bolt"], "charge": ["bolt", "battery"],
    ]
    /// Every word typed must fit a symbol's name, itself or through an everyday word.
    public static func find(_ typed: String, in names: [String]) -> [String] {
        let asked = typed.lowercased().split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init)
        guard !asked.isEmpty else { return names }
        let fits = asked.map { w -> (own: String, others: [String]) in (w, words[w] ?? []) }
        // The word itself, or one of its everyday meanings as a whole start of a part ("tent" is not "content").
        func hit(_ name: String, _ f: (own: String, others: [String])) -> Bool {
            name.contains(f.own) || f.others.contains { o in name.hasPrefix(o) || name.contains("." + o) }
        }
        let found = names.filter { n in fits.allSatisfy { hit(n, $0) } }
        // Names that start with the word come first.
        let lead = [fits[0].own] + fits[0].others
        return found.filter { n in lead.contains { n.hasPrefix($0) } } + found.filter { n in !lead.contains { n.hasPrefix($0) } }
    }
}
