# Memory Pointer Reference

All runtime addresses change each session. Always dereference from the static game.exe offsets below.

---

## Entity Manager

**Pointer:** `[game.exe + 0xC3EFA8]` = manager base (static)

Known child offsets (each holds a pointer to the respective entity object):

| Offset | Entity | Notes |
|--------|--------|-------|
| `+0x1D0` | Player object → `q` | null when not in stage; in story scenes (lab, castle) another object (`uAppModel`, HP field 0): only class `uPl000` is Mega Man |
| `+0x238` | Last enemy in the enemy list | HP at `+0x183C`; an ordinary enemy or a boss (seen 2026-12-25, see [traits_research.md](traits_research.md)) |
| `+0x358` | Last HUD object | not a boss object; `+0x4628` is only meaningful while the boss HP bar is that object (guess) |

---

## Player Base

**Pointer:** `[[game.exe + 0xC3EFA8] + 0x1D0]` = `q`

| Field | Address | Type | Notes |
|-------|---------|------|-------|
| HP | `q + 0x183C` | 4 Bytes | 0 = dead |
| State value | `q + 0x2E98` | Float | 0 = normal; non-zero = transition state (Beat rescue, and others); safe to enforce gear type only when 0 |
| Weapon slot | `q + 0x341C` | 4 Bytes | 0–8; the game sets it to 0 for a new player object (after a death, new stage) |
| Can be controlled | `q + 0x2A10` | Byte | 1 = normal play, also ladders, hits, Rush; 0 = READY, boss gate and intro, victory scene, dead, Beat (seen 2026-12-25) |
| Charge gauge | `q + 0x35A8` | Float | continuous charge value |
| Charge level | `q + 0x35AC` | Byte | 0=bean, 1=small, 2=full, 3=over |

---

## Boss Base - Current

**Pointer:** `[[game.exe + 0xC3EFA8] + 0x238]` = `b` (null when no boss loaded)

| Field | Address | Type | Notes |
|-------|---------|------|-------|
| Boss HP | `b + 0x183C` | 4 Bytes, Signed | <=0 = dead; source: AutoSplit CT |

---

## Boss Base - Alternate

**Pointer:** `[[game.exe + 0xC3EFA8] + 0x358]` = `b` (null when no boss loaded)

| Field | Address | Type | Notes |
|-------|---------|------|-------|
| Boss HP | `b + 0x4628` | 4 Bytes | 0 = dead; source: AutoSplit CT |

---

## Scene State

**Pointer:** `[[game.exe + 0xB87690] + 0x50]` = scene ID (4 Bytes)

| Value | Scene |
|-------|-------|
| 1 | Block Man's stage |
| 2 | Acid Man's stage |
| 9, 10, 11, 12 | Wily stages 1 to 4 (11: boss rush) |
| 13 | Shop, talks in the lab |
| 14 | Castle map and its cutscene |
| 22 | Stage select, and the scene that shows a new weapon (there is a player object, and it can be controlled) |

### Other objects that tell what is going on

Manager lists (first `+0x20 + 0x30*n`, last `+0x28 + 0x30*n`): list 10 has `uPl200` = Rush and `uPl202` = Beat while they are there,
list 17 has `uGUISubScreen` = weapon menu, `uGUIOption` = options, `uGUIReady` = READY.

---

## Gear Base

**Pointer:** `[game.exe + 0xB87A58]` = `g`

| Field | Address | Type | Notes |
|-------|---------|------|-------|
| Gear gauge | `g + 0x4A4` | Float | 0.0=empty, 300.0=overheat |
| Gear type | `g + 0x4B8` | Byte | 0=Speed, 1=Power, 2=Double, 3=Normal |
| Cooldown gauge | `g + 0x4C0` | Float | |

---

## Save/Inventory Base

**Pointer:** `[game.exe + 0xC3F710]` = `p`

### Weapon Unlock

| Field | Address | Type | Notes |
|-------|---------|------|-------|
| Weapon unlock flags | `p + 0x3C70` | 2 Bytes | bitmask; 2047 = all 9 weapons |

### Equipment Chip Flags

