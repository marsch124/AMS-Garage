import SwiftUI
import GarageCore

/// A visit: new, changed, or — opened from "Done" on a due item — the visit that ticks that item off and sets
/// its next date. Cancel and Save.
struct VisitSheet: View {
    let visitID: String?
    let vehicleID: String?
    let itemID: String?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var ready = false
    @State private var original: Visit?
    @State private var vehicle = ""
    @State private var kind = CostKind.service
    @State private var what = ""
    @State private var day = Date()
    @State private var cost = ""
    @State private var km = ""
    @State private var workshop = ""
    @State private var note = ""
    @State private var papers: [Paper] = []
    @State private var added: [String] = []
    @State private var keeping = false
    /// "Done": the next due day, and whether he changed it by hand (then the rule no longer moves it).
    @State private var next = Date()
    @State private var nextTouched = false
    /// "Done" on a tyre change: the tread of the set that comes off.
    @State private var tread = ""
    @State private var problem: String?
    @State private var removing = false
    /// What was read from a paper just added: shown, and filled in only when he says so.
    @State private var found: Invoice.Found?
    /// He chose to type a workshop that is not in the list.
    @State private var typingShop = false
    /// Chosen by hand; the rest is the usual one.
    @State private var own = OwnLook()
    /// The things to mention that he ticked as said at this visit.
    @State private var said: Set<String> = []

    private var mentions: [Mention] { visitID == nil ? store.data.mentions(of: vehicle) : [] }
    private var shops: [String] { Garage.workshopRows(store.data).map(\.name) }

    private var item: Item? { itemID.flatMap { store.data.item($0) } }
    private var usual: Look { kind.look }
    private var look: Look { own.look(over: usual) }
    private var colour: Color { Theme.vehicle(store.data.vehicle(vehicle)) }
    private var title: String { visitID != nil ? "Visit" : item.map { "Done: \($0.title)" } ?? "New visit" }
    private var kinds: [CostKind] {
        let motorhome = store.data.vehicle(vehicle)?.knownKind == .motorhome
        return CostKind.allCases.filter { !$0.motorhomeOnly || motorhome || $0 == kind }
    }
    /// The set on the vehicle now, when this is the "Done" of a tyre change that takes it off.
    private var setComingOff: TyreSet? {
        guard let item, [.winterTyres, .summerTyres].contains(item.knownKind) else { return nil }
        let to: TyreSeason = item.knownKind == .winterTyres ? .winter : .summer
        let sets = store.data.tyreSets(of: item.vehicleID)
        guard sets.contains(where: { $0.knownSeason == to }) else { return nil }
        return sets.first { $0.isOn && $0.knownSeason != to }
    }

