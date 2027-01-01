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
  the same function three times. Works with Power Gear on Torch and Chain. Charged Buster: see the last section.
- **Block Dropper:** blocks start at speed 0 and speed up; writing the speed freezes them. Homing hit 16 instead of 4.
- **Scramble Thunder:** turning a spark kills it. **Acid shot:** the speed field only has a small effect.
- **Pile Driver, Tundra Storm:** size and direction have no visible effect.
- **Pierce does not work:** more shot HP (`+13FC`) and the Buster shot still ends at the first enemy.
- **Chain Blast:** down + fire explodes the bomb by hand.
- `+1640` / `+1644` are attack flags, not damage. The damage table of a hit object (`+B44 + 4*i`) is refilled by the game.

A real boss and leaving a stage with Rapid on: see the last section.

## Fourth round, 2026-12-25 (Cheat Engine 7.7, seen in the game)
Which trait is on which weapon: table in the README. No Lua errors, no weapon jammed, code and limits back to normal.

**New:** Rocket, Mine, Meteor, Gemini, Nova, Knockback.
- **Knockback:** the enemy is moved 1200 units away and 350 up in 0.45 s, fast at first. Measured on all nine weapons.
  Bosses are never moved (offline test only).
- **Meteor:** the shot is placed 450 above the nearest enemy and flies down; without an enemy 500 ahead. Hit with Buster,
  Acid, Bounce; the Chain bomb drops onto the enemy and sticks.
- **Mine:** 0.12 times its speed after 0.3 s. Blocks speed up by themselves, so they get a fixed speed of 6.
- **Extra shots:** `rm11_triple_on` is the number of extra calls (Gemini 1, Triple 2, Nova 5). All weapons fire through one
  switch at `270C36`; the player's shot list (`BCC90`) grows by itself. Up to 83 shots at once were fine.
- **Speed not writable (Block Dropper, Acid shot):** the script changes how far the shot moved since the last tick.

**Not used, and why**
| Trait | Weapon | Reason |
|---|---|---|
| Drain, Poison | all | not wanted for now / nothing on the screen shows it |
| Freeze | all | works (1.5 s), but the enemy just looks normal |
| Orbit | all | Acid Barrier already does this |
| Everything about path, speed, size | Tundra Storm | it moves with Mega Man; the picture ignores size and direction (seen twice) |
| Growing | Pile Driver | only Giant (user, 2027-01-01) |
| Wild, Boomerang, Mine, Meteor | Pile Driver | the dash is Mega Man himself |
| Triple, Gemini, Nova | Pile Driver, Tundra Storm | all would sit on the same spot (from the code, not tried) |
| Triple | Block Dropper | works as three rows, but looks like the Power Gear version |
| Gemini | Block Dropper | the second set hides behind the first |
| Wild | Scramble Thunder | sparks die when turned (the other path traits work on the flash instead) |
| Boomerang | Chain Blast | too slow, sinks and sticks to the floor |
| Mine | Chain Blast | the bomb is already that slow |
| Rocket, Meteor | Block Dropper | blocks already speed up and fall from above |

A real boss and leaving a stage with Rapid on: see the last section.

IHX_Rnd traits (compared 2026-12-25): Heavy, Rapid, Giant's exist here in some form. Light, Wasted, Fairy's, Legendary
change damage, energy per shot and fire rate. Energy per shot was not looked for in this game yet.

## Legendary, 2026-12-25 (seen in the game)
- 5% of the rolls: two traits of different kinds (`kind` in the traits table: size, path, count, rapid, heavy, knockback).
- Never together: Wild with Triple, Gemini or Nova (the pattern is lost), Rapid with Nova (too many shots).
- Id in the overlay state: `a+b`.
- Seen: Nova + Wave, Triple + Boomerang, Giant + Triple, Nova + Boomerang, Giant + Rocket, Giant + Nova, Giant + Mine,
  Gemini + Wave, Heavy + Knockback, Triple + Meteor, Homing + Knockback, plus 48 s of random pairs. No errors, no jam
  (also Rapid + Triple). Not every pair was tried.

