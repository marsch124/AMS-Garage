import Foundation

// Everything AMS Garage stores. One file in iCloud (`garage.json`), merged record by record.
// 🚨 A new stored field anywhere in here: raise `GarageData.currentFormat` by one in the same version.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented values.

/// What every record carries.
public struct Meta: Codable, Equatable, Sendable {
    public var createdAt: Date
    public var modifiedAt: Date
    /// Removed records stay as a tombstone so the removal reaches the other devices.
    public var deletedAt: Date?
    public init(now: Date = .stamp) { createdAt = now; modifiedAt = now; deletedAt = nil }
    enum CodingKeys: String, CodingKey { case createdAt, modifiedAt, deletedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        createdAt = try c.get(.createdAt, Date(timeIntervalSince1970: 0))
        modifiedAt = try c.get(.modifiedAt, createdAt)
        deletedAt = try c.opt(.deletedAt)
    }
    public mutating func touch(_ now: Date = .stamp) { modifiedAt = now }
}

// MARK: - Kinds

/// What a vehicle is. A motorhome also gets a gas check and a damp check.
public enum VehicleKind: String, CaseIterable, Identifiable, Sendable {
    case car, motorhome
    public var id: String { rawValue }
    public var title: String { self == .car ? "Car" : "Motorhome" }
    /// SF Symbol.
    public var symbol: String { self == .car ? "car.fill" : "bus.fill" }
}

/// What a visit was for — also the slices of "cost per year".
public enum CostKind: String, CaseIterable, Identifiable, Sendable {
    case service, repair, tyres, inspection, insurance, tax, gas, damp, other
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .service: "Service"
        case .repair: "Repair"
        case .tyres: "Tyres"
        case .inspection: "Inspection"
        case .insurance: "Insurance"
        case .tax: "Vehicle tax"
        case .gas: "Gas check"
        case .damp: "Damp check"
        case .other: "Other"
        }
    }
    /// SF Symbol.
    public var symbol: String {
        switch self {
        case .service: "wrench.and.screwdriver.fill"
        case .repair: "hammer.fill"
        case .tyres: "tire"
        case .inspection: "checkmark.seal.fill"
        case .insurance: "umbrella.fill"
        case .tax: "banknote.fill"
        case .gas: "flame.fill"
        case .damp: "drop.fill"
        case .other: "star.fill"
        }
    }
    /// Only a motorhome has these.
    public var motorhomeOnly: Bool { self == .gas || self == .damp }
}

/// Something that comes round again and has a date.
public enum ItemKind: String, CaseIterable, Identifiable, Sendable {
    case service, inspection, winterTyres, summerTyres, insurance, tax, gas, damp, other
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .service: "Service"
        case .inspection: "Inspection"
        case .winterTyres: "Winter tyres on"
        case .summerTyres: "Summer tyres on"
        case .insurance: "Insurance"
        case .tax: "Vehicle tax"
        case .gas: "Gas check"
        case .damp: "Damp check"
        case .other: "Other"
        }
    }
    /// SF Symbol.
    public var symbol: String {
        switch self {
        case .winterTyres: "snowflake"
        case .summerTyres: "sun.max.fill"
        default: cost.symbol
        }
    }
    /// Which slice of the cost a visit for this counts in.
    public var cost: CostKind {
        switch self {
        case .service: .service
        case .inspection: .inspection
        case .winterTyres, .summerTyres: .tyres
        case .insurance: .insurance
        case .tax: .tax
        case .gas: .gas
        case .damp: .damp
        case .other: .other
        }
    }
    /// How often, in months, when a vehicle is new in the app. He can change every one.
    public var usualMonths: Int { self == .inspection ? 14 : self == .gas ? 24 : 12 }
    /// Falls on the same day every year (a tyre change, a renewal): the next one keeps the day, whenever it was done.
    public var keepsItsDay: Bool { [.winterTyres, .summerTyres, .insurance, .tax].contains(self) }
    /// The Swedish inspection rule: the whole month counts, so the next date is the last day of its month.
    public var endsItsMonth: Bool { self == .inspection }
    /// What a new vehicle of this kind starts with, in this order.
    public static func usual(for kind: VehicleKind) -> [ItemKind] {
        let all: [ItemKind] = [.service, .inspection, .winterTyres, .summerTyres, .insurance, .tax]
        return kind == .motorhome ? all + [.gas, .damp] : all
    }
}

