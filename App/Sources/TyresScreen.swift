import SwiftUI
import GarageCore

/// A vehicle's sets of tyres (brown): which one is on, where the other is, its age and tread.
struct TyresScreen: View {
    let vehicleID: String
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let sets = store.data.tyreSets(of: vehicleID)
        Page {
            ForEach(sets) { row($0) }
            if sets.isEmpty {
                Card {
                    Text(store.isReader ? "No tyres written down." : "No tyres yet. Add the set that is on the vehicle and the one that is not.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("tyres-empty")
            }
            if !store.isReader {
                Button { nav.sheet = .newTyreSet(vehicleID: vehicleID) } label: { Label("Add a set of tyres", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.tyres))
                    .accessibilityIdentifier("tyres-add")
                Text("A tyre change marked Done puts that season's set on by itself.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
            }
        }
        .navigationTitle("Tyres")
        .inlineTitle()
        .tint(Theme.tyres)
        .screenID("tyres-screen")
    }

    private func row(_ set: TyreSet) -> some View {
        let verdict = Tyres.verdict(set)
        let facts = facts(set)
        return Button { nav.sheet = .editTyreSet(set.id) } label: {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: set.knownSeason.symbol, colour: Theme.tyres)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(set.title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                        if set.isOn {
                            Text("On now").font(.footnote.weight(.bold)).foregroundStyle(.white)
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(Theme.tyres, in: Capsule())
                                .accessibilityIdentifier("tyres-on-\(set.id)")
                        } else {
                            Text(whereabouts(set)).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if !facts.isEmpty {
                            Text(facts).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if !verdict.text.isEmpty {
                            Text(verdict.text).font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.ink(Theme.level(verdict.level) ?? Theme.tyres, scheme))
                                .accessibilityIdentifier("tyres-verdict-\(set.id)")
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    if !store.isReader { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary) }
                }
            }
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!store.isReader)
        .accessibilityIdentifier("tyres-set-\(set.id)")
    }

    private func whereabouts(_ set: TyreSet) -> String {
        guard set.knownPlace == .hotel else { return TyrePlace.home.title }
        var parts = [TyrePlace.hotel.title]
        let name = set.placeName.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { parts.append(name) }
        if let cost = set.hotelCost { parts.append("\(Money.text(cost)) a year") }
        return parts.joined(separator: " · ")
    }

    private func facts(_ set: TyreSet) -> String {
        var parts: [String] = []
        if set.studded { parts.append("Studded") }
        if let day = set.boughtDay {
            let years = Tyres.age(set).map { " (\(count($0, "year")))" } ?? ""
            parts.append("Bought \(niceDay(day))\(years)")
        }
        if let mm = set.treadMm {
            let day = set.treadDay.map { " (\(niceDay($0)))" } ?? ""
            parts.append("Tread \(Tyres.mmText(mm)) mm\(day)")
        }
        return parts.joined(separator: " · ")
    }
}

/// One set of tyres, new or changed. Cancel and Save.
struct TyreSheet: View {
    let setID: String?
    let vehicleID: String?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var original: TyreSet?
    @State private var season = TyreSeason.winter
    @State private var name = ""
    @State private var studded = false
    @State private var knowsBought = false
    @State private var bought = Date()
    @State private var tread = ""
    @State private var measured = Date()
    @State private var isOn = false
    @State private var place = TyrePlace.home
    @State private var placeName = ""
    @State private var cost = ""
    @State private var ready = false
    @State private var asking = false

