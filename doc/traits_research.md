# Weapon traits: research

First Steam test, 2026-12-25 (`game.exe` 12,828,136 bytes, new game, Block Man's stage). Built after it: Giant, Wild, Swift, Homing (`lua/rm11.lua`). Second test: see the end.
Tools and pictures are in `work/steam/` (git-ignored).

**Seen** = watched in the running game. **Code** = read from the program, not tried.

## The program
- Encrypted on disk, readable in memory. Loads at `0x140000000` (random placement is off in the file header).
- The game names its classes and fields itself, so most offsets below come from the game's own names.

## Object lists (seen)
Manager `[game.exe+C3EFA8]`. List n: first object at `+20+30*n`, last at `+28+30*n`. In an object: next `+18`, previous `+20`.

| List | First / last | Contents |
|---|---|---|
| 9 | `+1D0` / `+1D8` | player |
| 11 | `+230` / `+238` | enemies |
| 13 | `+290` / `+298` | player shots (enemy shots: not checked) |
| 17 | `+350` / `+358` | HUD |

**`+238` is the last enemy in the list, not "the boss".** v0.6 pauses its gear control for 10 s when that object's HP is
below 1, so an ordinary enemy can trigger it. `+358` is the last HUD object.

## Shot fields
| Field | Offset | Evidence |
|---|---|---|
| Position x, y / rotation / size x, y, z | `+50` / `+60` / `+70` | position and size seen, rotation code |
| HP, lifetime (frames) | `+13FC`, `+1404` | lifetime seen |
| Hit timer | `+1408` | name only |
| Settings block (lifetime `+10`, HP `+40`, buster speed `+110`) | `+1410` | code |
| Direction x, y; speed | `+1420`, `+1430` | seen, changed |
| Reflect timer | `+1434` | name only |
| Owner | `+2640` | seen |

## Player fields
| Field | Offset | Evidence |
|---|---|---|
| Weapon in use / being fired / slot | `+3410` / `+3414` / `+341C` | code / code / seen |
| Slot to weapon number, 0 = not owned | `+3550 + 4*slot` | seen |
| Cooldown per weapon | `+3580 + 4*weapon` | code |

- Unlock flags written during a stage did not fill the slot table, not even after a death. The test filled it by hand.
- Weapon numbers (not slots): 1 Block Dropper, 2 Acid Barrier, 3 Pile Driver, 4 Bounce Ball, 5 Scramble Thunder,
  6 Tundra Storm, 7 Blazing Torch, 8 Chain Blast.

## Changing live shots (data writes only)
| Weapon | Size | Direction |
|---|---|---|
| Buster, charge shot | seen, 2x and 3x | seen on small shots; curve and slow speed too |
| Bounce Ball | seen, 2x | seen |
| Block Dropper | seen, 2x | blocks fall at a slant |
| Chain Blast | value stays, picture off screen | path changes |
| Blazing Torch | value stays, not compared well | path changes, not compared well |
| Acid Barrier | not clear (barrier and shot are different objects) | not compared |
| Scramble Thunder | main part is about 2x already | one spark died at once: do not turn it |
| Pile Driver, Tundra Storm | no clear change | no effect (they move with the player) |

Not tested: damage, whether the hit area grows with the picture, colors, cooldown, bosses, Power Gear shots, long play.

## Useful functions (code)
| Address | What |
|---|---|
| `FDA40` | create a shot (class, owner, list) |
| `26E630` | fire the buster (player, charge level) |
| `270E40` | start firing, sets the cooldown |
| `295140` | buster start; writes the size when the Buster Plus Chip is on |

## Driving the game
- Keys here: A shoot, S jump, D slide, Z Power Gear, C Speed Gear, Enter confirm, Esc skip.
- **D on the stage select opens save/load.** `work/steam/drv.py` blocks D outside a stage.
- Never leave Mega Man standing near enemies between steps; he died that way once.

## Second Steam test, 2026-12-25: the built table in Cheat Engine 7.7 (seen)
- Giant, Wild, Swift work on the weapons listed in the README, also with Power Gear (tried: Buster, Bounce Ball, Block
  Dropper). About 0.1 ms per tick, no Lua errors, 40 s of real rolls matched the game.
- **Unlocking before entering a stage fills the slot table** (`+3550`) by itself.
- **Hit shape** in a shot at `+1670`, type at `+1694`: 2 = round, radius `+1690`; 0 = box, corners `+1670` and `+1680`.
  The picture size (`+70`) does not change it. Radius: Buster 20, charged 65 to 70, Bounce Ball 50, Chain Blast 60.
  With Giant the Buster hits 80 above center (plain: 50), Bounce Ball hits more at the edges.
  Block Dropper: box written, but no difference measured.
- **Homing:** 240 degrees per second circles around the enemy; 540 at 0.75 speed hits. Steering stops after 1 s, because
  circling shots use up the shot limit. An object's position is the center of its body.
- **Damage:** plain Buster 2, double Power Gear shot 16 (Mega Man has 56 HP).
- **Heavy: open.** `+1640` holds 2 but writing it changes nothing.
- **Rapid: open.** Cooldown at 0 gave 12 shots instead of 9. **Never write the shot count `+3578`: it goes below zero and
  the weapon jams.** The limit is read in `26C090` from the weapon settings.

Not tested: a real boss (the check goes by class name `uEm8xx` / `uEm9xx`), Homing with walls, long play.

## Third Steam test, 2026-12-25 (Cheat Engine 7.7, seen unless marked)
Which trait works on which weapon: table in the README. No Lua errors; limits and code were back to normal after stopping.

- **Heavy:** an enemy that loses HP to a Heavy shot loses the same again, at least 1 HP stays. Doubled on all nine weapons.
- **Rapid:** cooldown 0, shot limit doubled and put back. Limits: Buster `[[player+2E70]+80]+440 + 4*difficulty` and `+950`,
  others `[player+35F0 + 8*weapon]+C`. Shots while mashing: Buster 8 to 14, Torch 2 to 9. Nothing on Scramble Thunder, Pile Driver.
- **Triple:** the calls at `270D42`, `270C4F` (Acid shot), `270C8B` (Torch), `270C95` (Chain) go through new code that calls
  the same function three times. Works with Power Gear on Torch and Chain; charged Buster shots stay single.
- **Block Dropper:** blocks start at speed 0 and speed up; writing the speed freezes them. Homing hit 16 instead of 4.
- **Scramble Thunder:** turning a spark kills it. **Acid shot:** the speed field only has a small effect.
- **Pile Driver, Tundra Storm:** size and direction have no visible effect.
- **Pierce does not work:** more shot HP (`+13FC`) and the Buster shot still ends at the first enemy.
- **Chain Blast:** down + fire explodes the bomb by hand.
- `+1640` / `+1644` are attack flags, not damage. The damage table of a hit object (`+B44 + 4*i`) is refilled by the game.

Not tested: a real boss, long play, leaving a stage while Rapid is on (only offline).

## Fourth round, 2026-12-25: written, only tested offline
Off in the table (`new_traits = false` in `lua/rm11.lua`; the `try` lists). Nothing below was seen in the game yet.

**New traits**
| Trait | Effect | To try on |
|---|---|---|
| Drain | A hit gives Mega Man 2 HP (one bar), at most every 0.2 s | all nine |
| Poison | 1 HP every 0.5 s, six times | all nine |
| Freeze | The enemy is held for 1.5 s; not bosses | all nine |
| Knockback | The enemy is pushed 150 units away; not bosses | all nine |
| Orbit | Circles around Mega Man | Buster, Acid, Chain, Bounce, Torch |
| Rocket | Starts slow, gets 2.5 times as fast | Buster, Acid, Chain, Thunder, Bounce, Torch |
| Mine | Stops after 0.3 s and hangs in the air | Buster, Block, Acid, Chain, Bounce, Torch |
| Meteor | Falls from above the nearest enemy | Buster, Acid, Chain, Bounce, Torch |
| Gemini | Two shots side by side | all but Pile Driver, Tundra Storm |
| Nova | Six shots in all directions | Buster, Acid, Chain, Torch |

**Existing traits on more weapons**
| Trait | To try on | Left out, and why |
|---|---|---|
| Giant, Growing | Pile, Tundra (size written on every tick, hit area too) | |
| Wild | Thunder, Torch | Pile, Tundra: they move with Mega Man, direction has no effect (seen) |
| Swift | Block, Acid, Torch | Pile, Tundra: same reason |
| Homing | Thunder | Pile, Tundra: same reason |
| Wave | Block, Thunder, Torch | Pile, Tundra: same reason |
| Boomerang | Block, Chain, Thunder, Torch | Pile, Tundra: same reason |
| Triple | Block, Thunder, Bounce | Pile, Tundra: three would sit on the same spot (from the code, not tried) |
| Rapid | Acid, Tundra | Thunder, Pile: no extra shots (measured) |

- Where speed or direction can not be written, the script changes how far the shot moved since the last tick
  (`move_shot`: Block Dropper, Acid shot, Torch, Scramble Thunder).
- All eight weapons fire through one switch at `270C36`, each with its own call. The player's shot list (`BCC90`) grows by
  itself, so extra shots can not run over its end (code).
- `rm11_triple_on` is now a count of extra calls: Gemini 1, Triple 2, Nova 5.