// MARK: - A vehicle

public struct Vehicle: Record, Sendable {
    public static let kindName = "Vehicle"
    public var id: String
    public var meta: Meta
    public var name: String
    /// A `VehicleKind` raw value.
    public var kind: String
    /// Which of the vehicle colours (0, 1, 2 …).
    public var colour: Int
    /// The plate, if he wants it here. Free text.
    public var plate: String
    public var note: String
    /// The order on the first screen.
    public var order: Int
    /// The vehicle card: tyre size, pressures, oil and whatever else he wants at hand. In his order.
    public var facts: [Fact]
    /// His own icon (an SF Symbol); nil = the kind's.
    public var icon: String? = nil

    public init(id: String = newID("vehicle"), name: String = "", kind: VehicleKind = .car, colour: Int = 0, plate: String = "", note: String = "", order: Int = 0, facts: [Fact] = [], now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.name = name; self.kind = kind.rawValue; self.colour = colour; self.plate = plate; self.note = note; self.order = order; self.facts = facts
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, kind, colour, plate, note, order, facts, icon }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        name = try c.get(.name, ""); kind = try c.get(.kind, VehicleKind.car.rawValue)
        colour = try c.get(.colour, 0); plate = try c.get(.plate, ""); note = try c.get(.note, ""); order = try c.get(.order, 0)
        facts = try c.get(.facts, []); icon = try c.opt(.icon)
    }
    /// The card's lines that say something.
    public var liveFacts: [Fact] { facts.filter { !$0.value.trimmingCharacters(in: .whitespaces).isEmpty } }
    public var knownKind: VehicleKind { VehicleKind(rawValue: kind) ?? .car }
    /// The colours a vehicle can have: the whole paint box. Blue first, violet second.
    public static let colours = Paint.pots.map(\.hex)
    public var hex: String { Paint.hex(colour) }
}

/// One line of a vehicle card: what it is ("Tyre size") and what it says ("235/55 R18").
public struct Fact: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var label: String
    public var value: String
    /// His own icon (an SF Symbol) and colour (a number in `Paint`); nil = the usual one.
    public var icon: String? = nil
    public var hue: Int? = nil
    public init(id: String = newID("fact"), label: String, value: String = "") { self.id = id; self.label = label; self.value = value }
    enum CodingKeys: String, CodingKey { case id, label, value, icon, hue }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, newID("fact")); label = try c.get(.label, ""); value = try c.get(.value, "")
        icon = try c.opt(.icon); hue = try c.opt(.hue)
    }
    /// The lines a card offers before he adds his own. A motorhome has a few more.
    public static func usual(for kind: VehicleKind) -> [String] {
        let all = ["Tyre size", "Tyre pressure front", "Tyre pressure rear", "Engine oil", "Wiper blades", "Bulbs", "Fuel", "First in traffic", "Chassis number"]
        return kind == .motorhome ? all + ["Height", "Length", "Weight", "Gas bottles"] : all
    }
}

// MARK: - A workshop

/// A place that works on the vehicles: its name and its phone number.
public struct Workshop: Record, Sendable {
    public static let kindName = "Workshop"
    public var id: String
    public var meta: Meta
    public var name: String
    public var phone: String
    public var note: String
    /// His own icon (an SF Symbol) and colour (a number in `Paint`); nil = the usual one.
    public var icon: String? = nil
    public var hue: Int? = nil
    public init(id: String = newID("workshop"), name: String, phone: String = "", note: String = "", now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.name = name; self.phone = phone; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, phone, note, icon, hue }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        name = try c.get(.name, ""); phone = try c.get(.phone, ""); note = try c.get(.note, "")
        icon = try c.opt(.icon); hue = try c.opt(.hue)
    }
    /// The number as a phone can dial it ("+46701234567"); nil when there is none.
    public var dial: String? {
        let kept = phone.filter { $0.isNumber || $0 == "+" }
        return kept.filter(\.isNumber).count >= 3 ? kept : nil
    }
}

