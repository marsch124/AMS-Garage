import Foundation

// "How it works" as data, so a test can check it (one short sentence per line, 2–5 lines a part).
// The screens only draw it. The truth is the code: a line describes only what is on a screen in this version.
// 0.1 and 0.2 have words and signs only; pictures of the real screens follow (they are paused for every app until 31 Dec 2026).

public enum Guide {
    public static let appVersion = "0.4.1"

    /// One mark or colour with its meaning in a few plain words.
    public struct Sign: Sendable, Equatable, Identifiable {
        public let id: String
        public let symbol: String
        public let hex: String
        public let name: String
        public let meaning: String
        public init(id: String, symbol: String, hex: String, name: String, meaning: String) {
            self.id = id; self.symbol = symbol; self.hex = hex; self.name = name; self.meaning = meaning
        }
    }

    public struct Part: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        /// An SF Symbol.
        public let symbol: String
        public let hex: String
        public let lines: [String]
    }

    /// The colours of the parts (day). The app's Theme uses the same values.
    public enum Hex {
        /// Due next.
        public static let due = Paint.hex(Paint.copper)
        /// "Soon", and nothing else.
        public static let soon = Paint.hex(Paint.amber)
        public static let cost = Paint.hex(Paint.green)
        public static let tyres = Paint.hex(Paint.brown)
        public static let papers = Paint.hex(Paint.royalBlue)
        public static let reminders = Paint.hex(Paint.gold)
        public static let storage = Paint.hex(Paint.lightBlue)
        public static let workshops = Paint.hex(Paint.lightBlue)
        public static let mentions = Paint.hex(Paint.orange)
        public static let copy = Paint.hex(Paint.steelBlue)
        public static let visits = Paint.hex(Paint.oceanBlue)
        /// Late, and alarms.
        public static let alarm = "D92D20"
    }

    public static let parts: [Part] = [
        Part(id: "home", title: "Garage", symbol: "car.2.fill", hex: Vehicle.colours[0], lines: [
            "Each vehicle has a box with its three most urgent things and what it has cost this year.",
            "Tap a box to open the vehicle.",
            "\"Add a visit\" writes down something that was done, with its cost.",
            "\"Cost per year\" shows every year as a bar, \"Workshops\" the places with their phone numbers.",
        ]),
        Part(id: "look", title: "Icon and colour", symbol: "paintpalette.fill", hex: Paint.hex(Paint.gold), lines: [
            "\"Icon and colour\" on top of a form opens all icons and 40 car paints; only a vehicle can be red.",
            "Search with everyday words, such as tyre, camper or money.",
            "\"Usual\" puts back the usual icon and colour.",
            "In the vehicle card, tap a line's icon to change it.",
        ]),
        Part(id: "due", title: "Due next", symbol: "calendar.badge.clock", hex: Hex.due, lines: [
            "A new vehicle starts with service, inspection, tyres, insurance and tax; none has a date yet.",
            "Tap a row to set its date and how often it comes round.",
            "\"Done\" writes the visit and sets the next date by itself; you can change that date.",
            "An inspection is due by the last day of its month, 14 months after the last one.",
            "A motorhome also has a gas check every 2 years and a damp check every year.",
        ]),
        Part(id: "visit", title: "A visit", symbol: "wrench.and.screwdriver.fill", hex: Hex.visits, lines: [
            "A visit needs only a day and what it was; the cost is what counts in the year.",
            "Km, a workshop picked from your list and a note are there if you want them.",
            "Add the invoice as a photo, a scan or a PDF; tap it later to read it.",
            "The app reads a paper you add and shows its day, amount and workshop; \"Fill in\" takes them over.",
            "Tap a visit in the list to change or remove it.",
        ]),
        Part(id: "workshops", title: "Workshops", symbol: "wrench.adjustable.fill", hex: Hex.workshops, lines: [
            "Each workshop has a name, a phone number and a note.",
            "\"Call\" rings the workshop.",
            "A workshop typed in a visit joins the list by itself.",
            "Tap a workshop to change it.",
        ]),
        Part(id: "card", title: "Card and things to mention", symbol: "list.bullet.rectangle.fill", hex: Paint.hex(Paint.steelBlue), lines: [
            "The vehicle card keeps tyre size, pressures, oil and more at hand; add lines of your own.",
            "\"To mention at the next visit\" is a short list per vehicle.",
            "The list shows in the vehicle's next visit; tick what you mentioned.",
            "A ticked line leaves the list when the visit is saved.",
        ]),
        Part(id: "tyres", title: "Tyres", symbol: "tire", hex: Hex.tyres, lines: [
            "Each set has its season, the day it was bought and its tread in mm.",
            "\"On now\" marks the set on the vehicle; a tyre change marked Done swaps it.",
            "A set that is off says where it is: at home or at a tyre hotel.",
            "The app warns below the legal tread, 3 mm in winter and 1.6 mm otherwise, and from 6 years of age.",
        ]),
        Part(id: "cost", title: "Cost per year", symbol: "chart.bar.fill", hex: Hex.cost, lines: [
            "One bar per year, split into service, repairs, tyres, inspection, insurance, tax and checks.",
            "Choose one vehicle or all of them.",
            "A visit counts in the year of its day; fuel is not in the app.",
        ]),
        Part(id: "reminders", title: "Reminders", symbol: "bell.fill", hex: Hex.reminders, lines: [
            "A notice shows 30 days and 7 days before a date.",
            "The app can also write every due date into your calendar.",
            "Both are switched on in Settings, on the device that should do it.",
        ]),
        Part(id: "reading", title: "A copy to read", symbol: "eye.fill", hex: Hex.copy, lines: [
            "Settings sends a file with your whole garage, without the papers, to someone else.",
            "They open it with Garage on their iPhone and see everything, but cannot change it.",
            "Send it again after changes; the newer copy takes the place of the older.",
        ]),
        Part(id: "data", title: "Your data", symbol: "icloud.fill", hex: Hex.storage, lines: [
            "Everything is kept in iCloud and shows on your iPhone, iPad and Mac.",
            "Every change is saved on the device at once, also without internet.",
            "A safety copy is made each day you use the app; Settings can put one back.",
            "The app's folder shows in iCloud Drive and in Files as AMS Garage.",
        ]),
    ]

    public static let signs: [Sign] = [
        Sign(id: "late", symbol: "exclamationmark.circle.fill", hex: Hex.alarm, name: "Red behind a date", meaning: "Late: the date has passed, or the km mark is reached."),
        Sign(id: "soon", symbol: "clock.fill", hex: Hex.soon, name: "Amber behind a date", meaning: "Soon: 30 days or less to go, or 1 500 km or less."),
        Sign(id: "done", symbol: "checkmark", hex: Vehicle.colours[0], name: "Tick", meaning: "Done: write the visit and set the next date."),
        Sign(id: "vehicle", symbol: "car.fill", hex: Vehicle.colours[0], name: "Other colours", meaning: "They only tell things apart; a red vehicle is just red."),
        Sign(id: "service", symbol: CostKind.service.symbol, hex: CostKind.service.hex, name: "Wrench and screwdriver", meaning: "Service."),
        Sign(id: "repair", symbol: CostKind.repair.symbol, hex: CostKind.repair.hex, name: "Hammer", meaning: "A repair."),
        Sign(id: "tyres", symbol: CostKind.tyres.symbol, hex: CostKind.tyres.hex, name: "Tyre", meaning: "Tyres."),
        Sign(id: "winter", symbol: "snowflake", hex: TyreSeason.winter.look.hex, name: "Snowflake", meaning: "Winter tyres."),
        Sign(id: "summer", symbol: "sun.max.fill", hex: TyreSeason.summer.look.hex, name: "Sun", meaning: "Summer tyres."),
        Sign(id: "inspection", symbol: CostKind.inspection.symbol, hex: CostKind.inspection.hex, name: "Seal with a tick", meaning: "The inspection."),
        Sign(id: "insurance", symbol: CostKind.insurance.symbol, hex: CostKind.insurance.hex, name: "Umbrella", meaning: "Insurance."),
        Sign(id: "tax", symbol: CostKind.tax.symbol, hex: CostKind.tax.hex, name: "Banknote", meaning: "Vehicle tax."),
        Sign(id: "gas", symbol: CostKind.gas.symbol, hex: CostKind.gas.hex, name: "Flame", meaning: "The motorhome's gas check."),
        Sign(id: "damp", symbol: CostKind.damp.symbol, hex: CostKind.damp.hex, name: "Drop", meaning: "The motorhome's damp check."),
        Sign(id: "paper", symbol: "paperclip", hex: Hex.papers, name: "Paper clip", meaning: "An invoice or paper is kept with the visit."),
        Sign(id: "read", symbol: "text.viewfinder", hex: Hex.papers, name: "Text in a frame", meaning: "What the app read from a paper; you decide whether it is filled in."),
        Sign(id: "workshop", symbol: "wrench.adjustable.fill", hex: Hex.workshops, name: "Wrench", meaning: "A workshop."),
        Sign(id: "call", symbol: "phone.fill", hex: Hex.cost, name: "Phone", meaning: "Call the workshop."),
        Sign(id: "mention", symbol: "text.bubble.fill", hex: Hex.mentions, name: "Speech bubble", meaning: "Something to mention at the next visit."),
        Sign(id: "mentioned", symbol: "checkmark.circle.fill", hex: Hex.mentions, name: "Tick in a circle", meaning: "Mentioned at this visit; it leaves the list when you save."),
        Sign(id: "card", symbol: "list.bullet.rectangle.fill", hex: Paint.hex(Paint.steelBlue), name: "List on a card", meaning: "The vehicle card."),
        Sign(id: "eye", symbol: "eye.fill", hex: Hex.copy, name: "Eye", meaning: "A copy to read: it shows a garage but cannot change it."),
        Sign(id: "cost", symbol: "chart.bar.fill", hex: Hex.cost, name: "Bars", meaning: "Cost per year."),
        Sign(id: "bell", symbol: "bell.fill", hex: Hex.reminders, name: "Bell", meaning: "Notices and calendar entries."),
        Sign(id: "cloud", symbol: "icloud.fill", hex: Hex.storage, name: "Cloud", meaning: "A line about iCloud and saving."),
        Sign(id: "chosen", symbol: "circle.inset.filled", hex: Paint.hex(Paint.steelBlue), name: "Dot in a ring", meaning: "The colour chosen now."),
        Sign(id: "alarm", symbol: "exclamationmark.triangle.fill", hex: Hex.alarm, name: "Red triangle", meaning: "Something could not be saved or read."),
    ]
}
