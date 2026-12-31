import Foundation
import CryptoKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import GarageCore

/// Where the shared file stands. Nothing is ever written to it before it has been read (or is known not to exist).
/// A copy of a garage to read on another person's device: everything but the papers.
struct ReadingCopy: Codable {
    static let mark = "AMS Garage copy to read"
    static let fileExtension = "garagecopy"
    var kind = ReadingCopy.mark
    var sent: Date
    var data: GarageData
}

enum FileState: Equatable {
    /// Read, or known not to exist: the app works normally.
    case ready
    /// iCloud has not said yet whether a file exists. Every start begins here, for a moment.
    case looking
    /// The file exists but cannot be read right now (not downloaded, device offline, locked).
    case waiting
    /// The file was read but is damaged. Its bytes are parked under Safety copies; a person decides what happens.
    case damaged
}

/// Names and small helpers every part of the storage shares (usable from any thread).
enum StoreFiles {
    static let containerID = "iCloud.com.schabbauer.AMSGarage"
    static let fileName = "garage.json"
    /// This device's own folder, outside iCloud.
    static func localRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMSGarage")
    }
    static func sha256(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    /// "2026-11-09T13.07.08": a moment that is safe in a file name.
    static func stamp() -> String {
        Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: ".")
    }
}

/// Where the shared folder is (in iCloud when iCloud Drive is on). Known a moment after the start: asking iCloud
/// for its folder can take seconds, so it is never asked on the screen's thread.
struct Place: Equatable {
    let home: URL
    var dataURL: URL { home.appendingPathComponent(StoreFiles.fileName) }
    var copiesURL: URL { home.appendingPathComponent("Safety copies") }
    /// Photos and PDFs kept with visits.
    var papersURL: URL { home.appendingPathComponent("Papers") }
    var inCloud: Bool { home.path.contains("Mobile Documents") }
}

