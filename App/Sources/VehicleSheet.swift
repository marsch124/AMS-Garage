import SwiftUI
import GarageCore

/// A vehicle: its name, what it is, its colour. Cancel and Save.
struct VehicleSheet: View {
    let vehicleID: String?
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var ready = false
    @State private var original: Vehicle?
    @State private var name = ""
    @State private var kind = VehicleKind.car
    @State private var colour = 0
    @State private var plate = ""
    @State private var note = ""
    @State private var problem: String?
    @State private var removing = false

    private var tint: Color { Theme.vehicle(Vehicle(name: "", colour: colour)) }

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: kind.symbol, colour: tint, size: 34)
                            TextField("Its name", text: $name).font(.body.weight(.semibold)).macField().accessibilityIdentifier("vehicle-name")
                        }
                        if original == nil {
                            HStack(spacing: Theme.gap) {
                                ForEach(VehicleKind.allCases) { k in
                                    ChoiceButton(title: k.title, symbol: k.symbol, chosen: kind == k, colour: tint, id: "vehicle-kind-\(k.rawValue)") { kind = k }
                                }
                            }
                            Text(kind == .motorhome ? "Starts with service, inspection, tyres, insurance and tax, plus a gas check and a damp check."
                                                    : "Starts with service, inspection, tyres, insurance and tax.")
                                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                PartHeading(text: "Its colour", colour: tint).padding(.top, 4).padding(.leading, 4)
                Card {
                    HStack(spacing: 10) {
                        ForEach(Vehicle.colours.indices, id: \.self) { i in
                            let c = Theme.vehicle(Vehicle(name: "", colour: i))
                            Button { colour = i } label: {
                                Circle().fill(c).frame(width: 36, height: 36)
                                    .overlay { if colour == i { Image(systemName: "circle.inset.filled").font(.system(size: 20, weight: .bold)).foregroundStyle(.white) } }
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Colour \(i + 1)")
                            .accessibilityAddTraits(colour == i ? .isSelected : [])
                            .accessibilityIdentifier("vehicle-colour-\(i)")
                        }
                    }
                }
                PartHeading(text: "If you want", colour: tint).padding(.top, 4).padding(.leading, 4)
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        HStack {
                            Text("Plate")
                            TextField("—", text: $plate).multilineTextAlignment(.trailing).macField().accessibilityIdentifier("vehicle-plate")
                        }
                        Divider()
                        TextField("Note", text: $note, axis: .vertical).lineLimit(1...5).macField().accessibilityIdentifier("vehicle-note")
                    }
                }
                if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).padding(.leading, 4).accessibilityIdentifier("vehicle-problem")
                }
                if original == nil {
                    Button { save() } label: { Label("Add \(kind == .car ? "the car" : "the motorhome")", systemImage: "plus") }
                        .buttonStyle(MainButtonStyle(colour: tint)).accessibilityIdentifier("vehicle-save-bottom")
                } else {
                    Button { removing = true } label: { Text("Remove this vehicle").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn).frame(maxWidth: .infinity, minHeight: 40) }
                        .buttonStyle(.plain).accessibilityIdentifier("vehicle-remove")
                }
            }
            .screenID("vehicle-sheet")
            .navigationTitle(original == nil ? "New vehicle" : "Vehicle")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("vehicle-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("vehicle-save")
                }
            }
        }
        .tint(tint)
        .macSheet(height: 560)
        .notSavedAlert()
        .onAppear(perform: load)
        .confirmationDialog("Remove \(original?.name ?? "this vehicle")?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                guard let id = vehicleID, store.removeVehicle(id) else { return }
                nav.home()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its \(count(store.data.visits(of: vehicleID ?? "").count, "visit")), its due dates and its tyres go with it. A safety copy from before today can bring them back.")
        }
    }

    private func load() {
        guard !ready else { return }
        ready = true
        if let id = vehicleID, let v = store.data.vehicle(id) {
            original = v
            name = v.name; kind = v.knownKind; colour = ((v.colour % Vehicle.colours.count) + Vehicle.colours.count) % Vehicle.colours.count
            plate = v.plate; note = v.note
        } else {
            colour = Garage.newVehicle(name: "", kind: .car, in: store.data).vehicle.colour % Vehicle.colours.count
        }
    }

    private func save() {
        Keyboard.endEditing()
        problem = nil
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { problem = "Give it a name."; return }
        if var v = original {
            v.name = typed; v.colour = colour; v.plate = plate.trimmingCharacters(in: .whitespaces); v.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
            if store.saveVehicle(v) { dismiss() }
        } else if let id = store.addVehicle(name: typed, kind: kind, plate: plate.trimmingCharacters(in: .whitespaces), note: note.trimmingCharacters(in: .whitespacesAndNewlines)) {
            if var v = store.data.vehicle(id), v.colour != colour { v.colour = colour; _ = store.saveVehicle(v) }
            dismiss()
        }
    }
}