## Nova, second version, 2026-12-25 (seen in the game, on)
- First version: six directions, 60 degrees apart, but the Buster pictures all kept pointing the way Mega Man faces, and two
  shots flew into the floor.
- On the ground the six shots use the upper half, 36 degrees apart; in the air (height changed in the last 0.06 s) all around.
- The picture of every bent Buster shot is turned with its direction (rotation `+60`, a quaternion). Also for Wave, Wild,
  Triple, Homing and Meteor. Seen facing left and right, also with charged Power Gear shots.

## Crash in the boss fight and its fix, 2026-12-25
- **What happened:** `game.exe+7BBC78`, access violation, about 80 s into Block Man, just after Triple. The bad pointer was
  `3F7E98FD3DD61304`: sine and cosine of 6 degrees, so the turned picture of a Triple shot (12 degrees).
- **Why:** the game had deleted the shot and used its memory again, and the script still wrote to it. Ticks were slow at that time
  (4 to 8 ms, once 51 ms; normal: under 1 ms). Why they were slow is not known, it did not come back in the second run.
- **State of a shot or enemy: `+10`, last 3 bits.** 1 new, 2 alive, 3 and 4 dying, then deleted. Measured for 13 shot classes
  (over 490 shots): 30 ms or more from leaving state 2 to deleted. Not measured for enemies.
- **Fix:** `poke()` checks "alive and same object" right before every write. The older traits had the same gap.
- After the fix: 6 minutes of constant shooting at Block Man (both forms, 23 trait and weapon pairs) and random rolls: no crash, no
  Lua error, slowest tick 5 ms. The crash was not made to happen again with the old code, so the proof is the dump and the offline test.

## Real boss and leaving a stage, 2026-12-25 (seen in the game)
- Block Man is class `uEm800`, 56 HP. Knockback does not move him, all traits hit him.
- When he falls: 17.4 s from the last hit until Mega Man is gone. The game sets the gear to Normal and keeps it there. The old
  pause of 10 s (since v0.6) was too short: in a Power Gear roll the table and the game then changed the gear back and forth, seen
  as flashing. Now the pause lasts until Mega Man leaves the stage, at most 20 s. Seen in the game with a limit of 30 s: no change
  of the gear in the whole scene. Not tested: boss rush, where the stage goes on.
- His big form only takes damage at the red core. Homing aims at his feet, so from the ground it never hits; with jumps it hits
  about as often as other shots. Nova hits the core from the ground. His object holds no point near the core (about 530 to 585
  above his feet), only his middle, so better aim would need a rule just for this form.
- Leaving a stage with Rapid on: the doubled limit stays in the game's memory and is put back in the next stage. With Rapid still on it
  is not doubled twice.
- All weapons only appear when a stage is entered after the table was turned on, not after losing a life.
- The restart points of a stage are area numbers; area changes work by position only while Mega Man is on a ladder (for test runs).

## Giant and Growing in every phase of a weapon (2026-12-25)

Measured on all seven weapons with Giant, plain and Giant next to each other, normal and Power Gear: size, hit area, picture.

- **Blazing Torch:** `uShellPlWe006` (list 13) is only the small first fireball. The dive is made of `uShellPlWe006_Sub` objects
  in **list 14**: 3 of them (size 0.8, hit radius 80), 9 with Power Gear (1.0, 100). They now get Giant, Growing, Heavy and
  Knockback from their fireball; their way: see the last section. Giant: 1.6/160 and 2.0/200. Growing goes on from the fireball.
- **Chain Blast explosion** `uShellPlWe007Bom`: normal size 1.0, radius 120; Power Gear 4.0, radius 400. The script did not touch hit
  areas over 200; the limit is 500 now. The picture is not the shot but an effect, `uAppStOverrideEffect` in **list 21**, with its own
  copy of the size at +70; +2B8 points to the explosion. The script keeps both sizes the same. (`uSynchroModel` in list 22
  appears with it; its size changes nothing you can see.)