/// Everything AMS Garage knows, and the only thing allowed to touch disk.
/// ONE file, `garage.json`, in the Documents folder of the app's iCloud container, merged record by record before
/// every write. This device keeps its own full copy outside iCloud (read first, always written), a safety copy is
/// written each day (60 kept, each read back before it counts), and nothing is ever written over a file that
/// could not be read. The six weaknesses this guards against, as proven in AMS Health Mgt:
///  1. a new device with nothing on it must not write an empty file over the real one (`sharedLoaded`, `holdsNothing`);
///  2. a file that exists but is not downloaded yet is waited for, never replaced (`.waiting`);
///  3. a damaged file is parked untouched and a person decides (`.damaged`, `park`);
///  4. a file from a newer version of the app is never written by this older one (`needsUpdate`);
///  5. two devices writing at the same moment: iCloud's conflict copies are merged in (`conflictCopies`);
///  6. a change of Apple account never merges one account's data into another's iCloud (`accountMark`).
///
/// 🚨 Nothing at the start or in everyday use touches iCloud on the screen's thread. (Only two things a person
/// asks for by hand and waits for run on the spot: "Make a copy now" and "Put back".) The start reads only this
/// device's own small copy (a local file), and every look at the shared folder and every write of the shared file
/// runs on `io`, one piece at a time (`Disk`). The results come back to the screen's thread, where the rules decide.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var data = GarageData()
    @Published private(set) var fileState: FileState = .looking
    @Published private(set) var safetyCopies: [URL] = []
    /// Copies iCloud had set aside (two devices wrote at the same moment) that this device merged in.
    @Published private(set) var conflictsMerged = 0
    @Published private(set) var lastSynced: Date?
    /// What iCloud says about the shared file right now.
    @Published private(set) var cloudState = ""
    @Published private(set) var syncing = false
    /// Why the last save did not go through; nil once a save works again.
    @Published private(set) var saveProblem: String?
    /// Changes that are on this device but not yet in the shared file.
    @Published private(set) var waitingToShare = false
    /// Where the shared folder is; nil for the first moment of a start.
    @Published private(set) var place: Place?
    /// Looking has gone on long enough to say so (a start normally knows within a moment).
    @Published private var lookingLong = false

    /// The sample; `-paints 28,32` gives its vehicles those colours, for pictures.
    nonisolated static var demoData: GarageData {
        var d = GarageData.sample()
        for (i, n) in (LaunchArg.value("-paints") ?? "").split(separator: ",").compactMap({ Int($0) }).enumerated() where i < d.vehicles.count { d.vehicles[i].colour = n }
        return d
    }
    /// Launch argument `-demo`: invented sample data in a fresh temporary folder, never iCloud.
    nonisolated static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    /// Launch argument `-uiTesting`: empty data in a fresh temporary folder, never iCloud.
    nonisolated static var isUITesting: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }

    let isTestRun: Bool
    /// This device's own full copy, outside iCloud. Read first at every start and written at every save, so the app
    /// opens at once and works offline even when iCloud has moved the shared file off the device.
    private let localURL: URL
    /// A copy to read, sent from someone else's garage (see "A copy to read" below).
    private let readingURL: URL
    private let defaults: UserDefaults
    /// The shared folder's files. Only ever used on `io`.
    private let disk: Disk
    /// All work on the shared folder, one piece at a time, never on the screen's thread.
    private let io = DispatchQueue(label: "com.schabbauer.AMSGarage.files", qos: .userInitiated)
    /// Papers have their own queue: waiting for one to come from iCloud must never hold up a save.
    private let paperQueue = DispatchQueue(label: "com.schabbauer.AMSGarage.papers", qos: .userInitiated, attributes: .concurrent)
    private var saveWork: Task<Void, Never>?
    private var retryWork: Task<Void, Never>?
    /// True once the shared file has been read or is known not to exist. Until then saves go to this device only.
    private var sharedLoaded = false
    private var startedLooking = Date()
    private let startedAt = Date()
    private var screenShown = false
    /// True when this device was last used with another Apple account: its old local copy was set aside.
    private(set) var accountChanged = false
    /// At this start the copy kept on this device could not be read. It was set aside, never written over; the
    /// first screen says so, because what was typed without iCloud may be missing.
    private(set) var ownCopyUnreadable = false

    var needsUpdate: Bool { data.isFromNewerVersion }
    var inCloud: Bool { place?.inCloud ?? false }
    /// The iCloud line in Settings.
    var cloudLine: String {
        guard let place else { return "Looking …" }
        return place.inCloud ? cloudState : "Off — saved on this \(Device.word) only"
    }

    init() {
        isTestRun = Store.isDemo || Store.isUITesting
        let args = ProcessInfo.processInfo.arguments
        let d: UserDefaults = isTestRun ? (UserDefaults(suiteName: "AMSGarage-Test") ?? .standard) : .standard
        if isTestRun { d.removePersistentDomain(forName: "AMSGarage-Test") }
        defaults = d
        let fm = FileManager.default
        // Tests: a fresh temporary folder, or with `-testHome <name>` the same one again (what a first run wrote
        // is read back by the next run).
        var testHome: URL?
        if isTestRun {
            let name = LaunchArg.value("-testHome") ?? UUID().uuidString
            testHome = fm.temporaryDirectory.appendingPathComponent("AMSGarage-Test-\(name)")
        }
        let localDir = testHome ?? StoreFiles.localRoot()
        try? fm.createDirectory(at: localDir, withIntermediateDirectories: true)
        let local = localDir.appendingPathComponent("garage-local.json")
        localURL = local
        readingURL = localDir.appendingPathComponent("reading-copy.json")
        // 1. What this device itself last knew, also everything typed while iCloud was off or out of reach.
        //    Only for the SAME Apple account: after a change of account the old copy is set aside, never merged.
        //    A small local file: read here, at once, so the first screen already shows the real data.
        var changed = false
        var unreadable = false
        var own: GarageData?
        if !isTestRun {
            let account = Store.accountMark()
            let last = d.string(forKey: "accountMark")
            if let account, let last, account != last {
                if fm.fileExists(atPath: local.path) {
                    try? fm.moveItem(at: local, to: localDir.appendingPathComponent("From another iCloud account " + StoreFiles.stamp() + " " + local.lastPathComponent))
                }
                changed = true
                // Remembered until the first look has set the offline file aside too: if the app is stopped
                // before that, the next start still knows (it would otherwise see "same account" and merge it).
                d.set(true, forKey: Store.accountChangeOpen)
            } else {
                // The own copy of the account before was set aside at the start before this one; only the offline
                // file is still to do. The own copy that is here now belongs to this account: read as always.
                if d.bool(forKey: Store.accountChangeOpen) { changed = true }
                if let raw = try? Data(contentsOf: local) {
                    if let read = try? JSONDecoder.app.decode(GarageData.self, from: raw) { own = read }
                    else if !raw.isEmpty {
                        // Never written over: what was typed without iCloud may live only in this file.
                        try? fm.moveItem(at: local, to: localDir.appendingPathComponent("Could not be read " + StoreFiles.stamp() + " " + local.lastPathComponent))
                        unreadable = true
                    }
                }
            }
            if let account { d.set(account, forKey: "accountMark") }
        }
        disk = Disk(testHome: testHome, localDir: localDir, accountChanged: changed)
        accountChanged = changed
        ownCopyUnreadable = unreadable
        if let own { data = GarageData.merged(data, own) }
        // No first-start seed: a real first start is EMPTY. Only `-demo` fills the (temporary) data with the sample.
        // `-empty` shows the very first start.
        if Store.isDemo { data = args.contains("-empty") ? GarageData() : Store.demoData }
        if isTestRun && args.contains("-needsUpdate") { data.format = GarageData.currentFormat + 1 }
        // A copy to read is shown only on a device that has no garage of its own.
        if !isTestRun, data.liveVehicles.isEmpty, let raw = try? Data(contentsOf: readingURL),
           let copy = try? JSONDecoder.app.decode(ReadingCopy.self, from: raw), copy.kind == ReadingCopy.mark {
            ownBehind = data; data = copy.data; reading = copy.sent
        }
        if isTestRun && args.contains("-reader") { ownBehind = GarageData(); reading = Date() }
        if isTestRun && args.contains("-saveProblem") { saveProblem = "The file could not be written." }
        if !isTestRun {
            StartLog.shared.begin(device: Device.logName)
            StallWatch.shared.start()
        }
        // Another device's save shows up here by itself: the watcher says so, and the store looks again.
        disk.onChange = { [weak self] in Task { @MainActor in self?.requestLoad() } }
        // 2. The shared file — in the background. The screen is already there.
        load()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if let self, self.fileState == .looking {
                self.lookingLong = true
                if !self.firstLookDone, !self.isTestRun { StartLog.shared.note("🚨 iCloud has not answered 3 s after the start.", notable: true) }
            }
        }
    }

    private static let accountChangeOpen = "accountChangeOpen"

    /// A short mark of the Apple account iCloud is signed in to (nil when signed out or iCloud Drive is off).
    /// (Apple: this token is safe to ask for on the screen's thread; it answers at once.)
    private static func accountMark() -> String? {
        guard let token = FileManager.default.ubiquityIdentityToken,
              let bytes = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false) else { return nil }
        return String(StoreFiles.sha256(bytes).prefix(16))
    }

    // MARK: Load

    private var loading = false
    private var loadAgain = false
    private var firstLookDone = false
    /// Things to do once the look now running (or the one after it, when another is already asked for) is in.
    private var afterLook: [() -> Void] = []

    /// Looks at the shared folder in the background and takes in what it finds. Asked again while a look is
    /// running: one more look follows, however often it was asked.
    func load(then: (() -> Void)? = nil) {
        if let then { afterLook.append(then) }
        if loading { loadAgain = true; return }
        loading = true
        let disk = self.disk
        io.async { [weak self] in
            let found = disk.look()
            Task { @MainActor in self?.apply(found) }
        }
    }

    private var loadSoon: Task<Void, Never>?
    /// The watcher saw a change. iCloud reports one change in several steps: they become one look.
    private func requestLoad() {
        guard loadSoon == nil else { return }
        loadSoon = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self else { return }
            self.loadSoon = nil
            self.load()
        }
    }

    private func setData(_ new: GarageData) { if new != data { data = new } }
    private func setState(_ new: FileState) {
        if new != fileState { fileState = new }
        if new != .looking, lookingLong { lookingLong = false }
    }

    /// What a look found. While a copy to read is showing, the look still goes to this device's OWN garage (kept
    /// behind the copy): the moment that has a vehicle, the own garage shows again and the copy is put away.
    private func apply(_ r: Disk.Look) {
        guard reading != nil else { applyOwn(r); return }
        let shown = data
        data = ownBehind
        applyOwn(r)
        ownBehind = data
        if ownBehind.liveVehicles.isEmpty { data = shown } else { endReading() }
    }

    /// What a look found, taken in on the screen's thread. The rules are the same as in 0.1.
    private func applyOwn(_ r: Disk.Look) {
        if place != r.place { place = r.place }
        // A file written while iCloud was off (first look only): merged like any other copy of this device.
        if let offline = r.offline { setData(GarageData.merged(data, offline)) }
        switch r.found {
        case .read(let shared):
            sharedFileRead = true
            // Merge, never a blind replace: anything this device changed that is not saved yet stays.
            startedEmpty = false
            setData(GarageData.merged(data, shared))
            if lastSynced.map({ Date().timeIntervalSince($0) > 30 }) ?? true { lastSynced = Date() }
            let first = !sharedLoaded
            sharedLoaded = true
            setState(.ready)
            if first || waitingToShare { scheduleSave() }
        case .damaged:
            // Its bytes are parked under Safety copies already.
            if !sharedLoaded { setState(.damaged) }
        case .unreadable:
            if !sharedLoaded { setState(.waiting) }
        case .absent:
            if sharedLoaded { break }
            if !r.place.inCloud || isTestRun {
                sharedLoaded = true; setState(.ready)
                if waitingToShare { scheduleSave() }      // something was saved here before this first look
            } else if data.holdsNothing {
                // A device with nothing on it. Going on is safe: a device holding nothing never writes (`saveNow`),
                // every later save merges with the shared file when it turns up, and the watcher keeps looking.
                // So: ready once iCloud has listed the folder, or after 10 seconds.
                if r.listKnown || Date().timeIntervalSince(startedLooking) > 10 {
                    sharedLoaded = true; setState(.ready)
                    // Ready for the screens, but nothing is written until iCloud has said what exists (see Disk.write).
                    startedEmpty = true
                } else {
                    setState(.looking)
                    scheduleLookAgain()
                }
            } else if r.listKnown || Date().timeIntervalSince(startedLooking) > 45 {
                // This device HOLDS records and iCloud lists no file: writing them cannot destroy anything.
                // Not listed yet after 45 seconds: the write waits until iCloud has said what exists (see Disk.write).
                if !r.listKnown { startedEmpty = true }
                sharedLoaded = true; setState(.ready)
                scheduleSave()
            } else {
                setState(.looking)
                scheduleLookAgain()
            }
        }
        // Copies iCloud had set aside (two devices wrote at the same moment): merged in, kept on this device at
        // once (they are already cleared from iCloud's list), then written to the shared file.
        if !r.conflicts.isEmpty {
            var merged = data
            for other in r.conflicts { merged = GarageData.merged(merged, other.data) }
            if merged != data { conflictsMerged += r.conflicts.count; data = merged }
            // Always written on: the copy set aside may be THIS device's own save that lost — then memory already
            // holds it and only the shared file lacks it. (A write that adds nothing writes nothing.)
            scheduleSave()
            // Cleared from iCloud's list only once they are safe in this device's own copy (a copy this version
            // cannot keep — data from a newer version, or a full disk — stays in iCloud's list).
            if writeLocal() {
                let marks = r.conflicts.map(\.mark)
                let disk = self.disk
                io.async { disk.clearConflicts(marks) }
            }
        }
        if safetyCopies != r.copies { safetyCopies = r.copies }
        if cloudState != r.cloudState { cloudState = r.cloudState }
        if !firstLookDone {
            firstLookDone = true
            // The look has set the offline file aside — it can only do so with the iCloud folder there.
            if accountChanged, r.place.inCloud { defaults.removeObject(forKey: Store.accountChangeOpen) }
            if isTestRun && ProcessInfo.processInfo.arguments.contains("-waitingForCloud") { setState(.waiting); sharedLoaded = false }
            StartLog.shared.firstLook(r.times, state: "\(fileState)", after: Date().timeIntervalSince(startedLooking), home: r.place.inCloud ? r.place.home : nil)
        }
        loading = false
        if loadAgain {
            loadAgain = false
            load()
        } else {
            let todo = afterLook
            afterLook = []
            for t in todo { t() }
        }
    }

    private var lookAgain: Task<Void, Never>?
    /// This device went on without having read the shared file (it held nothing). Until iCloud has listed its folder,
    /// nothing is written.
    private var startedEmpty = false
    /// While looking, looks once more after 11 seconds (no iCloud event may come when there is no file at all).
    private func scheduleLookAgain() {
        guard lookAgain == nil else { return }
        lookAgain = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 11_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.lookAgain = nil
            if self.fileState == .looking { self.load() }
        }
    }

    /// The person says there is nothing from before (only offered after iCloud has had its time to answer).
    /// A save still merges with the shared file if it turns up and never writes a file that holds nothing.
    func startWithoutWaiting() {
        guard fileState == .looking, place != nil else { return }
        sharedLoaded = true
        setState(.ready)
        // As after an empty start: nothing is written to the shared file until iCloud has said what exists.
        startedEmpty = true
        if waitingToShare { scheduleSave() }
    }

    /// The shared file is damaged and the person chose to go on with what this device holds.
    func keepThisDevice() {
        guard fileState == .damaged else { return }
        sharedLoaded = true
        setState(.ready)
        saveNow()
    }

    /// One plain line for the first screen when something about saving needs saying; nil when all is well.
    var storageNotice: String? {
        switch fileState {
        case .looking: return lookingLong ? "iCloud has not answered yet. What you change is saved on this \(Device.word) and sent on as soon as it does." : nil
        case .waiting: return "Waiting for iCloud: your data exists but has not been fetched to this device yet. What you change is saved here and sent on as soon as the file can be read."
        case .damaged: return "The shared file could not be read. It is kept untouched under Safety copies. What you change is saved on this device until you restore a copy."
        case .ready:
            if needsUpdate { return "A newer version of the app saved your data. Update this device first." }
            if !inCloud && !isTestRun { return "Saved on this device only: iCloud Drive is not on for the app." }
            if accountChanged { return "This device changed iCloud account. What it held for the previous account is set aside and was not moved over." }
            if data.counts.unreadable > 0 { return "\(data.counts.unreadable) entries in the file could not be read. They stay untouched in the file and are not shown." }
            if waitingToShare { return "Changes are waiting to be sent to iCloud." }
            return nil
        }
    }

    /// Asks iCloud (in the background) what it says about the shared file.
    private func refreshCloudState() {
        let disk = self.disk
        io.async { [weak self] in
            let text = disk.cloudStateNow()
            Task { @MainActor in if let self, self.cloudState != text { self.cloudState = text } }
        }
    }

    /// Fetch the newest version, merge it in, write the result back.
    func syncNow() {
        guard !syncing else { return }
        syncing = true
        saveWork?.cancel()
        if savePending { writeLocal() }      // what was about to be saved is on this device before the wait begins
        let disk = self.disk
        io.async { [weak self] in
            disk.fetchNewest()
            Task { @MainActor in
                guard let self else { return }
                self.load { [weak self] in
                    guard let self else { return }
                    self.saveNow()
                    if self.writing { self.syncWaitsForWrite = true } else { self.syncing = false }
                }
            }
        }
    }

    // MARK: Save

    private var savePending = false
    private var writing = false
    private var writeAgain = false
    func scheduleSave() {
        guard reading == nil else { return }
        savePending = true
        saveWork?.cancel()
        saveWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes this device's own copy at once (a small local file), then — in the background — the shared file:
    /// merged with what is there, and never over a file that exists but could not be read.
    func saveNow() {
        // A copy to read is never saved as this device's own garage.
        guard reading == nil else { return }
        savePending = false
        writeLocal()
        guard sharedLoaded else { if !waitingToShare { waitingToShare = true }; refreshCloudState(); return }
        // A file that holds nothing is never written: it could only ever replace something.
        guard !data.holdsNothing else { refreshCloudState(); return }
        // One write at a time. What changed meanwhile is written right after.
        if writing { writeAgain = true; return }
        writing = true
        watchWrite()
        let snapshot = data
        let empty = startedEmpty
        let disk = self.disk
        // The app may leave the screen right now: iOS is asked for the moment the write needs.
        let hold = BackgroundHold("Save to iCloud")
        io.async { [weak self] in
            let result = disk.write(snapshot, startedEmpty: empty)
            Task { @MainActor in
                self?.finishWrite(result, wrote: snapshot)
                hold.end()
            }
        }
    }

    /// The background write is done: take in what it merged from the file, and say what happened.
    private func finishWrite(_ r: Disk.Written, wrote snapshot: GarageData) {
        writing = false
        // Something may have been changed here while the file was being written: it stays (merged, never replaced).
        func takeIn(_ merged: GarageData) {
            // A copy to read came on show while this write was on its way: what was written belongs to the own garage.
            if reading != nil { ownBehind = GarageData.merged(merged, ownBehind); return }
            setData(data == snapshot ? merged : GarageData.merged(merged, data))
        }
        switch r.wrote {
        case .fetchFirst, .blocked:
            // Not an alarm: the change IS stored on this device.
            if !waitingToShare { waitingToShare = true }
            retrySoon()
        case .held(let merged):
            // A file a newer version saved is never written by this older one.
            takeIn(merged)
        case .done(let merged):
            takeIn(merged)
            if waitingToShare { waitingToShare = false }
            writeLocal()
            noteSave(nil)
        case .problem(let why):
            if !waitingToShare { waitingToShare = true }
            retrySoon()
            noteSave(why)
        }
        if safetyCopies != r.copies { safetyCopies = r.copies }
        if cloudState != r.cloudState { cloudState = r.cloudState }
        // Something changed while the file was being written: written right now (not in 0.4 s — the app may be
        // on its way to the background, and this call asks iOS for the moment the next write needs).
        if writeAgain { writeAgain = false; saveWork?.cancel(); saveNow() }
        if syncWaitsForWrite, !writing { syncWaitsForWrite = false; syncing = false }
    }

    /// "Sync now" is over when its write is.
    private var syncWaitsForWrite = false
    private var writeCount = 0
    /// A write that has not come back after 45 seconds (iCloud not answering): say so. The change is on this device.
    private func watchWrite() {
        writeCount += 1
        let mine = writeCount
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            guard let self, self.writing, self.writeCount == mine else { return }
            if !self.waitingToShare { self.waitingToShare = true }
            StartLog.shared.note("🚨 A write of the shared file has not come back after 45 s.", notable: true)
        }
    }

    /// True when this device's own copy was really written.
    @discardableResult
    private func writeLocal() -> Bool {
        guard !isTestRun, !needsUpdate, reading == nil, let bytes = try? JSONEncoder.app.encode(data) else { return false }
        let ok = StallWatch.shared.during("this device's own copy") {
            (try? bytes.write(to: localURL, options: [.atomic, .completeFileProtectionUnlessOpen])) != nil
        }
        // Never silent: a change that could not even be kept on this device is said on the screen.
        let line = ok ? nil : "Could not save on this \(Device.word). Free some storage, then change something again."
        if localProblem != line { localProblem = line }
        return ok
    }
    /// This device's own copy could not be written (storage full): said on every screen until it works again.
    @Published private(set) var localProblem: String?
    /// Said once, as an alert, when a change could not be kept because a newer version of the app has saved the
    /// data: a form must never close as if it had saved.
    @Published var notSaved: String?
    /// How many pages with Save are open over the main window: the alert shows on the one in front.
    @Published var sheetsOpen = 0
    private func refuse() {
        notSaved = "A newer version of the app has saved your data. Update this \(Device.word) first, then do it again — nothing was changed."
    }
    /// For a page with Save: true (and the alert) when nothing can be saved now, so the page stays open with
    /// what was typed instead of closing as if it had saved.
    func refusesChanges() -> Bool {
        // A copy to read cannot be changed; its pages offer nothing that would.
        if reading != nil { return true }
        guard needsUpdate else { return false }
        refuse()
        return true
    }

    private func retrySoon() {
        retryWork?.cancel()
        retryWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            self?.load { [weak self] in
                guard let self, self.waitingToShare else { return }
                self.saveWork?.cancel()
                self.saveNow()
            }
        }
    }

    private func noteSave(_ problem: String?) {
        if isTestRun && ProcessInfo.processInfo.arguments.contains("-saveProblem") { return }
        if saveProblem != problem { saveProblem = problem }
    }

    // MARK: Safety copies, each one read back before it counts

    /// A copy made by hand (Settings) or before a restore. A person asked for it and waits for the answer.
    @discardableResult
    func writeCopy(named: String? = nil) -> Bool {
        guard let place, !needsUpdate, reading == nil else { return false }
        let ok = Copies.write(data, to: place.copiesURL.appendingPathComponent((named ?? "Copy") + " " + StoreFiles.stamp() + ".json"))
        safetyCopies = Copies.list(place.copiesURL)
        return ok
    }

    func refreshCopies() {
        guard let place else { return }
        io.async { [weak self] in
            let list = Copies.list(place.copiesURL)
            Task { @MainActor in if let self, self.safetyCopies != list { self.safetyCopies = list } }
        }
    }

    /// What a copy holds, without restoring it (nil when it cannot be read).
    func peek(_ url: URL) -> GarageData? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder.app.decode(GarageData.self, from: $0) }
    }

    /// Puts everything back as it was in the copy, after keeping a copy of now. The restored records are stamped
    /// "now" so they hold on every device; what exists now but not in the copy is removed with a tombstone.
    @discardableResult
    func restore(from url: URL) -> Bool {
        guard Copies.isOnDevice(url) else { try? FileManager.default.startDownloadingUbiquitousItem(at: url); return false }
        guard !needsUpdate, reading == nil, let incoming = peek(url), !incoming.isFromNewerVersion else { return false }
        if !data.isEmpty, !writeCopy(named: "Before restore") { return false }
        data = DataGuard.restored(copy: incoming, current: data).data
        if fileState == .damaged { sharedLoaded = true; setState(.ready) }     // the person chose what the file shall hold
        saveNow()
        return true
    }

    // MARK: Changes, the only way in

    // MARK: Garage

    /// A change made on a page with Save: written right away. False (with the "Not saved" alert) when nothing can
    /// be saved now — the page then stays open with what was typed.
    private func change(_ body: (inout GarageData) -> Void) -> Bool {
        guard !refusesChanges() else { return false }
        body(&data)
        flushSoon()
        return true
    }
    private func stamped<T: Record>(_ record: T) -> T { var r = record; r.meta.modifiedAt = .stamp; return r }

    /// A new vehicle with the things its kind usually has. Returns its id; nil when refused.
    func addVehicle(name: String, kind: VehicleKind, colour: Int? = nil, icon: String? = nil, plate: String, note: String) -> String? {
        var made = Garage.newVehicle(name: name, kind: kind, in: data)
        made.vehicle.plate = plate; made.vehicle.note = note; made.vehicle.icon = icon
        if let colour { made.vehicle.colour = colour }
        return change { $0.vehicles.append(made.vehicle); $0.items.append(contentsOf: made.items) } ? made.vehicle.id : nil
    }
    func saveVehicle(_ vehicle: Vehicle) -> Bool {
        let v = stamped(vehicle)
        return change { upsert(&$0.vehicles, v) }
    }
    /// Removes the vehicle and everything that belongs to it (its papers stay in the iCloud folder).
    func removeVehicle(_ id: String) -> Bool {
        change { $0 = Garage.removingVehicle(id, from: $0) }
    }

    func saveItem(_ item: Item) -> Bool {
        let i = stamped(item)
        return change { upsert(&$0.items, i) }
    }
    func removeItem(_ id: String) -> Bool {
        change { d in
            guard let i = d.items.firstIndex(where: { $0.id == id }) else { return }
            let now = Date.stamp
            d.items[i].meta.deletedAt = now; d.items[i].meta.modifiedAt = now
        }
    }

    // MARK: A copy to read (for someone who shall see the garage, not change it)

    /// The moment the copy on show was sent; nil = this is the device's own garage.
    @Published private(set) var reading: Date?
    var isReader: Bool { reading != nil }
    /// This device's own garage while a copy is on show (it holds no vehicle, or the copy would not show).
    private var ownBehind = GarageData()

    enum TookIn { case reading, ownGarage, unreadable }
    /// A copy to read was opened with the app. It shows only on a device with no vehicle of its own.
    func takeIn(_ url: URL) -> TookIn {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // Read the way iCloud Drive and Files want it (a file still in iCloud is fetched first).
        var raw: Data?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: nil) { u in
            let size = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            if size <= 20_000_000 { raw = try? Data(contentsOf: u) }
        }
        guard let raw, let copy = try? JSONDecoder.app.decode(ReadingCopy.self, from: raw), copy.kind == ReadingCopy.mark,
              !copy.data.liveVehicles.isEmpty else { return .unreadable }
        let own = reading == nil ? data : ownBehind
        guard own.liveVehicles.isEmpty else { return .ownGarage }
        // An older copy never takes the place of a newer one.
        if let have = reading, copy.sent < have { return .reading }
        // Kept on this device first: the next start shows it again.
        if !isTestRun { guard (try? raw.write(to: readingURL, options: .atomic)) != nil else { return .unreadable } }
        ownBehind = own
        data = copy.data
        reading = copy.sent
        return .reading
    }

    /// Puts the copy away: this device shows its own (empty) garage again.
    func stopReading() {
        guard reading != nil else { return }
        data = ownBehind
        endReading()
    }
    private func endReading() {
        reading = nil
        ownBehind = GarageData()
        try? FileManager.default.removeItem(at: readingURL)
        // What the own garage wanted to save while the copy was on show is saved now.
        scheduleSave()
        load()
    }

    // MARK: Workshops and things to mention

    /// Saves a workshop. With another name than before, the visits written with the old name follow.
    func saveWorkshop(_ workshop: Workshop, renamedFrom old: String? = nil) -> Bool {
        let w = stamped(workshop)
        return change { d in
            if let old { d = Garage.renamingWorkshop(from: old, to: w.name, in: d, now: w.meta.modifiedAt) }
            upsert(&d.workshops, w)
            // Twins (two devices typed the same new name at the same moment) go: this one is the workshop now.
            Store.removeTwins(of: [w.name, old ?? w.name], keeping: w.id, in: &d, now: w.meta.modifiedAt)
        }
    }
    func removeWorkshop(_ id: String) -> Bool {
        change { d in
            guard let i = d.workshops.firstIndex(where: { $0.id == id }) else { return }
            let now = Date.stamp
            d.workshops[i].meta.deletedAt = now; d.workshops[i].meta.modifiedAt = now
            Store.removeTwins(of: [d.workshops[i].name], keeping: id, in: &d, now: now)
        }
    }
    private static func removeTwins(of names: [String], keeping id: String, in d: inout GarageData, now: Date) {
        let keys = Set(names.map { $0.trimmingCharacters(in: .whitespaces).lowercased() })
        for i in d.workshops.indices where d.workshops[i].id != id && !d.workshops[i].isRemoved
            && keys.contains(d.workshops[i].name.trimmingCharacters(in: .whitespaces).lowercased()) {
            d.workshops[i].meta.deletedAt = now; d.workshops[i].meta.modifiedAt = now
        }
    }
    func saveMention(_ mention: Mention) -> Bool {
        let m = stamped(mention)
        return change { upsert(&$0.mentions, m) }
    }
    func removeMentions(_ ids: [String]) -> Bool {
        guard !ids.isEmpty else { return true }
        return change { d in
            let now = Date.stamp
            for i in d.mentions.indices where ids.contains(d.mentions[i].id) && !d.mentions[i].isRemoved {
                d.mentions[i].meta.deletedAt = now; d.mentions[i].meta.modifiedAt = now
            }
        }
    }

    /// Saves a visit. (A paper taken off it keeps its file in the Papers folder: another device, or a safety copy
    /// put back later, may still show it.) With `ticking`, that due item is done: it gets its next date (`nextDay`, else as its rule
    /// gives it), and a tyre change puts that season's set on the vehicle.
    /// A workshop's name typed for the first time joins the workshops; `mentioned` are the things to mention that
    /// were said at this visit: they go.
    func saveVisit(_ visit: Visit, ticking itemID: String? = nil, nextDay: String? = nil, mentioned: [String] = []) -> Bool {
        let v = stamped(visit)
        return change { d in
            upsert(&d.visits, v)
            let shop = v.workshop.trimmingCharacters(in: .whitespaces)
            if !shop.isEmpty, d.workshop(named: shop) == nil { d.workshops.append(Workshop(name: shop, now: v.meta.modifiedAt)) }
            for i in d.mentions.indices where mentioned.contains(d.mentions[i].id) && !d.mentions[i].isRemoved {
                d.mentions[i].meta.deletedAt = v.meta.modifiedAt; d.mentions[i].meta.modifiedAt = v.meta.modifiedAt
            }
            guard let itemID, let i = d.items.firstIndex(where: { $0.id == itemID && !$0.isRemoved }) else { return }
            let item = d.items[i]
            d.items[i] = Garage.done(item, on: v.day, km: v.km, nextDay: nextDay)
            switch item.knownKind {
            case .winterTyres: d.tyreSets = Garage.tyresChanged(d.tyreSets, vehicleID: item.vehicleID, to: .winter)
            case .summerTyres: d.tyreSets = Garage.tyresChanged(d.tyreSets, vehicleID: item.vehicleID, to: .summer)
            default: break
            }
        }
    }
    /// Removes a visit (its papers stay in the iCloud folder: another device may still hold the visit).
    func removeVisit(_ id: String) -> Bool {
        change { d in
            guard let i = d.visits.firstIndex(where: { $0.id == id }) else { return }
            let now = Date.stamp
            d.visits[i].meta.deletedAt = now; d.visits[i].meta.modifiedAt = now
        }
    }

    /// Saves a set of tyres. A set marked "on" takes every other set of the vehicle off.
    func saveTyreSet(_ set: TyreSet) -> Bool {
        let s = stamped(set)
        return change { d in
            upsert(&d.tyreSets, s)
            guard s.isOn else { return }
            for i in d.tyreSets.indices where d.tyreSets[i].vehicleID == s.vehicleID && d.tyreSets[i].id != s.id && d.tyreSets[i].isOn && !d.tyreSets[i].isRemoved {
                d.tyreSets[i].isOn = false; d.tyreSets[i].meta.modifiedAt = s.meta.modifiedAt
            }
        }
    }
    func removeTyreSet(_ id: String) -> Bool {
        change { d in
            guard let i = d.tyreSets.firstIndex(where: { $0.id == id }) else { return }
            let now = Date.stamp
            d.tyreSets[i].meta.deletedAt = now; d.tyreSets[i].meta.modifiedAt = now
        }
    }

    // MARK: Papers (photos and PDFs kept with visits)

    /// Keeps a photo or PDF in the Papers folder. nil when it could not be written (the form says so).
    func addPaper(_ bytes: Data, ext: String, title: String) async -> Paper? {
        guard !needsUpdate, !bytes.isEmpty, let place else { return nil }
        let clean = ext.lowercased().filter { $0.isLetter || $0.isNumber }
        let file = newID("paper") + "." + (clean.isEmpty ? "jpg" : clean)
        let url = place.papersURL.appendingPathComponent(file)
        let ok: Bool = await withCheckedContinuation { done in
            paperQueue.async {
                try? FileManager.default.createDirectory(at: place.papersURL, withIntermediateDirectories: true)
                done.resume(returning: (try? bytes.write(to: url, options: .atomic)) != nil)
            }
        }
        return ok ? Paper(file: file, title: title) : nil
    }

    enum PaperFound { case here(URL), notYet, gone }
    /// Where a paper's file is, once it is on this device. Asks iCloud for it and waits up to 20 seconds.
    /// `.gone`: neither this device nor iCloud knows the file at all.
    func paperOnDevice(_ paper: Paper) async -> PaperFound {
        guard let place else { return .notYet }
        let url = place.papersURL.appendingPathComponent(paper.file)
        let ownPapers = StoreFiles.localRoot().appendingPathComponent("Papers")
        return await withCheckedContinuation { (done: CheckedContinuation<PaperFound, Never>) in
            paperQueue.async {
                let fm = FileManager.default
                func here() -> Bool {
                    guard fm.fileExists(atPath: url.path) else { return false }
                    var fresh = url; fresh.removeAllCachedResourceValues()     // else the answer of the first look is repeated
                    guard place.inCloud, let status = (try? fresh.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus else { return true }
                    return status == .current || status == .downloaded
                }
                if !here(), place.inCloud {
                    try? fm.startDownloadingUbiquitousItem(at: url)
                    for _ in 0..<40 { if here() { break }; Thread.sleep(forTimeInterval: 0.5) }
                }
                if here() { done.resume(returning: .here(url)); return }
                // Kept while iCloud was off, and the move into iCloud did not work: it is still in this device's own folder.
                let own = ownPapers.appendingPathComponent(paper.file)
                if own.path != url.path, fm.fileExists(atPath: own.path) { done.resume(returning: .here(own)); return }
                // iCloud keeps a small stand-in (".name.icloud") for a file it has but this device has not.
                let standIn = url.deletingLastPathComponent().appendingPathComponent("." + url.lastPathComponent + ".icloud")
                let known = fm.fileExists(atPath: url.path) || fm.fileExists(atPath: standIn.path)
                done.resume(returning: known ? .notYet : .gone)
            }
        }
    }

    /// Removes papers' files: only ever a paper added on a page that was then cancelled.
    func removePaperFiles(_ files: [String]) {
        guard !files.isEmpty, !needsUpdate, let place else { return }
        // Never a file a visit still shows.
        let used = Set(data.visits.filter { !$0.isRemoved }.flatMap { $0.papers.map(\.file) })
        let gone = files.filter { !used.contains($0) && !$0.contains("/") }
        paperQueue.async { for f in gone { try? FileManager.default.removeItem(at: place.papersURL.appendingPathComponent(f)) } }
    }

    /// A change made by hand on a page with Save: written right away, not in 0.4 s.
    private func flushSoon() { saveWork?.cancel(); saveNow() }

    /// The app leaves the screen: write now instead of in 0.4 s (it may be stopped before then) — only when
    /// something is waiting to be written. This device's own copy is written before this returns.
    func flush() {
        guard savePending || waitingToShare else { return }
        saveWork?.cancel()
        saveNow()
    }

    // MARK: In front, in the back

    /// The first screen is drawn (for the start log).
    func firstScreenShown() {
        guard !screenShown else { return }
        screenShown = true
        if !isTestRun { StartLog.shared.reachedScreen(after: Date().timeIntervalSince(startedAt)) }
    }

    /// The app is in front again: listen for other devices' saves again, and look.
    func cameToFront() {
        let disk = self.disk
        io.async { disk.listen(true) }
        load()
    }
    /// The app is in the background: stop listening. (Apple: an app must not keep listening to a file while it
    /// is not running — iCloud would wait for its answer.) What was to be written is written first.
    func wentToBack() {
        let disk = self.disk
        io.async { disk.listen(false) }
        StartLog.shared.share()
    }

    /// This device has read the real shared file (not only started empty while iCloud was still quiet).
    var hasReadSharedFile: Bool { sharedFileRead || (sharedLoaded && (!inCloud || isTestRun)) }
    /// The shared iCloud file was really read at least once (not only "went on without it").
    private var sharedFileRead = false
}

