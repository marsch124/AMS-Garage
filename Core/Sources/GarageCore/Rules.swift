import Foundation

// The rules of AMS Garage, pure: when the next one is due, how a due date reads, what a year cost, what a tyre
// set's age and tread say, which notices are set. No screens and no disk here.

public extension Day {
    /// The same day so many months later; a day that month does not have becomes its last day (31 Jan + 1 → 28 Feb).
    static func adding(_ text: String, months: Int, calendar: Calendar = .current) -> String? {
        guard let d = date(text, calendar: calendar), let out = calendar.date(byAdding: .month, value: months, to: d) else { return nil }
        return self.text(out, calendar: calendar)
    }
    /// The last day of that day's month.
    static func endOfMonth(_ text: String, calendar: Calendar = .current) -> String? {
        guard let d = date(text, calendar: calendar), let days = calendar.range(of: .day, in: .month, for: d) else { return nil }
        var c = calendar.dateComponents([.year, .month], from: d)
        c.day = days.count
        return calendar.date(from: c).map { self.text($0, calendar: calendar) }
    }
    /// Whole days from one day to another (negative when the second is earlier); nil when either is not a day.
    static func days(from a: String, to b: String, calendar: Calendar = .current) -> Int? {
        guard let x = date(a, calendar: calendar), let y = date(b, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: x, to: y).day
    }
}

// MARK: - When the next one is due

public enum Due {
    /// The next due day after something was done on `doneDay`.
    /// - An inspection: the last day of the month, `months` after the month it was done in (the Swedish rule).
    /// - A tyre change, a renewal, the tax: the same day as before, in the first year after the day it was done.
    /// - Everything else: `months` after the day it was done.
    public static func next(kind: ItemKind, months: Int, doneDay: String, previousDue: String?, calendar: Calendar = .current) -> String? {
        let m = min(max(months, Item.months.lowerBound), Item.months.upperBound)
        if kind.endsItsMonth {
            return Day.adding(doneDay, months: m, calendar: calendar).flatMap { Day.endOfMonth($0, calendar: calendar) }
        }
        if kind.keepsItsDay, let previousDue, Day.date(previousDue, calendar: calendar) != nil {
            // Steps of `m` months from the day it was due, until it lies well after the day it was done: done up to
            // half a rhythm early still counts for this turn (winter tyres put on in October, due 15 November).
            var next = previousDue
            var step = 0
            while let gap = Day.days(from: doneDay, to: next, calendar: calendar), gap < m * 15, step < 400 {
                step += 1
                guard let later = Day.adding(previousDue, months: m * step, calendar: calendar) else { return nil }
                next = later
            }
            return next
        }
        return Day.adding(doneDay, months: m, calendar: calendar)
    }

    /// How urgent an item is.
    public enum Level: Int, Sendable, Comparable {
        case late = 0, soon = 1, later = 2, none = 3
        public static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }
    /// "Soon" starts this many days before the date, and this many km before the reading.
    public static let soonDays = 30
    public static let soonKm = 1500

    public struct State: Equatable, Sendable {
        public var level: Level
        /// Days to the date (negative = late); nil = no date.
        public var daysLeft: Int?
        /// Km to the reading (negative = past it); nil = no km rule or no reading typed yet.
        public var kmLeft: Int?
        /// "8 days late", "in 3 weeks", "31 May" — with "about 4 200 km left" when a km rule is known.
        public var text: String
    }

    public static func state(_ item: Item, latestKm: Int?, today: String = Day.today, calendar: Calendar = .current) -> State {
        let days = item.dueDay.flatMap { Day.days(from: today, to: $0, calendar: calendar) }
        let km: Int? = if let due = item.dueKm, let latestKm { due - latestKm } else { nil }
        var level = Level.none
        if let days { level = days < 0 ? .late : days <= soonDays ? .soon : .later }
        if let km {
            let byKm: Level = km <= 0 ? .late : km <= soonKm ? .soon : .later
            level = min(level, byKm)
        }
        var parts: [String] = []
        if let days, let day = item.dueDay { parts.append(dateText(days: days, day: day, today: today, endsMonth: item.knownKind.endsItsMonth, calendar: calendar)) }
        if let km { parts.append(km <= 0 ? "\(Money.grouped(-km)) km over" : "about \(Money.grouped(km)) km left") }
        else if let due = item.dueKm { parts.append("at \(Money.grouped(due)) km") }
        return State(level: level, daysLeft: days, kmLeft: km, text: parts.isEmpty ? "No date yet" : parts.joined(separator: " · "))
    }

