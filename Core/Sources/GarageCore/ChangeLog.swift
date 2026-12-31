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
        ChangeEntry(version: "0.4.1", date: "31 Dec 2026", new: [
            "Garage has its own address, amsgarage://. AMS Walk Through opens it as a step, and a Shortcut can too.",
            "The app opens just as you left it: no page is closed and nothing you typed is lost.",
        ], changed: [], fixed: []),
        ChangeEntry(version: "0.4", date: "31 Dec 2026", new: [
            "Real car colours: white, pearl white, ivory, silver, seven greys, black, blues, greens, reds, yellow, orange, beige and browns. 40 in all, sorted by family.",
            "The name of the colour shows on the form, such as Pearl white or Racing green.",
            "A vehicle can be red: red, bright red, dark red or burgundy. Other things cannot, because red means late.",
        ], changed: [
            "Violet, pink, magenta and lime are gone from the whole app; buttons, icons and headings now wear car paints too.",
            "A vehicle or thing that had one of the old colours now shows the car paint in its place: violet became silver, for example. Open its form to choose another.",
            "White paints by day, and black and very dark ones at night, have a thin line round them, so they stand out from the page.",
        ], fixed: [
            "A new device typed on while iCloud was slow could have written a second garage file; it now waits until iCloud has answered.",
        ]),
        ChangeEntry(version: "0.3", date: "26 Dec 2026", new: [
            "Icon and colour: every vehicle, due thing, visit, workshop, set of tyres and thing to mention has a button \"Icon and colour\" on top of its form. In the vehicle card you tap a line's icon.",
            "Nearly 7 700 icons to choose from: all of Apple's SF Symbols, except the marks Apple keeps for its own products. The ones a garage needs come first.",
            "Search the icons with everyday words, such as tyre, camper, petrol, winter, key or money.",
            "28 colours to choose from; before there were 6, and only for vehicles.",
            "\"Usual\" puts back the usual icon and colour. A vehicle goes back to the colour it had when you opened its form.",
            "A visit written with Done takes over the icon and colour you gave the due thing.",
        ], changed: [
            "The look of the whole app: every part, field, line and button now has a colour of its own, and pages are lightly tinted.",
            "A vehicle's box opens with a band in the vehicle's full colour. Each due thing has a large icon in its own colour, and its date stands in a coloured pill: red is late, amber is soon.",
            "Every line of a form has a large icon in its own colour: day, cost, km, workshop, note and the rest.",
            "The vehicle card shows as coloured tiles beside each other; tyre size, pressure, oil, wipers, bulbs and fuel each find their own icon and colour, also in lines you add yourself.",
            "Cost per year: every kind has a slim bar beside its amount, so you see at once what was the most. The bars name the kinds, so the small list under the chart is gone.",
            "Settings: each part has its own colour instead of grey, with shorter texts.",
            "Workshops and things to mention come in 12 colours. \"Call\" and \"On now\" are green.",
            "Once you choose an icon or colour, or have more than six vehicles, a device still on an older version shows your garage but saves nothing until it is updated.",
        ], fixed: [
            "What's new for 0.2 said that a device on 0.1 saves nothing after the first save with 0.2. That starts only when a workshop, something to mention or a vehicle card exists.",
            "The tyre line on a vehicle's page now says which set its warning is about. Before it could say \"Winter tyres on now\" and below it the age of the summer tyres.",
            "A visit with a long workshop name shows its km in full.",
            "An icon or colour chosen on another device while a form was open here is no longer undone by Save.",
        ]),
        ChangeEntry(version: "0.2", date: "26 Dec 2026", new: [
            "Read the invoice: when you add a paper to a visit with Scan, Photo or File, the app reads it and shows the day, the amount to pay and the workshop it found. \"Fill in\" puts them into the visit, \"Not right\" leaves the visit as it is. The reading happens on your device.",
            "Workshops: a new page from the first screen. Each workshop has its name, phone number and a note, and shows how many visits it had and when the last one was. \"Call\" rings it.",
            "In a visit you now pick the workshop from the list instead of typing it; \"Another workshop …\" lets you type a new one, which then joins the list by itself.",
            "Workshops you already wrote in visits are on the page too; tap one to give it a phone number.",
            "Vehicle card: on each vehicle's page, the things good to have at hand, such as tyre size, tyre pressure front and rear, engine oil, wiper blades, bulbs and fuel; a motorhome also height, length, weight and gas bottles. You can add lines of your own.",
            "To mention at the next visit: a short list on each vehicle's page, for things like a noise or a smearing wiper. The list shows in the vehicle's next visit, where you tick what you mentioned; ticked lines leave the list when you save.",
            "A copy to read: Settings can send a file with everything in your garage to someone else. They open it with Garage on their iPhone and see both vehicles, the dates, visits, tyres, vehicle cards, workshops and cost, but cannot change anything. Papers are not in the copy. Send it again after changes; the newer copy takes the place of the older.",
            "How it works has three new parts (Workshops, Card and things to mention, A copy to read) and six new signs.",
        ], changed: [
            "The first screen: \"Workshops\" stands beside \"Cost per year\"; \"Add a vehicle\" moved one row down.",
            "This version stores more than 0.1. Once a workshop, something to mention or a vehicle card exists, a device still on 0.1 shows your garage but saves nothing until it is updated.",
        ], fixed: []),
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
