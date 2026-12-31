import XCTest
@testable import GarageCore

final class InvoiceTests: XCTestCase {
    func testASwedishInvoiceGivesDayAmountAndWorkshop() {
        let lines = ["North Garage AB", "Faktura 2051", "Fakturadatum 2027-03-14", "Förfallodatum 2027-04-13",
                     "Arbete 2 400,00", "Delar 360,00", "Summa exkl. moms 2 760,00", "Moms 25 % 690,00", "Att betala 3 450,00 kr"]
        let found = Invoice.read(lines, known: ["North Garage"], today: "2027-03-20")
        XCTAssertEqual(found, Invoice.Found(day: "2027-03-14", cost: 3450, workshop: "North Garage"))
    }

    func testTheAmountOnTheNextLineAndADayInWords() {
        let lines = ["Camper Centre", "Invoice", "14 March 2027", "Total", "1.249,50", "Thank you"]
        let found = Invoice.read(lines, today: "2027-06-01")
        XCTAssertEqual(found, Invoice.Found(day: "2027-03-14", cost: 1249.5, workshop: "Camper Centre"))
    }

    func testALineWithTwoDaysAndAPayLineWithOtherNumbers() {
        let lines = ["Göteborgs Bil AB", "Fakturadatum 2026-12-20  Förfallodatum 2027-01-19", "Totalt 3\u{202F}450,00 varav moms 690,00",
                     "Att betala 3\u{202F}450,00  Bankgiro 123-4567  14:32"]
        let found = Invoice.read(lines, today: "2026-12-26")
        XCTAssertEqual(found, Invoice.Found(day: "2026-12-20", cost: 3450, workshop: "Göteborgs Bil AB"))
    }

    func testACopyToReadCarriesOnlyWhatIsThereAndAnUnusedFileStaysFormatOne() throws {
        var d = GarageData.sample(now: Date(timeIntervalSince1970: 1_800_000_000))
        d = Garage.removingVehicle("vehicle-van", from: d)
        let copy = d.forReading
        XCTAssertEqual(copy.vehicles.count, 1)
        XCTAssertTrue(copy.visits.allSatisfy { $0.vehicleID == "vehicle-car" && $0.papers.isEmpty })
        XCTAssertEqual(GarageData(vehicles: [Vehicle(name: "Estate")]).neededFormat, 1)
        XCTAssertEqual(d.neededFormat, 2)
        let bytes = try JSONEncoder.app.encode(GarageData(vehicles: [Vehicle(name: "Estate")]))
        XCTAssertEqual(try JSONDecoder.app.decode(GarageData.self, from: bytes).format, 1)
    }

    func testOddLinesStillReadRight() {
        let lines = ["Fakturanummer 12345", "North Garage", "Leveransdatum 2026-12-18 Fakturadatum 2026-12-20", "Att betala 3 450 kr varav moms 690,00"]
        XCTAssertEqual(Invoice.read(lines, today: "2026-12-26"), Invoice.Found(day: "2026-12-20", cost: 3450, workshop: "North Garage"))
        XCTAssertEqual(Invoice.read(["Att betala 249:50  14:32"], today: "2026-12-26").cost, 249.5)
    }

    func testAnOwnIconAndColourSurviveTheFileAndTheUsualOneIsNotStored() throws {
        var f = Fact(label: "Tyre size", value: "x"); XCTAssertEqual(f.look, Look("tire", Paint.brown)); XCTAssertEqual(Fact(label: "Engine oil").look.symbol, "oilcan.fill"); XCTAssertEqual(Look.fact("Toilet").symbol, "tag.fill")
        // Another device chose meanwhile and this form did not touch the look: the other choice stays.
        XCTAssertEqual(OwnLook().keeping(OwnLook(icon: "star"), unlessChangedFrom: OwnLook()), OwnLook(icon: "star"))
        XCTAssertEqual(OwnLook(hue: 3).keeping(OwnLook(icon: "star"), unlessChangedFrom: OwnLook()), OwnLook(icon: "star", hue: 3))
        f.setLook(f.usualLook); XCTAssertFalse(f.hasOwnLook)
        // Only the icon chosen: the colour stays the usual one, whatever that becomes.
        XCTAssertEqual(OwnLook(Look("star", Paint.lightBlue), over: Look("tire", Paint.lightBlue)), OwnLook(icon: "star"))
        // A vehicle colour 0.2 does not know keeps 0.2 from writing; the first six do not.
        XCTAssertEqual(GarageData(vehicles: [Vehicle(name: "A", colour: 5)]).neededFormat, 1); XCTAssertEqual(GarageData(vehicles: [Vehicle(name: "A", colour: 9)]).neededFormat, 3)
        var i = Item(vehicleID: "v", kind: .service); i.setLook(Look("bolt.car.fill", Paint.sageGreen))
        var d = GarageData(vehicles: [Vehicle(id: "v", name: "Estate", colour: 9)], items: [i])
        XCTAssertEqual(d.neededFormat, 3)
        let back = try JSONDecoder.app.decode(GarageData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.items[0].look, Look("bolt.car.fill", Paint.sageGreen)); XCTAssertEqual(back.vehicles[0].look.hue, 9); XCTAssertEqual(back.format, 3)
        d.items[0].setLook(OwnLook()); XCTAssertEqual(d.neededFormat, 3); d.vehicles[0].colour = 2; XCTAssertEqual(d.neededFormat, 1)
    }