    static func dateText(days: Int, day: String, today: String, endsMonth: Bool, calendar: Calendar) -> String {
        if days < 0 { return days == -1 ? "1 day late" : "\(-days) days late" }
        if days == 0 { return "today" }
        if days == 1 { return "tomorrow" }
        if days < 14 { return "in \(days) days" }
        if days <= 56 { return "in \(days / 7) weeks" }
        return (endsMonth ? "by " : "") + shortDay(day, today: today, calendar: calendar)
    }

    /// "31 May", with the year when it is not this year: "31 May 2028".
    public static func shortDay(_ day: String, today: String = Day.today, calendar: Calendar = .current) -> String {
        guard let d = Day.date(day, calendar: calendar) else { return day }
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let base = "\(c.day ?? 0) \(months[max(0, min(11, (c.month ?? 1) - 1))])"
        return day.prefix(4) == today.prefix(4) ? base : base + " \(c.year ?? 0)"
    }

    /// One row of "due next": an item with how it stands.
    public struct Row: Equatable, Identifiable, Sendable {
        public var item: Item
        public var state: State
        public var id: String { item.id }
    }

    /// A vehicle's items, the most urgent first: late, soon, later (by date), then those with no date (in the usual order).
    public static func rows(_ data: GarageData, vehicleID: String, today: String = Day.today, calendar: Calendar = .current) -> [Row] {
        let km = data.latestKm(of: vehicleID)?.km
        let usual = ItemKind.allCases
        return data.items(of: vehicleID).map { Row(item: $0, state: state($0, latestKm: km, today: today, calendar: calendar)) }
            .sorted { a, b in
                let x = (a.state.daysLeft == nil && a.state.kmLeft == nil) ? 1 : 0, y = (b.state.daysLeft == nil && b.state.kmLeft == nil) ? 1 : 0
                if x != y { return x < y }
                if x == 1 { return (usual.firstIndex(of: a.item.knownKind) ?? 99, a.item.meta.createdAt, a.item.id) < (usual.firstIndex(of: b.item.knownKind) ?? 99, b.item.meta.createdAt, b.item.id) }
                return (a.state.daysLeft ?? Int.max, a.state.kmLeft ?? Int.max, a.item.id) < (b.state.daysLeft ?? Int.max, b.state.kmLeft ?? Int.max, b.item.id)
            }
    }
}

// MARK: - Changes that follow a rule

public enum Garage {
    /// A new vehicle with the items its kind usually has, none with a date yet.
    public static func newVehicle(name: String, kind: VehicleKind, in data: GarageData, now: Date = .stamp) -> (vehicle: Vehicle, items: [Item]) {
        let live = data.liveVehicles
        let used = Set(live.map { (($0.colour % Vehicle.colours.count) + Vehicle.colours.count) % Vehicle.colours.count })
        let colour = Paint.firstPaints.first { !used.contains($0) } ?? Paint.firstPaints[live.count % Paint.firstPaints.count]
        let v = Vehicle(name: name, kind: kind, colour: colour, order: (live.map(\.order).max() ?? -1) + 1, now: now)
        return (v, ItemKind.usual(for: kind).map { Item(vehicleID: v.id, kind: $0, now: now) })
    }

    /// "Done": the item gets its next date (and km), as the rule gives it. `nextDay` overrides the rule's date.
    public static func done(_ item: Item, on day: String, km: Int?, nextDay: String? = nil, now: Date = .stamp, calendar: Calendar = .current) -> Item {
        var out = item
        out.dueDay = nextDay ?? Due.next(kind: item.knownKind, months: item.everyMonths, doneDay: day, previousDue: item.dueDay, calendar: calendar)
        if let every = item.everyKm, every > 0 {
            if let km { out.dueKm = km + every } else { out.dueKm = nil }     // no reading typed: the old km mark is past and means nothing now
        }
        out.meta.modifiedAt = now
        return out
    }

    /// A tyre change was done: the set of that season goes on, every other set of the vehicle comes off.
    public static func tyresChanged(_ sets: [TyreSet], vehicleID: String, to season: TyreSeason, now: Date = .stamp) -> [TyreSet] {
        guard sets.contains(where: { !$0.isRemoved && $0.vehicleID == vehicleID && $0.knownSeason == season }) else { return sets }
        // With two sets of that season (an old one kept beside a new one) only the newest goes on.
        let pick = sets.filter { !$0.isRemoved && $0.vehicleID == vehicleID && $0.knownSeason == season }
            .max { a, b in
                // By the day bought when both have one, else by the day added to the app.
                if let x = a.boughtDay, let y = b.boughtDay, x != y { return x < y }
                return a.meta.createdAt < b.meta.createdAt
            }?.id
        return sets.map { s in
            guard !s.isRemoved, s.vehicleID == vehicleID else { return s }
            let on = s.id == pick
            guard s.isOn != on else { return s }
            var out = s; out.isOn = on; out.meta.modifiedAt = now
            return out
        }
    }