// MARK: - Something to mention

/// Something to say at the vehicle's next visit ("noise front left"). Gone once it was mentioned.
public struct Mention: Record, Sendable {
    public static let kindName = "Mention"
    public var id: String
    public var meta: Meta
    public var vehicleID: String
    public var text: String
    /// His own icon (an SF Symbol) and colour (a number in `Paint`); nil = the usual one.
    public var icon: String? = nil
    public var hue: Int? = nil
    public init(id: String = newID("mention"), vehicleID: String, text: String, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.vehicleID = vehicleID; self.text = text
    }
    enum CodingKeys: String, CodingKey { case id, meta, vehicleID, text, icon, hue }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        vehicleID = try c.decode(String.self, forKey: .vehicleID); text = try c.get(.text, "")
        icon = try c.opt(.icon); hue = try c.opt(.hue)
    }
}

// MARK: - Something that is due

/// One thing that comes round again for one vehicle: its next date, and how often.
public struct Item: Record, Sendable {
    public static let kindName = "Item"
    public static let months = 1...120
    public var id: String
    public var meta: Meta
    public var vehicleID: String
    /// An `ItemKind` raw value.
    public var kind: String
    /// His own name for an "other" item; empty = the kind's name.
    public var name: String
    /// The day it is due ("2027-05-31"); nil = no date yet.
    public var dueDay: String?
    /// How many months to the next one after it is done.
    public var everyMonths: Int
    /// The km reading it is due at; nil = by date only.
    public var dueKm: Int?
    /// How many km to the next one; nil = by date only.
    public var everyKm: Int?
    public var note: String
    /// His own icon (an SF Symbol) and colour (a number in `Paint`); nil = the usual one.
    public var icon: String? = nil
    public var hue: Int? = nil

    public init(id: String = newID("item"), vehicleID: String, kind: ItemKind, name: String = "", dueDay: String? = nil, everyMonths: Int? = nil,
                dueKm: Int? = nil, everyKm: Int? = nil, note: String = "", now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.vehicleID = vehicleID; self.kind = kind.rawValue; self.name = name
        self.dueDay = dueDay; self.everyMonths = everyMonths ?? kind.usualMonths; self.dueKm = dueKm; self.everyKm = everyKm; self.note = note
    }
    enum CodingKeys: String, CodingKey { case id, meta, vehicleID, kind, name, dueDay, everyMonths, dueKm, everyKm, note, icon, hue }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        vehicleID = try c.decode(String.self, forKey: .vehicleID)
        kind = try c.get(.kind, ItemKind.other.rawValue); name = try c.get(.name, "")
        dueDay = try c.opt(.dueDay); everyMonths = try c.get(.everyMonths, 12)
        dueKm = try c.opt(.dueKm); everyKm = try c.opt(.everyKm); note = try c.get(.note, "")
        icon = try c.opt(.icon); hue = try c.opt(.hue)
    }
    public var knownKind: ItemKind { ItemKind(rawValue: kind) ?? .other }
    public var title: String {
        let own = name.trimmingCharacters(in: .whitespaces)
        return own.isEmpty ? knownKind.title : own
    }
}

// MARK: - A visit

/// A photo or PDF kept with a visit. The file lives in the app's iCloud folder under "Papers".
public struct Paper: Codable, Equatable, Identifiable, Sendable {
    /// The file's name in the Papers folder.
    public var file: String
    /// What it was called where it came from ("Invoice 4711.pdf"); may be empty.
    public var title: String
    public var id: String { file }
    public init(file: String, title: String = "") { self.file = file; self.title = title }
    enum CodingKeys: String, CodingKey { case file, title }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        file = try c.decode(String.self, forKey: .file); title = try c.get(.title, "")
    }
    public var isPDF: Bool { file.lowercased().hasSuffix(".pdf") }
}

