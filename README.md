# Mega Man 11 Weapon Randomizer

English | [繁體中文](README.zh-TW.md)

![Mega Man 11 Weapon Randomizer](images/megaman11_weapon_randomizer.png)

A Cheat Engine table that randomly cycles your equipped weapon and gear state every 30 seconds — designed for challenge runs and streaming.

Unofficial fan project, not affiliated with Capcom.

## Requirements

- [Cheat Engine 6.4+](https://www.cheatengine.org/)
  - sorry i didn't check the dependency - actually i only check with the newest version CE 7.7. Please tell me if you meet any problem in other version.
- Mega Man 11 (PC, Steam)

## Setup

1. Launch Mega Man 11.
2. Open Cheat Engine and load `RM11_WeaponRandomizer.CT`. The top line shows the version.
3. Cheat Engine will auto-attach to `game.exe`. If it doesn't, attach manually via the process list.

## Usage

| Action | Hotkey |
|--------|--------|
| Turn everything on/off | `Ctrl + A` |

- **On:** The randomizer immediately picks a weapon and gear state, then switches every 30 seconds of play. The time
  counts only while you can control Mega Man. It waits in menus, on stage select, at READY, at boss gates and intros, in scenes,
  and from a death or a rescue by Beat until you can move again. Then you get the rolled weapon back and the seconds go on.
- **Off:** All locks are released and the randomizer stops.

While it is on, the Awakener Chip stays active, so weapons don't use energy. All weapons are unlocked; enter a stage
after turning it on so the game picks them up. Rush Coil and Rush Jet can be called and used with every weapon, and a second call brings the new Rush at once, also in the middle of a Coil jump. Every shop item is on sale at a low price.

The main line has three sub items. `Ctrl + A` turns all of them on; untick what you don't want, and it stays off at the
next start until you load the table again.

- **Weapon randomizer:** the rolls of weapon, gear and trait. Without it you play as usual, only with the helpers.
- **AutoCharge:** also with the normal gear.
- **Auto-Restore Consumables at Shop:** go to the shop and your lives, tanks and other consumables are filled to the max at once, without talking or buying. You decide when to refill: nothing happens until you go there.

### What gets randomized

| Roll | Chance | Effect |
|------|--------|--------|
| Normal | 90% | Random weapon, gear held at Normal (can't activate gear) |
| Power Gear | 10% | Random weapon with Power Gear active and charge locked full |

All 9 weapons (including Mega Buster) are eligible. The AutoCharge chip is automatically enabled when Power Gear is active.

### Weapon traits

Every roll has a trait. All but Normal change the shots. The trait is shown on the overlay and in the table.

| Trait | Effect | Buster | Block | Acid | Chain | Thunder | Bounce | Torch | Pile | Tundra |
|---|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| Normal | The weapon as it is in the game | x | x | x | x | x | x | x | x | x |
| Giant | Twice as big in every phase (also explosions and the Torch dive), hits a bigger area | x | x | x | x | x | x | x | x | |
| Wild | Each shot flies off at its own angle | x | x | x | x | | x | x | | |
| Swift | 1.6 times as fast | x | x | x | x | x | x | x | x | |
| Homing | Turns toward the nearest enemy on the screen | x | x | x | x | x | x | x | x | |
| Heavy | Hits take double HP; the last hit has to be a normal one | x | x | x | x | x | x | x | x | x |
| Rapid | No wait between shots; shots still on the screen never stop the next one | x | x | x | x | x | x | x | x | x |
| Wave | Swings up and down | x | x | x | x | x | x | x | x | |
| Boomerang | Comes back | x | x | x | | x | x | x | | |
| Growing | Gets bigger as it flies, up to 3 times | x | x | x | x | x | x | x | | |
| Triple | Three shots in a fan | x | | x | x | x | x | x | | |
| Knockback | Throws enemies up and away, then they come down again; mid bosses only recoil a little, bosses are not moved | x | x | x | x | x | x | x | x | x |
| Rocket | Flies out, almost stops in the air for a moment, then shoots off 2.5 times as fast | x | | x | x | x | x | x | x | |
| Mine | Slows down and drifts | x | x | x | | x | x | x | | |
| Meteor | Falls from the top of the screen onto the nearest enemy, through ceilings and platforms | x | | x | x | x | x | x | | |
| Gemini | Two shots side by side | x | | x | x | x | x | x | | |
| Nova | Six shots: a fan over the upper half on the ground, all around in the air | x | x | x | x | x | x | x | | |

About 30% of all rolls are Normal. About 5% are **Legendary**: two traits at once, for example Nova + Wave. The overlay
shows them with a gold star.

On Acid Barrier the traits work on the shot, not on the barrier.

On Pile Driver they work on the dash: with Wave, Homing, Swift and Rocket it is Mega Man himself who swings, climbs to the enemy or gets
faster. With Wave the dash is slower and longer, and with Wave and Homing he leans into the way he flies. Giant makes its explosion 4 times as big, and with Rapid he does not bounce back after a hit.

On Scramble Thunder they work on the first flash. It flies, and the sparks start where it lands. Swift, Rocket and Mine work on the sparks.

### Seed

Every run has a seed, shown in the "Run seed" line of the table. The same seed gives the same weapons, times, gears and
traits. To use one, tick the line, type the number, then press `Ctrl + A` twice (off and on). (The angles of Wild are not part of it.)

## Good to know before playing

**Turning it on**

- Press `Ctrl + A` **before entering a stage**, or the unlocked weapons may not work there.
- The main line has three sub items, all on by default: **Weapon randomizer**, **AutoCharge** and **Auto-Restore Consumables at Shop**.
- Untick what you don't want. It stays off until you load the table again.
- With the Weapon randomizer off, you choose your weapon and gears as usual. The other helpers still work.

**Gear** (Weapon randomizer on)

- You can't use Speed Gear or turn on Power Gear yourself. The randomizer decides: 90% of rolls have no gear, 10% have Power Gear.
- You can still use Double Gear. The game's own rule applies: low HP only.
- On a Power Gear roll, the charge stays full and the gear never overheats.

**Weapons**

- You get a new weapon, gear and trait every 30 seconds. All 9 weapons can come up, including Mega Buster.
- You can switch weapons yourself until the next roll, but the trait only works on the rolled weapon.
- Weapons use no energy.
- AutoCharge also works without Power Gear.

**Time**

- It counts only while you can control Mega Man. It waits in menus, on stage select, at READY, at boss gates and intros, and in scenes.
- It also waits after a death or while Beat carries you, until you can move again. You keep the rolled weapon and the seconds.

**Traits**

- About 30% of rolls are "Normal" (no change), and about 5% are Legendary (two traits, gold star).
- The extra damage of Heavy never lands the last hit. A boss can have an empty HP bar and still be alive: hit it once more, with any weapon.
- Knockback doesn't move bosses, and mid bosses only recoil a little.
- Meteor falls through ceilings and platforms.
- On Acid Barrier, traits change the shot, not the barrier.

**Rush and shop**

- Rush Coil and Rush Jet work with every weapon, and you keep that weapon. You can call Rush again at once, even in the middle of a Coil jump.
- Every shop item is on sale at a low price.
- Go to the shop and your lives, tanks and other consumables are filled to the max at once, without talking or buying. You decide when: nothing happens until you go there.

**Before a run**

- Back up your save and use a separate save slot. The table changes your weapon unlocks, shop items and consumables, and saving will probably keep those changes.
- To race with the same rolls, use the same seed and the same table version. Only the angles of Wild will differ.

## Streaming Overlay

The `overlay/` folder contains a browser-based bar you can add to OBS or any streaming software.

### OBS Setup

1. Add a **Browser Source** to your scene.
2. Check **Local file** and browse to `overlay/overlay.html`.
3. Set **Width** to however wide you want the bar (e.g. 900; on a narrow bar long weapon names are cut).
4. Set **Height** to **72** (the bar has no padding — position it in OBS as needed).
5. Check **Transparent background**.

The overlay reads the randomizer state automatically while the CT is active. When the randomizer is off it shows a dim placeholder.
The bar and the seconds count down to the next roll. While the time stops, the bar is grey and says "paused".

### Language

Weapon names are auto-detected from your browser language. You can override with a URL parameter:

| Language | URL |
|----------|-----|
| English (default) | `overlay.html` |
| Japanese | `overlay.html?lang=ja` |
| Traditional Chinese | `overlay.html?lang=zh` |

To add a new language, copy `overlay/weapons.js`, rename it `overlay/weapons.XX.js` (where `XX` is the BCP 47 language tag), and translate the names in order, and the word `pausedWord`.

## File Overview

```
RM11_WeaponRandomizer.CT  — Cheat Engine table (load this)
lua/rm11.lua              — the table's Lua code; edit here, then run: python tools/build_ct.py
tests/test_rm11.lua       — offline tests, no game needed: sh tests/run_all.sh
overlay/
  overlay.html            — OBS browser source overlay
  weapons.js              — English weapon names
  weapons.ja.js           — Japanese weapon names
  weapons.zh.js           — Traditional Chinese weapon names
  rm11_stream.js          — Written by the CT at runtime; do not edit
  0.webp – 8.webp         — Weapon icons (index matches weapon slot)
README.zh-TW.md           — Playing guide in Traditional Chinese
images/                   — Logos (English and Japanese)
```
