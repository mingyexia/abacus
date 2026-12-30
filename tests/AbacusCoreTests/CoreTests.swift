import AbacusCore
import Foundation
import Testing

private struct Example: Decodable {
    struct Input: Decodable {
        struct Row: Decodable { let account, date: String; let cents: Int64 }
        let as_of: String
        let balances: [Row]
    }
    struct Expected: Decodable { let net_worth_cents: Int64 }
    let id: String
    let calculation: String
    let input: Input?
    let expected: Expected?

    enum CodingKeys: CodingKey { case id, calculation, input, expected }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(String.self, forKey: .id)
        calculation = try fields.decode(String.self, forKey: .calculation)
        input = calculation == "net_worth" ? try fields.decode(Input.self, forKey: .input) : nil
        expected = calculation == "net_worth" ? try fields.decode(Expected.self, forKey: .expected) : nil
    }
}

@Test func productionExamples() throws {
    let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "examples.json")
    let examples = try JSONDecoder().decode([Example].self, from: Data(contentsOf: file))
        .filter { $0.calculation == "net_worth" }
    #expect(Set(examples.map(\.id)).isSuperset(of: [
        "latest-balance-per-account-on-or-before-date", "zero-replaces-previous-balance"
    ]))
    for example in examples {
        let input = try #require(example.input)
        let expected = try #require(example.expected).net_worth_cents
        var accounts: [String: Account] = [:]
        let rows = try input.balances.map { row in
            let account = try accounts[row.account] ?? Account(name: row.account, kind: .checking)
            accounts[row.account] = account
            return Balance(account, try Day(row.date), row.cents)
        }
        for order in [rows, rows.reversed().map { $0 }] {
            let actual = try netWorth(asOf: Day(input.as_of), balances: order)?.cents
            #expect(actual == expected, "\(example.id) expected \(expected), got \(String(describing: actual))")
        }
    }
}

@Test func arithmetic() throws {
    let day = try Day("2024-02-29")
    func total(_ values: [Int64]) throws -> Int64? {
        let rows = try values.enumerated().map { index, cents in
            Balance(try Account(name: "A\(index)", kind: .savings), day, cents)
        }
        return try netWorth(asOf: day, balances: rows)?.cents
    }
    #expect(try total([]) == nil)
    #expect(try total([0, 0]) == 0)
    #expect(try total([1]) == 1)
    #expect(try total([-1]) == -1)
    #expect(try total([.min]) == Int64.min)
    #expect(try total([.max, 1, -1]) == Int64.max)
    #expect(try total([-1, 1, .max]) == Int64.max)
    #expect(throws: Problem.overflow) { try total([.max, 1]) }
    #expect(throws: Problem.overflow) { try total([.min, -1]) }
    let row = Balance(try Account(name: "A", kind: .checking), day, 1)
    #expect(try netWorth(asOf: Day("2024-02-28"), balances: [row]) == nil)
    #expect(throws: Problem.duplicate) { try netWorth(asOf: day, balances: [row, row]) }
}

@Test func inputValidation() throws {
    for text in ["2023-02-29", "1900-02-29", "2026-04-31", "2026-1-01", "0000-00-00", "2026-01-32"] {
        #expect(throws: Problem.day) { try Day(text) }
    }
    for text in ["", "-1.", ".1", "1,000", "1e2", "1.234", " 2", "+3", "1.2.3", "92233720368547758.08"] {
        #expect(throws: (any Error).self) { try Money.parse(text, separator: ".") }
    }
    #expect(try Money.parse("-1,2", separator: ",") == -120)
    for cents: Int64 in [.min, .max, -1, 0, 1] {
        #expect(try Money.parse(Money.entry(cents, separator: ","), separator: ",") == cents)
    }
    let day = try Day("2026-01-01")
    let a = try Account(name: " Café ", kind: .savings)
    let b = try Account(name: "CAFE\u{301}", kind: .checking)
    #expect(a.name == "Café")
    for name in [" ", "A\nB"] {
        #expect(throws: Problem.name) { try Account(name: name, kind: .savings) }
    }
    #expect(throws: Problem.duplicateName) {
        try Draft(day: day, today: day, decisions: [Decision(a, 1), Decision(b, 1)])
    }
    #expect(throws: Problem.duplicate) {
        try Draft(day: day, today: day, decisions: [Decision(a, 1), Decision(a, nil)])
    }
    #expect(throws: Problem.empty) { try Draft(day: day, today: day, decisions: [Decision(a, nil)]) }
    #expect(throws: Problem.future) {
        try Draft(day: Day("2026-01-02"), today: day, decisions: [Decision(a, 1)])
    }
}
