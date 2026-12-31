import AbacusCore
import AbacusStore
import Foundation
import GRDB
import Testing

private final class Fixture {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    var file: URL { Edition.dev.location(in: root) }
    let jan = try! Day("2026-01-31")
    let mar = try! Day("2026-03-31")
    let apr = try! Day("2026-04-30")
    let a = try! Account(name: "Everyday", kind: .checking)
    let b = try! Account(name: "Reserve", kind: .savings)

    deinit { try? FileManager.default.removeItem(at: root) }

    func command(_ day: Day, _ rows: [Decision], replacing: UUID? = nil) throws -> Save {
        Save(try Draft(day: day, today: day, decisions: rows), replacing: replacing)
    }

    func execute(_ sql: String) throws {
        try DatabaseQueue(path: file.path).write { db in try db.execute(sql: sql) }
    }
}

@Test func fullSnapshot() async throws {
    let f = Fixture()
    let store = try Store(f.file)
    #expect(try await store.latest() == nil)
    let empty = try await store.dashboard()
    #expect(empty.latest == nil)
    #expect(empty.history.isEmpty)
    let day = try Day("2026-05-31")
    let three = [Decision(f.a, 125050), Decision(f.b, 300075),
                 Decision(try Account(name: "Travel", kind: .savings), 50000)]
    let first = try f.command(day, three)
    try await store.save(first)
    #expect(try await store.latest()?.worth.cents == 475125)
    #expect(try await store.dashboard().history == [SnapshotTotal(day: day, cents: 475125)])
    let six = try three + [
        Decision(Account(name: "Retirement", kind: .retirement), 10000),
        Decision(Account(name: "Investing", kind: .taxable), 0),
        Decision(Account(name: "Employer", kind: .employer), -1)
    ]
    try await store.save(f.command(day, six, replacing: first.id))
    let latest = try await Store(f.file).latest()
    #expect(latest?.worth.cents == 485124)
    #expect(latest?.worth.rows.count == 6)
}

@Test(arguments: [true, false])
func chronological(backdated: Bool) async throws {
    let f = Fixture()
    let store = try Store(f.file)
    let jan = try f.command(f.jan, [Decision(f.a, 30000), Decision(f.b, nil)])
    let mar = try f.command(f.mar, [Decision(f.a, nil), Decision(f.b, 32500)])
    for command in backdated ? [mar, jan] : [jan, mar] { try await store.save(command) }
    let reopened = try Store(f.file)
    let dashboard = try await reopened.dashboard()
    let latest = dashboard.latest
    #expect(dashboard.history == [
        SnapshotTotal(day: f.jan, cents: 30000), SnapshotTotal(day: f.mar, cents: 32500)
    ])
    #expect(latest?.day == f.mar)
    #expect(latest?.worth.cents == 32500)
    #expect(latest?.worth.rows.map(\.id) == [f.b.id])
    let january = try await reopened.editor(f.jan)
    #expect(january.accounts.count == 2)
    #expect(january.lastUpdates[f.b.id] == nil)
    #expect(january.saved?.worth.cents == 30000)
    #expect(try await reopened.editor(f.mar).lastUpdates[f.a.id] == f.jan)
    try await reopened.save(f.command(f.apr, [Decision(f.a, 0), Decision(f.b, nil)]))
    let withZero = try await Store(f.file).dashboard()
    #expect(withZero.latest?.worth.cents == 0)
    #expect(withZero.history == dashboard.history + [SnapshotTotal(day: f.apr, cents: 0)])
}

@Test func conflictsAndReplacement() async throws {
    let f = Fixture()
    let store = try Store(f.file)
    let first = try f.command(f.jan, [Decision(f.a, 30000)])
    try await store.save(first)
    try await store.save(f.command(f.mar, [Decision(f.a, 0), Decision(f.b, 32500)]))
    let missing = try f.command(f.apr, [Decision(f.a, 0)])
    let changed = try f.command(f.jan, [Decision(f.a, 31000), Decision(f.b, nil)], replacing: first.id)
    let stale = try f.command(f.jan, [Decision(f.a, 31001), Decision(f.b, nil)], replacing: first.id)
    try await store.save(changed)
    for conflict in [first, missing, stale, changed] {
        await #expect(throws: StoreFailure.stale) { try await store.save(conflict) }
    }
    #expect(try await store.committed(changed))
    #expect(try await !store.committed(first))
    #expect(try await Store(f.file).editor(f.jan).saved?.worth.cents == 31000)
    let dashboard = try await Store(f.file).dashboard()
    #expect(dashboard.latest?.worth.cents == 32500)
    #expect(dashboard.history == [
        SnapshotTotal(day: f.jan, cents: 31000), SnapshotTotal(day: f.mar, cents: 32500)
    ])
}