/// One thing done to a vehicle on one day, with what it cost.
public struct Visit: Record, Sendable {
    public static let kindName = "Visit"
    public var id: String
    public var meta: Meta
    public var vehicleID: String
    /// The day ("2027-03-14").
    public var day: String
    /// A `CostKind` raw value.
    public var kind: String
    /// What was done, in his words; may be empty.
    public var what: String
    /// In kronor; nil = not typed.
    public var cost: Double?
    /// The km reading that day; nil = not typed.
    public var km: Int?
    public var workshop: String
    public var note: String
    public var papers: [Paper]
    /// The due item this visit ticked off, if any.
    public var itemID: String?
    /// His own icon (an SF Symbol) and colour (a number in `Paint`); nil = the usual one.
    public var icon: String? = nil
    public var hue: Int? = nil

    public init(id: String = newID("visit"), vehicleID: String, day: String, kind: CostKind, what: String = "", cost: Double? = nil, km: Int? = nil,
                workshop: String = "", note: String = "", papers: [Paper] = [], itemID: String? = nil, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.vehicleID = vehicleID; self.day = day; self.kind = kind.rawValue; self.what = what
        self.cost = cost; self.km = km; self.workshop = workshop; self.note = note; self.papers = papers; self.itemID = itemID
    }
    enum CodingKeys: String, CodingKey { case id, meta, vehicleID, day, kind, what, cost, km, workshop, note, papers, itemID, icon, hue }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        vehicleID = try c.decode(String.self, forKey: .vehicleID)
        day = try c.decode(String.self, forKey: .day)
        kind = try c.get(.kind, CostKind.other.rawValue); what = try c.get(.what, "")
        cost = try c.opt(.cost); km = try c.opt(.km)
        workshop = try c.get(.workshop, ""); note = try c.get(.note, "")
        papers = try c.get(.papers, []); itemID = try c.opt(.itemID)
        icon = try c.opt(.icon); hue = try c.opt(.hue)
    }
    public var knownKind: CostKind { CostKind(rawValue: kind) ?? .other }
    /// The line a list shows: his words, else the kind.
    public var title: String {
        let own = what.trimmingCharacters(in: .whitespaces)
        return own.isEmpty ? knownKind.title : own
    }
    /// The year the cost counts in ("2027").
    public var year: Int? { Int(day.prefix(4)) }
}

// MARK: - A set of tyres

public enum TyreSeason: String, CaseIterable, Identifiable, Sendable {
    case winter, summer, allYear
    public var id: String { rawValue }
    public var title: String { self == .winter ? "Winter" : self == .summer ? "Summer" : "All year" }
    public var symbol: String { self == .winter ? "snowflake" : self == .summer ? "sun.max.fill" : "tire" }
}

/// Where a set that is not on the vehicle is kept.
public enum TyrePlace: String, CaseIterable, Identifiable, Sendable {
    case home, hotel
    public var id: String { rawValue }
    public var title: String { self == .home ? "At home" : "Tyre hotel" }
}

public struct TyreSet: Record, Sendable {
    public static let kindName = "Tyre set"
    public static let tread = 0.0...20.0
    public var id: String
    public var meta: Meta
    public var vehicleID: String
    /// A `TyreSeason` raw value.
    public var season: String
    /// The make and model, in his words; may be empty.
    public var name: String
    public var studded: Bool
    /// The day the set was bought; nil = not typed.
    public var boughtDay: String?
    /// Tread depth in mm when last measured, and the day.
    public var treadMm: Double?
    public var treadDay: String?
    /// This set is on the vehicle now.
    public var isOn: Bool
    /// A `TyrePlace` raw value: where it is kept while off.
    public var place: String
    /// The tyre hotel's name, in his words.
    public var placeName: String
    /// What the tyre hotel costs a year, in kronor (for his eyes; it counts in "cost per year" only as a visit).
    public var hotelCost: Double?
    /// His own icon (an SF Symbol) and colour (a number in `Paint`); nil = the usual one.
    public var icon: String? = nil
    public var hue: Int? = nil

