import SwiftUI
import Charts
import GarageCore

/// What each year cost (green): a chart, then every year slice by slice, for all vehicles or one.
struct CostsScreen: View {
    @EnvironmentObject private var store: Store
    /// nil = all.
    @State private var vehicleID: String? = nil

    var body: some View {
        let vehicles = store.data.liveVehicles
        // A vehicle removed while chosen: back to all.
        let chosen = vehicles.contains { $0.id == vehicleID } ? vehicleID : nil
        let years = Costs.years(store.data, vehicleID: chosen)
        Page {
            if vehicles.count > 3 {
                ScrollView(.horizontal, showsIndicators: false) { choices(vehicles, chosen: chosen, width: 130) }
            } else {
                choices(vehicles, chosen: chosen, width: nil)
            }
            if years.isEmpty {
                Card {
                    Text("No costs yet. Add a visit with its cost and the year shows here.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("costs-empty")
            } else {
                Card { chart(years) }
                ForEach(years) { yearCard($0) }
                Text("A visit counts in the year of its day. Fuel is not in the app.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
            }
        }
        .navigationTitle("Cost per year")
        .inlineTitle()
        .tint(Theme.cost)
        .screenID("costs-screen")
    }

    private func choices(_ vehicles: [Vehicle], chosen: String?, width: CGFloat?) -> some View {
        HStack(spacing: Theme.gap) {
            ChoiceButton(title: "All", symbol: nil, chosen: chosen == nil, colour: Theme.cost, id: "costs-all") { vehicleID = nil }
                .frame(width: width)
            ForEach(vehicles) { v in
                ChoiceButton(title: v.name, symbol: nil, chosen: chosen == v.id, colour: Theme.vehicle(v), id: "costs-vehicle-\(v.id)") { vehicleID = v.id }
                    .frame(width: width)
            }
        }
    }

    private func chart(_ years: [Costs.Year]) -> some View {
        let oldestFirst = Array(years.reversed())
        let kinds = CostKind.allCases.filter { k in years.contains { y in y.slices.contains { $0.kind == k } } }
        return Chart {
            ForEach(oldestFirst) { y in
                ForEach(y.slices, id: \.kind) { slice in
                    BarMark(x: .value("Year", String(y.year)), y: .value("Kronor", slice.sum))
                        .foregroundStyle(by: .value("Kind", slice.kind.title))
                }
            }
        }
        .chartForegroundStyleScale(domain: kinds.map(\.title), range: kinds.map { Color(hex: $0.hex) })
        .chartXScale(domain: oldestFirst.map { String($0.year) })
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let kronor = value.as(Double.self) { Text(Money.grouped(Int(kronor))) }
                }
            }
        }
        .frame(height: 220)
        .accessibilityIdentifier("costs-chart")
    }

    private func yearCard(_ year: Costs.Year) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.gap) {
                HStack {
                    Text(String(year.year)).font(.headline)
                    Spacer(minLength: 4)
                    Text(Money.text(year.total)).font(.body.weight(.bold)).monospacedDigit()
                        .accessibilityIdentifier("costs-total-\(year.year)")
                }
                ForEach(year.slices, id: \.kind) { slice in
                    HStack(spacing: 8) {
                        IconBadge(symbol: slice.kind.symbol, colour: Color(hex: slice.kind.hex), size: 26)
                        Text(slice.kind.title).font(.subheadline)
                        Spacer(minLength: 4)
                        Text(Money.text(slice.sum)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
        }
        .screenID("costs-year-\(year.year)")
    }
}
