#!/bin/sh
# All offline tests on the DLL's own parts (Lua 5.3, real memory), in 8 parts at the same time, and the DLL's own tests.
# Run from the repo root, after  python tools/build_dll.py LUA_SOURCE_FOLDER --host
h=work/dll/out/host.exe; t=$(mktemp -d); fail=0
$h tests/test_dll.lua || fail=1
for i in 1 2 3 4 5 6 7 8; do ($h tests/test_rm11.lua $i/8 > "$t/$i" 2>&1; echo $? > "$t/$i.rc") & done
wait
for i in 1 2 3 4 5 6 7 8; do grep -v "^ok" "$t/$i"; [ "$(cat "$t/$i.rc")" = 0 ] || fail=1; done
rm -r "$t"; exit $fail
