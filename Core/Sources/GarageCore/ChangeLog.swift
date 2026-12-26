import Foundation

// "What's new": every version, newest first. All words are plain English.

public struct ChangeEntry: Sendable, Equatable, Identifiable {
    public let version: String
    public let date: String
    public let new: [String]
    public let changed: [String]
    public let fixed: [String]
    public var id: String { version }
}

public enum ChangeLog {
    public static let entries: [ChangeEntry] = [
        ChangeEntry(version: "0.1", date: "26 Dec 2026", new: [
            "The first version. AMS Garage keeps the upkeep of your vehicles in one place: what is due next, what was done, and what a year cost.",
            "The first screen has one box per vehicle, with its three most urgent things and its cost this year. Late is red, soon (30 days or less) is amber.",
            "Add a vehicle as a car or a motorhome. It starts with service, inspection, winter tyres on, summer tyres on, insurance and vehicle tax; a motorhome also with a gas check and a damp check.",
            "Each of these has a date and a rhythm you set: every so many months, and for a service also every so many km. You can add your own, and remove what a vehicle does not need.",
            "\"Done\" writes the visit with its cost and sets the next date by itself. The inspection's next date is the last day of the month 14 months later, as the Swedish rule has it. Tyre changes, insurance and tax keep their day each year.",
            "A visit: the day, what it was, the cost, and if you want the km, the workshop and a note.",
            "Papers: keep the invoice or the inspection paper with a visit as a photo, a scan or a PDF. They are kept in iCloud and open on every device.",
            "Km: typed only with a visit. A service with a km rhythm then shows about how many km are left.",
            "Tyres: each set with its season, studs, the day it was bought, its tread, whether it is on the vehicle, and where it is kept otherwise, with the tyre hotel's name and yearly cost.",
            "The app warns when the tread is below the legal 3 mm for winter tyres or 1.6 mm for others, when it is getting low, and when a set is 6 years old or more.",
            "Cost per year: one bar per year, split by kind, for one vehicle or all. Insurance and vehicle tax count; fuel is not in the app.",
            "Reminders: a notice 30 days and 7 days before a date, and, if you switch it on, an entry in your calendar for every due date. Each is switched on per device in Settings.",
            "Your data is kept in iCloud and shows on your iPhone, iPad and Mac. A safety copy is made every day you use the app. The app's folder shows in iCloud Drive and in Files.",
            "Settings has How it works, with Signs in this app, and What's new.",
        ], changed: [], fixed: []),
    ]
    public static var newest: ChangeEntry { entries[0] }
}
