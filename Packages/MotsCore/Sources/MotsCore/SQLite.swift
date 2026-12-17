import Foundation
import SQLite3

/// A minimal wrapper over the system SQLite: enough to run the dictionary's queries.
final class SQLiteConnection {
    struct Failure: Error, CustomStringConvertible {
        var description: String
    }

    private var handle: OpaquePointer?

    init(path: String, readOnly: Bool = true) throws {
        let flags = readOnly ? SQLITE_OPEN_READONLY : (SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE)
        // Read-only files (the copy inside the app bundle) open as immutable: SQLite then never tries to
        // create a journal or lock file next to them, which the bundle wouldn't allow.
        let name = readOnly ? URL(filePath: path).absoluteString + "?immutable=1" : path
        guard sqlite3_open_v2(name, &handle, flags | SQLITE_OPEN_NOMUTEX | SQLITE_OPEN_URI, nil) == SQLITE_OK else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open"
            sqlite3_close(handle)
            throw Failure(description: "\(path): \(message)")
        }
    }

    deinit { sqlite3_close(handle) }

    func execute(_ sql: String) throws {
        guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else { throw error() }
    }

    /// Runs a query and maps each row. Parameters are bound in order (`?1`, `?2`…).
    func query<T>(_ sql: String, _ parameters: [any SQLiteValue] = [], row: (Row) throws -> T) throws -> [T] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else { throw error() }
        defer { sqlite3_finalize(statement) }
        for (i, value) in parameters.enumerated() {
            value.bind(to: statement, at: Int32(i + 1))
        }
        var results: [T] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: results.append(try row(Row(statement: statement)))
            case SQLITE_DONE: return results
            default: throw error()
            }
        }
    }

    private func error() -> Failure {
        Failure(description: String(cString: sqlite3_errmsg(handle)))
    }

    struct Row {
        let statement: OpaquePointer?

        func string(_ column: Int32) -> String? {
            sqlite3_column_text(statement, column).map { String(cString: $0) }
        }

        func int(_ column: Int32) -> Int64 { sqlite3_column_int64(statement, column) }
    }
}

protocol SQLiteValue {
    func bind(to statement: OpaquePointer?, at index: Int32)
}

/// SQLite must copy bound text: the Swift string's buffer doesn't outlive the bind call.
private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension String: SQLiteValue {
    func bind(to statement: OpaquePointer?, at index: Int32) {
        sqlite3_bind_text(statement, index, self, -1, SQLITE_TRANSIENT)
    }
}

extension Int: SQLiteValue {
    func bind(to statement: OpaquePointer?, at index: Int32) {
        sqlite3_bind_int64(statement, index, Int64(self))
    }
}
