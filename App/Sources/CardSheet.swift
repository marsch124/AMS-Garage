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
    /// The line whose icon is being chosen.
    @State private var picking: Fact?
    @Environment(\.colorScheme) private var scheme

    private var vehicle: Vehicle? { store.data.vehicle(vehicleID) }

    var body: some View {
        NavigationStack {
            Page(tint: Theme.card) {
                ForEach($lines) { $line in
                    let c = Color(hex: line.look.hex)
                    HStack(spacing: 8) {
                        Button { picking = line } label: { IconBadge(symbol: Symbols.safe(line.look.symbol, else: line.usualLook.symbol), colour: c, size: 38) }
                            .buttonStyle(.plain).accessibilityLabel("Icon and colour of \(line.label.isEmpty ? "this line" : line.label)")
                            .accessibilityIdentifier("card-icon-\(line.label)")
                        if own.contains(line.id) {
                            TextField("What", text: $line.label).macField().frame(maxWidth: 150).accessibilityIdentifier("card-label-\(line.id)")
                        } else {
                            Text(line.label).font(.body.weight(.semibold)).foregroundStyle(Theme.ink(c, scheme)).layoutPriority(1)
                        }
                        TextField("—", text: $line.value).multilineTextAlignment(.trailing).macField()
                            .accessibilityIdentifier("card-value-\(line.label)")
                    }
                    .padding(5)
                    .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                }
                Text("Tap an icon to change it. A line left empty is not kept.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
                Button {
                    let f = Fact(label: "")
                    own.insert(f.id); lines.append(f)
                } label: { Label("Add a line of your own", systemImage: "plus") }
                    .buttonStyle(FullButtonStyle(colour: Theme.card)).accessibilityIdentifier("card-add")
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
        .partTint(Theme.card)
        .sheet(item: $picking) { f in
            LookPicker(look: Binding(get: { f.look }, set: { l in if let i = lines.firstIndex(where: { $0.id == f.id }) { lines[i].setLook(l) } }), usual: f.usualLook)
        }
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
        let kept = lines.map { l in var f = l; f.label = l.label.trimmingCharacters(in: .whitespaces); f.value = l.value.trimmingCharacters(in: .whitespaces); return f }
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
    /// Chosen by hand; the rest is the usual one.
    @State private var own = OwnLook()
    @State private var problem: String?
    @FocusState private var typing: Bool

    /// One new record for as long as the form is open: its usual colour does not change while typing.
    @State private var draft = Mention(vehicleID: "", text: "")
    private var usual: Look { (original ?? draft).usualLook }
    private var vehicle: Vehicle? { store.data.vehicle(original?.vehicleID ?? vehicleID ?? "") }

    var body: some View {
        NavigationStack {
            Page(tint: Theme.mentions) {
                LookButton(look: Binding(get: { own.look(over: usual) }, set: { own = OwnLook($0, over: usual) }), usual: usual, id: "mention-look")
                Card {
                    HStack(alignment: .top, spacing: 8) {
                        IconBadge(symbol: "square.and.pencil", colour: Theme.hue(Paint.oceanBlue), size: 32)
                        TextField("Like: noise from the front left", text: $text, axis: .vertical).lineLimit(2...6).macField()
                            .focused($typing).accessibilityIdentifier("mention-text")
                    }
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
        .partTint(Theme.mentions)
        .macSheet(height: 380)
        .notSavedAlert()
        .onAppear {
            guard !ready else { return }
            ready = true
            if let id = mentionID, let m = store.data.mention(id) { original = m; text = m.text; own = OwnLook(of: m) } else { typing = true }
        }
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { problem = "Write what to mention."; return }
        guard let vehicle else { dismiss(); return }
        var m = original.flatMap { store.data.mention($0.id) } ?? original ?? draft
        let chosen = original.map { own.keeping(OwnLook(of: m), unlessChangedFrom: OwnLook(of: $0)) } ?? own
        m.vehicleID = vehicle.id
        m.text = typed; m.setLook(chosen)
        if store.saveMention(m) { dismiss() }
    }
}
