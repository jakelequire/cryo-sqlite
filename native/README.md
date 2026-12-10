# The native SQLite library

Cryo builds link native code as prebuilt archives or system libraries; they
do not compile C. So this library ships SQLite already built, the same
version with the same options on every platform, and `cryoconfig` links it
(`[link.windows]` and `[link.unix]`).

| File | What it is |
| --- | --- |
| `include/sqlite3.h` | The header of the shipped SQLite, which `src/ffi.cryo` is generated from. |
| `windows/libsqlite3.a` | The static archive for `x86_64-pc-windows-gnu`, built with MinGW-w64 gcc. |
| `linux/libsqlite3.a` | The static archive for `x86_64-pc-linux-gnu`, built with gcc (position-independent). |
| `build-sqlite.sh` | The script that builds both archives from SQLite's amalgamation. |

The shipped version is **SQLite 3.55.0**, from `sqlite-amalgamation-3550000.zip`
(SHA3-256 `d1ae05ff834bde94ce8d795034d3727ea12fae09711b96703539ba580b824214`,
as published on https://www.sqlite.org/download.html). It is built with
full-text search (FTS5), R*Tree indexes, the SQL math functions and column
metadata; `build-sqlite.sh` lists the options.

## Moving to a new SQLite release

1. Download the new `sqlite-amalgamation-NNNNNNN.zip` from
   https://www.sqlite.org/download.html, check its SHA3-256 against the one
   published there, and unpack it.
2. Build both archives (this also copies the new `sqlite3.h` into `include/`):

   ```
   native/build-sqlite.sh <unpacked directory> windows    # MSYS2 MinGW x64 shell
   native/build-sqlite.sh <unpacked directory> linux      # on Linux, or WSL
   ```

3. Regenerate the bindings. In an empty directory write a `cryo-vendor.json`:

   ```json
   {
     "name": "Sqlite3",
     "binding_source": "headers",
     "headers": ["<absolute path to>/native/include/sqlite3.h"],
     "link": { "system": ["sqlite3"] }
   }
   ```

   and run `cryo vendor <that directory>`; it prints where it wrote
   `Sqlite3.cryo`. Replace everything in `src/ffi.cryo` from its `namespace`
   line down with the generated file from its `namespace` line down, and
   change that line to `namespace Sqlite::ffi;`.
4. Make the one hand edit: in `sqlite3_module`, the field `xFindFunction`'s
   fourth parameter is generated as a pointer to a function pointer in a form
   that does not parse; write it `mut void*`.
5. Update the version and hash in this file, the version in `src/ffi.cryo`'s
   header, the README and the changelog, and run `cryo test` on both
   platforms.

`SQLITE_STATIC` and `SQLITE_TRANSIENT` are cast macros, which binding
generation skips; `ParameterSlot` writes `SQLITE_TRANSIENT` itself.
