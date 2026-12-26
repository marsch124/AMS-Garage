import XCTest
@testable import GarageCore

// Nothing is lost when two copies of the file meet or when a copy is put back. All values invented.
final class StoreSafetyTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    private let cal = Calendar(identifier: .gregorian)
    private func sample() -> GarageData { GarageData.sample(now: Date(timeIntervalSince1970: 1_798_000_000), calendar: cal) }

    func testTheNewestChangeOfAVisitWinsWhicheverCopyComesFirst() {
        var phone = Visit(id: "v1", vehicleID: "car", day: "2027-03-01", kind: .service, cost: 5000, now: t0)
        let pad = phone
        phone.cost = 5400; phone.meta.modifiedAt = t0.addingTimeInterval(60)
        let a = GarageData.merged(GarageData(visits: [phone]), GarageData(visits: [pad]))
        let b = GarageData.merged(GarageData(visits: [pad]), GarageData(visits: [phone]))
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.visits[0].cost, 5400)
    }

    func testARemovedVisitStaysRemoved() {
        var v = Visit(id: "v1", vehicleID: "car", day: "2027-03-01", kind: .repair, now: t0)
        let old = v
        v.meta.deletedAt = t0.addingTimeInterval(60); v.meta.modifiedAt = t0.addingTimeInterval(60)
        let merged = GarageData.merged(GarageData(visits: [old]), GarageData(visits: [v]))
        XCTAssertTrue(merged.visits[0].isRemoved)
        XCTAssertFalse(merged.holdsNothing, "the tombstone is what carries the removal to the other devices")
    }

    func testAnUnreadableRecordIsKeptAsItIs() throws {
        let text = """
        {"format":1,"vehicles":[],"items":[],"tyreSets":[],"visits":[{"id":"ok","vehicleID":"car","day":"2027-03-01","cost":44},
        {"id":"odd","vehicleID":"car","day":20270301,"cost":"a lot"}]}
        """
        let d = try JSONDecoder.app.decode(GarageData.self, from: Data(text.utf8))
        XCTAssertEqual(d.visits.count, 1)
        XCTAssertEqual(d.unreadableVisits.count, 1)
        let again = try JSONDecoder.app.decode(GarageData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(again.unreadableVisits, d.unreadableVisits, "written back untouched")
    }

    func testAFileFromANewerVersionIsKnown() throws {
        let d = try JSONDecoder.app.decode(GarageData.self, from: Data(#"{"format":99,"visits":[]}"#.utf8))
        XCTAssertTrue(d.isFromNewerVersion)
        XCTAssertFalse(GarageData().isFromNewerVersion)
        XCTAssertTrue(GarageData().holdsNothing)
    }

    func testTheSampleSurvivesTheFile() throws {
        var d = sample()
        let back = try JSONDecoder.app.decode(GarageData.self, from: JSONEncoder.app.encode(d))
        // The sample uses what 0.2 added, so its file says format 2.
        d.format = 2
        XCTAssertEqual(back, d)
        XCTAssertTrue(DataGuard.bytesHold(try JSONEncoder.app.encode(d), d))
    }

    func testPuttingACopyBackHoldsOnEveryDevice() {
        let copy = sample()
        var now = copy
        now.visits[0].cost = 99_999; now.visits[0].meta.modifiedAt = t0.addingTimeInterval(9_000_000)
        now.visits.append(Visit(id: "extra", vehicleID: "vehicle-car", day: "2027-01-01", kind: .other, now: t0.addingTimeInterval(9_000_000)))
        let out = DataGuard.restored(copy: copy, current: now, now: t0.addingTimeInterval(9_500_000))
        XCTAssertEqual(out.removed, 1)
        let merged = GarageData.merged(now, out.data)     // another device still has the unwanted newer state
        XCTAssertNil(merged.visit("extra"))
        XCTAssertEqual(merged.visit(copy.visits[0].id)?.cost, copy.visits[0].cost)
    }
}
