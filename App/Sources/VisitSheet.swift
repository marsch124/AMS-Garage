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

    private var item: Item? { itemID.flatMap { store.data.item($0) } }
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
            Page {
                let vehicles = store.data.liveVehicles
                if visitID == nil, itemID == nil, vehicles.count > 1 {
                    HStack(spacing: Theme.gap) {
                        ForEach(vehicles) { v in
                            ChoiceButton(title: v.name, symbol: v.knownKind.symbol, chosen: vehicle == v.id, colour: Theme.vehicle(v), id: "visit-vehicle-\(v.id)") { vehicle = v.id }
                        }
                    }
                } else if let v = store.data.vehicle(vehicle) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: v.knownKind.symbol, colour: colour, size: 30)
                        Text(v.name).font(.headline).foregroundStyle(Theme.ink(colour, scheme))
                    }
                    .padding(.leading, 4)
                }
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
                            Divider()
                        }
                        field("What was done", text: $what, prompt: item?.title ?? kind.title, id: "visit-what")
                        Divider()
                        DatePicker("Day", selection: $day, in: ...Date(), displayedComponents: .date).accessibilityIdentifier("visit-day")
                        Divider()
                        HStack {
                            Text("Cost in kr")
                            TextField("0", text: $cost).multilineTextAlignment(.trailing).numberPad(decimal: true).macField().accessibilityIdentifier("visit-cost")
                        }
                    }
                }
                if let item {
                    Card(wash: Theme.due) {
                        VStack(alignment: .leading, spacing: 4) {
                            DatePicker("Next \(item.title.lowercased()) due", selection: Binding(get: { next }, set: { next = $0; nextTouched = true }), displayedComponents: .date)
                                .font(.body.weight(.semibold)).accessibilityIdentifier("visit-next")
                            Text(rhythm(item)).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if let off = setComingOff {
                        Card(wash: Theme.tyres) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Tread of the \(off.knownSeason.title.lowercased()) tyres coming off, mm")
                                    TextField("—", text: $tread).multilineTextAlignment(.trailing).numberPad(decimal: true).macField().frame(maxWidth: 80).accessibilityIdentifier("visit-tread")
                                }
                                Text("Leave it empty if you did not measure.").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                PartHeading(text: "If you want", colour: colour).padding(.top, 4).padding(.leading, 4)
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        HStack {
                            Text("Km reading")
                            TextField("—", text: $km).multilineTextAlignment(.trailing).numberPad().macField().accessibilityIdentifier("visit-km")
                        }
                        Divider()
                        field("Workshop", text: $workshop, prompt: "Where", id: "visit-workshop")
                        Divider()
                        TextField("Note", text: $note, axis: .vertical).lineLimit(2...6).macField().accessibilityIdentifier("visit-note")
                    }
                }
                PartHeading(text: "Invoice or paper", colour: Theme.papers).padding(.top, 4).padding(.leading, 4)
                Card { PapersEditor(papers: $papers, added: $added, busy: $keeping) }
                if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).padding(.leading, 4)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("visit-problem")
                }
                Button { save() } label: { Label(item == nil ? "Save visit" : "Done", systemImage: "checkmark") }
                    .buttonStyle(MainButtonStyle(colour: colour)).disabled(keeping).accessibilityIdentifier("visit-save-bottom")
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
        .tint(colour)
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

    private func field(_ title: String, text: Binding<String>, prompt: String, id: String) -> some View {
        HStack {
            Text(title)
            TextField(prompt, text: text).multilineTextAlignment(.trailing).macField().accessibilityIdentifier(id)
        }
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
            km = v.km.map(String.init) ?? ""; workshop = v.workshop; note = v.note; papers = v.papers
        } else {
            vehicle = item?.vehicleID ?? vehicleID ?? store.data.liveVehicles.first?.id ?? ""
            if let item { kind = item.knownKind.cost; what = item.title }
            setNext()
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
        var v = original ?? Visit(vehicleID: vehicle, day: Day.text(day), kind: kind)
        v.vehicleID = vehicle; v.day = Day.text(day); v.kind = kind.rawValue
        v.what = what.trimmingCharacters(in: .whitespacesAndNewlines); v.cost = amount; v.km = reading
        v.workshop = workshop.trimmingCharacters(in: .whitespacesAndNewlines); v.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        v.papers = papers
        if original == nil { v.itemID = item?.id }
        // The tread of the set coming off is written before the change swaps the sets.
        if let mm, var off = setComingOff {
            off.treadMm = mm; off.treadDay = v.day
            guard store.saveTyreSet(off) else { return }
        }
        if store.saveVisit(v, ticking: original == nil ? item?.id : nil, nextDay: item == nil ? nil : Day.text(next)) {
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
