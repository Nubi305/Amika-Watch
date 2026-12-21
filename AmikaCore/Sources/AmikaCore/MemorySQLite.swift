import Foundation
#if canImport(SQLite3)
import SQLite3
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

// SQLite for her memory on the iPhone (MemoryStore.swift), with no package to add: on Apple platforms the system's
// SQLite3 module; on Linux (where AmikaCore's tests run, in the swift:6.2-noble image, which has libsqlite3.so.0 but
// not its header) the same C functions are looked up in libsqlite3.so.0 at run time. The function types below are
// the ones Swift imports from sqlite3.h, so the Apple branch assigns the real functions to them unchanged.

typealias SQLiteDestructor = @convention(c) (UnsafeMutableRawPointer?) -> Void

struct SQLiteAPI {
    var openV2: @convention(c) (UnsafePointer<CChar>?, UnsafeMutablePointer<OpaquePointer?>?, Int32, UnsafePointer<CChar>?) -> Int32
    var closeV2: @convention(c) (OpaquePointer?) -> Int32
    var prepareV2: @convention(c) (OpaquePointer?, UnsafePointer<CChar>?, Int32, UnsafeMutablePointer<OpaquePointer?>?,
                                   UnsafeMutablePointer<UnsafePointer<CChar>?>?) -> Int32
    var step: @convention(c) (OpaquePointer?) -> Int32
    var reset: @convention(c) (OpaquePointer?) -> Int32
    var clearBindings: @convention(c) (OpaquePointer?) -> Int32
    var finalize: @convention(c) (OpaquePointer?) -> Int32
    var bindInt64: @convention(c) (OpaquePointer?, Int32, Int64) -> Int32
    var bindDouble: @convention(c) (OpaquePointer?, Int32, Double) -> Int32
    var bindText: @convention(c) (OpaquePointer?, Int32, UnsafePointer<CChar>?, Int32, SQLiteDestructor?) -> Int32
    var bindBlob: @convention(c) (OpaquePointer?, Int32, UnsafeRawPointer?, Int32, SQLiteDestructor?) -> Int32
    var bindNull: @convention(c) (OpaquePointer?, Int32) -> Int32
    var columnCount: @convention(c) (OpaquePointer?) -> Int32
    var columnType: @convention(c) (OpaquePointer?, Int32) -> Int32
    var columnInt64: @convention(c) (OpaquePointer?, Int32) -> Int64
    var columnDouble: @convention(c) (OpaquePointer?, Int32) -> Double
    var columnText: @convention(c) (OpaquePointer?, Int32) -> UnsafePointer<UInt8>?
    var columnBlob: @convention(c) (OpaquePointer?, Int32) -> UnsafeRawPointer?
    var columnBytes: @convention(c) (OpaquePointer?, Int32) -> Int32
    var errmsg: @convention(c) (OpaquePointer?) -> UnsafePointer<CChar>?
    var busyTimeout: @convention(c) (OpaquePointer?, Int32) -> Int32

    static let shared: SQLiteAPI? = load()

