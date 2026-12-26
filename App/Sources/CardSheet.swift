import SwiftUI
import GarageCore

/// The vehicle card: what is good to have at hand (tyre size, pressures, oil …), each on one line. Cancel and Save.
struct CardSheet: View {
    let vehicleID: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var ready = false
    @State private var lines: [Fact] = []
    /// The lines he added himself on this page: their name can be typed.
    @State private var own: Set<String> = []
    @State private var problem: String?

    private var vehicle: Vehicle? { store.data.vehicle(vehicleID) }
    private var colour: Color { Theme.vehicle(vehicle) }

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        ForEach($lines) { $line in
                            HStack {
                                if own.contains(line.id) {
                                    TextField("What", text: $line.label).macField().frame(maxWidth: 170).accessibilityIdentifier("card-label-\(line.id)")
                                } else {
                                    Text(line.label)
                                }
                                TextField("—", text: $line.value).multilineTextAlignment(.trailing).macField()
                                    .accessibilityIdentifier("card-value-\(line.label)")
                            }
                            if line.id != lines.last?.id { Divider() }
                        }
                    }
                }
                Text("Fill in what you want at hand. A line left empty is not kept.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
                Button {
                    let f = Fact(label: "")
                    own.insert(f.id); lines.append(f)
                } label: { Label("Add a line of your own", systemImage: "plus") }
                    .buttonStyle(TintButtonStyle(colour: colour)).accessibilityIdentifier("card-add")
                if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).padding(.leading, 4)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("card-problem")
                }
            }
            .screenID("card-sheet")
            .navigationTitle("Vehicle card")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("card-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("card-save")
                }
            }
        }
        .tint(colour)
        .macSheet(height: 640)
        .notSavedAlert()
        .onAppear {
            guard !ready, let v = vehicle else { return }
            ready = true
            let have = v.facts
            let usual = Fact.usual(for: v.knownKind).filter { name in !have.contains { $0.label.lowercased() == name.lowercased() } }
            lines = have + usual.map { Fact(label: $0) }
            own = Set(have.filter { f in !Fact.usual(for: v.knownKind).contains { $0.lowercased() == f.label.lowercased() } }.map(\.id))
        }
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        guard var v = vehicle else { dismiss(); return }
        let kept = lines.map { Fact(id: $0.id, label: $0.label.trimmingCharacters(in: .whitespaces), value: $0.value.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.value.isEmpty }
        if kept.contains(where: { $0.label.isEmpty }) { problem = "Say what each of your own lines is, like \"Key number\"."; return }
        v.facts = kept
        if store.saveVehicle(v) { dismiss() }
    }
}

/// Something to mention at the next visit. Cancel and Save.
struct MentionSheet: View {
    let mentionID: String?
    let vehicleID: String?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var ready = false
    @State private var original: Mention?
    @State private var text = ""
    @State private var problem: String?
    @FocusState private var typing: Bool

    private var vehicle: Vehicle? { store.data.vehicle(original?.vehicleID ?? vehicleID ?? "") }

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    TextField("Like: noise from the front left", text: $text, axis: .vertical).lineLimit(2...6).macField()
                        .focused($typing).accessibilityIdentifier("mention-text")
                }
                Text("It shows on \(vehicle?.name ?? "the vehicle")'s page and in its next visit, where you tick it off.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
                if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).padding(.leading, 4).accessibilityIdentifier("mention-problem")
                }
                if original != nil {
                    Button { if let id = mentionID, store.removeMentions([id]) { dismiss() } } label: {
                        Text("Remove it").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("mention-remove")
                }
            }
            .screenID("mention-sheet")
            .navigationTitle(original == nil ? "To mention" : "To mention")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("mention-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("mention-save")
                }
            }
        }
        .tint(Theme.due)
        .macSheet(height: 300)
        .notSavedAlert()
        .onAppear {
            guard !ready else { return }
            ready = true
            if let id = mentionID, let m = store.data.mention(id) { original = m; text = m.text } else { typing = true }
        }
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { problem = "Write what to mention."; return }
        guard var m = original ?? (vehicle.map { Mention(vehicleID: $0.id, text: typed) }) else { dismiss(); return }
        m.text = typed
        if store.saveMention(m) { dismiss() }
    }
}
