import AbacusCore
import AbacusStore
import SwiftUI

extension Kind {
    var label: String {
        switch self {
        case .checking: "Checking"
        case .savings: "Savings"
        case .retirement: "401(k)"
        case .taxable: "Taxable brokerage"
        case .employer: "Employer brokerage"
        }
    }
}

extension Day {
    static func local(_ date: Date) -> Day {
        let calendar = Calendar(identifier: .gregorian)
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        // Dates supplied by the picker and local clock are valid calendar days.
        return try! Day(String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!))
    }

    var date: Date { date(in: .current) }

    func date(in timeZone: TimeZone) -> Date {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from:
            DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))!
    }

    var label: String { date.formatted(date: .long, time: .omitted) }
}

func currency(_ cents: Int64) -> String {
    (Decimal(cents) / 100).formatted(.currency(code: "USD").precision(.fractionLength(2)))
}

enum Pacific {
    private static func asset(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let value = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(value >> 16) / 255,
                           green: CGFloat(value >> 8 & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
    }

    static let blue = asset(0x1764EB, 0x70ADFF)
    static let canvas = asset(0xF6F8FC, 0x13151B)
    static let card = asset(0xFFFFFF, 0x1D2028)
    static let ink = asset(0x182130, 0xF5F6FD)
    static let secondary = asset(0x536074, 0xB5BFD1)
    static let divider = asset(0xE1E6ED, 0x383D49)
    static let shape = RoundedRectangle(cornerRadius: 12)
}

extension View {
    func pacificCard(tinted: Bool = false) -> some View {
        let surface = tinted ? Pacific.card.mix(with: Pacific.blue, by: 0.08) : Pacific.card
        let border = tinted ? Pacific.card.mix(with: Pacific.blue, by: 0.23) : Pacific.divider
        return frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(surface, in: Pacific.shape)
            .overlay(Pacific.shape.strokeBorder(border).allowsHitTesting(false))
    }
}

struct SummaryValue: View {
    let text: String
    var size: CGFloat = 24
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .semibold)).monospacedDigit()
            .foregroundStyle(contrast == .increased ? Pacific.ink : Pacific.blue.mix(with: Pacific.ink, by: 0.23))
    }
}

struct MetricCard: View {
    let title: String
    let cents: Int64
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            ViewThatFits(in: .horizontal) {
                HStack { amount.fixedSize(); Spacer(minLength: 16); caption.fixedSize() }
                VStack(alignment: .leading) { amount; caption }
            }
        }
        .pacificCard(tinted: true)
        .accessibilityElement(children: .combine)
    }

    private var caption: some View {
        Text(detail).foregroundStyle(Pacific.secondary).monospacedDigit()
    }

    private var amount: some View {
        SummaryValue(text: currency(cents), size: 36)
            .lineLimit(1).minimumScaleFactor(0.4)
    }
}

struct BalanceTable: View {
    let rows: [Balance]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 12) {
                GridRow {
                    Text("Account")
                    Text("Type")
                    Text("Balance").gridColumnAlignment(.trailing)
                    Text("Last updated")
                }.font(.headline)
                ForEach(rows) { row in
                    Divider().overlay(Pacific.divider)
                    GridRow {
                        Text(row.account.name)
                        Text(row.account.kind.label)
                        Text(currency(row.cents)).monospacedDigit()
                        Text(row.day.label).foregroundStyle(Pacific.secondary)
                    }.accessibilityElement(children: .combine)
                }
            }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(row.account.name).font(.headline)
                        Text(row.account.kind.label)
                        Text(currency(row.cents)).monospacedDigit()
                        Text("Last updated \(row.day.label)").foregroundStyle(Pacific.secondary)
                    }.accessibilityElement(children: .combine)
                    if row.id != rows.last?.id { Divider() }
                }
            }
        }
        .pacificCard()
    }
}
