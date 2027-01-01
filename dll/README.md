# DLL version (in development, not released)

The randomizer without Cheat Engine. `lua/rm11.lua` runs inside the game, in Lua 5.3; `rm11rnd.c` and `ce.lua` stand in for the
Cheat Engine commands it uses. The table stays the only source of the script and of the shop places.

**Status:** passes all offline tests, and ran in the real game for about 10 minutes on 2027-01-01 (Block Man's stage): rolls, traits,
shop, overlay, on/off, leaving a stage, closing the game while it is on. No crash. Not tried yet: bosses, dying, long play, Steam Deck,
other PCs, the `.asi` way.

**Hotkey:** `Ctrl+0`. In the test it was `Ctrl+A`, but the game also saw the A (opens the lab, shoots). That the game ignores `Ctrl+0` is not tried yet.

## Files for a player
Next to `game.exe`:
- `dinput8.dll` (or rename it to `RM11Rnd.asi` if you use an ASI loader)
- `RM11Rnd\RM11Rnd.ini`: settings
- `RM11Rnd\overlay\`: the overlay for OBS
- `RM11Rnd\RM11Rnd.log` is written at every start: seed, errors, time per step

It turns on by itself at the start (`AutoStart=1`, not tried in the real game yet). `Ctrl + 0` turns it off and on: one beep = on, two low beeps = off. Do not use it together with the Cheat Engine table; it checks
for that and then does nothing. The same seed gives the same run in both versions.

## Build and test
Needs the 64-bit MinGW gcc and the unpacked Lua 5.3.6 source (link and checksum in `tools/build_dll.py`).

    python tools/build_dll.py LUA_FOLDER --host     the test program
    sh tests/run_dll.sh                             all tests on the DLL's own parts
    python tools/build_dll.py LUA_FOLDER            dinput8.dll
    sh tests/run_standin.sh IMAGE                   the real DLL file in a stand-in for the game
