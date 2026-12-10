# cryo-sqlite

SQLite databases from Cryo: a safe, typed layer over the SQLite C library.

- **Ownership does the cleanup.** A `Connection` closes when it is dropped, a
  `Statement` is finalized, and a `Transaction` or `Savepoint` rolls back
  unless it was committed, so an early `return` or a `?` never leaves a
  handle open or a transaction half done.
- **Typed values both ways.** Parameters are bound from Cryo values through
  `ToSql` and columns read back through `FromSql`, with range and type checks:
  300 read as a `u8` is an error, not a wrapped value.
- **One error type.** Every fallible call returns `Result<T, SqliteError>`,
  which carries SQLite's result code (named, as `ErrorCode`), its extended
  code and its message.
- **The C interface is still there.** `Sqlite::ffi` is the complete raw
  binding, for anything this layer does not cover.

```cryo
import Sqlite::{ Connection, Row, SqliteError };
import std::collections::str::{ Str };

function age_of(name: Str) -> Result<i64, SqliteError> {
    const db: Connection = Connection::open("people.db")?;
    db.execute_batch("create table if not exists people(name text not null, age integer)")?;
    const age: i64 = 36;
    db.execute("insert into people(name, age) values (?1, ?2)", [&name, &age])?;
    return db.query_row("select age from people where name = ?1", [&name],
        (row: &Row) -> Result<i64, SqliteError> { return row.get::<i64>(0); });
}
```

## Adding it to a program

Name it in the program's cryoconfig, by the git repository it is published
in or by a `path` on this machine, with the versions accepted:

```ini
[dependencies]
cryo-sqlite = { git = "https://github.com/jakelequire/cryo-sqlite", version = "0.1" }
```

and import it by its namespace, `Sqlite`:

```cryo
import Sqlite::{ Connection, Row, SqliteError, Statement, Transaction };
```

### The SQLite library it links

SQLite 3.55.0 is built into the library: a static archive for each platform
ships in `native/`, the same version with the same options (full-text search,
R*Tree, the SQL math functions), so there is nothing to install and every
platform runs the same SQL. `native/README.md` says how the archives are
built.

| Platform | Archive |
| --- | --- |
| Windows, x86-64 (`x86_64-pc-windows-gnu`) | `native/windows/libsqlite3.a` |
| Linux, x86-64 (`x86_64-pc-linux-gnu`) | `native/linux/libsqlite3.a` |

The library needs a Cryo compiler from the 1.0 line built from commit
`e74210e8` or later (`cryo version` prints the commit after the `+`).

`Sqlite::sqlite_version()` says which version a program is running with.

## A tour

### Opening

```cryo
const file: Connection = Connection::open("data.db")?;          // read-write, created if missing
const memory: Connection = Connection::open_in_memory()?;       // private, gone on close
const reader: Connection = Connection::open_with_flags("data.db", OpenFlags::READ_ONLY)?;
```

`open` reads the path as a URI too (`file:data.db?mode=ro&cache=shared`).
Flags combine with `|`: `OpenFlags::READ_WRITE | OpenFlags::CREATE | OpenFlags::NO_MUTEX`.
The connection closes when it is dropped; `db.close()?` closes it early and
reports an error.

### Running SQL

| Call | Runs | Returns |
| --- | --- | --- |
| `db.execute_batch(sql)` | every statement in `sql`, no parameters | `()` |
| `db.execute(sql, params)` | one statement | rows changed |
| `db.insert(sql, params)` | one INSERT | the new row's rowid |
| `db.query_row(sql, params, read)` | one query, its first row through `read` | what `read` returns |
| `db.prepare(sql)` | nothing yet: compiles one statement to run many times | a `Statement` |

Parameters are a list of borrowed values, bound in order to `?1`, `?2`, ...:
`[&name, &age]`, or `[]` for none. Any type that implements `ToSql` can be
in it, and the list must have exactly as many entries as the statement has
parameters. A value is borrowed, so it is a named local or parameter: `&36`
and `&"Ada"` are not places, and the compiler refuses them.

### Statements and rows

```cryo
mut statement: Statement = db.prepare("select name, age from people where age > ?1")?;
const minimum: i64 = 30;

// Every row, read through a function (a closure may capture locals):
const names: Array<String> = statement.query_map([&minimum], (row: &Row) -> Result<String, SqliteError> {
    return row.get::<String>("name");
})?;

// One row at a time:
mut rows: Rows = statement.query([&minimum])?;
loop {
    match (rows.next()?) {
        Option::Some(row) => { const age: i64 = row.get::<i64>(1)?; }
        Option::None => { break; }
    }
}
```