    public init(id: String = newID("tyres"), vehicleID: String, season: TyreSeason, name: String = "", studded: Bool = false, boughtDay: String? = nil,
                treadMm: Double? = nil, treadDay: String? = nil, isOn: Bool = false, place: TyrePlace = .home, placeName: String = "", hotelCost: Double? = nil, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.vehicleID = vehicleID; self.season = season.rawValue; self.name = name; self.studded = studded
        self.boughtDay = boughtDay; self.treadMm = treadMm; self.treadDay = treadDay; self.isOn = isOn; self.place = place.rawValue; self.placeName = placeName; self.hotelCost = hotelCost
    }
    enum CodingKeys: String, CodingKey { case id, meta, vehicleID, season, name, studded, boughtDay, treadMm, treadDay, isOn, place, placeName, hotelCost, icon, hue }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        vehicleID = try c.decode(String.self, forKey: .vehicleID)
        season = try c.get(.season, TyreSeason.summer.rawValue); name = try c.get(.name, ""); studded = try c.get(.studded, false)
        boughtDay = try c.opt(.boughtDay); treadMm = try c.opt(.treadMm); treadDay = try c.opt(.treadDay)
        isOn = try c.get(.isOn, false); place = try c.get(.place, TyrePlace.home.rawValue); placeName = try c.get(.placeName, ""); hotelCost = try c.opt(.hotelCost)
        icon = try c.opt(.icon); hue = try c.opt(.hue)
    }
    public var knownSeason: TyreSeason { TyreSeason(rawValue: season) ?? .summer }
    public var knownPlace: TyrePlace { TyrePlace(rawValue: place) ?? .home }
    public var title: String {
        let own = name.trimmingCharacters(in: .whitespaces)
        return knownSeason.title + " tyres" + (own.isEmpty ? "" : " · " + own)
    }
}

// MARK: - The whole file

public struct GarageData: Codable, Equatable, Sendable {
    /// 2 (0.2): workshops, things to mention, the vehicle card.
    /// 3 (0.3): his own icons and colours.
    public static let currentFormat = 3
    public var format: Int
    public var vehicles: [Vehicle]
    public var items: [Item]
    public var visits: [Visit]
    public var tyreSets: [TyreSet]
    public var workshops: [Workshop]
    public var mentions: [Mention]
    /// Records this version could not read, kept exactly as they were in the file and written back untouched.
    public var unreadableVehicles: [JSONValue]
    public var unreadableItems: [JSONValue]
    public var unreadableVisits: [JSONValue]
    public var unreadableTyreSets: [JSONValue]
    public var unreadableWorkshops: [JSONValue]
    public var unreadableMentions: [JSONValue]

