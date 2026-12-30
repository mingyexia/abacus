import SwiftUI
@testable import AbacusApp
import AbacusCore
import AbacusStore
import Foundation
import Testing

@Test func fieldErrorsFollowReadingOrder() {
    let saved = Entry(name: "Travel", kind: .savings, amount: "0", existing: true)
    var last = Entry(name: " travel ")
    let invalid = Validation([saved, last])
    #expect(invalid.first == .name(last.id))
    #expect(invalid.errors.count == 3)
    last.name = "Reserve"
    last.kind = .savings
    #expect(Validation([saved, last]).first == .amount(last.id))
    last.amount = "-1\(decimalMark)20"
    let valid = Validation([saved, last])
    #expect(valid.errors.isEmpty)
    #expect(valid.decisions.map(\.cents) == [0, -120])
}

@Test func dateSpecificFormAndReview() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let store = try Store(Edition.dev.location(in: dir))
    let day = try Day("2026-01-31")
    let next = try Day("2026-03-31")
    let initial = try await Entry.load(store.editor(day))
    #expect(initial.count == 1)
    #expect(initial.first?.existing == false)

    let accounts = try ["A", "B", "C"].map { try Account(name: $0, kind: .savings) }
    let first = try Draft(day: day, today: next, decisions: [
        Decision(accounts[0], 0), Decision(accounts[1], 150)
    ])
    try await store.save(Save(first, replacing: nil))
    let later = try Draft(day: next, today: next, decisions: [
        Decision(accounts[0], nil), Decision(accounts[1], nil), Decision(accounts[2], 500)
    ])
    try await store.save(Save(later, replacing: nil))
    let data = try await store.editor(day)
    let old = try #require(data.saved)
    let correction = Entry.load(data)
    #expect(correction.map(\.excluded) == [false, false, true])
    #expect(correction.map(\.last) == [day, day, nil])
    #expect(Validation(correction).decisions.map(\.cents) == [0, 150, nil])
    let unchanged = try Draft(day: day, today: next, decisions: Validation(correction).decisions)
    #expect(Change.review(unchanged, against: old).isEmpty)

    let changed = try Draft(day: day, today: next, decisions: [
        Decision(accounts[0], nil), Decision(accounts[1], 100), Decision(accounts[2], 50)
    ])
    let diff = Change.review(changed, against: old)
    #expect(changed.worth.cents == old.worth.cents)
    #expect(diff.map(\.before) == [0, 150, nil])
    #expect(diff.map(\.after) == [nil, 100, 50])

    let blank = try await Entry.load(store.editor(Day("2026-02-28")))
    #expect(blank.count == 3)
    #expect(blank.allSatisfy { $0.amount.isEmpty && !$0.excluded })
    #expect(Validation(blank).errors.count == 3)
}

@Test func changingDateKeepsUnsubmittedAccountsAndPartialAmounts() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let store = try Store(Edition.dev.location(in: dir))
    let first = try Day("2026-03-31")
    let earlier = try Day("2026-01-31")
    var form = SnapshotForm()
    form.select(try await store.editor(first))
    form.entries[0].name = "Everyday"
    form.entries[0].kind = .checking
    form.entries[0].amount = "123\(decimalMark)"
    form.entries.append(Entry(name: "Travel", kind: .savings, amount: "-"))
    let draft = form.entries

    form.select(try await store.editor(earlier))
    #expect(form.entries == draft)
    #expect(form.dirty)
    form.entries[0].amount = "125"
    form.select(try await store.editor(first))
    #expect(form.entries.first?.amount == "125")
    #expect(form.entries.last?.id == draft.last?.id)
    #expect(try await store.latest() == nil)
    #expect(try await store.editor(earlier).accounts.isEmpty)
}

@Test func changedDateRefreshesHistoryAndReviewWithoutWriting() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let store = try Store(Edition.dev.location(in: dir))
    let jan = try Day("2026-01-31")
    let feb = try Day("2026-02-28")
    let mar = try Day("2026-03-31")
    let accounts = try ["A", "B", "C"].map { try Account(name: $0, kind: .savings) }
    let first = Save(try Draft(day: jan, today: mar, decisions: [
        Decision(accounts[0], 100), Decision(accounts[1], 200), Decision(accounts[2], 300)
    ]), replacing: nil)
    try await store.save(first)
    var form = SnapshotForm()
    form.select(try await store.editor(mar))
    form.entries[0].amount = "4"
    form.entries[1].excluded = true
    form.select(try await store.editor(jan))
    let old = try #require(form.saved)
    #expect(old.id == first.id)
    #expect(form.entries.map(\.last) == [jan, jan, jan])
    #expect(form.entries[1].excluded)
    let input = Validation(form.entries)
    let draft = try Draft(day: jan, today: mar, decisions: input.decisions)
    #expect(Change.review(draft, against: old).map(\.after) == [400, nil])
    #expect(try await store.latest() == old)

    form.select(try await store.editor(feb))
    #expect(form.saved == nil)
    #expect(form.entries[0].amount == "4")
    #expect(form.entries[1].excluded)
    #expect(form.entries[2].amount.isEmpty)
    #expect(try await store.latest() == old)
}

@Test func crossingMatchingSavedDatePreservesInputUntilSubmission() async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let store = try Store(Edition.dev.location(in: dir))
    let jan = try Day("2026-01-31")
    let feb = try Day("2026-02-28")
    let mar = try Day("2026-03-31")
    let account = try Account(name: "Reserve", kind: .savings)
    let saved = Save(try Draft(day: feb, today: mar, decisions: [Decision(account, 300)]), replacing: nil)
    try await store.save(saved)

    var form = SnapshotForm()
    form.select(try await store.editor(mar))
    form.entries[0].amount = Money.entry(300, separator: decimalMark)
    form.select(try await store.editor(feb))
    form.select(try await store.editor(jan))
    #expect(form.entries[0].amount == Money.entry(300, separator: decimalMark))
    #expect(form.entries[0].last == nil)
    #expect(form.saved == nil)
    form.entries[0].amount = "5"
    let draft = try Draft(day: jan, today: mar, decisions: Validation(form.entries).decisions)
    try await store.save(Save(draft, replacing: form.saved?.id))
    #expect(try await store.editor(jan).saved?.worth.cents == 500)
    #expect(try await store.editor(feb).saved?.id == saved.id)
    #expect(try await store.editor(mar).saved == nil)
}

@MainActor @Test func formattedBalanceOnBlurKeepsEditableCents() throws {
    let input = "975\(decimalMark)25"
    var raw = input
    let binding = Binding(get: { raw }, set: { raw = $0 })
    let display = MoneyField(text: binding, editing: false).displayedText
    #expect(display.wrappedValue == currency(97525))
    // AppKit can send the displayed string back while ending field editing.
    display.wrappedValue = display.wrappedValue
    #expect(raw == input)
    let editing = MoneyField(text: binding, editing: true).displayedText
    #expect(try Money.parse(editing.wrappedValue, separator: decimalMark) == 97525)
    editing.wrappedValue = "-"
    #expect(raw == "-")
}

@MainActor @Test func copyPreservesDisplayedText() {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    for value in ["Café – Reserve", currency(-97525), "Last updated May 31, 2026", "Review Changes"] {
        copyText(value, to: board)
        #expect(board.string(forType: .string) == value)
    }
}
