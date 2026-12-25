--TRAINERGENERATORSTART--
RequiredCEVersion=6.4
if (getCEVersion==nil) or (getCEVersion()<RequiredCEVersion) then
  messageDialog('Please install Cheat Engine '..RequiredCEVersion, mtError, mbOK)
  closeCE()
end

local minimum_delay =  5   -- sec
local maximum_delay = 10   -- sec
local minimum_weapon =  0
local maximum_weapon =  8

local weapon_names = {
  [0] = "Mega Buster",
  [1] = "Block Dropper",
  [2] = "Acid Barrier",
  [3] = "Chain Blast",
  [4] = "Scramble Thunder",
  [5] = "Bounce Ball",
  [6] = "Blazing Torch",
  [7] = "Pile Driver",
  [8] = "Tundra Storm",
}

-- Weapon traits: a random extra that changes the shots of the weapon and is seen on them.
-- "slots" lists only the weapons on which the trait was seen to work (doc/traits_research.md).
-- "try" lists weapons where it is written but not yet seen in the game; new_traits = true turns those on for a test.
local new_traits = false
local no_trait_percent = 30          -- on weapons that can have a trait
local traits = {
  { id = "giant", name = "Giant", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true },
    try = { [7] = true, [8] = true } },
  { id = "wild", name = "Wild", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [5] = true },
    try = { [4] = true, [6] = true } },
  { id = "swift", name = "Swift", slots = { [0] = true, [3] = true, [4] = true, [5] = true },
    try = { [1] = true, [2] = true, [6] = true } },
  { id = "homing", name = "Homing", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [5] = true, [6] = true },
    try = { [4] = true } },
  { id = "heavy", name = "Heavy", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "rapid", name = "Rapid", slots = { [0] = true, [1] = true, [3] = true, [5] = true, [6] = true },
    try = { [2] = true, [8] = true } },
  { id = "wave", name = "Wave", slots = { [0] = true, [2] = true, [3] = true, [5] = true },
    try = { [1] = true, [4] = true, [6] = true } },
  { id = "boomerang", name = "Boomerang", slots = { [0] = true, [2] = true, [5] = true },
    try = { [1] = true, [3] = true, [4] = true, [6] = true } },
  { id = "grow", name = "Growing", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true },
    try = { [7] = true, [8] = true } },
  { id = "triple", name = "Triple", slots = { [0] = true, [2] = true, [3] = true, [6] = true },
    try = { [1] = true, [4] = true, [5] = true } },
  { id = "drain", name = "Drain", slots = {},
    try = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "poison", name = "Poison", slots = {},
    try = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "freeze", name = "Freeze", slots = {},
    try = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "knockback", name = "Knockback", slots = {},
    try = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "orbit", name = "Orbit", slots = {},
    try = { [0] = true, [2] = true, [3] = true, [5] = true, [6] = true } },
  { id = "rocket", name = "Rocket", slots = {},
    try = { [0] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true } },
  { id = "mine", name = "Mine", slots = {},
    try = { [0] = true, [1] = true, [2] = true, [3] = true, [5] = true, [6] = true } },
  { id = "meteor", name = "Meteor", slots = {},
    try = { [0] = true, [2] = true, [3] = true, [5] = true, [6] = true } },
  { id = "gemini", name = "Gemini", slots = {},
    try = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true } },
  { id = "nova", name = "Nova", slots = {},
    try = { [0] = true, [2] = true, [3] = true, [6] = true } },
}
local GIANT_SIZE   = 2.0
local WILD_MIN, WILD_MAX = 8, 25     -- degrees, up or down
local SWIFT_SPEED  = 1.6
local HOMING_TURN  = 540             -- degrees per second; slower turns circle around the enemy
local HOMING_SPEED = 0.75
local HOMING_TIME  = 1.0             -- seconds; after that the shot flies on, so it can not circle forever
local HOMING_RANGE = 2000            -- game units
local WAVE_ANGLE, WAVE_SPEED = 60, 2 -- degrees; swings per second
local BACK_AFTER, BACK_TURN  = 0.35, 900             -- Boomerang: seconds; degrees per second
local GROW_SPEED, GROW_MAX   = 2.5, 3                -- times its size per second; largest size
local TRIPLE_ANGLE = { [0] = 12, 25, 12, 12, 0, 15, 12 }    -- degrees, per weapon slot
local TRIPLE_GAP   = { [4] = 120 }                          -- sparks can not be turned: game units between them
local GEMINI_GAP   = 45                                     -- game units up and down
local EXTRA_SHOTS  = { triple = 2, gemini = 1, nova = 5 }
local DRAIN_HP, DRAIN_WAIT   = 2, 0.2                -- 2 = one bar; seconds before the next drain
local POISON_WAIT, POISON_TIMES = 0.5, 6
local FREEZE_TIME  = 1.5
local PUSH_WAY, PUSH_TIME    = 150, 0.15             -- game units; seconds
local ORBIT_RADIUS = 300
local ROCKET_FROM, ROCKET_TO, ROCKET_TIME = 0.25, 2.5, 0.6
local MINE_AFTER   = 0.3
local METEOR_UP, METEOR_AHEAD = 450, 500
local SWING        = 100                             -- Wave on weapons that are moved: game units up and down
-- Weapons whose own speed or direction can not be written: the script changes how far they moved instead.
local MOVE_SPEED   = { [1] = true, [2] = true, [6] = true }
local MOVE_SWING   = { [1] = true, [4] = true, [6] = true }
local MOVE_TURN    = { [4] = true }
local shot_slot = {                  -- class name of a shot -> weapon slot
  uShellPlBuster = 0, uShellPlWe000 = 1, uShellPlWe003 = 5,
  uShellPlWe001 = 2, uShellPlWe001Buster = 2, uShellPlWe001Shot = 2,
  uShellPlWe002 = 7, uShellPlWe002_Bom = 7, uShellPlWe005 = 8,
  uShellPlWe004 = 4, uShellPlWe004_01 = 4, uShellPlWe004_02 = 4,
  uShellPlWe006 = 6, uShellPlWe006_00 = 6, uShellPlWe006_01 = 6, uShellPlWe006_Sub = 6,
  uShellPlWe007 = 3, uShellPlWe007Bom = 3, uShellPlWe007Power = 3,
}

