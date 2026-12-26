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
    @State private var problem: String?
    @State private var removing = false

    private var colour: Color { Theme.due }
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
            Page {
                if let v = store.data.vehicle(vehicle) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: v.knownKind.symbol, colour: Theme.vehicle(v), size: 30)
                        Text(v.name).font(.headline).foregroundStyle(Theme.ink(Theme.vehicle(v), scheme))
                    }
                    .padding(.leading, 4)
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: kind.symbol, colour: colour, size: 34)
                            if original == nil {
                                Picker("What", selection: $kind) { ForEach(kinds) { Text($0.title).tag($0) } }
                                    .accessibilityIdentifier("item-kind")
                            } else {
                                Text(kind.title).font(.body.weight(.semibold))
                                Spacer(minLength: 0)
                            }
                        }
                        if kind == .other {
                            Divider()
                            HStack {
                                Text("Its name")
                                TextField("What is it", text: $name).multilineTextAlignment(.trailing).macField().accessibilityIdentifier("item-name")
                            }
                        }
                    }
                }
                Card(wash: colour) {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Toggle("It has a date", isOn: $hasDate).font(.body.weight(.semibold)).accessibilityIdentifier("item-has-date")
                        if hasDate {
                            DatePicker(kind.endsItsMonth ? "Due by" : "Due on", selection: $due, displayedComponents: .date).accessibilityIdentifier("item-due")
                        } else {
                            Text("Without a date it waits at the end of the list. \"Done\" gives it one.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 4) {
                        Stepper(value: $months, in: Item.months) {
                            Text("Every \(count(months, "month"))").font(.body.weight(.semibold)).accessibilityIdentifier("item-months")
                        }
                        .accessibilityIdentifier("item-months-stepper")
                        Text(after).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if kind == .service || kind == .other {
                    Card {
                        VStack(alignment: .leading, spacing: Theme.gap) {
                            Toggle("Also by km", isOn: $byKm).font(.body.weight(.semibold)).accessibilityIdentifier("item-by-km")
                            if byKm {
                                Divider()
                                HStack {
                                    Text("Every … km")
                                    TextField("30 000", text: $everyKm).multilineTextAlignment(.trailing).numberPad().macField().accessibilityIdentifier("item-every-km")
                                }
                                Divider()
                                HStack {
                                    Text("Due at … km")
                                    TextField("—", text: $dueKm).multilineTextAlignment(.trailing).numberPad().macField().accessibilityIdentifier("item-due-km")
                                }
                                Text("Whichever comes first counts. The app knows the km only from the visits you add.").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                Card { TextField("Note", text: $note, axis: .vertical).lineLimit(1...5).macField().accessibilityIdentifier("item-note") }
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
        .tint(colour)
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
            note = i.note
        } else {
            vehicle = vehicleID ?? ""
            kind = .other; months = ItemKind.other.usualMonths
        }
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        let own = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == .other, own.isEmpty { problem = "Give it a name."; return }
        var every: Int?, at: Int?
        if byKm {
            let a = everyKm.trimmingCharacters(in: .whitespaces), b = dueKm.trimmingCharacters(in: .whitespaces)
            every = Money.parseKm(a); at = Money.parseKm(b)
            if (!a.isEmpty && every == nil) || (!b.isEmpty && at == nil) { problem = "Type km as whole numbers, like 30 000."; return }
            if every == 0 { every = nil }
        }
        var i = original ?? Item(vehicleID: vehicle, kind: kind)
        i.kind = kind.rawValue; i.name = kind == .other ? own : ""
        i.dueDay = hasDate ? Day.text(due) : nil
        i.everyMonths = months; i.everyKm = every; i.dueKm = at
        i.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if store.saveItem(i) { dismiss() }
    }
}