/// Asks iOS for a moment more when the app leaves the screen while a save is on its way. (A Mac needs none.)
@MainActor
final class BackgroundHold {
    #if os(iOS)
    private var id = UIBackgroundTaskIdentifier.invalid
    init(_ name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }
    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
    #else
    private var activity: NSObjectProtocol?
    init(_ name: String) { activity = ProcessInfo.processInfo.beginActivity(options: [.suddenTerminationDisabled, .automaticTerminationDisabled], reason: name) }
    func end() {
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }
    #endif
}

/// The word for the device the app runs on, for lines like "saved on this iPhone".
enum Device {
    @MainActor static var word: String {
        #if os(iOS)
        if ProcessInfo.processInfo.isiOSAppOnMac { return "Mac" }
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        #else
        return "Mac"
        #endif
    }
    /// For the start log: the kind of device and four letters that tell two of the same kind apart. Nothing personal.
    @MainActor static var logName: String {
        #if os(iOS)
        return UIDevice.current.model + " " + (UIDevice.current.identifierForVendor?.uuidString.prefix(4) ?? "----")
        #else
        return "Mac"
        #endif
    }
}

/// Insert or replace by id.
private func upsert<T: Record>(_ list: inout [T], _ record: T) {
    if let i = list.firstIndex(where: { $0.id == record.id }) { list[i] = record } else { list.append(record) }
}

