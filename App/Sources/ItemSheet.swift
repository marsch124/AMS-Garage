import SwiftUI
import GarageCore

/// Something that comes round again: its date, and how often. Cancel and Save.
struct ItemSheet: View {
    let itemID: String?
    let vehicleID: String?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var ready = false
    @State private var original: Item?
    @State private var vehicle = ""
    @State private var kind = ItemKind.other
    @State private var name = ""
    @State private var hasDate = false
    @State private var due = Date()
    @State private var months = 12
    @State private var byKm = false
    @State private var everyKm = ""
    @State private var dueKm = ""
    @State private var note = ""
    /// Chosen by hand; the rest is the usual one.
    @State private var own = OwnLook()
    @State private var problem: String?
    @State private var removing = false

    /// One new record for as long as the form is open: its usual colour does not change while typing.
    @State private var draft = Item(vehicleID: "", kind: .other)
    private var usual: Look { var i = original ?? draft; i.kind = kind.rawValue; return i.usualLook }
    private var look: Look { own.look(over: usual) }
    private var colour: Color { Color(hex: look.hex) }
    private var kinds: [ItemKind] {
        let motorhome = store.data.vehicle(vehicle)?.knownKind == .motorhome
        return ItemKind.allCases.filter { !$0.cost.motorhomeOnly || motorhome }
    }
    private var after: String {
        if kind.endsItsMonth { return "After Done, the next date is the last day of the month, \(count(months, "month")) later." }
        if kind.keepsItsDay { return "After Done, the next one keeps this day, \(count(months, "month")) on." }
        return "After Done, the next date is \(count(months, "month")) after the day it was done."
    }