    /// 0.4: every paint stands once in the chooser, only a vehicle can be red, and no colour the app picks by itself is red.
    func testThePaintsAreCarColoursAndOnlyAVehicleIsRed() {
        XCTAssertEqual(Paint.shelf.sorted(), Array(Paint.pots.indices)); XCTAssertEqual(Set(Paint.pots.map(\.hex)).count, 40)
        XCTAssertEqual(Paint.shelfForThings.count, 36); XCTAssertTrue(Paint.reds.isDisjoint(with: Paint.shelfForThings))
        XCTAssertEqual([Paint.white, Paint.blue, Paint.amber, Paint.red].map { Paint.pots[$0].name }, ["White", "Blue", "Amber", "Red"])
        for k in CostKind.allCases { XCTAssertFalse(Paint.reds.contains(k.look.hue)) }; XCTAssertFalse(Paint.reds.contains(Look.fact("Insurance").hue))
        for i in 0..<200 { XCTAssertFalse(Paint.reds.contains(Paint.spread("thing \(i)"))) }
        var d = GarageData()
        for i in 0..<20 { let v = Garage.newVehicle(name: "\(i)", kind: .car, in: d).vehicle; XCTAssertTrue((0..<28).contains(v.colour) && v.colour != Paint.amber); d.vehicles.append(v) }
    }

    func testEverydayWordsFindASymbol() {
        let names = ["content", "tent.fill", "tire", "fuelpump.fill", "car.fill", "bolt.car.fill"]
        XCTAssertEqual(SymbolSearch.find("tyre", in: names), ["tire"]); XCTAssertEqual(SymbolSearch.find("petrol", in: names), ["fuelpump.fill"])
        XCTAssertEqual(SymbolSearch.find("camping", in: names), ["tent.fill"]); XCTAssertEqual(SymbolSearch.find("car", in: names), ["car.fill", "bolt.car.fill"])
        XCTAssertEqual(SymbolSearch.find("", in: names), names)
    }

    func testNothingReadableGivesNothing() {
        XCTAssertTrue(Invoice.read(["12", "??"], today: "2027-06-01").isEmpty)
        // A day ahead of today is never taken, and a sum before tax is not what was paid.
        let found = Invoice.read(["Datum 2027-09-01", "Summa exkl. moms 800,00"], today: "2027-06-01")
        XCTAssertNil(found.day)
        XCTAssertEqual(found.cost, 800)
    }

    func testWorkshopsByNameAndARenameTakesItsVisitsAlong() {
        var d = GarageData.sample(now: Date(timeIntervalSince1970: 1_800_000_000))
        let rows = Garage.workshopRows(d)
        XCTAssertEqual(rows.map(\.name), ["Camper Centre", "North Garage", "Tyre Corner"])
        XCTAssertEqual(rows.map(\.visits), [3, 3, 1])
        XCTAssertNil(rows[2].workshop)
        XCTAssertEqual(rows[1].workshop?.dial, "010555 0142".filter { $0.isNumber })
        d = Garage.renamingWorkshop(from: "north garage", to: "North Garage & Sons", in: d)
        XCTAssertEqual(d.visits.filter { $0.workshop == "North Garage & Sons" }.count, 3)
    }

    func testAnOlderFileReadsAndTheNewPartsSurviveTheFile() throws {
        let old = #"{"format":1,"vehicles":[{"id":"v1","name":"Estate"}],"items":[],"visits":[],"tyreSets":[]}"#
        let read = try JSONDecoder.app.decode(GarageData.self, from: Data(old.utf8))
        XCTAssertEqual(read.liveVehicles.first?.facts, [])
        XCTAssertTrue(read.workshops.isEmpty && read.mentions.isEmpty)
        let d = GarageData.sample(now: Date(timeIntervalSince1970: 1_800_000_000))
        let back = try JSONDecoder.app.decode(GarageData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(back.workshops.count, 2); XCTAssertEqual(back.mentions(of: "vehicle-car").count, 2)
        XCTAssertEqual(back.vehicle("vehicle-car")?.liveFacts.count, 5)
        XCTAssertEqual(Garage.removingVehicle("vehicle-car", from: back).mentions(of: "vehicle-car").count, 0)
    }
}