    public init(vehicles: [Vehicle] = [], items: [Item] = [], visits: [Visit] = [], tyreSets: [TyreSet] = [], workshops: [Workshop] = [], mentions: [Mention] = []) {
        format = 1
        self.vehicles = vehicles; self.items = items; self.visits = visits; self.tyreSets = tyreSets; self.workshops = workshops; self.mentions = mentions
        unreadableVehicles = []; unreadableItems = []; unreadableVisits = []; unreadableTyreSets = []; unreadableWorkshops = []; unreadableMentions = []
    }
    enum CodingKeys: String, CodingKey { case format, vehicles, items, visits, tyreSets, workshops, mentions }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        format = try c.get(.format, 1)
        let a: (items: [Vehicle], unreadable: [JSONValue]) = try c.lossy(.vehicles)
        let b: (items: [Item], unreadable: [JSONValue]) = try c.lossy(.items)
        let v: (items: [Visit], unreadable: [JSONValue]) = try c.lossy(.visits)
        let t: (items: [TyreSet], unreadable: [JSONValue]) = try c.lossy(.tyreSets)
        vehicles = a.items; unreadableVehicles = a.unreadable
        items = b.items; unreadableItems = b.unreadable
        visits = v.items; unreadableVisits = v.unreadable
        tyreSets = t.items; unreadableTyreSets = t.unreadable
        let w: (items: [Workshop], unreadable: [JSONValue]) = c.contains(.workshops) ? try c.lossy(.workshops) : ([], [])
        let m: (items: [Mention], unreadable: [JSONValue]) = c.contains(.mentions) ? try c.lossy(.mentions) : ([], [])
        workshops = w.items; unreadableWorkshops = w.unreadable
        mentions = m.items; unreadableMentions = m.unreadable
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(max(format, neededFormat), forKey: .format)
        var a = c.nestedUnkeyedContainer(forKey: .vehicles)
        for x in vehicles { try a.encode(x) }; for x in unreadableVehicles { try a.encode(x) }
        var b = c.nestedUnkeyedContainer(forKey: .items)
        for x in items { try b.encode(x) }; for x in unreadableItems { try b.encode(x) }
        var v = c.nestedUnkeyedContainer(forKey: .visits)
        for x in visits { try v.encode(x) }; for x in unreadableVisits { try v.encode(x) }
        var t = c.nestedUnkeyedContainer(forKey: .tyreSets)
        for x in tyreSets { try t.encode(x) }; for x in unreadableTyreSets { try t.encode(x) }
        var w = c.nestedUnkeyedContainer(forKey: .workshops)
        for x in workshops { try w.encode(x) }; for x in unreadableWorkshops { try w.encode(x) }
        var m = c.nestedUnkeyedContainer(forKey: .mentions)
        for x in mentions { try m.encode(x) }; for x in unreadableMentions { try m.encode(x) }
    }

    /// The lowest format that can hold what is in here: 2 only once a workshop, something to mention or a vehicle card
    /// exists, 3 only once he chose an icon or a colour. Until then the file stays one an older device may write.
    public var neededFormat: Int {
        let own = vehicles.contains { $0.hasOwnLook || $0.facts.contains(where: \.hasOwnLook) } || items.contains(where: \.hasOwnLook)
            || visits.contains(where: \.hasOwnLook) || tyreSets.contains(where: \.hasOwnLook) || workshops.contains(where: \.hasOwnLook) || mentions.contains(where: \.hasOwnLook)
        if own { return 3 }
        let new = !workshops.isEmpty || !mentions.isEmpty || !unreadableWorkshops.isEmpty || !unreadableMentions.isEmpty || vehicles.contains { !$0.facts.isEmpty }
        return new ? 2 : 1
    }

    /// What a copy to read carries: only what is there now. Nothing removed, nothing unreadable, no paper names.
    public var forReading: GarageData {
        var out = GarageData(vehicles: vehicles.filter { !$0.isRemoved }, items: items.filter { !$0.isRemoved },
                             visits: visits.filter { !$0.isRemoved && vehicle($0.vehicleID) != nil }, tyreSets: tyreSets.filter { !$0.isRemoved },
                             workshops: liveWorkshops, mentions: mentions.filter { !$0.isRemoved })
        for i in out.visits.indices { out.visits[i].papers = [] }
        out.format = max(format, neededFormat)
        return out
    }

    /// A file written by a newer version of the app: this version shows it but never writes over it.
    public var isFromNewerVersion: Bool { format > GarageData.currentFormat }

    /// In his order, then by name.
    public var liveVehicles: [Vehicle] {
        vehicles.filter { !$0.isRemoved }.sorted { ($0.order, $0.name.lowercased(), $0.id) < ($1.order, $1.name.lowercased(), $1.id) }
    }
    public func vehicle(_ id: String) -> Vehicle? { vehicles.first { $0.id == id && !$0.isRemoved } }
    public func item(_ id: String) -> Item? { items.first { $0.id == id && !$0.isRemoved } }
    public func visit(_ id: String) -> Visit? { visits.first { $0.id == id && !$0.isRemoved } }
    public func tyreSet(_ id: String) -> TyreSet? { tyreSets.first { $0.id == id && !$0.isRemoved } }
    /// A vehicle's items (of a vehicle that is still there).
    public func items(of vehicleID: String) -> [Item] { items.filter { !$0.isRemoved && $0.vehicleID == vehicleID } }
    /// Newest first.
    public func visits(of vehicleID: String? = nil) -> [Visit] {
        visits.filter { !$0.isRemoved && (vehicleID == nil ? vehicle($0.vehicleID) != nil : $0.vehicleID == vehicleID) }
            .sorted { ($0.day, $0.meta.createdAt) > ($1.day, $1.meta.createdAt) }
    }
    /// Winter, summer, all year.
    public func tyreSets(of vehicleID: String) -> [TyreSet] {
        let order: [TyreSeason] = [.winter, .summer, .allYear]
        return tyreSets.filter { !$0.isRemoved && $0.vehicleID == vehicleID }
            .sorted { (order.firstIndex(of: $0.knownSeason) ?? 9, $0.meta.createdAt) < (order.firstIndex(of: $1.knownSeason) ?? 9, $1.meta.createdAt) }
    }
    /// By name. Two devices that typed the same new name at the same moment made two records: one shows, the one
    /// with a phone number, a note or a chosen look first, else the older.
    public var liveWorkshops: [Workshop] {
        var seen = Set<String>()
        func bare(_ w: Workshop) -> Int { w.phone.isEmpty && w.note.isEmpty && !w.hasOwnLook ? 1 : 0 }
        return workshops.filter { !$0.isRemoved }.sorted { (bare($0), $0.meta.createdAt, $0.id) < (bare($1), $1.meta.createdAt, $1.id) }
            .filter { seen.insert($0.name.trimmingCharacters(in: .whitespaces).lowercased()).inserted }
            .sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) }
    }
    public func workshop(_ id: String) -> Workshop? { workshops.first { $0.id == id && !$0.isRemoved } }
    public func workshop(named name: String) -> Workshop? {
        let key = name.trimmingCharacters(in: .whitespaces).lowercased()
        return key.isEmpty ? nil : liveWorkshops.first { $0.name.trimmingCharacters(in: .whitespaces).lowercased() == key }
    }
    public func mention(_ id: String) -> Mention? { mentions.first { $0.id == id && !$0.isRemoved } }
    /// What is still to mention for a vehicle, the oldest first.
    public func mentions(of vehicleID: String) -> [Mention] {
        mentions.filter { !$0.isRemoved && $0.vehicleID == vehicleID }.sorted { ($0.meta.createdAt, $0.id) < ($1.meta.createdAt, $1.id) }
    }
    /// The newest km reading typed for a vehicle, with its day; nil = none typed.
    public func latestKm(of vehicleID: String) -> (km: Int, day: String)? {
        visits(of: vehicleID).first { $0.km != nil }.flatMap { v in v.km.map { ($0, v.day) } }
    }

    /// Two copies of the file become one: the newest change of each record wins.
    public static func merged(_ a: GarageData, _ b: GarageData) -> GarageData {
        var out = a
        out.format = max(a.format, b.format)
        out.vehicles = mergeRecords(a.vehicles, b.vehicles)
        out.items = mergeRecords(a.items, b.items)
        out.visits = mergeRecords(a.visits, b.visits)
        out.tyreSets = mergeRecords(a.tyreSets, b.tyreSets)
        out.workshops = mergeRecords(a.workshops, b.workshops)
        out.mentions = mergeRecords(a.mentions, b.mentions)
        out.unreadableWorkshops = keepOnce(a.unreadableWorkshops + b.unreadableWorkshops)
        out.unreadableMentions = keepOnce(a.unreadableMentions + b.unreadableMentions)
        out.unreadableVehicles = keepOnce(a.unreadableVehicles + b.unreadableVehicles)
        out.unreadableItems = keepOnce(a.unreadableItems + b.unreadableItems)
        out.unreadableVisits = keepOnce(a.unreadableVisits + b.unreadableVisits)
        out.unreadableTyreSets = keepOnce(a.unreadableTyreSets + b.unreadableTyreSets)
        return out
    }
    private static func keepOnce(_ list: [JSONValue]) -> [JSONValue] {
        var out: [JSONValue] = []
        for v in list where !out.contains(v) { out.append(v) }
        return out
    }
}
