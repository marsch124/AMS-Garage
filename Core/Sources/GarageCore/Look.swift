import Foundation

// The icon and the colour of a thing: his own choice when he made one, else one found from what the thing is.

/// The paint box: colours cars are really painted in (0.4). A record keeps the NUMBER of a colour: never change the
/// order, only add at the end. The first 28 numbers were other colours in 0.3 (violet, pink, lime …); a record that has
/// one now shows the paint in its place. No teal, no violet, no pink. The reds are for vehicles only: elsewhere red is late.
public enum Paint {
    public struct Pot: Sendable, Equatable { public let name: String; public let hex: String }
    public static let pots: [Pot] = [
        Pot(name: "Blue", hex: "1D4F91"), Pot(name: "Silver", hex: "B4B8BB"), Pot(name: "Bronze", hex: "7A6248"), Pot(name: "Brown", hex: "6B4630"),
        Pot(name: "Royal blue", hex: "2B3F86"), Pot(name: "Blue grey", hex: "5C6B78"), Pot(name: "Green", hex: "2F6B4A"), Pot(name: "Amber", hex: "F59E0B"),
        Pot(name: "Orange", hex: "E56A17"), Pot(name: "Yellow", hex: "F2C230"), Pot(name: "Sage green", hex: "8A9A7B"), Pot(name: "Light blue", hex: "7FA6C9"),
        Pot(name: "Champagne", hex: "D3C3A3"), Pot(name: "Ocean blue", hex: "2A66AE"), Pot(name: "Light grey", hex: "9DA3A8"), Pot(name: "Dark blue", hex: "1B2A49"),
        Pot(name: "Racing green", hex: "14402B"), Pot(name: "Olive green", hex: "5B5F3A"), Pot(name: "Gold", hex: "A88B4C"), Pot(name: "Copper", hex: "A5592A"),
        Pot(name: "Graphite", hex: "474A50"), Pot(name: "Ice blue", hex: "A9C0D3"), Pot(name: "Beige", hex: "D0B084"), Pot(name: "Pale green", hex: "B4C0A4"),
        Pot(name: "Dark brown", hex: "3F2E27"), Pot(name: "Ivory", hex: "E6DAC0"), Pot(name: "Anthracite", hex: "373F43"), Pot(name: "Steel blue", hex: "4A6583"),
        Pot(name: "White", hex: "F7F8F6"), Pot(name: "Pearl white", hex: "ECE9E0"), Pot(name: "Black", hex: "131516"), Pot(name: "Cement grey", hex: "82898E"),
        Pot(name: "Red", hex: "AB2524"), Pot(name: "Dark red", hex: "8D1D2C"), Pot(name: "Sand", hex: "B7A58B"), Pot(name: "Stone grey", hex: "8C857B"),
        Pot(name: "Midnight blue", hex: "14202E"), Pot(name: "Dark grey", hex: "5A5F63"), Pot(name: "Burgundy", hex: "5E2028"), Pot(name: "Bright red", hex: "C4161C"),
    ]
    public static let blue = 0, silver = 1, bronze = 2, brown = 3, royalBlue = 4, blueGrey = 5, green = 6, amber = 7,
                      orange = 8, yellow = 9, sageGreen = 10, lightBlue = 11, champagne = 12, oceanBlue = 13, lightGrey = 14, darkBlue = 15,
                      racingGreen = 16, oliveGreen = 17, gold = 18, copper = 19, graphite = 20, iceBlue = 21, beige = 22, paleGreen = 23,
                      darkBrown = 24, ivory = 25, anthracite = 26, steelBlue = 27, white = 28, pearlWhite = 29, black = 30, cementGrey = 31,
                      red = 32, darkRed = 33, sand = 34, stoneGrey = 35, midnightBlue = 36, darkGrey = 37, burgundy = 38, brightRed = 39
    /// As they stand in the chooser, by family: white and silver, grey and black, blue, green, red, yellow and brown.
    public static let shelf = [white, pearlWhite, ivory, silver, lightGrey, cementGrey, stoneGrey, darkGrey,
                               blueGrey, graphite, anthracite, black, midnightBlue, darkBlue, royalBlue, blue,
                               oceanBlue, steelBlue, lightBlue, iceBlue, paleGreen, sageGreen, oliveGreen, green,
                               racingGreen, brightRed, red, darkRed, burgundy, orange, amber, yellow,
                               champagne, beige, sand, gold, bronze, copper, brown, darkBrown]
    /// Only a vehicle can be red.
    public static let reds: Set<Int> = [red, darkRed, brightRed, burgundy]
    public static let shelfForThings = shelf.filter { !reds.contains($0) }
    /// What a new vehicle starts with, one after the other (numbers 0.3 knows too).
    static let firstPaints = [blue, silver, anthracite, racingGreen, brown, beige, oceanBlue, graphite]
    public static func index(_ i: Int) -> Int { ((i % pots.count) + pots.count) % pots.count }
    public static func hex(_ i: Int) -> String { pots[index(i)].hex }
    /// A steady colour for a name or an id, so a list of like things is not all one colour.
    public static func spread(_ key: String) -> Int {
        let round = [lightBlue, orange, green, oceanBlue, iceBlue, steelBlue, blue, sageGreen, gold, copper, graphite, bronze]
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
        (["pressure"], Look("gauge.with.dots.needle.67percent", Paint.oceanBlue)),
        (["tyre", "tire", "wheel", "rim"], Look("tire", Paint.brown)),
        (["oil"], Look("oilcan.fill", Paint.gold)),
        (["wiper"], Look("windshield.front.and.wiper", Paint.lightBlue)),
        (["bulb", "lamp", "light", "headl"], Look("lightbulb.fill", Paint.yellow)),
        (["fuel", "petrol", "diesel", "adblue"], Look("fuelpump.fill", Paint.green)),
        (["first in", "year", "date", "bought"], Look("calendar", Paint.gold)),
        (["chassis", "vin", "number", "code"], Look("number", Paint.royalBlue)),
        (["height"], Look("arrow.up.and.down", Paint.steelBlue)),
        (["length", "width"], Look("arrow.left.and.right", Paint.blue)),
        (["weight", "load"], Look("scalemass.fill", Paint.oliveGreen)),
        (["gas", "bottle"], Look("flame.fill", Paint.orange)),
        (["key"], Look("key.fill", Paint.copper)),
        (["battery"], Look("minus.plus.batteryblock.fill", Paint.sageGreen)),
        (["coolant", "water", "fluid", "washer"], Look("drop.fill", Paint.iceBlue)),
        (["insurance"], Look("umbrella.fill", Paint.sageGreen)),
        (["engine", "motor"], Look("engine.combustion.fill", Paint.anthracite)),
        (["paint", "colour", "color"], Look("paintpalette.fill", Paint.gold)),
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
        case .repair: Paint.graphite
        case .tyres: Paint.brown
        case .inspection: Paint.green
        case .insurance: Paint.sageGreen
        case .tax: Paint.gold
        case .gas: Paint.orange
        case .damp: Paint.lightBlue
        case .other: Paint.sand
        }
        return Look(symbol, hue)
    }
    /// The slice's colour in the cost chart. Never red (alarms only), never teal.
    var hex: String { look.hex }
}
public extension ItemKind {
    var look: Look { Look(symbol, self == .winterTyres ? Paint.iceBlue : self == .summerTyres ? Paint.yellow : cost.look.hue) }
}
public extension TyreSeason {
    var look: Look { Look(symbol, self == .winter ? Paint.iceBlue : self == .summer ? Paint.yellow : Paint.sageGreen) }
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