local addresslist        = getAddressList()
local autocharge_normal_entry = addresslist.getMemoryRecordByID(42)
local restore_entry           = addresslist.getMemoryRecordByID(47)
local status_entry            = addresslist.getMemoryRecordByID(21)
local seed_entry              = addresslist.getMemoryRecordByID(48)

local t              = createTimer(nil)
local gauge_timer    = createTimer(nil)
local shop_timer     = createTimer(nil)
local trait_timer    = createTimer(nil)
local weapon         = 0
local trait          = nil           -- entry of traits, or nil
local seed           = 0             -- the whole run follows from this number
local typed_seed     = nil           -- used for the next start only
local roll_count     = 0
local new_interval   = 1000
local lock_charge         = false
local autocharge_flag     = nil
local inv_base            = nil
local boss_suppress_until = 0
local shop_discount_addr  = nil
local SHOP_DISC_ORIG  = "48 C1 FA 17 48 8B C2 48 C1 E8 3F 48 03 D0"
local SHOP_DISC_PATCH = "48 33 D2 BA A9 1F 1D 6B 90 90 90 90 90 90"
local tick_clock       = 0
local stream_timer     = createTimer(nil)
local stream_file      = nil  -- resolved on first activation

local function resolve_stream_file()
  if stream_file then return end
  local path = MainForm.SaveDialog1.Filename
  if path == "" then path = MainForm.OpenDialog1.Filename end
  local dir = path:match("(.*\\)") or (os.getenv("TEMP") .. "\\")
  stream_file = dir .. "overlay\\rm11_stream.js"
end

local function read_pointer(a)
  local ok, p = pcall(readQword, a)
  if not ok or not p or p < 0x10000 then return nil end
  return p
end

local function resolve_manager()                       -- entity manager
  local base = getAddress("game.exe")
  if base == 0 then return nil end
  return read_pointer(base + 0x00C3EFA8)
end

local function resolve_player_base()
  local m = resolve_manager()
  return m and read_pointer(m + 0x1D0)                 -- player object (q); nil when not in stage
end

-- Class name of a game object: vtable -> getDTI (lea rax,[rip+x]; ret) -> class data -> name.
-- Also proves that the address really is an object, so nothing else is ever written to.
local class_names = {}
local function class_name(obj)
  local vt = read_pointer(obj)
  if not vt then return nil end
  local name = class_names[vt]
  if name == nil then
    local f   = read_pointer(vt + 0x20)
    local op  = f and readInteger(f)
    local rel = f and readInteger(f + 3, true)
    if not op or not rel or (op & 0xFFFFFF) ~= 0x058D48 then return nil end
    local text = read_pointer(f + 7 + rel + 8)
    name = text and readString(text, 64)
    if not name then return nil end
    class_names[vt] = name
  end
  return name
end

