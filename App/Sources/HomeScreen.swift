import SwiftUI
import GarageCore

/// The first screen: one box per vehicle with its three most urgent things and what it has cost this year.
struct HomeScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var reminding: Reminding
    @Environment(\.colorScheme) private var scheme

    private var year: Int { Int(Day.today.prefix(4)) ?? 0 }

    var body: some View {
        let vehicles = store.data.liveVehicles
        Page(maxWidth: 900, tint: Theme.hue(Paint.lightBlue)) {
            if let sent = store.reading {
                Card(wash: Theme.copy) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "eye.fill", colour: Theme.copy, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("A copy to read").font(.body.weight(.semibold))
                            Text("As it was on \(sent.formatted(date: .abbreviated, time: .shortened)).").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("home-reading")
            } else { StorageNotices() }
            if vehicles.isEmpty, store.fileState == .looking || store.fileState == .waiting {
                // A new device that has not heard from iCloud yet: never "nothing here", that would invite a second copy.
                Card {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "icloud.fill", colour: Theme.storage, size: 40)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Looking for your garage in iCloud …").font(.title3.weight(.bold))
                            Text("Your vehicles show here as soon as iCloud answers.")
                                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .accessibilityIdentifier("home-looking")
                // Still there, in a quiet colour: iCloud may never answer (no internet for days).
                Button { nav.sheet = .newVehicle } label: { Label("Add a vehicle", systemImage: "plus") }
                    .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("home-add-vehicle")
            } else if vehicles.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "car.2.fill", colour: Theme.vehicle(nil), size: 40)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Nothing in the garage yet").font(.title3.weight(.bold))
                                Text("Add a car or a motorhome. It starts with the things that come round: service, inspection, tyres, insurance and tax.")
                                    .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .accessibilityIdentifier("home-empty")
                Button { nav.sheet = .newVehicle } label: { Label("Add a vehicle", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Color(hex: Vehicle.colours[0]))).accessibilityIdentifier("home-add-vehicle")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: Theme.gap, alignment: .top)], spacing: Theme.gap) {
                    ForEach(vehicles) { v in box(v) }
                }
                if !store.isReader {
                    offer
                    Button { nav.sheet = .newVisit(vehicleID: vehicles.count == 1 ? vehicles[0].id : nil, itemID: nil) } label: { Label("Add a visit", systemImage: "plus") }
                        .buttonStyle(MainButtonStyle(colour: Theme.visits)).accessibilityIdentifier("home-add-visit")
                }
                HStack(spacing: Theme.gap) {
                    Button { nav.open(.costs) } label: { Label("Cost per year", systemImage: "chart.bar.fill") }
                        .buttonStyle(FullButtonStyle(colour: Theme.cost)).accessibilityIdentifier("home-costs")
                    Button { nav.open(.workshops) } label: { Label("Workshops", systemImage: "wrench.adjustable.fill") }
                        .buttonStyle(FullButtonStyle(colour: Theme.workshops)).accessibilityIdentifier("home-workshops")
                }
                if !store.isReader {
                    Button { nav.sheet = .newVehicle } label: { Label("Add a vehicle", systemImage: "plus") }
                        .buttonStyle(FullButtonStyle(colour: Theme.hue(Paint.orange))).accessibilityIdentifier("home-add-vehicle")
                }
            }
        }
        .navigationTitle("Garage")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { nav.open(.settings) } label: { Label("Settings", systemImage: "gearshape") }
                    .accessibilityIdentifier("home-settings")
            }
        }
        .screenID("home-screen")
    }

    /// One vehicle: its name, its cost this year, its three most urgent things.
    private func box(_ v: Vehicle) -> some View {
        let colour = Theme.vehicle(v)
        let rows = Due.rows(store.data, vehicleID: v.id).filter { $0.state.level != .none }
        let cost = Costs.total(store.data, vehicleID: v.id, year: year)
        return Button { nav.open(.vehicle(v.id)) } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: Symbols.safe(v.look.symbol, else: v.knownKind.symbol)).resizable().scaledToFit().frame(width: 38, height: 32).accessibilityHidden(true)
                    Text(v.name).font(.title2.weight(.bold)).lineLimit(1)
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Cost \(String(year))").font(.footnote.weight(.semibold))
                        Text(Money.text(cost)).font(.headline).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("home-cost-\(v.id)")
                    Image(systemName: "chevron.right").font(.headline)
                }
                .foregroundStyle(Theme.on(colour))
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(colour)
                VStack(alignment: .leading, spacing: 4) {
                    if rows.isEmpty {
                        Text(store.isReader ? "Nothing has a date yet." : "Nothing has a date yet. Open it to set the dates.").font(.subheadline)
                            .padding(.vertical, 4).accessibilityIdentifier("home-nodates-\(v.id)")
                    }
                    ForEach(rows.prefix(3)) { row in
                        DueLine(row: row)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("home-due-\(v.id)-\(row.item.kind)")
                    }
                }
                .padding(Theme.inner)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.wash(colour, scheme)).background(Theme.cardBack)
            .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)).paintEdge(colour)
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-vehicle-\(v.id)")
    }

    /// Once, on an iPhone: the offer to switch notices on, as soon as something has a date.
    @ViewBuilder private var offer: some View {
        if Device.word == "iPhone", !reminding.noticesOn, !reminding.offerClosed, store.data.items.contains(where: { !$0.isRemoved && $0.dueDay != nil }) {
            Card(wash: Theme.reminders) {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "bell.fill", colour: Theme.reminders, size: 34)
                        Text("Get a notice on this iPhone 30 days and 7 days before a date?").font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: Theme.gap) {
                        Button { reminding.closeOffer() } label: { Text("Not now") }
                            .buttonStyle(TintButtonStyle(colour: Theme.reminders)).accessibilityIdentifier("home-notices-no")
                        Button { Task { await reminding.setNotices(true) } } label: { Text("Switch on") }
                            .buttonStyle(FullButtonStyle(colour: Theme.reminders)).accessibilityIdentifier("home-notices-yes")
                    }
                    if let problem = reminding.problem { Text(problem).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                }
            }
            .accessibilityIdentifier("home-notices-offer")
        }
    }
}