    var body: some View {
        NavigationStack {
            Page(tint: colour) {
                if let v = store.data.vehicle(vehicle) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: Symbols.safe(v.look.symbol, else: v.knownKind.symbol), colour: Theme.vehicle(v), size: 34)
                        Text(v.name).font(.headline).foregroundStyle(Theme.ink(Theme.vehicle(v), scheme))
                    }
                    .padding(.leading, 4)
                }
                LookButton(look: Binding(get: { own.look(over: usual) }, set: { own = OwnLook($0, over: usual) }), usual: usual, id: "item-look")
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: kind.symbol, colour: Color(hex: kind.look.hex), size: 34)
                            if original == nil {
                                Picker("What", selection: $kind) { ForEach(kinds) { Text($0.title).tag($0) } }
                                    .accessibilityIdentifier("item-kind")
                            } else {
                                Text(kind.title).font(.body.weight(.semibold))
                                Spacer(minLength: 0)
                            }
                        }
                        if kind == .other {
                            FieldRow(title: "Its name", symbol: "textformat", colour: Theme.hue(Paint.orange)) {
                                TextField("What is it", text: $name).multilineTextAlignment(.trailing).macField().accessibilityIdentifier("item-name")
                            }
                        }
                    }
                }
                Card(wash: colour) {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        FieldRow(title: "", symbol: "calendar", colour: Theme.hue(Paint.gold)) { Toggle("It has a date", isOn: $hasDate).font(.body.weight(.semibold)).accessibilityIdentifier("item-has-date") }
                        if hasDate {
                            FieldRow(title: "", symbol: "calendar.badge.clock", colour: Theme.due) { DatePicker(kind.endsItsMonth ? "Due by" : "Due on", selection: $due, displayedComponents: .date).accessibilityIdentifier("item-due") }
                        } else {
                            Text("Without a date it waits at the end of the list. \"Done\" gives it one.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 4) {
                        FieldRow(title: "", symbol: "repeat", colour: Theme.hue(Paint.steelBlue)) { Stepper(value: $months, in: Item.months) {
                            Text("Every \(count(months, "month"))").font(.body.weight(.semibold)).accessibilityIdentifier("item-months")
                        }
                        .accessibilityIdentifier("item-months-stepper") }
                        Text(after).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if kind == .service || kind == .other {
                    Card {
                        VStack(alignment: .leading, spacing: Theme.gap) {
                            FieldRow(title: "", symbol: "road.lanes", colour: Theme.hue(Paint.green)) { Toggle("Also by km", isOn: $byKm).font(.body.weight(.semibold)).accessibilityIdentifier("item-by-km") }
                            if byKm {
                                FieldRow(title: "Every … km", symbol: "arrow.triangle.2.circlepath", colour: Theme.hue(Paint.royalBlue)) {
                                    TextField("30 000", text: $everyKm).multilineTextAlignment(.trailing).numberPad().macField().accessibilityIdentifier("item-every-km")
                                }
                                FieldRow(title: "Due at … km", symbol: "flag.checkered", colour: Theme.hue(Paint.gold)) {
                                    TextField("—", text: $dueKm).multilineTextAlignment(.trailing).numberPad().macField().accessibilityIdentifier("item-due-km")
                                }
                                Text("Whichever comes first counts. The app knows the km only from the visits you add.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                Card { FieldRow(title: "", symbol: "square.and.pencil", colour: Theme.hue(Paint.sageGreen)) { TextField("Note", text: $note, axis: .vertical).lineLimit(1...5).macField().accessibilityIdentifier("item-note") } }
                if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).padding(.leading, 4)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("item-problem")
                }
                if original != nil {
                    Button { removing = true } label: { Text("Remove from this vehicle").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).frame(maxWidth: .infinity, minHeight: 40) }
                        .buttonStyle(.plain).accessibilityIdentifier("item-remove")
                }
            }
            .screenID("item-sheet")
            .navigationTitle(original == nil ? "Keep track of" : original?.title ?? "")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("item-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("item-save")
                }
            }
        }
        .partTint(colour)
        .macSheet(height: 600)
        .notSavedAlert()
        .onAppear(perform: load)
        .onChange(of: kind) { _, new in if original == nil { months = new.usualMonths; if new != .service && new != .other { byKm = false } } }
        .confirmationDialog("Remove \(original?.title ?? "this") from this vehicle?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if let id = itemID, store.removeItem(id) { dismiss() } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The visits already written stay.") }
    }

    private func load() {
        guard !ready else { return }
        ready = true
        if let id = itemID, let i = store.data.item(id) {
            original = i
            vehicle = i.vehicleID; kind = i.knownKind; name = i.name
            hasDate = i.dueDay != nil; due = i.dueDay.flatMap { Day.date($0) } ?? Date()
            months = min(max(i.everyMonths, Item.months.lowerBound), Item.months.upperBound)
            byKm = i.everyKm != nil || i.dueKm != nil
            everyKm = i.everyKm.map(String.init) ?? ""; dueKm = i.dueKm.map(String.init) ?? ""
            note = i.note; own = OwnLook(of: i)
        } else {
            vehicle = vehicleID ?? ""
            kind = .other; months = ItemKind.other.usualMonths
        }
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        let typedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == .other, typedName.isEmpty { problem = "Give it a name."; return }
        var every: Int?, at: Int?
        if byKm {
            let a = everyKm.trimmingCharacters(in: .whitespaces), b = dueKm.trimmingCharacters(in: .whitespaces)
            every = Money.parseKm(a); at = Money.parseKm(b)
            if (!a.isEmpty && every == nil) || (!b.isEmpty && at == nil) { problem = "Type km as whole numbers, like 30 000."; return }
            if every == 0 { every = nil }
        }
        var i = original.flatMap { store.data.item($0.id) } ?? original ?? draft
        let chosen = original.map { own.keeping(OwnLook(of: i), unlessChangedFrom: OwnLook(of: $0)) } ?? own
        i.vehicleID = vehicle
        i.kind = kind.rawValue; i.name = kind == .other ? typedName : ""
        i.dueDay = hasDate ? Day.text(due) : nil
        i.everyMonths = months; i.everyKm = every; i.dueKm = at
        i.note = note.trimmingCharacters(in: .whitespacesAndNewlines); i.setLook(chosen)
        if store.saveItem(i) { dismiss() }
    }
}