// MARK: - The shared folder, off the screen's thread

/// Every touch of the shared folder: asking iCloud where it is, reading and writing the shared file, iCloud's
/// conflict copies, the safety copies. Used ONLY on the store's file queue — never on the screen's thread, because
/// each of these can wait for iCloud. A read gives up after 20 seconds and a write after 30 (the next try comes
/// by itself), so one slow answer never holds up the ones after it for good.
final class Disk: @unchecked Sendable {
    /// What a look at the shared file can find. (A damaged file's bytes are parked before this is handed on.)
    enum Found { case read(GarageData), damaged, unreadable, absent }

    struct Look {
        var place: Place
        var found: Found
        /// A file written while iCloud was off, found next to this device's own copy (first look only).
        var offline: GarageData?
        /// Copies iCloud had set aside (two devices wrote at the same moment), each with the fingerprint of its
        /// bytes. They stay in iCloud's list until the store has kept them (`clearConflicts`).
        var conflicts: [(data: GarageData, mark: String)]
        var copies: [URL]
        var cloudState: String
        /// iCloud has answered what exists in the app's folder.
        var listKnown: Bool
        /// How long each piece took, for the start log.
        var times: [(String, TimeInterval)]
    }

    enum Wrote {
        /// iCloud has the file (or a newer version) and it is not on this device yet: fetch first, write later.
        case fetchFirst
        /// The file is there but could not be read, or iCloud did not answer in time.
        case blocked
        /// A newer version of the app wrote the file: not written. Holds what the file and this device know together.
        case held(GarageData)
        case done(GarageData)
        case problem(String)
    }
    struct Written { var wrote: Wrote; var copies: [URL]; var cloudState: String }

