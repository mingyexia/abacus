import AbacusCore
import AbacusStore
import SwiftUI

struct Editor: View {
    let store: Store
    let lifecycle: Lifecycle
    let finished: (Day) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var day = Day.local(.now)
    @State private var selection = Day.local(.now)
    @State private var form = SnapshotForm()
    private var saved: Snapshot? { form.saved }
    @State private var review: Save?
    @State private var uncertain: Save?
    @State private var busy = true
    @State private var failedLoad = false
    @State private var notice = ""
    @State private var errors: [Field: String] = [:]
    @FocusState private var focus: Field?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let review, let saved {
                Comparison(old: saved, command: review)
            } else {
                HStack {
                    Text(saved == nil ? "Record Snapshot" : "Edit Snapshot").font(.title.bold())
                    Spacer()
                    if !failedLoad {
                        CopyableButton("Add Account", systemImage: "plus") {
                            let entry = Entry()
                            form.entries.append(entry)
                            focus = .name(entry.id)
                        }
                        .controlSize(.large)
                        .disabled(uncertain != nil)
                    }
                }
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Snapshot date").font(.headline)
                        SummaryValue(text: day.label)
                    }
                    Spacer()
                    DatePicker("Snapshot date", selection: Binding(get: { selection.date }, set: { selection = .local($0) }),
                               in: ...Day.local(.now).date, displayedComponents: .date)
                        .labelsHidden()
                        .environment(\.calendar, Calendar(identifier: .gregorian))
                        .overlay { PickerCopyMenu(value: selection.date.formatted(date: .numeric, time: .omitted)) }
                        .disabled(uncertain != nil)
                }
                .pacificCard(tinted: true)
                if failedLoad {
                    ContentUnavailableView {
                        Label("Couldn’t open your saved balances", systemImage: "exclamationmark.triangle")
                    } actions: {
                        CopyableButton("Retry") { Task { await populate(day) } }
                    }
                } else {
                    fields
                }
            }
            if !notice.isEmpty {
                Label(notice, systemImage: "exclamationmark.triangle")
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider().overlay(Pacific.divider)
            HStack {
                CopyableButton(review == nil ? "Cancel" : "Keep Editing", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                if uncertain != nil {
                    CopyableButton("Check Save") { Task { await checkSave() } }
                } else if let review {
                    CopyableButton("Replace Snapshot", role: .destructive) { submit(review) }
                } else if !failedLoad {
                    CopyableButton(saved == nil ? "Save Snapshot" : "Review Changes", action: validate)
                        .buttonStyle(.borderedProminent).keyboardShortcut("s")
                }
            }
            .controlSize(.large)
        }
        .textSelection(.enabled)
        .padding(16)
        .frame(minWidth: 490, idealWidth: 835, maxWidth: .infinity,
               minHeight: 440, idealHeight: 560, maxHeight: .infinity)
        .foregroundStyle(Pacific.ink)
        .background(Pacific.canvas)
        .disabled(busy)
        .presentationSizing(.fitted)
        .interactiveDismissDisabled()
        .task(id: selection) {
            // Leave the native date picker's action before loading or changing any rows.
            guard busy || selection != day else { return }
            await populate(selection)
        }
        .onChange(of: form.dirty) { lifecycle.dirty = form.dirty }
    }

    private var fields: some View {
        ScrollViewReader { proxy in
            GeometryReader { geometry in
                let compact = geometry.size.width < 630
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if form.entries.isEmpty {
                            Text("Choose Add Account to enter a balance.").foregroundStyle(Pacific.secondary)
                        } else if !compact {
                            columns {
                                Text("Account")
                            } type: {
                                Text("Type")
                            } balance: {
                                Text("Balance (USD)")
                            }
                            .font(.headline)
                        }
                        ForEach($form.entries) { $entry in
                            if !compact || entry.id != form.entries.first?.id {
                                Divider().overlay(Pacific.divider)
                            }
                            row($entry, compact: compact).id(entry.id)
                        }
                    }
                    .pacificCard()
                }
            }
            .onChange(of: focus) { _, next in
                switch next {
                case .name(let id), .kind(let id), .amount(let id), .include(let id):
                    proxy.scrollTo(id)
                case nil: break
                }
            }
        }
        .disabled(uncertain != nil)
    }

    private func row(_ item: Binding<Entry>, compact: Bool) -> some View {
        let entry = item.wrappedValue
        let id = entry.id
        let index = (form.entries.firstIndex(where: { $0.id == id }) ?? 0) + 1
        let context = entry.name.isEmpty ? "Account \(index)" : entry.name
        return VStack(alignment: .leading, spacing: 10) {
            if compact {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading) {
                        Text("Account").font(.headline)
                        account(item, context)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading) {
                        Text("Type").font(.headline)
                        kind(item, context)
                    }.frame(width: 175, alignment: .leading)
                }
                VStack(alignment: .trailing) {
                    Text("Balance (USD)").font(.headline)
                    balance(item, context)
                }
            } else {
                columns {
                    account(item, context)
                } type: {
                    kind(item, context)
                } balance: {
                    balance(item, context)
                }
            }
            HStack {
                if entry.existing {
                    Toggle("Doesn’t apply on this date", isOn: item.excluded)
                        .focused($focus, equals: .include(id))
                        .accessibilityLabel("\(context), doesn’t apply on this date")
                        .textSelection(.disabled)
                        .copyMenu("Doesn’t apply on this date")
                    Spacer()
                    Text(entry.last.map { "Last updated \($0.label)" } ?? "No prior balance")
                        .foregroundStyle(Pacific.secondary)
                } else {
                    CopyableButton("Remove Account", systemImage: "minus.circle") {
                        form.entries.removeAll { $0.id == id }
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Pacific.secondary)
                    .accessibilityLabel("Remove \(context)")
                }
            }
            ForEach([Field.name(id), .kind(id), .amount(id), .include(id)], id: \.self) { key in
                if let error = errors[key] {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .accessibilityLabel("\(context). \(error)")
                }
            }
            if errors[.name(id)] != nil, !entry.existing,
               let match = form.entries.first(where: {
                   $0.existing && Account.nameKey($0.name) == Account.nameKey(entry.name)
               }) {
                CopyableButton("Go to \(match.name)") {
                    focus = match.excluded ? .include(match.id) : .amount(match.id)
                }
            }
        }
    }

    // Keep the editable rows and their shared headings on the same columns.
    private func columns<A: View, T: View, B: View>(
        @ViewBuilder account: () -> A, @ViewBuilder type: () -> T, @ViewBuilder balance: () -> B
    ) -> some View {
        HStack(spacing: 16) {
            account().frame(maxWidth: .infinity, alignment: .leading)
            type().frame(width: 175, alignment: .leading)
            balance().frame(width: 215, alignment: .trailing)
        }
    }

    @ViewBuilder
    private func account(_ item: Binding<Entry>, _ context: String) -> some View {
        let entry = item.wrappedValue
        if entry.existing {
            Text(entry.name)
        } else {
            TextField("Nickname", text: item.name).focused($focus, equals: .name(entry.id))
                .accessibilityLabel("\(context), nickname")
        }
    }

    @ViewBuilder
    private func kind(_ item: Binding<Entry>, _ context: String) -> some View {
        let entry = item.wrappedValue
        if entry.existing {
            Text(entry.kind?.label ?? "")
        } else {
            Picker("Type", selection: item.kind) {
                Text("Choose type").tag(nil as Kind?)
                ForEach(Kind.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
            }
            .labelsHidden().focused($focus, equals: .kind(entry.id))
            .accessibilityLabel("\(context), type")
            .overlay { PickerCopyMenu(value: entry.kind?.label ?? "Choose type") }
        }
    }

    private func balance(_ item: Binding<Entry>, _ context: String) -> some View {
        let entry = item.wrappedValue
        return MoneyField(text: item.amount, editing: focus == .amount(entry.id))
            .focused($focus, equals: .amount(entry.id))
            .accessibilityLabel("\(context), balance in US dollars")
            .disabled(entry.excluded)
    }

    private func cancel() {
        if review != nil { review = nil; notice = ""; return }
        if !form.dirty || lifecycle.discardChanges() { dismiss() }
    }

    private func populate(_ requested: Day, preserving: Bool = false) async {
        busy = true
        defer { if !Task.isCancelled { busy = false } }
        do {
            let data = try await store.editor(requested)
            try Task.checkCancellation()
            guard requested == selection else { return }
            day = requested
            failedLoad = false
            errors = [:]
            notice = ""
            if preserving {
                form.refresh(data)
                warn("Saved accounts changed. Check every balance and review again.")
            } else {
                form.select(data)
            }
            lifecycle.dirty = form.dirty
        } catch {
            guard !Task.isCancelled, requested == selection else { return }
            selection = day
            failedLoad = form.entries.isEmpty
            warn("Couldn’t read the requested snapshot. Try again.")
        }
    }

    private func warn(_ text: String) {
        notice = text
        announce(text)
    }

    private func validate() {
        guard !busy, selection == day else { return }
        notice = ""
        let validation = Validation(form.entries)
        errors = validation.errors
        if let first = validation.first {
            focus = first
            let count = errors.count == 1 ? "1 field needs attention." : "\(errors.count) fields need attention."
            warn("\(count) \(errors[first] ?? "")")
            return
        }
        do {
            let draft = try Draft(day: day, today: .local(.now), decisions: validation.decisions)
            if let saved, saved.worth == draft.worth { dismiss(); return }
            let command = Save(draft, replacing: saved?.id)
            if saved != nil { review = command } else { submit(command) }
        } catch Problem.empty {
            if let row = form.entries.first { focus = .include(row.id) }
            warn("Include at least one account with a balance.")
        } catch Problem.overflow {
            warn("The combined balance is outside the supported range.")
        } catch {
            warn("Check the date and account details.")
        }
    }

    private func submit(_ command: Save) {
        guard !busy, selection == day else { return }
        busy = true
        lifecycle.saving = true
        Task {
            defer { busy = false; lifecycle.saving = false }
            do {
                try await store.save(command)
                lifecycle.dirty = false
                finished(day)
            } catch StoreFailure.stale {
                review = nil
                await populate(day, preserving: true)
            } catch StoreFailure.uncertain {
                review = nil
                uncertain = command
                warn("Couldn’t verify the save. Check the result before trying again.")
            } catch {
                review = nil
                warn("Couldn’t save. Your edits are here. Try again.")
            }
        }
    }

    private func checkSave() async {
        guard let uncertain else { return }
        busy = true
        defer { busy = false }
        do {
            if try await store.committed(uncertain) {
                lifecycle.dirty = false
                finished(day)
            } else {
                self.uncertain = nil
                await populate(day, preserving: true)
            }
        } catch { warn("Couldn’t check the saved snapshot. Try again.") }
    }
}