- The life value of an explosion can be 0 at first and be set a moment later. That looked like a new shot and doubled it twice.
- Growing on Chain Blast: the explosion starts at its normal size and grows by itself, it does not go on from the bomb.
- The other weapons were already right in all phases. Acid Barrier: only the shot, not the barrier (on purpose).
- Heavy and Knockback hits by the Torch dive: tested in the game on 2026-12-26, see the last section.

## Rocket, second version (2026-12-25)

- First version: 0.25 to 2.5 times the speed over 0.6 s. It passed the plain shot after about 0.4 s and did not look special (user).
- Now: 0.07 s at normal speed out of the arm, almost hanging (0.08 times) until 0.4 s, then 2.5 times within 0.12 s. Without the first
  part the shots hung inside the arm cannon and piled up there.
- Measured in the game, normal shots of Buster (single, fast, charged), Acid, Chain, Thunder and Bounce. Buster: plain 1345 units after 0.5 s,
  Rocket 520; after 0.8 s plain 2153, Rocket 2499. Power Gear and hits on bosses: 2026-12-26, see the last section.

## Every trait on every part of an attack (2026-12-25)

The path and multi-shot traits were recorded part by part on all their weapons (class, direction, way after 0.3 s, damage). With Power Gear most pairs, not all (for example not Boomerang on Block, Acid, Bounce and Torch).

- **Torch dive:** the way of a `uShellPlWe006_Sub` is the plain direction at `+1420/+1424` in game units per frame (30, -35), the speed at
  `+1430` is 0. Writing the direction works, so Homing, Wild, Swift, Wave, Boomerang, Rocket and Mine now act on the dive; the first
  fireball keeps its way. Each fire belongs to the nearest fireball and takes its angle from Triple and Nova. The game mirrors the
  dive when the fireball flies backwards. Power Gear, enemy at 900 / 500: plain 0 damage, Homing 36.
- **Parts that only take size and hit traits:** Chain explosion (`uShellPlWe007Bom`), Thunder flash (`uShellPlWe004`); the Acid Barrier
  (`uShellPlWe001`) only takes hit traits.
- **Charged Buster with Power Gear** has its own calls: `270D27`, `270D38` (first shot), `26022E` (second shot), all to `26E630` with
  the charge level in edx. Triple, Gemini and Nova now cover them. Without a gear charged shots already worked.
- **Rapid:** `26C090` says no to a shot when the objects of the weapon (`[player+3000+40*number]`) reach the limit. Limits: `+C` in the
  weapon settings (Block Dropper 0, that counts as 1), Bounce Ball `+10` while a gear is on (12), Acid shots `+660/+664`. All are 40 with
  Rapid. Chain Blast with Power Gear also has its own rule, one big bomb at a time: the jump at `26C2A4` is taken out while Rapid is on.
  12 taps in 1.5 s, normal -> Rapid: Block 2 -> 12, Buster 6 -> 12, Chain 4 -> 12, Bounce 4 -> 12, Acid 6 -> 12, Tundra 1 -> 3.
- **Knockback:** enemies without gravity of their own (`uEm001`, flying) stayed 300 units too high, and every further hit lifted them again.
  Now they come back to their old height in about 0.5 s, unless the game makes them fall or a floor holds them.
- Stress test: 14 heavy pairs, constant fire for 1 minute, up to 241 objects, no crash. It found one bug (a fire that got the memory of a
  fireball was taken for the old shot), fixed.
- Knockback on walking enemies and on Robot Masters: tested on 2026-12-26, see the last section.

## Knockback and mid bosses, 2026-12-25

- Report: Knockback threw the frog balloon of Bounce Man's stage (`uEm035`, 46 HP) off the screen.
- The frog has a core, a small robot. The enemy's own position (`+50`) is the core; the balloon is moved by animation and has its own child object
  (`+2FD8`). When the balloon pops, the core comes out, takes hits, hops to another place and builds the balloon again. Knockback moved the
  core 1200 units further out with every hit, so it was outside while the balloon stayed inside.