    private var treadText: String { tread.trimmingCharacters(in: .whitespaces) }
    private var treadValue: Double? {
        guard let v = Double(treadText.replacingOccurrences(of: ",", with: ".")), TyreSet.tread.contains(v) else { return nil }
        return v
    }
    private var treadWrong: Bool { !treadText.isEmpty && treadValue == nil }
    private var costText: String { cost.trimmingCharacters(in: .whitespaces) }
    /// Only while the field is on screen: a hidden field never stops a save.
    private var costWrong: Bool { !isOn && place == .hotel && !costText.isEmpty && Money.parse(costText) == nil }

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    HStack(spacing: Theme.gap) {
                        ForEach(TyreSeason.allCases) { s in
                            ChoiceButton(title: s.title, symbol: s.symbol, chosen: season == s, colour: Theme.tyres,
                                         id: "tyre-season-\(s.rawValue)") { season = s }
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        field("Make and model", $name, "tyre-name")
                        if season == .winter {
                            Toggle("Studded", isOn: $studded).accessibilityIdentifier("tyre-studded")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Toggle("Bought on a known day", isOn: $knowsBought).accessibilityIdentifier("tyre-bought-known")
                        if knowsBought {
                            DatePicker("Bought", selection: $bought, in: ...Date(), displayedComponents: .date)
                                .accessibilityIdentifier("tyre-bought")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        field("Tread, mm", $tread, "tyre-tread").numberPad(decimal: true)
                        if treadWrong {
                            Text("Tread must be between 0 and 20 mm.").font(.subheadline).foregroundStyle(Theme.warn)
                                .accessibilityIdentifier("tyre-tread-wrong")
                        }
                        if !treadText.isEmpty {
                            DatePicker("Measured on", selection: $measured, in: ...Date(), displayedComponents: .date)
                                .accessibilityIdentifier("tyre-measured")
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        Toggle("On the vehicle now", isOn: $isOn).accessibilityIdentifier("tyre-on")
                        if !isOn {
                            HStack(spacing: Theme.gap) {
                                ForEach(TyrePlace.allCases) { p in
                                    ChoiceButton(title: p.title, symbol: p == .home ? "house.fill" : "building.2.fill", chosen: place == p,
                                                 colour: Theme.tyres, id: "tyre-place-\(p.rawValue)") { place = p }
                                }
                            }
                            if place == .hotel {
                                field("Tyre hotel", $placeName, "tyre-hotel-name")
                                field("Cost a year, kr", $cost, "tyre-hotel-cost").numberPad(decimal: true)
                                if costWrong {
                                    Text("Type the cost as a number.").font(.subheadline).foregroundStyle(Theme.warn)
                                        .accessibilityIdentifier("tyre-cost-wrong")
                                }
                                Text("For your eyes. It counts in the year's cost when you add it as a visit.")
                                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                if let setID {
                    Button { asking = true } label: {
                        Text("Remove this set").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.warn)
                            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("tyre-remove")
                    .confirmationDialog("Remove these tyres?", isPresented: $asking, titleVisibility: .visible) {
                        Button("Remove", role: .destructive) { if store.removeTyreSet(setID) { dismiss() } }
                        Button("Cancel", role: .cancel) {}
                    }
                }
            }
            .screenID("tyre-sheet")
            .navigationTitle(setID == nil ? "New tyres" : "Tyres")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("tyre-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("tyre-save")
                }
            }
        }
        .tint(Theme.tyres)
        .macSheet()
        .notSavedAlert()
        .onAppear { load() }
    }

    /// The figure always stands next to its name, also once something is typed.
    private func field(_ title: String, _ text: Binding<String>, _ id: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
            TextField("—", text: text)
                .multilineTextAlignment(.trailing)
                #if os(macOS)
                .textFieldStyle(.roundedBorder)
                #endif
                .accessibilityIdentifier(id)
        }
    }

    private func load() {
        guard !ready else { return }
        ready = true
        guard let setID else { return }
        // Removed on another device in the meantime: nothing to change.
        guard let set = store.data.tyreSet(setID) else { dismiss(); return }
        original = set
        season = set.knownSeason
        name = set.name
        studded = set.studded
        if let d = set.boughtDay.flatMap({ Day.date($0) }) { knowsBought = true; bought = d }
        if let mm = set.treadMm { tread = Tyres.mmText(mm) }
        if let d = set.treadDay.flatMap({ Day.date($0) }) { measured = d }
        isOn = set.isOn
        place = set.knownPlace
        placeName = set.placeName
        if let c = set.hotelCost { cost = Money.text(c).replacingOccurrences(of: " kr", with: "") }
    }

    private func save() {
        Keyboard.endEditing()
        guard !treadWrong, !costWrong, let owner = original?.vehicleID ?? vehicleID else { return }
        var set = original ?? TyreSet(vehicleID: owner, season: season)
        set.season = season.rawValue
        set.name = name.trimmingCharacters(in: .whitespaces)
        set.studded = season == .winter && studded
        set.boughtDay = knowsBought ? Day.text(bought) : nil
        set.treadMm = treadValue
        set.treadDay = treadValue == nil ? nil : Day.text(measured)
        set.isOn = isOn
        set.place = place.rawValue
        set.placeName = placeName.trimmingCharacters(in: .whitespaces)
        set.hotelCost = costText.isEmpty ? nil : (Money.parse(costText) ?? original?.hotelCost)
        if store.saveTyreSet(set) { dismiss() }
    }
}