struct MoneyField: View {
    @Binding var text: String
    let editing: Bool

    var body: some View {
        TextField("0\(decimalMark)00", text: displayedText)
            .multilineTextAlignment(.trailing).monospacedDigit()
    }

    var displayedText: Binding<String> {
        Binding(get: {
            if !editing, let value = try? Money.parse(text, separator: decimalMark) {
                return currency(value)
            }
            return text
        }, set: { newValue in
            // AppKit can echo the display string as focus moves to another control.
            // Keep the original input for validation and the next editing session.
            if let cents = try? Money.parse(text, separator: decimalMark),
               newValue == currency(cents) { return }
            text = newValue
        })
    }
}

private struct Comparison: View {
    let old: Snapshot
    let command: Save

    var body: some View {
        HStack {
            Text("Review Changes").font(.title.bold())
            Spacer()
            Text(old.day.label).foregroundStyle(Pacific.secondary)
        }
        MetricCard(title: "New total", cents: command.draft.worth.cents,
                   detail: "Previous total \(currency(old.worth.cents))")
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                let changes = Change.review(command.draft, against: old)
                ForEach(changes) { change in
                    if change.id != changes.first?.id { Divider().overlay(Pacific.divider) }
                    let action = change.before == nil ? "Added" : (change.after == nil ? "Removed" : "Changed")
                    HStack {
                        Text(change.account.name).font(.headline)
                        Text(change.account.kind.label).foregroundStyle(Pacific.secondary)
                        Spacer()
                        Text(action).foregroundStyle(Pacific.secondary)
                    }
                    HStack(spacing: 12) {
                        Text("Before \(change.before.map(currency) ?? "excluded")")
                            .foregroundStyle(Pacific.secondary)
                        Text("After \(change.after.map(currency) ?? "excluded")").bold()
                    }.monospacedDigit()
                }
            }.pacificCard()
        }
        Label("Replacing this snapshot discards its previous values.", systemImage: "exclamationmark.triangle")
    }
}
