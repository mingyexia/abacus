import Foundation

package enum Problem: Error, Equatable {
    case day, future, name, duplicateName, amount, duplicate, empty, overflow
}

package struct Day: Comparable, Hashable, Sendable {
    package let key: String

    package init(_ text: String) throws {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.map(\.count) == [4, 2, 2],
              text.utf8.allSatisfy({ $0 == 45 || (48...57).contains($0) }),
              let year = Int(parts[0]), year > 0, let month = Int(parts[1]),
              (1...12).contains(month), let day = Int(parts[2]) else { throw Problem.day }
        let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        let lengths = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard (1...lengths[month - 1]).contains(day) else { throw Problem.day }
        key = text
    }

    package static func < (lhs: Day, rhs: Day) -> Bool { lhs.key < rhs.key }
}

package enum Kind: String, CaseIterable, Sendable {
    case checking, savings, retirement = "401k"
    case taxable = "taxable_brokerage", employer = "employer_brokerage"
}

package struct Account: Identifiable, Equatable, Sendable {
    package let id: UUID
    package let name: String
    package let kind: Kind
    package var key: String { Self.nameKey(name) }

    package static func nameKey(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            .precomposedStringWithCanonicalMapping
    }

    package init(id: UUID = UUID(), name: String, kind: Kind) throws {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !name.contains(where: \.isNewline) else { throw Problem.name }
        self.id = id
        self.name = trimmed
        self.kind = kind
    }
}

package enum Money {
    package static func parse(_ text: String, separator: String) throws -> Int64 {
        let negative = text.hasPrefix("-")
        let parts = String(text.dropFirst(negative ? 1 : 0)).components(separatedBy: separator)
        guard (1...2).contains(parts.count),
              parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              parts.count == 1 || parts[1].count <= 2 else { throw Problem.amount }
        let fraction = parts.count == 2 ? parts[1] : ""
        let digits = parts[0] + fraction + String(repeating: "0", count: 2 - fraction.count)
        guard let cents = Int64((negative ? "-" : "") + digits) else { throw Problem.overflow }
        return cents
    }

    package static func entry(_ cents: Int64, separator: String) -> String {
        let value = cents.magnitude
        return (cents < 0 ? "-" : "") + "\(value / 100)" + separator
            + (value % 100 < 10 ? "0" : "") + "\(value % 100)"
    }
}

package struct Balance: Identifiable, Equatable, Sendable {
    package var id: UUID { account.id }
    package let account: Account
    package let day: Day
    package let cents: Int64

    package init(_ account: Account, _ day: Day, _ cents: Int64) {
        self.account = account
        self.day = day
        self.cents = cents
    }
}

package struct Worth: Sendable, Equatable {
    package let rows: [Balance]
    package let cents: Int64
}

package func netWorth(asOf day: Day, balances: [Balance]) throws -> Worth? {
    var seen: [UUID: Set<Day>] = [:]
    var latest: [UUID: Balance] = [:]
    for row in balances {
        guard seen[row.id, default: []].insert(row.day).inserted else { throw Problem.duplicate }
        guard row.day <= day else { continue }
        if let previous = latest[row.id], previous.day > row.day { continue }
        latest[row.id] = row
    }
    guard !latest.isEmpty else { return nil }
    // Even Int.max Int64 observations fit in Int128, independent of addition order.
    let sum = latest.values.reduce(Int128.zero) { $0 + Int128($1.cents) }
    guard let cents = Int64(exactly: sum) else { throw Problem.overflow }
    let rows = latest.values.sorted {
        ($0.account.key, $0.id.uuidString) < ($1.account.key, $1.id.uuidString)
    }
    return Worth(rows: rows, cents: cents)
}

package struct Decision: Equatable, Sendable {
    package let account: Account
    package let cents: Int64? // nil is an explicit exclusion, never an unfilled field.

    package init(_ account: Account, _ cents: Int64?) {
        self.account = account
        self.cents = cents
    }
}

package struct Draft: Sendable {
    package let day: Day
    package let decisions: [Decision]
    package let worth: Worth

    package init(day: Day, today: Day, decisions: [Decision]) throws {
        guard day <= today else { throw Problem.future }
        var ids = Set<UUID>()
        var names = Set<String>()
        var balances = [Balance]()
        for row in decisions {
            guard ids.insert(row.account.id).inserted else { throw Problem.duplicate }
            guard names.insert(row.account.key).inserted else { throw Problem.duplicateName }
            if let cents = row.cents { balances.append(Balance(row.account, day, cents)) }
        }
        guard let worth = try netWorth(asOf: day, balances: balances) else { throw Problem.empty }
        self.day = day
        self.decisions = decisions
        self.worth = worth
    }
}