    var body: some View {
        NavigationStack {
            Page(tint: colour) {
                let vehicles = store.data.liveVehicles
                if visitID == nil, itemID == nil, vehicles.count > 1 {
                    HStack(spacing: Theme.gap) {
                        ForEach(vehicles) { v in
                            ChoiceButton(title: v.name, symbol: Symbols.safe(v.look.symbol, else: v.knownKind.symbol), chosen: vehicle == v.id, colour: Theme.vehicle(v), id: "visit-vehicle-\(v.id)") { vehicle = v.id }
                        }
                    }
                } else if let v = store.data.vehicle(vehicle) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: Symbols.safe(v.look.symbol, else: v.knownKind.symbol), colour: colour, size: 34)
                        Text(v.name).font(.headline).foregroundStyle(Theme.ink(colour, scheme))
                    }
                    .padding(.leading, 4)
                }
                LookButton(look: Binding(get: { own.look(over: usual) }, set: { own = OwnLook($0, over: usual) }), usual: usual, id: "visit-look")
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        if item == nil {
                            HStack(spacing: 8) {
                                IconBadge(symbol: kind.symbol, colour: Color(hex: kind.hex), size: 34)
                                Picker("What kind", selection: $kind) {
                                    ForEach(kinds) { Text($0.title).tag($0) }
                                }
                                .accessibilityIdentifier("visit-kind")
                            }
                        }
                        field("What was done", text: $what, prompt: item?.title ?? kind.title, id: "visit-what", symbol: "text.alignleft", hue: Paint.orange)
                        FieldRow(title: "", symbol: "calendar", colour: Theme.hue(Paint.gold)) { DatePicker("Day", selection: $day, in: ...Date(), displayedComponents: .date).accessibilityIdentifier("visit-day") }
                        FieldRow(title: "Cost in kr", symbol: "banknote.fill", colour: Theme.cost) {
                            TextField("0", text: $cost).multilineTextAlignment(.trailing).numberPad(decimal: true).macField().accessibilityIdentifier("visit-cost")
                        }
                    }
                }
                if let item {
                    Card(wash: Theme.due) {
                        VStack(alignment: .leading, spacing: 4) {
                            FieldRow(title: "", symbol: "calendar.badge.clock", colour: Theme.due) { DatePicker("Next \(item.title.lowercased()) due", selection: Binding(get: { next }, set: { next = $0; nextTouched = true }), displayedComponents: .date)
                                .font(.body.weight(.semibold)).accessibilityIdentifier("visit-next") }
                            Text(rhythm(item)).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if let off = setComingOff {
                        Card(wash: Theme.tyres) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    IconBadge(symbol: "ruler.fill", colour: Theme.tyres, size: 32)
                                    Text("Tread of the \(off.knownSeason.title.lowercased()) tyres coming off, mm")
                                    TextField("—", text: $tread).multilineTextAlignment(.trailing).numberPad(decimal: true).macField().frame(maxWidth: 80).accessibilityIdentifier("visit-tread")
                                }
                                Text("Leave it empty if you did not measure.").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                PartHeading(text: "If you want", colour: Theme.hue(Paint.steelBlue), symbol: "plus.circle.fill").padding(.top, 4).padding(.leading, 4)
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        FieldRow(title: "Km reading", symbol: "road.lanes", colour: Theme.hue(Paint.sageGreen)) {
                            TextField("—", text: $km).multilineTextAlignment(.trailing).numberPad().macField().accessibilityIdentifier("visit-km")
                        }
                        if shops.isEmpty || typingShop {
                            field("Workshop", text: $workshop, prompt: "Where", id: "visit-workshop", symbol: "wrench.adjustable.fill", hue: Paint.lightBlue)
                        } else {
                            FieldRow(title: "Workshop", symbol: "wrench.adjustable.fill", colour: Theme.workshops) {
                                Menu {
                                    ForEach(shops, id: \.self) { name in Button(name) { workshop = name } }
                                    Divider()
                                    Button("Another workshop …") { workshop = ""; typingShop = true }
                                    if !workshop.isEmpty { Button("None") { workshop = "" } }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(workshop.isEmpty ? "Choose" : workshop).lineLimit(1)
                                        Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold))
                                    }
                                    .foregroundStyle(Theme.ink(colour, scheme))
                                }
                                .menuIndicator(.hidden).buttonStyle(.plain)
                                .accessibilityIdentifier("visit-workshop-menu")
                            }
                        }
                        FieldRow(title: "", symbol: "square.and.pencil", colour: Theme.hue(Paint.gold)) { TextField("Note", text: $note, axis: .vertical).lineLimit(2...6).macField().accessibilityIdentifier("visit-note") }
                    }
                }
                PartHeading(text: "Invoice or paper", colour: Theme.papers, symbol: "doc.text.fill").padding(.top, 4).padding(.leading, 4)
                Card { PapersEditor(papers: $papers, added: $added, busy: $keeping, onRead: { found = $0 }) }
                if let found {
                    Card(wash: Theme.papers) {
                        VStack(alignment: .leading, spacing: Theme.gap) {
                            HStack(spacing: 8) {
                                IconBadge(symbol: "text.viewfinder", colour: Theme.papers, size: 34)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("Read from the paper").font(.body.weight(.semibold))
                                    Text(foundLine(found)).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                                        .accessibilityIdentifier("visit-found-line")
                                }
                            }
                            Text("Check it against the paper. Fill in puts it into the visit; you can still change it.")
                                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: Theme.gap) {
                                Button { self.found = nil } label: { Text("Not right") }
                                    .buttonStyle(TintButtonStyle(colour: Theme.papers)).accessibilityIdentifier("visit-found-no")
                                Button { fill(found) } label: { Text("Fill in") }
                                    .buttonStyle(FullButtonStyle(colour: Theme.papers)).accessibilityIdentifier("visit-found-fill")
                            }
                        }
                    }
                    .screenID("visit-found")
                }
                if !mentions.isEmpty {
                    PartHeading(text: "To mention at this visit", colour: Theme.mentions, symbol: "text.bubble.fill").padding(.top, 4).padding(.leading, 4)
                    VStack(spacing: 0) {
                        ForEach(mentions) { m in
                            Button { if said.contains(m.id) { said.remove(m.id) } else { said.insert(m.id) } } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: said.contains(m.id) ? "checkmark.circle.fill" : "circle").font(.system(size: 26, weight: .semibold))
                                        .foregroundStyle(Theme.ink(Theme.mentions, scheme)).frame(width: 32)
                                    IconBadge(symbol: Symbols.safe(m.look.symbol, else: m.usualLook.symbol), colour: Color(hex: m.look.hex), size: 32)
                                    Text(m.text).font(.body).foregroundStyle(.primary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 7).padding(.horizontal, Theme.inner).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("visit-mention-\(m.id)")
                            .accessibilityAddTraits(said.contains(m.id) ? .isSelected : [])
                            if m.id != mentions.last?.id { Divider().padding(.leading, 44) }
                        }
                    }
                    .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    Text("Tick what you mentioned. It leaves the list when you save.")
                        .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
                }
                if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).padding(.leading, 4)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("visit-problem")
                }
                Button { save() } label: { Label(item == nil ? "Save visit" : "Done", systemImage: "checkmark") }
                    .buttonStyle(MainButtonStyle(colour: Theme.visits)).disabled(keeping).accessibilityIdentifier("visit-save-bottom")
                if visitID != nil {
                    Button { removing = true } label: { Text("Remove this visit").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).frame(maxWidth: .infinity, minHeight: 40) }
                        .buttonStyle(.plain).accessibilityIdentifier("visit-remove")
                }
            }
            .screenID("visit-sheet")
            .navigationTitle(title)
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { cancel() }.keyboardShortcut(.cancelAction).disabled(keeping).accessibilityIdentifier("visit-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).disabled(keeping).accessibilityIdentifier("visit-save")
                }
            }
        }
        .partTint(colour)
        .macSheet(height: 700)
        .notSavedAlert()
        .interactiveDismissDisabled(!added.isEmpty || keeping)
        .onAppear(perform: load)
        .onChange(of: day) { _, _ in setNext() }
        .confirmationDialog("Remove this visit?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if let id = visitID, store.removeVisit(id) { dismiss() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let id = original?.itemID, let it = store.data.item(id), !it.isRemoved {
                Text("Its cost no longer counts in the year. The next date of \(it.title) stays as it is: check it afterwards.")
            } else { Text("Its cost no longer counts in the year.") }
        }
    }

    private func field(_ title: String, text: Binding<String>, prompt: String, id: String, symbol: String, hue: Int) -> some View {
        FieldRow(title: title, symbol: symbol, colour: Theme.hue(hue)) {
            TextField(prompt, text: text).multilineTextAlignment(.trailing).macField().accessibilityIdentifier(id)
        }
    }

    private func foundLine(_ f: Invoice.Found) -> String {
        var parts: [String] = []
        if let d = f.day { parts.append("Day " + niceDay(d)) }
        if let c = f.cost { parts.append("Cost " + Money.text(c)) }
        if let w = f.workshop { parts.append("Workshop " + w) }
        return parts.joined(separator: " · ")
    }

    private func fill(_ f: Invoice.Found) {
        if let d = f.day.flatMap({ Day.date($0) }) { day = d }
        if let c = f.cost { cost = Money.text(c).replacingOccurrences(of: " kr", with: "") }
        if let w = f.workshop { workshop = w }
        found = nil
    }

    private func rhythm(_ item: Item) -> String {
        let every = "every \(count(item.everyMonths, "month"))"
        if item.knownKind.endsItsMonth { return "Set by its rhythm: the last day of the month, \(count(item.everyMonths, "month")) after this one. Change it if the paper says otherwise." }
        if item.knownKind.keepsItsDay { return "Set by its rhythm: the same day, \(every). Change it if you like." }
        return "Set by its rhythm: \(every) from the day it was done. Change it if you like."
    }

    private func load() {
        guard !ready else { return }
        ready = true
        if let id = visitID, let v = store.data.visit(id) {
            original = v
            vehicle = v.vehicleID; kind = v.knownKind; what = v.what; day = Day.date(v.day) ?? Date()
            cost = v.cost.map { Money.text($0).replacingOccurrences(of: " kr", with: "") } ?? ""
            km = v.km.map(String.init) ?? ""; workshop = v.workshop; note = v.note; papers = v.papers; own = OwnLook(of: v)
        } else {
            vehicle = item?.vehicleID ?? vehicleID ?? store.data.liveVehicles.first?.id ?? ""
            if let item {
                kind = item.knownKind.cost; what = item.title
                own = OwnLook(of: item)     // the look he gave the due thing goes along
            }
            setNext()
            // Pictures and screen tests: what a read invoice looks like (invented).
            if store.isTestRun, ProcessInfo.processInfo.arguments.contains("-foundInvoice") {
                found = Invoice.Found(day: Day.adding(Day.today, days: -3), cost: 3450, workshop: "North Garage")
            }
        }
    }

    private func setNext() {
        guard let item, !nextTouched, let d = Due.next(kind: item.knownKind, months: item.everyMonths, doneDay: Day.text(day), previousDue: item.dueDay).flatMap({ Day.date($0) }) else { return }
        next = d
    }

    private func cancel() {
        store.removePaperFiles(added)
        dismiss()
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        guard store.data.vehicle(vehicle) != nil else { problem = "Choose the vehicle first."; return }
        let typedCost = cost.trimmingCharacters(in: .whitespaces), typedKm = km.trimmingCharacters(in: .whitespaces), typedTread = tread.trimmingCharacters(in: .whitespaces)
        let amount = Money.parse(typedCost), reading = Money.parseKm(typedKm)
        if !typedCost.isEmpty, amount == nil { problem = "Type the cost as a number, like 1 250 or 1249,50."; return }
        if !typedKm.isEmpty, reading == nil { problem = "Type the km reading as a whole number, like 142 000."; return }
        let mm = Double(typedTread.replacingOccurrences(of: ",", with: "."))
        if !typedTread.isEmpty, mm.map({ !TyreSet.tread.contains($0) }) ?? true { problem = "Tread must be between 0 and 20 mm."; return }
        var v = original.flatMap { store.data.visit($0.id) } ?? original ?? Visit(vehicleID: vehicle, day: Day.text(day), kind: kind)
        v.vehicleID = vehicle; v.day = Day.text(day); v.kind = kind.rawValue
        v.what = what.trimmingCharacters(in: .whitespacesAndNewlines); v.cost = amount; v.km = reading
        v.workshop = workshop.trimmingCharacters(in: .whitespacesAndNewlines); v.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        v.papers = papers
        v.setLook(original.map { own.keeping(OwnLook(of: v), unlessChangedFrom: OwnLook(of: $0)) } ?? own)
        if original == nil { v.itemID = item?.id }
        // The tread of the set coming off is written before the change swaps the sets.
        if let mm, var off = setComingOff {
            off.treadMm = mm; off.treadDay = v.day
            guard store.saveTyreSet(off) else { return }
        }
        let mentioned = mentions.map(\.id).filter(said.contains)
        if store.saveVisit(v, ticking: original == nil ? item?.id : nil, nextDay: item == nil ? nil : Day.text(next), mentioned: mentioned) {
            // Added on this page and taken off again before Save: its file goes.
            store.removePaperFiles(added.filter { f in !papers.contains { $0.file == f } })
            added = []
            dismiss()
        }
    }
}

extension View {
    /// A text field on the Mac gets its border (a bare one cannot be seen there).
    func macField() -> some View {
        #if os(macOS)
        return textFieldStyle(.roundedBorder)
        #else
        return self
        #endif
    }
}
