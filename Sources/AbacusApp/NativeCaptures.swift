#if ABACUS_UI_TEST
import AppKit

extension NativeChecks {
    static func capture(_ window: NSWindow, _ state: String) async throws {
        guard environment["ABACUS_VISUAL"] == "1", let view = window.contentView else { return }
        let original = window.frame
        let sheet = window.isSheet
        let size = view.bounds.size
        for (layout, width) in [("narrow", sheet ? 510.0 : 560.0), ("wide", sheet ? 835.0 : 960.0)] {
            window.setContentSize(NSSize(width: width, height: size.height))
            for (theme, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                NSApp.appearance = NSAppearance(named: name)
                await settle(350)
                view.layoutSubtreeIfNeeded()
                guard window.isVisible, abs(view.bounds.width - width) < 2,
                      view.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == name,
                      let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
                    throw Failure("Cannot capture \(state) \(layout) \(theme) at \(width), got \(view.bounds) \(view.effectiveAppearance)")
                }
                view.cacheDisplay(in: view.bounds, to: bitmap)
                guard let png = bitmap.representation(using: .png, properties: [:]) else {
                    throw Failure("PNG encoding failed")
                }
                log("PNG \(state)-\(layout)-\(theme) \(png.base64EncodedString())")
            }
        }
        NSApp.appearance = nil
        window.setFrame(original, display: true)
        await settle()
    }
}
#endif
