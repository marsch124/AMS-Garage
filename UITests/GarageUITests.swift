import XCTest

// Screen tests, by identifier, on invented data in a temporary folder (never iCloud).
// Run on iPhone:  xcodebuild test -scheme AMSGarage -destination 'platform=iOS Simulator,…'
final class GarageUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + extra
        app.launch()
        return app
    }
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    /// 0.2: a read invoice is filled in only on a tap, a ticked mention leaves the list, the card and the workshops show.
    func testReadInvoiceMentionsCardAndWorkshops() {
        let app = launch(["-open", "vehicle", "-sheet", "visit", "-foundInvoice"])
        XCTAssertTrue(el(app, "visit-found-fill").waitForExistence(timeout: 20))
        XCTAssertFalse((el(app, "visit-cost").value as? String ?? "").contains("450"), "nothing is filled in by itself")
        el(app, "visit-found-fill").tap()
        XCTAssertTrue((el(app, "visit-cost").value as? String ?? "").contains("450"), "Fill in took the cost over")
        XCTAssertFalse(el(app, "visit-found-fill").exists)
        el(app, "visit-mention-mention-1").tap()
        el(app, "visit-save").tap()
        XCTAssertTrue(el(app, "mention-row-mention-2").waitForExistence(timeout: 5))
        XCTAssertFalse(el(app, "mention-row-mention-1").exists, "what was mentioned left the list")
        // The card's tiles are made when they come into view (0.3).
        for _ in 0..<3 where !el(app, "card-line-Tyre size").exists { app.swipeUp() }
        XCTAssertTrue(el(app, "card-line-Tyre size").waitForExistence(timeout: 5))
        app.terminate()

        let shops = launch(["-open", "workshops"])
        XCTAssertTrue(el(shops, "workshop-row-North Garage").waitForExistence(timeout: 20))
        XCTAssertTrue(el(shops, "workshop-call-North Garage").exists)
        XCTAssertTrue(el(shops, "workshop-row-Tyre Corner").exists, "a name that only stands in a visit is listed too")
        XCTAssertFalse(el(shops, "workshop-call-Tyre Corner").exists)
    }

    /// 0.3: all icons with a search by everyday words; what is chosen shows on the form and is saved.
    func testAnIconIsFoundByAnEverydayWordAndSaved() {
        let app = launch(["-open", "vehicle", "-sheet", "item"])
        XCTAssertTrue(el(app, "item-look").waitForExistence(timeout: 20))
        el(app, "item-look").tap()
        XCTAssertTrue(el(app, "look-search").waitForExistence(timeout: 5))
        el(app, "look-colour-9").tap()
        el(app, "look-search").tap(); el(app, "look-search").typeText("petrol")
        XCTAssertTrue(el(app, "look-icon-fuelpump.circle").waitForExistence(timeout: 10))
        el(app, "look-icon-fuelpump.circle").tap()
        XCTAssertEqual(el(app, "look-name").label, "fuelpump.circle")
        el(app, "look-done").tap()
        el(app, "item-save").tap()
        XCTAssertTrue(el(app, "vehicle-screen").waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts["Not saved"].exists)
    }

    /// 0.2: a copy to read shows everything and offers nothing that changes it.
    func testACopyToReadOffersNothingToChange() {
        let app = launch(["-reader", "-open", "vehicle"])
        XCTAssertTrue(el(app, "vehicle-screen").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "due-row-service").exists)
        XCTAssertFalse(el(app, "due-done-service").exists)
        XCTAssertFalse(el(app, "vehicle-add-visit").exists)
        XCTAssertFalse(el(app, "vehicle-edit").exists)
        XCTAssertFalse(el(app, "vehicle-add-mention").exists)
        XCTAssertTrue(el(app, "card-line-Tyre size").exists)
        el(app, "due-row-service").tap()
        XCTAssertFalse(el(app, "item-sheet").waitForExistence(timeout: 2), "a row opens no form")
        app.terminate()
        let home = launch(["-reader"])
        XCTAssertTrue(el(home, "home-reading").waitForExistence(timeout: 20))
        XCTAssertFalse(el(home, "home-add-visit").exists)
        XCTAssertFalse(el(home, "home-add-vehicle").exists)
        XCTAssertTrue(el(home, "home-workshops").exists)
    }

    /// The main path: the first screen's boxes, a vehicle, "Done" on a due item, and the visit it writes.
    func testDoneWritesTheVisitAndSetsTheNextDate() {
        let app = launch()
        XCTAssertTrue(el(app, "home-vehicle-vehicle-car").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "home-vehicle-vehicle-van").exists)
        XCTAssertTrue(el(app, "home-due-vehicle-van-damp").label.contains("8 days late"), el(app, "home-due-vehicle-van-damp").label)
        XCTAssertTrue(el(app, "home-due-vehicle-car-summerTyres").label.contains("in 3 weeks"))
        el(app, "home-vehicle-vehicle-car").tap()

        XCTAssertTrue(el(app, "due-done-summerTyres").waitForExistence(timeout: 5))
        let before = el(app, "vehicle-cost").label
        el(app, "due-done-summerTyres").tap()
        XCTAssertTrue(el(app, "visit-save").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "visit-cancel").exists)
        XCTAssertTrue(el(app, "visit-next").exists, "Done shows the next date before it is saved")
        XCTAssertTrue(el(app, "visit-tread").exists, "a tyre change asks for the tread of the set coming off")
        let cost = el(app, "visit-cost")
        cost.tap(); cost.typeText("450")
        el(app, "visit-save").tap()

        XCTAssertTrue(el(app, "due-row-summerTyres").waitForExistence(timeout: 5))
        XCTAssertFalse(el(app, "due-row-summerTyres").label.contains("in 3 weeks"), "the next date is a year on: \(el(app, "due-row-summerTyres").label)")
        XCTAssertNotEqual(el(app, "vehicle-cost").label, before, "the cost counts in the year")
        XCTAssertTrue(el(app, "vehicle-tyres").label.contains("Summer tyres on now"), el(app, "vehicle-tyres").label)
    }

    func testTyresAndCostPages() {
        let app = launch(["-open", "tyres"])
        XCTAssertTrue(el(app, "tyres-add").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "tyres-set-tyres-car-winter").exists)
        el(app, "tyres-set-tyres-car-summer").tap()
        XCTAssertTrue(el(app, "tyre-save").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "tyre-cancel").exists)
        el(app, "tyre-cancel").tap()

        let costs = launch(["-open", "costs"])
        XCTAssertTrue(el(costs, "costs-chart").waitForExistence(timeout: 20))
        XCTAssertTrue(el(costs, "costs-all").exists)
        XCTAssertTrue(el(costs, "costs-vehicle-vehicle-van").exists)
    }

    func testSettingsHasGuideSignsAndWhatsNew() {
        let app = launch(["-open", "settings"])
        XCTAssertTrue(el(app, "settings-version").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "settings-version").label.contains("AMS Garage 0."))
        XCTAssertTrue(el(app, "settings-notices").exists)
        XCTAssertTrue(el(app, "settings-calendar").exists)
        el(app, "settings-guide").tap()
        XCTAssertTrue(el(app, "guide-screen").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "guide-part-due").exists)
    }

    /// A save that cannot be kept (a newer version of the app has saved the data) says "Not saved" on the very
    /// page with Save, and that page stays open with what was typed.
    func testARefusedSaveSaysSoAndKeepsThePageOpen() {
        let app = launch(["-needsUpdate", "-open", "vehicle", "-sheet", "visit"])
        XCTAssertTrue(el(app, "visit-save").waitForExistence(timeout: 20))
        let cost = el(app, "visit-cost")
        cost.tap(); cost.typeText("99")
        el(app, "visit-save").tap()
        let alert = app.alerts["Not saved"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "the alert shows over the open page")
        alert.buttons["OK"].tap()
        XCTAssertTrue(el(app, "visit-save").waitForExistence(timeout: 3), "the page stays open")
        XCTAssertEqual(el(app, "visit-cost").value as? String, "99")
    }

    /// The real path, with no sample data: the app as it starts on a new phone without iCloud (a simulator has
    /// none). Add a vehicle, add a visit with a cost, stop the app — it must all be there again.
    /// Needs a fresh install (remove the app from the simulator first); skipped when the app already holds data.
    func testRealStartAVehicleAndAVisitSurviveStoppingTheApp() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("runs on a simulator only: on a real device or a Mac it would type into the real data")
        #else
        let app = XCUIApplication()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(el(app, "home-screen").waitForExistence(timeout: 30), "the first screen shows without iCloud")
        guard el(app, "home-empty").waitForExistence(timeout: 20) else { throw XCTSkip("needs a fresh install: the app already holds data") }
        el(app, "home-add-vehicle").tap()
        let name = el(app, "vehicle-name")
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Test Camper")
        el(app, "vehicle-kind-motorhome").tap()
        el(app, "vehicle-save").tap()

        let box = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'home-vehicle-'")).firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        box.tap()
        XCTAssertTrue(el(app, "due-row-damp").waitForExistence(timeout: 5), "a motorhome starts with a damp check")
        XCTAssertTrue(el(app, "due-row-gas").exists)
        XCTAssertTrue(el(app, "due-row-damp").label.contains("No date yet"))
        el(app, "due-done-damp").tap()
        let cost = el(app, "visit-cost")
        XCTAssertTrue(cost.waitForExistence(timeout: 5))
        cost.tap(); cost.typeText("1295")
        el(app, "visit-save").tap()
        XCTAssertTrue(el(app, "vehicle-cost").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "vehicle-cost").label.contains("1\u{00A0}295 kr"), el(app, "vehicle-cost").label)
        XCTAssertFalse(el(app, "due-row-damp").label.contains("No date yet"), "Done gave it its next date")

        app.terminate()
        app.launch()
        let again = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'home-vehicle-'")).firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 30), "the vehicle is still there")
        XCTAssertTrue(again.label.contains("Test Camper"))
        again.tap()
        XCTAssertTrue(el(app, "vehicle-cost").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "vehicle-cost").label.contains("1\u{00A0}295 kr"), "the visit is still there")
        // Tidy up: the vehicle is removed again.
        el(app, "vehicle-edit").tap()
        XCTAssertTrue(el(app, "vehicle-remove").waitForExistence(timeout: 5))
        el(app, "vehicle-remove").tap()
        let remove = app.buttons["Remove"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        XCTAssertTrue(el(app, "home-empty").waitForExistence(timeout: 5), "back to an empty garage")
        #endif
    }

    /// Pictures of the real pages, each taken once the page is there. Only when TEST_RUNNER_PICTURES names a folder.
    func testPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["PICTURES"] else { throw XCTSkip("no folder given") }
        let car = ["-open", "vehicle"], day = ["-look", "light"], night = ["-look", "dark"]
        let pages: [(String, [String], String)] = [
            ("01-home", day, "home-add-visit"), ("02-vehicle-night", night + car, "due-done-service"),
            ("03-visit", day + car + ["-sheet", "visit", "-foundInvoice"], "visit-found-fill"), ("04-card", day + car + ["-sheet", "card"], "card-add"),
            ("05-icons", day + car + ["-sheet", "item", "-look-open", "yes"], "look-icon-car.fill"), ("06-icons-night", night + car + ["-sheet", "item", "-look-open", "yes"], "look-icon-car.fill"),
            ("07-costs", day + ["-open", "costs"], "costs-chart"), ("08-workshops", day + ["-open", "workshops"], "workshops-add"),
            ("09-tyres", night + ["-open", "tyres"], "tyres-add"), ("10-item", day + car + ["-sheet", "item"], "item-look"),
            ("11-vehicle-form", day + ["-sheet", "vehicle"], "vehicle-look"), ("14-vehicle-form-night", night + ["-sheet", "vehicle"], "vehicle-look"), ("15-home-night", night, "home-add-visit"),
            ("16-white-red", day + ["-paints", "28,32"], "home-add-visit"), ("17-black-white-night", night + ["-paints", "30,28"], "home-add-visit"),
            ("18-white-page", day + car + ["-paints", "28"], "due-done-service"), ("19-white-form", day + ["-sheet", "vehicle", "-paints", "28"], "vehicle-look"),
            ("21-white-chosen", day + car + ["-sheet", "visit", "-paints", "28,1"], "visit-save"), ("22-black-chosen", night + car + ["-sheet", "visit", "-paints", "30,28"], "visit-save"),
            ("20-new-white", night + ["-sheet", "vehicle", "-paints", "30"], "vehicle-look"),
            ("12-settings", day + ["-open", "settings"], "settings-guide"),
        ]
        // `PICTURES_PART=0/2` and `1/2`: two simulators share the pages and are done in half the time.
        let part = (ProcessInfo.processInfo.environment["PICTURES_PART"] ?? "0/1").split(separator: "/").compactMap { Int($0) }
        for (n, (name, args, id)) in pages.enumerated() where n % part[1] == part[0] {
            let app = launch(args)
            XCTAssertTrue(el(app, id).waitForExistence(timeout: 30), name)
            Thread.sleep(forTimeInterval: 1)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder + "/" + name + ".png"))
        }
        guard part[0] == 0 else { return }
        let v = launch(day + car)
        XCTAssertTrue(el(v, "vehicle-screen").waitForExistence(timeout: 30))
        v.swipeUp(); Thread.sleep(forTimeInterval: 1)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder + "/13-vehicle-below.png"))
    }
}
