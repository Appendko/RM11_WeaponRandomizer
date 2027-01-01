#!/bin/sh
# The real DLL file in a stand-in for the game, 4 cases at the same time (about 45 s). Run from the repo root, after tools/build_dll.py:
#   sh tests/run_standin.sh IMAGE      (IMAGE: memory copy of the running game.exe; it belongs to the game and is not in this repo)
o=work/dll/out; fail=0
gcc -O2 -Wall tests/standin.c -static -Wl,--image-base,0x7FF600000000 -o $o/standin.exe || exit 1
for i in normal late version table; do
  mkdir -p "$o/$i/RM11Rnd/overlay"; cp $o/dinput8.dll "$o/$i/"; sed "s/^AutoStart=1/AutoStart=0/" dll/RM11Rnd.ini > "$o/$i/RM11Rnd/RM11Rnd.ini"
  (timeout 80 $o/standin.exe "$o/$i/dinput8.dll" "$1" "$i" > "$o/$i/out.txt" 2>&1; echo $? > "$o/$i/rc") &
done
wait
for i in normal late version table; do echo "== $i"; cat "$o/$i/out.txt"; echo "-- log"; cut -c1-170 "$o/$i/RM11Rnd/RM11Rnd.log"; [ "$(cat "$o/$i/rc")" = 0 ] || { echo "FAIL $i: $(cat "$o/$i/rc")"; fail=1; }; done
exit $fail
