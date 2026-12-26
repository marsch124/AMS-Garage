import XCTest
@testable import GarageCore

// One small test per rule. All values invented.
final class RulesTests: XCTestCase {
    private let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Stockholm")!; return c }()
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)

    func testAnInspectionIsDueByTheEndOfTheMonthFourteenMonthsLater() {
        XCTAssertEqual(Due.next(kind: .inspection, months: 14, doneDay: "2027-03-10", previousDue: "2027-05-31", calendar: cal), "2028-05-31")
        XCTAssertEqual(Due.next(kind: .inspection, months: 14, doneDay: "2026-12-31", previousDue: nil, calendar: cal), "2028-02-29")
    }

    func testAServiceIsDueSoManyMonthsAfterTheDayItWasDone() {
        XCTAssertEqual(Due.next(kind: .service, months: 12, doneDay: "2027-08-20", previousDue: "2027-06-01", calendar: cal), "2028-08-20")
        XCTAssertEqual(Due.next(kind: .gas, months: 24, doneDay: "2027-01-31", previousDue: nil, calendar: cal), "2029-01-31")
        XCTAssertEqual(Due.next(kind: .damp, months: 1, doneDay: "2027-01-31", previousDue: nil, calendar: cal), "2027-02-28")
    }

    func testATyreChangeAndARenewalKeepTheirDay() {
        // Done a few weeks early, a few weeks late, and a whole year late: always the same day, the next time round.
        XCTAssertEqual(Due.next(kind: .winterTyres, months: 12, doneDay: "2027-10-20", previousDue: "2027-11-15", calendar: cal), "2028-11-15")
        XCTAssertEqual(Due.next(kind: .winterTyres, months: 12, doneDay: "2027-12-03", previousDue: "2027-11-15", calendar: cal), "2028-11-15")
        XCTAssertEqual(Due.next(kind: .insurance, months: 12, doneDay: "2029-02-01", previousDue: "2027-10-01", calendar: cal), "2029-10-01")
        XCTAssertEqual(Due.next(kind: .tax, months: 12, doneDay: "2027-03-02", previousDue: nil, calendar: cal), "2028-03-02")
    }

    func testHowADueDateReads() {
        func text(_ due: String?, kind: ItemKind = .service, dueKm: Int? = nil, km: Int? = nil) -> (Due.Level, String) {
            let s = Due.state(Item(vehicleID: "v", kind: kind, dueDay: due, dueKm: dueKm, now: t0), latestKm: km, today: "2027-04-10", calendar: cal)
            return (s.level, s.text)
        }
        XCTAssertEqual(text("2027-04-02").1, "8 days late"); XCTAssertEqual(text("2027-04-02").0, .late)
        XCTAssertEqual(text("2027-04-09").1, "1 day late")
        XCTAssertEqual(text("2027-04-10").1, "today"); XCTAssertEqual(text("2027-04-10").0, .soon)
        XCTAssertEqual(text("2027-04-20").1, "in 10 days")
        XCTAssertEqual(text("2027-05-01").1, "in 3 weeks"); XCTAssertEqual(text("2027-05-10").0, .soon)
        XCTAssertEqual(text("2027-05-11").0, .later)
        XCTAssertEqual(text("2027-08-31", kind: .inspection).1, "by 31 Aug")
        XCTAssertEqual(text("2028-02-01").1, "1 Feb 2028")
        XCTAssertEqual(text(nil).1, "No date yet"); XCTAssertEqual(text(nil).0, .none)
        XCTAssertEqual(text("2027-08-20", dueKm: 150_000, km: 145_800).1, "20 Aug · about 4\u{00A0}200 km left")
        XCTAssertEqual(text("2027-08-20", dueKm: 150_000, km: 149_000).0, .soon)
        XCTAssertEqual(text("2027-08-20", dueKm: 150_000, km: 150_300).0, .late)
        XCTAssertEqual(text("2027-08-20", dueKm: 150_000).1, "20 Aug · at 150\u{00A0}000 km")
    }

    func testTheMostUrgentComesFirstAndNoDateLast() {
        let d = GarageData.sample(now: Day.date("2027-04-10", calendar: cal)!, calendar: cal)
        let van = Due.rows(d, vehicleID: "vehicle-van", today: "2027-04-10", calendar: cal)
        XCTAssertEqual(van.first?.item.knownKind, .damp); XCTAssertEqual(van.first?.state.level, .late)
        XCTAssertEqual(van.suffix(2).map(\.item.knownKind), [.winterTyres, .summerTyres])
        XCTAssertEqual(Due.rows(d, vehicleID: "vehicle-car", today: "2027-04-10", calendar: cal).first?.item.knownKind, .summerTyres)
    }

    func testANewVehicleStartsWithItsUsualItemsAndTheNextFreeColour() {
        var d = GarageData()
        let car = Garage.newVehicle(name: "Estate", kind: .car, in: d, now: t0)
        XCTAssertEqual(car.items.map(\.knownKind), [.service, .inspection, .winterTyres, .summerTyres, .insurance, .tax])
        XCTAssertTrue(car.items.allSatisfy { $0.dueDay == nil })
        XCTAssertEqual(car.items.first { $0.knownKind == .inspection }?.everyMonths, 14)
        d.vehicles.append(car.vehicle)
        let van = Garage.newVehicle(name: "Camper", kind: .motorhome, in: d, now: t0)
        XCTAssertEqual(van.items.suffix(2).map(\.knownKind), [.gas, .damp])
        XCTAssertEqual(van.items.last { $0.knownKind == .gas }?.everyMonths, 24)
        XCTAssertEqual([car.vehicle.colour, van.vehicle.colour], [0, 1])
        XCTAssertEqual(van.vehicle.order, 1)
    }

    func testDoneSetsTheNextDateAndKm() {
        let item = Item(vehicleID: "v", kind: .service, dueDay: "2027-06-01", everyMonths: 12, dueKm: 150_000, everyKm: 30_000, now: t0)
        let a = Garage.done(item, on: "2027-05-20", km: 148_900, now: t0, calendar: cal)
        XCTAssertEqual(a.dueDay, "2028-05-20"); XCTAssertEqual(a.dueKm, 178_900)
        let b = Garage.done(item, on: "2027-05-20", km: nil, nextDay: "2028-04-01", now: t0, calendar: cal)
        XCTAssertEqual(b.dueDay, "2028-04-01"); XCTAssertNil(b.dueKm, "no reading typed: the old km mark means nothing now")
    }

    func testATyreChangePutsThatSeasonOn() {
        let d = GarageData.sample(now: Day.date("2027-04-10", calendar: cal)!, calendar: cal)
        let out = Garage.tyresChanged(d.tyreSets, vehicleID: "vehicle-car", to: .summer, now: t0)
        XCTAssertEqual(out.filter { $0.vehicleID == "vehicle-car" && $0.isOn }.map(\.knownSeason), [.summer])
        XCTAssertEqual(out.first { $0.id == "tyres-van-all" }, d.tyreSets.first { $0.id == "tyres-van-all" }, "another vehicle's sets are left alone")
        // A vehicle with no winter set: nothing changes.
        XCTAssertEqual(Garage.tyresChanged(d.tyreSets, vehicleID: "vehicle-van", to: .winter, now: t0), d.tyreSets)
    }

    func testRemovingAVehicleRemovesWhatBelongsToIt() {
        let d = GarageData.sample(now: Day.date("2027-04-10", calendar: cal)!, calendar: cal)
        let out = Garage.removingVehicle("vehicle-car", from: d, now: t0)
        XCTAssertEqual(out.liveVehicles.map(\.id), ["vehicle-van"])
        XCTAssertTrue(out.items(of: "vehicle-car").isEmpty); XCTAssertTrue(out.visits(of: "vehicle-car").isEmpty); XCTAssertTrue(out.tyreSets(of: "vehicle-car").isEmpty)
        XCTAssertEqual(out.visits(of: nil).count, d.visits(of: "vehicle-van").count)
        XCTAssertEqual(out.counts, d.counts, "tombstones, nothing dropped")
    }

    func testCostPerYear() {
        let d = GarageData(vehicles: [Vehicle(id: "a", name: "A", now: t0), Vehicle(id: "b", name: "B", now: t0)], visits: [
            Visit(vehicleID: "a", day: "2027-02-01", kind: .service, cost: 6000, now: t0),
            Visit(vehicleID: "a", day: "2027-09-01", kind: .tyres, cost: 450.5, now: t0),
            Visit(vehicleID: "a", day: "2027-10-01", kind: .service, cost: nil, now: t0),
            Visit(vehicleID: "b", day: "2027-03-01", kind: .insurance, cost: 8000, now: t0),
            Visit(vehicleID: "a", day: "2026-12-31", kind: .repair, cost: 1000, now: t0),
            Visit(vehicleID: "gone", day: "2027-03-01", kind: .repair, cost: 777, now: t0),
        ])
        XCTAssertEqual(Costs.total(d, vehicleID: "a", year: 2027), 6450.5)
        XCTAssertEqual(Costs.total(d, vehicleID: nil, year: 2027), 14450.5, "a visit of a vehicle that is gone does not count")
        let years = Costs.years(d, vehicleID: "a")
        XCTAssertEqual(years.map(\.year), [2027, 2026])
        XCTAssertEqual(years[0].slices.map(\.kind), [.service, .tyres])
        XCTAssertEqual(years[0].total, 6450.5)
    }

    func testMoneyAndKm() {
        XCTAssertEqual(Money.text(14300), "14\u{00A0}300 kr")
        XCTAssertEqual(Money.text(1249.5), "1\u{00A0}249,50 kr")
        XCTAssertEqual(Money.text(0), "0 kr")
        XCTAssertEqual(Money.parse("1 249,50"), 1249.5); XCTAssertEqual(Money.parse("450 kr"), 450)
        XCTAssertNil(Money.parse("")); XCTAssertNil(Money.parse("abc")); XCTAssertNil(Money.parse("-5"))
        XCTAssertEqual(Money.parseKm("142 000"), 142_000); XCTAssertNil(Money.parseKm("14,5")); XCTAssertNil(Money.parseKm(""))
    }

    func testWhatTreadAndAgeSay() {
        func set(_ season: TyreSeason, mm: Double?, bought: String?) -> TyreSet { TyreSet(vehicleID: "v", season: season, boughtDay: bought, treadMm: mm, now: t0) }
        let today = "2027-04-10"
        XCTAssertEqual(Tyres.verdict(set(.winter, mm: 2.9, bought: nil), today: today, calendar: cal).level, .late)
        XCTAssertEqual(Tyres.verdict(set(.winter, mm: 3.5, bought: nil), today: today, calendar: cal).text, "Tread is getting low")
        XCTAssertEqual(Tyres.verdict(set(.summer, mm: 3.5, bought: nil), today: today, calendar: cal).level, .none)
        XCTAssertEqual(Tyres.verdict(set(.summer, mm: 1.5, bought: nil), today: today, calendar: cal).text, "Tread below the legal 1.6 mm")
        XCTAssertEqual(Tyres.verdict(set(.summer, mm: 6, bought: "2021-04-10"), today: today, calendar: cal).text, "6 years old: have them looked at")
        XCTAssertEqual(Tyres.verdict(set(.summer, mm: 6, bought: "2021-04-11"), today: today, calendar: cal).level, .none)
        XCTAssertEqual(Tyres.verdict(set(.allYear, mm: nil, bought: "2016-01-01"), today: today, calendar: cal).text, "11 years old: time for a new set")
    }

    func testNoticesThirtyAndSevenDaysBefore() {
        var d = GarageData(vehicles: [Vehicle(id: "a", name: "Estate", now: t0)])
        d.items = [Item(id: "i1", vehicleID: "a", kind: .inspection, dueDay: "2027-05-31", now: t0),
                   Item(id: "i2", vehicleID: "a", kind: .service, dueDay: "2027-04-12", now: t0),
                   Item(id: "i3", vehicleID: "a", kind: .tax, dueDay: nil, now: t0),
                   Item(id: "i4", vehicleID: "gone", kind: .tax, dueDay: "2027-06-01", now: t0)]
        let n = Reminders.notices(d, today: "2027-04-10", calendar: cal)
        XCTAssertEqual(n.map(\.id), ["i1-30", "i1-7"], "what is already nearer than 7 days gets no notice; no date, none; a vehicle that is gone, none")
        XCTAssertEqual(n[0].day, "2027-05-01"); XCTAssertEqual(n[0].title, "Estate: Inspection"); XCTAssertEqual(n[0].body, "Due in 30 days, by 31 May.")
        XCTAssertEqual(n[1].day, "2027-05-24")
        XCTAssertEqual(Reminders.entries(d).map(\.title), ["Estate: Inspection due", "Estate: Service due"])
    }

    func testAThousandsMarkIsNotADecimalMark() {
        XCTAssertEqual(Money.parse("1.250"), 1250)
        XCTAssertEqual(Money.parse("1,250"), 1250)
        XCTAssertEqual(Money.parse("1249,50"), 1249.5)
        XCTAssertEqual(Money.parse("0,125"), 0.13)
    }

    func testOnlyTheNewestSetOfTheSeasonGoesOn() {
        let old = TyreSet(id: "old", vehicleID: "v", season: .winter, boughtDay: "2019-10-01")
        let new = TyreSet(id: "new", vehicleID: "v", season: .winter, boughtDay: "2025-10-01")
        var summer = TyreSet(id: "summer", vehicleID: "v", season: .summer); summer.isOn = true
        let out = Garage.tyresChanged([old, new, summer], vehicleID: "v", to: .winter)
        XCTAssertEqual(out.filter(\.isOn).map(\.id), ["new"])
    }
}
