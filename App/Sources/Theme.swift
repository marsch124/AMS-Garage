import SwiftUI
import GarageCore
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// The look: colour everywhere (his rule). Every part, every field, every line and every button has a colour of its own
// from the paint box (GarageCore `Paint`), with a large SF Symbol in a full-colour square. Tight spacing, Apple's text sizes.
// Red is kept for "late" and for alarms. No teal.

extension Color {
    /// "1F9D55" → colour.
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

enum Theme {
    /// One colour by day, a brighter one at night.
    private static func pair(_ day: String, _ night: String) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: night)) : UIColor(Color(hex: day)) })
        #else
        return Color(NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(Color(hex: night)) : NSColor(Color(hex: day)) })
        #endif
    }
    static func hue(_ i: Int) -> Color { Color(hex: Paint.hex(i)) }
    static let due = hue(Paint.copper)
    /// "Soon", and nothing else.
    static let soon = hue(Paint.amber)
    static let cost = hue(Paint.green)
    static let tyres = hue(Paint.brown)
    static let papers = hue(Paint.royalBlue)
    static let reminders = hue(Paint.gold)
    static let storage = hue(Paint.lightBlue)
    static let workshops = hue(Paint.lightBlue)
    static let visits = hue(Paint.oceanBlue)
    static let mentions = hue(Paint.orange)
    static let card = hue(Paint.steelBlue)
    static let copy = hue(Paint.steelBlue)
    static let safety = hue(Paint.green)
    /// Late, and alarms.
    static let warn = pair(Guide.Hex.alarm, "FF5A4E")

    /// A vehicle's own colour.
    static func vehicle(_ v: Vehicle?) -> Color { v.map { hue($0.colour) } ?? hue(Paint.blue) }
    /// How light a colour is, 0 to 1.
    static func light(_ c: Color, _ scheme: ColorScheme = .light) -> Double {
        var env = EnvironmentValues(); env.colorScheme = scheme
        let r = c.resolve(in: env)
        return 0.2126 * Double(r.linearRed) + 0.7152 * Double(r.linearGreen) + 0.0722 * Double(r.linearBlue)
    }
    /// A paint with little colour of its own: white, silver, greys, black and the greyest greens, blues and browns.
    static func isGrey(_ c: Color) -> Bool {
        let r = c.resolve(in: EnvironmentValues())
        return max(r.red, r.green, r.blue) - min(r.red, r.green, r.blue) < 0.13
    }
    /// Words and marks ON a full colour: white, or nearly black on the light ones (white, silver, yellow, beige …).
    static func on(_ c: Color) -> Color { light(c) > 0.21 ? Color(hex: "1C1917") : .white }
    /// Late is red, soon is amber; everything else has no colour of its own.
    static func level(_ l: Due.Level) -> Color? { l == .late ? warn : l == .soon ? soon : nil }

    /// 8 at the edges, 6 between cards, 4 inside (his rule for a first build: tight).
    static let edge: CGFloat = 8
    static let gap: CGFloat = 6
    static let inner: CGFloat = 8
    static let corner: CGFloat = 12

    static var page: Color {
        #if canImport(UIKit)
        Color(.systemGroupedBackground)
        #else
        Color(nsColor: .windowBackgroundColor)
        #endif
    }
    static var cardBack: Color {
        #if canImport(UIKit)
        Color(.secondarySystemGroupedBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }
    /// A card washed in a colour: a light tint by day, a deeper one at night.
    /// White and black paints would leave no wash at all, so those are taken towards grey first.
    static func wash(_ c: Color, _ scheme: ColorScheme) -> Color {
        let l = light(c, scheme)
        if scheme == .dark { return (l < 0.05 ? c.mix(with: .white, by: 0.35) : c).opacity(l > 0.4 ? 0.18 : 0.30) }
        return (l > 0.6 ? c.mix(with: .black, by: 0.35) : c).opacity(0.17)
    }
    /// A heading in its part's colour: large and bold, so it may stay nearer the full colour (amber stays amber, not brown).
    static func heading(_ c: Color, _ scheme: ColorScheme) -> Color {
        let l = light(c, scheme)
        if scheme == .dark { return ink(c, scheme) }
        return c.mix(with: .black, by: l > 0.4 ? 0.48 : l > 0.25 ? 0.2 : l > 0.17 ? 0.12 : 0.05)
    }
    /// Words in a colour on a card: deeper by day and brighter at night, more so for a colour that would be hard to read.
    static func ink(_ c: Color, _ scheme: ColorScheme) -> Color {
        let l = light(c, scheme)
        if scheme == .dark { return c.mix(with: .white, by: l < 0.08 ? 0.68 : l < 0.25 ? 0.58 : l < 0.45 ? 0.18 : 0.2) }
        return c.mix(with: .black, by: l > 0.45 ? 0.58 : l > 0.25 ? 0.45 : l > 0.17 ? 0.3 : 0.12)
    }
}