- It could also crash the game (`game.exe+148F74`): far outside the core was gone, and a child object read through its empty pointer (`+3098`).
- Rule: an enemy with a maximum of 30 HP or more (`+1838`) is pushed only up to 1000 units left/right of the middle of the screen and 200 above
  it. The middle is the position of `uFreeCamera` (list 25). Without that object it is not pushed. On the easiest difficulty the game halves
  all HP (factor at `game.exe+1F73D0`), so the limit there is 15.
- Where the 30 comes from: field `体力` in `charParam\emNNN` in the game's archives. On Normal: em017 110, em047 100, em034 90, em011 80,
  em022 and em041 72, em035 46, em051 40; em010, em031 and em050 30; em028 24, em008 20, em054 16, all others 12 or less.
  Five of these were also measured in the game and are the same.
- Seen in the game: the second frog from 46 HP to defeated with real Knockback shots only. The core stayed on the screen, went back into its
  balloon and could always be hit. The fight against the first frog was seen only in parts.

### Mid bosses recoil instead of flying (same day, replaces the rule "up to 1000 units" above)

- Report: many mid bosses behaved oddly. Seen: every hit added a big push and a lift. The mammoth (Tundra) left the floor and snapped back, the
  bird (Torch) hung at the right edge for the whole fight.
- Now: one hit moves a mid boss 220 units away in 0.08 s and back in 0.3 s, no lift, hits do not add up. The offset is put on top of the boss's
  own movement and taken off again, never beyond 1000 units from the middle of the screen. A boss that puts itself back three times is no
  longer pushed.
- Recorded with real Buster shots, without a trait and with Knockback, all 8 stages, no errors:

| Stage | Mid boss | With Knockback |
|---|---|---|
| Block | `uEm011` (second place, camera 9) | same way as without; was hit only at the edge, where it is not pushed further |
| Acid | `uEm017` | 700 -> about 900 -> 700, same pattern |
| Blast | `uEm051`, trains `uEm051Ride` | trains are in list 12, the table does not touch them: they stay on the rails |
| Bounce | `uEm035` (second frog) | recoils, core stays in reach, fought to the end |
| Fuse | `uEm034` (fixed to the wall) | shakes by up to 57 units |
| Tundra | `uEm041` | 836 -> 907 -> 836, stays on the floor, charge as without |
| Torch | `uEm047` | recoils, jumps across the room, lands in the right place |
| Impact | `uEm022` | about 200 back, returns, stays on the floor |

- Only the second frog was fought to the end with this version. The first fights of Block (camera 4) and Bounce (camera 5) were seen later the
  same day: same pattern, small recoil, the core of the frog came out and went back.
## Homing on the screen, and Blast Man's trains, 2026-12-25

- Homing and Meteor aim only at living enemies on the screen: up to 1500 / 890 units from `uFreeCamera` (half of the screen and 100 more).
  Without that object (not seen so far) every near enemy counts, as before. The camera position fits the picture in the normal stage too.
- Blast Man's mid boss: `uEm051` (list 11) is an invisible object in the middle of the room and no target any more. The trains `uEm051Ride`
  (list 12, 40 HP each) are targets and take Heavy damage. Knockback does not move them, they stay on the rails.
- Measured in the game with the Buster. Enemy held above / below the screen: shots do not turn. On the screen: they turn by up to 119 degrees.
  Trains, 14 s each: no trait 4 of 32 shots came near a train, Homing 24 of 30. Heavy: 3 shots, 12 HP instead of 6.
  Fight ended with Homing + Heavy, the gate opened. No errors. Later the same day: Meteor 15 of 21 shots near a train; Homing with Block Dropper, Acid Barrier,
  Chain Blast and Scramble Thunder also hits the trains.

## Robot Masters, Rush in tight places, gear noise, 2026-12-26