    /// Called (on any thread) when the shared file changed: another device's save arrived.
    var onChange: @Sendable () -> Void = {}

    private let testHome: URL?
    private let localDir: URL
    private let accountChanged: Bool
    private var place: Place?
    private var watcher: FileWatcher?
    private var firstLook = true
    private var lastFetchAsk = Date.distantPast
    private var lastConflictFetch = Date.distantPast
    private var times: [(String, TimeInterval)] = []

    init(testHome: URL?, localDir: URL, accountChanged: Bool) {
        self.testHome = testHome; self.localDir = localDir; self.accountChanged = accountChanged
    }

    /// Where the shared folder is. Asked of iCloud once per start — this is the call that can take seconds.
    private func resolve() -> Place {
        if let place { return place }
        let fm = FileManager.default
        let t = Date()
        let home: URL
        if let testHome { home = testHome }
        else if let cloud = fm.url(forUbiquityContainerIdentifier: StoreFiles.containerID) { home = cloud.appendingPathComponent("Documents") }
        else { home = localDir }
        let p = Place(home: home)
        for dir in [p.home, p.copiesURL, p.papersURL] { try? fm.createDirectory(at: dir, withIntermediateDirectories: true) }
        // Live updates: another device's save shows up here by itself. (Not for tests.)
        if testHome == nil {
            let changed = onChange
            watcher = FileWatcher(url: p.dataURL) { changed() }
        }
        place = p
        times.append(("iCloud folder", Date().timeIntervalSince(t)))
        return p
    }

