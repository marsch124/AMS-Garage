import SwiftUI
import GarageCore
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Every SF Symbol this device can draw (Apple's own product marks left out: those may only stand for Apple's things).
enum Symbols {
    /// Shown first when nothing is typed: what a garage needs.
    static let suggested = ["car.fill", "car.side.fill", "suv.side.fill", "convertible.side.fill", "truck.pickup.side.fill", "truck.box.fill", "bus.fill", "tent.fill", "motorcycle.fill", "bicycle", "sailboat.fill", "bolt.car.fill",
        "wrench.and.screwdriver.fill", "wrench.adjustable.fill", "hammer.fill", "screwdriver.fill", "gearshape.fill", "engine.combustion.fill", "oilcan.fill", "fuelpump.fill", "minus.plus.batteryblock.fill", "tire", "tirepressure", "steeringwheel",
        "headlight.high.beam.fill", "lightbulb.fill", "windshield.front.and.wiper", "carseat.left.fill", "key.fill", "road.lanes", "parkingsign", "map.fill", "snowflake", "sun.max.fill", "drop.fill", "flame.fill",
        "umbrella.fill", "shield.fill", "checkmark.seal.fill", "banknote.fill", "creditcard.fill", "document.fill", "calendar", "clock.fill", "phone.fill", "house.fill", "building.2.fill", "star.fill"]
    static func exists(_ name: String) -> Bool {
        #if canImport(UIKit)
        UIImage(systemName: name) != nil
        #else
        NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        #endif
    }
    static let all: [String] = {
        guard let url = Bundle.main.url(forResource: "SFSymbols", withExtension: "txt"), let text = try? String(contentsOf: url, encoding: .utf8) else { return suggested }
        return text.split(separator: "\n").map(String.init)
    }()
    /// The suggested ones first, then all others; only what this device can draw. Looked up once, away from the screen.
    static let ordered: [String] = { let first = Set(suggested); return (suggested + all.filter { !first.contains($0) }).filter(exists) }()
    @MainActor private static var known: [String: Bool] = [:]
    /// A symbol chosen on a newer device may be missing here: then the usual one shows.
    @MainActor static func safe(_ name: String, else usual: String) -> String {
        if name == usual { return name }
        if let k = known[name] { return k ? name : usual }
        let k = exists(name); known[name] = k
        return k ? name : usual
    }
}

/// The button on top of every form: the thing's icon in its colour; a tap opens all icons and colours.
struct LookButton: View {
    @Binding var look: Look
    let usual: Look
    var id = "look-open"
    @State private var open = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 10) {
                IconBadge(symbol: Symbols.safe(look.symbol, else: usual.symbol), colour: Color(hex: look.hex), size: 48)
                Text("Icon and colour").font(.body.weight(.semibold)).foregroundStyle(Theme.ink(Color(hex: look.hex), scheme))
                Spacer(minLength: 4)
                Text("Change").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.on(Color(hex: look.hex)))
                    .padding(.horizontal, 12).frame(minHeight: 34)
                    .background(Color(hex: look.hex), in: Capsule())
            }
            .padding(Theme.inner)
            .background(Theme.wash(Color(hex: look.hex), scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .sheet(isPresented: $open) { LookPicker(look: $look, usual: usual) }
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-demo"), LaunchArg.value("-look-open") == "yes" { open = true } }
    }
}

/// All colours and all SF Symbols, with a search. Cancel and Done.
struct LookPicker: View {
    @Binding var look: Look
    let usual: Look
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var symbol = ""
    @State private var hue = 0
    @State private var typed = ""
    @State private var found: [String] = Symbols.suggested
    @State private var ready = false
    /// The names are looked through once, on the first opening.
    @State private var looking = true

    private var colour: Color { Color(hex: Paint.hex(hue)) }

