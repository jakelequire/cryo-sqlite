# Changelog

## 0.1.0

The first release.

- `Connection`: open a file, a URI or a private in-memory database with
  `OpenFlags`; `execute_batch`, `execute`, `insert`, `query_row` and
  `prepare`; `last_insert_rowid`, `changes`, `total_changes`,
  `is_autocommit`, `is_readonly`, `path`, `busy_timeout`, `interrupt`; closed
  when dropped, or early with `close`.
- `Statement`: parameters bound in order or one at a time by position or
  name; `execute`, `insert`, `query`, `query_map`, `query_row`, `exists`;
  column names, positions and declared types; `sql` and `expanded_sql`.
  Finalized when dropped.
- `Rows` and `Row`: rows read one at a time, columns by position or name, as
  any `FromSql` type or borrowed as a `ValueRef`.
- `ToSql` and `FromSql` for the integers, `f32`, `f64`, `boolean`, `Str`,
  `string`, `String`, `Array<u8>`, `Value` and `Option<T>`, with range and
  type checks; a program's own types implement them through `ParameterSlot`
  and `ValueRef`.
- `Transaction` (deferred, immediate or exclusive) and nesting `Savepoint`,
  rolled back when dropped unless committed.
- `SqliteError`, with SQLite's result code as an `ErrorCode`, its extended
  code and its message.
- `Sqlite::ffi`: the complete raw binding of SQLite 3.55.0.
- SQLite 3.55.0 ships built in, with FTS5, R*Tree and the math functions, as
  a static archive for Windows and for Linux (x86-64); nothing to install.
