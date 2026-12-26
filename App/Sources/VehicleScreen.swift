import SwiftUI
import GarageCore

/// One vehicle: what is due next (each with Done), its tyres, and every visit, the newest first.
struct VehicleScreen: View {
    let vehicleID: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let v = store.data.vehicle(vehicleID) { page(v) } else {
            Page { Card { Text("This vehicle is no longer here.").font(.body).foregroundStyle(.secondary) } }
                .navigationTitle("Vehicle").inlineTitle()
        }
    }

    private func page(_ v: Vehicle) -> some View {
        let colour = Theme.vehicle(v)
        let rows = Due.rows(store.data, vehicleID: v.id)
        let visits = store.data.visits(of: v.id)
        let year = Int(Day.today.prefix(4)) ?? 0
        let reader = store.isReader
        let mentions = store.data.mentions(of: v.id)
        return Page {
            if !reader { StorageNotices() }
            Card(wash: colour) {
                HStack(spacing: 8) {
                    IconBadge(symbol: v.knownKind.symbol, colour: colour, size: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(v.name).font(.title3.weight(.bold))
                        Text([v.knownKind.title, v.plate].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
                        if let km = store.data.latestKm(of: v.id) {
                            Text("\(Money.grouped(km.km)) km on \(niceDay(km.day))").font(.subheadline).foregroundStyle(.secondary)
                                .accessibilityIdentifier("vehicle-km")
                        }
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Cost \(String(year))").font(.footnote).foregroundStyle(.secondary)
                        Text(Money.text(Costs.total(store.data, vehicleID: v.id, year: year))).font(.subheadline.weight(.semibold)).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine).accessibilityIdentifier("vehicle-cost")
                }
            }

            PartHeading(text: "Due next", colour: Theme.due).padding(.top, 4).padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    HStack(spacing: 6) {
                        Button { nav.sheet = .editItem(row.item.id) } label: {
                            DueLine(row: row, colour: colour).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(!reader)
                        .accessibilityIdentifier("due-row-\(row.item.kind)")
                        if !reader { Button { nav.sheet = .newVisit(vehicleID: v.id, itemID: row.item.id) } label: {
                            Label("Done", systemImage: "checkmark").font(.subheadline.weight(.semibold)).labelStyle(.titleAndIcon)
                                .foregroundStyle(Theme.ink(colour, scheme))
                                .padding(.horizontal, 10).frame(minHeight: 36)
                                .background(Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("due-done-\(row.item.kind)") }
                    }
                    .padding(.vertical, 5).padding(.horizontal, Theme.inner)
                    if row.id != rows.last?.id { Divider().padding(.leading, 44) }
                }
                if rows.isEmpty {
                    Text("Nothing to keep track of.").font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(Theme.inner)
                }
            }
            .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .screenID("vehicle-due")
            if !reader {
                Text("Tap a row to set its date and how often it comes round. Done writes the visit and sets the next date.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 4).fixedSize(horizontal: false, vertical: true)
                Button { nav.sheet = .newItem(vehicleID: v.id) } label: { Label("Add something else to keep track of", systemImage: "plus") }
                    .buttonStyle(TintButtonStyle(colour: Theme.due)).accessibilityIdentifier("vehicle-add-item")
            }

            if !reader || !mentions.isEmpty {
                PartHeading(text: "To mention at the next visit", colour: Theme.due).padding(.top, 4).padding(.leading, 4)
                if !mentions.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(mentions) { m in
                            Button { nav.sheet = .editMention(m.id) } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "text.bubble.fill").font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.ink(Theme.due, scheme))
                                        .frame(width: 28).accessibilityHidden(true)
                                    Text(m.text).font(.body).foregroundStyle(.primary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 7).padding(.horizontal, Theme.inner).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).allowsHitTesting(!reader)
                            .accessibilityIdentifier("mention-row-\(m.id)")
                            if m.id != mentions.last?.id { Divider().padding(.leading, 44) }
                        }
                    }
                    .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .screenID("vehicle-mentions")
                }
                if !reader {
                    Button { nav.sheet = .newMention(vehicleID: v.id) } label: { Label("Add something to mention", systemImage: "plus") }
                        .buttonStyle(TintButtonStyle(colour: Theme.due)).accessibilityIdentifier("vehicle-add-mention")
                }
            }

            PartHeading(text: "Tyres", colour: Theme.tyres).padding(.top, 4).padding(.leading, 4)
            NavRow(symbol: "tire", colour: Theme.tyres, title: tyresTitle(v), sub: tyresSub(v), id: "vehicle-tyres") { nav.open(.tyres(v.id)) }

            let facts = v.liveFacts
            if !reader || !facts.isEmpty {
                PartHeading(text: "Vehicle card", colour: colour).padding(.top, 4).padding(.leading, 4)
                if facts.isEmpty {
                    NavRow(symbol: "list.bullet.rectangle.fill", colour: colour, title: "Fill in the vehicle card", sub: "Tyre size, pressures, oil and more, at hand", id: "vehicle-card-empty") { nav.sheet = .card(vehicleID: v.id) }
                } else {
                    VStack(spacing: 0) {
                        ForEach(facts) { f in
                            HStack(alignment: .firstTextBaseline) {
                                Text(f.label).font(.body).foregroundStyle(.secondary)
                                Spacer(minLength: 8)
                                Text(f.value).font(.body.weight(.semibold)).multilineTextAlignment(.trailing).textSelection(.enabled)
                            }
                            .padding(.vertical, 6).padding(.horizontal, Theme.inner)
                            .accessibilityElement(children: .combine).accessibilityIdentifier("card-line-\(f.label)")
                            if f.id != facts.last?.id { Divider().padding(.leading, Theme.inner) }
                        }
                    }
                    .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .screenID("vehicle-card")
                    if !reader {
                        Button { nav.sheet = .card(vehicleID: v.id) } label: { Label("Change the card", systemImage: "pencil") }
                            .buttonStyle(TintButtonStyle(colour: colour)).accessibilityIdentifier("vehicle-card-edit")
                    }
                }
            }

            PartHeading(text: "Visits", colour: colour).padding(.top, 4).padding(.leading, 4)
            if visits.isEmpty {
                Card { Text(reader ? "No visits yet." : "No visits yet. A visit is anything done to \(v.name): a service, a repair, an inspection, a bill paid.").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    .accessibilityIdentifier("vehicle-no-visits")
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(visits) { visit in
                        Button { nav.sheet = .editVisit(visit.id) } label: { VisitLine(visit: visit).contentShape(Rectangle()) }
                            .buttonStyle(.plain).allowsHitTesting(!reader)
                            .accessibilityIdentifier("visit-row-\(visit.id)")
                        if visit.id != visits.last?.id { Divider().padding(.leading, 50) }
                    }
                }
                .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .screenID("vehicle-visits")
            }
            if !reader {
                Button { nav.sheet = .newVisit(vehicleID: v.id, itemID: nil) } label: { Label("Add a visit", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: colour)).accessibilityIdentifier("vehicle-add-visit")
            }
        }
        .navigationTitle(v.name)
        .inlineTitle()
        .tint(colour)
        .toolbar {
            if !reader {
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit") { nav.sheet = .editVehicle(v.id) }.accessibilityIdentifier("vehicle-edit")
                }
            }
        }
        .screenID("vehicle-screen")
    }

    private func tyresTitle(_ v: Vehicle) -> String {
        let sets = store.data.tyreSets(of: v.id)
        if let on = sets.first(where: \.isOn) { return on.knownSeason.title + " tyres on now" }
        return sets.isEmpty ? "No tyres yet" : count(sets.count, "set") + " of tyres"
    }
    private func tyresSub(_ v: Vehicle) -> String {
        let sets = store.data.tyreSets(of: v.id)
        if sets.isEmpty { return store.isReader ? "None written down" : "Add the sets, their age and their tread" }
        let worst = sets.map { Tyres.verdict($0) }.filter { !$0.text.isEmpty }.min { $0.level < $1.level }
        return worst?.text ?? count(sets.count, "set") + ": age, tread and where each is"
    }
}

/// One visit in a list: its kind's sign, what it was, the day and place, the cost, and a clip when a paper is kept.
struct VisitLine: View {
    var visit: Visit
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: visit.knownKind.symbol, colour: Color(hex: visit.knownKind.hex), size: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text(visit.title).font(.body).foregroundStyle(.primary).lineLimit(1)
                Text(([niceDay(visit.day), visit.workshop] + (visit.km.map { ["\(Money.grouped($0)) km"] } ?? [])).filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 6)
            if !visit.papers.isEmpty {
                Image(systemName: "paperclip").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink(Theme.papers, scheme))
                    .accessibilityLabel(count(visit.papers.count, "paper"))
            }
            Text(visit.cost.map(Money.text) ?? "no cost").font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(visit.cost == nil ? Color.secondary : Color.primary)
        }
        .padding(.vertical, 6).padding(.horizontal, Theme.inner)
    }
}
