#if ABACUS_UI_TEST
import AppKit

extension NativeChecks {
    static func settle(_ ms: Int = 250) async {
        try? await Task.sleep(for: .milliseconds(ms))
    }

    @discardableResult
    static func wait<T>(_ name: String, forValue find: () -> T?) async throws -> T {
        for _ in 0..<80 {
            if let value = find() { return value }
            await settle(75)
        }
        throw Failure("Timed out waiting for \(name)")
    }

    static func controls<T: NSView>(_ type: T.Type, _ window: NSWindow) -> [T] {
        func descend(_ view: NSView) -> [T] {
            if view.isHidden { return [] }
            if let item = view as? T { return [item] }
            return view.subviews.flatMap { descend($0) }
        }
        return window.contentView.map(descend) ?? []
    }

    static func fields(_ window: NSWindow) -> [NSTextField] {
        controls(NSTextField.self, window).filter(\.isEditable)
    }

    static func buttons(_ window: NSWindow) -> [NSButton] {
        controls(NSButton.self, window).filter { $0.isEnabled && !($0 is NSPopUpButton) }
    }

    static func expect(_ window: NSWindow, _ strings: String...) async throws {
        log("Checking \(strings)")
        try await wait("visible \(strings)") {
            let text = controls(NSTextField.self, window).map(\.stringValue)
            return window.isVisible && strings.allSatisfy(text.contains) ? true : nil
        }
    }

    static func draft(_ sheet: NSWindow, _ expected: [String]) throws {
        let actual = fields(sheet).map(\.stringValue)
        guard actual == expected else { throw Failure("Draft expected \(expected), got \(actual)") }
    }

    static func editor(_ main: NSWindow) async throws -> NSWindow {
        try await press("n", in: main)
        let sheet = try await wait("snapshot sheet") { main.attachedSheet }
        try await wait("editor fields") { fields(sheet).isEmpty ? nil : true }
        await settle(350)
        return sheet
    }

    static func press(_ shortcut: String, in window: NSWindow) async throws {
        let button = try await wait("button with shortcut \(shortcut.debugDescription)") {
            buttons(window).first { $0.keyEquivalent == shortcut }
        }
        button.performClick(nil)
        await settle()
    }

    static func add(in sheet: NSWindow) async throws {
        let count = fields(sheet).count
        guard let add = buttons(sheet).first(where: { $0.keyEquivalent.isEmpty && $0.bounds.height > 25 }) else {
            throw Failure("Missing Add Account")
        }
        add.performClick(nil)
        try await wait("added row") { fields(sheet).count == count + 2 ? true : nil }
        await settle()
    }

    static func choose(_ title: String, in window: NSWindow, at index: Int) async throws {
        let pickers = controls(NSPopUpButton.self, window)
        guard pickers.indices.contains(index), let menu = pickers[index].menu,
              let item = menu.item(withTitle: title) else { throw Failure("Missing option \(title)") }
        menu.performActionForItem(at: menu.index(of: item))
        await settle()
        guard pickers[index].title == title else { throw Failure("Selection did not change to \(title)") }
    }

    static func type(_ text: String, in sheet: NSWindow, at index: Int, appendingTo prefix: String? = nil) async throws {
        let inputs = fields(sheet)
        guard inputs.indices.contains(index), sheet.makeFirstResponder(inputs[index]) else {
            throw Failure("Cannot focus field \(index)")
        }
        await settle(120)
        guard let editor = inputs[index].currentEditor() as? NSTextView else { throw Failure("No field editor") }
        if let prefix {
            guard editor.string == prefix else { throw Failure("Expected partial balance, saw \(editor.string)") }
            editor.moveToEndOfDocument(nil)
        } else {
            editor.selectAll(nil)
        }
        editor.insertText(text, replacementRange: editor.selectedRange())
        await settle(150)
        guard editor.string == (prefix ?? "") + text else { throw Failure("Input lost in field \(index)") }
    }

    static func click(_ window: NSWindow, _ point: NSPoint) async throws {
        for kind: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: kind, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1) else { throw Failure("Mouse event") }
            NSApp.postEvent(event, atStart: false)
        }
        await settle(400)
    }

    static var answered = false

    // NSAlert.runModal runs a nested event loop while Cancel or Quit is blocked.
    @discardableResult
    static func respond(_ title: String) -> Timer {
        answered = false
        log("Awaiting \(title)")
        let timer = Timer(timeInterval: 0.3, repeats: false) { _ in
            MainActor.assumeIsolated {
                guard let modal = NSApp.modalWindow,
                      let button = buttons(modal).first(where: { $0.title == title }) else {
                    log("FAIL: Missing discard alert or \(title)")
                    exit(1)
                }
                log("Clicking \(title)")
                button.performClick(nil)
                answered = true
            }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)
        return timer
    }
}
#endif