- Played with alpha 4: Impact Man, Torch Man, Block Man (both forms), Tundra Man (`uEm805`), all to the end. No errors, no crash.
  The time stops in the intro (all four); in the victory and new weapon scenes it was watched after Impact Man.
- Knockback does not move Torch, Impact and Tundra Man: same range and biggest step as without a trait. Homing hits Impact and Torch Man.
  Heavy left Impact Man at 1 HP, the next hit defeated him. Rocket hits bosses, seldom at close range (1 hit in 8-9 s), also with Power Gear.
- Knockback on ordinary enemies: a walking one lands on the floor and walks on, a flying one goes back to its height.
- Torch dive: plain 6 per hit, Heavy 6 + 6. Knockback throws the enemy about 900 units, up about 150.
- Second Rush call on a ladder, in a low corridor, at a wall, while falling, in the fights with Block Man and Tundra Man:
  3 Rush at once at most, always ends beside Mega Man.
- Gear noise with Power Gear. Every change of the gear type was logged (nobody listened to the sound). The table turned the gear on:
  - twice after a death and twice after a boss stage, while Mega Man could not move: the game puts it back to Normal in between;
  - every 3 s in the scene that shows a new weapon: the game shows the weapon with and without gear there.
  Now Power Gear (and the full charge) comes on only when Mega Man can move, and the table leaves the gear alone in the new weapon scene.
  Seen after the change: once after a death, once at the start of a stage, only the game's own changes in the new weapon scene.
- The rest (four more Robot Masters, boss rush, Wily stages): next section.

## The other Robot Masters, boss rush and the Wily stages, 2026-12-26 (second turn)

All with real Buster shots; no script errors, no crash. The last blow on Wily himself was left out on purpose (ending, credits).

| Boss | Result |
|---|---|
| Fuse, Acid, Blast, Bounce Man (`uEm804`, `801`, `807`, `803`) | Knockback does not move them; Homing and Rocket hit; time stops in the intro, the victory scene and the new weapon scene; second Rush works |
| Yellow Devil (`uEm900`, parts `uEm900_01`, `_02` in list 12) | found: Homing flew to his feet and never hit the eye. Fixed |
| Wily 2 (`uEm901`) | its position is its middle: Homing, Knockback, Heavy as they should be |
| Boss rush, all eight | found: gear pause too long. Fixed |
| Wily Machine (`uEm903`), capsule (`uEm904`) | Homing, Knockback, Heavy fine; capsule also with Rocket; Power Gear comes on once when the second form starts |

- **Homing and big bosses.** An enemy's position is at its feet. The eye of the Yellow Devil is hit about 365 to 425 above it, the core of the
  giant Block Man 550 to 700. Homing and Meteor now aim 390 and 600 higher there (giant: `+2E40` is 1.4, small 1.0). Yellow Devil, Mega Man
  held at eye height: no trait 2 hits in 26 s, Homing before 0 in 26 s, Homing after the change 3 in 38 s (every time the eye was open).
- **Gear in the boss rush.** After a boss the table left the gear alone for 20 s, also in the hall, where Mega Man can move after 8 s. The pause
  now ends when he can move again after the scene. Seen: gear back after 8.7 s instead of 20.8 s.
- **Story scenes.** In the lab and in the castle cutscene another object (`uAppModel`) stands in the player's place. The table took it for a dead
  Mega Man: the time ran (29.9 -> 13.4 s) and it could write weapon and charge values into it. Now only `uPl000` counts. The castle map and
  the later scenes stopped the time; the first castle cutscene itself was not seen again with the fix, only an offline test covers it.
- Test tools only: cleared stages are the bits of `[game.exe+C3F710]+3894`; a cleared Wily stage has no boss when it is played again.

## Meteor and terrain (2026-12-26, tested in the game)

