import AbacusCore
import Foundation
import GRDB

package enum StoreFailure: Error {
    case incompatible, damaged, stale, uncertain
}

package enum Edition: String, Sendable {
    case stable = "com.mingyexia.abacus"
    case dev = "com.mingyexia.abacus.dev"

    package func location(in support: URL) -> URL {
        support.appending(path: rawValue).appending(path: "balances.sqlite")
    }
}

package struct Snapshot: Sendable, Equatable {
    package let id: UUID
    package let day: Day
    package let worth: Worth
}

package struct SnapshotTotal: Sendable, Equatable, Identifiable {
    package var id: Day { day }
    package let day: Day
    package let cents: Int64

    package init(day: Day, cents: Int64) {
        self.day = day
        self.cents = cents
    }
}

package struct DashboardData: Sendable {
    package let latest: Snapshot?
    package let history: [SnapshotTotal]
}

package struct EditorData: Sendable {
    package let accounts: [Account]
    package let lastUpdates: [UUID: Day]
    package let saved: Snapshot?
}

// The immutable command binds the reviewed day and amounts to one expected version.
package struct Save: Sendable {
    package let id = UUID()
    package let draft: Draft
    package let replacing: UUID?

    package init(_ draft: Draft, replacing: UUID?) {
        self.draft = draft
        self.replacing = replacing
    }
}

