#if ABACUS_UI_TEST
import AppKit
import AbacusCore
import AbacusStore

struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

// Compiled only into the signed UI test bundle. Use the real App, Window, sheet
// and delegate. AppKit events stay inside this process even if focus changes.
@MainActor
enum NativeChecks {
    static let environment = ProcessInfo.processInfo.environment
    static let database: URL = {
        guard Bundle.main.bundleIdentifier == "com.mingyexia.abacus.uitests",
              let id = UUID(uuidString: environment["ABACUS_RUN"] ?? "")
        else { fatalError("Missing UI test identity or run ID") }
        return URL.temporaryDirectory.appending(path: id.uuidString).appending(path: "test.sqlite")
    }()

    static func log(_ line: String) {
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }

    static func run() async {
        do {
            guard !NSScreen.screens.isEmpty, CGSessionCopyCurrentDictionary() != nil else {
                throw Failure("An active macOS desktop session is required")
            }
            NSApp.activate(ignoringOtherApps: true)
            let main = try await wait("active app window") { NSApp.isActive ? NSApp.mainWindow : nil }
            if environment["ABACUS_FAULT"] == "crash" { fatalError("Deliberate UI test crash") }
            let today = Day.local(.now)
            if environment["ABACUS_PHASE"] == "reopen" {
                try await dashboard(main, today, corrected: true)
                try await history(main, today)
                try FileManager.default.removeItem(at: database.deletingLastPathComponent())
                log("PASS reopen")
                NSApp.terminate(nil)
            } else {
                try await exercise(main, today)
            }
        } catch {
            log("FAIL: \(error)")
            exit(1)
        }
    }

    static func exercise(_ main: NSWindow, _ today: Day) async throws {
        try await expect(main, "Record your first snapshot", "Net worth history",
                         "Save snapshots on different dates to see how your net worth changes.")
        let empty = try Data(contentsOf: database)
        try await capture(main, "first-launch")
        let sheet = try await editor(main)
        try await add(in: sheet)
        try await type("Temporary", in: sheet, at: 2)
        let remove = buttons(sheet).filter { $0.keyEquivalent.isEmpty && $0.bounds.height < 25 }
        guard remove.count == 2, let last = remove.last else { throw Failure("Missing Remove Account") }
        last.performClick(nil)
        await settle()
        try draft(sheet, ["", ""])
        try await type("Everyday", in: sheet, at: 0)
        try await choose("Checking", in: sheet, at: 0)
        try await type("1250.50", in: sheet, at: 1)
        try await add(in: sheet)
        try await type("Reserve", in: sheet, at: 2)
        try await choose("Savings", in: sheet, at: 1)
        try await type("3000.", in: sheet, at: 3)
        try await calendar(sheet, today, empty)
        try await type("75", in: sheet, at: 3, appendingTo: "3000.")
        sheet.makeFirstResponder(nil)
        try await expect(sheet, "$3,000.75")
        try draft(sheet, ["Everyday", "$1,250.50", "Reserve", "$3,000.75"])
        try await capture(sheet, "editor")
        try await type("3000.755", in: sheet, at: 3)
        try await press("s", in: sheet)
        try await expect(sheet, "1 field needs attention. Use an amount in range, such as -12.34, without grouping or fractional cents.")
        try await capture(sheet, "validation")
        try unchanged(empty)
        try await type("3000.75", in: sheet, at: 3)
        sheet.makeFirstResponder(nil)
        try await expect(sheet, "$3,000.75")
        try await press("s", in: sheet)
        try await dashboard(main, today, corrected: false)
        try await capture(main, "dashboard")
        let saved = try Data(contentsOf: database)

        let correction = try await editor(main)
        try await type("975.25", in: correction, at: 0)
        try await press("s", in: correction)
        try await expect(correction, "Previous total $4,251.25", "$3,976.00", "After $975.25")
        try await capture(correction, "review")
        try await press("\u{1b}", in: correction)
        try await expect(correction, "Edit Snapshot", "$975.25")
        try await type("975.26", in: correction, at: 0)
        try await press("s", in: correction)
        try await expect(correction, "After $975.26", "$3,976.01")
        try unchanged(saved)
        guard let replace = buttons(correction).first(where: { $0.keyEquivalent.isEmpty }) else {
            throw Failure("Missing Replace Snapshot")
        }
        replace.performClick(nil)
        try await dashboard(main, today, corrected: true)
        // Save an older date last, so restart must use calendar order.
        let past = try Day("2020-02-29")
        let older = try await editor(main)
        guard let picker = controls(NSDatePicker.self, older).first else { throw Failure("Missing date picker") }
        try await select(past, with: picker, in: older)
        try draft(older, ["", ""])
        try await type("100", in: older, at: 0)
        try await type("0", in: older, at: 1)
        try await press("s", in: older)
        try await expect(main, "Saved \(past.label). Your latest snapshot is still \(today.label).")
        try await dashboard(main, today, corrected: true)
        guard try await Store(database).editor(past).saved?.worth.cents == 10000 else {
            throw Failure("Expected 10000 cents on \(past.key)")
        }
        let intervening = try Day("2021-03-31")
        let middle = try await editor(main)
        guard let middlePicker = controls(NSDatePicker.self, middle).first else { throw Failure("Missing date picker") }
        try await select(intervening, with: middlePicker, in: middle)
        try await type("-25.75", in: middle, at: 0)
        try await type("0", in: middle, at: 1)
        try await press("s", in: middle)
        try await expect(main, "Saved \(intervening.label). Your latest snapshot is still \(today.label).")
        try await history(main, today)
        try await capture(main, "history")
        let replaced = try Data(contentsOf: database)

        let cancel = try await editor(main)
        try await type("123", in: cancel, at: 0)
        respond("Discard Changes")
        try await press("\u{1b}", in: cancel)
        try await wait("Discard Changes") { answered ? true : nil }
        try await dashboard(main, today, corrected: true)
        try unchanged(replaced)

        let quit = try await editor(main)
        try await quitDraft(quit, saved: replaced)
    }

