import Foundation
import SwiftUI
import Combine
import UserNotifications
import EventKit
import GarageCore

/// Notices and calendar entries. Each is switched on PER DEVICE (Settings), so two devices never both remind:
/// a notice 30 and 7 days before every due date, and one all-day calendar entry on every due date.
/// The rules (which notices, which entries) are in GarageCore's `Reminders`; this only hands them to the system.
@MainActor
final class Reminding: ObservableObject {
    @Published private(set) var noticesOn: Bool
    @Published private(set) var calendarOn: Bool
    /// Why a switch could not be turned on, in plain words; nil when all is well.
    @Published var problem: String?
    /// The offer on the first screen to switch notices on was answered "Not now".
    @Published private(set) var offerClosed: Bool

    private let defaults: UserDefaults
    private let off: Bool
    private var watching: AnyCancellable?
    private weak var store: Store?
    private let events = EKEventStore()
    /// Marks a calendar entry as written by this app, with the item's id: "amsgarage://item/<id>".
    private static let scheme = "amsgarage"

    init() {
        off = Store.isDemo || Store.isUITesting
        defaults = off ? (UserDefaults(suiteName: "AMSGarage-Test-Reminding") ?? .standard) : .standard
        if off { defaults.removePersistentDomain(forName: "AMSGarage-Test-Reminding") }
        noticesOn = defaults.bool(forKey: "noticesOn")
        calendarOn = defaults.bool(forKey: "calendarOn")
        offerClosed = defaults.bool(forKey: "noticeOfferClosed")
        if off, ProcessInfo.processInfo.arguments.contains("-noticesOn") { noticesOn = true; calendarOn = true }
    }

    /// Follows the store: whenever the data changes, the notices and entries are set again (a moment later).
    func follow(_ store: Store) {
        guard watching == nil else { return }
        self.store = store
        watching = store.$data.removeDuplicates().debounce(for: .seconds(1), scheduler: DispatchQueue.main).sink { [weak self] data in
            // A copy to read sets no notices and writes no calendar entries on the reader's device.
            Task { @MainActor in if let self, self.store?.isReader != true { self.refresh(data) } }
        }
    }

    /// The app came to the front: the calendar is looked at again (an entry removed by hand comes back).
    func cameToFront(_ data: GarageData) { guard store?.isReader != true else { return }; lastWritten = nil; refresh(data) }

    func closeOffer() { offerClosed = true; defaults.set(true, forKey: "noticeOfferClosed") }

    // MARK: Notices

    func setNotices(_ on: Bool) async {
        problem = nil
        guard !off else { noticesOn = on; return }
        if on {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else {
                problem = "Notices are not allowed for AMS Garage on this \(Device.word). Allow them in the \(Device.word)'s Settings under Notifications, then switch this on again."
                return
            }
        }
        noticesOn = on
        defaults.set(on, forKey: "noticesOn")
        if on { closeOffer() }
        if let store { refresh(store.data) }
    }

    // MARK: Calendar

    func setCalendar(_ on: Bool) async {
        problem = nil
        guard !off else { calendarOn = on; return }
        if on {
            let granted = (try? await events.requestFullAccessToEvents()) ?? false
            guard granted else {
                problem = "AMS Garage may not use your calendar on this \(Device.word). Allow it in the \(Device.word)'s Settings under Privacy, Calendars, then switch this on again."
                return
            }
            guard events.defaultCalendarForNewEvents != nil else {
                problem = "There is no calendar on this \(Device.word) to write into."
                return
            }
        }
        calendarOn = on
        defaults.set(on, forKey: "calendarOn")
        lastWritten = nil
        if on { if let store { refresh(store.data) } } else { writeEntries([]) }
    }

    // MARK: Setting them

