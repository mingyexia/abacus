import AbacusCore
import AbacusStore
import Foundation

let decimalMark = Locale.current.decimalSeparator ?? "."

struct Entry: Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var kind: Kind?
    var amount = ""
    var excluded = false
    var existing = false
    var last: Day?
}

enum Field: Hashable {
    case name(UUID), kind(UUID), amount(UUID), include(UUID)
}

extension Entry {
    static func load(_ data: EditorData) -> [Entry] {
        let amounts = Dictionary(uniqueKeysWithValues: (data.saved?.worth.rows ?? []).map { ($0.id, $0.cents) })
        var loaded = data.accounts.map { account in
            Entry(id: account.id, name: account.name, kind: account.kind,
                  amount: amounts[account.id].map { Money.entry($0, separator: decimalMark) } ?? "",
                  excluded: data.saved != nil && amounts[account.id] == nil,
                  existing: true, last: data.lastUpdates[account.id])
        }
        if loaded.isEmpty { loaded.append(Entry()) }
        return loaded
    }
}

struct Validation {
    var first: Field?
    var errors: [Field: String] = [:]
    var decisions: [Decision] = []

    init(_ entries: [Entry]) {
        var names = Set(entries.filter(\.existing).map { Account.nameKey($0.name) })
        func invalid(_ key: Field, _ message: String) {
            if first == nil { first = key }
            errors[key] = message
        }
        for row in entries {
            let key = Account.nameKey(row.name)
            if key.isEmpty || row.name.contains(where: \.isNewline) {
                invalid(.name(row.id), "Enter a single-line nickname.")
            } else if !row.existing && !names.insert(key).inserted {
                invalid(.name(row.id), "Use a distinct nickname or enter the balance in the existing row.")
            }
            if row.kind == nil { invalid(.kind(row.id), "Choose an account type.") }
            let cents = try? Money.parse(row.amount, separator: decimalMark)
            if !row.excluded && cents == nil {
                invalid(.amount(row.id), row.amount.isEmpty ?
                    (row.existing ? "Enter a balance, type 0 or select Doesn’t apply on this date." :
                        "Enter a balance, type 0 or remove this account.") :
                    "Use an amount in range, such as -12\(decimalMark)34, without grouping or fractional cents.")
            }
            if let kind = row.kind, let account = try? Account(id: row.id, name: row.name, kind: kind) {
                decisions.append(Decision(account, row.excluded ? nil : cents))
            }
        }
    }
}

struct Change: Identifiable {
    let account: Account
    let before: Int64?
    let after: Int64?
    var id: UUID { account.id }

    static func review(_ draft: Draft, against old: Snapshot) -> [Change] {
        let amounts = Dictionary(uniqueKeysWithValues: old.worth.rows.map { ($0.id, $0.cents) })
        return draft.decisions.compactMap { row in
            let before = amounts[row.account.id]
            guard before != row.cents else { return nil }
            return Change(account: row.account, before: before, after: row.cents)
        }
    }
}

struct SnapshotForm {
    var entries: [Entry] = []
    private(set) var saved: Snapshot?
    private var original: [Entry] = []
    // Keep a user's edit even when it happens to match a date visited in between.
    private var carried = Set<UUID>()

    var dirty: Bool { entries != original }

    mutating func select(_ data: EditorData) {
        let keepDraft = dirty || !carried.isEmpty
        let previous = Dictionary(uniqueKeysWithValues: original.map { ($0.id, $0) })
        let edited = entries.filter { carried.contains($0.id) || previous[$0.id] != $0 }
        let additions = entries.filter { !$0.existing }
        original = Entry.load(data)
        saved = data.saved
        guard keepDraft else {
            entries = original
            return
        }

        let edits = Dictionary(uniqueKeysWithValues: edited.filter(\.existing).map { ($0.id, $0) })
        carried = Set(edits.keys)
        // Rebase edited rows on the selected date's roster and last-update dates.
        entries = original.filter(\.existing).map { row in
            guard let edit = edits[row.id] else { return row }
            var updated = row
            updated.amount = edit.amount
            updated.excluded = edit.excluded
            return updated
        } + additions
    }

    // A stale save must keep the entire submitted draft for a fresh review.
    mutating func refresh(_ data: EditorData) {
        original = Entry.load(data)
        saved = data.saved
        let ids = Set(entries.map(\.id))
        for var row in original where row.existing && !ids.contains(row.id) {
            row.amount = ""
            row.excluded = false
            entries.append(row)
        }
        for index in entries.indices where entries[index].existing {
            entries[index].last = data.lastUpdates[entries[index].id]
        }
    }
}