    static func quitDraft(_ quit: NSWindow, saved: Data) async throws {
        try await type("456", in: quit, at: 0)
        // AppKit can refuse Quit while a non-dismissable sheet is attached,
        // before consulting the delegate. Either way the draft must survive.
        let timer = respond("Keep Editing")
        NSApp.terminate(nil)
        await settle(900)
        timer.invalidate()
        log(answered ? "Quit cancelled in alert" : "Quit blocked by modal sheet")
        try await expect(quit, "Edit Snapshot")
        try await type("7", in: quit, at: 0, appendingTo: "456")
        respond("Keep Editing")
        try await press("\u{1b}", in: quit)
        try await wait("Keep Editing") { answered ? true : nil }
        respond("Discard Changes")
        try await press("\u{1b}", in: quit)
        try await wait("draft discarded") { answered && !quit.isVisible ? true : nil }
        await settle(500)
        try unchanged(saved)
        log("PASS exercise")
        NSApp.terminate(nil)
    }

    static func unchanged(_ before: Data) throws {
        guard try Data(contentsOf: database) == before else { throw Failure("Unexpected database write") }
    }

    static func dashboard(_ main: NSWindow, _ today: Day, corrected: Bool) async throws {
        try await wait("editor dismissed") { main.attachedSheet == nil ? true : nil }
        let expected: Int64 = environment["ABACUS_FAULT"] == "total" ? 425126 : (corrected ? 397601 : 425125)
        let snapshot = try await Store(database).latest()
        guard let snapshot else { throw Failure("No saved snapshot") }
        guard snapshot.worth.cents == expected else {
            throw Failure("Expected \(expected) cents, got \(snapshot.worth.cents)")
        }
        guard snapshot.day == today,
              snapshot.worth.rows.map({ $0.account.name }) == ["Everyday", "Reserve"],
              snapshot.worth.rows.map({ $0.account.kind }) == [.checking, .savings],
              snapshot.worth.rows.map({ $0.cents }) == [corrected ? 97526 : 125050, 300075] else {
            throw Failure("Expected \(today.key), Everyday and Reserve, \(expected) cents. Got \(String(describing: snapshot))")
        }
        try await expect(main, "As of \(today.label)", "Everyday", "Checking", "Reserve", "Savings",
                         corrected ? "$975.26" : "$1,250.50", "$3,000.75", corrected ? "$3,976.01" : "$4,251.25")
        if !corrected { try await expect(main, "Net worth history", today.label, "$4,251.25") }
        log("Verified dashboard and store: \(today.key), \(expected) cents")
    }

