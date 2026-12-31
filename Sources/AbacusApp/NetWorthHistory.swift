import AbacusCore
import AbacusStore
import Charts
import SwiftUI

struct NetWorthHistory: View {
    let totals: [SnapshotTotal]
    @State private var selectedDay: Day?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Net worth history").font(.headline).accessibilityAddTraits(.isHeader)
            if let first = totals.first, let latest = totals.last {
                let selected = totals.first { $0.day == selectedDay } ?? latest
                let amount = SummaryValue(text: currency(selected.cents), size: 16)
                    .accessibilityLabel("Net worth on \(selected.day.label)")
                    .accessibilityValue(currency(selected.cents))
                ViewThatFits(in: .horizontal) {
                    HStack {
                        dateControl(selected.day).fixedSize()
                        Spacer(minLength: 8)
                        amount.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        dateControl(selected.day)
                        amount
                    }
                }
                chart(from: first.plotDate, to: latest.plotDate, selected: selected)
            } else {
                Text("Save snapshots on different dates to see how your net worth changes.")
                    .foregroundStyle(Pacific.secondary)
            }
        }
        .pacificCard()
    }

    @ViewBuilder
    private func dateControl(_ day: Day) -> some View {
        if totals.count > 1 {
            Picker("Snapshot date", selection: Binding(get: { day }, set: { selectedDay = $0 })) {
                ForEach(totals) { total in
                    Text(total.day.label).tag(total.day)
                }
            }
            .labelsHidden()
            .textSelection(.disabled)
            .background(PickerCopyMenu(value: day.label))
        } else {
            Text(day.label).foregroundStyle(Pacific.secondary)
        }
    }

    private func chart(from start: Date, to end: Date, selected: SnapshotTotal) -> some View {
        let duration = end.timeIntervalSince(start)
        let secondsPerDay: TimeInterval = 86_400
        let padding = max(secondsPerDay, duration * 0.04)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let dateStyle = Date.FormatStyle(calendar: calendar, timeZone: .gmt).month(.abbreviated)
        let tickDate = duration > 90 * secondsPerDay ? dateStyle.year() : dateStyle.day()
        let dateLabel = AxisValueLabel(format: tickDate, collisionResolution: .greedy)
            .foregroundStyle(Pacific.secondary)
        let dateTicks: AxisMarkValues = duration < 7 * secondsPerDay
            ? .stride(by: .day, calendar: calendar)
            : .automatic(desiredCount: 4)
        let tickMoney = FloatingPointFormatStyle<Double>.Currency(code: "USD")
            .notation(.compactName).precision(.fractionLength(0...2))

        return Chart {
            if totals.count > 1 {
                ForEach(totals) { total in
                    AreaMark(x: .value("Date", total.plotDate), y: .value("Net worth", total.plotDollars))
                        .foregroundStyle(Pacific.blue.opacity(0.10))
                        .accessibilityHidden(true)
                }
                ForEach(totals) { total in
                    LineMark(x: .value("Date", total.plotDate), y: .value("Net worth", total.plotDollars))
                        .foregroundStyle(Pacific.blue)
                        .accessibilityHidden(true)
                }
                RuleMark(x: .value("Selected date", selected.plotDate))
                    .foregroundStyle(Pacific.blue.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .accessibilityHidden(true)
            }
            ForEach(totals) { total in
                PointMark(x: .value("Date", total.plotDate), y: .value("Net worth", total.plotDollars))
                    .foregroundStyle(Pacific.blue)
                    .symbolSize(total.day == selected.day ? 64 : 25)
                    .accessibilityLabel(total.day.label)
                    .accessibilityValue(currency(total.cents))
            }
        }
        .chartXScale(domain: start.addingTimeInterval(-padding)...end.addingTimeInterval(padding))
        .chartXAxis {
            if totals.count == 1 {
                AxisMarks(values: [start]) { dateLabel }
            } else {
                AxisMarks(values: dateTicks) { dateLabel }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) {
                AxisGridLine().foregroundStyle(Pacific.divider)
                AxisValueLabel(format: tickMoney).foregroundStyle(Pacific.secondary)
            }
        }
        .chartGesture { proxy in
            SpatialTapGesture().onEnded { tap in
                guard let date: Date = proxy.value(atX: tap.location.x) else { return }
                selectedDay = totals.min {
                    abs($0.plotDate.timeIntervalSince(date)) < abs($1.plotDate.timeIntervalSince(date))
                }?.day
            }
        }
        .frame(height: 195)
        .environment(\.timeZone, .gmt)
        .accessibilityLabel("Net worth by snapshot date")
        .textSelection(.disabled)
    }
}

private extension SnapshotTotal {
    var plotDate: Date { day.date(in: .gmt) }
    var plotDollars: Double { Double(cents) / 100 }
}