    var body: some View {
        NavigationStack {
            Page(tint: colour) {
                HStack(spacing: 10) {
                    IconBadge(symbol: symbol.isEmpty ? usual.symbol : Symbols.safe(symbol, else: usual.symbol), colour: colour, size: 56)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Paint.pots[Paint.index(hue)].name).font(.title3.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
                        Text(symbol).font(.footnote).foregroundStyle(.secondary).lineLimit(2).accessibilityIdentifier("look-name")
                    }
                    Spacer(minLength: 4)
                    if Look(symbol, hue) != usual {
                        Button { symbol = usual.symbol; hue = usual.hue } label: { Label("Usual", systemImage: "arrow.uturn.backward") }
                            .buttonStyle(TintButtonStyle(colour: colour, height: 38)).frame(width: 104).accessibilityIdentifier("look-usual")
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 38), spacing: 6)], spacing: 6) {
                    ForEach(Paint.pots.indices, id: \.self) { i in
                        let c = Color(hex: Paint.hex(i))
                        Button { hue = i } label: {
                            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(c).frame(height: 38)
                                .overlay { if Paint.index(hue) == i { Image(systemName: "circle.inset.filled").font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.on(c)) } }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Paint.pots[i].name).accessibilityAddTraits(Paint.index(hue) == i ? .isSelected : [])
                        .accessibilityIdentifier("look-colour-\(i)")
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 20, weight: .semibold)).foregroundStyle(Theme.ink(colour, scheme))
                    TextField("Search, like tyre, camper or key", text: $typed).textFieldStyle(.plain).plainTyping().accessibilityIdentifier("look-search")
                    if !typed.isEmpty {
                        Button { typed = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(Theme.ink(colour, scheme)) }
                            .buttonStyle(.plain).accessibilityLabel("Clear the search")
                    }
                }
                .padding(.horizontal, 10).frame(minHeight: 44)
                .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(colour, lineWidth: 1.5))
                Text(looking ? "Looking up all icons …" : typed.isEmpty ? "\(Money.grouped(found.count)) icons" : found.isEmpty ? "No icon has that word." : "\(Money.grouped(found.count)) found")
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("look-count")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
                    ForEach(found, id: \.self) { s in
                        // Every icon in a colour of its own; the chosen one in the chosen colour.
                        let own = Theme.hue(Paint.spread(s))
                        Button { symbol = s } label: {
                            Image(systemName: s).font(.system(size: 23, weight: .medium)).frame(maxWidth: .infinity, minHeight: 46, maxHeight: 46)
                                .foregroundStyle(symbol == s ? Theme.on(colour) : Theme.ink(own, scheme))
                                .background(symbol == s ? colour : Theme.wash(own, scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain).accessibilityLabel(s.replacingOccurrences(of: ".", with: " "))
                        .accessibilityAddTraits(symbol == s ? .isSelected : []).accessibilityIdentifier("look-icon-\(s)")
                    }
                }
            }
            .screenID("look-picker")
            .navigationTitle("Icon and colour").inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("look-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { look = Look(symbol, hue); dismiss() }.fontWeight(.semibold).accessibilityIdentifier("look-done") }
            }
        }
        .partTint(colour)
        .macSheet(width: 560, height: 680)
        .onAppear { guard !ready else { return }; ready = true; symbol = look.symbol; hue = Paint.index(look.hue) }
        .task(id: typed) {
            // Nearly 8 000 names: looked through away from the screen, and only once the typing rests.
            if !typed.isEmpty { try? await Task.sleep(nanoseconds: 150_000_000) }
            guard !Task.isCancelled else { return }
            let word = typed
            let list = await Task.detached(priority: .userInitiated) { SymbolSearch.find(word, in: Symbols.ordered) }.value
            if !Task.isCancelled { found = list; looking = false }
        }
    }
}

extension View {
    /// Search words are taken as typed.
    func plainTyping() -> some View {
        #if os(iOS)
        return textInputAutocapitalization(.never).autocorrectionDisabled()
        #else
        return autocorrectionDisabled()
        #endif
    }
}