@Test(arguments: [true, false])
func rollback(atCommit: Bool) async throws {
    let f = Fixture()
    let store = try Store(f.file)
    let first = try f.command(f.jan, [Decision(f.a, 30000)])
    try await store.save(first)
    if atCommit {
        try f.execute("""
            CREATE TABLE fault(id TEXT REFERENCES snapshot(id) DEFERRABLE INITIALLY DEFERRED);
            CREATE TRIGGER fail AFTER INSERT ON snapshot BEGIN
                INSERT INTO fault VALUES ('unknown');
            END;
            """)
    } else {
        try f.execute("""
            CREATE TRIGGER fail AFTER INSERT ON balance
            WHEN (SELECT COUNT(*) FROM balance) = 1 BEGIN
                SELECT RAISE(ABORT, 'synthetic failure');
            END;
            """)
    }
    let replacement = try f.command(f.jan, [Decision(f.a, 31000), Decision(f.b, 100)], replacing: first.id)
    await #expect(throws: (any Error).self) { try await store.save(replacement) }
    let restored = try await Store(f.file).editor(f.jan)
    #expect(restored.saved?.id == first.id)
    #expect(restored.saved?.worth.cents == 30000)
    #expect(restored.accounts == [f.a])
}

@Test func isolationAndInvalidData() async throws {
    let f = Fixture()
    let stable = Edition.stable.location(in: f.root)
    let dev = try Store(f.file)
    #expect(!FileManager.default.fileExists(atPath: stable.path))
    let other = try Store(stable)
    try await other.save(f.command(f.jan, [Decision(f.a, 30000)]))
    try await dev.save(f.command(f.jan, [Decision(f.a, 12500)]))
    try f.execute("UPDATE snapshot SET account_count = 2")
    await #expect(throws: StoreFailure.damaged) { try await dev.latest() }
    try f.execute("INSERT INTO grdb_migrations(identifier) VALUES ('future')")
    #expect(throws: StoreFailure.incompatible) { try Store(f.file) }
    #expect(try await Store(stable).latest()?.worth.cents == 30000)
}

@Test func lockedStorePreservesDraftForRetry() async throws {
    let f = Fixture()
    let store = try Store(f.file)
    let first = try f.command(f.jan, [Decision(f.a, 30000)])
    try await store.save(first)
    let write = try f.command(f.mar, [Decision(f.a, 32500)])
    var config = Configuration()
    config.allowsUnsafeTransactions = true  // Hold a synthetic lock across the actor call.
    let lock = try DatabaseQueue(path: f.file.path, configuration: config)
    try await lock.writeWithoutTransaction { db in try db.execute(sql: "BEGIN IMMEDIATE") }
    await #expect(throws: (any Error).self) { try await store.save(write) }
    try await lock.writeWithoutTransaction { db in try db.execute(sql: "ROLLBACK") }
    #expect(try await Store(f.file).latest()?.id == first.id)
    try await store.save(write)
    #expect(try await Store(f.file).latest()?.id == write.id)
}

@Test func unreadableStoreIsNeverReset() throws {
    let f = Fixture()
    let bytes = Data("not a SQLite database".utf8)
    try FileManager.default.createDirectory(at: f.file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try bytes.write(to: f.file)
    #expect(throws: (any Error).self) { try Store(f.file) }
    #expect(try Data(contentsOf: f.file) == bytes)
}

@Test func equalTotalReplacementAndRefreshFailure() async throws {
    let f = Fixture()
    let store = try Store(f.file)
    let old = try f.command(f.jan, [Decision(f.a, 110), Decision(f.b, 90)])
    try await store.save(old)
    let new = try f.command(f.jan, [Decision(f.a, 80), Decision(f.b, 120)], replacing: old.id)
    try await store.save(new)
    var config = Configuration()
    config.allowsUnsafeTransactions = true  // Hold a synthetic lock across the actor call.
    let lock = try DatabaseQueue(path: f.file.path, configuration: config)
    try await lock.writeWithoutTransaction { db in try db.execute(sql: "BEGIN EXCLUSIVE") }
    await #expect(throws: (any Error).self) { try await store.latest() }
    try await lock.writeWithoutTransaction { db in try db.execute(sql: "ROLLBACK") }
    let latest = try await store.latest()
    #expect(latest?.id == new.id)
    #expect(latest?.worth.cents == 200)
    #expect(latest?.worth.rows.map(\.cents) == [80, 120])
}

@Test func incompleteSchemaFailsBeforeEmptyState() throws {
    let f = Fixture()
    _ = try Store(f.file)
    try f.execute("DROP TABLE balance")
    #expect(throws: (any Error).self) { try Store(f.file) }
}

@Test func migrationFailureCanRetryWithoutPartialTables() throws {
    let f = Fixture()
    try FileManager.default.createDirectory(at: f.file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try f.execute("""
        CREATE TABLE grdb_migrations(identifier TEXT NOT NULL PRIMARY KEY);
        CREATE TRIGGER fault BEFORE INSERT ON grdb_migrations BEGIN
            SELECT RAISE(ABORT, 'migration failure');
        END;
        """)
    #expect(throws: (any Error).self) { try Store(f.file) }
    let queue = try DatabaseQueue(path: f.file.path)
    let tables = try queue.read { db in
        try String.fetchSet(db, sql: "SELECT name FROM sqlite_master WHERE type='table'")
    }
    #expect(tables == ["grdb_migrations"])
    try f.execute("DROP TRIGGER fault")
    _ = try Store(f.file)
}