    /// Listen for other devices' saves (app in front) or stop (app in the background).
    func listen(_ on: Bool) {
        _ = resolve()
        if on { watcher?.resume() } else { watcher?.pause() }
    }

    // MARK: Looking

    func look() -> Look {
        let p = resolve()
        let fm = FileManager.default
        var offline: GarageData?
        if firstLook {
            firstLook = false
            // A file written while iCloud was off sits next to this device's own copy. In iCloud now: merge it in
            // (same account) or set it aside (another account). Not in iCloud: it IS the shared file, read below.
            let off = localDir.appendingPathComponent(StoreFiles.fileName)
            if testHome == nil, off.standardizedFileURL.path != p.dataURL.standardizedFileURL.path, fm.fileExists(atPath: off.path) {
                if accountChanged {
                    try? fm.moveItem(at: off, to: localDir.appendingPathComponent("From another iCloud account " + StoreFiles.stamp() + " " + off.lastPathComponent))
                } else if let raw = try? Data(contentsOf: off) {
                    offline = try? JSONDecoder.app.decode(GarageData.self, from: raw)
                }
            }
            // Papers kept while iCloud was off sit in this device's own folder: they move to the shared one, so
            // every device can open them. (Never when the Apple account changed.)
            let ownPapers = localDir.appendingPathComponent("Papers")
            if testHome == nil, accountChanged, ownPapers.standardizedFileURL.path != p.papersURL.standardizedFileURL.path,
               let files = try? fm.contentsOfDirectory(at: ownPapers, includingPropertiesForKeys: nil), !files.isEmpty {
                try? fm.moveItem(at: ownPapers, to: localDir.appendingPathComponent("From another iCloud account " + StoreFiles.stamp() + " Papers"))
            }
            if testHome == nil, !accountChanged, ownPapers.standardizedFileURL.path != p.papersURL.standardizedFileURL.path,
               let files = try? fm.contentsOfDirectory(at: ownPapers, includingPropertiesForKeys: nil) {
                for f in files where !f.lastPathComponent.hasPrefix(".") {
                    let to = p.papersURL.appendingPathComponent(f.lastPathComponent)
                    if !fm.fileExists(atPath: to.path) { try? fm.moveItem(at: f, to: to) }
                }
            }
        }
        let t = Date()
        let found = readShared(p)
        times.append(("reading the file", Date().timeIntervalSince(t)))
        let conflicts = conflictCopies(p)
        let look = Look(place: p, found: found, offline: offline, conflicts: conflicts, copies: Copies.list(p.copiesURL),
                        cloudState: cloudState(p), listKnown: watcher?.cloudListIsKnown == true, times: times)
        times = []
        return look
    }