    #if canImport(SQLite3)
    private static func load() -> SQLiteAPI? {
        SQLiteAPI(openV2: sqlite3_open_v2, closeV2: sqlite3_close_v2, prepareV2: sqlite3_prepare_v2, step: sqlite3_step,
                  reset: sqlite3_reset, clearBindings: sqlite3_clear_bindings, finalize: sqlite3_finalize,
                  bindInt64: sqlite3_bind_int64, bindDouble: sqlite3_bind_double, bindText: sqlite3_bind_text,
                  bindBlob: sqlite3_bind_blob, bindNull: sqlite3_bind_null, columnCount: sqlite3_column_count,
                  columnType: sqlite3_column_type, columnInt64: sqlite3_column_int64, columnDouble: sqlite3_column_double,
                  columnText: sqlite3_column_text, columnBlob: sqlite3_column_blob, columnBytes: sqlite3_column_bytes,
                  errmsg: sqlite3_errmsg, busyTimeout: sqlite3_busy_timeout)
    }
    #else
    private static func load() -> SQLiteAPI? {
        guard let lib = dlopen("libsqlite3.so.0", RTLD_NOW) ?? dlopen("libsqlite3.so", RTLD_NOW) else { return nil }
        func fn<T>(_ name: String, _: T.Type) -> T? {
            guard let symbol = dlsym(lib, name) else { return nil }
            return unsafeBitCast(symbol, to: T.self)
        }
        guard let openV2 = fn("sqlite3_open_v2", (@convention(c) (UnsafePointer<CChar>?, UnsafeMutablePointer<OpaquePointer?>?, Int32, UnsafePointer<CChar>?) -> Int32).self),
              let closeV2 = fn("sqlite3_close_v2", (@convention(c) (OpaquePointer?) -> Int32).self),
              let prepareV2 = fn("sqlite3_prepare_v2", (@convention(c) (OpaquePointer?, UnsafePointer<CChar>?, Int32, UnsafeMutablePointer<OpaquePointer?>?, UnsafeMutablePointer<UnsafePointer<CChar>?>?) -> Int32).self),
              let step = fn("sqlite3_step", (@convention(c) (OpaquePointer?) -> Int32).self),
              let reset = fn("sqlite3_reset", (@convention(c) (OpaquePointer?) -> Int32).self),
              let clearBindings = fn("sqlite3_clear_bindings", (@convention(c) (OpaquePointer?) -> Int32).self),
              let finalize = fn("sqlite3_finalize", (@convention(c) (OpaquePointer?) -> Int32).self),
              let bindInt64 = fn("sqlite3_bind_int64", (@convention(c) (OpaquePointer?, Int32, Int64) -> Int32).self),
              let bindDouble = fn("sqlite3_bind_double", (@convention(c) (OpaquePointer?, Int32, Double) -> Int32).self),
              let bindText = fn("sqlite3_bind_text", (@convention(c) (OpaquePointer?, Int32, UnsafePointer<CChar>?, Int32, SQLiteDestructor?) -> Int32).self),
              let bindBlob = fn("sqlite3_bind_blob", (@convention(c) (OpaquePointer?, Int32, UnsafeRawPointer?, Int32, SQLiteDestructor?) -> Int32).self),
              let bindNull = fn("sqlite3_bind_null", (@convention(c) (OpaquePointer?, Int32) -> Int32).self),
              let columnCount = fn("sqlite3_column_count", (@convention(c) (OpaquePointer?) -> Int32).self),
              let columnType = fn("sqlite3_column_type", (@convention(c) (OpaquePointer?, Int32) -> Int32).self),
              let columnInt64 = fn("sqlite3_column_int64", (@convention(c) (OpaquePointer?, Int32) -> Int64).self),
              let columnDouble = fn("sqlite3_column_double", (@convention(c) (OpaquePointer?, Int32) -> Double).self),
              let columnText = fn("sqlite3_column_text", (@convention(c) (OpaquePointer?, Int32) -> UnsafePointer<UInt8>?).self),
              let columnBlob = fn("sqlite3_column_blob", (@convention(c) (OpaquePointer?, Int32) -> UnsafeRawPointer?).self),
              let columnBytes = fn("sqlite3_column_bytes", (@convention(c) (OpaquePointer?, Int32) -> Int32).self),
              let errmsg = fn("sqlite3_errmsg", (@convention(c) (OpaquePointer?) -> UnsafePointer<CChar>?).self),
              let busyTimeout = fn("sqlite3_busy_timeout", (@convention(c) (OpaquePointer?, Int32) -> Int32).self)
        else { return nil }
        return SQLiteAPI(openV2: openV2, closeV2: closeV2, prepareV2: prepareV2, step: step, reset: reset,
                         clearBindings: clearBindings, finalize: finalize, bindInt64: bindInt64, bindDouble: bindDouble,
                         bindText: bindText, bindBlob: bindBlob, bindNull: bindNull, columnCount: columnCount,
                         columnType: columnType, columnInt64: columnInt64, columnDouble: columnDouble,
                         columnText: columnText, columnBlob: columnBlob, columnBytes: columnBytes, errmsg: errmsg,
                         busyTimeout: busyTimeout)
    }
    #endif
}

/// A value in a row, typed as SQLite keeps it.
public enum MemoryValue: Equatable, Sendable {
    case null
    case int(Int64)
    case real(Double)
    case text(String)
    case blob([UInt8])

    var text: String? { if case .text(let s) = self { return s }; return nil }
    var real: Double? {
        switch self {
        case .real(let d): return d
        case .int(let i): return Double(i)
        default: return nil
        }
    }
    var int: Int64? {
        switch self {
        case .int(let i): return i
        case .real(let d): return Int64(exactly: d.rounded(.towardZero))  // a REAL past Int64 from an imported file trapped (crash-audit 17)
        default: return nil
        }
    }
}

public struct MemoryDBError: Error, CustomStringConvertible {
    public let description: String
}

/// One SQLite connection in autocommit mode (as Python's `isolation_level=None`), with its statements kept.
final class MemoryDB {
    private static let ok: Int32 = 0, row: Int32 = 100, done: Int32 = 101
    private static let transient = unsafeBitCast(OpaquePointer(bitPattern: -1), to: SQLiteDestructor.self)
    private let api: SQLiteAPI
    private var handle: OpaquePointer?
    private var statements: [String: OpaquePointer] = [:]

    init(path: String) throws {
        guard let api = SQLiteAPI.shared else { throw MemoryDBError(description: "SQLite is not available") }
        self.api = api
        var db: OpaquePointer?
        // SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let code = api.openV2(path, &db, 0x02 | 0x04 | 0x10000, nil)
        guard code == MemoryDB.ok, let db else {
            if let db { _ = api.closeV2(db) }
            throw MemoryDBError(description: "could not open the memory file (\(code))")
        }
        handle = db
        _ = api.busyTimeout(db, 5000)
    }

    deinit { close() }

    func close() {
        guard let handle else { return }
        for statement in statements.values { _ = api.finalize(statement) }
        statements = [:]
        _ = api.closeV2(handle)
        self.handle = nil
    }