Array base: `p + 0x3B10` (1 byte per chip, contiguous; 1 = active, 0 = inactive)

| Index | Address | Item |
|-------|---------|------|
| 0 | `p + 0x3B10` | Energy Balancer |
| 1 | `p + 0x3B11` | Auto-Charge Chip |
| 2 | `p + 0x3B12` | ? (likely Pierce Protector) |
| 3 | `p + 0x3B13` | ? (likely Buddy Call Plus) |
| 4 | `p + 0x3B14` | Bolt Catcher |
| 5 | `p + 0x3B15` | Energy Catcher |
| 6 | `p + 0x3B16` | Capsule Catcher |
| 7 | `p + 0x3B17` | Shock Absorber |
| 8 | `p + 0x3B18` | Buster Plus Chip |
| 9 | `p + 0x3B19` | Energy Balancer Neo |
| 10 | `p + 0x3B1A` | Cooling System |
| 11 | `p + 0x3B1B` | Awakener Chip |
| 12 | `p + 0x3B1C` | Speed Gear Booster |
| 13 | `p + 0x3B1D` | Power Shield |
| 14 | `p + 0x3B1E` | Energy Dispenser |
| 15 | `p + 0x3B1F` | Cooling System ∞ |
| 16 | `p + 0x3B20` | Spike Boots |

### Shop Item Bought Counts

See [shop_inventory.md](shop_inventory.md) for the full table. Key entries:

| Item | Address | Notes |
|------|---------|-------|
| EnergyBalancer | `p + 0x3A60` | gate condition for NeoEnergyBalancer unlock |
| AutoCharge | `p + 0x3A78` | also used to mark chip as purchased |
| NeoEnergyBalancer | `p + 0x3AC8` | |

Formula: `p + 0x3A40 + item_index * 8` (stride 8, byte at base of each slot).

### Shop Item Slot Flags

`p + 0x3A44 + item_index * 8` — written to `1` by the game at `game.exe+23549F` during shop init for each populated slot. This is a separate field from the bought count (which sits at offset +0 of each slot, not +4). It does **not** control shop visibility or purchase availability.

---

## Code Patches

### Always Saturday (shop discount)

- **AOB:** `48 C1 FA 17 48 8B C2 48 C1 E8 3F 48 03 D0` (CT uses AOB scan; inferred static location `game.exe + 0x911686` — **unverified**, see TODO section)
- **Patch:** `48 33 D2 BA A9 1F 1D 6B 90 90 90 90 90 90`
- Replaces day-of-week computation with a constant that always evaluates to Saturday.

### Never Use Ammo

- **AOB:** `85 C9 0F 4F C1 89 84 B7 78 04 00 00 48 8B 74 24 38`
- **Patch offset:** `+5`, 7 bytes → `90 90 90 90 90 90 90`

### Rush with every weapon

Tested in the game 2026-12-25 (Coil and Jet, all weapons fired on the Jet, weapon changes during the ride).

| Address | Original | Patch | What it does |
|---------|----------|-------|--------------|
| `game.exe + 0x26B873` | `0F 85 20 01 00 00` | 6 x `90` | Rush was called (bit 38 of `q + 0x2F40`): weapon slot becomes 0 |
| `game.exe + 0x24AFAE` | `75 3B` | 2 x `90` | waiting Rush: leaves when the weapon in use (`q + 0x3410`) is not 0 |
| `game.exe + 0x24AF0C` | `75 DD` | 2 x `90` | Rush in use: the same check |

### A second Rush at once

Tested in the game 2026-12-25. `q + 0x3748` = the Rush that is there (`uPl200`: `+8` state 1 comes down, 3 waits, 4 used, 5/6 leaves; `+3850` 0 Coil, 1 Jet).
The call is at `game.exe + 0x247D50`; it already has a part that lets go of the old Rush and makes a new one.

| Address | Original | Patch | What it does |
|---------|----------|-------|--------------|
| `game.exe + 0x247E37` | `74 31` | 2 x `90` | called by key (`q + 0x37BC` = 11): skips that part. Original while Rush waits within 300 units of Mega Man |
| `game.exe + 0x247E53` | `74 15` | 2 x `90` | the old Rush is not done yet: keep him |
| `game.exe + 0x247E5C` | `C6 87 02 38 00 00 01` | `C6 87 08 00 00 00 05` | old Rush: flies up (state 5) instead of vanishing |

