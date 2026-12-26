import SwiftUI
import GarageCore

@main
struct GarageApp: App {
    @StateObject private var store = Store()
    @StateObject private var nav = Nav()
    @StateObject private var reminding = Reminding()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store).environmentObject(nav).environmentObject(reminding)
                .modifier(TestLook())
                // A file opened with the app goes to the window that is there, never to a second one.
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                #if os(macOS)
                .frame(minWidth: 420, minHeight: 560)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 980, height: 760)
        // One window: the app keeps one place (which screen, which page with Save is open) for itself, so a
        // second window would only mirror the first — and an alert could show in the wrong one.
        .commands { CommandGroup(replacing: .newItem) { } }
        #endif
    }
}

/// `-look dark` / `-look light` force the look for pictures (simulators turn dark by themselves after sunset).
private struct TestLook: ViewModifier {
    private static let forced: ColorScheme? = {
        let v = LaunchArg.value("-look")
        return v == "dark" ? .dark : v == "light" ? .light : nil
    }()
    func body(content: Content) -> some View { content.preferredColorScheme(TestLook.forced) }
}

/// "Not saved": a change that could not be kept. On the main window and on every page with Save — an alert on
/// the window behind never shows over an open sheet, so each sheet carries its own.
private struct NotSavedAlert: ViewModifier {
    let onSheet: Bool
    @EnvironmentObject private var store: Store
    func body(content: Content) -> some View {
        content.alert("Not saved", isPresented: Binding(get: { store.notSaved != nil && store.sheetsOpen == (onSheet ? 1 : 0) },
                                                         set: { if !$0 { store.notSaved = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(store.notSaved ?? "") }
        .onAppear { if onSheet { store.sheetsOpen += 1 } }
        .onDisappear { if onSheet { store.sheetsOpen = max(0, store.sheetsOpen - 1) } }
    }
}
extension View {
    func notSavedAlert(onSheet: Bool = true) -> some View { modifier(NotSavedAlert(onSheet: onSheet)) }
}

/// The value of a launch argument, written `-open vehicle` (simulators) or `-open:vehicle` (the Mac).
/// On the Mac a bare word after an argument is taken for a file to open, and the app then shows no window
/// at all — so Mac pictures use the joined form.
enum LaunchArg {
    static func value(_ name: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        if let joined = a.first(where: { $0.hasPrefix(name + ":") }) { return String(joined.dropFirst(name.count + 1)) }
        guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
}

/// Every page behind the first one.
enum Route: Hashable {
    case vehicle(String), tyres(String)
    case costs, workshops
    case settings, guide, whatsNew, copies
}

/// Every page with Cancel and Save. One at a time, over whatever page is showing.
enum Sheet: Identifiable, Equatable {
    /// A new visit: for a vehicle (nil = choose one), and, with an item, as that item's "Done".
    case newVisit(vehicleID: String?, itemID: String?)
    case editVisit(String)
    case newItem(vehicleID: String)
    case editItem(String)
    case newVehicle
    case editVehicle(String)
    case newTyreSet(vehicleID: String)
    case editTyreSet(String)
    case card(vehicleID: String)
    /// A new workshop; `name` is a name that so far only stands in visits.
    case newWorkshop(name: String)
    case editWorkshop(String)
    case newMention(vehicleID: String)
    case editMention(String)
    var id: String { "\(self)" }
}

/// Where the app is: the pages on top of the first screen, and the page with Save that is open.
@MainActor
final class Nav: ObservableObject {
    @Published var path: [Route] = []
    @Published var sheet: Sheet?
    func open(_ r: Route) { path.append(r) }
    func back() { if !path.isEmpty { path.removeLast() } }
    func home() { path = [] }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject private var reminding: Reminding
    @Environment(\.scenePhase) private var phase
    @State private var opened = false
    /// What to say after a file was opened with the app and could not be shown.
    @State private var openNote: String?

    var body: some View {
        NavigationStack(path: $nav.path) {
            HomeScreen()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .vehicle(let id): VehicleScreen(vehicleID: id)
                    case .tyres(let id): TyresScreen(vehicleID: id)
                    case .costs: CostsScreen()
                    case .workshops: WorkshopsScreen()
                    case .settings: SettingsScreen()
                    case .guide: GuideView()
                    case .whatsNew: WhatsNewView()
                    case .copies: SafetyCopiesScreen()
                    }
                }
        }
        .partTint(Theme.vehicle(store.data.liveVehicles.first))
        .notSavedAlert(onSheet: false)
        // A copy to read has no page with Save.
        .sheet(item: Binding(get: { store.isReader ? nil : nav.sheet }, set: { nav.sheet = $0 })) { sheet in
            Group {
                switch sheet {
                case .newVisit(let vehicleID, let itemID): VisitSheet(visitID: nil, vehicleID: vehicleID, itemID: itemID)
                case .editVisit(let id): VisitSheet(visitID: id, vehicleID: nil, itemID: nil)
                case .newItem(let vehicleID): ItemSheet(itemID: nil, vehicleID: vehicleID)
                case .editItem(let id): ItemSheet(itemID: id, vehicleID: nil)
                case .newVehicle: VehicleSheet(vehicleID: nil)
                case .editVehicle(let id): VehicleSheet(vehicleID: id)
                case .newTyreSet(let vehicleID): TyreSheet(setID: nil, vehicleID: vehicleID)
                case .editTyreSet(let id): TyreSheet(setID: id, vehicleID: nil)
                case .card(let vehicleID): CardSheet(vehicleID: vehicleID)
                case .newWorkshop(let name): WorkshopSheet(workshopID: nil, startName: name)
                case .editWorkshop(let id): WorkshopSheet(workshopID: id, startName: "")
                case .newMention(let vehicleID): MentionSheet(mentionID: nil, vehicleID: vehicleID)
                case .editMention(let id): MentionSheet(mentionID: id, vehicleID: nil)
                }
            }
            .environmentObject(store).environmentObject(nav).environmentObject(reminding)
            .modifier(TestLook())
        }
        .onAppear { store.firstScreenShown(); openForPictures(); reminding.follow(store) }
        // A copy to read, opened from Messages, Mail, AirDrop or Files.
        .onOpenURL { url in
            guard url.isFileURL else { return }
            switch store.takeIn(url) {
            case .reading: nav.sheet = nil; nav.home()
            case .ownGarage: nav.sheet = nil; openNote = "This file is a copy to read. This \(Device.word) has its own garage, which stays as it is."
            case .unreadable: openNote = "This file could not be read."
            }
        }
        .alert("Copy to read", isPresented: Binding(get: { openNote != nil }, set: { if !$0 { openNote = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(openNote ?? "") }
        .onChange(of: phase) { _, new in
            if new == .active { store.cameToFront(); reminding.cameToFront(store.data) }
            else {
                store.flush()
                if new == .background { store.wentToBack() }
            }
        }
    }

    /// `-open vehicle|van|tyres|costs|workshops|settings|guide|whatsnew|copies` opens on that page and
    /// `-sheet visit|done|editvisit|item|newitem|vehicle|newvehicle|tyre|card|workshop|mention` opens that page with Save (pictures and screen tests).
    private func openForPictures() {
        guard !opened else { return }
        opened = true
        guard store.isTestRun else { return }
        let vehicles = store.data.liveVehicles
        let first = vehicles.first?.id, second = vehicles.dropFirst().first?.id ?? vehicles.first?.id
        switch LaunchArg.value("-open") {
        case "vehicle": if let first { nav.path = [.vehicle(first)] }
        case "van": if let second { nav.path = [.vehicle(second)] }
        case "tyres": if let first { nav.path = [.vehicle(first), .tyres(first)] }
        case "costs": nav.path = [.costs]
        case "workshops": nav.path = [.workshops]
        case "settings": nav.path = [.settings]
        case "guide": nav.path = [.settings, .guide]
        case "whatsnew": nav.path = [.settings, .whatsNew]
        case "copies": nav.path = [.settings, .copies]
        default: break
        }
        guard let first else { if LaunchArg.value("-sheet") == "newvehicle" { nav.sheet = .newVehicle }; return }
        let rows = Due.rows(store.data, vehicleID: first)
        switch LaunchArg.value("-sheet") {
        case "visit": nav.sheet = .newVisit(vehicleID: first, itemID: nil)
        case "done": if let r = rows.first { nav.sheet = .newVisit(vehicleID: first, itemID: r.item.id) }
        case "editvisit": if let v = store.data.visits(of: first).first(where: { !$0.papers.isEmpty }) ?? store.data.visits(of: first).first { nav.sheet = .editVisit(v.id) }
        case "item": if let r = rows.first(where: { $0.item.knownKind == .service }) ?? rows.first { nav.sheet = .editItem(r.item.id) }
        case "newitem": nav.sheet = .newItem(vehicleID: first)
        case "vehicle": nav.sheet = .editVehicle(first)
        case "newvehicle": nav.sheet = .newVehicle
        case "tyre": if let s = store.data.tyreSets(of: first).last { nav.sheet = .editTyreSet(s.id) }
        case "card": nav.sheet = .card(vehicleID: first)
        case "workshop": if let w = store.data.liveWorkshops.last { nav.sheet = .editWorkshop(w.id) }
        case "mention": nav.sheet = .newMention(vehicleID: first)
        default: break
        }
    }
}
