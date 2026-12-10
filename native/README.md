# The native SQLite library

Cryo builds link native code as prebuilt archives or system libraries; they
do not compile C. So this library ships what it links on Windows, and names
the system library on Linux (`cryoconfig`, `[link.windows]` and
`[link.unix]`).

| File | What it is |
| --- | --- |
| `include/sqlite3.h` | The SQLite 3.50.1 header the bindings were generated from. |
| `windows/libsqlite3.a` | SQLite 3.50.1 as a static archive for `x86_64-pc-windows-gnu`, from the MSYS2 package `mingw-w64-x86_64-sqlite3` 3.50.1-1. |

## Regenerating `src/ffi.cryo`

1. Put the new `sqlite3.h` in `native/include/`.
2. In an empty directory, write a `cryo-vendor.json`:

   ```json
   {
     "name": "Sqlite3",
     "binding_source": "headers",
     "headers": ["<absolute path to>/native/include/sqlite3.h"],
     "link": { "system": ["sqlite3"] }
   }
   ```

   and run `cryo vendor <that directory>`. `cryo help vendor` says where it
   writes the generated `Sqlite3.cryo`.
3. Replace everything in `src/ffi.cryo` from its `namespace` line down with
   the generated file from its `namespace` line down, and change that line to
   `namespace Sqlite::ffi;`.
4. Make the one hand edit: in `sqlite3_module`, the field `xFindFunction`'s
   fourth parameter is generated as a pointer to a function pointer, which
   does not parse; it is written `mut void*`.
5. Update the version in this file, in `src/ffi.cryo`'s header and in the
   README, and run `cryo test`.

`SQLITE_STATIC` and `SQLITE_TRANSIENT` are cast macros, which are not
generated; `ParameterSlot` writes `SQLITE_TRANSIENT` itself.

## Updating the Windows archive

Build the SQLite amalgamation of the same version as the header with the
mingw-w64 toolchain, or take `lib/libsqlite3.a` from the matching MSYS2
`mingw-w64-x86_64-sqlite3` package, and replace `windows/libsqlite3.a`.