    /// Removing a vehicle removes what belongs to it, with tombstones.
    public static func removingVehicle(_ id: String, from data: GarageData, now: Date = .stamp) -> GarageData {
        var out = data
        func mark<T: Record>(_ path: WritableKeyPath<GarageData, [T]>, _ belongs: (T) -> Bool) {
            for i in out[keyPath: path].indices where !out[keyPath: path][i].isRemoved && belongs(out[keyPath: path][i]) {
                out[keyPath: path][i].meta.deletedAt = now; out[keyPath: path][i].meta.modifiedAt = now
            }
        }
        mark(\.vehicles) { $0.id == id }
        mark(\.items) { $0.vehicleID == id }
        mark(\.visits) { $0.vehicleID == id }
        mark(\.tyreSets) { $0.vehicleID == id }
        mark(\.mentions) { $0.vehicleID == id }
        return out
    }
}

// MARK: - Cost

public enum Costs {
    /// What one year cost, slice by slice. Only slices with a cost are listed, in the usual order.
    public struct Year: Equatable, Identifiable, Sendable {
        public var year: Int
        public var slices: [(kind: CostKind, sum: Double)]
        public var id: Int { year }
        public var total: Double { slices.reduce(0) { $0 + $1.sum } }
        public static func == (a: Year, b: Year) -> Bool { a.year == b.year && a.slices.map(\.kind) == b.slices.map(\.kind) && a.slices.map(\.sum) == b.slices.map(\.sum) }
    }

    /// A vehicle's cost in one year (every vehicle when `vehicleID` is nil). Visits without a cost count as nothing.
    public static func total(_ data: GarageData, vehicleID: String?, year: Int) -> Double {
        data.visits(of: vehicleID).filter { $0.year == year }.reduce(0) { $0 + ($1.cost ?? 0) }
    }

    /// Every year that has a visit, the newest first.
    public static func years(_ data: GarageData, vehicleID: String?) -> [Year] {
        let visits = data.visits(of: vehicleID)
        let all = Set(visits.compactMap(\.year)).sorted(by: >)
        return all.map { y in
            let mine = visits.filter { $0.year == y }
            let slices = CostKind.allCases.compactMap { k -> (kind: CostKind, sum: Double)? in
                let sum = mine.filter { $0.knownKind == k }.reduce(0) { $0 + ($1.cost ?? 0) }
                return sum > 0 ? (k, sum) : nil
            }
            return Year(year: y, slices: slices)
        }
    }
}

public enum Money {
    /// "14 300": whole numbers in groups of three, with a narrow space.
    public static func grouped(_ n: Int) -> String {
        let digits = String(abs(n))
        var out = ""
        for (i, ch) in digits.enumerated() {
            if i > 0, (digits.count - i) % 3 == 0 { out.append("\u{00A0}") }
            out.append(ch)
        }
        return (n < 0 ? "−" : "") + out
    }
    /// "14 300 kr"; öre only when there are some: "1 249,50 kr".
    public static func text(_ kronor: Double) -> String {
        let ore = Int((abs(kronor) * 100).rounded())
        let whole = ore / 100, part = ore % 100
        let sign = kronor < 0 && ore > 0 ? "−" : ""
        return sign + grouped(whole) + (part == 0 ? "" : "," + String(format: "%02d", part)) + " kr"
    }
    /// A typed amount: "1 249,50", "1249.5", "1249". nil when it is not an amount (or below zero, or absurd).
    public static func parse(_ text: String) -> Double? {
        var clean = text.replacingOccurrences(of: "kr", with: "").filter { !$0.isWhitespace && $0 != "\u{00A0}" }.replacingOccurrences(of: ",", with: ".")
        // "1.250" or "1,250": kronor have two decimals at most, so three digits after the mark are thousands.
        let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count == 2, parts[1].count == 3, !parts[0].isEmpty, parts[0] != "0" { clean = parts.joined() }
        guard !clean.isEmpty, let v = Double(clean), v.isFinite, v >= 0, v < 100_000_000 else { return nil }
        return (v * 100).rounded() / 100
    }
    /// A typed whole number of km: "142 000". nil when it is not one.
    public static func parseKm(_ text: String) -> Int? {
        let clean = text.replacingOccurrences(of: "km", with: "").filter { !$0.isWhitespace && $0 != "\u{00A0}" }
        guard !clean.isEmpty, clean.allSatisfy(\.isNumber), let v = Int(clean), v >= 0, v < 10_000_000 else { return nil }
        return v
    }
}