- **Block Dropper ignores all terrain:** the blocks start near the top of the screen and pass through ceiling, platforms and ground.
- **Shot flag** `+1400`, value 4: the game looks for walls between the old (`+1380`) and new position (`game.exe+277D80`), then calls virtual
  function 67: most shots vanish, Chain Blast sticks. Set at the start when byte `[shot+1410]+44` is not 0: only Chain Blast has it.
  Buster and Acid Barrier shots never react to walls.
- **Bounce Ball** has its own check: call at `game.exe+29D7DB` to `29C830`. The table's detour skips it while the bit 0x40000000 of `+1400` is set
  (the table's own mark) and answers "no wall" (the constants at `B9DE30..38` in `+2A00..2A08`).
- **Meteor now:** starts 700 above the middle of the screen (at least 200 above the enemy) and falls through everything. Walls count again
  190 above the enemy, or as soon as the shot goes up (balls that hit a tall enemy earlier flew off through the ceiling).
  Bounce Ball's three balls fall side by side (about 100 apart); before they fell on one line and looked like one.
- Seen with a ceiling and a platform above the enemy: Buster, Acid Barrier, Chain Blast, Bounce Ball. Power Gear and Triple, Giant, Homing, Rocket + Meteor:
  no errors. Fall time to an enemy in the middle: Buster about 0.3 s, Chain Blast about 1.2 s.

## Wave on Pile Driver: the dash swings (2027-01-01, tested in the game)

- **The plain dash:** the shot `uShellPlWe002` is there at once, Mega Man waits 0.1 to 0.15 s, then his steps are 10, 25, 34, 41, 50, 50... units per
  frame, 860 in all. Power Gear: 60 per frame, 1130 in all. The height (`+54`) does not change. `uShellPlWe002_Bom`: the explosion when it sticks.
- **Wave:** the script writes only the speed up, `+1864`; the game moves him itself and stops him at ceilings and floors. The swing follows the way he
  dashed, not the time. It has an effect only after the first 110 units or so. From the ground it goes up and back; in the air half up, half down.
- **Did not work:** writing the height itself pushed him into ceilings.
- **Fall limit:** `+1874` (-40 per frame) was too slow for the way down. The game copies it from its settings in every frame (`game.exe+2585C8` in
  water, `+258667` else), so both places are off during such a dash (`pile.code`), and the limit, the speed and the code are put back at its end.
- **To try it:** table lines 50 to 53 (every roll Pile Driver + Wave; height 120 / 240 / 400 / random; length 250 / 375 / 750; gear). Since the same day also in the
  normal rolls.
- **Seen in the game, last version:** every height and length on the ground, most of them in the air, medium and big with Power Gear; a low
  corridor (slides along the ceiling); walls and blocks (sticks, never inside); the pile sticks in an enemy and does the same damage as the plain one,
  also an enemy 230 or 350 up that the plain dash misses; table off in mid-dash (all put back).
- **Uneven:** with "short" the frames between two writes show: highest points 351 instead of 240, 109 instead of 120. "long" is the smoothest.
- **An enemy on the ground can be passed over** (8 damage instead of 16 or 24 when he flies over it): that is the trait's price.
- **Not tested:** pits, water, bosses, thin floors with the last version, long play.
- **Timer, seen in the same turn:** it waits from death until he can move again, and while Beat carries him (also after the second drop).

## More weapons for the traits (user's list, 2027-01-01): tested in the game the same day

| Weapon | New traits | How |
|---|---|---|
| Pile Driver | Wave | size chosen in the table lines 51, 52; since the evening 0.6 times the speed, 2.5 times the time, see below |
| Pile Driver | Homing | like Wave, but his speed up follows the height of the nearest enemy in front, at most 70 per frame |
| Pile Driver | Swift, Rocket | speed and time of the dash in the weapon settings `[q+3608]`: `+18/+1C`, `+10/+14` (second: Power Gear), only during a dash |
| Pile Driver | Giant | only the shockwave `uShellPlWe002_Bom`, 4 times. Growing stays out (user) |
| Pile Driver | Rapid | jump `264D20` out: the rebound (step 5 of the dash state) does not wait for its animation |
| Scramble Thunder | Rapid | limit of 40 objects, and the jump `26C3B9` out while he holds the pose (`265670`) |
| Scramble Thunder | Homing, Wave, Boomerang, Meteor, Triple, Gemini, Nova | on the flash, see below |
| Scramble Thunder | Mine | on the sparks |
| Block Dropper, Bounce Ball | Nova | 24 blocks, 18 balls |
| Blazing Torch | Meteor | starts 450 above the enemy, the fires fall straight down instead of at a slant |

From the game's code:
- **Thunder flash** (`uShellPlWe004`): flies with its direction `+1420/+1424` (0, -1; 0, +1 when he aims up, `[q+35D0]` = 1) and looks for walls on
  its way. Where it lands it makes two sparks (`_01`); on a wall they go up and down. It starts 10 over the floor, or 200 when it goes up. The jumps at
  `26FF4A` and `2700C2` choose that; they are out while one of these traits is on, so the flash always starts at 200.
- **Player state:** function at `[q+13E8]`, step at byte `q+8`. Pile Driver: `264690`, steps 3 dash, 4 stuck, 5 rebound.
- **Is he allowed to fire:** `26C410` (bits 24 and 18 of `+2F40`, cooldown, number of shots `26C090`).

- **Is a press taken:** `26C380` also asks the animation (`+6A0`, bits 10 and 11, read by `2665C0`). In the Thunder pose they are off for 0.6 s. That,
  not the object limit, was why Rapid gave no extra shots. On Pile Driver the same change would restart the dash before it starts, so it is not used.

Seen in the game (Block Man stage, 2027-01-01):
- **Thunder:** Rapid 1 shot per press at 10 presses a second (before: one per 0.6 s). Homing, Meteor hit. Gemini first moved the second flash 100 to
  the side: beside a wall it was inside the wall and fell through the floor, now both fly apart. Boomerang turned down into the floor, now over the top.
  The pose holds Mega Man still in the air, so Nova took him for standing; `flash.air` remembers how it was before the pose.
- **Pile Driver:** way 860 -> 1310 with Swift, 1392 with Rocket. Rebound 0.35 s -> 0.03 s with Rapid. Homing: the pile, 110 over his feet, goes to the
  enemy's height; 16 damage low and 250 up, 8 damage at 450 up (barely in reach, he can touch the enemy there). Nobody in front: straight on.
- **Block Dropper Nova:** always all around, the blocks start in the air. 24 blocks, 96 with Power Gear. **Torch Meteor:** a column of fire, 12 (24) damage.
- Mashing for 4.5 s each, up to 102 objects: no crash, at most 7 ms per tick. Rapid + Triple on Thunder is very bright (only as Legendary).
- Not tested: bosses, water, ceilings lower than 450 over the enemy, pits under Pile Driver Homing.

After the user had seen the clips (same day, tested in the game):
- **Torch Meteor with Power Gear:** the game sends 9 fires in three streams, 78, 49 and 13 degrees down. Meteor had turned all of them into one column.
  Now the steep stream starts 250 before the enemy and the flat one 250 behind it (`+50` of a `uShellPlWe006_Sub` can be written). Enemies left, on
  and right of the target: 12 damage each. Without the gear still one column of 3.
- **Pile Driver Wave was too short to see:** 0.43 s with the wind-up, now 0.83 s. Way 860 -> 1279 (Power Gear 1693), height 240 as before, swings 1.5 times as wide.
- **Mega Man leans into his way** (Wave and Homing, at most 45 degrees): `+1850` is his nose-down angle in degrees. `1151E0` builds the rotation at `+60` in
  every frame from `+1850/+1854/+1858` and sets only `+1854` (90 or -90, left or right) again. Writing `+60` itself is undone in every frame. The pile leans
  with him. Upright again after the dash, at a wall, and when something stops the dash. The turning point is at his feet.
- **Block Dropper Nova:** blocks more than 1500 over him end at once, else the next press waited 2.5 s for them (now 1.3 s).