    static func history(_ main: NSWindow, _ today: Day) async throws {
        let past = try Day("2020-02-29")
        let middle = try Day("2021-03-31")
        let dates = [past, middle, today].map(\.label)
        let selector = try await wait("history dates") {
            controls(NSPopUpButton.self, main).first { $0.itemTitles == dates }
        }
        guard selector.title == today.label else { throw Failure("History must initially show the latest date") }
        let before = try Data(contentsOf: database)
        try await choose(past.label, in: main, at: 0)
        try await expect(main, "$100.00", "As of \(today.label)")
        guard let amount = controls(NSTextField.self, main).first(where: { $0.stringValue == "$100.00" }) else {
            throw Failure("Missing selected history amount")
        }
        // The amount is aligned with the right edge of the plot. Click
        // beneath it, inside the plot and near the most recent date.
        let edge = amount.convert(NSPoint(x: amount.bounds.maxX, y: amount.bounds.midY), to: nil)
        try await click(main, NSPoint(x: edge.x - 20, y: edge.y - 80))
        try await wait("latest history date selected by chart click") {
            selector.title == today.label ? true : nil
        }
        try await choose(middle.label, in: main, at: 0)
        try await expect(main, "-$25.75", "As of \(today.label)")
        try unchanged(before)
        log("Verified exact values for three chronological history dates")
    }

    static func calendar(_ sheet: NSWindow, _ today: Day, _ empty: Data) async throws {
        guard let picker = controls(NSDatePicker.self, sheet).first else { throw Failure("Missing date picker") }
        try await click(sheet, picker.convert(NSPoint(x: picker.bounds.midX, y: picker.bounds.midY), to: nil))
        let panel = try await wait("native calendar popover") {
            NSApp.windows.first { $0.isVisible && controls(NSDatePicker.self, $0).contains { $0.datePickerStyle == .clockAndCalendar } }
        }
        // Browse back one month so even on the first of the month all grid
        // cells in the middle week are selectable.
        let width = panel.frame.width
        let header = panel.frame.height - 39
        try await click(panel, NSPoint(x: width - 40, y: header))
        var previous = today
        for x in [width / 2, width / 2 + 18] {
            try await click(panel, NSPoint(x: x, y: 64))
            let selected = Day.local(picker.dateValue)
            guard selected != previous, selected <= today else { throw Failure("Calendar did not change day") }
            try await expect(sheet, selected.label)
            try draft(sheet, ["Everyday", "$1,250.50", "Reserve", "3000."])
            try unchanged(empty)
            log("Calendar selected \(selected.key), draft intact")
            previous = selected
        }
        try await click(sheet, NSPoint(x: 200, y: sheet.frame.height - 32))
        try await wait("closed calendar") { !panel.isVisible ? true : nil }
        sheet.makeFirstResponder(nil)
        await settle()
        try await select(today, with: picker, in: sheet)
        try unchanged(empty)
    }

    static func select(_ day: Day, with picker: NSDatePicker, in sheet: NSWindow) async throws {
        picker.dateValue = day.date
        guard picker.sendAction(picker.action, to: picker.target) else { throw Failure("Reset date") }
        try await expect(sheet, day.label)
        // Let AppKit finish updating the picker before returning focus to a field.
        await settle(400)
    }
}
#endif