// MARK: - Tyres

public enum Tyres {
    /// The law in Sweden: winter tyres 3 mm, others 1.6 mm. Below `adviceMm` it is time to think of a new set.
    public static func legalMm(_ season: TyreSeason) -> Double { season == .winter ? 3.0 : 1.6 }
    public static func adviceMm(_ season: TyreSeason) -> Double { season == .winter ? 4.0 : 3.0 }
    /// From this age a set should be looked at every year; from the second it is old.
    public static let checkYears = 6
    public static let oldYears = 10

    /// Whole years since the set was bought; nil = no day typed.
    public static func age(_ set: TyreSet, today: String = Day.today, calendar: Calendar = .current) -> Int? {
        guard let bought = set.boughtDay, let a = Day.date(bought, calendar: calendar), let b = Day.date(today, calendar: calendar) else { return nil }
        return max(0, calendar.dateComponents([.year], from: a, to: b).year ?? 0)
    }

    public struct Verdict: Equatable, Sendable {
        public var level: Due.Level
        /// One plain line; empty when there is nothing to say.
        public var text: String
    }
    /// What the tread and the age say. Late = below the law; soon = worth a look.
    public static func verdict(_ set: TyreSet, today: String = Day.today, calendar: Calendar = .current) -> Verdict {
        let season = set.knownSeason
        if let mm = set.treadMm, mm < legalMm(season) {
            return Verdict(level: .late, text: "Tread below the legal \(mmText(legalMm(season))) mm")
        }
        let years = age(set, today: today, calendar: calendar)
        if let years, years >= oldYears { return Verdict(level: .soon, text: "\(years) years old: time for a new set") }
        if let mm = set.treadMm, mm < adviceMm(season) { return Verdict(level: .soon, text: "Tread is getting low") }
        if let years, years >= checkYears { return Verdict(level: .soon, text: "\(years) years old: have them looked at") }
        return Verdict(level: .none, text: "")
    }
    /// "3" / "1.6" / "6.5".
    public static func mmText(_ mm: Double) -> String { mm == mm.rounded() ? String(Int(mm)) : String(format: "%.1f", mm) }
}

// MARK: - Notices and calendar entries

public enum Reminders {
    public struct Notice: Equatable, Identifiable, Sendable {
        public var id: String
        /// The day it shows ("2027-05-01").
        public var day: String
        public var title: String
        public var body: String
    }
    /// Days before the due date a notice shows.
    public static let daysBefore = [30, 7]
    /// An iPhone keeps at most 64 waiting notices for one app: the nearest ones are set.
    public static let most = 60

    /// The notices still ahead (today counts), the nearest first, at most `most`.
    public static func notices(_ data: GarageData, today: String = Day.today, calendar: Calendar = .current) -> [Notice] {
        var out: [Notice] = []
        for v in data.liveVehicles {
            for item in data.items(of: v.id) {
                guard let due = item.dueDay else { continue }
                for before in daysBefore {
                    guard let day = Day.adding(due, days: -before, calendar: calendar), day >= today else { continue }
                    let ends = item.knownKind.endsItsMonth ? "by" : "on"
                    out.append(Notice(id: "\(item.id)-\(before)", day: day, title: "\(v.name): \(item.title)",
                                      body: before == 7 ? "Due in a week, \(ends) \(Due.shortDay(due, today: today, calendar: calendar))." : "Due in \(before) days, \(ends) \(Due.shortDay(due, today: today, calendar: calendar))."))
                }
            }
        }
        return Array(out.sorted { ($0.day, $0.id) < ($1.day, $1.id) }.prefix(most))
    }

    public struct Entry: Equatable, Identifiable, Sendable {
        /// The item's id.
        public var id: String
        public var day: String
        public var title: String
    }
    /// One calendar entry for every item that has a date: "Volvo: Inspection due".
    public static func entries(_ data: GarageData) -> [Entry] {
        data.liveVehicles.flatMap { v in
            data.items(of: v.id).compactMap { item in item.dueDay.map { Entry(id: item.id, day: $0, title: "\(v.name): \(item.title) due") } }
        }
    }
}