/// One due thing in a line: its icon in its own colour, its name, and how it stands.
struct DueLine: View {
    var row: Due.Row
    /// The state under the name (where a button stands beside it).
    var stacked = false
    var body: some View {
        // Beside each other where both fit in full, else the state under the name.
        if stacked { line(stacked: true) } else { ViewThatFits(in: .horizontal) { line(stacked: false); line(stacked: true) } }
    }
    private func line(stacked: Bool) -> some View {
        let look = row.item.look
        let colour = Color(hex: look.hex)
        return HStack(spacing: 8) {
            IconBadge(symbol: Symbols.safe(look.symbol, else: row.item.usualLook.symbol), colour: colour, size: 34)
            if stacked {
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.item.title).font(.body.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                    StatePill(state: (row.state.text, row.state.level), colour: colour)
                }
                Spacer(minLength: 0)
            } else {
                Text(row.item.title).font(.body.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                Spacer(minLength: 4)
                StatePill(state: (row.state.text, row.state.level), colour: colour)
            }
        }
    }
}

/// What needs saying about saving and iCloud, on top of a page; nothing when all is well.
struct StorageNotices: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        if let line = store.localProblem { NoticeCard(text: line, alarm: true, id: "notice-local") }
        if let line = store.saveProblem { NoticeCard(text: "Not sent to iCloud yet: \(line) It is saved on this \(Device.word).", alarm: true, id: "notice-save") }
        if store.ownCopyUnreadable { NoticeCard(text: "What this \(Device.word) kept for itself could not be read and was set aside. What was typed without iCloud may be missing.", alarm: true, id: "notice-own") }
        if let line = store.storageNotice {
            NoticeCard(text: line, alarm: store.fileState == .damaged, id: "notice-storage")
            if store.fileState == .looking {
                Button { store.startWithoutWaiting() } label: { Text("Start without waiting") }
                    .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("notice-start")
            }
            if store.fileState == .damaged {
                Button { store.keepThisDevice() } label: { Text("Go on with what this \(Device.word) has") }
                    .buttonStyle(TintButtonStyle(colour: Theme.storage)).accessibilityIdentifier("notice-keep")
            }
        }
    }
}