/// The colour of a page's own small buttons (Cancel, Save, Edit): brighter at night, darker by day where it would be pale.
private struct PartTint: ViewModifier {
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        // White, grey and black paints would make Save look switched off: those pages have blue buttons.
        let c = Theme.isGrey(colour) ? Theme.visits : colour
        content.tint(scheme == .dark || Theme.light(c) > 0.21 ? Theme.ink(c, scheme) : c)
    }
}
extension View { func partTint(_ colour: Color) -> some View { modifier(PartTint(colour: colour)) } }

/// A thin line round a paint that would melt into the page: white by day, black at night.
private struct PaintEdge<S: InsettableShape>: ViewModifier {
    var colour: Color
    var shape: S
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let l = Theme.light(colour)
        content.overlay { if scheme == .dark ? l < 0.06 : l > 0.6 { shape.strokeBorder(Color.primary.opacity(0.28), lineWidth: 1).allowsHitTesting(false) } }
    }
}
extension View {
    func paintEdge(_ colour: Color, _ radius: CGFloat = Theme.corner) -> some View {
        modifier(PaintEdge(colour: colour, shape: RoundedRectangle(cornerRadius: radius, style: .continuous)))
    }
    func paintEdgeCapsule(_ colour: Color) -> some View { modifier(PaintEdge(colour: colour, shape: Capsule())) }
}

/// The car paints side by side; the chosen one has a dot in a ring.
struct PaintGrid: View {
    @Binding var hue: Int
    var paints: [Int]
    var id: String
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 38), spacing: 6)], spacing: 6) {
            ForEach(paints, id: \.self) { i in
                let c = Theme.hue(i), chosen = Paint.index(hue) == i
                Button { hue = i } label: {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(c).frame(height: 38).paintEdge(c, 10)
                        .overlay { if chosen { Image(systemName: "circle.inset.filled").font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.on(c)) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Paint.pots[i].name).accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityIdentifier("\(id)-\(i)")
            }
        }
    }
}

/// A large symbol in a full-colour rounded square — the start of every row.
struct IconBadge: View {
    var symbol: String
    var colour: Color
    var size: CGFloat = 34
    var body: some View {
        Image(systemName: symbol)
            .resizable().scaledToFit().fontWeight(.semibold)
            .padding(size * 0.17)
            .foregroundStyle(Theme.on(colour))
            .frame(width: size, height: size)
            .background(colour, in: RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
            .paintEdge(colour, size * 0.26)
            .accessibilityHidden(true)
    }
}

/// The main button: always full colour, full width.
struct MainButtonStyle: ButtonStyle {
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.on(colour))
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(colour.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .paintEdge(colour)
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// A full-colour button of the usual height, for the ways to other pages.
struct FullButtonStyle: ButtonStyle {
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(Theme.on(colour))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(colour.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .paintEdge(colour)
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// One line of a form: a large icon in its own colour, the name, and what is typed or chosen.
struct FieldRow<Content: View>: View {
    var title: String
    var symbol: String
    var colour: Color
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour, size: 32)
            if !title.isEmpty { Text(title).layoutPriority(1) }
            content.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(minHeight: 34)
    }
}

/// How a due date stands, in a coloured pill: red = late, amber = soon, else the thing's own colour, pale.
struct StatePill: View {
    var state: (text: String, level: Due.Level)
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let strong = Theme.level(state.level)
        Text(state.text).font(.footnote.weight(.bold)).lineLimit(2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(strong.map(Theme.on) ?? Theme.ink(colour, scheme))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(strong ?? Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

/// A tinted button: the colour's wash with its words in the colour.
struct TintButtonStyle: ButtonStyle {
    var colour: Color
    var height: CGFloat = 46
    @Environment(\.colorScheme) private var scheme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.ink(colour, scheme))
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Theme.wash(colour, scheme).opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// One of several choices side by side, all the same size: the chosen one is full colour, the others washed.
struct ChoiceButton: View {
    var title: String
    var symbol: String?
    var chosen: Bool
    var colour: Color
    var id: String
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.system(size: 17, weight: .bold)) }
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(chosen ? Theme.on(colour) : Theme.ink(colour, scheme))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(chosen ? colour : Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            // A white or black vehicle: its full colour alone would not show which one is chosen.
            .overlay { if chosen, Theme.isGrey(colour) || Theme.light(colour) > 0.6 { RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(Color.primary, lineWidth: 2) } }
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// A small heading in the part's colour.
struct PartHeading: View {
    var text: String
    var colour: Color
    var symbol: String?
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 18, weight: .bold)).accessibilityHidden(true) }
            Text(text).font(.headline)
        }
        .foregroundStyle(Theme.heading(colour, scheme))
            .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
    }
}

