import Foundation

// Invented vehicles, dates and costs for pictures and screen tests (`-demo`). Nothing here is real.
public extension GarageData {
    static func sample(now: Date = Date(), calendar: Calendar = .current) -> GarageData {
        let today = Day.text(now, calendar: calendar)
        func day(_ offset: Int) -> String { Day.adding(today, days: offset, calendar: calendar) ?? today }
        let t = now.toMillisecond.addingTimeInterval(-86_400 * 400)
        let car = Vehicle(id: "vehicle-car", name: "Estate", kind: .car, colour: 0, plate: "ABC 123", order: 0, facts: [
            Fact(id: "fact-1", label: "Tyre size", value: "235/55 R18"), Fact(id: "fact-2", label: "Tyre pressure front", value: "2.5 bar"),
            Fact(id: "fact-3", label: "Tyre pressure rear", value: "2.7 bar"), Fact(id: "fact-4", label: "Engine oil", value: "0W-20, 5.6 litres"),
            Fact(id: "fact-5", label: "Wiper blades", value: "650 mm and 500 mm"),
        ], now: t)
        let van = Vehicle(id: "vehicle-van", name: "Camper", kind: .motorhome, colour: Paint.silver, plate: "XYZ 789", order: 1, now: t)
        func item(_ v: Vehicle, _ k: ItemKind, _ due: Int?, km: Int? = nil, everyKm: Int? = nil) -> Item {
            Item(id: "item-\(v.id)-\(k.rawValue)", vehicleID: v.id, kind: k, dueDay: due.map(day), dueKm: km, everyKm: everyKm, now: t)
        }
        let items = [
            item(car, .summerTyres, 21), item(car, .inspection, 96), item(car, .service, 210, km: 150_000, everyKm: 30_000),
            item(car, .insurance, 250), item(car, .tax, 130), item(car, .winterTyres, 300),
            item(van, .damp, -8), item(van, .gas, 160), item(van, .insurance, 270), item(van, .service, 320),
            item(van, .inspection, 340), item(van, .tax, 45), item(van, .winterTyres, nil), item(van, .summerTyres, nil),
        ]
        func visit(_ n: Int, _ v: Vehicle, _ offset: Int, _ k: CostKind, _ what: String, _ cost: Double, km: Int? = nil, shop: String = "", papers: [Paper] = []) -> Visit {
            Visit(id: "visit-\(n)", vehicleID: v.id, day: day(offset), kind: k, what: what, cost: cost, km: km, workshop: shop, papers: papers, now: t.addingTimeInterval(Double(n)))
        }
        let visits = [
            visit(1, car, -20, .tyres, "Winter tyres on", 450, shop: "Tyre Corner"),
            visit(2, car, -60, .service, "Yearly service", 6_800, km: 145_800, shop: "North Garage", papers: [Paper(file: "sample-invoice.pdf", title: "Invoice 2051.pdf")]),
            visit(3, car, -110, .insurance, "", 5_900),
            visit(4, car, -200, .repair, "Front brake pads", 3_250, km: 139_400, shop: "North Garage"),
            visit(5, car, -330, .inspection, "", 520, km: 131_000),
            visit(6, car, -420, .service, "Yearly service", 6_100, km: 122_300, shop: "North Garage"),
            visit(7, van, -40, .tax, "", 4_300),
            visit(8, van, -95, .insurance, "", 8_200),
            visit(9, van, -150, .repair, "New leisure battery", 2_900, shop: "Camper Centre"),
            visit(10, van, -372, .damp, "", 1_295, shop: "Camper Centre"),
            visit(11, van, -372, .service, "Base vehicle service", 7_400, km: 61_200, shop: "Camper Centre"),
            visit(12, van, -560, .gas, "", 299),
        ]
        let sets = [
            TyreSet(id: "tyres-car-winter", vehicleID: car.id, season: .winter, name: "Nordic Grip", studded: true, boughtDay: day(-365 * 3 - 40), treadMm: 6.5, treadDay: day(-200), isOn: true, now: t),
            TyreSet(id: "tyres-car-summer", vehicleID: car.id, season: .summer, name: "Road Master", boughtDay: day(-365 * 6 - 100), treadMm: 3.5, treadDay: day(-20), place: .hotel, placeName: "Tyre Corner", hotelCost: 900, now: t),
            TyreSet(id: "tyres-van-all", vehicleID: van.id, season: .allYear, name: "Camper Trail", boughtDay: day(-365 * 4), treadMm: 7, treadDay: day(-372), isOn: true, now: t),
        ]
        let shops = [
            Workshop(id: "workshop-north", name: "North Garage", phone: "010-555 01 42", now: t),
            Workshop(id: "workshop-camper", name: "Camper Centre", phone: "010-555 01 77", note: "Ask for the damp check in spring", now: t),
        ]
        let mentions = [
            Mention(id: "mention-1", vehicleID: car.id, text: "Noise from the front left at low speed", now: t),
            Mention(id: "mention-2", vehicleID: car.id, text: "Rear wiper smears", now: t.addingTimeInterval(60)),
        ]
        return GarageData(vehicles: [car, van], items: items, visits: visits, tyreSets: sets, workshops: shops, mentions: mentions)
    }
}