    private func error(_ what: String) -> MemoryDBError {
        let message = api.errmsg(handle).map { String(cString: $0) } ?? "unknown"
        return MemoryDBError(description: "\(what): \(message)")
    }

    private func prepared(_ sql: String) throws -> OpaquePointer {
        if let statement = statements[sql] { return statement }
        guard handle != nil else { throw MemoryDBError(description: "the memory file is closed") }
        var statement: OpaquePointer?
        let code = sql.withCString { api.prepareV2(handle, $0, -1, &statement, nil) }
        guard code == MemoryDB.ok, let statement else { throw error("prepare") }
        statements[sql] = statement
        return statement
    }

    private func bind(_ statement: OpaquePointer, _ params: [MemoryValue]) throws {
        for (offset, value) in params.enumerated() {
            let index = Int32(offset + 1)
            let code: Int32
            switch value {
            case .null: code = api.bindNull(statement, index)
            case .int(let i): code = api.bindInt64(statement, index, i)
            case .real(let d): code = api.bindDouble(statement, index, d)
            case .text(let s):
                var bytes = Array(s.utf8)
                bytes.append(0)
                code = bytes.withUnsafeBufferPointer { buffer in
                    buffer.baseAddress!.withMemoryRebound(to: CChar.self, capacity: buffer.count) {
                        api.bindText(statement, index, $0, Int32(buffer.count - 1), MemoryDB.transient)
                    }
                }
            case .blob(let b):
                code = b.withUnsafeBytes { api.bindBlob(statement, index, $0.baseAddress ?? UnsafeRawPointer(bitPattern: 1), Int32(b.count), MemoryDB.transient) }
            }
            guard code == MemoryDB.ok else { throw error("bind") }
        }
    }

    private func column(_ statement: OpaquePointer, _ index: Int32) -> MemoryValue {
        switch api.columnType(statement, index) {
        case 1: return .int(api.columnInt64(statement, index))
        case 2: return .real(api.columnDouble(statement, index))
        case 3:
            let count = Int(api.columnBytes(statement, index))
            guard let text = api.columnText(statement, index) else { return .text("") }
            return .text(String(decoding: UnsafeBufferPointer(start: text, count: count), as: UTF8.self))
        case 4:
            let count = Int(api.columnBytes(statement, index))
            guard count > 0, let blob = api.columnBlob(statement, index) else { return .blob([]) }
            return .blob(Array(UnsafeRawBufferPointer(start: blob, count: count)))
        default: return .null
        }
    }

    /// Runs one statement and returns its rows.
    @discardableResult
    func query(_ sql: String, _ params: [MemoryValue] = []) throws -> [[MemoryValue]] {
        let statement = try prepared(sql)
        defer {
            _ = api.reset(statement)
            _ = api.clearBindings(statement)
        }
        try bind(statement, params)
        var rows: [[MemoryValue]] = []
        let columns = api.columnCount(statement)
        while true {
            let code = api.step(statement)
            if code == MemoryDB.done { break }
            guard code == MemoryDB.row else { throw error("step") }
            var row: [MemoryValue] = []
            row.reserveCapacity(Int(columns))
            for index in 0..<columns { row.append(column(statement, index)) }
            rows.append(row)
        }
        return rows
    }

    /// Calls `each` for every row without keeping them (a large read).
    func forEach(_ sql: String, _ params: [MemoryValue] = [], _ each: ([MemoryValue]) throws -> Void) throws {
        let statement = try prepared(sql)
        defer {
            _ = api.reset(statement)
            _ = api.clearBindings(statement)
        }
        try bind(statement, params)
        let columns = api.columnCount(statement)
        while true {
            let code = api.step(statement)
            if code == MemoryDB.done { break }
            guard code == MemoryDB.row else { throw error("step") }
            var row: [MemoryValue] = []
            row.reserveCapacity(Int(columns))
            for index in 0..<columns { row.append(column(statement, index)) }
            try each(row)
        }
    }

    /// Runs every statement of a script, one after another (not kept).
    func script(_ sql: String) throws {
        guard handle != nil else { throw MemoryDBError(description: "the memory file is closed") }
        var bytes = Array(sql.utf8)
        bytes.append(0)
        try bytes.withUnsafeBufferPointer { buffer in
            try buffer.baseAddress!.withMemoryRebound(to: CChar.self, capacity: buffer.count) { start in
                var cursor: UnsafePointer<CChar>? = start
                while let current = cursor, current.pointee != 0 {
                    var statement: OpaquePointer?
                    var tail: UnsafePointer<CChar>?
                    guard api.prepareV2(handle, current, -1, &statement, &tail) == MemoryDB.ok else { throw error("prepare") }
                    defer { if let statement { _ = api.finalize(statement) } }
                    if let statement {
                        while true {
                            let code = api.step(statement)
                            if code == MemoryDB.done { break }
                            guard code == MemoryDB.row else { throw error("step") }
                        }
                    }
                    cursor = tail
                }
            }
        }
    }
}
