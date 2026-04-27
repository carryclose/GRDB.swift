// carryclose fork — sqlcipher branch.
//
// Shim that re-exports SQLCipher's C SQLite API symbols under the
// `GRDBSQLite` module name, so downstream packages that hardcode
// `import GRDBSQLite` (notably pointfreeco/sqlite-data 1.6.1+, which
// imports it in 4 files: SQLiteFunctionDecoder.swift, CustomFunctions.swift,
// SQLiteQueryDecoder.swift, QueryCursor.swift) compile cleanly against
// the SQLCipher-linked GRDB build instead of failing with
// "no such module 'GRDBSQLite'".
//
// Routes sqlite-data's import GRDBSQLite to the same SQLCipher engine
// that GRDB uses — there is NOT a second SQLite engine in the binary.
// SQLCipher provides the standard sqlite3 C API (sqlite3_value_*,
// sqlite3_column_*, sqlite3_create_function_v2, sqlite3_result_*,
// sqlite3_aggregate_context, sqlite3_user_data, sqlite3_reset, etc.)
// identically to system libsqlite3, plus encryption.
//
// Maintenance: this shim is additive over upstream's "delete GRDBSQLite"
// SQLCipher pattern. Rebasing onto upstream master + re-applying the
// SQLCipher edits requires also re-adding this shim (the GRDBSQLite
// Swift-target declaration in Package.swift + this file). Total fork
// surface remains tiny: one edited file (Package.swift) + this shim
// directory.

@_exported import SQLCipher