package actor Store {
    private let queue: DatabaseQueue

    package static func open(_ file: URL) async throws -> Store {
        try Store(file)
    }

    package init(_ file: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                                  attributes: [.posixPermissions: 0o700])
        let existing = files.fileExists(atPath: file.path)
        var config = Configuration()
        config.foreignKeysEnabled = true
        let queue = try DatabaseQueue(path: file.path, configuration: config)
        let version = "001-snapshots"
        var migrator = DatabaseMigrator()
        migrator.registerMigration(version) { db in
            try db.execute(sql: """
                CREATE TABLE account (
                    id TEXT PRIMARY KEY NOT NULL,
                    name TEXT NOT NULL,
                    name_key TEXT NOT NULL UNIQUE,
                    kind TEXT NOT NULL CHECK(kind IN
                        ('checking','savings','401k','taxable_brokerage','employer_brokerage'))
                ) STRICT;
                CREATE TABLE snapshot (
                    id TEXT PRIMARY KEY NOT NULL,
                    day TEXT NOT NULL UNIQUE CHECK(day GLOB
                        '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
                    account_count INTEGER NOT NULL CHECK(account_count > 0)
                ) STRICT;
                CREATE TABLE balance (
                    snapshot_id TEXT NOT NULL REFERENCES snapshot(id),
                    account_id TEXT NOT NULL REFERENCES account(id),
                    cents INTEGER NOT NULL,
                    PRIMARY KEY (snapshot_id, account_id)
                ) STRICT;
                CREATE INDEX history ON balance(account_id, snapshot_id);
                """)
        }
        if existing {
            try queue.read { db in
                guard try !migrator.hasBeenSuperseded(db) else { throw StoreFailure.incompatible }
                if try migrator.appliedIdentifiers(db).isEmpty {
                    let tables = try String.fetchSet(db, sql: "SELECT name FROM sqlite_master WHERE type='table'")
                    guard tables.isSubset(of: ["grdb_migrations"]) else { throw StoreFailure.incompatible }
                }
            }
        }
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        try migrator.migrate(queue)
        try queue.read { db in
            // Catch a missing table even when there is no snapshot to join against.
            _ = try db.makeStatement(sql: """
                SELECT a.id, a.kind, a.name, a.name_key, b.cents, s.account_count, s.day
                FROM account a JOIN balance b ON a.id=b.account_id JOIN snapshot s ON s.id=b.snapshot_id
                """)
        }
        self.queue = queue
    }

    private static func uuid(_ text: String) throws -> UUID {
        guard let id = UUID(uuidString: text), id.uuidString == text else { throw StoreFailure.damaged }
        return id
    }

    private static func account(_ row: Row) throws -> Account {
        guard let kind = Kind(rawValue: row["kind"]) else { throw StoreFailure.damaged }
        let account = try Account(id: uuid(row["id"]), name: row["name"], kind: kind)
        guard account.key == row["name_key"] else { throw StoreFailure.damaged }
        return account
    }

    private static func snapshot(_ db: Database, day: Day? = nil) throws -> Snapshot? {
        let header: Row?
        if let day {
            header = try Row.fetchOne(db, sql: "SELECT * FROM snapshot WHERE day=?", arguments: [day.key])
        } else {
            header = try Row.fetchOne(db, sql: "SELECT * FROM snapshot ORDER BY day DESC LIMIT 1")
        }
        return try header.map { try snapshot(db, header: $0) }
    }

    private static func snapshot(_ db: Database, header: Row) throws -> Snapshot {
        let date = try Day(header["day"])
        let id = try uuid(header["id"])
        let balances = try Row.fetchAll(db, sql: """
            SELECT a.*, b.cents FROM balance b JOIN account a ON b.account_id=a.id
            WHERE b.snapshot_id=?
            """, arguments: [id.uuidString]).map { Balance(try account($0), date, $0["cents"]) }
        guard balances.count == header["account_count"],
              let worth = try netWorth(asOf: date, balances: balances) else { throw StoreFailure.damaged }
        return Snapshot(id: id, day: date, worth: worth)
    }

    package func latest() throws -> Snapshot? {
        try queue.read { try Self.snapshot($0) }
    }

    package func dashboard() throws -> DashboardData {
        try queue.read { db in
            let headers = try Row.fetchAll(db, sql: "SELECT * FROM snapshot ORDER BY day")
            var latest: Snapshot?
            var history: [SnapshotTotal] = []
            for header in headers {
                let snapshot = try Self.snapshot(db, header: header)
                history.append(SnapshotTotal(day: snapshot.day, cents: snapshot.worth.cents))
                latest = snapshot
            }
            return DashboardData(latest: latest, history: history)
        }
    }

    package func editor(_ day: Day) throws -> EditorData {
        try queue.read { db in
            let rows = try Row.fetchAll(db, sql: """
                SELECT a.*, MAX(s.day) AS last FROM account a
                LEFT JOIN balance b ON b.account_id=a.id
                LEFT JOIN snapshot s ON s.id=b.snapshot_id AND s.day <= ?
                GROUP BY a.id ORDER BY a.name_key, a.id
                """, arguments: [day.key])
            var last = [UUID: Day]()
            let accounts = try rows.map { row in
                let account = try Self.account(row)
                if let key: String = row["last"] { last[account.id] = try Day(key) }
                return account
            }
            return EditorData(accounts: accounts, lastUpdates: last, saved: try Self.snapshot(db, day: day))
        }
    }

    package func committed(_ command: Save) throws -> Bool {
        try queue.read { try Self.snapshot($0, day: command.draft.day)?.id == command.id }
    }

    package func save(_ command: Save) throws {
        let draft = command.draft
        do {
            try queue.write { db in
                let current = try Self.snapshot(db, day: draft.day)
                guard current?.id == command.replacing else { throw StoreFailure.stale }
                let known = try Row.fetchAll(db, sql: "SELECT * FROM account").map(Self.account)
                let decisions = Dictionary(uniqueKeysWithValues: draft.decisions.map { ($0.account.id, $0.account) })
                guard known.allSatisfy({ decisions[$0.id] == $0 }) else { throw StoreFailure.stale }

                if let old = current {
                    try db.execute(sql: "DELETE FROM balance WHERE snapshot_id=?", arguments: [old.id.uuidString])
                    try db.execute(sql: "DELETE FROM snapshot WHERE id=?", arguments: [old.id.uuidString])
                }
                let ids = Set(known.map(\.id))
                for row in draft.worth.rows where !ids.contains(row.id) {
                    let a = row.account
                    try db.execute(sql: "INSERT INTO account(id,name,name_key,kind) VALUES (?,?,?,?)",
                                   arguments: [a.id.uuidString, a.name, a.key, a.kind.rawValue])
                }
                try db.execute(sql: "INSERT INTO snapshot(id,day,account_count) VALUES (?,?,?)",
                               arguments: [command.id.uuidString, draft.day.key, draft.worth.rows.count])
                for row in draft.worth.rows {
                    try db.execute(sql: "INSERT INTO balance(snapshot_id,account_id,cents) VALUES (?,?,?)",
                                   arguments: [command.id.uuidString, row.id.uuidString, row.cents])
                }
                guard try Self.snapshot(db, day: draft.day)?.worth == draft.worth else {
                    throw StoreFailure.damaged
                }
            }
        } catch StoreFailure.stale {
            throw StoreFailure.stale
        } catch {
            guard let saved = try? committed(command) else { throw StoreFailure.uncertain }
            if !saved { throw error }
        }
    }
}
