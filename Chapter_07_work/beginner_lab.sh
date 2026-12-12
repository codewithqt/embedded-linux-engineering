#!/usr/bin/env bash
# Newly authored supplemental lab; run in an ordinary trusted GNU/Linux environment.
set -euo pipefail
export LC_ALL=C
umask 077
unset LD_LIBRARY_PATH LD_PRELOAD LD_AUDIT
src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cp -- "$src/diag.h" "$src/diag.c" "$src/main.c" "$work/"
cd "$work"
flags=(-std=c11 -Wall -Wextra -Wpedantic -Werror -Wconversion -Wshadow -Wstrict-prototypes -g -O0)
gcc "${flags[@]}" -E main.c -o main.i
gcc "${flags[@]}" -S main.i -o main.s
gcc -c main.s -o main.o
gcc "${flags[@]}" -c diag.c -o diag.o
nm main.o > main.nm
nm diag.o > diag.nm
grep -Eq '[[:space:]]U diag_classify$' main.nm
grep -Eq '[[:space:]]T diag_classify$' diag.nm
readelf -rW main.o
objdump -dr main.o
if gcc main.o -o broken 2> missing.log; then echo 'Unexpected link success' >&2; exit 1; fi
grep -F diag_classify missing.log
ar rcs libdiag.a diag.o
if gcc ./libdiag.a main.o -o wrong_order 2> order.log; then echo 'Unexpected archive ordering success' >&2; exit 1; fi
grep -F diag_classify order.log
gcc main.o ./libdiag.a -Wl,-Map,archive.map -o app_archive
[[ $(./app_archive) == 'diagnostic threshold: PASS' ]]
echo 'PASS: archive and expected link failures'
gcc "${flags[@]}" -fPIC -c diag.c -o diag.pic.o
gcc -shared -Wl,-soname,libdiag.so.1 -Wl,-z,defs diag.pic.o -o libdiag.so.1
ln -s libdiag.so.1 libdiag.so
gcc main.o -L. -ldiag -Wl,-rpath,'$ORIGIN' -Wl,-Map,shared.map -o app_shared
[[ $(./app_shared) == 'diagnostic threshold: PASS' ]]
readelf -dW app_shared > dynamic.txt
grep -F '[libdiag.so.1]' dynamic.txt
mv libdiag.so.1 libdiag.hidden
if ./app_shared > missing.out 2> missing.err; then echo 'Unexpected runtime success' >&2; exit 1; fi
mv libdiag.hidden libdiag.so.1
[[ $(./app_shared) == 'diagnostic threshold: PASS' ]]
echo 'PASS: shared dependency and recovery'
readelf -hW app_shared
readelf -SW app_shared
readelf -lW app_shared
objcopy --only-keep-debug app_archive app_archive.debug
cp app_archive app_stripped
strip --strip-debug app_stripped
objcopy --add-gnu-debuglink=app_archive.debug app_stripped
readelf -SW app_stripped > stripped.txt
if grep -q '\.debug_info' stripped.txt; then echo 'Debug info still present' >&2; exit 1; fi
[[ $(./app_stripped) == 'diagnostic threshold: PASS' ]]
gcc "${flags[@]}" -fsanitize=undefined -fno-sanitize-recover=all main.c diag.c -o app_ubsan
[[ $(./app_ubsan) == 'diagnostic threshold: PASS' ]]
echo 'PASS: debug artifact and UBSan'
if gcc -static main.o ./libdiag.a -o app_full_static 2> static.err; then
    readelf -lW app_full_static > static.ph
    if grep -q INTERP static.ph; then echo 'Unexpected interpreter' >&2; exit 1; fi
    [[ $(./app_full_static) == 'diagnostic threshold: PASS' ]]
    echo 'PASS: fully static executable'
else
    cat static.err >&2
    echo 'SKIP: optional static link failed; inspect diagnostic'
fi
echo 'PASS: Chapter 07 supplemental laboratory'
