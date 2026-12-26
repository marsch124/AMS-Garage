import SwiftUI
import UniformTypeIdentifiers
import CoreTransferable
import GarageCore

/// One row that opens a page.
struct NavRow: View {
    var symbol: String
    var colour: Color
    var title: String
    var sub: String?
    var id: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: symbol, colour: colour, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                        if let sub { Text(sub).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// Settings: reminders (plum), iCloud and safety copies (grey-blue), How it works, What's new, the version.
struct SettingsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var reminding: Reminding
    @Environment(\.colorScheme) private var scheme
    @State private var putAway = false

    var body: some View {
        Page {
          if let sent = store.reading {
            Card(wash: Theme.storage) {
                HStack(spacing: 8) {
                    IconBadge(symbol: "eye.fill", colour: Theme.storage, size: 34)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("A copy to read").font(.body.weight(.semibold))
                        Text("As it was on \(sent.formatted(date: .abbreviated, time: .shortened)). A newer copy takes its place when you open it.")
                            .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityIdentifier("settings-reading")
            Button { putAway = true } label: { Text("Put this copy away") }
                .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("settings-stop-reading")
          } else {
            PartHeading(text: "Reminders on this \(Device.word)", colour: Theme.reminders).padding(.leading, 4)
            Card {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "bell.fill", colour: Theme.reminders, size: 34)
                        Toggle(isOn: Binding(get: { reminding.noticesOn }, set: { on in Task { await reminding.setNotices(on) } })) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Notices").font(.body.weight(.semibold))
                                Text("30 days and 7 days before a date, at 9 in the morning").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityIdentifier("settings-notices")
                    }
                    Divider()
                    HStack(spacing: 8) {
                        IconBadge(symbol: "calendar", colour: Theme.reminders, size: 34)
                        Toggle(isOn: Binding(get: { reminding.calendarOn }, set: { on in Task { await reminding.setCalendar(on) } })) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Due dates in my calendar").font(.body.weight(.semibold))
                                Text("One entry per due date, in your usual calendar. Switching it off takes them out again.").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityIdentifier("settings-calendar")
                    }
                    if let problem = reminding.problem {
                        Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("settings-reminders-problem")
                    }
                }
            }
            .tint(Theme.reminders)
            Text("Each one is for this device only. Switch it on on one device, or you are reminded twice.")
                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4).fixedSize(horizontal: false, vertical: true)

            PartHeading(text: "iCloud", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            Card {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "icloud.fill", colour: Theme.storage, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.cloudLine).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("settings-cloud")
                            if let last = store.lastSynced {
                                Text("Last read \(last.formatted(date: .omitted, time: .shortened))").font(.subheadline).foregroundStyle(.secondary)
                            }
                            if store.conflictsMerged > 0 {
                                Text("\(store.conflictsMerged) copies from two devices at once were merged in.").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button { store.syncNow() } label: { Label(store.syncing ? "Syncing…" : "Sync now", systemImage: "arrow.triangle.2.circlepath") }
                        .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("settings-sync")
                }
            }
            NavRow(symbol: "lifepreserver.fill", colour: Theme.storage, title: "Safety copies (\(store.safetyCopies.count))",
                   sub: "One a day; put one back when something went wrong", id: "settings-copies") { nav.open(.copies) }

            PartHeading(text: "For someone else", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            Card {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "eye.fill", colour: Theme.storage, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("A copy to read").font(.body.weight(.semibold))
                            Text("For someone who shall see the garage but not change it. They open the file with Garage on their iPhone. Papers are not in it. Send it again after changes.")
                                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    ShareLink(item: CopyToRead(data: store.data), preview: SharePreview("Garage copy to read")) {
                        Label("Send a copy to read", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(TintButtonStyle(colour: Theme.storage))
                    .disabled(store.data.liveVehicles.isEmpty)
                    .accessibilityIdentifier("settings-send-copy")
                }
            }
          }

            PartHeading(text: "About", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            NavRow(symbol: "book.fill", colour: Theme.storage, title: "How it works", sub: "The app in a minute, and Signs in this app", id: "settings-guide") { nav.open(.guide) }
            NavRow(symbol: "sparkles", colour: Theme.storage, title: "What's new", sub: "Every version, newest first", id: "settings-whatsnew") { nav.open(.whatsNew) }
            Text("AMS Garage \(AppVersion.text)").font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center).padding(.top, 6)
                .accessibilityIdentifier("settings-version")
        }
        .navigationTitle("Settings")
        .inlineTitle()
        .screenID("settings-screen")
        .confirmationDialog("Put this copy away?", isPresented: $putAway, titleVisibility: .visible) {
            Button("Put away") { store.stopReading(); nav.home() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The app is then empty on this \(Device.word). The copy shows again when you open its file.") }
    }
}

/// The file "Send a copy to read" hands to Messages, Mail or AirDrop: everything as it is now, without the papers.
struct CopyToRead: Transferable {
    let data: GarageData
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .garageCopy) { copy in
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Copy to read", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("Garage \(Day.today).\(ReadingCopy.fileExtension)")
            try JSONEncoder.app.encode(ReadingCopy(sent: .stamp, data: copy.data.forReading)).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
extension UTType {
    static let garageCopy = UTType(exportedAs: "com.schabbauer.amsgarage.copy")
}

/// The safety copies: make one now, or put everything back as it was in one (after keeping a copy of now).
struct SafetyCopiesScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var restoreURL: URL?
    @State private var note = ""
    /// What each copy holds, read in the background (a copy may still have to come from iCloud). Missing = not read yet.
    @State private var holds: [URL: CopyInfo] = [:]
    enum CopyInfo { case holds(String), inCloud, unreadable }
    /// Raised to read the rows again (a copy asked of iCloud may have arrived).
    @State private var again = 0

    var body: some View {
        Page {
            Button { note = store.writeCopy(named: "Copy") ? "A copy was made and checked." : "The copy could not be made." } label: {
                Label("Make a copy now", systemImage: "plus")
            }
            .buttonStyle(MainButtonStyle(colour: Theme.storage)).accessibilityIdentifier("copies-make")
            if !note.isEmpty { Text(note).font(.subheadline).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("copies-note") }
            PartHeading(text: "Put back", colour: Theme.storage).padding(.top, 4).padding(.leading, 4)
            Text("Tap a copy to put everything back as it was then. A copy of how it is now is kept first.")
                .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
            ForEach(store.safetyCopies, id: \.self) { url in
                Button { restoreURL = url } label: {
                    Card {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "lifepreserver.fill", colour: Theme.storage, size: 30)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(url.deletingPathExtension().lastPathComponent).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                switch holds[url] {
                                case .some(.holds(let line)): Text(line).font(.footnote).foregroundStyle(.secondary)
                                case .some(.inCloud): Text("Still coming from iCloud").font(.footnote).foregroundStyle(.secondary)
                                case .some(.unreadable): Text("Cannot be read").font(.footnote).foregroundStyle(Theme.warn)
                                case .none: Text("Reading …").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            if store.safetyCopies.isEmpty {
                Card { Text("None yet — the first is made with your first save of the day.").font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Safety copies")
        .inlineTitle()
        .tint(Theme.storage)
        .screenID("copies-screen")
        .onAppear { store.refreshCopies() }
        .task(id: "\(store.safetyCopies.count) \(store.safetyCopies.first?.lastPathComponent ?? "") \(again)") {
            // One copy after the other, each shown as soon as it is read; one still in iCloud is asked for, not waited for.
            for u in store.safetyCopies {
                let info = await Task.detached(priority: .userInitiated) { () -> CopyInfo in
                    guard Copies.isOnDevice(u) else { try? FileManager.default.startDownloadingUbiquitousItem(at: u); return .inCloud }
                    guard let raw = try? Data(contentsOf: u), let d = try? JSONDecoder.app.decode(GarageData.self, from: raw) else { return .unreadable }
                    return .holds("\(count(d.liveVehicles.count, "vehicle")) · \(count(d.visits(of: nil).count, "visit"))")
                }.value
                if Task.isCancelled { return }
                holds[u] = info
            }
        }
        .confirmationDialog("Put everything back as it was in this copy?", isPresented: Binding(get: { restoreURL != nil }, set: { if !$0 { restoreURL = nil } }), titleVisibility: .visible) {
            Button("Put back") {
                guard let u = restoreURL else { return }
                if !Copies.isOnDevice(u) {
                    // Asked of iCloud again, and the rows are read again in a moment.
                    try? FileManager.default.startDownloadingUbiquitousItem(at: u)
                    holds[u] = .inCloud; note = "This copy is still coming from iCloud. Try again in a moment."
                    Task { try? await Task.sleep(nanoseconds: 3_000_000_000); again += 1 }
                    return
                }
                note = store.restore(from: u) ? "Put back. A copy of before was kept." : "It could not be put back."
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("A copy of how it is now is kept first, so this can be undone.") }
    }
}
