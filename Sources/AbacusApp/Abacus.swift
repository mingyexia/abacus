import AbacusCore
import AbacusStore
import SwiftUI

private let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Abacus"

// A regular quit (including make dev) must go through the same draft guard as Cancel.
@MainActor
final class Lifecycle: NSObject, NSApplicationDelegate {
    #if ABACUS_UI_TEST
    func applicationDidFinishLaunching(_ notification: Notification) {
        Task { await NativeChecks.run() }
    }
    #endif

    var dirty = false
    var saving = false

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if saving { return .terminateCancel }
        return !dirty || discardChanges() ? .terminateNow : .terminateCancel
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func discardChanges() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Discard unsaved changes?"
        alert.informativeText = "Your snapshot edits will be lost."
        alert.addButton(withTitle: "Keep Editing").keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: "Discard Changes").hasDestructiveAction = true
        alert.layout()
        if let content = alert.window.contentView { enablePanelCopy(in: content) }
        return alert.runModal() == .alertSecondButtonReturn
    }
}

@main
struct Abacus: App {
    @NSApplicationDelegateAdaptor(Lifecycle.self) var lifecycle

    var body: some Scene {
        Window(appName, id: "dashboard") {
            Dashboard(lifecycle: lifecycle)
                .frame(minWidth: 540, minHeight: 410)
        }
        .defaultSize(width: 960, height: 680)
        .restorationBehavior(.disabled)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About \(appName)") {
                    let info = Bundle.main.infoDictionary ?? [:]
                    let version = info["CFBundleShortVersionString"] as? String ?? ""
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationVersion: info["DevRevision"] as? String ?? version
                    ])
                    if let panel = NSApp.keyWindow as? NSPanel, let content = panel.contentView {
                        enablePanelCopy(in: content)
                    }
                }
            }
        }
    }
}

func announce(_ message: String) {
    AccessibilityNotification.Announcement(message).post()
}

private enum Page: String, CaseIterable { case dashboard = "Dashboard", accounts = "Accounts" }

private enum LoadState {
    case loading, ready(Store, DashboardData), failure(saved: Bool)
}

struct Dashboard: View {
    let lifecycle: Lifecycle
    @State private var state = LoadState.loading
    @State private var page: Page? = .dashboard
    @State private var editing = false
    @State private var message = ""
    @State private var generation = 0

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, id: \.self, selection: $page) { item in
                Label(item.rawValue, systemImage: item == .dashboard ? "square.grid.2x2" : "wallet.bifold")
                    .textSelection(.disabled)
                    .copyMenu(item.rawValue)
            }
            .navigationSplitViewColumnWidth(min: 130, ideal: 180, max: 230)
        } detail: {
            switch state {
            case .loading:
                ProgressView("Opening saved balances…")
            case let .failure(saved):
                ContentUnavailableView {
                    Label(saved ? "Snapshot saved. Couldn’t refresh the dashboard." :
                          "Couldn’t open your saved balances", systemImage: "exclamationmark.triangle")
                } actions: {
                    CopyableButton("Retry") { Task { await load(after: saved ? message : nil) } }
                }
            case let .ready(store, data):
                content(data)
                    .sheet(isPresented: $editing, onDismiss: { lifecycle.dirty = false }) {
                        Editor(store: store, lifecycle: lifecycle) { day in
                            editing = false
                            page = .dashboard
                            state = .loading
                            Task { await load(after: day.label) }
                        }
                    }
            }
        }
        .textSelection(.enabled)
        .navigationTitle(appName)
        .task { await load() }
    }

    @ViewBuilder
    private func content(_ data: DashboardData) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text((page ?? .dashboard).rawValue).font(.title.bold())
                Spacer()
                record
            }.padding(16)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if data.latest != nil, !message.isEmpty {
                        Label(message, systemImage: "checkmark.circle")
                    }
                    if let snapshot = data.latest {
                        if page != .accounts {
                            MetricCard(title: "Net worth", cents: snapshot.worth.cents,
                                       detail: "As of \(snapshot.day.label)")
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(page == .accounts ? "Accounts" : "Net worth").font(.headline)
                            SummaryValue(text: "Record your first snapshot")
                            Text("Choose a date and enter your account balances to see your net worth.")
                                .foregroundStyle(Pacific.secondary)
                        }
                        .pacificCard(tinted: true)
                    }
                    if page != .accounts { NetWorthHistory(totals: data.history) }
                    if let snapshot = data.latest { BalanceTable(rows: snapshot.worth.rows) }
                }.padding([.horizontal, .bottom], 16)
            }
        }
        .foregroundStyle(Pacific.ink)
        .background(Pacific.canvas)
    }

    private var record: some View {
        CopyableButton("Record Snapshot", systemImage: "plus") { editing = true }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .keyboardShortcut("n")
    }

    private func load(after saved: String? = nil) async {
        generation += 1
        let token = generation
        state = .loading
        do {
            #if ABACUS_UI_TEST
            let store = try await Store.open(NativeChecks.database)
            #else
            guard let edition = Edition(rawValue: Bundle.main.bundleIdentifier ?? "") else {
                throw StoreFailure.incompatible
            }
            let store = try await Store.open(edition.location(in: .applicationSupportDirectory))
            #endif
            let data = try await store.dashboard()
            guard token == generation else { return }
            state = .ready(store, data)
            if let saved, let latest = data.latest {
                message = "Saved \(saved)." + (saved == latest.day.label ? "" :
                    " Your latest snapshot is still \(latest.day.label).")
                announce(message)
            }
        } catch {
            guard token == generation else { return }
            message = saved ?? ""
            state = .failure(saved: saved != nil)
            if saved != nil { announce("Snapshot saved. Couldn’t refresh the dashboard.") }
        }
    }
}
