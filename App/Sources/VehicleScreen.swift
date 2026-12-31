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
        return Page(tint: colour) {
            if !reader { StorageNotices() }
            HStack(spacing: 10) {
                Image(systemName: Symbols.safe(v.look.symbol, else: v.knownKind.symbol)).resizable().scaledToFit().frame(width: 52, height: 44).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(v.name).font(.title2.weight(.bold))
                    Text([v.knownKind.title, v.plate].filter { !$0.isEmpty }.joined(separator: " · ")).font(.subheadline.weight(.semibold))
                    if let km = store.data.latestKm(of: v.id) {
                        Text("\(Money.grouped(km.km)) km on \(niceDay(km.day))").font(.subheadline)
                            .accessibilityIdentifier("vehicle-km")
                    }
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Cost \(String(year))").font(.footnote.weight(.semibold))
                    Text(Money.text(Costs.total(store.data, vehicleID: v.id, year: year))).font(.headline).monospacedDigit()
                }
                .accessibilityElement(children: .combine).accessibilityIdentifier("vehicle-cost")
            }
            .foregroundStyle(Theme.on(colour))
            .padding(10)
            .background(colour, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)).paintEdge(colour)

            PartHeading(text: "Due next", colour: Theme.due, symbol: "calendar.badge.clock").padding(.top, 4).padding(.leading, 4)
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    HStack(spacing: 6) {
                        Button { nav.sheet = .editItem(row.item.id) } label: {
                            DueLine(row: row, stacked: true).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(!reader)
                        .accessibilityIdentifier("due-row-\(row.item.kind)")
                        if !reader { Button { nav.sheet = .newVisit(vehicleID: v.id, itemID: row.item.id) } label: {
                            Label("Done", systemImage: "checkmark").font(.subheadline.weight(.semibold)).labelStyle(.titleAndIcon)
                                .foregroundStyle(Theme.on(Color(hex: row.item.look.hex)))
                                .padding(.horizontal, 10).frame(minHeight: 36)
                                .background(Color(hex: row.item.look.hex), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .paintEdge(Color(hex: row.item.look.hex), 9)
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
                    .buttonStyle(FullButtonStyle(colour: Theme.due)).accessibilityIdentifier("vehicle-add-item")
            }

            if !reader || !mentions.isEmpty {
                PartHeading(text: "To mention at the next visit", colour: Theme.mentions, symbol: "text.bubble.fill").padding(.top, 4).padding(.leading, 4)
                if !mentions.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(mentions) { m in
                            Button { nav.sheet = .editMention(m.id) } label: {
                                HStack(spacing: 8) {
                                    IconBadge(symbol: Symbols.safe(m.look.symbol, else: "text.bubble.fill"), colour: Color(hex: m.look.hex), size: 32)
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
                        .buttonStyle(FullButtonStyle(colour: Theme.mentions)).accessibilityIdentifier("vehicle-add-mention")
                }
            }

            PartHeading(text: "Tyres", colour: Theme.tyres, symbol: "tire").padding(.top, 4).padding(.leading, 4)
            NavRow(symbol: "tire", colour: Theme.tyres, title: tyresTitle(v), sub: tyresSub(v), id: "vehicle-tyres") { nav.open(.tyres(v.id)) }

            let facts = v.liveFacts
            if !reader || !facts.isEmpty {
                PartHeading(text: "Vehicle card", colour: Theme.card, symbol: "list.bullet.rectangle.fill").padding(.top, 4).padding(.leading, 4)
                if facts.isEmpty {
                    NavRow(symbol: "list.bullet.rectangle.fill", colour: Theme.card, title: "Fill in the vehicle card", sub: "Tyre size, pressures, oil and more, at hand", id: "vehicle-card-empty") { nav.sheet = .card(vehicleID: v.id) }
                } else {
                    // Small tiles in their own colours, two or more beside each other.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: Theme.gap, alignment: .top)], spacing: Theme.gap) {
                        ForEach(facts) { f in
                            let c = Color(hex: f.look.hex)
                            HStack(spacing: 8) {
                                IconBadge(symbol: Symbols.safe(f.look.symbol, else: f.usualLook.symbol), colour: c, size: 36)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(f.label).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(c, scheme)).lineLimit(1).minimumScaleFactor(0.8)
                                    Text(f.value).font(.subheadline.weight(.bold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(6).frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                            .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                            .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                            .accessibilityElement(children: .combine).accessibilityIdentifier("card-line-\(f.label)")
                        }
                    }
                    .screenID("vehicle-card")
                    if !reader {
                        Button { nav.sheet = .card(vehicleID: v.id) } label: { Label("Change the card", systemImage: "pencil") }
                            .buttonStyle(FullButtonStyle(colour: Theme.card)).accessibilityIdentifier("vehicle-card-edit")
                    }
                }
            }

            PartHeading(text: "Visits", colour: Theme.visits, symbol: "clock.arrow.circlepath").padding(.top, 4).padding(.leading, 4)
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
                    .buttonStyle(MainButtonStyle(colour: Theme.visits)).accessibilityIdentifier("vehicle-add-visit")
            }
        }
        .navigationTitle(v.name)
        .inlineTitle()
        .partTint(colour)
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
        let worst = sets.map { (set: $0, verdict: Tyres.verdict($0)) }.filter { !$0.verdict.text.isEmpty }.min { $0.verdict.level < $1.verdict.level }
        // Which set it is about: the line above names the set that is on.
        if let worst { return worst.set.knownSeason.title + " tyres · " + worst.verdict.text }
        return count(sets.count, "set") + ": age, tread and where each is"
    }
}

/// One visit in a list: its kind's sign, what it was, the day and place, the cost, and a clip when a paper is kept.
struct VisitLine: View {
    var visit: Visit
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: Symbols.safe(visit.look.symbol, else: visit.usualLook.symbol), colour: Color(hex: visit.look.hex), size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(visit.title).font(.body.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                Text(([niceDay(visit.day), visit.workshop] + (visit.km.map { ["\(Money.grouped($0)) km"] } ?? [])).filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            if !visit.papers.isEmpty {
                Image(systemName: "paperclip").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink(Theme.papers, scheme))
                    .accessibilityLabel(count(visit.papers.count, "paper"))
            }
            Text(visit.cost.map(Money.text) ?? "no cost").font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(visit.cost == nil ? Color.secondary : Theme.ink(Theme.cost, scheme))
        }
        .padding(.vertical, 6).padding(.horizontal, Theme.inner)
    }
}