    private func standIn(_ p: Place) -> URL {
        p.home.appendingPathComponent("." + StoreFiles.fileName + ".icloud")
    }

    /// True when the shared file is on this device in its newest version (or we are not in iCloud at all).
    private func isCurrent(_ p: Place) -> Bool {
        guard p.inCloud else { return true }
        guard let v = try? p.dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]), let status = v.ubiquitousItemDownloadingStatus else { return true }
        return status == .current
    }

    /// Asks iCloud to bring the file — at most every 10 seconds. (0.1 asked at every look and at every word from
    /// iCloud; each ask can make iCloud speak again, which made the next look: a loop.)
    private func fetch(_ p: Place) {
        guard p.inCloud, Date().timeIntervalSince(lastFetchAsk) > 10 else { return }
        lastFetchAsk = Date()
        try? FileManager.default.startDownloadingUbiquitousItem(at: p.dataURL)
    }

    private func readShared(_ p: Place) -> Found {
        let fm = FileManager.default
        if !fm.fileExists(atPath: p.dataURL.path) {
            // Not on this device. In iCloud (a stand-in file, or iCloud's own list says so)? Then: wait.
            fetch(p)
            return (p.inCloud && (fm.fileExists(atPath: standIn(p).path) || watcher?.cloudHasFile == true)) ? .unreadable : .absent
        }
        // There, but iCloud still has to fetch the content: come back when it has (the watcher says so).
        guard isCurrent(p) else { fetch(p); return .unreadable }
        var found = Found.unreadable
        let err = coordinate(p.dataURL, writing: false, limit: 20) { url in
            guard let raw = try? Data(contentsOf: url) else { return }
            if raw.isEmpty { found = .absent; return }
            if let d = try? JSONDecoder.app.decode(GarageData.self, from: raw) { found = .read(d) } else { self.park(raw, p); found = .damaged }
        }
        return err == nil ? found : .unreadable
    }

    /// One coordinated read or write of the shared file, given up after `limit` seconds (iCloud not answering must
    /// never hold the file queue for good). Made with the watcher as its presenter, so the app does not wake
    /// itself up with its own writes.
    private func coordinate(_ url: URL, writing: Bool, limit: TimeInterval, _ body: (URL) -> Void) -> NSError? {
        let c = NSFileCoordinator(filePresenter: watcher)
        let giveUp = DispatchWorkItem { c.cancel() }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + limit, execute: giveUp)
        var err: NSError?
        if writing { c.coordinate(writingItemAt: url, options: .forMerging, error: &err, byAccessor: body) }
        else { c.coordinate(readingItemAt: url, options: [.withoutChanges], error: &err, byAccessor: body) }
        giveUp.cancel()
        return err
    }

    /// Parks bytes that could not be read, once per content (named by their fingerprint, so they never pile up).
    private func park(_ raw: Data, _ p: Place) {
        let url = p.copiesURL.appendingPathComponent("Could not be read " + StoreFiles.sha256(raw).prefix(8) + ".json")
        if !FileManager.default.fileExists(atPath: url.path) { try? raw.write(to: url, options: .atomic) }
    }

    /// When two devices write at the same moment, iCloud keeps one write as the file and sets the other aside
    /// as a "conflict copy" nobody sees. Every copy set aside is read here; the store merges them in, keeps them
    /// on this device and only then has them cleared (`clearConflicts`) — stopped in between, they are read again.
    private func conflictCopies(_ p: Place) -> [(data: GarageData, mark: String)] {
        guard testHome == nil, p.inCloud else { return [] }
        var out: [(data: GarageData, mark: String)] = []
        for v in NSFileVersion.unresolvedConflictVersionsOfItem(at: p.dataURL) ?? [] {
            var raw: Data?
            if v.hasLocalContents { raw = try? Data(contentsOf: v.url) }
            else if Date().timeIntervalSince(lastConflictFetch) > 60 {
                // Not on this device yet: asked of iCloud, at most once a minute and for 15 seconds at most.
                lastConflictFetch = Date()
                _ = coordinate(v.url, writing: false, limit: 15) { raw = try? Data(contentsOf: $0) }
            }
            guard let raw else { continue }
            if let other = try? JSONDecoder.app.decode(GarageData.self, from: raw) { out.append((other, StoreFiles.sha256(raw))) }
            else if !raw.isEmpty {
                // Cannot be read: its bytes are parked under Safety copies, then it may go.
                park(raw, p)
                v.isResolved = true
                try? v.remove()
            }
        }
        return out
    }

    /// The store has merged these copies and kept them on this device: now they may leave iCloud's list.
    /// Only the very copies that were merged (by the fingerprint of their bytes); one that arrived since stays.
    func clearConflicts(_ marks: [String]) {
        let p = resolve()
        guard testHome == nil, p.inCloud, !marks.isEmpty else { return }
        for v in NSFileVersion.unresolvedConflictVersionsOfItem(at: p.dataURL) ?? [] {
            guard v.hasLocalContents, let raw = try? Data(contentsOf: v.url), marks.contains(StoreFiles.sha256(raw)) else { continue }
            v.isResolved = true
            try? v.remove()
        }
    }

    func cloudStateNow() -> String { cloudState(resolve()) }

    private func cloudState(_ p: Place) -> String {
        guard p.inCloud else { return "Not in iCloud: turn on iCloud Drive for the app on every device" }
        let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemIsUploadingKey,
                                         .ubiquitousItemIsUploadedKey, .ubiquitousItemDownloadingErrorKey, .ubiquitousItemUploadingErrorKey]
        guard let v = try? p.dataURL.resourceValues(forKeys: keys) else { return "No shared file yet" }
        if let e = v.ubiquitousItemUploadingError { return "Upload failed: \(e.localizedDescription)" }
        if let e = v.ubiquitousItemDownloadingError { return "Download failed: \(e.localizedDescription)" }
        if v.ubiquitousItemIsDownloading == true { return "Downloading…" }
        if v.ubiquitousItemIsUploading == true { return "Uploading…" }
        if let s = v.ubiquitousItemDownloadingStatus, s != .current { return "A newer version is waiting in iCloud" }
        if v.ubiquitousItemIsUploaded == false { return "Waiting to upload" }
        return "Up to date"
    }

    /// "Sync now": asks for the newest version and gives iCloud up to 10 seconds to bring it.
    func fetchNewest() {
        let p = resolve()
        guard p.inCloud else { return }
        lastFetchAsk = Date()
        try? FileManager.default.startDownloadingUbiquitousItem(at: p.dataURL)
        for _ in 0..<20 {
            let v = try? p.dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey])
            if v == nil || (v?.ubiquitousItemIsDownloading != true && (v?.ubiquitousItemDownloadingStatus ?? .current) == .current) { return }
            Thread.sleep(forTimeInterval: 0.5)
        }
    }

    // MARK: Writing

    /// Writes the shared file: merged with what is there, never over a file that exists but could not be read,
    /// never a file a newer version saved. Then the day's safety copy.
    func write(_ snapshot: GarageData, startedEmpty: Bool) -> Written {
        let p = resolve()
        let fm = FileManager.default
        func out(_ w: Wrote) -> Written { Written(wrote: w, copies: Copies.list(p.copiesURL), cloudState: cloudState(p)) }
        // Not on this device yet, but iCloud has it (or has not said yet, after an empty start): fetch first, write later.
        if p.inCloud, !fm.fileExists(atPath: p.dataURL.path) {
            let cloudHas = fm.fileExists(atPath: standIn(p).path) || watcher?.cloudHasFile == true
            let unknown = startedEmpty && watcher?.cloudListIsKnown != true
            if cloudHas || unknown { fetch(p); return out(.fetchFirst) }
        }
        // iCloud has a newer version that is not on this device yet: fetch it first, write afterwards.
        guard isCurrent(p) else { fetch(p); return out(.fetchFirst) }
        var toWrite = snapshot
        var problem: String?
        var held = false
        var blocked = false
        var same = false
        let t = Date()
        let err = coordinate(p.dataURL, writing: true, limit: 30) { url in
            if fm.fileExists(atPath: url.path) {
                guard let raw = try? Data(contentsOf: url) else { blocked = true; return }   // there, but not readable now
                if let onDisk = try? JSONDecoder.app.decode(GarageData.self, from: raw) {
                    toWrite = GarageData.merged(onDisk, toWrite)
                    // The file already holds everything this device knows: nothing to write (0.1 wrote the file
                    // again at every start, which made iCloud upload it and report back several times).
                    same = toWrite == onDisk
                } else if !raw.isEmpty {
                    // Damaged since this device last read it. Its bytes are parked first; this device holds everything
                    // from its last good read, so writing is safe.
                    self.park(raw, p)
                }
            }
            // A file a newer version saved is never written by this older one.
            guard toWrite.format <= GarageData.currentFormat else { held = true; return }
            if same { return }
            do {
                let bytes = try JSONEncoder.app.encode(toWrite)
                // Proved before it counts: the bytes decode again and hold what is in memory.
                guard DataGuard.bytesHold(bytes, toWrite) else { problem = "The file could not be checked after encoding."; return }
                // Protected the way iCloud expects of a file it has to send and replace also while the iPhone is
                // locked. (0.1 used a stricter lock here; in AMS Beast Mode that kept iCloud from replacing the file.)
                try bytes.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            } catch { problem = error.localizedDescription }
        }
        let took = Date().timeIntervalSince(t)
        if took > 1 { StartLog.shared.note(String(format: "Writing the shared file took %.1f s.", took), notable: true) }
        if let err {
            // Given up after 30 seconds: not an alarm, the change is on this device and is tried again.
            if err.domain == NSCocoaErrorDomain && err.code == NSUserCancelledError { blocked = true } else { problem = err.localizedDescription }
        }
        if blocked { return out(.blocked) }
        if held { return out(.held(toWrite)) }
        if problem == nil { setAsideOfflineFile(p) }
        dailySafetyCopy(toWrite, p)
        return out(problem.map { .problem($0) } ?? .done(toWrite))
    }

    /// A file written while iCloud was off has now been merged into the shared file: it is kept as a named copy.
    private func setAsideOfflineFile(_ p: Place) {
        let offline = localDir.appendingPathComponent(StoreFiles.fileName)
        guard testHome == nil, offline.standardizedFileURL.path != p.dataURL.standardizedFileURL.path, FileManager.default.fileExists(atPath: offline.path) else { return }
        try? FileManager.default.moveItem(at: offline, to: p.copiesURL.appendingPathComponent("Saved without iCloud " + StoreFiles.stamp() + ".json"))
    }

    private func dailySafetyCopy(_ data: GarageData, _ p: Place) {
        let url = p.copiesURL.appendingPathComponent("Daily " + Day.today + ".json")
        guard !FileManager.default.fileExists(atPath: url.path), !data.isEmpty else { return }
        Copies.write(data, to: url)
    }
}