local LIST_ENEMIES, LIST_SHOTS = 11, 13
local function objects(list)
  local out, seen = {}, {}
  local m = resolve_manager()
  if not m then return out end
  local a    = read_pointer(m + 0x20 + 0x30 * list)
  local last = read_pointer(m + 0x28 + 0x30 * list)
  while a and not seen[a] and #out < 200 do
    out[#out + 1], seen[a] = a, true
    if a == last then break end
    a = read_pointer(a + 0x18)
  end
  return out
end

-- Highest HP among the bosses in the stage, nil without a boss. Bosses are the classes uEm8xx and uEm9xx.
-- (The last object of the enemy list, used up to v0.6, can be any ordinary enemy.)
local function boss_hp()
  local best
  for _, a in ipairs(objects(LIST_ENEMIES)) do
    local name = class_name(a)
    if name and name:match("^uEm[89]%d%d$") then
      local hp = readInteger(a + 0x183C, true)
      if hp and (not best or hp > best) then best = hp end
    end
  end
  return best
end

local function resolve_gear_base()
  -- Address Gear Type:  byte,  ["game.exe"+00B87A58] → 4B8, 0: SpeedGear, 1:PowerGear, 2:DoubleGear, 3:Normal
  -- Address Gear Gauge: float, ["game.exe"+00B87A58] → 4A4, 0.0: Empty, 300.0:Overheat.
  local base = getAddress("game.exe")
  if base == 0 then return nil end
  local ok, p = pcall(readQword, base + 0x00B87A58)
  if not ok or not p or p == 0 then return nil end
  return p
end

local function resolve_inv_base()
  if inv_base then return inv_base end
  local base = getAddress("game.exe")
  if base == 0 then return nil end
  local ok, p = pcall(readQword, base + 0x00C3F710)  -- save/inventory base (p)
  if not ok or not p or p == 0 then return nil end
  inv_base = p
  return inv_base
end

local function scan_shop_discount(pattern)
  return AOBScanModuleUnique("game.exe", pattern, "+X")
end

local function get_autocharge_flag()
  if autocharge_flag then return autocharge_flag end
  local base = getAddress("game.exe")
  if base == 0 then return nil end
  local ok, p = pcall(readQword, base + 0x00C3F710)  -- save/inventory base (p)
  if not ok or not p or p == 0 then return nil end
  autocharge_flag = p + 0x3B11                         -- AutoCharge chip flag
  return autocharge_flag
end

local function unlock_weapons()
  local base = getAddress("game.exe")
  if base == 0 then return end
  local ok, p = pcall(readQword, base + 0x00C3F710)  -- save/inventory base (p)
  if not ok or not p or p == 0 then return end
  local current = readSmallInteger(p + 0x3C70)
  writeSmallInteger(p + 0x3C70, current | 511)          -- weapon unlock flags: force weapons 0-8 (bits 0-8), leave Rush bits as-is
  writeInteger(p + 0x3A78, 1)                          -- AutoCharge bought count: mark as purchased
end

local function unlock_shop_items()
  local base = getAddress("game.exe")
  if base == 0 then return end
  local ok, p = pcall(readQword, base + 0x00C3F710)  -- save/inventory base (p)
  if not ok or not p or p == 0 then return end
  local parts = {
    0x3A60, -- EnergyBalancer
    0x3A78, -- AutoCharge
    0x3A90, -- SubTankBag (Tank Container)
    0x3A98, -- FriendCall_upgrade (Buddy Call Plus)
    0x3AA0, -- BoltCatcher
    0x3AA8, -- EnergyCatcher
    0x3AB0, -- CapsuleCatcher
    0x3AB8, -- ShockAbsorber
    0x3AC0, -- AdvancedBuster (Buster Plus Chip)
    0x3AC8, -- NeoEnergyBalancer
    0x3AD0, -- CoolingSystem
    0x3AD8, -- FreeWeapon (Awakener Chip)
    0x3AE0, -- SpeedgearAccelerator (Speed Gear Booster)
    0x3AE8, -- EnergyBarrier (Power Shield)
    0x3AF0, -- EnergyDispenser
    0x3AF8, -- FreeGearGauge (Cooling System Infinity)
    0x3B00, -- SpikeBoots
    0x3B08, -- MysteriousChip
  }
  for _, offset in ipairs(parts) do
    if readByte(p + offset) == 0 then
      writeByte(p + offset, 1)
    end
  end
end

local function in_shop()
  local base = getAddress("game.exe")
  if base == 0 then return false end
  local ok, p = pcall(readQword, base + 0x00B87690)  -- scene state manager
  if not ok or not p or p == 0 then return false end
  local ok2, v = pcall(readInteger, p + 0x50)          -- scene ID; 13 = shop
  if not ok2 then return false end
  return v == 13
end

local function restore_consumables()
  if not restore_entry.Active then return end
  if not in_shop() then return end
  local p = resolve_inv_base()
  if not p then return end
  writeByte(p + 0x3A40, 9)  -- 1-UP
  writeByte(p + 0x3A48, 9)  -- Energy Tank
  writeByte(p + 0x3A50, 1)  -- Mystery Tank
  writeByte(p + 0x3A58, 9)  -- Weapon Tank
  writeByte(p + 0x3A68, 3)  -- Pierce Protector
  writeByte(p + 0x3A70, 1)  -- Super Guard
  writeByte(p + 0x3A80, 3)  -- Eddie Call
  writeByte(p + 0x3A88, 3)  -- Beat Call
end

local function write_stream()
  resolve_stream_file()
  local elapsed_ms   = (os.clock() - tick_clock) * 1000
  local remaining_ms = math.max(0, new_interval - elapsed_ms)
  local gear_str     = lock_charge and "Power Gear" or "Normal"
  local js = string.format(
    'window.rmState={"active":true,"gear":"%s","icon":%d,"interval":%d,"remaining":%d,"maximum":%d,"trait":"%s","seed":%d};',
    gear_str, weapon, new_interval, math.floor(remaining_ms), maximum_delay * 1000,
    trait and trait.id or "", seed
  )
  local f = io.open(stream_file, "w")
  if f then f:write(js) f:close() end
end

-- What the gear control has to respect right now: player_dead, boss_dying (first 10 s after a boss falls)
local function gear_hold()
  local q = resolve_player_base()
  local player_dead = q and readInteger(q + 0x183C) == 0         -- q+0x183C: player HP
  local hp = boss_hp()
  if hp then
    if hp < 1 then
      if boss_suppress_until == 0 then boss_suppress_until = os.clock() + 10 end
    else
      boss_suppress_until = 0  -- boss alive, reset
    end
  end
  return player_dead, boss_suppress_until > 0 and os.clock() < boss_suppress_until
end

local function lock_state()
  local p    = resolve_inv_base()
  local gear = resolve_gear_base()
  local q    = resolve_player_base()

  local player_dead, boss_suppress = gear_hold()
  -- Beat rescue check (q+0x2E98 float ~= 0) is off on purpose

  if p then
    writeByte(p + 0x3B1B, 1)  -- Awakener Chip: always active
    writeByte(p + 0x3B1F, 1)  -- Cooling System ∞: always active
    writeByte(p + 0x3B11, lock_charge and 1 or (autocharge_normal_entry.Active and 1 or 0))  -- AutoCharge chip flag
  end
  if gear then
    writeFloat(gear + 0x4A4, 0.0)   -- gear gauge: always drain
    writeFloat(gear + 0x4C0, 0.0)   -- cooldown gauge: always drain
    local gear_type_addr = gear + 0x4B8
    local gear_type      = readByte(gear_type_addr)
    if player_dead then
      if gear_type ~= 3 then writeByte(gear_type_addr, 3) end  -- force Normal
    elseif boss_suppress then
      -- no action: let cutscene play freely
    else
      if lock_charge then
        -- if gear_type == 0 or gear_type == 3 then writeByte(gear_type_addr, 1) end
        if gear_type == 0 or gear_type == 3 then writeByte(gear_type_addr, 1) end
      else
        if gear_type == 0 or gear_type == 1 then writeByte(gear_type_addr, 3) end
      end
    end
  end
  if lock_charge and not player_dead and not boss_suppress then
    if q then
      writeFloat(q + 0x35A8, 100.0)  -- charge gauge
      writeByte(q + 0x35AC, 2)       -- charge level: full charge
    end
  end
end

-- Random numbers of one roll: they depend only on the seed and the number of the roll, so a run can be
-- repeated with its seed on any Cheat Engine version. (xorshift32)
local function roll_dice(n)
  local x = (seed * 2654435761 + n * 40503 + 1) & 0xFFFFFFFF
  if x == 0 then x = 1 end
  local function dice(lo, hi)
    x = x ~ (x << 13) & 0xFFFFFFFF
    x = x ~ (x >> 17)
    x = x ~ (x << 5) & 0xFFFFFFFF
    return lo + (x >> 4) % (hi - lo + 1)
  end
  for _ = 1, 8 do dice(0, 1) end
  return dice
end

-- Triple, Gemini, Nova: the game's calls that fire these weapons go through a bit of new code that calls the same
-- function again rm11_triple_on times (0: as usual). Only done when the game code is exactly the known one; undone on stop.
local TRIPLE_SITES = {               -- where the call is, what it calls, its bytes
  { 0x270D42, 0x26EB70, { 0xE8, 0x29, 0xDE, 0xFF, 0xFF } },   -- small Buster shot (charged shots stay single)
  { 0x270C4F, 0x26F4D0, { 0xE8, 0x7C, 0xE8, 0xFF, 0xFF } },   -- Acid Barrier: the shot
  { 0x270C8B, 0x270390, { 0xE8, 0x00, 0xF7, 0xFF, 0xFF } },   -- Blazing Torch
  { 0x270C95, 0x270740, { 0xE8, 0xA6, 0xFA, 0xFF, 0xFF } },   -- Chain Blast
  { 0x270C3B, 0x26F0D0, { 0xE8, 0x90, 0xE4, 0xFF, 0xFF } },   -- Block Dropper (all blocks of one press)
  { 0x270C6D, 0x26FA00, { 0xE8, 0x8E, 0xED, 0xFF, 0xFF } },   -- Bounce Ball (all balls of one press)
  { 0x270C77, 0x26FE80, { 0xE8, 0x04, 0xF2, 0xFF, 0xFF } },   -- Scramble Thunder
}
local TRIPLE_START = [[
alloc(rm11_triple,1024,game.exe)
label(rm11_triple_on)
registersymbol(rm11_triple_on)
rm11_triple:
rm11_triple_on:
  dd 0
]]
local TRIPLE_SITE = [[
label(rm11_triple_N)
label(rm11_triple_more_N)
label(rm11_triple_done_N)
align 10
rm11_triple_N:
  push rbx
  push rsi
  sub rsp,28
  mov rbx,rcx
  mov esi,[rm11_triple_on]
  call game.exe+TARGET
rm11_triple_more_N:
  test esi,esi
  jle rm11_triple_done_N
  mov rcx,rbx
  call game.exe+TARGET
  dec esi
  jmp rm11_triple_more_N
rm11_triple_done_N:
  add rsp,28
  pop rsi
  pop rbx
  ret
]]
local triple_flag = nil              -- address of rm11_triple_on while the new code is in place

local function triple_install()
  triple_flag = nil
  local base = getAddress("game.exe")
  local code, calls = TRIPLE_START, ""
  for n, site in ipairs(TRIPLE_SITES) do
    local bytes = readBytes(base + site[1], 5, true)
    for i, b in ipairs(site[3]) do if not bytes or bytes[i] ~= b then return end end
    code  = code .. TRIPLE_SITE:gsub("_N", "_" .. n):gsub("TARGET", string.format("%X", site[2]))
    calls = calls .. string.format("game.exe+%X:\n  call rm11_triple_%d\n", site[1], n)
  end
  if autoAssemble(code .. calls) then triple_flag = getAddressSafe("rm11_triple_on") end
end

local function triple_remove()       -- the new code itself stays in memory: the game may be inside it right now
  if not triple_flag then return end
  writeInteger(triple_flag, 0)
  for _, site in ipairs(TRIPLE_SITES) do writeBytes(getAddress("game.exe") + site[1], table.unpack(site[3])) end
  triple_flag = nil
end

local function trait_possible(tr, slot)
  return (tr.slots[slot] or new_traits and tr.try and tr.try[slot]) and (not EXTRA_SHOTS[tr.id] or triple_flag)
end

local function pick_trait(slot, dice)
  local can = {}
  for _, tr in ipairs(traits) do if trait_possible(tr, slot) then can[#can + 1] = tr end end
  if #can == 0 or dice(1, 100) <= no_trait_percent then return nil end
  return can[dice(1, #can)]
end

local function randomize()
  unlock_weapons()
  roll_count   = roll_count + 1
  local dice   = roll_dice(roll_count)
  weapon       = dice(minimum_weapon, maximum_weapon)
  new_interval = dice(minimum_delay, maximum_delay) * 1000
  lock_charge  = dice(1, 10) == 1      -- 10%: Power Geared, 90%: Normal
  trait        = pick_trait(weapon, dice)

  local player = resolve_player_base()
  if player then writeInteger(player + 0x341C, weapon) end  -- weapon slot

  -- Same rules as lock_state: hands off the gear while dead or while a boss is dying;
  -- lock_state applies the new state when that is over.
  local player_dead, boss_suppress = gear_hold()
  if not player_dead and not boss_suppress then
    local gear = resolve_gear_base()
    if gear then writeByte(gear + 0x4B8, lock_charge and 1 or 3) end       -- gear type
    if player and not lock_charge then writeByte(player + 0x35AC, 0) end   -- charge level
  end
  local af = get_autocharge_flag()
  if af then writeByte(af, (lock_charge or autocharge_normal_entry.Active) and 1 or 0) end

  local gear_str = lock_charge and "Power Gear" or "Normal"
  status_entry.Description = '"' .. (trait and trait.name .. ' ' or '') .. weapon_names[weapon] .. ' | ' .. gear_str .. '"'

  timer_setInterval(t, new_interval)
  tick_clock = os.clock()
end

-- ---- traits on live shots: only numbers inside the shot objects are changed ------------------------
local shots      = {}      -- address -> { life, trait, ... } of the shots seen on the last tick
local shots_time = nil     -- time of the last tick; nil: leave the shots that are already flying alone

local function turn(a, x, y, angle)
  local c, s = math.cos(angle), math.sin(angle)
  writeFloat(a + 0x1420, x * c - y * s)
  writeFloat(a + 0x1424, x * s + y * c)
end

local function start_shot(a, s, now)
  s.born, s.dx, s.dy = now, readFloat(a + 0x1420), readFloat(a + 0x1424)
  s.x, s.y = readFloat(a + 0x50), readFloat(a + 0x54)
  if s.trait == "giant" then
    for i = 0, 2 do writeFloat(a + 0x70 + 4 * i, readFloat(a + 0x70 + 4 * i) * GIANT_SIZE) end
  elseif s.trait == "swift" then
    if MOVE_SPEED[s.slot] then s.way = SWIFT_SPEED else s.speed = readFloat(a + 0x1430) * SWIFT_SPEED end
  elseif s.trait == "rocket" and not MOVE_SPEED[s.slot] then
    s.full = readFloat(a + 0x1430)
  elseif s.trait == "wild" and not MOVE_TURN[s.slot] then
    turn(a, s.dx, s.dy,
      math.rad(WILD_MIN + (WILD_MAX - WILD_MIN) * math.random()) * (math.random(0, 1) * 2 - 1))
  elseif s.trait == "grow" then
    s.size = {}
    for i = 0, 2 do s.size[i] = readFloat(a + 0x70 + 4 * i) end
  elseif s.trait == "homing" then
    if not MOVE_TURN[s.slot] then s.speed = readFloat(a + 0x1430) * HOMING_SPEED end
    s.steer_until = now + HOMING_TIME
  end
end

-- The picture size does not change what a shot hits, so Giant also makes the hit shape bigger.
-- Shape at +1670: type +1694, 2 = round with radius +1690, 0 = box with two corners +1670 and +1680.
-- Some shots get their shape later or a new one in flight: every value the script did not write is new.
local HIT_ROUND, HIT_BOX = { 0x1690 }, { 0x1670, 0x1674, 0x1678, 0x1680, 0x1684, 0x1688 }
local function grow_hit_area(a, s, times)
  local kind = readInteger(a + 0x1694)
  s.hit, s.hit_base = s.hit or {}, s.hit_base or {}
  for _, o in ipairs(kind == 2 and HIT_ROUND or kind == 0 and HIT_BOX or {}) do
    local v = readFloat(a + o)
    if v and v ~= s.hit[o] then s.hit_base[o] = v end
    local base = s.hit_base[o]
    if base and base ~= 0 and math.abs(base) <= 200 then
      writeFloat(a + o, base * times)
      s.hit[o] = readFloat(a + o)
    end
  end
end

local function living_enemies()
  local out = {}
  for _, e in ipairs(objects(LIST_ENEMIES)) do
    local hp = class_name(e) and readInteger(e + 0x183C, true)
    if hp and hp > 0 then out[#out + 1] = { x = readFloat(e + 0x50), y = readFloat(e + 0x54) } end
  end
  return out
end

local function steer(a, enemies, seconds, speed, range)   -- returns the distance to the nearest one
  local x, y = readFloat(a + 0x50), readFloat(a + 0x54)
  local best, bx, by = range or HOMING_RANGE
  for _, e in ipairs(enemies) do
    local d = math.sqrt((e.x - x) ^ 2 + (e.y - y) ^ 2)
    if d < best then best, bx, by = d, e.x - x, e.y - y end
  end
  if not bx then return best end
  local dx, dy = readFloat(a + 0x1420), readFloat(a + 0x1424)
  local diff   = math.atan(dx * by - dy * bx, dx * bx + dy * by)     -- angle from the direction to the enemy
  local most   = math.rad(speed or HOMING_TURN) * seconds
  turn(a, dx, dy, math.max(-most, math.min(most, diff)))
  return best
end

-- Traits that act on a hit: an enemy lost HP while a shot with such a trait was around. The script's own HP changes
-- never count as a hit. At least 1 HP stays, so the game itself handles every defeat.
local HIT_TRAITS = { heavy = true, drain = true, poison = true, freeze = true, knockback = true }
local hit_trait, hit_until, drain_after = nil, 0, 0
local enemy_hp = {}                  -- enemy -> { name, hp }
local effects  = {}                  -- enemy -> { name, poison, freeze, push }; they go on after the next roll

local function on_hit(e, name, hp, lost, now)          -- returns the new HP
  if hit_trait == "heavy" then return hp > 1 and math.max(1, hp - lost) or hp end
  if hit_trait == "drain" then
    local q    = resolve_player_base()
    local have = q and readInteger(q + 0x183C, true)
    local most = q and readInteger(q + 0x1838, true)
    if have and most and have > 0 and have < most and now >= drain_after then
      writeInteger(q + 0x183C, math.min(most, have + DRAIN_HP))
      drain_after = now + DRAIN_WAIT
    end
    return hp
  end
  if hp < 1 then return hp end
  local fx = effects[e]
  if not fx or fx.name ~= name then fx = { name = name }; effects[e] = fx end
  if hit_trait == "poison" then
    fx.poison = { next = fx.poison and fx.poison.next or now + POISON_WAIT, left = POISON_TIMES }
  elseif not name:match("^uEm[89]%d%d$") then          -- bosses are never moved or held
    local x = readFloat(e + 0x50)
    if hit_trait == "freeze" then
      fx.freeze = { stop = now + FREEZE_TIME, x = x, y = readFloat(e + 0x54) }
    elseif not fx.push then
      local q = resolve_player_base()
      fx.push = { left = PUSH_WAY, way = q and x < readFloat(q + 0x50) and -1 or 1 }
    end
  end
  return hp
end

local function hit_tick(now, seconds)
  local seen, going = {}, {}
  if (trait and HIT_TRAITS[trait.id]) or now < hit_until or next(effects) then
    for _, e in ipairs(objects(LIST_ENEMIES)) do
      local name = class_name(e)
      local hp   = name and readInteger(e + 0x183C, true)
      if hp then
        local old, before = enemy_hp[e], hp
        if old and old.name == name and hp < old.hp and now < hit_until then hp = on_hit(e, name, hp, old.hp - hp, now) end
        local fx = effects[e]
        if fx and fx.name == name and hp > 0 then
          if fx.poison and now >= fx.poison.next then
            hp = math.max(1, hp - 1)
            fx.poison.next, fx.poison.left = fx.poison.next + POISON_WAIT, fx.poison.left - 1
            if fx.poison.left < 1 then fx.poison = nil end
          end
          if fx.push then
            local step = math.min(fx.push.left, PUSH_WAY / PUSH_TIME * seconds)
            writeFloat(e + 0x50, readFloat(e + 0x50) + step * fx.push.way)
            fx.push.left = fx.push.left - step
            if fx.push.left <= 0 then fx.push = nil end
          end
          if fx.freeze then
            if now < fx.freeze.stop then
              writeFloat(e + 0x50, fx.freeze.x); writeFloat(e + 0x54, fx.freeze.y)
            else fx.freeze = nil end
          end
          if fx.poison or fx.push or fx.freeze then going[e] = fx end
        end
        if hp ~= before then writeInteger(e + 0x183C, hp) end
        seen[e] = { name = name, hp = hp }
      end
    end
  end
  enemy_hp, effects = seen, going
end

-- Rapid: no wait between shots and twice as many at once. The limits are in the game's weapon settings, so the old
-- numbers are put back afterwards, but only where the player object still leads to the same settings.
local limits = {}                    -- address -> { old, new }
local function limit_addresses(q, slot)
  if slot == 0 then
    local res   = read_pointer(q + 0x2E70)
    local param = res and read_pointer(res + 0x80)
    local inv   = resolve_inv_base()
    local level = inv and readInteger(inv + 0x388C)    -- difficulty
    if not param or not level or level > 3 then return {} end
    return { param + 0x440 + 4 * level, param + 0x950 }
  end
  local number = readInteger(q + 0x3550 + 4 * slot)    -- weapon number of the slot
  local param  = number and number >= 1 and number <= 8 and read_pointer(q + 0x35F0 + 8 * number)
  return param and { param + 0xC } or {}
end

local function restore_limits()
  if not next(limits) then return end
  local q, valid = resolve_player_base(), {}
  if not q then return end           -- not in a stage: wait for the next one
  for slot = 0, 8 do for _, a in ipairs(limit_addresses(q, slot)) do valid[a] = true end end
  for a, l in pairs(limits) do
    if valid[a] and readInteger(a) == l.new then writeInteger(a, l.old) end
  end
  limits = {}
end

local function rapid_tick()
  local q = resolve_player_base()
  if not (q and trait and trait.id == "rapid") then return restore_limits() end
  local number = weapon == 0 and 0 or readInteger(q + 0x3550 + 4 * weapon)
  if not number or number > 8 then return end
  if readFloat(q + 0x3580 + 4 * number) > 0 then writeFloat(q + 0x3580 + 4 * number, 0.0) end
  for _, a in ipairs(limit_addresses(q, weapon)) do
    local v = readInteger(a)
    if v and v > 0 and v <= 10 and not limits[a] then
      limits[a] = { old = v, new = v * 2 }
      writeInteger(a, v * 2)
    end
  end
end

-- Triple, Gemini, Nova: the shots of one press come in a row, group after group. One tick later all of them are there.
local volley = nil                   -- { time, trait, slot, shots }
local function spread_volley(now)
  if not volley or now - volley.time < 0.008 then return end
  local v, groups = volley, EXTRA_SHOTS[volley.trait] + 1
  volley = nil
  if #v.shots < groups then groups = #v.shots end      -- charged shots stay single
  for i, one in ipairs(v.shots) do
    local a, s = one.a, one.s
    local n    = (i - 1) * groups // #v.shots
    if shots[a] == s and groups > 1 then
      local length = math.sqrt(s.dx ^ 2 + s.dy ^ 2)
      if v.trait == "nova" then turn(a, s.dx, s.dy, math.rad(60 * n))
      elseif v.trait == "triple" and not TRIPLE_GAP[v.slot] then
        turn(a, s.dx, s.dy, math.rad(TRIPLE_ANGLE[v.slot]) * (n == 2 and -1 or n))
      elseif length > 0 then
        local gap, nx, ny = GEMINI_GAP * (2 * n - 1), -s.dy / length, s.dx / length
        if MOVE_TURN[v.slot] then                      -- sparks run along the ground: one behind the other
          gap, nx, ny = -(TRIPLE_GAP[v.slot] or 0) * n, s.dx / length, s.dy / length
        end
        s.x, s.y = readFloat(a + 0x50) + gap * nx, readFloat(a + 0x54) + gap * ny
        writeFloat(a + 0x50, s.x); writeFloat(a + 0x54, s.y)
      end
    end
  end
end

local function rocket_speed(age) return ROCKET_FROM + (ROCKET_TO - ROCKET_FROM) * math.min(1, age / ROCKET_TIME) end

-- Weapons that can not be sped up or turned: take the way the game moved the shot since the last tick and change that.
local function move_shot(s, x, y, now, enemies, seconds)
  local mx, my = x - s.x, y - s.y
  if math.abs(mx) + math.abs(my) > 400 then return x, y end          -- the game put it somewhere else
  local times = s.way or 1
  if s.trait == "rocket" and MOVE_SPEED[s.slot] then times = rocket_speed(now - s.born) end
  if MOVE_TURN[s.slot] then
    local far = math.sqrt(mx * mx + my * my)
    local goal, turn_speed
    if s.steer_until and now < s.steer_until then
      local best = HOMING_RANGE
      for _, e in ipairs(enemies()) do
        local d = math.sqrt((e.x - s.x) ^ 2 + (e.y - s.y) ^ 2)
        if d < best then best, goal, turn_speed = d, e, HOMING_TURN end
      end
    elseif s.trait == "boomerang" and now - s.born > BACK_AFTER then
      local q = resolve_player_base()
      if q then goal, turn_speed = { x = readFloat(q + 0x50), y = readFloat(q + 0x54) + 110 }, BACK_TURN end
    elseif s.trait == "wild" then
      s.angle = s.angle or math.rad(WILD_MIN + (WILD_MAX - WILD_MIN) * math.random()) * (math.random(0, 1) * 2 - 1)
    end
    if goal then
      s.angle = s.angle or 0
      local now_at = math.atan(my, mx) + s.angle
      local diff   = (math.atan(goal.y - s.y, goal.x - s.x) - now_at + math.pi) % (2 * math.pi) - math.pi
      local most   = math.rad(turn_speed) * seconds
      if far > 0 then s.angle = s.angle + math.max(-most, math.min(most, diff)) end
    end
    if s.angle then
      local c, n = math.cos(s.angle), math.sin(s.angle)
      mx, my = mx * c - my * n, mx * n + my * c
    end
  end
  x, y = s.x + mx * times, s.y + my * times
  if s.trait == "wave" and MOVE_SWING[s.slot] then
    local length = math.sqrt(s.dx ^ 2 + s.dy ^ 2)
    local swing  = SWING * math.sin((now - s.born) * WAVE_SPEED * 2 * math.pi)
    if length > 0 then
      x, y = x - s.dy / length * (swing - (s.swing or 0)), y + s.dx / length * (swing - (s.swing or 0))
      s.swing = swing
    end
  end
  return x, y
end

local function trait_tick()
  local now, first = os.clock(), shots_time == nil
  local seconds    = first and 0 or math.min(now - shots_time, 0.1)
  local live, enemies = {}, nil
  local function near_enemies() enemies = enemies or living_enemies(); return enemies end
  for _, a in ipairs(objects(LIST_SHOTS)) do
    local slot = shot_slot[class_name(a) or ""]
    local life = slot and readFloat(a + 0x1404)
    if life then
      local s = shots[a]
      if not s or life > s.life then                    -- new shot (the game uses addresses again)
        s = { trait = not first and trait and slot == weapon and trait.id or nil, slot = slot }
        start_shot(a, s, now)
        if EXTRA_SHOTS[s.trait or ""] then
          if not volley or volley.trait ~= s.trait then volley = { time = now, trait = s.trait, slot = slot, shots = {} } end
          volley.shots[#volley.shots + 1] = { a = a, s = s }
        elseif s.trait == "meteor" then
          local best, tx, ty = HOMING_RANGE, s.x + (s.dx < 0 and -1 or 1) * METEOR_AHEAD, s.y
          for _, e in ipairs(near_enemies()) do
            local d = math.sqrt((e.x - s.x) ^ 2 + (e.y - s.y) ^ 2)
            if d < best then best, tx, ty = d, e.x, e.y end
          end
          s.x, s.y = tx, ty + METEOR_UP
          writeFloat(a + 0x50, s.x); writeFloat(a + 0x54, s.y)
          turn(a, math.sqrt(s.dx ^ 2 + s.dy ^ 2), 0, math.rad(-90))
        end
      end
      s.life  = life
      live[a] = s
      if s.speed and s.speed > 0 then writeFloat(a + 0x1430, s.speed) end   -- 0: the game speeds it up itself
      if s.trait == "giant" then grow_hit_area(a, s, GIANT_SIZE) end
      if HIT_TRAITS[s.trait or ""] then hit_trait, hit_until = s.trait, now + 0.1 end
      if s.trait == "grow" then
        local times = math.min(1 + GROW_SPEED * (now - s.born), GROW_MAX)
        for i = 0, 2 do writeFloat(a + 0x70 + 4 * i, s.size[i] * times) end
        grow_hit_area(a, s, times)
      elseif s.trait == "wave" and not MOVE_SWING[slot] then
        turn(a, s.dx, s.dy, math.rad(WAVE_ANGLE) * math.cos((now - s.born) * WAVE_SPEED * 2 * math.pi))
      elseif s.trait == "boomerang" and not MOVE_TURN[slot] and now - s.born > BACK_AFTER and not s.back then
        local q = resolve_player_base()
        if q then
          local home = { x = readFloat(q + 0x50), y = readFloat(q + 0x54) + 110 }   -- the height of the Buster
          s.back = steer(a, { home }, seconds, BACK_TURN, 1e6) < 150                -- caught: flies on
        end
      end
      if s.steer_until and now < s.steer_until and not MOVE_TURN[slot] then steer(a, near_enemies(), seconds) end
      if s.trait == "orbit" then
        local q = resolve_player_base()
        if q then
          local cx, cy = readFloat(a + 0x50) - readFloat(q + 0x50), readFloat(a + 0x54) - readFloat(q + 0x54) - 110
          local far = math.max(1, math.sqrt(cx * cx + cy * cy))
          s.side = s.side or (s.dx < 0 and -1 or 1)                  -- first up, then over the head
          local pull  = math.max(-1, math.min(1, (ORBIT_RADIUS - far) / 100))
          local ox, oy = -cy / far * s.side + cx / far * pull, cx / far * s.side + cy / far * pull
          local size  = math.sqrt(s.dx ^ 2 + s.dy ^ 2) / math.sqrt(ox * ox + oy * oy)
          turn(a, ox * size, oy * size, 0)
        end
      elseif s.full and s.full > 0 then
        writeFloat(a + 0x1430, s.full * rocket_speed(now - s.born))
      elseif s.trait == "mine" and now - s.born > MINE_AFTER then
        s.held = s.held or { readFloat(a + 0x50), readFloat(a + 0x54) }
        writeFloat(a + 0x50, s.held[1]); writeFloat(a + 0x54, s.held[2])
      end
      local x, y = readFloat(a + 0x50), readFloat(a + 0x54)
      if s.way or s.trait == "rocket" and MOVE_SPEED[slot] or s.trait == "wave" and MOVE_SWING[slot] or
         s.trait and MOVE_TURN[slot] then
        local nx, ny = move_shot(s, x, y, now, near_enemies, seconds)
        if nx ~= x or ny ~= y then writeFloat(a + 0x50, nx); writeFloat(a + 0x54, ny) end
        x, y = nx, ny
      end
      s.x, s.y = x, y
    end
  end
  shots, shots_time = live, now
  spread_volley(now)
  hit_tick(now, seconds)
  rapid_tick()
  if triple_flag then writeInteger(triple_flag, trait and EXTRA_SHOTS[trait.id] or 0) end
end

math.randomseed(os.time())
timer_onTimer(t, randomize)
timer_setInterval(t, new_interval)
timer_setEnabled(t, false)

timer_onTimer(gauge_timer, lock_state)
timer_setInterval(gauge_timer, 50)
timer_setEnabled(gauge_timer, false)

timer_onTimer(trait_timer, function() pcall(trait_tick) end)  -- objects can vanish between two reads
timer_setInterval(trait_timer, 10)
timer_setEnabled(trait_timer, false)

timer_onTimer(stream_timer, write_stream)
timer_setInterval(stream_timer, 200)
timer_setEnabled(stream_timer, false)

local function shop_tick()
  unlock_shop_items()
  restore_consumables()
end
timer_onTimer(shop_timer, shop_tick)
timer_setInterval(shop_timer, 1000)
timer_setEnabled(shop_timer, true)

local SEED_HELP = "Run seed (tick to type one)"
seed_entry.OnActivate = function(memrec, before)
  if before then return true end
  local text = inputQuery("Run seed", "Number for the next start (Ctrl+A off and on):", tostring(seed))
  local n = text and text:match("^%s*(%d+)%s*$")
  if not n or #n > 9 then return end                   -- cancelled or not a number: nothing changes
  typed_seed = tonumber(n)
  seed_entry.Description = '"' .. SEED_HELP .. ' | next: ' .. n .. '"'
end

status_entry.OnActivate = function(memrec, before)
  if before then return true end  -- return true to allow activation to proceed
  -- ShopDiscount: scan for original bytes → patch; if already patched, just record the address
  -- pcall guards against AOBScanModuleUnique failing so activation always continues
  local ok, sd_addr = pcall(scan_shop_discount, SHOP_DISC_ORIG)
  if ok and sd_addr then
    writeBytes(sd_addr, 0x48,0x33,0xD2,0xBA,0xA9,0x1F,0x1D,0x6B,0x90,0x90,0x90,0x90,0x90,0x90)
    shop_discount_addr = sd_addr
  else
    ok, sd_addr = pcall(scan_shop_discount, SHOP_DISC_PATCH)
    if ok and sd_addr then shop_discount_addr = sd_addr end
  end
  resolve_stream_file()
  seed, typed_seed = typed_seed or math.random(1, 32767) * 30000 + math.random(0, 29999), nil
  roll_count = 0
  seed_entry.Description = '"' .. SEED_HELP .. ' | now: ' .. seed .. '"'
  shots, shots_time, volley = {}, nil, nil
  enemy_hp, effects, hit_until, drain_after = {}, {}, 0, 0
  triple_install()
  timer_setEnabled(gauge_timer, true)
  timer_setEnabled(trait_timer, true)
  randomize()              -- sets new_interval and calls timer_setInterval(t, ...)
  timer_setEnabled(t, true)  -- enable AFTER interval is correct
  timer_setEnabled(stream_timer, true)
end

status_entry.OnDeactivate = function(memrec, before)
  if before then return true end  -- return true to allow deactivation to proceed
  -- ShopDiscount: restore original bytes using stored address or by scanning for patched bytes
  local sd_addr = shop_discount_addr
  if not sd_addr then
    local ok, found = pcall(scan_shop_discount, SHOP_DISC_PATCH)
    if ok then sd_addr = found end
  end
  if sd_addr then
    writeBytes(sd_addr, 0x48,0xC1,0xFA,0x17,0x48,0x8B,0xC2,0x48,0xC1,0xE8,0x3F,0x48,0x03,0xD0)
  end
  shop_discount_addr = nil
  timer_setEnabled(t, false)
  timer_setEnabled(gauge_timer, false)
  timer_setEnabled(trait_timer, false)
  timer_setEnabled(stream_timer, false)
  trait           = nil
  pcall(restore_limits)
  triple_remove()
  lock_charge     = false
  autocharge_flag = nil
  inv_base        = nil
  local player = resolve_player_base()
  if player then writeByte(player + 0x35AC, 0) end
  status_entry.Description = '"-- press CTRL-A to start --"'
  if stream_file then
    local sf = io.open(stream_file, "w")
    if sf then sf:write('window.rmState={"active":false};') sf:close() end
  end
end

getAutoAttachList().add("game.exe")
--TRAINERGENERATORSTOP--