A column is named by its position from 0 or by its name. `row.get::<T>(...)`
reads it as `T`; `row.get_ref(...)` borrows it as a `ValueRef` without
copying. Parameters can also be bound one at a time, by position or name,
and the statement run with what is bound:

```cryo
mut statement: Statement = db.prepare("update people set age = :age where name = :name")?;
statement.bind(":age", &age)?;
statement.bind(":name", &name)?;
statement.execute_bound()?;
```

`Statement` also has `insert`, `exists`, `query_row`, `query_bound`,
`parameter_count`, `parameter_name`, `column_count`, `column_names`,
`column_declared_type`, `sql`, `expanded_sql` and `is_readonly`.

### Types

| Cryo type | Stored as | Read from |
| --- | --- | --- |
| `i8` `i16` `i32` `i64` `u8` `u16` `u32` | INTEGER | INTEGER, range-checked |
| `u64` | INTEGER, if at most `i64::MAX` | INTEGER, if not negative |
| `boolean` | INTEGER 0 or 1 | INTEGER, non-zero is `true` |
| `f32` `f64` | REAL | REAL or INTEGER |
| `Str` `string` `String` | TEXT | TEXT (as `String`), checked to be UTF-8 |
| `Array<u8>` | BLOB | BLOB |
| `Option<T>` | NULL for `None` | NULL as `None` |
| `Value` | its own storage class | anything |

A program's own type is stored by implementing the two traits:

```cryo
import Sqlite::{ FromSql, FromSqlError, ParameterSlot, SqliteError, ToSql, ValueRef };

type struct Celsius { degrees: f64; }

implement trait ToSql for struct Celsius {
    bind_to(&this, slot: &ParameterSlot) -> Result<(), SqliteError> {
        return slot.bind_real(this.degrees);
    }
}

implement trait FromSql for struct Celsius {
    static from_sql(value: ValueRef) -> Result<Celsius, FromSqlError> {
        return Result::Ok(Celsius { degrees: f64::from_sql(value)? });
    }
}
```

### Transactions and savepoints

```cryo
function transfer(db: mut &Connection, from: i64, to: i64, amount: i64) -> Result<(), SqliteError> {
    const transaction: Transaction = db.transaction()?;
    {
        mut adjust: Statement = transaction.prepare("update accounts set balance = balance + ?1 where id = ?2")?;
        const debit: i64 = -amount;
        adjust.execute([&debit, &from])?;
        adjust.execute([&amount, &to])?;
    }
    return transaction.commit();
}
```

If either update fails, the `?` returns, the transaction is dropped, and both
updates are undone. A transaction reads as its connection, so everything a
`Connection` does is done through it. `transaction_with_behavior` takes
`TransactionBehavior::Immediate` or `Exclusive` to take the write lock at
once. `savepoint()` on a connection, transaction or savepoint opens a
savepoint, which nests and rolls back the same way.

### Errors

```cryo
match (db.execute("insert into users(name) values (?1)", [&name])) {
    Result::Ok(_) => { }
    Result::Err(error) => {
        if (error.code() == Option::Some(ErrorCode::ConstraintViolation)) {
            // the name is taken
        }
    }
}
```

`SqliteError::Failure` is a failure SQLite reported; `code()` names its kind
and `extended_code()` gives the detail (`ffi::SQLITE_CONSTRAINT_UNIQUE`). The
other variants are this library's own checks: a parameter or column that does
not exist, the wrong number of parameters, a value that cannot be read as the
type asked for (`ColumnConversion`), a query that returned no row, SQL holding
more or fewer than one statement. Every variant prints a message with `{error}`.

### Threads

Connections are opened in SQLite's serialized mode, so one may be shared
between threads. `OpenFlags::NO_MUTEX` opens one that must be used by a single
thread at a time, a little faster. `db.interrupt()` from another thread stops
a long-running statement.

## Developing

```
cryo test                     # the library's tests
cd examples/people && cryo run
```

`native/README.md` says where `src/ffi.cryo` and the shipped archive come
from and how to update them to a new SQLite release.

## License

MIT; see `LICENSE`. The SQLite library built into `native/` is in the public domain.