/// Safety copies: each one read back before it counts.
enum Copies {
    @discardableResult
    static func write(_ data: GarageData, to url: URL) -> Bool {
        guard !data.isFromNewerVersion, let payload = try? JSONEncoder.app.encode(data) else { return false }
        try? payload.write(to: url, options: .atomic)
        // Proved: read back, decoded, and the same number of every kind of record.
        guard let back = try? Data(contentsOf: url), DataGuard.bytesHold(back, data) else {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        prune(url.deletingLastPathComponent())
        return true
    }

    /// Daily copies: keep 60. Named copies ("Before restore"): keep all.
    static func prune(_ dir: URL) {
        let all = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let old = all.filter { $0.lastPathComponent.hasPrefix("Daily ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }.dropFirst(60)
        for u in old { try? FileManager.default.removeItem(at: u) }
    }

    /// False while a copy still has to come from iCloud (reading it would wait).
    static func isOnDevice(_ url: URL) -> Bool {
        guard url.path.contains("Mobile Documents") else { return true }
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
        return status == nil || status == .current
    }

    /// Newest first.
    static func list(_ dir: URL) -> [URL] {
        func modified(_ u: URL) -> Date? { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }
        return ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { (modified($0) ?? .distantPast) > (modified($1) ?? .distantPast) }
    }
}

/// Tells the store when the shared file changes: written by another device through iCloud.
/// Listens only while the app is in front (`resume` / `pause`).
final class FileWatcher: NSObject, NSFilePresenter, @unchecked Sendable {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let changed: () -> Void
    private let inCloud: Bool
    /// Made, started and stopped on the screen's thread only (it reports there).
    private var query: NSMetadataQuery?
    private let lock = NSLock()
    private var known = false
    private var has = false
    private var listening = false

    /// True once iCloud has answered what exists in the app's folder.
    var cloudListIsKnown: Bool { lock.lock(); defer { lock.unlock() }; return known }
    /// True when iCloud's list holds the file (whether or not it is on this device).
    var cloudHasFile: Bool { lock.lock(); defer { lock.unlock() }; return has }

    init(url: URL, changed: @escaping () -> Void) {
        presentedItemURL = url
        self.changed = changed
        inCloud = url.path.contains("Mobile Documents")
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        resume()
    }

    func resume() {
        lock.lock(); let was = listening; listening = true; lock.unlock()
        guard !was else { return }
        NSFileCoordinator.addFilePresenter(self)
        guard inCloud, let name = presentedItemURL?.lastPathComponent else { return }
        DispatchQueue.main.async {
            if self.query == nil {
                let q = NSMetadataQuery()
                q.searchScopes = [NSMetadataQueryUbiquitousDataScope, NSMetadataQueryUbiquitousDocumentsScope]
                q.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, name)
                NotificationCenter.default.addObserver(self, selector: #selector(self.queryUpdated(_:)), name: .NSMetadataQueryDidUpdate, object: q)
                NotificationCenter.default.addObserver(self, selector: #selector(self.queryUpdated(_:)), name: .NSMetadataQueryDidFinishGathering, object: q)
                self.query = q
            }
            self.query?.start()
        }
    }

    func pause() {
        lock.lock(); let was = listening; listening = false; lock.unlock()
        guard was else { return }
        NSFileCoordinator.removeFilePresenter(self)
        DispatchQueue.main.async { self.query?.stop() }
    }

    func presentedItemDidChange() { changed() }

    @objc private func queryUpdated(_ n: Notification) {
        // Only a finished list says what exists: a list still being gathered (or stopped because the app went to
        // the background) must never read as "iCloud has no file".
        lock.lock(); let on = listening; lock.unlock()
        guard on, let q = query, n.name == .NSMetadataQueryDidFinishGathering || !q.isGathering else { return }
        let own = presentedItemURL?.lastPathComponent
        var names: [String] = []
        q.disableUpdates()
        for i in 0..<q.resultCount { if let item = q.result(at: i) as? NSMetadataItem, let n = item.value(forAttribute: NSMetadataItemFSNameKey) as? String { names.append(n) } }
        q.enableUpdates()
        lock.lock(); known = true; has = names.contains { $0 == own }; lock.unlock()
        changed()
        // The content often lands a moment after iCloud's list changed: one more look then.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.changed() }
    }
}
