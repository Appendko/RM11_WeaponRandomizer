#!/bin/sh
# All offline tests, in 4 parts at the same time. Run from the repo root:  sh tests/run_all.sh
t=$(mktemp -d); fail=0
for i in 1 2 3 4; do (lua tests/test_rm11.lua $i/4 > "$t/$i" 2>&1; echo $? > "$t/$i.rc") & done
wait
for i in 1 2 3 4; do grep -v "^ok" "$t/$i"; [ "$(cat "$t/$i.rc")" = 0 ] || fail=1; done
rm -r "$t"; exit $fail
