import SwiftUI
import GarageCore

/// The workshops (sky blue): each with its phone number and how often it was used. Tap Call to ring it.
struct WorkshopsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let rows = Garage.workshopRows(store.data)
        Page {
            ForEach(rows) { row($0) }
            if rows.isEmpty {
                Card {
                    Text(store.isReader ? "No workshops in this copy." : "No workshops yet. One joins by itself when you write its name in a visit.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("workshops-empty")
            }
            if !store.isReader {
                Button { nav.sheet = .newWorkshop(name: "") } label: { Label("Add a workshop", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.workshops)).accessibilityIdentifier("workshops-add")
                if !rows.isEmpty {
                    Text("Tap a workshop to change its name, phone number or note.")
                        .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .navigationTitle("Workshops")
        .inlineTitle()
        .tint(Theme.workshops)
        .screenID("workshops-screen")
    }

    private func row(_ r: Garage.WorkshopRow) -> some View {
        let used = r.visits == 0 ? "No visits yet" : count(r.visits, "visit") + (r.lastDay.map { " · last " + niceDay($0) } ?? "")
        return Card {
            HStack(spacing: 8) {
                Button { nav.sheet = r.workshop.map { .editWorkshop($0.id) } ?? .newWorkshop(name: r.name) } label: {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "wrench.adjustable.fill", colour: Theme.workshops, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(r.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                            Text(r.workshop.map { $0.phone.isEmpty ? "No phone number yet" : $0.phone } ?? "No phone number yet")
                                .font(.subheadline).foregroundStyle(.secondary)
                            Text(used).font(.subheadline).foregroundStyle(.secondary)
                            if let note = r.workshop?.note, !note.isEmpty {
                                Text(note).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .allowsHitTesting(!store.isReader)
                .accessibilityIdentifier("workshop-row-\(r.name)")
                if let dial = r.workshop?.dial, let url = URL(string: "tel:" + dial) {
                    Link(destination: url) {
                        Label("Call", systemImage: "phone.fill").font(.subheadline.weight(.semibold)).labelStyle(.titleAndIcon)
                            .foregroundStyle(.white).padding(.horizontal, 12).frame(minHeight: 40)
                            .background(Theme.workshops, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .accessibilityIdentifier("workshop-call-\(r.name)")
                }
            }
        }
    }
}

/// A workshop: its name, its phone number, a note. Cancel and Save.
struct WorkshopSheet: View {
    let workshopID: String?
    let startName: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var ready = false
    @State private var original: Workshop?
    @State private var name = ""
    @State private var phone = ""
    @State private var note = ""
    @State private var problem: String?
    @State private var removing = false

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "wrench.adjustable.fill", colour: Theme.workshops, size: 34)
                            TextField("Its name", text: $name).font(.body.weight(.semibold)).macField().accessibilityIdentifier("workshop-name")
                        }
                        Divider()
                        HStack {
                            Text("Phone")
                            TextField("—", text: $phone).multilineTextAlignment(.trailing).phonePad().macField().accessibilityIdentifier("workshop-phone")
                        }
                        Divider()
                        TextField("Note", text: $note, axis: .vertical).lineLimit(1...5).macField().accessibilityIdentifier("workshop-note")
                    }
                }
                if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).padding(.leading, 4)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("workshop-problem")
                }
                if original == nil {
                    Button { save() } label: { Label("Add the workshop", systemImage: "plus") }
                        .buttonStyle(MainButtonStyle(colour: Theme.workshops)).accessibilityIdentifier("workshop-save-bottom")
                } else {
                    Button { removing = true } label: { Text("Remove this workshop").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).frame(maxWidth: .infinity, minHeight: 40) }
                        .buttonStyle(.plain).accessibilityIdentifier("workshop-remove")
                }
            }
            .screenID("workshop-sheet")
            .navigationTitle(original == nil ? "New workshop" : "Workshop")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("workshop-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("workshop-save")
                }
            }
        }
        .tint(Theme.workshops)
        .macSheet(height: 380)
        .notSavedAlert()
        .onAppear {
            guard !ready else { return }
            ready = true
            if let id = workshopID, let w = store.data.workshop(id) { original = w; name = w.name; phone = w.phone; note = w.note } else { name = startName }
        }
        .confirmationDialog("Remove \(original?.name ?? "this workshop")?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { if let id = workshopID, store.removeWorkshop(id) { dismiss() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            let used = Garage.workshopRows(store.data).first { $0.workshop?.id == workshopID }?.visits ?? 0
            Text(used == 0 ? "Its phone number and note go."
                           : "Its phone number and note go. Its name stays in the list, because \(count(used, "visit")) \(used == 1 ? "uses" : "use") it.")
        }
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { problem = "Give it a name."; return }
        if let other = store.data.workshop(named: typed), other.id != original?.id { problem = "There is already a workshop with this name."; return }
        var w = original ?? Workshop(name: typed)
        let old = original?.name
        w.name = typed; w.phone = phone.trimmingCharacters(in: .whitespaces); w.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        // A name that so far only stood in visits is taken over as typed there, so those visits follow a new spelling.
        if store.saveWorkshop(w, renamedFrom: old ?? (startName.isEmpty ? nil : startName)) { dismiss() }
    }
}

extension View {
    /// A phone pad on iPhone and iPad.
    func phonePad() -> some View {
        #if os(iOS)
        return keyboardType(.phonePad)
        #else
        return self
        #endif
    }
}
