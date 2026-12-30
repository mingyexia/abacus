import SwiftUI

// Native text selection handles static text and text fields. Controls need a
// separate action so copying a label never triggers the control itself.
extension View {
    func copyMenu(_ value: String) -> some View {
        contextMenu {
            Button("Copy", systemImage: "doc.on.doc") { copyText(value) }
        }
    }
}

@MainActor
func copyText(_ value: String, to pasteboard: NSPasteboard = .general) {
    pasteboard.clearContents()
    pasteboard.setString(value, forType: .string)
}

struct CopyableButton: View {
    let title: String
    let systemImage: String?
    let role: ButtonRole?
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, role: ButtonRole? = nil,
         action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .textSelection(.disabled)
        .copyMenu(title)
    }
}

// NSAlert and the standard About panel live outside the SwiftUI view tree.
@MainActor
func enablePanelCopy(in view: NSView) {
    if let field = view as? NSTextField, !field.isEditable {
        field.isSelectable = true
    } else if let button = view as? NSButton, !button.title.isEmpty {
        let menu = NSMenu()
        let item = menu.addItem(withTitle: "Copy", action: #selector(NSButton.copyLabel), keyEquivalent: "")
        item.target = button
        button.menu = menu
    } else {
        for child in view.subviews { enablePanelCopy(in: child) }
    }
}

private extension NSButton {
    @objc func copyLabel() { copyText(title) }
}

// Native pickers can consume secondary clicks before SwiftUI's context menu.
// Intercept only menu clicks so calendar tracking and normal selection stay native.
struct PickerCopyMenu: NSViewRepresentable {
    let value: String

    func makeNSView(context: Context) -> MenuView { MenuView() }

    func updateNSView(_ view: MenuView, context: Context) {
        view.value = value
    }

    final class MenuView: NSView {
        var value = ""

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent,
                  event.type == .rightMouseDown ||
                    (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
            else { return nil }
            return super.hitTest(point)
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            let menu = NSMenu()
            let item = menu.addItem(withTitle: "Copy", action: #selector(copyValue), keyEquivalent: "")
            item.target = self
            return menu
        }

        @objc private func copyValue() { copyText(value) }
    }
}