    /// Sets the waiting notices and the calendar entries to what the data says now.
    func refresh(_ data: GarageData) {
        guard !off, store?.hasReadSharedFile ?? false else { return }
        if noticesOn {
            let center = UNUserNotificationCenter.current()
            let notices = Reminders.notices(data)
            // Allowed once, taken away later in the device's Settings: the switch says so instead of staying on for nothing.
            Task { @MainActor [weak self] in
                let status = await center.notificationSettings().authorizationStatus
                guard let self, self.noticesOn, status == .denied else { return }
                self.noticesOn = false; self.defaults.set(false, forKey: "noticesOn")
                self.problem = "Notices are no longer allowed for AMS Garage on this \(Device.word), so they are switched off here. Allow them in the \(Device.word)'s Settings under Notifications, then switch them on again."
            }
            center.removeAllPendingNotificationRequests()
            for n in notices {
                guard let day = Day.date(n.day) else { continue }
                var at = Calendar.current.dateComponents([.year, .month, .day], from: day)
                at.hour = 9
                guard let when = Calendar.current.date(from: at), when > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = n.title; content.body = n.body; content.sound = .default
                center.add(UNNotificationRequest(identifier: n.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: false))) { [weak self] error in
                    guard error != nil else { return }
                    Task { @MainActor in self?.problem = "A notice could not be set on this \(Device.word)." }
                }
            }
        } else {
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        }
        if calendarOn {
            // The calendar is read only when the due dates differ from the ones last written (or the app was restarted).
            let entries = Reminders.entries(data)
            if entries != lastWritten || EKEventStore.authorizationStatus(for: .event) != .fullAccess {
                lastWritten = writeEntries(entries) ? entries : nil
            }
        }
    }
    private var lastWritten: [Reminders.Entry]?

    /// Makes the calendar hold exactly these entries of ours: new ones are added, moved ones moved, the rest removed.
    /// Only entries this app wrote (marked with its own link) are ever touched.
    @discardableResult private func writeEntries(_ entries: [Reminders.Entry]) -> Bool {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            if calendarOn {
                calendarOn = false; defaults.set(false, forKey: "calendarOn")
                problem = "AMS Garage may no longer use your calendar on this \(Device.word), so the switch is off here. The entries already written stay in the calendar; remove them there, or allow the calendar again under Privacy, Calendars."
            }
            return false
        }
        let cal = Calendar.current
        guard let from = cal.date(byAdding: .year, value: -1, to: Date()), let to = cal.date(byAdding: .year, value: 3, to: Date()) else { return false }
        let ours = events.events(matching: events.predicateForEvents(withStart: from, end: to, calendars: nil))
            .filter { $0.url?.scheme == Reminding.scheme }
        var have: [String: EKEvent] = [:]
        for e in ours {
            let id = e.url?.lastPathComponent ?? ""
            // Two for one item (two devices wrote at the same moment): one stays.
            if have[id] != nil { try? events.remove(e, span: .thisEvent, commit: false) } else { have[id] = e }
        }
        for entry in entries {
            guard let day = Day.date(entry.day), day >= from, day <= to else { continue }
            if let e = have.removeValue(forKey: entry.id) {
                if e.title != entry.title || !cal.isDate(e.startDate, inSameDayAs: day) || !e.isAllDay {
                    e.title = entry.title; e.isAllDay = true; e.startDate = day; e.endDate = day
                    try? events.save(e, span: .thisEvent, commit: false)
                }
            } else if let target = events.defaultCalendarForNewEvents {
                let e = EKEvent(eventStore: events)
                e.calendar = target
                e.title = entry.title; e.isAllDay = true; e.startDate = day; e.endDate = day
                e.url = URL(string: "\(Reminding.scheme)://item/\(entry.id)")
                e.notes = "Written by AMS Garage."
                try? events.save(e, span: .thisEvent, commit: false)
            }
        }
        // What is left belongs to an item that is gone or has no date any more.
        for (_, e) in have { try? events.remove(e, span: .thisEvent, commit: false) }
        do { try events.commit(); return true } catch {
            events.reset()
            problem = "The calendar entries could not be written."
            return false
        }
    }
}