/// A white (night: dark grey) card, or one washed in its part's colour.
struct Card<Content: View>: View {
    var wash: Color?
    @Environment(\.colorScheme) private var scheme
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(Theme.inner)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(wash.map { Theme.wash($0, scheme) } ?? Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// A line about saving or iCloud (grey-blue cloud), or an alarm (red triangle).
struct NoticeCard: View {
    var text: String
    var alarm = false
    var id = "notice"
    var body: some View {
        Card(wash: alarm ? Theme.warn : Theme.storage) {
            HStack(alignment: .top, spacing: 8) {
                IconBadge(symbol: alarm ? "exclamationmark.triangle.fill" : "icloud.fill", colour: alarm ? Theme.warn : Theme.storage, size: 30)
                Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}

/// A page: scrolling cards on the grouped background, 8 at the edges, as wide as reads well.
struct Page<Content: View>: View {
    var maxWidth: CGFloat = 640
    /// The page is lightly tinted with its part's colour.
    var tint: Color?
    @Environment(\.colorScheme) private var scheme
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) { content }
                .padding(Theme.edge)
                .frame(maxWidth: maxWidth)
                .frame(maxWidth: .infinity)
        }
        .background { ZStack { Theme.page; if let tint { tint.opacity(scheme == .dark ? 0.16 : 0.11) } }.ignoresSafeArea() }
    }
}

extension View {
    /// A name on a whole page or card for the screen tests. 🚨 Without `.contain` a name on a container hides
    /// every button inside it from the tests and from VoiceOver.
    func screenID(_ id: String) -> some View { accessibilityElement(children: .contain).accessibilityIdentifier(id) }
    /// A small title in the bar on iPhone and iPad (a Mac window has its own).
    func inlineTitle() -> some View {
        #if os(iOS)
        return navigationBarTitleDisplayMode(.inline)
        #else
        return self
        #endif
    }
    /// A number pad on iPhone and iPad.
    func numberPad(decimal: Bool = false) -> some View {
        #if os(iOS)
        return keyboardType(decimal ? .decimalPad : .numberPad)
        #else
        return self
        #endif
    }
    /// A sheet's size on the Mac (a sheet there is only as big as it is told).
    func macSheet(width: CGFloat = 480, height: CGFloat = 620) -> some View {
        #if os(macOS)
        return frame(minWidth: width, idealWidth: width, minHeight: height, idealHeight: height)
        #else
        return self
        #endif
    }
}

/// "1 visit" / "9 visits".
func count(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(n) \(n == 1 ? one : (many ?? one + "s"))" }

/// "13 Dec 2026" from "2026-12-13".
func niceDay(_ day: String) -> String {
    guard let d = Day.date(day) else { return day }
    return d.formatted(.dateTime.day().month(.abbreviated).year())
}

/// The version shown in the app (from the build settings).
enum AppVersion {
    static var text: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }
}

/// Ends typing in the field that has the cursor, so a number still being typed is handed over before a save.
enum Keyboard {
    @MainActor static func endEditing() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #else
        NSApp.keyWindow?.makeFirstResponder(nil)
        #endif
    }
}
