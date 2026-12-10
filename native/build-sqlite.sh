#!/bin/sh
# Build SQLite's amalgamation into the static archive this library links.
#
#   native/build-sqlite.sh <amalgamation directory> <windows|linux>
#
# The amalgamation is the `sqlite-amalgamation-NNNNNNN.zip` from
# https://www.sqlite.org/download.html, unpacked. On Windows run it from an
# MSYS2 MinGW x64 shell (or any shell with the mingw-w64 `gcc` and `ar` first
# on PATH); for Linux run it on Linux. It writes
# native/<windows|linux>/libsqlite3.a and copies sqlite3.h to native/include/.
set -eu

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <amalgamation directory> <windows|linux>" >&2
    exit 2
fi
source_dir=$1
platform=$2
case "$platform" in
    windows|linux) ;;
    *) echo "platform must be windows or linux, not $platform" >&2; exit 2 ;;
esac

native_dir=$(cd "$(dirname "$0")" && pwd)
output_dir="$native_dir/$platform"
mkdir -p "$output_dir" "$native_dir/include"

# The compile-time options every platform's build shares. Each one changes
# what SQL the library accepts, so the platforms are kept identical:
#   THREADSAFE=1          serialized mode is available (the default open flags use it)
#   ENABLE_FTS5           full-text search
#   ENABLE_RTREE          R*Tree spatial indexes
#   ENABLE_MATH_FUNCTIONS sqrt(), ln(), pow() and the rest in SQL
#   ENABLE_COLUMN_METADATA sqlite3_column_table_name() and its kin, which the bindings declare
set -- -O2 -DNDEBUG \
    -DSQLITE_THREADSAFE=1 \
    -DSQLITE_ENABLE_FTS5 \
    -DSQLITE_ENABLE_RTREE \
    -DSQLITE_ENABLE_MATH_FUNCTIONS \
    -DSQLITE_ENABLE_COLUMN_METADATA

if [ "$platform" = linux ]; then
    set -- "$@" -fPIC
fi

object="$output_dir/sqlite3.o"
gcc "$@" -c "$source_dir/sqlite3.c" -o "$object"
rm -f "$output_dir/libsqlite3.a"
ar rcs "$output_dir/libsqlite3.a" "$object"
rm -f "$object"
cp "$source_dir/sqlite3.h" "$native_dir/include/sqlite3.h"
echo "wrote $output_dir/libsqlite3.a"