| Case | Plain game | With the table |
|------|-----------|----------------|
| Coil jump, then Jet | ignored until Coil is gone, about 0.75 s | Jet beside Mega Man after 0.1 to 0.3 s, also in the air |
| Rush far away, other Rush | changes on his old spot, far away | new one beside Mega Man in 0.4 s |
| Rush far away, same Rush | only leaves | new one beside Mega Man in 0.4 s |
| Rush beside Mega Man, other Rush | changes on the spot in 0.1 s | the same |
| Rush beside Mega Man, same Rush | leaves | the same |

### Shop Unlock — Force All Items Available

Patches all 11 conditional `set` instructions to `mov al, 1` + NOP (`B0 01 90`), making every locked shop item always appear as available.

| Address | Item | Original |
|---------|------|---------|
| `game.exe + 0x235374` | Pierce Protector | `0F 93 C0` (setae) |
| `game.exe + 0x235380` | Bolt Catcher | `0F 95 C0` (setne) |
| `game.exe + 0x235399` | Energy Catcher | `0F 93 C0` (setae) |
| `game.exe + 0x2353B2` | Capsule Catcher | `0F 93 C0` (setae) |
| `game.exe + 0x2353CB` | Buster Plus Chip | `0F 93 C0` (setae) |
| `game.exe + 0x2353FC` | Energy Balancer Neo | `0F 95 C0` (setne) |
| `game.exe + 0x235423` | Cooling System | `0F 93 C0` (setae) |
| `game.exe + 0x23543C` | Awakener Chip | `0F 93 C0` (setae) |
| `game.exe + 0x235455` | Speed Gear Booster | `0F 93 C0` (setae) |
| `game.exe + 0x23546E` | Power Shield | `0F 93 C0` (setae) |
| `game.exe + 0x235487` | Cooling System ∞ | `0F 93 C0` (setae) |

---

## Shop Unlock Analysis

The shop init function spans roughly `game.exe + 0x2352C0` – `0x2354F3`.

| Address | Purpose |
|---------|---------|
| `game.exe + 0x235320` | Init loop start: sets all 26 item records byte 0 = 1 |
| `game.exe + 0x235374` | Condition block start: 11 `set` instructions overwrite specific item records |
| `game.exe + 0x2353E8` | Function call gating the NeoEnergyBalancer check (returns 0 → always unlock) |
| `game.exe + 0x2353F5` | NeoEnergyBalancer condition block: reads EnergyBalancer bought count at `[r14+0x3A60]` |
| `game.exe + 0x235490` | Loop top: `cmp [rdx], 00` — skips empty item slots |
| `game.exe + 0x23549F` | `mov [rax+rcx*8+3A44], 01` — writes slot flag (separate from bought count) |
| `game.exe + 0x2354C0` | Writes purchase status into item record byte 1 |
| `game.exe + 0x2354CE` | Loop increment: `inc ebx / add rdx,3 / cmp ebx,1A / jb 235490` |

Item records table: `[rdi + 0x4CF8] + item_index * 3`
- Byte 0: unlock slot (1 = visible in shop, 0 = hidden) — set to 1 by init loop, overwritten by condition checks
- Byte 1: purchase status flag — written by loop body at `game.exe+2354C0`

The condition checks at `235374`–`235487` read progress counters at `p + 0x3B34 / 0x3B38 / 0x3B3C / 0x3B40` and compare them against thresholds from item config data. Patching each `set` to `mov al, 1` bypasses the check unconditionally.

---

## TODO: Unverified Addresses

These addresses were inferred from disassembly context but were never explicitly verified in-game. Verify before relying on them.

| Address | Claimed Purpose | Source | Status |
|---------|----------------|--------|--------|
| `game.exe + 0x911686` | Always Saturday (ShopDiscount) static location | Inferred from disassembly near AOB match | Verified 2026-12-25: the only match in the running game. CT uses AOB scan |
