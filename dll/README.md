# DLL version (in development, not released)

The randomizer without Cheat Engine. `lua/rm11.lua` runs inside the game, in Lua 5.3; `rm11rnd.c` and `ce.lua` stand in for the
Cheat Engine commands it uses. The table stays the only source of the script and of the shop places.

**Status:** passes all offline tests and runs in a stand-in with the real game code. Not yet tried in the real game.

## Files for a player
Next to `game.exe`:
- `dinput8.dll` (or rename it to `RM11Rnd.asi` if you use an ASI loader)
- `RM11Rnd\RM11Rnd.ini`: settings
- `RM11Rnd\overlay\`: the overlay for OBS
- `RM11Rnd\RM11Rnd.log` is written at every start: seed, errors, time per step

`Ctrl + A` turns it on and off: one beep = on, two low beeps = off. Do not use it together with the Cheat Engine table; it checks
for that and then does nothing. The same seed gives the same run in both versions.

## Build and test
Needs the 64-bit MinGW gcc and the unpacked Lua 5.3.6 source (link and checksum in `tools/build_dll.py`).

    python tools/build_dll.py LUA_FOLDER --host     the test program
    sh tests/run_dll.sh                             all tests on the DLL's own parts
    python tools/build_dll.py LUA_FOLDER            dinput8.dll
    sh tests/run_standin.sh IMAGE                   the real DLL file in a stand-in for the game
