--TRAINERGENERATORSTART--
RequiredCEVersion=6.4
if (getCEVersion==nil) or (getCEVersion()<RequiredCEVersion) then
  messageDialog('Please install Cheat Engine '..RequiredCEVersion, mtError, mbOK)
  closeCE()
end

local VERSION = "v0.7 alpha 6 test 2"      -- change it only for a release, not for a push; tools/build_ct.py also puts it into the table's top line
local minimum_delay = 30   -- sec; the same number twice: always this long
local maximum_delay = 30   -- sec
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
local no_trait_percent = 30          -- on weapons that can have a trait
local legendary_percent = 5          -- two traits at once, of different kinds
local never_together = { ["wild+triple"] = true, ["wild+gemini"] = true, ["wild+nova"] = true,     -- the pattern is lost
                         ["rapid+nova"] = true }                                                   -- too many shots
local traits = {
  { id = "giant", name = "Giant", kind = "size", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true } },
  { id = "wild", name = "Wild", kind = "path", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [5] = true, [6] = true } },
  { id = "swift", name = "Swift", kind = "path", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true } },
  { id = "homing", name = "Homing", kind = "path", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true } },
  { id = "heavy", name = "Heavy", kind = "heavy", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "rapid", name = "Rapid", kind = "rapid", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "wave", name = "Wave", kind = "path", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true } },
  { id = "boomerang", name = "Boomerang", kind = "path", slots = { [0] = true, [1] = true, [2] = true, [4] = true, [5] = true, [6] = true } },
  { id = "grow", name = "Growing", kind = "size", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true } },
  { id = "triple", name = "Triple", kind = "count", slots = { [0] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true } },
  { id = "knockback", name = "Knockback", kind = "knockback", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
  { id = "rocket", name = "Rocket", kind = "path", slots = { [0] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true } },
  { id = "mine", name = "Mine", kind = "path", slots = { [0] = true, [1] = true, [2] = true, [4] = true, [5] = true, [6] = true } },
  { id = "meteor", name = "Meteor", kind = "path", slots = { [0] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true } },
  { id = "gemini", name = "Gemini", kind = "count", slots = { [0] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true } },
  { id = "nova", name = "Nova", kind = "count", slots = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true } },
}
-- Wave on Pile Driver (the table lines 50 to 53 choose its size). The dash itself goes in waves: Mega Man swings
-- up and down. Without it a dash is 860 game units long (Power Gear 1130), always at the same height.
local pile = {
  on = false, power = false,                               -- every roll is Pile Driver Wave; with Power Gear
  heights = { { "small", 120 }, { "medium", 240 }, { "big", 400 }, { "random" } },     -- game units from the lowest to the highest point
  lengths = { { "short", 250 }, { "medium", 375 }, { "long", 750 } },                  -- way of one swing: 3, 2 or 1 in a dash
  height = 2, length = 2,                                  -- the chosen ones
  dash = nil,                                              -- the dash that is going on
  slow = 0.6, longer = 2.5,                                -- Wave: times the speed and the time of the dash; the plain 0.3 s are too short to see a way
  boom = 4,                                                -- Giant: times the size of the shockwave; the pile itself stays as it is
  climb = 70,                                              -- Homing: most game units up or down per frame (the dash: 50 forward)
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
local TRIPLE_ANGLE = { [0] = 12, [2] = 12, [3] = 12, [4] = 50, [5] = 15, [6] = 12 }   -- degrees, per weapon slot
local NOVA_ANGLE, NOVA_GROUND = 60, 36                      -- degrees between shots: all around; upper half on the ground
local EXTRA_SHOTS  = { triple = 2, gemini = 1, nova = 5 }
local PUSH_WAY, PUSH_UP, PUSH_TIME = 1200, 350, 0.45   -- Knockback: game units away and up; seconds
-- Mid bosses only recoil a little and come back, so that they stay on the screen and their own movement goes on. Pushed like the others they
-- are held at the edge in the air, and far outside the game deletes them, and the parts that are left then crash it.
local MID_BOSS_HP  = 30                                -- the most HP it can have on Normal: mid bosses 30 to 110, others up to 24
local MID_BOSS_WAY = 1000                              -- farthest from the middle of the screen (its edges are at 1400)
local RECOIL_WAY, RECOIL_OUT, RECOIL_BACK, RECOIL_REST = 220, 0.08, 0.3, 0.1     -- game units; seconds away, back, until the next one
local ROCKET_FROM, ROCKET_TO = 0.08, 2.5              -- times its speed: almost hangs in the air, then shoots off
local ROCKET_OUT, ROCKET_WAIT, ROCKET_TIME = 0.07, 0.4, 0.12   -- seconds: out of the arm; until it goes; from slow to fast
local MINE_AFTER, MINE_SPEED = 0.3, 0.12             -- seconds; times its speed after that
local MINE_DIVE    = 0.15                            -- Torch: then the fires hang at the height of Mega Man
local MINE_BLOCK   = 6                               -- blocks get faster by themselves: a fixed speed
local METEOR_UP, METEOR_AHEAD = 450, 500
local SWING        = 200                             -- Wave on weapons that are moved: game units to each side
-- Weapons whose own speed or direction can not be written: the script changes how far they moved instead.
local MOVE_SPEED   = { [1] = true, [2] = true }
local MOVE_SWING   = { [1] = true }
local shot_slot = {                  -- class name of a shot -> weapon slot
  uShellPlBuster = 0, uShellPlWe000 = 1, uShellPlWe003 = 5,
  uShellPlWe001 = 2, uShellPlWe001Buster = 2, uShellPlWe001Shot = 2,
  uShellPlWe002 = 7, uShellPlWe002_Bom = 7, uShellPlWe005 = 8,
  uShellPlWe004 = 4, uShellPlWe004_01 = 4, uShellPlWe004_02 = 4,
  uShellPlWe006 = 6, uShellPlWe006_00 = 6, uShellPlWe006_01 = 6,
  uShellPlWe007 = 3, uShellPlWe007Bom = 3, uShellPlWe007Power = 3,
}

local addresslist        = getAddressList()
local autocharge_normal_entry = addresslist.getMemoryRecordByID(42)
local restore_entry           = addresslist.getMemoryRecordByID(47)
local status_entry            = addresslist.getMemoryRecordByID(21)
local seed_entry              = addresslist.getMemoryRecordByID(48)
local random_entry            = addresslist.getMemoryRecordByID(49)
local main_on                 = false

local t              = createTimer(nil)
local gauge_timer    = createTimer(nil)
local shop_timer     = createTimer(nil)
local trait_timer    = createTimer(nil)
local weapon         = 0
local trait          = nil           -- entry of traits or a Legendary (id "a+b"), or nil; "has" lists the ids
local seed           = 0             -- the whole run follows from this number
local typed_seed     = nil           -- used for the next start only
local roll_count     = 0
local new_interval   = 1000
local lock_charge         = false
local autocharge_flag     = nil
local inv_base            = nil
local BOSS_PAUSE = 20                   -- seconds (Block Man's victory scene: 17.4); the pause ends earlier when Mega Man leaves the stage
local boss_suppress_until = 0
local boss_player = nil                 -- the player object when the boss fell
local boss_scene  = false               -- the scene after it has begun: Mega Man could not move
local shop_discount_addr  = nil
local SHOP_DISC_ORIG  = "48 C1 FA 17 48 8B C2 48 C1 E8 3F 48 03 D0"
local SHOP_DISC_PATCH = "48 33 D2 BA A9 1F 1D 6B 90 90 90 90 90 90"
local roll_time        = 0           -- seconds of this roll that have counted
local last_clock       = nil         -- time of the last clock_tick
local time_stopped     = false
local new_life         = false       -- Mega Man died or left the stage: the game gives him the Buster next time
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

local function resolve_player_base()                   -- Mega Man (q); nil when not in a stage
  local m = resolve_manager()
  local q = m and read_pointer(m + 0x1D0)
  return q and class_name(q) == "uPl000" and q or nil  -- story scenes have another object here (uAppModel)
end

-- The game deletes shots and enemies while this script works, and uses the memory for other things at once. A write that
-- comes too late hits another object and can crash the game. So right before every write: still the same object, and alive.
-- State (+10, last 3 bits): 1 new, 2 alive, 3 and 4 dying. It is deleted 30 ms or more after it left state 2.
local object_vtable = {}                -- shot or enemy -> its vtable at the start of the tick
local function alive(a) return (readInteger(a + 0x10) or 0) & 7 == 2 end
local function same_object(a) return object_vtable[a] and alive(a) and readQword(a) == object_vtable[a] end
local function poke(a, offset, v) if same_object(a) then writeFloat(a + offset, v) end end

local LIST_HELPERS, LIST_ENEMIES, LIST_PARTS, LIST_SHOTS, LIST_DIVE, LIST_SCREENS, LIST_EFFECTS, LIST_CAMERAS = 10, 11, 12, 13, 14, 17, 21, 25
local function objects(list)
  local out, seen = {}, {}
  local m = resolve_manager()
  if not m then return out end
  local a    = read_pointer(m + 0x20 + 0x30 * list)
  local last = read_pointer(m + 0x28 + 0x30 * list)
  while a and not seen[a] and #out < 400 do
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

local function has_object(list, names)
  for _, a in ipairs(objects(list)) do
    if names[class_name(a) or ""] then return true end
  end
  return false
end

-- 1: Block Man's stage, 13: shop, 22: stage select and the scene that shows a new weapon
local function scene_id()
  local base = getAddress("game.exe")
  local p = base ~= 0 and read_pointer(base + 0x00B87690)   -- scene state manager
  return p and readInteger(p + 0x50)
end

-- Mega Man can be controlled (+2A10). 0 during READY, gates, boss intros and scenes, and also while he is dead or with Beat.
local function in_control(q) return readByte(q + 0x2A10) == 1 end

-- The time of a roll counts only while the player can control Mega Man. It waits without a stage, while a new weapon is shown, in a menu,
-- at READY, a gate, a boss intro, a scene, and from his death (or Beat's rescue) until he can be controlled again.
local MENUS = { uGUISubScreen = true, uGUIOption = true }
local function nothing_to_play()
  local q = resolve_player_base()
  return not q or not in_control(q) or scene_id() == 22 or has_object(LIST_SCREENS, MENUS)
end

-- Rush. The game goes back to the Buster when Rush is called, and Rush leaves when another weapon is in use. These three
-- jumps do that; without them Rush Coil and Rush Jet work with every weapon.
-- The last three: a second call sends the Rush that is there away and brings the new one at the same time (the game does
-- that by itself only for calls from the weapon wheel in some states). Written only if all of it is the known code.
local RUSH_CODE = {
  { 0x26B873, { 0x0F, 0x85, 0x20, 0x01, 0x00, 0x00 } },   -- Rush was called: weapon 0
  { 0x24AFAE, { 0x75, 0x3B } },                           -- Rush waits:      weapon is not 0 -> leave
  { 0x24AF0C, { 0x75, 0xDD } },                           -- Rush is used:    weapon is not 0 -> leave
  { 0x247E37, { 0x74, 0x31 } },                           -- called by key:   keep the Rush that is there
  { 0x247E53, { 0x74, 0x15 } },                           -- he is not done:  keep him
  { 0x247E5C, { 0xC6, 0x87, 0x02, 0x38, 0x00, 0x00, 0x01 }, { 0xC6, 0x87, 0x08, 0x00, 0x00, 0x00, 0x05 } },   -- old Rush: flies up, instead of vanishing
}
local function no_jumps(code, on)                      -- on: take the jumps out (or write the third entry); off: put them back
  local base = getAddress("game.exe")
  if base == 0 then return end
  for _, c in ipairs(code) do
    local now, game, ours = readBytes(base + c[1], #c[2], true), true, true
    if not now then return end
    for i, v in ipairs(c[2]) do game, ours = game and now[i] == v, ours and now[i] == (c[3] and c[3][i] or 0x90) end
    if not game and not ours then return end
  end
  for _, c in ipairs(code) do
    local bytes = {}
    for i, v in ipairs(c[2]) do bytes[i] = on and (c[3] and c[3][i] or 0x90) or v end
    writeBytes(base + c[1], table.unpack(bytes))
  end
end
local function rush_keeps_weapon(on) no_jumps(RUSH_CODE, on) end
-- Rush waits right beside Mega Man: there the game's own way is the fastest one, Coil and Jet change on the spot (and the same
-- call sends him away). So the first of the last three jumps comes back for that time.
local function rush_tick()
  local RUSH_NEAR = 300                    -- game units; he comes down 64 in front of Mega Man
  local base, q = getAddress("game.exe"), resolve_player_base()
  if base == 0 or not q or readSmallInteger(base + 0x247E53) ~= 0x9090 then return end      -- our code is not in the game
  local near = false
  for _, a in ipairs(objects(LIST_HELPERS)) do
    if class_name(a) == "uPl200" and readByte(a + 8) == 3 then                             -- 3: waits
      near = math.abs(readFloat(a + 0x50) - readFloat(q + 0x50)) < RUSH_NEAR and math.abs(readFloat(a + 0x54) - readFloat(q + 0x54)) < RUSH_NEAR
    end
  end
  local now, want = readSmallInteger(base + 0x247E37), near and 0x3174 or 0x9090
  if now ~= want and (now == 0x3174 or now == 0x9090) then writeSmallInteger(base + 0x247E37, want) end
end
-- Chain Blast with Power Gear: a big bomb that is still there stops the next one. Taken out while Rapid is on.
local BIG_BOMB_CODE = { { 0x26C2A4, { 0x0F, 0x84, 0x4F, 0xFE, 0xFF, 0xFF } } }
-- Pile Driver: after the hit Mega Man flies back until that animation is over. With Rapid nothing waits for it.
pile.rebound = { { 0x264D20, { 0x74, 0x40 } } }
-- Scramble Thunder: a flash flies straight down (or up, when Mega Man aims up) and the sparks start where it lands. It starts right at the
-- floor, so it would be gone before the script sees it. Without these two jumps it always starts over his head, like the one that goes up.
local flash = { code = { { 0x26FF4A, { 0x75, 0x0A } }, { 0x2700C2, { 0x75, 0x08 } } }, on = false,
                traits = { "homing", "wave", "boomerang", "meteor", "triple", "gemini", "nova" },
  gap = 100,                                               -- Gemini: game units to each side
  -- He holds a pose for about half a second. The game takes no press until the picture of the pose allows it. With Rapid this jump is
  -- out, but only during the pose: in a slide, for example, the game has to go on refusing.
  press = { { 0x26C3B9, { 0x74, 0xD7 } } }, press_on = false, pose = 0x265670,
  air = false,                                             -- was he in the air when the pose began? It holds him still there
}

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

local function in_shop() return scene_id() == 13 end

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
  local remaining_ms = math.max(0, new_interval - roll_time * 1000)
  local gear_str     = lock_charge and "Power Gear" or "Normal"
  local js = string.format(
    'window.rmState={"active":true,"gear":"%s","icon":%d,"interval":%d,"remaining":%d,"maximum":%d,"trait":"%s","seed":%d,"paused":%s};',
    gear_str, weapon, new_interval, math.floor(remaining_ms), maximum_delay * 1000,
    trait and trait.id or "normal", seed, tostring(time_stopped)
  )
  local f = io.open(stream_file, "w")
  if f then f:write(js) f:close() end
end

-- What the gear control has to respect right now: player_dead, hands_off (victory scene after a boss, new weapon shown)
local function gear_hold()
  local q = resolve_player_base()
  local player_dead = q and readInteger(q + 0x183C) == 0         -- q+0x183C: player HP
  local hp = boss_hp()
  if hp then
    if hp < 1 then
      if boss_suppress_until == 0 then boss_suppress_until, boss_player, boss_scene = os.clock() + BOSS_PAUSE, q, false end
    else
      boss_suppress_until = 0  -- boss alive, reset
    end
  end
  if boss_suppress_until > 0 then
    if q and not in_control(q) then boss_scene = true
    elseif q ~= boss_player or boss_scene then boss_suppress_until = -1 end   -- the stage is over, or it goes on (boss rush)
  end
  return player_dead, scene_id() == 22 or boss_suppress_until > 0 and os.clock() < boss_suppress_until   -- 22: the game shows a new weapon with and without gear
end

local function lock_state()
  local p    = resolve_inv_base()
  local gear = resolve_gear_base()
  local q    = resolve_player_base()

  local player_dead, boss_suppress = gear_hold()
  local playing = q and in_control(q)   -- on only when Mega Man can move: else the game resets it and it comes on (and sounds) twice
  -- Beat rescue check (q+0x2E98 float ~= 0) is off on purpose

  if p then
    writeByte(p + 0x3B1B, 1)  -- Awakener Chip: always active
    writeByte(p + 0x3B1F, 1)  -- Cooling System ∞: always active
    writeByte(p + 0x3B11, lock_charge and 1 or (autocharge_normal_entry.Active and 1 or 0))  -- AutoCharge chip flag
  end
  if gear and random_entry.Active then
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
        if playing and (gear_type == 0 or gear_type == 3) then writeByte(gear_type_addr, 1) end
      else
        if gear_type == 0 or gear_type == 1 then writeByte(gear_type_addr, 3) end
      end
    end
  end
  if lock_charge and playing and not player_dead and not boss_suppress then
    writeFloat(q + 0x35A8, 100.0)  -- charge gauge
    writeByte(q + 0x35AC, 2)       -- charge level: full charge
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
  { 0x270D42, 0x26EB70, { 0xE8, 0x29, 0xDE, 0xFF, 0xFF } },   -- Buster shot
  { 0x270D27, 0x26E630, { 0xE8, 0x04, 0xD9, 0xFF, 0xFF } },   -- charged Buster with Power Gear: full
  { 0x270D38, 0x26E630, { 0xE8, 0xF3, 0xD8, 0xFF, 0xFF } },   -- charged Buster with Power Gear: first shot
  { 0x26022E, 0x26E630, { 0xE8, 0xFD, 0xE3, 0x00, 0x00 } },   -- charged Buster with Power Gear: second shot
  { 0x270C4F, 0x26F4D0, { 0xE8, 0x7C, 0xE8, 0xFF, 0xFF } },   -- Acid Barrier: the shot
  { 0x270C3B, 0x26F0D0, { 0xE8, 0x90, 0xE4, 0xFF, 0xFF } },   -- Block Dropper (all blocks of one press)
  { 0x270C77, 0x26FE80, { 0xE8, 0x04, 0xF2, 0xFF, 0xFF } },   -- Scramble Thunder: the flash
  { 0x270C8B, 0x270390, { 0xE8, 0x00, 0xF7, 0xFF, 0xFF } },   -- Blazing Torch
  { 0x270C95, 0x270740, { 0xE8, 0xA6, 0xFA, 0xFF, 0xFF } },   -- Chain Blast
  { 0x270C6D, 0x26FA00, { 0xE8, 0x8E, 0xED, 0xFF, 0xFF } },   -- Bounce Ball (all balls of one press)
  -- Bounce Ball looks for walls: not while the bit 0x40000000 of its flags is set (Meteor, see below); then it finds "no wall"
  { 0x29D7DB, 0x29C830, { 0xE8, 0x50, 0xF0, 0xFF, 0xFF }, [[
align 10
rm11_triple_N:
  test dword ptr [rcx+1400],40000000
  je game.exe+TARGET
  mov eax,[game.exe+B9DE30]
  mov [rcx+2A00],eax
  mov eax,[game.exe+B9DE34]
  mov [rcx+2A04],eax
  mov eax,[game.exe+B9DE38]
  mov [rcx+2A08],eax
  ret
]] },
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
  push rdi
  sub rsp,20
  mov rbx,rcx
  mov edi,edx
  mov esi,[rm11_triple_on]
  call game.exe+TARGET
rm11_triple_more_N:
  test esi,esi
  jle rm11_triple_done_N
  mov rcx,rbx
  mov edx,edi
  call game.exe+TARGET
  dec esi
  jmp rm11_triple_more_N
rm11_triple_done_N:
  add rsp,20
  pop rdi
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
    code  = code .. (site[4] and "label(rm11_triple_N)\n" .. site[4] or TRIPLE_SITE):gsub("_N", "_" .. n):gsub("TARGET", string.format("%X", site[2]))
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
  return tr.slots[slot] and (not EXTRA_SHOTS[tr.id] or triple_flag)
end

for _, tr in ipairs(traits) do tr.has = { [tr.id] = true } end
local function legendary(a, b)
  local names = {}
  for _, tr in ipairs(traits) do names[tr.id] = tr.name end
  return { id = a .. "+" .. b, name = "Legendary " .. names[a] .. " + " .. names[b], has = { [a] = true, [b] = true } }
end

local function extra_shots()         -- how many more shots per press
  for id, n in pairs(EXTRA_SHOTS) do if trait and trait.has[id] then return n end end
  return 0
end

local function pick_trait(slot, dice)
  local can = {}
  for _, tr in ipairs(traits) do if trait_possible(tr, slot) then can[#can + 1] = tr end end
  local luck = dice(1, 100)
  if #can == 0 or luck <= no_trait_percent then return nil end
  if luck <= no_trait_percent + legendary_percent then
    local pairs_ = {}
    for i, a in ipairs(can) do
      for j = i + 1, #can do
        local b = can[j]
        if a.kind ~= b.kind and not never_together[a.id .. "+" .. b.id] and not never_together[b.id .. "+" .. a.id] then
          pairs_[#pairs_ + 1] = { a, b }
        end
      end
    end
    if #pairs_ > 0 then
      local two = pairs_[dice(1, #pairs_)]
      return legendary(two[1].id, two[2].id)
    end
  end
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
  if pile.on then
    weapon, lock_charge = 7, pile.power
    for _, tr in ipairs(traits) do if tr.id == "wave" then trait = tr end end
  end

  local player = resolve_player_base()
  if player then writeInteger(player + 0x341C, weapon) end  -- weapon slot

  -- Same rules as lock_state: hands off the gear while dead or while a boss is dying;
  -- lock_state applies the new state when that is over.
  local player_dead, boss_suppress = gear_hold()
  if not player_dead and not boss_suppress then
    local gear = resolve_gear_base()
    if gear and (not lock_charge or player and in_control(player)) then writeByte(gear + 0x4B8, lock_charge and 1 or 3) end  -- gear type
    if player and not lock_charge then writeByte(player + 0x35AC, 0) end   -- charge level
  end
  local af = get_autocharge_flag()
  if af then writeByte(af, (lock_charge or autocharge_normal_entry.Active) and 1 or 0) end

  local gear_str = lock_charge and "Power Gear" or "Normal"
  status_entry.Description = '"' .. (trait and trait.name or "Normal") .. ' ' .. weapon_names[weapon] .. ' | ' .. gear_str .. '"'

  roll_time = 0
end

local function clock_tick()
  local now = os.clock()
  local seconds = now - (last_clock or now)
  last_clock = now
  time_stopped = nothing_to_play()
  local q = resolve_player_base()
  if not q or readInteger(q + 0x183C) == 0 then new_life = true
  elseif new_life and not time_stopped and in_control(q) then
    new_life = false
    writeInteger(q + 0x341C, weapon)                   -- weapon slot
  end
  if not time_stopped then roll_time = roll_time + seconds end
  if roll_time * 1000 >= new_interval then randomize() end
end

-- ---- traits on live shots: only numbers inside the shot objects are changed ------------------------
-- Parts of an attack that stand still or are placed by the game: no traits of these kinds, or not these traits.
local PART_WITHOUT = {
  uShellPlWe002     = { path = true, size = true },                -- Pile Driver: moves with Mega Man, see pile.tick
  uShellPlWe002_Bom = { path = true },                             -- its shockwave
  uShellPlWe006    = { wild = true, swift = true, homing = true, wave = true, boomerang = true, rocket = true, mine = true },
                                                                   -- Torch: the first fireball; the fires of the dive take them
  uShellPlWe007Bom = { path = true, count = true },                -- Chain Blast: explosion
  uShellPlWe004    = { swift = true, rocket = true, mine = true }, -- Scramble Thunder: the flash that sends out the sparks
  uShellPlWe004_01 = { count = true, homing = true, wave = true, boomerang = true, meteor = true },      -- the sparks: lost without the ground
  uShellPlWe004_02 = { count = true, homing = true, wave = true, boomerang = true, meteor = true },
  uShellPlWe001    = { path = true, count = true, size = true },   -- Acid Barrier itself
}
local kind_of = {}
for _, tr in ipairs(traits) do kind_of[tr.id] = tr.kind end
local function part_traits(class, has)
  local without = PART_WITHOUT[class]
  if not without then return has end
  local out = {}
  for id in pairs(has) do if not (without[kind_of[id]] or without[id]) then out[id] = true end end
  return out
end

local shots      = {}      -- address -> { life, trait, ... } of the shots seen on the last tick
local shots_time = nil     -- time of the last tick; nil: leave the shots that are already flying alone

local function turn(a, x, y, angle)
  local c, s = math.cos(angle), math.sin(angle)
  poke(a, 0x1420, x * c - y * s)
  poke(a, 0x1424, x * s + y * c)
end

-- The picture of a Buster shot does not follow its direction, so it is turned with it (rotation: quaternion at +60).
local function turn_picture(a, s)
  local x, y = readFloat(a + 0x1420), readFloat(a + 0x1424)
  local half = math.atan(s.fx * y - s.fy * x, s.fx * x + s.fy * y) / 2       -- from the first direction to this one
  if not s.turned and math.abs(half) < 0.001 then return end
  s.turned = s.turned or { readFloat(a + 0x60), readFloat(a + 0x64), readFloat(a + 0x68), readFloat(a + 0x6C) }
  local q, n, c = s.turned, math.sin(half), math.cos(half)
  poke(a, 0x60, c * q[1] - n * q[2]); poke(a, 0x64, c * q[2] + n * q[1])
  poke(a, 0x68, c * q[3] + n * q[4]); poke(a, 0x6C, c * q[4] - n * q[3])
end

local ground = { y = nil, since = 0 }                  -- how long Mega Man has been at the same height
local function watch_ground(now)
  local q = resolve_player_base()
  local y = q and readFloat(q + 0x54)
  if not y or not ground.y or math.abs(y - ground.y) > 0.5 then ground.since = now end
  ground.y = y
end

function pile.giant(class) return class == "uShellPlWe002_Bom" and pile.boom or GIANT_SIZE end       -- times its size
local function make_giant(a, s, old)                    -- old: what was known at this address before
  local size = readFloat(a + 0x70)
  if not (old and old.giant == size) then               -- the same shot, its life was only set later: big already
    for i = 0, 2 do poke(a, 0x70 + 4 * i, readFloat(a + 0x70 + 4 * i) * pile.giant(s.class)) end
  end
  s.giant = readFloat(a + 0x70)
end


local function picture_size(a)
  return { [0] = readFloat(a + 0x70), readFloat(a + 0x74), readFloat(a + 0x78) }
end

local function start_shot(a, s, now, old)
  s.born, s.dx, s.dy = now, readFloat(a + 0x1420), readFloat(a + 0x1424)
  s.fx, s.fy = s.dx, s.dy
  s.x, s.y = readFloat(a + 0x50), readFloat(a + 0x54)
  if s.has.giant then
    make_giant(a, s, old)
  end
  if s.has.swift then
    if MOVE_SPEED[s.slot] then s.way = SWIFT_SPEED else s.speed = readFloat(a + 0x1430) * SWIFT_SPEED end
  end
  if s.has.rocket and not MOVE_SPEED[s.slot] then
    s.full = readFloat(a + 0x1430)
  end
  if s.has.wild then
    turn(a, s.dx, s.dy,
      math.rad(WILD_MIN + (WILD_MAX - WILD_MIN) * math.random()) * (math.random(0, 1) * 2 - 1))
  end
  if s.has.grow then
    s.size = picture_size(a)
  end
  if s.has.homing then
    s.speed = readFloat(a + 0x1430) * HOMING_SPEED
    s.steer_until = now + HOMING_TIME
  end
end

-- The picture size does not change what a shot hits, so Giant also makes the hit shape bigger.
-- Shape at +1670: type +1694, 2 = round with radius +1690, 0 = box with two corners +1670 and +1680.
-- Some shots get their shape later or a new one in flight: every value the script did not write is new.
local HIT_MOST = 500                                    -- the largest one in the game is 400; more is not a hit shape
local HIT_ROUND, HIT_BOX = { 0x1690 }, { 0x1670, 0x1674, 0x1678, 0x1680, 0x1684, 0x1688 }
local function grow_hit_area(a, s, times)
  local kind = readInteger(a + 0x1694)
  s.hit, s.hit_base = s.hit or {}, s.hit_base or {}
  for _, o in ipairs(kind == 2 and HIT_ROUND or kind == 0 and HIT_BOX or {}) do
    local v = readFloat(a + o)
    if v and v ~= s.hit[o] then s.hit_base[o] = v end
    local base = s.hit_base[o]
    if base and base ~= 0 and math.abs(base) <= HIT_MOST then
      poke(a, o, base * times)
      s.hit[o] = readFloat(a + o)
    end
  end
end

local function grow_shot(a, s, now)
  local times = math.min(1 + GROW_SPEED * (now - s.born), GROW_MAX)
  for i = 0, 2 do poke(a, 0x70 + 4 * i, s.size[i] * times) end
  grow_hit_area(a, s, times)
end

-- The middle of the screen is the position of this object
local function screen_camera()
  local camera
  for _, a in ipairs(objects(LIST_CAMERAS)) do if class_name(a) == "uFreeCamera" then camera = a end end
  return camera
end

-- Blast Man's mid boss: the trains are not in the enemy list, and what is there stands invisible in the middle of the room
local TRAIN, TRAIN_ROOM = "uEm051Ride", "uEm051"
local function enemies_and_trains()
  local out = objects(LIST_ENEMIES)
  for _, a in ipairs(objects(LIST_PARTS)) do if class_name(a) == TRAIN then out[#out + 1] = a end end
  return out
end

-- What Homing and Meteor aim at: living enemies on the screen
local function visible_enemies()
  -- An enemy's position is at its feet. Two bosses are so big that a shot there never reaches the place that can be hit.
  local function aim_height(e, name)
    if name == "uEm900" then return 390 end                                            -- Yellow Devil: the eye
    if name == "uEm800" and (readFloat(e + 0x2E40) or 0) > 1.2 then return 600 end      -- Block Man as a giant (1.4): the core
    return 0
  end
  local SCREEN_X, SCREEN_Y = 1500, 890       -- half of the screen and 100 more, game units
  local out, camera = {}, screen_camera()
  local cx, cy = camera and readFloat(camera + 0x50), camera and readFloat(camera + 0x54)
  for _, e in ipairs(enemies_and_trains()) do
    local name = class_name(e)
    local hp   = name and name ~= TRAIN_ROOM and readInteger(e + 0x183C, true)
    if hp and hp > 0 then
      local x, y = readFloat(e + 0x50), readFloat(e + 0x54)
      if not cx or math.abs(x - cx) <= SCREEN_X and math.abs(y - cy) <= SCREEN_Y then out[#out + 1] = { x = x, y = y + aim_height(e, name) } end
    end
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

-- The first way of a Thunder flash. Down (or up) like in the game for Triple and Gemini and for Homing without an enemy, else forward.
function flash.aim(a, s, enemies)
  local q = resolve_player_base()
  if not q or not flash.on then return end
  local up, ahead = readInteger(q + 0x35D0) == 1 and 1 or -1, readInteger(q + 0x1844) == 1 and 1 or -1
  s.dx, s.dy = 0, up
  if s.has.wave or s.has.boomerang or s.has.nova then s.dx, s.dy = ahead, 0 end
  poke(a, 0x1420, s.dx); poke(a, 0x1424, s.dy)
  if s.has.homing then steer(a, enemies, 1) end            -- at once, it may be very near to a wall
  s.swing_way = s.dx < 0 and -1 or 1
end

-- Traits that act on a hit: an enemy lost HP while a shot with such a trait was around. The script's own HP changes
-- never count as a hit. At least 1 HP stays, so the game itself handles every defeat.
local hit_has, hit_until = {}, 0       -- the traits of the last such shot
local enemy_hp = {}                  -- enemy -> { name, hp }
local effects  = {}                  -- enemy -> { name, start, done, way }: Knockback, goes on after the next roll

local function is_mid_boss(e)
  local inv  = resolve_inv_base()
  local easy = inv and readInteger(inv + 0x388C) == 0          -- difficulty: on the easiest one every enemy has half the HP
  return (readInteger(e + 0x1838, true) or 0) * (easy and 2 or 1) >= MID_BOSS_HP
end

local function on_hit(e, name, hp, lost, now)          -- returns the new HP
  if hit_has.heavy and hp > 1 then hp = math.max(1, hp - lost) end
  if hit_has.knockback and hp > 0 and name ~= TRAIN and not name:match("^uEm[89]%d%d$") and not (effects[e] and effects[e].name == name and not effects[e].top) then     -- bosses are never moved, trains stay on their rails
    local q = resolve_player_base()
    local before = effects[e] and effects[e].name == name and effects[e].home       -- hit again on the way down
    if is_mid_boss(e) and (enemy_hp[e].stands or 0) >= 3 then return hp end
    effects[e] = { name = name, start = now, done = 0, off = is_mid_boss(e) and 0 or nil, own = readFloat(e + 0x50) - enemy_hp[e].x, home = before or readFloat(e + 0x54), way = q and readFloat(e + 0x50) < readFloat(q + 0x50) and -1 or 1 }
  end
  return hp
end

-- Some enemies have no gravity of their own and would stay up there: bring them back to their old height. Left alone
-- when the game makes them fall, and a floor stops them. Returns true while it goes on.
local function come_down(e, fx, now)
  local FALL_WAIT, FALL_SPEED, FALL_FASTER = 0.1, 1500, 3500          -- seconds; game units per second; and per second more
  local y, seconds = readFloat(e + 0x54), math.min(now - (fx.last or now), 0.1)
  local own = y - (fx.y or y)                             -- how the game moved it since the last tick
  fx.last, fx.y = now, y
  if y <= fx.home then return false end
  if now - fx.top < FALL_WAIT then
    fx.own = (fx.own or 0) + own
    return true
  end
  if not fx.speed and (fx.own or 0) < -20 then return false end      -- falls by itself
  if fx.speed and own > 5 then return false end                      -- something holds it
  fx.speed = math.min((fx.speed or 0) + FALL_FASTER * seconds, FALL_SPEED)
  poke(e, 0x54, math.max(fx.home, y - fx.speed * seconds))
  fx.y = readFloat(e + 0x54)
  return fx.y > fx.home
end

-- The recoil is added to the boss's own movement and taken away again. Returns nil when it is over, and "stands" when the
-- boss put itself back on its place: then nothing is taken away, and after three times it is not pushed again.
local function recoil(e, fx, now)
  local x, t = readFloat(e + 0x50), now - fx.start
  if fx.x then
    local back = (fx.x + fx.own - x) * fx.way             -- against the push, more than its own movement explains
    if math.abs(fx.off) > 60 and back > 0.6 * math.abs(fx.off) then return "stands" end
    fx.own = x - fx.x
  end
  local camera = screen_camera()
  local own  = x - fx.off
  local most = camera and math.max(0, MID_BOSS_WAY - (own - readFloat(camera + 0x50)) * fx.way) or 0
  local part = t < RECOIL_OUT and 1 - (1 - t / RECOIL_OUT) ^ 2 or math.max(0, 1 - (t - RECOIL_OUT) / RECOIL_BACK)
  poke(e, 0x50, own + math.min(RECOIL_WAY * part, most) * fx.way)
  fx.x   = readFloat(e + 0x50)
  fx.off = fx.x - own
  return t < RECOIL_OUT + RECOIL_BACK + RECOIL_REST and fx or nil
end

local function hit_tick(now)
  local seen, going = {}, {}
  if (trait and (trait.has.heavy or trait.has.knockback)) or now < hit_until or next(effects) then
    for _, e in ipairs(enemies_and_trains()) do
      object_vtable[e] = readQword(e)
      local name = class_name(e)
      local hp   = name and readInteger(e + 0x183C, true)
      if hp then
        local old, before = enemy_hp[e], hp
        if old and old.name == name and hp < old.hp and now < hit_until then hp = on_hit(e, name, hp, old.hp - hp, now) end
        local fx, stands = effects[e], old and old.name == name and old.stands or nil
        if fx and fx.name == name and hp > 0 and fx.off then
          local more = recoil(e, fx, now)
          if more == "stands" then stands = (stands or 0) + 1 else going[e] = more end
        elseif fx and fx.name == name and hp > 0 and fx.top then
          if come_down(e, fx, now) then going[e] = fx end
        elseif fx and fx.name == name and hp > 0 then
          local done = 1 - math.max(0, 1 - (now - fx.start) / PUSH_TIME) ^ 2       -- fast at first
          poke(e, 0x50, readFloat(e + 0x50) + (done - fx.done) * PUSH_WAY * fx.way)
          poke(e, 0x54, readFloat(e + 0x54) + (done - fx.done) * PUSH_UP)
          fx.done = done
          if done >= 1 then fx.top = now end
          going[e] = fx
        end
        if hp ~= before and same_object(e) then writeInteger(e + 0x183C, hp) end
        seen[e] = { name = name, hp = hp, stands = stands, x = readFloat(e + 0x50) }
      end
    end
  end
  enemy_hp, effects = seen, going
end

local BOUNCE_LIMIT = 12              -- the highest limit in the game's settings
-- Rapid: no wait between shots, and the shots that are still there never stop the next one. The limits are in the game's weapon settings, so the old
-- numbers are put back afterwards, but only where the player object still leads to the same settings.
local RAPID_LIMIT = 40               -- objects of one weapon at once; only keeps the screen from getting too full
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
  if not param then return {} end
  if number == 2 then return { param + 0x660, param + 0x664 } end      -- Acid: shots out of the barrier
  if number == 4 then return { param + 0xC, param + 0x10 } end         -- Bounce Ball: +10 while a gear is on
  return { param + 0xC }                                               -- Block Dropper has 0, for the game that is 1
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

local big_bombs = false
function flash.tick()
  local on = false
  for _, id in ipairs(flash.traits) do on = on or trait and weapon == 4 and trait.has[id] or false end
  if on ~= flash.on then flash.on = on; no_jumps(flash.code, on) end
  local q, base = resolve_player_base(), getAddress("game.exe")
  local pose = q and weapon == 4 and base ~= 0 and readQword(q + 0x13E8) == base + flash.pose
  if not pose then flash.air = os.clock() - ground.since <= 0.06 end
  on = pose and trait and trait.has.rapid or false
  if on ~= flash.press_on then flash.press_on = on; no_jumps(flash.press, on) end
end
local function rapid_tick()
  local q = resolve_player_base()
  local on = trait and trait.has.rapid and true or false
  if on ~= big_bombs then big_bombs = on; no_jumps(BIG_BOMB_CODE, on); no_jumps(pile.rebound, on) end
  flash.tick()
  if not (q and on) then return restore_limits() end
  local number = weapon == 0 and 0 or readInteger(q + 0x3550 + 4 * weapon)
  if not number or number > 8 then return end
  if readFloat(q + 0x3580 + 4 * number) > 0 then writeFloat(q + 0x3580 + 4 * number, 0.0) end
  for _, a in ipairs(limit_addresses(q, weapon)) do
    local v = readInteger(a)
    if v and v >= 0 and v <= BOUNCE_LIMIT and not limits[a] then
      limits[a] = { old = v, new = RAPID_LIMIT }
      writeInteger(a, RAPID_LIMIT)
    end
  end
end

-- Triple, Gemini, Nova: the shots of one press come in a row, group after group. One tick later all of them are there.
local volley = nil                   -- { time, trait, slot, shots }
local function spread_volley(now)
  if not volley or now - volley.time < 0.008 then return end
  local v, groups = volley, EXTRA_SHOTS[volley.trait] + 1
  volley = nil
  if #v.shots < groups then groups = #v.shots end      -- fewer than expected
  for i, one in ipairs(v.shots) do
    local a, s = one.a, one.s
    local n    = (i - 1) * groups // #v.shots
    if shots[a] == s and groups > 1 then
      local length = math.sqrt(s.dx ^ 2 + s.dy ^ 2)
      if v.trait == "nova" then
        s.angle = math.rad(NOVA_ANGLE * n)
        if not (now - ground.since <= 0.06 or v.slot == 4 and flash.air or v.slot == 1) and not s.has.meteor then s.angle = math.rad(NOVA_GROUND * n) * (s.dx < 0 and -1 or 1) end
        turn(a, s.dx, s.dy, s.angle)
      elseif v.trait == "triple" then
        s.angle = math.rad(TRIPLE_ANGLE[v.slot]) * (n == 2 and -1 or n)
        turn(a, s.dx, s.dy, s.angle)
      elseif v.trait == "gemini" and v.slot == 4 and s.dx == 0 then       -- a wall may be right beside him: they fly apart, then down
        s.aside = s.x
        poke(a, 0x1420, (2 * n - 1) * 0.7071); poke(a, 0x1424, s.dy * 0.7071)
      elseif v.trait == "gemini" and length > 0 then
        local gap, nx, ny = 45 * (2 * n - 1), -s.dy / length, s.dx / length
        s.x, s.y = readFloat(a + 0x50) + gap * nx, readFloat(a + 0x54) + gap * ny
        poke(a, 0x50, s.x); poke(a, 0x54, s.y)
      end
      if v.trait ~= "gemini" then s.dx, s.dy = readFloat(a + 0x1420), readFloat(a + 0x1424) end    -- Wave swings around it
    end
  end
end

local function rocket_speed(age)
  if age < ROCKET_OUT then return 1 end
  return ROCKET_FROM + (ROCKET_TO - ROCKET_FROM) * math.max(0, math.min(1, (age - ROCKET_WAIT) / ROCKET_TIME))
end

-- Weapons whose speed or direction can not be written: take the way the game moved the shot since the last tick and change that.
local function move_shot(s, x, y, now)
  local mx, my = x - s.x, y - s.y
  if math.abs(mx) + math.abs(my) > 400 then return x, y end          -- the game put it somewhere else
  local times = s.way or 1
  if s.has.rocket and MOVE_SPEED[s.slot] then times = rocket_speed(now - s.born) end
  x, y = s.x + mx * times, s.y + my * times
  if s.has.wave and MOVE_SWING[s.slot] then
    local length = math.sqrt(s.dx ^ 2 + s.dy ^ 2)
    local swing  = SWING * math.sin((now - s.born) * WAVE_SPEED * 2 * math.pi)
    if length > 0 then
      x, y = x - s.dy / length * (swing - (s.swing or 0)), y + s.dx / length * (swing - (s.swing or 0))
      s.swing = swing
    end
  end
  return x, y
end

-- Blazing Torch: after the small fireball the game makes the fires of the dive, in a list of their own. They do the
-- hitting. Each one takes the traits of its fireball. Their way is a plain direction (+1420, game units per frame), the
-- speed at +1430 is 0 and not used.
local torch = nil                    -- the last fireball
local function fireball_of(a)        -- the nearest one: a fire starts about 45 units from it
  local x, y, best, found = readFloat(a + 0x50), readFloat(a + 0x54), 300, torch
  for _, s in pairs(shots) do
    if s.slot == 6 and s.all and s.x then
      local d = math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
      if d < best then best, found = d, s end
    end
  end
  return found
end

local function fly_fire(a, s, now, seconds, near_enemies)
  local has, age = s.has, now - s.born_fire
  if has.homing and age < HOMING_TIME then steer(a, near_enemies(), seconds)
  elseif has.wave then turn(a, s.dx, s.dy, math.rad(WAVE_ANGLE) * math.cos(age * WAVE_SPEED * 2 * math.pi))
  elseif has.boomerang and age > BACK_AFTER and not s.back then
    local q = resolve_player_base()
    if q then s.back = steer(a, { { x = readFloat(q + 0x50), y = readFloat(q + 0x54) + 110 } }, seconds, BACK_TURN, 1e6) < 150 end
  end
  local times = has.homing and HOMING_SPEED or has.swift and SWIFT_SPEED or has.rocket and rocket_speed(age)
             or has.mine and (age > MINE_DIVE and MINE_SPEED or 1)
  if times then
    local x, y = readFloat(a + 0x1420), readFloat(a + 0x1424)
    local length = math.sqrt(x * x + y * y)
    if length > 0 then
      poke(a, 0x1420, x / length * s.length * times)
      poke(a, 0x1424, y / length * s.length * times)
    end
  end
end

local function dive_tick(now, seconds, live, near_enemies)
  for _, a in ipairs(objects(LIST_DIVE)) do
    object_vtable[a] = readQword(a)
    local life = class_name(a) == "uShellPlWe006_Sub" and readFloat(a + 0x1404)
    if life and not alive(a) then live[a] = shots[a]
    elseif life then
      local s = shots[a]
      if not s or life > s.life or s.class ~= "uShellPlWe006_Sub" then
        local ball = fireball_of(a) or {}
        s = { has = ball.all or {}, slot = 6, class = "uShellPlWe006_Sub", born = ball.born or now, born_fire = now, size = picture_size(a), ball = ball }
        if s.has.giant then make_giant(a, s, shots[a]) end
      end
      s.life, live[a] = life, s
      if not s.dx and (readFloat(a + 0x1420) ~= 0 or readFloat(a + 0x1424) ~= 0) then        -- the game has set its way
        local ball, angle = s.ball, s.ball.angle or 0
        if s.has.wild then
          ball.wild = ball.wild or math.rad(WILD_MIN + (WILD_MAX - WILD_MIN) * math.random()) * (math.random(0, 1) * 2 - 1)
          angle = angle + ball.wild
        end
        if s.has.meteor then                               -- straight down onto the enemy
          local x, y = readFloat(a + 0x1420), readFloat(a + 0x1424)
          -- With Power Gear the game sends three streams (78, 49 and 13 degrees down): columns before, on and behind the enemy.
          local COLUMN, slope = 250, math.abs(y) / math.max(math.abs(x), 0.001)         -- game units between two columns
          local side = slope > 2 and -1 or slope < 0.6 and 1 or 0
          if side ~= 0 then poke(a, 0x50, readFloat(a + 0x50) + side * COLUMN * (x < 0 and -1 or 1)) end
          poke(a, 0x1420, 0); poke(a, 0x1424, -math.sqrt(x * x + y * y))
        end
        local x = readFloat(a + 0x1420)
        if s.ball.angle and x * s.ball.fx < 0 then x = -x end        -- turned around, because the fan sent its fireball backwards
        if angle ~= 0 then turn(a, x, readFloat(a + 0x1424), angle) end
        s.dx, s.dy = readFloat(a + 0x1420), readFloat(a + 0x1424)
        s.length = math.sqrt(s.dx ^ 2 + s.dy ^ 2)
      end
      if s.dx then fly_fire(a, s, now, seconds, near_enemies) end
      if s.has.giant then grow_hit_area(a, s, GIANT_SIZE) end
      if s.has.grow then grow_shot(a, s, now) end
      if s.has.heavy or s.has.knockback then hit_has, hit_until = s.has, now + 0.1 end
    end
  end
end

-- The picture of an explosion (Chain Blast, Pile Driver) is an effect of its own with a copy of the size: keep it the same.
local function explosion_tick(live)
  local big = {}
  for a, s in pairs(live) do
    if (s.has.giant or s.has.grow) and (class_name(a) == "uShellPlWe007Bom" or class_name(a) == "uShellPlWe002_Bom") then big[a] = true end
  end
  if not next(big) then return end
  for _, e in ipairs(objects(LIST_EFFECTS)) do
    local a = readQword(e + 0x2B8)
    if a and big[a] then
      object_vtable[e] = readQword(e)
      if class_name(e) == "uAppStOverrideEffect" then
        for i = 0, 2 do poke(e, 0x70 + 4 * i, readFloat(a + 0x70 + 4 * i)) end
      end
    end
  end
end

-- The wave follows the way Mega Man has dashed, not the time: it stands still when the dash does (at a wall, in an enemy). From the ground
-- it only goes up. His height is never written, that put him into ceilings. Written are his speed up (+1864, game units per frame) and the
-- limit for falling (+1874, -40): the game moves him itself and stops him at ceilings and floors. It copies the limit from its settings in every
-- frame, in two places (the first one is for water); they are off during such a dash.
pile.code = { { 0x2585C8, { 0xF3, 0x0F, 0x11, 0x8B, 0x74, 0x18, 0x00, 0x00 } }, { 0x258667, { 0x89, 0x83, 0x74, 0x18, 0x00, 0x00 } } }
function pile.stop()                                       -- else he would fly on
  local d = pile.dash
  pile.dash = nil
  if d and d.fall then no_jumps(pile.code, false) end
  if not d or resolve_player_base() ~= d.q then return end
  object_vtable[d.q] = readQword(d.q)
  if d.speed then poke(d.q, 0x1864, 0) end
  if d.fall then poke(d.q, 0x1874, d.fall) end
  if d.lean then poke(d.q, 0x1850, 0) end                  -- upright again
end

-- Swift, Rocket and Wave: the speed of the dash (+18, with Power Gear +1C, game units per frame) and its time (+10, +14) are in the game's weapon
-- settings. They are changed only while he dashes.
function pile.settings(q, speed, time)
  local param, set = q and read_pointer(q + 0x35F0 + 8 * 3), pile.set
  if set and param ~= set.param then pile.set = nil; set = nil end           -- another stage: the old ones are gone
  if not set then
    if not param or speed == 1 and time == 1 then return end
    set = { param = param, old = {} }
    for _, o in ipairs({ 0x10, 0x14, 0x18, 0x1C }) do
      local v = readFloat(param + o)
      if not v or not (v > 1 and v < 300) then return end                    -- not the settings we know
      set.old[o] = v
    end
    pile.set = set
  end
  for o, v in pairs(set.old) do writeFloat(param + o, v * (o < 0x18 and time or speed)) end
  if speed == 1 and time == 1 then pile.set = nil end
end
function pile.fast(live)
  local q, has = resolve_player_base(), nil
  for a, s in pairs(live) do if s.class == "uShellPlWe002" and alive(a) then has = s.all end end
  if has and has.wave then return pile.settings(q, pile.slow, pile.longer) end
  if not has or not (has.swift or has.rocket) then return pile.settings(q, 1, 1) end
  if has.swift then return pile.settings(q, SWIFT_SPEED, 1) end
  local LONGER, SLOW_PART, SLOW, FAST = 1.5, 0.45, 0.15, 2                   -- Rocket: times its time; part of it that is slow; times its speed
  local full  = pile.set and pile.set.old[readInteger(q + 0x2E9C) == 1 and 0x14 or 0x10] or 1
  local going = readByte(q + 8) == 3 and readFloat(q + 0x2E98) > full * LONGER * SLOW_PART
  pile.settings(q, going and FAST or SLOW, LONGER)
end

function pile.target(x, y, way, enemies)                   -- Homing: the height of the nearest enemy in front of him
  local best, height = HOMING_RANGE, nil
  for _, e in ipairs(enemies) do
    local d = math.sqrt((e.x - x) ^ 2 + (e.y - y) ^ 2)
    if d < best and (e.x - x) * way > 0 then best, height = d, e.y - 110 end      -- the pile is 110 over his feet
  end
  return height
end

function pile.tick(live, now, near_enemies)
  local MOST = 200                                         -- tried in the game: he never went through a floor
  local q, shell = resolve_player_base(), nil
  for a, s in pairs(live) do if s.class == "uShellPlWe002" and (s.all.wave or s.all.homing) and alive(a) then shell = a end end
  local d = pile.dash
  if d and (d.shell ~= shell or d.q ~= q) then pile.stop(); d = nil end
  if not (q and shell and in_control(q)) then return pile.stop() end
  local x, y = readFloat(q + 0x50), readFloat(q + 0x54)
  if not d then
    local height = pile.heights[pile.height][2]
    if not height then height = pile.heights[1][2] + math.random() * (pile.heights[3][2] - pile.heights[1][2]) end
    pile.dash = { shell = shell, q = q, x = x, y = y, all = 0, way = 0, moved_at = now, height = height, homing = live[shell].all.homing,
                  ground = now - ground.since > 0.06 }     -- his height did not change just before
    return
  end
  if d.over then return end
  local function finish() pile.stop(); pile.dash = { shell = shell, q = q, over = true } end       -- no wave for the rest of this dash
  local moved = math.abs(x - d.x)
  local up = y - (d.now_y or y)
  d.x, d.now_y = x, y
  if moved == 0 or moved > 400 then                        -- no new frame yet, or he stands
    if d.speed and now - d.moved_at > 0.03 then finish() end
    return
  end
  d.all, d.moved_at = d.all + moved, now
  local step = math.abs(readFloat(q + 0x19B0))             -- game units per frame: 50, with Power Gear 60; slower at the start, no wave then
  local slow = live[shell].all.wave and pile.set           -- the slow dash of Wave
  local speed, far = slow and pile.slow or 1, slow and pile.slow * pile.longer or 1          -- times the plain speed and way
  if step < 45 * speed or step > 100 then return end
  if d.all > (step > 55 * speed and 1125 or 855) * far then              -- the whole dash: 860, with Power Gear 1130
    return finish()
  end
  object_vtable[q] = readQword(q)
  local goal = d.homing and pile.target(x, y, readInteger(q + 0x1844) == 1 and 1 or -1, near_enemies())
  if d.homing and not goal then                            -- nobody there (any more): straight on
    if d.fall then d.speed = 0; poke(q, 0x1864, 0) end
    if d.lean then d.lean = nil; poke(q, 0x1850, 0) end
    return
  end
  if not d.fall then
    d.fall = readFloat(q + 0x1874)
    no_jumps(pile.code, true)
    poke(q, 0x1874, -MOST)
  else d.way = d.way + moved end
  local frames = math.max(1, math.min(3, math.floor(moved / step + 0.5)))        -- since the last tick; the next one comes about as late
  local turn_  = (d.way + frames * step) / (pile.lengths[pile.length][2] * far) * 2 * math.pi
  local wave   = d.ground and d.height * (1 - math.cos(turn_)) / 2 or d.height / 2 * math.sin(turn_)
  if goal then wave, MOST = goal - d.y, pile.climb end
  d.speed = math.max(-MOST, math.min(MOST, (d.y + wave - y) / frames))
  poke(q, 0x1864, d.speed)
  -- He leans into the way he really goes (+1850: degrees, nose down; the game makes his rotation from it in every frame, for both sides).
  local lean = math.max(-45, math.min(45, -math.deg(math.atan(up, moved))))
  d.lean = (d.lean or 0) + (lean - (d.lean or 0)) * 0.6
  poke(q, 0x1850, d.lean)
end

local function trait_tick()
  local now, first = os.clock(), shots_time == nil
  local seconds    = first and 0 or math.min(now - shots_time, 0.1)
  local live, enemies = {}, nil
  object_vtable = {}
  local function near_enemies() enemies = enemies or visible_enemies(); return enemies end
  for _, a in ipairs(objects(LIST_SHOTS)) do
    object_vtable[a] = readQword(a)
    local class = class_name(a)
    local slot  = shot_slot[class or ""]
    local life = slot and readFloat(a + 0x1404)
    if life and not alive(a) then live[a] = shots[a]       -- not ready yet, or dying: only remember it
    elseif life then
      local s = shots[a]
      if not s or life > s.life or s.class ~= class then     -- new shot (the game uses addresses again)
        local all = not first and trait and slot == weapon and trait.has or {}
        s = { has = part_traits(class, all), all = all, slot = slot, class = class }
        start_shot(a, s, now, shots[a])
        if class == "uShellPlWe004" then flash.aim(a, s, s.has.homing and near_enemies() or {}) end
        if slot == 6 then torch = s end
        if s.has.triple or s.has.gemini or s.has.nova then
          local id = s.has.triple and "triple" or s.has.gemini and "gemini" or "nova"
          if not volley or volley.trait ~= id then volley = { time = now, trait = id, slot = slot, shots = {} } end
          volley.shots[#volley.shots + 1] = { a = a, s = s }
        end
        if s.has.meteor then
          local best, tx, ty = HOMING_RANGE, s.x + (s.dx < 0 and -1 or 1) * METEOR_AHEAD, s.y
          for _, e in ipairs(near_enemies()) do
            local d = math.sqrt((e.x - s.x) ^ 2 + (e.y - s.y) ^ 2)
            if d < best then best, tx, ty = d, e.x, e.y end
          end
          -- From the top of the screen, like Block Dropper. Ceilings and platforms do not count until it is just above the enemy.
          local TOP, LAST = 700, 200           -- game units: middle to top of the screen; above the enemy
          local camera = screen_camera()
          local top = camera and readFloat(camera + 0x54)
          s.x, s.y = tx, top and math.max(top + TOP, ty + LAST) or ty + METEOR_UP
          if slot == 4 or slot == 6 then s.y = ty + METEOR_UP end      -- a flash lands on the first thing it meets, a fire does not fly far
          if class == "uShellPlWe003" then s.x = s.x + s.dy / math.sqrt(s.dx ^ 2 + s.dy ^ 2) * 300 end   -- its three balls side by side
          s.walls_at = ty + LAST - 10
          s.walls = readInteger(a + 0x1400) or 0   -- flags; 4: the shot reacts to walls (most vanish, Chain Blast sticks)
          if same_object(a) then writeInteger(a + 0x1400, s.walls & ~4 | (class == "uShellPlWe003" and 0x40000000 or 0)) end
          poke(a, 0x50, s.x); poke(a, 0x54, s.y)
          s.dx, s.dy = 0, -math.sqrt(s.dx ^ 2 + s.dy ^ 2)
          turn(a, s.dx, s.dy, 0)
        end
      end
      s.life  = life
      live[a] = s
      if s.walls then
        local y = readFloat(a + 0x54) or s.y
        if y <= s.walls_at or y > s.y + 1 then     -- Meteor is just above the enemy, or bounced off a tall one: walls count again
          if same_object(a) then writeInteger(a + 0x1400, (readInteger(a + 0x1400) or s.walls) & ~0x40000000 | s.walls & 4) end
          s.walls = nil
        end
        s.y = y
      end
      if slot == 1 and s.has.nova and life > 1 then          -- blocks that fly up would live long after they left the screen: no new press
        local q = resolve_player_base()
        if q and readFloat(a + 0x54) - readFloat(q + 0x54) > 1500 then poke(a, 0x1404, 1) end
      end
      if s.speed and s.speed > 0 then poke(a, 0x1430, s.speed) end   -- 0: the game speeds it up itself
      if s.has.giant then grow_hit_area(a, s, pile.giant(s.class)) end
      if s.has.heavy or s.has.knockback then hit_has, hit_until = s.has, now + 0.1 end
      if s.has.grow then
        grow_shot(a, s, now)
      end
      if s.has.wave and not MOVE_SWING[slot] then
        turn(a, s.dx, s.dy, math.rad(WAVE_ANGLE) * math.cos((now - s.born) * WAVE_SPEED * 2 * math.pi) * (s.swing_way or 1))
      elseif s.has.boomerang and now - s.born > BACK_AFTER and not s.back then
        local q = resolve_player_base()
        if q then
          local home = { x = readFloat(q + 0x50), y = readFloat(q + 0x54) + 110 }   -- the height of the Buster
          if slot == 4 and readFloat(a + 0x1420) * s.dx > 0 then home.y = home.y + 1e4 end      -- a flash turns over the top: below is the floor
          s.back = steer(a, { home }, seconds, BACK_TURN, 1e6) < 150                -- caught: flies on
          if s.back and slot == 4 then poke(a, 0x1420, 0); poke(a, 0x1424, -1) end          -- a flash lands there
        end
      end
      if s.aside and math.abs(readFloat(a + 0x50) - s.aside) >= flash.gap then
        s.aside = nil
        poke(a, 0x1420, 0); poke(a, 0x1424, s.dy)
      end
      if s.steer_until and now < s.steer_until then steer(a, near_enemies(), seconds) end
      if s.full and s.full > 0 then
        poke(a, 0x1430, s.full * rocket_speed(now - s.born))
      elseif s.has.mine and now - s.born > MINE_AFTER then
        if slot == 1 then
          if readFloat(a + 0x1430) > 0 then poke(a, 0x1430, MINE_BLOCK) end
        elseif MOVE_SPEED[slot] then s.way = MINE_SPEED
        else
          s.slow = s.slow or readFloat(a + 0x1430) * MINE_SPEED
          if s.slow > 0 then poke(a, 0x1430, s.slow) end
        end
      end
      local x, y = readFloat(a + 0x50), readFloat(a + 0x54)
      if s.way or s.has.rocket and MOVE_SPEED[slot] or s.has.wave and MOVE_SWING[slot] then
        local nx, ny = move_shot(s, x, y, now)
        if nx ~= x or ny ~= y then poke(a, 0x50, nx); poke(a, 0x54, ny) end
        x, y = nx, ny
      end
      s.x, s.y = x, y
    end
  end
  dive_tick(now, seconds, live, near_enemies)
  explosion_tick(live)
  pile.fast(live)
  pile.tick(live, now, near_enemies)
  shots, shots_time = live, now
  watch_ground(now)
  spread_volley(now)
  for a, s in pairs(shots) do
    if s.slot == 0 and next(s.has) then turn_picture(a, s) end
  end
  hit_tick(now)
  rapid_tick()
  rush_tick()
  if triple_flag then writeInteger(triple_flag, extra_shots()) end
end

math.randomseed(os.time())
timer_onTimer(t, clock_tick)
timer_setInterval(t, 50)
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

timer_onTimer(shop_timer, function()
  if main_on then unlock_weapons() end
  unlock_shop_items()
  restore_consumables()
end)
timer_setInterval(shop_timer, 1000)
timer_setEnabled(shop_timer, true)

-- What the lines of the table do. In a function of its own: Lua allows only 200 local variables outside.
;(function()
  -- The main line (status_entry) turns its three sub items on and off. A sub item the player unticks stays off at the next start.
  local autocharge_before = nil                          -- the chip as the player had it
  local sub_items = { { entry = autocharge_normal_entry, want = true }, { entry = restore_entry, want = true }, { entry = random_entry, want = true } }
  local function wanted(item)                            -- the DLL has a settings file instead of boxes to tick (RM11_OFF, see dll/ce.lua)
    if RM11_OFF then return not RM11_OFF[item.entry.ID] end
    return item.want
  end

  local SEED_HELP = "Run seed (tick to type one)"
  seed_entry.OnActivate = function(memrec, before)
    if before then return true end
    local text = inputQuery("Run seed", "Number for the next start (Ctrl+A off and on):", tostring(seed))
    local n = text and text:match("^%s*(%d+)%s*$")
    if not n or #n > 9 then return end                   -- cancelled or not a number: nothing changes
    typed_seed = tonumber(n)
    seed_entry.Description = '"' .. SEED_HELP .. ' | next: ' .. n .. '"'
  end

  local function write_stream_off()
    if not stream_file then return end
    local sf = io.open(stream_file, "w")
    if sf then sf:write('window.rmState={"active":false};') sf:close() end
  end

  local function start_rolls()
    resolve_stream_file()
    seed, typed_seed = typed_seed or math.random(1, 32767) * 30000 + math.random(0, 29999), nil
    roll_count = 0
    seed_entry.Description = '"' .. SEED_HELP .. ' | now: ' .. seed .. '"'
    shots, shots_time, volley, torch = {}, nil, nil, nil
    enemy_hp, effects, hit_until = {}, {}, 0
    triple_install()
    last_clock, new_life = nil, false
    randomize()
    timer_setEnabled(t, true)
    timer_setEnabled(stream_timer, true)
  end

  local function stop_rolls()
    timer_setEnabled(t, false)
    timer_setEnabled(stream_timer, false)
    trait       = nil
    shots       = {}
    pcall(restore_limits)
    triple_remove()
    if big_bombs then big_bombs = false; no_jumps(BIG_BOMB_CODE, false); no_jumps(pile.rebound, false) end
    if flash.on then flash.on = false; no_jumps(flash.code, false) end
    if flash.press_on then flash.press_on = false; no_jumps(flash.press, false) end
    lock_charge = false
    local player = resolve_player_base()
    if player then writeByte(player + 0x35AC, 0) end
    status_entry.Description = '"' .. VERSION .. ' -- randomizer off, the rest is on --"'
    write_stream_off()
  end

  -- Lines to try Wave on Pile Driver. A size line only goes to the next size when it is ticked, it never stays ticked.
  local pile_entry = addresslist.getMemoryRecordByID(50)
  local function roll_now() if random_entry.Active then randomize() end end
  pile_entry.OnActivate   = function(memrec, before) if before then return true end; pile.on = true; roll_now() end
  pile_entry.OnDeactivate = function(memrec, before) if before then return true end; pile.on = false; roll_now() end
  local function chooser(id, name, count, get, set)
    local entry = addresslist.getMemoryRecordByID(id)
    local function show() entry.Description = '"' .. name .. ": " .. get() .. ' (tick for the next one)"' end
    entry.OnActivate = function(memrec, before) if before then set(count); show() end; return false end
    show()
  end
  chooser(51, "Wave height", #pile.heights, function() return pile.heights[pile.height][1] end, function(n) pile.height = pile.height % n + 1 end)
  chooser(52, "Wave length", #pile.lengths, function() return pile.lengths[pile.length][1] end, function(n) pile.length = pile.length % n + 1 end)
  chooser(53, "Gear", 2, function() return pile.power and "Power Gear" or "Normal" end, function()
    pile.power = not pile.power
    if pile.on then roll_now() end
  end)

  for _, item in ipairs(sub_items) do
    item.entry.OnActivate = function(memrec, before)
      if before then return main_on or item.entry ~= random_entry end      -- the randomizer needs the main line
      item.want = true
      if item.entry == random_entry then start_rolls() end
    end
    item.entry.OnDeactivate = function(memrec, before)
      if before then return true end
      if main_on then item.want = false end                                -- not when the main line turns it off
      if item.entry == random_entry then stop_rolls() end
    end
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
    local af = get_autocharge_flag()
    autocharge_before = af and readByte(af)
    unlock_weapons()
    timer_setEnabled(gauge_timer, true)
    timer_setEnabled(trait_timer, true)                  -- also needed for Rush
    rush_keeps_weapon(true)
    main_on = true
    status_entry.Description = '"' .. VERSION .. ' -- randomizer off, the rest is on --"'
    for _, item in ipairs(sub_items) do
      if wanted(item) then item.entry.Active = true end
    end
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
    main_on = false
    pcall(pile.stop)
    pcall(function() pile.settings(resolve_player_base(), 1, 1) end)
    timer_setEnabled(gauge_timer, false)
    timer_setEnabled(trait_timer, false)
    for _, item in ipairs(sub_items) do item.entry.Active = false end
    rush_keeps_weapon(false)
    local af = get_autocharge_flag()
    if af and autocharge_before then writeByte(af, autocharge_before) end
    autocharge_flag = nil
    inv_base        = nil
    status_entry.Description = '"' .. VERSION .. ' -- press CTRL-A to start --"'
  end
end)()

getAutoAttachList().add("game.exe")
--TRAINERGENERATORSTOP--
