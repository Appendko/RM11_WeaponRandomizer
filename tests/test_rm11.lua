-- Offline test of lua/rm11.lua with a fake Cheat Engine and fake game memory. No game needed.
-- Run from the repo root:  lua tests/test_rm11.lua        (or one part of it: lua tests/test_rm11.lua 1/4, or by name: ... "Thunder")
local GAME = 0x140000000
local mem, now = {}, 1000.0
os.clock = function() return now end
local writes = {}                                    -- address -> number of writes by the script

-- ---- fake Cheat Engine -------------------------------------------------------------------------
local script_running = false
local delete_at, gone, stray                         -- the game deletes the object gone.a at read number delete_at
local function rd(a, fmt)
  if script_running and delete_at then
    delete_at = delete_at - 1
    if delete_at == 0 then delete_at = nil; gone.now = true; gone.reuse() end
  end
  local n, t = string.packsize(fmt), {}
  for i = 0, n - 1 do local b = mem[a + i]; if not b then return nil end; t[i + 1] = string.char(b) end
  return (string.unpack(fmt, table.concat(t)))
end
local function wr(a, fmt, v)
  if script_running then
    if gone and gone.now and a >= gone.a and a < gone.a + 0x2960 then stray = stray or string.format("+%X", a - gone.a) end
    assert(mem[a], string.format("script wrote to unmapped memory %X", a)); writes[a] = (writes[a] or 0) + 1
  end
  local s = string.pack(fmt, v)
  for i = 1, #s do mem[a + i - 1] = s:byte(i) end
end
function readByte(a) return rd(a, "<I1") end
function readSmallInteger(a) return rd(a, "<I2") end
function readInteger(a, signed) return rd(a, signed and "<i4" or "<I4") end
function readQword(a) return rd(a, "<i8") end
function readFloat(a) return rd(a, "<f") end
function readString(a, max)
  local s = ""
  while #s < max do local b = mem[a + #s]; if not b then return nil end; if b == 0 then break end; s = s .. string.char(b) end
  return s
end
function writeByte(a, v) wr(a, "<I1", v & 255) end
function writeSmallInteger(a, v) wr(a, "<I2", v) end
function writeInteger(a, v) wr(a, "<I4", v) end
function writeFloat(a, v) wr(a, "<f", v) end
function writeBytes(a, ...) for i, v in ipairs({ ... }) do mem[a + i - 1] = v end end
function getAddress() return GAME end
local CAVE, assembled = 0x72000000, 0
local CALLS = { [0x270D42] = "E829DEFFFF", [0x270C4F] = "E87CE8FFFF", [0x270C8B] = "E800F7FFFF", [0x270C95] = "E8A6FAFFFF", [0x29D7DB] = "E850F0FFFF",
  [0x270C6D] = "E88EEDFFFF", [0x270C3B] = "E890E4FFFF", [0x270C77] = "E804F2FFFF", [0x270D27] = "E804D9FFFF", [0x270D38] = "E8F3D8FFFF", [0x26022E] = "E8FDE30000" }   -- the last three: charged Buster shots with Power Gear
local RUSH = { [0x26B873] = { 0x0F, 0x85, 0x20, 0x01, 0x00, 0x00 }, [0x24AFAE] = { 0x75, 0x3B }, [0x24AF0C] = { 0x75, 0xDD },
  [0x247E37] = { 0x74, 0x31 }, [0x247E53] = { 0x74, 0x15 }, [0x247E5C] = { 0xC6, 0x87, 0x02, 0x38, 0x00, 0x00, 0x01 } }
local FALL = { [0x2585C8] = { 0xF3, 0x0F, 0x11, 0x8B, 0x74, 0x18, 0x00, 0x00 }, [0x258667] = { 0x89, 0x83, 0x74, 0x18, 0x00, 0x00 } }      -- copies the fall limit in every frame
local JUMPS = { [0x264D20] = { 0x74, 0x40 }, [0x26C3B9] = { 0x74, 0xD7 }, [0x26FF4A] = { 0x75, 0x0A }, [0x2700C2] = { 0x75, 0x08 } }   -- Pile Driver waits for the rebound; Thunder starts at the floor (two)
local function jump(a) local b = JUMPS[a]; local x, y = mem[GAME + a], mem[GAME + a + 1]; return x == b[1] and y == b[2] and "game" or x == 0x90 and y == 0x90 and "out" or "bad" end
local function falls_as_before()
  for a, b in pairs(FALL) do for i, v in ipairs(b) do if mem[GAME + a + i - 1] ~= v then return false end end end
  return true
end
local RUSH_LEAVES = { 0xC6, 0x87, 0x08, 0x00, 0x00, 0x00, 0x05 }   -- the old Rush: state 5, flies up
local function calls_original()
  for a, s in pairs(CALLS) do for i = 0, 4 do if mem[GAME + a + i] ~= tonumber(s:sub(2 * i + 1, 2 * i + 2), 16) then return false end end end
  return true
end
function readBytes(a, n) local r = {}; for i = 1, n do r[i] = mem[a + i - 1]; if not r[i] then return nil end end; return r end
function getAddressSafe(n) if n == "rm11_triple_on" and assembled > 0 then return CAVE end end
function autoAssemble(s)
  assembled = assembled + 1; 
  assert(s:find("mov edi,edx", 1, true) and s:find("mov edx,edi", 1, true), "the charge level has to stay the same for every shot")
  for a in pairs(CALLS) do assert(s:find(("game.exe+%X:"):format(a), 1, true), a); mem[GAME + a + 1] = 0x99 end
  for i = 0, 3 do mem[CAVE + i] = 0 end
  return true
end
-- The same tests for the DLL version (tests/run_dll.sh): real memory, and the commands, timers, lines and assembler of the DLL.
local HOST, CE, host_memory = RM11_HOST, nil, nil
if HOST then
  CE = dofile("dll/ce.lua")
  local pages = {}
  function host_memory()
    for p in pairs(pages) do HOST.unmap(p * 4096) end
    pages = {}
    return setmetatable({}, {
      __index = function(_, a) return pages[a // 4096] and HOST.readByte(a) or nil end,
      __newindex = function(_, a, v)
        if not pages[a // 4096] then assert(HOST.map(a), string.format("no memory at %X", a)); pages[a // 4096] = true end
        HOST.writeByte(a, v)
      end })
  end
  mem = host_memory()
  local function reading()
    if script_running and delete_at then
      delete_at = delete_at - 1
      if delete_at == 0 then delete_at = nil; gone.now = true; gone.reuse() end
    end
  end
  for _, n in ipairs({ "readByte", "readSmallInteger", "readInteger", "readQword", "readFloat" }) do
    _G[n] = function(a, ...) reading(); return HOST[n](a, ...) end
  end
  readBytes, readString = HOST.readBytes, HOST.readString
  for _, n in ipairs({ "writeByte", "writeSmallInteger", "writeInteger", "writeFloat" }) do
    _G[n] = function(a, v)
      if script_running then
        if gone and gone.now and a >= gone.a and a < gone.a + 0x2960 then stray = stray or string.format("+%X", a - gone.a) end
        writes[a] = (writes[a] or 0) + 1
      elseif not mem[a] then mem[a] = 0 end
      assert(HOST[n](a, v), string.format("%s to unmapped memory %X", n, a))
    end
  end
  local fake_write = writeBytes
  function writeBytes(a, ...) if script_running then assert(HOST.writeBytes(a, ...)) else fake_write(a, ...) end end
  function getAddressSafe(n) return assembled > 0 and CE.symbols[n] or nil end
  function autoAssemble(s)
    assembled = assembled + 1
    local ok, why = CE.auto_assemble(s, GAME, HOST.writeBytes)
    if ok then CAVE = CE.symbols.rm11_triple_on; mem[CAVE] = 0 else error(why) end
    return ok
  end
end
function AOBScanModuleUnique() return nil end
function getCEVersion() return 7.7 end
function getAutoAttachList() return { add = function() end } end
local typed
function inputQuery() return typed end
RM11_OPEN = io.open
local dir, stream = "C:\\fake", nil                  -- the overlay file is kept in memory (thousands of writes)
function io.open(name, mode)
  assert(name == dir .. "\\overlay\\rm11_stream.js" and mode == "w", name)
  return { write = function(_, s) stream = s end, close = function() end }
end
MainForm = { SaveDialog1 = { Filename = "" }, OpenDialog1 = { Filename = dir .. "\\RM11.CT" } }

local timers = {}
function createTimer() local t = { on = true, ms = 1000, due = now + 1 }; timers[#timers + 1] = t; return t end
function timer_onTimer(t, f) t.f = f end
function timer_setInterval(t, ms) t.ms = ms; t.due = now + ms / 1000 end
function timer_setEnabled(t, on) if on and not t.on then t.due = now + t.ms / 1000 end; t.on = on end
if HOST then
  function createTimer() local t = CE.new_timer(now); timers[#timers + 1] = t; return t end
  function timer_setInterval(t, ms) CE.set_interval(t, ms, now) end
  function timer_setEnabled(t, on) CE.set_enabled(t, on, now) end
end
local frame                                          -- what the game does each frame
local function run(sec, step)
  local stop = now + sec
  while now < stop do
    now = now + (step or 1 / 60)
    if frame then frame() end
    if HOST then CE.run_due(timers, now, function(f) script_running = true; f(); script_running = false end) end
    for _, t in ipairs(HOST and {} or timers) do
      if t.on and t.f and now >= t.due then
        t.due = now + t.ms / 1000; script_running = true; t.f(); script_running = false
      end
    end
  end
end

local function rec(id)
  local v, hk = { Active = false }, {}
  return setmetatable({ ID = id, Description = "", getHotkeyByID = function() return hk end }, {
    __index = function(_, k) if k == "Active" then return v.Active end end,
    __newindex = function(t, k, x)
      if k ~= "Active" then rawset(t, k, x); return end
      if v.Active == x then return end
      local h = rawget(t, x and "OnActivate" or "OnDeactivate")
      local outer = script_running; script_running = true
      if not h or h(t, true) then v.Active = x; if h then h(t, false) end end   -- the first call can say no
      script_running = outer
    end })
end
if HOST then
  function rec(id)                                     -- what the line does runs as the script
    local r = CE.new_record(id)
    return setmetatable({}, { __index = r, __newindex = function(_, k, x) local outer = script_running; script_running = true; r[k] = x; script_running = outer end })
  end
end
local records = {}
function getAddressList()
  return { getMemoryRecordByID = function(id) records[id] = records[id] or rec(id); return records[id] end }
end

-- ---- fake game ---------------------------------------------------------------------------------
local MGR, PLAYER, GEAR, INV, SCENE = 0x10000000, 0x20000000, 0x30000000, 0x40000000, 0x50000000
local function zero(a, n) for i = 0, n - 1 do mem[a + i] = 0 end end
local function q(a, v) wr(a, "<i8", v) end
local vtables, nclass = {}, 0
local function class(name)                           -- object -> vtable -> getDTI code -> class data -> name
  if vtables[name] then return vtables[name] end
  nclass = nclass + 1
  local vt, code, dti, text = GAME + 0x9d0000 + nclass * 0x100, GAME + 0x100000 + nclass * 16,
    GAME + 0xb80000 + nclass * 0x40, GAME + 0x9b0000 + nclass * 0x40
  q(vt + 0x20, code); writeBytes(code, 0x48, 0x8D, 0x05); wr(code + 3, "<i4", dti - (code + 7)); mem[code + 7] = 0xC3
  q(dti + 8, text); for i = 1, #name do mem[text + i - 1] = name:byte(i) end; mem[text + #name] = 0
  vtables[name] = vt
  return vt
end
local function list(n, objs)
  q(MGR + 0x20 + 0x30 * n, objs[1] or 0); q(MGR + 0x28 + 0x30 * n, objs[#objs] or 0)
  for i, o in ipairs(objs) do q(o + 0x18, objs[i + 1] or 0) end
end
local function object(a, name, x, y)
  if not mem[a] then zero(a, 0x3000) end
  q(a, class(name)); wr(a + 0x10, "<I4", 0x14C62); wr(a + 0x50, "<f", x or 0); wr(a + 0x54, "<f", y or 0)
  return a
end
local function enemy(a, name, x, y, hp) object(a, name, x, y); wr(a + 0x183C, "<i4", hp); return a end
local function shot(a, name, dx, dy, speed)
  object(a, name, 100, 100)
  for i = 0, 2 do wr(a + 0x70 + 4 * i, "<f", 1) end
  wr(a + 0x6C, "<f", 1); wr(a + 0x1404, "<f", 300); wr(a + 0x1420, "<f", dx or 1); wr(a + 0x1424, "<f", dy or 0); wr(a + 0x1430, "<f", speed or 44.8)
  return a
end
local function load_script()
  local f = assert(RM11_OPEN("lua/rm11.lua", "rb")); local code = f:read("a"); f:close()
  local on; code, on = code:gsub("legendary_percent = %d+", "legendary_percent = " .. (LEGENDARY or 5)); assert(on == 1)
  if FORCE then                                      -- { a, b }: every roll is this Legendary
    local n; code, n = code:gsub("= pick_trait%(weapon, dice%)", "= legendary(FORCE[1], FORCE[2])"); assert(n == 1)
  end
  if not REAL_PERIOD then                            -- short rolls (5 to 10 s) keep the other tests fast
    local n; code, n = code:gsub("minimum_delay = *%d+", "minimum_delay = 5"); assert(n == 1)
    code, n = code:gsub("maximum_delay = *%d+", "maximum_delay = 10"); assert(n == 1)
  end
  BOSS_PAUSE = tonumber(code:match("local BOSS_PAUSE = (%d+)")) or 10
  assert(load(code, "@lua/rm11.lua"))()
end
local function new_game()
  mem, writes, timers, records, frame, typed, FORCE = HOST and host_memory() or {}, {}, {}, {}, nil, nil, nil
  delete_at, gone, stray = nil, nil, nil
  now = 1000.0
  vtables, nclass = {}, 0
  for _, p in ipairs({ { 0xC3EFA8, MGR }, { 0xB87A58, GEAR }, { 0xC3F710, INV }, { 0xB87690, SCENE } }) do q(GAME + p[1], p[2]) end
  zero(MGR, 0x500); zero(PLAYER, 0x3800); zero(GEAR, 0x500); zero(INV + 0x3A00, 0x300); zero(SCENE, 0x60)
  zero(INV + 0x388C, 4); wr(INV + 0x388C, "<i4", 2)    -- difficulty: normal
  assembled = 0; 
  for a, s in pairs(CALLS) do for i = 0, 4 do mem[GAME + a + i] = tonumber(s:sub(2 * i + 1, 2 * i + 2), 16) end end
  list(9, { object(0x20000000, "uPl000") }); wr(PLAYER + 0x183C, "<i4", 28); mem[GEAR + 0x4B8] = 3
  mem[PLAYER + 0x2A10] = 1                           -- Mega Man can be controlled
  wr(PLAYER + 0x1844, "<i4", 1)                      -- and looks to the right
  for a, b in pairs(RUSH) do writeBytes(GAME + a, table.unpack(b)) end
  for a, b in pairs(FALL) do writeBytes(GAME + a, table.unpack(b)) end
  for a, b in pairs(JUMPS) do writeBytes(GAME + a, table.unpack(b)) end
  load_script()
end
local function start(seed)
  if seed then typed = tostring(seed); getAddressList().getMemoryRecordByID(48).Active = true end
  records[21].Active = true
end
local function state()
  local s = stream
  return { trait = s:match('"trait":"([%w+]*)"'), slot = tonumber(s:match('"icon":(%d+)')), gear = s:match('"gear":"([%w ]+)"'), text = s }
end
local function until_roll(trait, slot, gear)         -- let time pass until the overlay shows this roll
  for _ = 1, 20000 do
    run(1, 0.2)
    local s = state()
    if (not trait or s.trait == trait) and (not slot or s.slot == slot) and (not gear or s.gear == gear) then return true end
  end
  error("never rolled: " .. tostring(trait) .. " / " .. tostring(slot) .. " / " .. tostring(gear))
end
local function near(a, b, tol) assert(math.abs(a - b) <= (tol or 0.01), "expected " .. b .. ", got " .. a) end
local function pos(a) return readFloat(a + 0x50), readFloat(a + 0x54) end
local function angle(a) return math.deg(math.atan(readFloat(a + 0x1424), readFloat(a + 0x1420))) end
local S1, S2, S3, E1, E2 = 0x60000000, 0x60010000, 0x60020000, 0x70000000, 0x70010000
local S4, S5, S6 = 0x60030000, 0x60040000, 0x60050000

io.stdout:setvbuf("line")
local tests, failed = {}, 0
local function test(name, f) tests[#tests + 1] = { name, f } end

-- ---- gear and boss -----------------------------------------------------------------------------
test("gear is forced back to Normal during play", function()
  start(1); until_roll(nil, nil, "Normal"); mem[GEAR + 0x4B8] = 1; run(0.2); assert(mem[GEAR + 0x4B8] == 3)
end)
test("a dead ordinary enemy does not pause the gear control", function()
  start(1); until_roll(nil, nil, "Normal")
  list(11, { enemy(E1, "uEm001", 0, 0, 0) }); run(0.2); mem[GEAR + 0x4B8] = 1; run(0.2)
  assert(mem[GEAR + 0x4B8] == 3)
end)
test("a dead boss pauses the gear control, also with an enemy behind it in the list", function()
  start(1); until_roll(nil, nil, "Normal")
  list(11, { enemy(E1, "uEm800", 0, 0, 0), enemy(E2, "uEm001", 0, 0, 5) }); run(0.2); mem[GEAR + 0x4B8] = 1; run(0.2)
  assert(mem[GEAR + 0x4B8] == 1)
end)
test("the pause after a boss lasts through the whole victory scene", function()
  start(1); until_roll(nil, nil, "Normal")
  list(11, { enemy(E1, "uEm800", 0, 0, -3) }); run(3); list(11, {})
  for _ = 1, 8 do run(1); mem[GEAR + 0x4B8] = 1; run(0.2); assert(mem[GEAR + 0x4B8] == 1); mem[GEAR + 0x4B8] = 3 end
  assert(BOSS_PAUSE > 12.6)
end)
test("the pause after a boss ends when Mega Man leaves the stage", function()
  start(1); until_roll(nil, nil, "Normal")
  list(11, { enemy(E1, "uEm800", 0, 0, -3) }); run(3); list(11, {}); list(9, {}); q(MGR + 0x1D0, 0); run(1)
  list(9, { 0x20000000 }); until_roll(nil, nil, "Normal"); run(0.2); mem[GEAR + 0x4B8] = 1; run(0.2); assert(mem[GEAR + 0x4B8] == 3)
end)
test("boss rush: the pause ends when Mega Man can move again after the scene, and the next boss gets his own", function()
  start(1); until_roll(nil, nil, "Normal"); local gear = function() mem[GEAR + 0x4B8] = 1; run(0.2); return mem[GEAR + 0x4B8] end
  for i = 1, 2 do
    list(11, { enemy(E1, "uEm804", 0, 0, 40) }); run(0.2); assert(gear() == 3, "living boss " .. i)
    list(11, { enemy(E1, "uEm804", 0, 0, -3) }); run(0.2); assert(gear() == 1, "dying boss " .. i); run(3); assert(gear() == 1, "too early " .. i)
    mem[PLAYER + 0x2A10] = 0; list(11, {}); run(1); assert(gear() == 1, "in the scene " .. i)
    mem[PLAYER + 0x2A10] = 1; run(0.2); assert(state().gear == "Normal", "another roll"); assert(gear() == 3, "too long " .. i)
  end
end)
test("the pause after a boss has an end, also when the stage goes on", function()
  start(1); until_roll(nil, nil, "Normal")
  list(11, { enemy(E1, "uEm800", 0, 0, -3) }); run(BOSS_PAUSE - 1); mem[GEAR + 0x4B8] = 1; run(2)
  until_roll(nil, nil, "Normal"); run(0.2); assert(mem[GEAR + 0x4B8] == 3)
end)
test("a living boss does not pause the gear control", function()
  start(1); until_roll(nil, nil, "Normal")
  list(11, { enemy(E1, "uEm904", 0, 0, 40) }); run(0.2); mem[GEAR + 0x4B8] = 1; run(0.2); assert(mem[GEAR + 0x4B8] == 3)
end)
test("a new roll does not touch gear or charge while a boss is dying", function()
  start(1); run(0.1); list(11, { enemy(E1, "uEm803", 0, 0, 0) }); run(0.2)
  writes = {}; run(9.5)                              -- at least one roll happens in this time
  assert(writes[PLAYER + 0x341C], "no roll happened")
  assert(not writes[GEAR + 0x4B8], "gear type was written"); assert(not writes[PLAYER + 0x35AC], "charge was written")
end)
test("the scene that shows a new weapon keeps its own gear and charge", function()
  start(1); until_roll(nil, nil, "Power Gear"); run(0.2)
  wr(SCENE + 0x50, "<i4", 22); mem[GEAR + 0x4B8] = 3; mem[PLAYER + 0x35AC] = 0; run(1); assert(mem[GEAR + 0x4B8] == 3, "Power Gear came on")
  assert(mem[PLAYER + 0x35AC] == 0, "charged"); mem[GEAR + 0x4B8] = 1; run(1); assert(mem[GEAR + 0x4B8] == 1)
  mem[GEAR + 0x4B8] = 3; wr(SCENE + 0x50, "<i4", 2); run(0.2); assert(state().gear == "Power Gear", "another roll"); assert(mem[GEAR + 0x4B8] == 1)
end)
test("a story scene has another object in Mega Man's place: time stops and nothing is written to it", function()
  start(1); until_roll(nil, nil, "Power Gear"); run(0.2)
  local PROP = 0x21000000; zero(PROP, 0x3800); object(PROP, "uAppModel"); mem[PROP + 0x2A10] = 16; list(9, { PROP })   -- its "HP" is 0
  writes = {}; run(0.2); local before = tonumber(state().text:match('"remaining":(%d+)')); run(30)
  assert(tonumber(state().text:match('"remaining":(%d+)')) == before, "the time went on")
  for w in pairs(writes) do assert(w < PROP or w >= PROP + 0x3800, string.format("written: +%X", w - PROP)) end
end)
test("after a death Power Gear comes on once, when Mega Man can move again", function()
  start(1); until_roll(nil, nil, "Power Gear"); run(0.2); assert(mem[GEAR + 0x4B8] == 1)
  wr(PLAYER + 0x183C, "<i4", 0); run(0.2); assert(mem[GEAR + 0x4B8] == 3)
  wr(PLAYER + 0x183C, "<i4", 56); mem[PLAYER + 0x2A10] = 0; run(1)      -- he is back, but cannot move yet
  assert(state().gear == "Power Gear", "another roll"); assert(mem[GEAR + 0x4B8] == 3, "Power Gear came on too early")
  mem[PLAYER + 0x2A10] = 1; run(0.2); assert(state().gear == "Power Gear", "another roll"); assert(mem[GEAR + 0x4B8] == 1)
end)
test("a new roll does not turn on Power Gear while Mega Man is dead", function()
  start(1); run(0.1); wr(PLAYER + 0x183C, "<i4", 0); run(0.2)
  frame = function() assert(mem[GEAR + 0x4B8] ~= 1, "Power Gear on a dead player") end
  run(200)
end)

test("the settings of the DLL: what is switched off there stays off, and comes back when it is switched on again", function()
  for _, id in ipairs({ 42, 47, 49 }) do
    RM11_OFF = { [id] = true }; records[21].Active = true
    for _, i in ipairs({ 42, 47, 49 }) do assert(records[i].Active == (i ~= id), id .. ": " .. i) end
    records[21].Active = false; RM11_OFF = {}; records[21].Active = true; assert(records[id].Active, id); records[21].Active = false
  end
  RM11_OFF = nil
end)

-- ---- rolls and seed ----------------------------------------------------------------------------
local function history(seed, n)
  new_game(); start(seed); local out = {}
  for i = 1, n do run(1, 0.1); local s = state(); out[i] = s.slot .. s.trait .. s.gear end
  return table.concat(out, ",")
end
test("the same seed gives the same run, another seed another run", function()
  local a = history(77, 300); assert(a == history(77, 300)); assert(a ~= history(78, 300))
end)
test("a new roll comes every 30 seconds, and the overlay is told so", function()
  REAL_PERIOD = true; load_script(); REAL_PERIOD = nil
  start(77); run(0.3, 0.01); local last, times = now, {}
  assert(state().text:find('"interval":30000,', 1, true) and state().text:find('"maximum":30000,', 1, true), state().text)
  writes = {}
  while #times < 20 do
    run(0.01, 0.01)
    if writes[PLAYER + 0x341C] then times[#times + 1] = now - last; last = now; writes = {} end
    assert(now - last < 40, "no roll for 40 s")
  end
  for i = 2, #times do near(times[i], 30, 0.05) end
end)
local function rush_is(nop)
  for a, b in pairs(RUSH) do for i, v in ipairs(b) do if mem[GAME + a + i - 1] ~= (nop and (a == 0x247E5C and RUSH_LEAVES[i] or 0x90) or v) then return false end end end
  return true
end
-- ---- the main line (21) and its three sub items: randomizer (49), AutoCharge (42), Auto-Restore (47) ------
local function ticks() local s = ""; for _, id in ipairs({ 21, 49, 42, 47 }) do s = s .. (records[id].Active and "x" or "-") end; return s end
test("the main line turns all three sub items on, and off again", function()
  start(1); assert(ticks() == "xxxx", ticks()); run(1); assert(mem[INV + 0x3B11] == 1)
  records[21].Active = false; assert(ticks() == "----", ticks())
end)
test("a sub item that was unticked stays off at the next start, and comes back when it is ticked", function()
  start(1); records[42].Active = false; records[21].Active = false; start(1); assert(ticks() == "xx-x", ticks())
  records[42].Active = true; records[21].Active = false; start(1); assert(ticks() == "xxxx", ticks())
end)
test("without the randomizer only the helpers work: no rolls, no traits, the gear is free, the overlay is off", function()
  start(5); until_roll("giant", 0); records[49].Active = false; run(0.3)
  assert(stream:find('"active":false', 1, true), stream); assert(calls_original()); assert(rush_is(true))
  assert(records[21].Description:find("randomizer off", 1, true), records[21].Description)
  writes = {}; mem[GEAR + 0x4B8] = 0; wr(GEAR + 0x4A4, "<f", 100); list(13, { shot(S1, "uShellPlBuster") }); run(60, 0.1)
  assert(not writes[PLAYER + 0x341C] and mem[GEAR + 0x4B8] == 0); near(readFloat(GEAR + 0x4A4), 100); near(readFloat(S1 + 0x70), 1)
  assert(mem[INV + 0x3B11] == 1 and mem[INV + 0x3B1B] == 1 and readSmallInteger(INV + 0x3C70) == 511)
  records[49].Active = true; run(0.3); assert(stream:find('"active":true', 1, true)); assert(not calls_original())
end)
test("starting with the randomizer unticked changes no weapon", function()
  start(1); records[49].Active = false; records[21].Active = false; writes = {}; start(1); run(60, 0.1)
  assert(ticks() == "x-xx", ticks()); assert(not writes[PLAYER + 0x341C]); assert(rush_is(true)); assert(readSmallInteger(INV + 0x3C70) == 511)
end)
test("the randomizer can not be ticked while the main line is off", function()
  records[49].Active = true; assert(ticks() == "----", ticks())
end)
test("the AutoCharge chip is as before after the main line goes off", function()
  start(1); run(1); assert(mem[INV + 0x3B11] == 1); records[21].Active = false; assert(mem[INV + 0x3B11] == 0)
  mem[INV + 0x3B11] = 1; start(1); run(1); records[21].Active = false; assert(mem[INV + 0x3B11] == 1)
end)
test("in the table the three are inside the main line, and seed and monitor are not", function()
  local f = assert(RM11_OPEN("RM11_WeaponRandomizer.CT", "rb")); local ct = f:read("a"); f:close()
  local depth, at = 0, {}
  for tag, text in ct:gmatch("<(/?%a+)[^<>]*>([^<]*)") do
    if tag == "CheatEntry" then depth = depth + 1 elseif tag == "/CheatEntry" then depth = depth - 1
    elseif tag == "ID" and not at[text] then at[text] = depth end
  end
  assert(at["21"] == 1 and at["49"] == 2 and at["42"] == 2 and at["47"] == 2 and at["48"] == 1 and at["30"] == 1)
end)
test("the table line shows the version when it is off, also in the file itself", function()
  local f = assert(RM11_OPEN("lua/rm11.lua", "rb")); local version = f:read("a"):match('local VERSION = "(v[^"]+)"'); f:close(); assert(version, "no VERSION")
  local line = '"' .. version .. ' -- press CTRL-A to start --"'
  start(1); run(1); records[21].Active = false; assert(records[21].Description == line, records[21].Description)
  f = assert(RM11_OPEN("RM11_WeaponRandomizer.CT", "rb")); local ct = f:read("a"); f:close()
  assert(ct:find('<Description>"' .. line .. '"</Description>', 1, true), "not in the CT")
end)
-- ---- the time stops while Mega Man cannot be controlled ---------------------------------------------
local function left() return tonumber(stream:match('"remaining":(%d+)')) end
local function paused() return stream:match('"paused":(%a+)') == "true" end
local function time_stops(begin, finish)             -- 60 s: no roll, and the rest of the time is kept
  start(1); until_roll(nil, nil, "Normal"); run(1); begin(); run(0.5)
  local before = left(); writes = {}; run(60, 0.05)
  assert(paused(), "not shown as paused"); near(left(), before, 1); assert(not writes[PLAYER + 0x341C], "a roll happened")
  finish(); run(0.5); assert(not paused()); assert(left() < before); run(11, 0.05); assert(writes[PLAYER + 0x341C], "no roll after it")
end
local function time_runs(begin)
  start(1); until_roll(nil, nil, "Normal"); begin(); writes = {}; run(11, 0.05); assert(not paused()); assert(writes[PLAYER + 0x341C], "no roll")
end
test("the time stops during a boss intro, a gate and READY", function()
  time_stops(function() mem[PLAYER + 0x2A10] = 0 end, function() mem[PLAYER + 0x2A10] = 1 end)
end)
for _, name in ipairs({ "uGUISubScreen", "uGUIOption" }) do
  test("the time stops in the menu " .. name, function()
    time_stops(function() list(17, { object(E1, "uGUIFadeDraw"), object(E2, name) }) end, function() list(17, { E1 }) end)
  end)
end
test("the time stops without a stage", function()
  time_stops(function() list(9, {}) end, function() list(9, { PLAYER }) end)
end)
test("the time stops while the game shows a new weapon, and the weapon there is left alone", function()
  time_stops(function() list(9, {}); run(1); wr(SCENE + 0x50, "<i4", 22); wr(PLAYER + 0x341C, "<I4", 1); list(9, { PLAYER }) end,
    function() assert(readInteger(PLAYER + 0x341C) == 1); wr(SCENE + 0x50, "<i4", 2) end)
end)
test("the time stops from the death of Mega Man until he can be controlled again", function()
  time_stops(function() wr(PLAYER + 0x183C, "<i4", 0); mem[PLAYER + 0x2A10] = 0 end,
    function() wr(PLAYER + 0x183C, "<i4", 28); run(1); assert(paused(), "too early: he is back, but READY is still there"); mem[PLAYER + 0x2A10] = 1 end)
end)
test("the time stops while Beat carries Mega Man", function()
  time_stops(function() mem[PLAYER + 0x2A10] = 0; list(10, { object(E1, "uPlayer::uShotPosition"), object(E2, "uPl202") }) end,
    function() list(10, { E1 }); mem[PLAYER + 0x2A10] = 1 end)
end)
test("the time stops in a scene inside a stage, with a boss already there (before the Wily fight)", function()
  time_stops(function() mem[PLAYER + 0x2A10] = 0; list(11, { enemy(E1, "uEm903", 500, 0, 100) }) end, function() mem[PLAYER + 0x2A10] = 1 end)
end)
test("the time runs on with Rush", function() time_runs(function() list(10, { object(E2, "uPl200") }) end) end)

-- ---- Wave on Pile Driver: Mega Man swings up and down while he dashes. The numbers of the dash are from a recording of the game ----
local function pile_on(height, length)               -- the test lines of the table; sizes are chosen by ticking again and again
  start(5); records[50].Active = true
  for id, want in pairs({ [51] = height, [52] = length }) do
    for _ = 1, 5 do if records[id].Description:find(": " .. want .. " ", 1, true) then break end; records[id].Active = true; assert(not records[id].Active, "a size line stays unticked") end
    assert(records[id].Description:find(": " .. want .. " ", 1, true), records[id].Description)
  end
  run(0.3); assert(state().slot == 7 and state().trait == "wave", state().text)
end
local function dash(o)                               -- returns lowest and highest point, turns, end height, all from the start height
  o = o or {}
  local x, y, low, high, turns, last, way = 0, o.y or 500, 0, 0, 0, 0, 0
  local top, bottom = y + (o.ceiling or 1e9), y - (o.floor or 1e9)
  if not o.air then bottom = y end                    -- the ground
  local VY = PLAYER + 0x1864                          -- his speed up, game units per frame; the game moves him and stops him at walls
  local step = 0                                      -- how far he goes this frame; his speed up counts only at full speed, and the fall limit too
  local function move()
    if falls_as_before() then wr(PLAYER + 0x1874, "<f", -40) end
    local v = step < 50 * (o.slow or 1) and 0 or math.max(readFloat(VY), readFloat(PLAYER + 0x1874))
    wr(PLAYER + 0x54, "<f", math.max(bottom, math.min(top, readFloat(PLAYER + 0x54) + v)))
  end
  wr(VY, "<f", 0); wr(PLAYER + 0x1874, "<f", -40); wr(PLAYER + 0x19B0, "<f", 0); wr(PLAYER + 0x1850, "<f", 0)
  wr(PLAYER + 0x50, "<f", 0); wr(PLAYER + 0x54, "<f", y); writes[PLAYER + 0x54] = nil
  if o.air then frame = function() y = y - 8; wr(PLAYER + 0x54, "<f", y) end end
  run(0.3); frame = nil; y = readFloat(PLAYER + 0x54)
  shot(S1, o.class or "uShellPlWe002", 0, 0, 0); wr(S1 + 0x1404, "<f", 100); list(13, { S1 }); run(0.15); near(readFloat(PLAYER + 0x54), y)
  local n, trace = 0, {}
  frame = function()
    n = n + 1; step = n <= (o.stop or o.slow and 47 or 19) and (({ 10, 25, 34, 41 })[n] or o.power and 60 or 50) * (o.slow or 1) or 0; wr(PLAYER + 0x19B0, "<f", step); move(); local now_y = readFloat(PLAYER + 0x54)      -- the game holds him at walls, then shows him
    if n > 1 then
      local d = now_y - y; trace[#trace + 1] = d; low, high = math.min(low, d), math.max(high, d)
      if math.abs(d - last) > 1 then local w = d > last and 1 or -1; if way ~= 0 and w ~= way then turns = turns + 1 end; way = w end
      last = d
    end
    x = x + step; wr(PLAYER + 0x50, "<f", x); if o.frame then o.frame(n) end             -- 860 in all, as in the game
  end
  run(o.slow and 0.8 or 0.36); frame = nil; list(13, {}); run(0.05); assert(readFloat(VY) == 0 and readFloat(PLAYER + 0x1874) == -40 and falls_as_before(), "speed and fall limit have to be as before after the dash"); assert(readFloat(PLAYER + 0x1850) == 0, "he has to stand upright after the dash"); local after = readFloat(PLAYER + 0x54); run(0.3); near(readFloat(PLAYER + 0x54), after, 0.01)
  assert(not writes[PLAYER + 0x54], "his height is never written: the walls of the game would not count")
  return low, high, turns, last, trace
end
test("Pile Driver Wave from the ground: up and back to the ground, never below it", function()
  pile_on("medium", "medium"); local low, high, turns = dash(); assert(low >= -0.5, low); near(high, 240, 25); assert(turns >= 2, turns)
end)
test("Pile Driver Wave in the air: up and down around the height of the dash", function()
  pile_on("medium", "medium"); local low, high = dash({ air = true }); near(low, -120, 20); near(high, 120, 20)
end)
test("Pile Driver Wave: the sizes can be changed while the game runs, big is higher and long has fewer swings", function()
  pile_on("small", "short"); local _, h1, t1 = dash(); pile_on("big", "long"); local _, h2, t2 = dash()
  near(h1, 120, 20); near(h2, 400, 30); assert(t1 > t2, t1 .. " / " .. t2)
end)
test("Pile Driver Wave keeps its height when the table misses frames, and with Power Gear", function()
  pile_on("medium", "long"); local _, h = dash({ power = true }); near(h, 240, 25)
  for _, t in ipairs(timers) do if t.ms == 10 then t.ms = 30 end end        -- every second frame only
  local low, high = dash(); near(high, 240, 40); assert(low >= -0.5, low)
end)
test("Pile Driver Wave: speed and fall limit are put back when the table is turned off in the middle of a dash", function()
  pile_on("big", "short"); local off
  dash({ frame = function(n) if n == 9 then assert(readFloat(PLAYER + 0x1874) < -40); records[21].Active = false; off = true end end }); assert(off)
end)
test("Pile Driver Wave: random takes one height for each dash", function()
  pile_on("random", "long"); local seen, most, least = {}, 0, 1e9
  for _ = 1, 12 do local _, h = dash(); most, least = math.max(most, h), math.min(least, h); assert(h > 90 and h < 430, h) end
  assert(most - least > 50, most - least)
end)
test("Pile Driver Wave stops where the dash stops, at a wall or in an enemy", function()
  pile_on("medium", "medium"); local _, _, _, _, trace = dash({ stop = 7 }); near(trace[#trace], trace[10], 0.01); assert(trace[#trace] > 50)
end)
test("Pile Driver Wave slides along a ceiling and comes back to the ground", function()
  pile_on("big", "long"); local low, high, _, last = dash({ ceiling = 100, floor = 0 }); near(high, 100, 0.5); assert(low >= -0.5, low); assert(last < 60, last)
end)
test("Pile Driver Wave in the air slides along a floor and goes up again", function()
  pile_on("big", "medium"); local low, high = dash({ air = true, floor = 60 }); assert(low >= -60.5, low); assert(high > 120, high)
end)
test("Pile Driver Wave: Mega Man is not moved by the explosion, another weapon, another trait or while he can not be controlled", function()
  pile_on("big", "medium"); local low, high = dash({ class = "uShellPlWe002_Bom" }); assert(low == 0 and high == 0)
  low, high = dash({ class = "uShellPlBuster" }); assert(low == 0 and high == 0)
  mem[PLAYER + 0x2A10] = 0; low, high = dash(); assert(low == 0 and high == 0); mem[PLAYER + 0x2A10] = 1
  records[50].Active = false; until_roll("heavy", 7); low, high = dash(); assert(low == 0 and high == 0)
end)
test("Pile Driver Wave comes in the normal rolls, the test line makes every roll one, and the gear can be chosen", function()
  pile_on("medium", "medium"); records[53].Active = true; run(0.3); assert(state().gear == "Power Gear"); records[53].Active = true; run(0.3); assert(state().gear == "Normal")
  run(30); assert(state().slot == 7 and state().trait == "wave")
  records[50].Active = false
  until_roll("heavy", 7); until_roll("wave", 7); local _, high = dash(); near(high, 240, 25)
end)

-- ---- the other traits on Pile Driver -----------------------------------------------------------------
test("Pile Driver Homing: the dash climbs to an enemy above and in front, and comes down to one below", function()
  start(5); until_roll("homing", 7); list(11, { enemy(E1, "uEm001", 900, 910, 9) })                -- the pile is 110 over his feet
  local _, high, _, last = dash(); near(last, 300, 15); assert(high < 330, high)
  list(11, { enemy(E1, "uEm001", 900, 100, 9) }); local low; low, high, _, last = dash({ air = true, floor = 1000 }); assert(last < -100 and high < 1, last)
end)
test("Pile Driver Homing without an enemy in front goes straight on", function()
  start(5); until_roll("homing", 7); local low, high = dash(); assert(low == 0 and high == 0)
  list(11, { enemy(E1, "uEm001", -700, 900, 9) }); low, high = dash(); assert(low == 0 and high == 0, high)
end)
local SET = 0x66000000
local function pile_settings() zero(SET, 0x40); q(PLAYER + 0x35F0 + 24, SET); for o, v in pairs({ [0x10] = 14, [0x14] = 16, [0x18] = 50, [0x1C] = 60 }) do wr(SET + o, "<f", v) end end
local function set() return readFloat(SET + 0x10), readFloat(SET + 0x18), readFloat(SET + 0x1C) end
test("Pile Driver Swift: the dash is 1.6 times as fast, and the settings come back", function()
  start(5); until_roll("swift", 7); pile_settings(); run(0.1); near(select(2, set()), 50)
  list(13, { shot(S1, "uShellPlWe002", 0, 0, 0) }); run(0.05); near(select(2, set()), 80); near(select(3, set()), 96); near(set(), 14)
  run(0.1); near(select(2, set()), 80); list(13, {}); run(0.05); near(select(2, set()), 50); near(select(3, set()), 60)
  list(13, { shot(S1, "uShellPlWe002", 0, 0, 0) }); run(0.05); near(select(2, set()), 80); records[21].Active = false; near(select(2, set()), 50)
end)
test("Pile Driver Wave: the dash is slow and takes 2.5 times as long, so the way can be seen; the swings are the same", function()
  for _, power in ipairs({ false, true }) do
    pile_on("medium", "medium"); pile_settings(); local seen
    local low, high, turns = dash({ slow = 0.6, power = power, frame = function(n) if n == 20 then seen = true; near(readFloat(SET + 0x18), 30); near(readFloat(SET + 0x1C), 36); near(readFloat(SET + 0x10), 35); near(readFloat(SET + 0x14), 40) end end })
    assert(seen and low >= -0.5, low); near(high, 240, 15); assert(turns >= 3 and turns <= 5, turns)
    near(readFloat(SET + 0x18), 50); near(readFloat(SET + 0x10), 14)
  end
end)
test("Pile Driver Wave and Homing: Mega Man leans into his way, nose up when he climbs and down when he falls, at most 45 degrees", function()
  local function lean(o) local up, down = 0, 0; o.frame = function() local v = readFloat(PLAYER + 0x1850); up, down = math.min(up, v), math.max(down, v) end; dash(o); return up, down end
  pile_on("medium", "medium"); pile_settings()
  local up, down = lean({ slow = 0.6 }); assert(up < -30 and up >= -45, up); assert(down > 30 and down <= 45, down)
  up, down = lean({ slow = 0.6, ceiling = 20, stop = 9 }); assert(up > -35, "along a ceiling he is level: " .. up)
  records[50].Active = false; until_roll("homing", 7); list(11, { enemy(E1, "uEm001", 900, 900, 9) }); up, down = lean({}); assert(up < -20 and down < 1, up .. " " .. down)
  dash({ frame = function(n) if n == 9 then assert(readFloat(PLAYER + 0x1850) < -10); list(11, {}) elseif n == 13 then assert(readFloat(PLAYER + 0x1850) == 0, "the enemy is gone") end end })
  list(11, {}); until_roll("swift", 7); up, down = lean({}); assert(up == 0 and down == 0)
end)
test("Pile Driver Rocket: slow first, then twice as fast, and it takes longer", function()
  start(5); until_roll("rocket", 7); pile_settings(); mem[PLAYER + 8] = 3; wr(PLAYER + 0x2E98, "<f", 1)
  list(13, { shot(S1, "uShellPlWe002", 0, 0, 0) }); run(0.05); near(select(2, set()), 7.5); near(set(), 21)
  wr(PLAYER + 0x2E98, "<f", 12); run(0.05); near(select(2, set()), 100); list(13, {}); run(0.05); near(select(2, set()), 50); near(set(), 14)
end)
test("Pile Driver: settings that are not the known ones are never changed", function()
  start(5); until_roll("swift", 7); pile_settings(); wr(SET + 0x1C, "<f", 0); list(13, { shot(S1, "uShellPlWe002", 0, 0, 0) }); run(0.1); near(select(2, set()), 50)
end)
test("Pile Driver Giant: a huge shockwave, the pile itself stays as it is", function()
  start(5); until_roll("giant", 7); local boom = shot(S2, "uShellPlWe002_Bom", 1, 0, 0); wr(boom + 0x1694, "<i4", 2); wr(boom + 0x1690, "<f", 100)
  list(13, { shot(S1, "uShellPlWe002", 0, 0, 0), boom }); run(0.1)
  near(readFloat(S1 + 0x70), 1); near(readFloat(boom + 0x70), 4); near(readFloat(boom + 0x1690), 400)
end)
test("Pile Driver Rapid: nothing waits for the rebound, and the game's own code comes back", function()
  start(5); until_roll("rapid", 7); run(0.05); assert(jump(0x264D20) == "out"); until_roll("normal", 0); run(0.05); assert(jump(0x264D20) == "game")
  until_roll("rapid", 7); run(0.05); assert(jump(0x264D20) == "out"); records[21].Active = false; assert(jump(0x264D20) == "game")
end)

-- ---- Scramble Thunder: the flash flies, the sparks start where it lands ----------------------------------
local function sorted(l) local a = {}; for i, x in ipairs(l) do a[i] = math.floor(angle(x) + 0.5) % 360 end; table.sort(a); return table.concat(a, " ") end
local function pose(f) q(PLAYER + 0x13E8, f == 0 and 0 or GAME + f) end
test("Thunder Rapid: presses count during the pose, but not while he does something else", function()
  start(5); until_roll("rapid", 4); run(0.05); assert(jump(0x26C3B9) == "game"); pose(0x265670); run(0.05); assert(jump(0x26C3B9) == "out")
  pose(0x80CAC); run(0.05); assert(jump(0x26C3B9) == "game"); pose(0x265670); until_roll("normal", 4); run(0.05); assert(jump(0x26C3B9) == "game")
  until_roll("rapid", 7); run(0.05); assert(jump(0x26C3B9) == "game")
  until_roll("rapid", 4); run(0.05); assert(jump(0x26C3B9) == "out"); records[21].Active = false; assert(jump(0x26C3B9) == "game")
end)
local function thunder(trait, air, left)
  list(13, {}); list(11, {}); start(5); until_roll(trait, 4); run(0.1); wr(PLAYER + 0x1844, "<i4", left and -1 or 1)
  if air then frame = function() writeFloat(PLAYER + 0x54, readFloat(PLAYER + 0x54) + 9) end; run(0.1) end
  return shot(S1, "uShellPlWe004", 0, 1, 50)
end
test("Thunder: the flash starts over his head only for traits that need its way, and the game's own code comes back", function()
  start(5); for _, t in ipairs({ "homing", "wave", "boomerang", "meteor", "triple", "gemini", "nova" }) do
    until_roll(t, 4); run(0.05); assert(jump(0x26FF4A) == "out" and jump(0x2700C2) == "out", t)
    until_roll("normal", 4); run(0.05); assert(jump(0x26FF4A) == "game" and jump(0x2700C2) == "game", t)
  end
  until_roll("nova", 0); run(0.05); assert(jump(0x26FF4A) == "game")
  until_roll("nova", 4); run(0.05); records[21].Active = false; assert(jump(0x26FF4A) == "game" and jump(0x2700C2) == "game")
end)
test("Thunder Homing: the flash flies to the enemy at once, the sparks are left alone; without an enemy it goes down", function()
  local f = thunder("homing"); list(11, { enemy(E1, "uEm001", 100, 900, 9) }); list(13, { f, shot(S2, "uShellPlWe004_01", 1, 0, 30) }); run(0.03)
  near(angle(f), 90, 1); near(angle(S2), 0); near(readFloat(S2 + 0x1430), 30)
  list(11, {}); list(13, {}); run(0.05); list(13, { shot(S3, "uShellPlWe004", 0, 1, 50) }); run(0.03); near(angle(S3), -90, 1)
end)
test("Thunder Wave: the flash swings forward, up first, to both sides", function()
  local f = thunder("wave"); list(13, { f }); run(0.03); assert(angle(f) > 30 and angle(f) < 70, angle(f)); run(0.22); assert(angle(f) < -30, angle(f))
  f = thunder("wave", false, true); list(13, { f }); run(0.03); assert(angle(f) > 110 and angle(f) < 150, angle(f))
end)
test("Thunder Boomerang: the flash comes back and then lands at Mega Man", function()
  local f = thunder("boomerang"); list(13, { f }); wr(f + 0x50, "<f", 900); wr(f + 0x54, "<f", 260); run(0.1); near(angle(f), 0, 1)
  for _ = 1, 20 do run(0.02); assert(angle(f) >= -0.01 or angle(f) < -150, "it turns over the top, below is the floor: " .. angle(f)) end
  run(0.3); near(math.abs(angle(f)), 180, 10)
  wr(f + 0x50, "<f", 60); wr(f + 0x54, "<f", 110); run(0.05); near(angle(f), -90, 1)
end)
test("Thunder Triple and Gemini: the flashes go down next to each other", function()
  thunder("triple"); list(13, { S1, shot(S2, "uShellPlWe004", 0, 1, 50), shot(S3, "uShellPlWe004", 0, 1, 50) }); run(0.05)
  assert(sorted({ S1, S2, S3 }) == "220 270 320", sorted({ S1, S2, S3 }))
  thunder("gemini"); list(13, { S1, shot(S2, "uShellPlWe004", 0, 1, 50) }); run(0.05)
  near(readFloat(S1 + 0x50), 100); near(readFloat(S2 + 0x50), 100)                        -- never put into a wall beside him: they fly there
  assert(sorted({ S1, S2 }) == "225 315", sorted({ S1, S2 }))
  wr(S1 + 0x50, "<f", readFloat(S1 + 0x1420) > 0 and 205 or -5); wr(S2 + 0x50, "<f", 150); run(0.03); near(angle(S1), -90, 1); assert(math.abs(math.cos(math.rad(angle(S2)))) > 0.5)
end)
test("Thunder Nova: the upper half from the ground, all around in the air, on both sides the same", function()
  local function go(air, left) thunder("nova", air, left); local l = {}; for i = 1, 6 do l[i] = shot(0x68000000 + i * 0x10000, "uShellPlWe004", 0, 1, 50) end; list(13, l); run(0.05); frame = nil; return sorted(l) end
  assert(go() == "0 36 72 108 144 180"); assert(go(false, true) == "0 36 72 108 144 180"); assert(go(true) == "0 60 120 180 240 300")
  thunder("nova", true); frame = nil; pose(0x265670); run(0.15); local l = {}                 -- the pose holds him still in the air
  for i = 1, 6 do l[i] = shot(0x68000000 + i * 0x10000, "uShellPlWe004", 0, 1, 50) end; list(13, l); run(0.05); assert(sorted(l) == "0 60 120 180 240 300", sorted(l)); pose(0)
end)
test("Block Dropper Nova: the blocks start in the air, so they go all around also when he stands", function()
  start(5); until_roll("nova", 1); run(0.2); local l = {}; for i = 1, 24 do l[i] = shot(0x68000000 + i * 0x10000, "uShellPlWe000", 0, -1, 0) end; list(13, l); run(0.05)
  local n = {}; for _, a in ipairs(l) do local d = math.floor(angle(a) + 0.5) % 360; n[d] = (n[d] or 0) + 1 end
  for d = 30, 330, 60 do assert(n[d] == 4, d) end
end)
test("Block Dropper Nova: blocks far above the screen end soon, else the next press has to wait for them", function()
  start(5); until_roll("nova", 1); run(0.2); local l = {}; for i = 1, 24 do l[i] = shot(0x68000000 + i * 0x10000, "uShellPlWe000", 0, -1, 0) end; list(13, l); run(0.05)
  wr(l[1] + 0x54, "<f", 1700); wr(l[2] + 0x54, "<f", 900); run(0.05); assert(readFloat(l[1] + 0x1404) <= 1); near(readFloat(l[2] + 0x1404), 300)
  list(13, {}); until_roll("normal", 1); local b = shot(S1, "uShellPlWe000", 0, -1, 0); list(13, { b }); run(0.05); wr(b + 0x54, "<f", 1700); run(0.05); near(readFloat(b + 0x1404), 300)
end)
test("Thunder Meteor: the flash falls onto the enemy; Torch Meteor: the fires fall straight down onto it", function()
  local f = thunder("meteor"); list(11, { enemy(E1, "uEm001", 800, 60, 9) }); list(13, { f }); run(0.03); local x, y = pos(f); near(x, 800, 1); near(y, 510, 1); near(angle(f), -90, 1)
  until_roll("meteor", 6); list(13, { shot(S4, "uShellPlWe006", 1, 0, 30) }); run(0.03); x, y = pos(S4); near(x, 800, 1); near(y, 510, 1)
  local fire = shot(S5, "uShellPlWe006_Sub", 30, -35, 0); wr(fire + 0x50, "<f", 800); wr(fire + 0x54, "<f", 500); list(14, { fire }); run(0.03)
  near(readFloat(fire + 0x1420), 0); near(readFloat(fire + 0x1424), -46.1, 0.1)
end)
test("Torch Meteor with Power Gear: the three streams of the game become columns left of, on and right of the enemy", function()
  for _, way in ipairs({ 1, -1 }) do
    start(5); until_roll("meteor", 6); list(11, { enemy(E1, "uEm001", 800 * way, 60, 9) }); list(13, { shot(S4, "uShellPlWe006", way, 0, 30) }); run(0.03)
    local l = {}
    for i, d in ipairs({ { 9, -45 }, { 30, -35 }, { 45, -10 } }) do
      l[i] = shot(0x68000000 + i * 0x10000, "uShellPlWe006_Sub", d[1] * way, d[2], 0); wr(l[i] + 0x50, "<f", 800 * way); wr(l[i] + 0x54, "<f", 500)
    end
    list(14, l); run(0.1)                                      -- several ticks: moved only once
    for i, a in ipairs(l) do local x, y = pos(a); near(x, (800 + (i - 2) * 250) * way, 1); near(y, 500, 1); near(readFloat(a + 0x1420), 0); assert(readFloat(a + 0x1424) < -40) end
    list(13, {}); list(14, {}); run(0.1)
  end
end)
test("Thunder Mine, Swift and Rocket work on the sparks, not on the flash", function()
  local f = thunder("mine"); wr(f + 0x1430, "<f", 50); list(13, { f, shot(S2, "uShellPlWe004_01", 1, 0, 30) }); run(0.5); near(readFloat(f + 0x1430), 50); near(readFloat(S2 + 0x1430), 3.6)
end)

-- ---- weapon after a new life, Rush ----------------------------------------------------------------
local function slot() return readInteger(PLAYER + 0x341C) end
test("after a death Mega Man gets the rolled weapon back when he can be controlled again", function()
  start(5); until_roll(nil, 3); wr(PLAYER + 0x183C, "<i4", 0); mem[PLAYER + 0x2A10] = 0; run(0.2)
  wr(PLAYER + 0x183C, "<i4", 28); wr(PLAYER + 0x341C, "<I4", 0); run(0.3); assert(slot() == 0, "too early")
  mem[PLAYER + 0x2A10] = 1; run(0.2); assert(slot() == state().slot and slot() == 3, slot())
end)
test("a new stage starts with the rolled weapon", function()
  start(5); until_roll(nil, 6); list(9, {}); run(1); wr(PLAYER + 0x341C, "<I4", 0); mem[PLAYER + 0x2A10] = 0; list(9, { PLAYER }); run(1)
  mem[PLAYER + 0x2A10] = 1; run(0.2); assert(slot() == 6, slot())
end)
test("a weapon the player picked is left alone between rolls, also after a boss intro", function()
  start(5); until_roll(nil, 3); wr(PLAYER + 0x341C, "<I4", 2); run(0.3); mem[PLAYER + 0x2A10] = 0; run(1); mem[PLAYER + 0x2A10] = 1; run(0.3)
  assert(slot() == 2, slot())
end)
test("Rush keeps the weapon and a second call brings him at once while the table is on, and the game's own code comes back", function()
  start(1); assert(rush_is(true)); records[21].Active = false; assert(rush_is(false))
end)
test("Rapid lets Chain Blast throw several big bombs, and the game's own code comes back", function()
  local at, code = GAME + 0x26C2A4, { 0x0F, 0x84, 0x4F, 0xFE, 0xFF, 0xFF }
  local function is(v) for i, b in ipairs(code) do if mem[at + i - 1] ~= (v or b) then return false end end; return true end
  writeBytes(at, table.unpack(code)); start(5); until_roll("rapid", 3); run(0.05); assert(is(0x90)); until_roll("normal", 0); run(0.05); assert(is())
  until_roll("rapid", 3); run(0.05); assert(is(0x90)); records[21].Active = false; assert(is())
end)
test("Rush: code that is not the known one is never written to", function()
  mem[GAME + 0x24AFAE] = 0x74; start(1); assert(mem[GAME + 0x24AFAE] == 0x74 and mem[GAME + 0x24AFAF] == 0x3B)
  assert(mem[GAME + 0x26B873] == 0x0F and mem[GAME + 0x24AF0C] == 0x75, "only all together")
  records[21].Active = false; assert(mem[GAME + 0x24AFAE] == 0x74)
end)
test("Rush: a table that was closed while on is put right by the next one", function()
  start(1); timers, records = {}, {}; load_script(); start(1); assert(rush_is(true)); records[21].Active = false; assert(rush_is(false))
end)
test("Rush: also when only one of the new places is not the known one, nothing is written", function()
  mem[GAME + 0x247E5C + 2] = 0x03; start(1); assert(mem[GAME + 0x247E37] == 0x74 and mem[GAME + 0x26B873] == 0x0F and mem[GAME + 0x247E5C + 6] == 1)
end)
-- Rush waits (state 3) right beside Mega Man: the game itself changes Coil and Jet on the spot, faster than a new Rush comes down
test("Rush: beside Mega Man the game's own quick change stays, everywhere else a new Rush comes at once", function()
  local RUSH_OBJ = 0x70030000
  local function own(x, y, state, name)               -- is the game's own jump there?
    object(RUSH_OBJ, name or "uPl200", 1000 + x, 500 + y); mem[RUSH_OBJ + 8] = state; list(10, { RUSH_OBJ }); run(0.05)
    local a, b = mem[GAME + 0x247E37], mem[GAME + 0x247E38]; assert(a == 0x74 and b == 0x31 or a == 0x90 and b == 0x90); return a == 0x74
  end
  start(1); wr(PLAYER + 0x50, "<f", 1000); wr(PLAYER + 0x54, "<f", 500)
  assert(own(64, 0, 3)); assert(own(-64, 64, 3))
  assert(not own(700, 0, 3)); assert(not own(0, 700, 3))              -- far away
  for _, st in ipairs({ 1, 4, 5, 6 }) do assert(not own(64, 0, st)) end -- comes down, used, leaves
  assert(own(64, 0, 3)); assert(not own(64, 0, 3, "uPl202"))           -- Beat
  assert(own(64, 0, 3)); list(10, {}); run(0.05); assert(rush_is(true)) -- gone
  assert(own(64, 0, 3)); records[21].Active = false; assert(rush_is(false)); run(0.1); assert(rush_is(false))
end)
test("Rush: the quick change does not touch code that is not the known one", function()
  mem[GAME + 0x24AFAE] = 0x74; start(1); wr(PLAYER + 0x50, "<f", 1000); wr(PLAYER + 0x54, "<f", 500)
  object(0x70030000, "uPl200", 1000, 500); mem[0x70030000 + 8] = 4; list(10, { 0x70030000 }); run(0.05); assert(mem[GAME + 0x247E37] == 0x74)
end)
-- Lua allows 200 local variables in the main part of a script; with more of them Cheat Engine does not load the table
test("there is room for at least 10 more local variables", function()
  local f = RM11_OPEN("lua/rm11.lua", "rb"); local text = f:read("a"); f:close()
  assert(load(text .. ("\nlocal zz = 1"):rep(10)))
end)
test("the seed is shown", function()
  start(4321); assert(records[48].Description:find("4321", 1, true), records[48].Description)
end)
test("without a typed seed there is a seed, and typing it repeats the run", function()
  start(); local seed = tonumber(records[48].Description:match("%d+")); assert(seed)
  local a = {}; for i = 1, 100 do run(1, 0.1); local s = state(); a[i] = s.slot .. s.trait .. s.gear end
  assert(history(seed, 100) == table.concat(a, ","))
end)
test("a cancelled or bad seed is ignored", function()
  local r = getAddressList().getMemoryRecordByID(48)
  typed = nil; r.Active = true; typed = "abc"; r.Active = false; r.Active = true
  start(); run(1); assert(state().slot)
end)
test("traits only appear on weapons where they work; about 30% of those rolls have none, 5% are Legendary", function()
  start(5); local with, without, seen, last = 0, 0, {}, nil; local both, pair_slots = 0, {}
  local ok = { giant = "01234567", wild = "012356", swift = "01234567", homing = "01234567", heavy = "012345678", rapid = "012345678",
    wave = "01234567", boomerang = "012456", grow = "0123456", triple = "023456", knockback = "012345678", rocket = "0234567", mine = "012456",
    meteor = "023456", gemini = "023456", nova = "0123456" }
  for _ = 1, 9000 do
    run(5, 0.5); local s = state(); local id = records[21].Description
    if s.trait:find("+", 1, true) then
      local a, b = s.trait:match("^(%w+)%+(%w+)$"); assert(a ~= b)
      for _, x in ipairs({ a, b }) do assert(ok[x]:find(s.slot, 1, true), x .. " on slot " .. s.slot) end
      for _, set in ipairs({ " wild swift homing wave boomerang rocket mine meteor ", " triple gemini nova ", " giant grow " }) do
        assert(not (set:find(" " .. a .. " ", 1, true) and set:find(" " .. b .. " ", 1, true)), s.trait)
      end
      assert(not (s.trait:find("wild") and (s.trait:find("triple") or s.trait:find("gemini") or s.trait:find("nova"))), s.trait)
      assert(not (s.trait:find("rapid") and s.trait:find("nova")), s.trait)
      if id ~= last then both = both + 1 end; pair_slots[s.slot] = true
      assert(id:find("Legendary", 1, true), id)
    elseif s.trait ~= "normal" then
      assert(ok[s.trait] and ok[s.trait]:find(s.slot, 1, true), s.trait .. " on slot " .. s.slot); seen[s.trait .. s.slot] = true
    end
    if id ~= last then if s.trait == "normal" then without = without + 1 else with = with + 1 end end
    last = id
  end
  for tr, slots in pairs(ok) do for c in slots:gmatch(".") do assert(seen[tr .. c], tr .. " never came on slot " .. c) end end
  near(without / (with + without), 0.30, 0.03); near(both / (with + without), 0.05, 0.015)
  for slot = 0, 8 do assert(pair_slots[slot], "no Legendary on slot " .. slot) end
end)
test("the table line shows the trait", function()
  start(5); until_roll("giant", 0); assert(records[21].Description:find("Giant Mega Buster", 1, true), records[21].Description)
end)

-- ---- traits on shots ---------------------------------------------------------------------------
test("Giant doubles a new shot once, and keeps it", function()
  start(5); until_roll("giant", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.5)
  near(readFloat(S1 + 0x70), 2); near(readFloat(S1 + 0x74), 2); near(readFloat(S1 + 0x78), 2)
end)
test("Giant is added on top of the Buster Plus Chip size", function()
  start(5); until_roll("giant", 0); shot(S1, "uShellPlBuster"); for i = 0, 2 do wr(S1 + 0x70 + 4 * i, "<f", 1.5) end
  list(13, { S1 }); run(0.3); near(readFloat(S1 + 0x70), 3)
end)
test("Giant doubles a round hit area, also when the game sets it later, and only once", function()
  start(5); until_roll("giant", 0); shot(S1, "uShellPlBuster"); wr(S1 + 0x1694, "<i4", 2); wr(S1 + 0x1690, "<f", 20)
  list(13, { S1 }); run(0.3); near(readFloat(S1 + 0x1690), 40); wr(S1 + 0x1690, "<f", 70); run(0.3); near(readFloat(S1 + 0x1690), 140)
end)
-- Blazing Torch: a fireball (list 13), then a dive of several fires in list 14 that do the hitting
local function fire(a, x) shot(a, "uShellPlWe006_Sub", 0.6, -0.7, 60); wr(a + 0x50, "<f", x or 100); wr(a + 0x1694, "<i4", 2); wr(a + 0x1690, "<f", 80); return a end
local function torch(trait)
  start(5); until_roll(trait, 6); shot(S1, "uShellPlWe006"); wr(S1 + 0x1694, "<i4", 2); wr(S1 + 0x1690, "<f", 80); list(13, { S1 }); run(0.45)
end
test("Giant also doubles the fires of the Blazing Torch dive", function()
  torch("giant"); list(14, { fire(S2), fire(S3) }); run(0.3)
  for _, a in ipairs({ S1, S2, S3 }) do near(readFloat(a + 0x70), 2); near(readFloat(a + 0x78), 2); near(readFloat(a + 0x1690), 160) end
end)
test("the fires of the dive keep the trait of their fireball when a new roll comes in between", function()
  torch("giant"); until_roll("normal", 0); list(14, { fire(S2) }); run(0.1); near(readFloat(S2 + 0x70), 2)
  list(13, {}); list(14, {}); run(0.1); until_roll("normal", 6); shot(S1, "uShellPlWe006"); list(13, { S1 }); run(0.1)
  until_roll("giant", 0); list(14, { fire(S3) }); run(0.1); near(readFloat(S3 + 0x70), 1)
end)
test("Growing: the fires of the dive go on from the size of the fireball", function()
  torch("grow"); list(14, { fire(S2) }); run(0.05); near(readFloat(S2 + 0x70), readFloat(S1 + 0x70), 0.05); assert(readFloat(S2 + 0x70) > 1.3)
  near(readFloat(S2 + 0x1690), 80 * readFloat(S2 + 0x70), 2)
end)
local function way(a) return readFloat(a + 0x1420), readFloat(a + 0x1424) end
local function dive(trait, ...)                      -- the fireball at 100, 100 and its fires; the game gives them 30, -35
  list(13, {}); list(14, {}); list(11, {}); torch(trait); local l = { ... }
  for i, a in ipairs(l) do fire(a, 130); wr(a + 0x54, "<f", 65); wr(a + 0x1420, "<f", 30); wr(a + 0x1424, "<f", -35); wr(a + 0x1430, "<f", 0) end
  list(14, l)
end
test("Homing: every fire of the dive flies to the enemy, the fireball stays as it is", function()
  torch("homing"); near(readFloat(S1 + 0x1430), 44.8, 0.1); dive("homing", S2, S3); list(11, { enemy(E1, "uEm001", 130, 900, 5) }); run(0.4)
  for _, a in ipairs({ S2, S3 }) do near(angle(a), 90, 1); local x, y = way(a); near(math.sqrt(x * x + y * y), 46.1 * 0.75, 0.5) end
end)
test("Swift, Rocket and Mine change the speed of the dive", function()
  dive("swift", S2); run(0.05); local x, y = way(S2); near(x, 48, 0.1); near(y, -56, 0.1)
  dive("rocket", S2); run(0.2); x = way(S2); assert(x < 3, x); run(0.5); x, y = way(S2); near(x, 75, 0.5); near(y, -87.5, 0.5)
  dive("mine", S2); run(0.1); x = way(S2); near(x, 30, 0.1); run(0.1); x = way(S2); near(x, 3.6, 0.1)
end)
test("Wild: the whole dive of one fireball takes the same new way", function()
  dive("wild", S2, S3); run(0.1); local d = angle(S2) - math.deg(math.atan(-35, 30)); assert(math.abs(d) > 7 and math.abs(d) < 26, d); near(angle(S3), angle(S2), 0.1)
end)
test("Wave and Boomerang work on the dive", function()
  dive("wave", S2); local lo, hi = 999, -999; for _ = 1, 40 do run(0.02); lo, hi = math.min(lo, angle(S2)), math.max(hi, angle(S2)) end; assert(hi - lo > 90, hi - lo)
  dive("boomerang", S2); wr(S2 + 0x50, "<f", 900); run(0.2); assert(way(S2) > 0); run(0.5); assert(way(S2) < 0)
end)
test("Triple: each dive keeps the angle of its own fireball", function()
  list(13, {}); list(14, {}); start(5); until_roll("triple", 6)
  local b = { S1, S4, S5 }; for i, a in ipairs(b) do shot(a, "uShellPlWe006"); wr(a + 0x50, "<f", 100 + 200 * i) end; list(13, b); run(0.1)
  local f = { S2, S3, S6 }; for i, a in ipairs(f) do fire(a, 130 + 200 * i); wr(a + 0x54, "<f", 65); wr(a + 0x1420, "<f", 30); wr(a + 0x1424, "<f", -35) end; list(14, f); run(0.05)
  local base = math.deg(math.atan(-35, 30)); near(angle(S2), base, 0.1); near(angle(S3), base + 12, 0.1); near(angle(S6), base - 12, 0.1)
end)
-- The game turns the dive around when the fireball flies backwards; the fan must not be mixed up by that.
test("Nova: the dives go out like the fireballs, one every 36 degrees on the ground", function()
  list(13, {}); list(14, {}); start(5); until_roll("nova", 6); run(0.3)
  local balls, fires = {}, {}
  for i = 1, 6 do balls[i] = shot(0x68000000 + i * 0x10000, "uShellPlWe006", 15, 30); wr(balls[i] + 0x50, "<f", 1000 * i) end; list(13, balls); run(0.1)
  for i = 1, 6 do
    local f = fire(0x69000000 + i * 0x10000, 1000 * i + 30); fires[i] = f; wr(f + 0x54, "<f", 65)
    wr(f + 0x1420, "<f", readFloat(balls[i] + 0x1420) < 0 and -30 or 30); wr(f + 0x1424, "<f", -35)
  end
  list(14, fires); run(0.05); local base = math.deg(math.atan(-35, 30))
  for i = 1, 6 do near((angle(fires[i]) - base) % 360, 36 * (i - 1), 0.2) end
end)
test("a fire made where a fireball was a moment ago is a new one, and the other way round", function()
  dive("swift", S2); run(0.05); near((way(S2)), 48, 0.1)
  fire(S1, 130); wr(S1 + 0x1420, "<f", 30); wr(S1 + 0x1424, "<f", -35); wr(S1 + 0x1404, "<f", 1); list(13, {}); list(14, { S1, S2 }); run(0.05); near((way(S1)), 48, 0.1)
  shot(S2, "uShellPlBuster"); wr(S2 + 0x1404, "<f", 0.5); list(14, {}); list(13, { S2 }); until_roll("swift", 0)
  shot(S3, "uShellPlBuster"); list(13, { S2, S3 }); run(0.05); near(readFloat(S3 + 0x1430), 44.8 * 1.6, 0.1)
end)
test("a plain dive stays as the game made it", function()
  dive("giant", S2); list(11, { enemy(E1, "uEm001", 130, 900, 5) }); run(0.4); local x, y = way(S2); near(x, 30); near(y, -35)
end)
test("an explosion is never moved, not by Meteor and not by Gemini", function()
  start(5); until_roll("meteor", 3); list(11, { enemy(E1, "uEm001", 500, 300, 5) }); list(13, { shot(S1, "uShellPlWe007Bom") }); run(0.1); local x, y = pos(S1); near(x, 100); near(y, 100)
  list(13, {}); list(11, {}); until_roll("gemini", 3); list(13, { shot(S1, "uShellPlWe007Bom"), shot(S2, "uShellPlWe007Bom") }); run(0.1); x, y = pos(S1); near(y, 100); x, y = pos(S2); near(y, 100)
end)
test("the Acid Barrier itself stays where the game puts it", function()
  start(5); until_roll("swift", 2); list(13, { shot(S1, "uShellPlWe001") }); run(0.1); writeFloat(S1 + 0x50, 150); run(0.1); near((pos(S1)), 150)
end)
test("Heavy and Knockback also count for the dive after the fireball is gone", function()
  torch("heavy"); list(14, { fire(S2) }); run(0.05); list(13, {}); run(0.4); list(11, { enemy(E1, "uEm001", 100, 100, 40) }); run(0.05)
  wr(E1 + 0x183C, "<i4", 36); run(0.05); assert(readInteger(E1 + 0x183C) == 32, readInteger(E1 + 0x183C))
end)
test("Giant doubles the big Power Gear explosion of Chain Blast (400)", function()
  start(5); until_roll("giant", 3); shot(S1, "uShellPlWe007Bom"); wr(S1 + 0x1694, "<i4", 2); wr(S1 + 0x1690, "<f", 400); list(13, { S1 }); run(0.1)
  near(readFloat(S1 + 0x1690), 800); near(readFloat(S1 + 0x70), 2)
end)
-- The picture of an explosion is an effect of its own (list 21) with a copy of the size; +2B8 points to the explosion.
local function explosion(trait)
  list(13, {}); list(21, {}); start(5); until_roll(trait, 3); shot(S1, "uShellPlWe007Bom"); wr(S1 + 0x1694, "<i4", 2); wr(S1 + 0x1690, "<f", 400)
  for i = 0, 2 do wr(S1 + 0x70 + 4 * i, "<f", 4); end
  object(S2, "uAppStOverrideEffect"); for i = 0, 2 do wr(S2 + 0x70 + 4 * i, "<f", 4) end; wr(S2 + 0x2B8, "<i8", S1)
  list(13, { S1 }); list(21, { S2 })
end
test("the picture of an explosion gets the size of its explosion", function()
  explosion("giant"); run(0.05); near(readFloat(S1 + 0x70), 8); for i = 0, 2 do near(readFloat(S2 + 0x70 + 4 * i), 8) end
  explosion("grow"); run(0.3); assert(readFloat(S2 + 0x70) > 6); near(readFloat(S2 + 0x70), readFloat(S1 + 0x70))
end)
test("pictures of other objects and plain explosions stay as they are", function()
  explosion("giant"); wr(S2 + 0x2B8, "<i8", S3); run(0.05); near(readFloat(S2 + 0x70), 4)
  explosion("normal"); run(0.05); near(readFloat(S2 + 0x70), 4)
end)
test("Giant doubles a shot only once when its life is set a moment later", function()
  start(5); until_roll("giant", 3); shot(S1, "uShellPlWe007Bom"); wr(S1 + 0x1404, "<f", 0); list(13, { S1 }); run(0.03); near(readFloat(S1 + 0x70), 2)
  wr(S1 + 0x1404, "<f", 10); run(0.05); near(readFloat(S1 + 0x70), 2)
end)
test("Giant doubles a box hit area", function()
  start(5); until_roll("giant", 1); shot(S1, "uShellPlWe000")
  for i, v in ipairs({ -64, -60, -50, 0, 64, 60, 50 }) do wr(S1 + 0x166C + 4 * i, "<f", v) end
  list(13, { S1 }); run(0.3)
  for i, v in ipairs({ -128, -120, -100, 0, 128, 120, 100 }) do near(readFloat(S1 + 0x166C + 4 * i), v) end
end)
test("other traits leave the hit area alone", function()
  start(5); until_roll("swift", 0); shot(S1, "uShellPlBuster"); wr(S1 + 0x1694, "<i4", 2); wr(S1 + 0x1690, "<f", 20)
  list(13, { S1 }); run(0.3); near(readFloat(S1 + 0x1690), 20)
end)
test("a shot that was already flying is left alone", function()
  start(5); until_roll("normal", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.1)
  records[21].Active = false; writes = {}; records[21].Active = true; run(0.3)
  near(readFloat(S1 + 0x70), 1)
end)
test("shots of another weapon are left alone", function()
  start(5); until_roll("giant", 0); list(13, { shot(S1, "uShellPlWe004"), shot(S2, "uShellPlWe003") }); run(0.3)
  near(readFloat(S1 + 0x70), 1); near(readFloat(S2 + 0x70), 1)
end)
test("a reused shot address counts as a new shot", function()
  start(5); until_roll("giant", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.1)
  wr(S1 + 0x1404, "<f", 200); run(0.1); shot(S1, "uShellPlBuster"); run(0.1); near(readFloat(S1 + 0x70), 2)
end)
test("Swift makes a shot 1.6x faster, also if the game writes the speed again", function()
  start(5); until_roll("swift", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.1); near(readFloat(S1 + 0x1430), 44.8 * 1.6, 0.1)
  wr(S1 + 0x1430, "<f", 44.8); run(0.1); near(readFloat(S1 + 0x1430), 44.8 * 1.6, 0.1)
end)
test("Wild turns each shot by its own angle, once, at most 25 degrees", function()
  start(5); until_roll("wild", 5)
  list(13, { shot(S1, "uShellPlWe003"), shot(S2, "uShellPlWe003"), shot(S3, "uShellPlWe003") }); run(0.05)
  local a, b, c = angle(S1), angle(S2), angle(S3); assert(a ~= b and b ~= c)
  for _, x in ipairs({ a, b, c }) do assert(math.abs(x) <= 25.01, x) end
  near(math.sqrt(readFloat(S1 + 0x1420) ^ 2 + readFloat(S1 + 0x1424) ^ 2), 1); run(0.3); near(angle(S1), a)
end)
test("Homing turns toward the nearest living enemy, a bit at a time", function()
  start(5); until_roll("homing", 0)
  list(11, { enemy(E1, "uEm001", 100, 500, 5), enemy(E2, "uEm002", 100, 50, 0) })
  list(13, { shot(S1, "uShellPlBuster") }); run(0.05); local a = angle(S1); assert(a > 0 and a < 45, a)
  run(0.6); near(angle(S1), 90, 8)
end)
-- moves the shot like the game does; returns the smallest distance to the enemy
local function fly(ex, ey, sec, name)
  list(11, { enemy(E1, "uEm001", ex, ey, 5) }); list(13, { shot(S1, name or "uShellPlBuster") })
  local best = 1e9
  frame = function()
    local x, y, v = readFloat(S1 + 0x50), readFloat(S1 + 0x54), readFloat(S1 + 0x1430)
    x, y = x + v * readFloat(S1 + 0x1420), y + v * readFloat(S1 + 0x1424)
    wr(S1 + 0x50, "<f", x); wr(S1 + 0x54, "<f", y); wr(S1 + 0x1404, "<f", readFloat(S1 + 0x1404) - 1)
    best = math.min(best, math.sqrt((x - ex) ^ 2 + (y - ey) ^ 2))
  end
  run(sec); frame = nil
  return best
end
test("Homing reaches enemies above and in front", function()
  start(5); until_roll("homing", 0)
  for _, e in ipairs({ { 1000, 400 }, { 700, 500 }, { 900, -200 }, { 1500, 800 } }) do
    local d = fly(100 + e[1], 100 + e[2], 1); assert(d < 60, e[1] .. "," .. e[2] .. " missed by " .. d)
    list(13, {}); run(0.1); until_roll("homing", 0)
  end
end)
test("Homing gives up after one second, so a shot can not circle forever", function()
  start(5); until_roll("homing", 0); fly(100, 200, 1.1); local a = angle(S1); wr(E1 + 0x54, "<f", -900); run(0.5); near(angle(S1), a)
end)
test("Wild always turns a shot enough to see it", function()
  start(5); until_roll("wild", 0)
  local function wild() return records[21].Description:find("^\"Wild Mega") end
  local n = 0
  while n < 200 do
    if not wild() then until_roll("wild", 0) end
    list(13, {}); run(0.02); local before = wild(); list(13, { shot(S1, "uShellPlBuster") }); run(0.04)
    if before and wild() then
      local a = math.abs(angle(S1)); assert(a >= 7.99 and a <= 25.01, a); n = n + 1
    end
  end
end)
test("Homing without an enemy flies straight", function()
  start(5); until_roll("homing", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.3); near(angle(S1), 0)
end)
test("Homing ignores enemies far off the screen", function()
  start(5); until_roll("homing", 0); list(11, { enemy(E1, "uEm001", 100, 9000, 5) })
  list(13, { shot(S1, "uShellPlBuster") }); run(0.3); near(angle(S1), 0)
end)
-- how far a homing shot turned; the enemies are e, the screen is in the middle of cx, cy
local function homed(e, cx, cy, parts, tr)
  start(5); list(13, {}); run(0.1); until_roll(tr or "homing", 0); list(25, cx and { object(0x70020000, "uFreeCamera", cx, cy) } or {})
  list(11, e); list(12, parts or {}); list(13, { shot(S1, "uShellPlBuster") }); run(0.4); return angle(S1)
end
test("Homing aims only at enemies on the screen", function()
  near(homed({ enemy(E1, "uEm001", 100, 1000, 5) }, 0, 0), 0)              -- above the screen
  near(homed({ enemy(E1, "uEm001", -1700, 100, 5) }, 0, 0), 0)             -- left of it
  near(homed({ enemy(E1, "uEm001", 100, 1000, 5) }, 0, 500), 90, 8)        -- the same place, now on the screen
  near(homed({ enemy(E1, "uEm001", 100, 1000, 5), enemy(E2, "uEm001", 100, -700, 5) }, 0, 0), -90, 8)
end)
test("Homing without a known screen still aims at near enemies", function() near(homed({ enemy(E1, "uEm001", 100, 1000, 5) }), 90, 8) end)
-- Blast Man's mid boss: uEm051 stands invisible in the middle of the room, the trains uEm051Ride are in another list
test("Homing aims at the eye of the Yellow Devil and the core of the giant Block Man, not at their feet", function()
  near(homed({ enemy(E1, "uEm900", 600, 100 - 390, 56) }), 0, 3)
  local function block_man(y, form) local e = enemy(E1, "uEm800", 600, y, 56); wr(e + 0x2E40, "<f", form); return e end
  near(homed({ block_man(100 - 600, 1.4) }), 0, 3); near(homed({ block_man(100, 1) }), 0, 3)
end)
test("Homing aims at the trains of Blast Man's mid boss, not at the middle of the room", function()
  near(homed({ enemy(E1, "uEm051", 100, 300, 40) }, 0, 0), 0)
  near(homed({ enemy(E1, "uEm051", 100, 300, 40) }, 0, 0, { enemy(E2, "uEm051Ride", 100, -500, 40) }), -90, 8)
  near(homed({}, 0, 0, { enemy(E2, "uEm051Ride", 100, -500, 0) }), 0)      -- defeated
  near(homed({}, 0, 0, { enemy(E2, "uEm999Thing", 100, -500, 40) }), 0)    -- other objects of that list are no targets
end)
test("a shot keeps its trait after the next roll", function()
  start(5); until_roll("swift", 0); shot(S1, "uShellPlBuster"); list(13, { S1 }); run(0.05); until_roll("normal", 0)
  wr(S1 + 0x1430, "<f", 44.8); run(0.1); near(readFloat(S1 + 0x1430), 44.8 * 1.6, 0.1)
end)
test("broken lists during loading do no harm", function()
  start(5); until_roll("giant", 0); q(MGR + 0x20 + 0x30 * 13, 0x123456); q(MGR + 0x28 + 0x30 * 13, 0x99); run(0.2)
  shot(S1, "uShellPlBuster"); shot(S2, "uShellPlBuster"); q(S1 + 0x18, S2); q(S2 + 0x18, S1)   -- a loop
  q(MGR + 0x20 + 0x30 * 13, S1); run(0.2); q(MGR + 0x20 + 0x30 * 13, 0); run(0.1)
  q(GAME + 0xC3EFA8, 0); run(0.2)
end)
test("turning the table off stops all shot changes", function()
  start(5); until_roll("giant", 0); records[21].Active = false; list(13, { shot(S1, "uShellPlBuster") }); run(0.3)
  near(readFloat(S1 + 0x70), 1); assert(state().text:find('"active":false', 1, true))
end)

-- ---- traits of the third round ------------------------------------------------------------------
test("Heavy doubles the damage of a hit, but leaves the last point to the game", function()
  start(5); until_roll("heavy", 0)
  list(11, { enemy(E1, "uEm001", 0, 0, 20), enemy(E2, "uEm002", 0, 0, 3) }); list(13, { shot(S1, "uShellPlBuster") }); run(0.1)
  wr(E1 + 0x183C, "<i4", 16); wr(E2 + 0x183C, "<i4", 1); run(0.1)
  assert(readInteger(E1 + 0x183C, true) == 12, readInteger(E1 + 0x183C, true)); assert(readInteger(E2 + 0x183C, true) == 1)
  run(0.5); assert(readInteger(E1 + 0x183C, true) == 12)
  wr(E1 + 0x183C, "<i4", 0); run(0.1); assert(readInteger(E1 + 0x183C, true) == 0, "a dead enemy was changed")
end)
test("Heavy ignores a new enemy at an old address and HP that goes up", function()
  start(5); until_roll("heavy", 0); list(13, { shot(S1, "uShellPlBuster") })
  list(11, { enemy(E1, "uEm800", 0, 0, 30) }); run(0.1); wr(E1 + 0x183C, "<i4", 56); run(0.1); assert(readInteger(E1 + 0x183C, true) == 56)
  list(11, {}); run(0.1); list(11, { enemy(E1, "uEm001", 0, 0, 2) }); run(0.1); assert(readInteger(E1 + 0x183C, true) == 2)
end)
test("damage without a Heavy shot around stays as it is", function()
  start(5); until_roll("heavy", 0); list(11, { enemy(E1, "uEm001", 0, 0, 20) }); run(1); wr(E1 + 0x183C, "<i4", 16); run(0.1)
  assert(readInteger(E1 + 0x183C, true) == 16)
end)
local PARAM = 0x71000000
test("Rapid removes the wait and the shot limit, and gives both back", function()
  for w = 1, 8 do zero(PARAM + w * 0x100, 0x40); q(PLAYER + 0x35F0 + 8 * w, PARAM + w * 0x100); wr(PARAM + w * 0x100 + 0xC, "<i4", 3) end
  for slot, w in ipairs({ 1, 2, 8, 5, 4, 7, 3, 6 }) do wr(PLAYER + 0x3550 + 4 * slot, "<i4", w) end
  start(5); until_roll("rapid", 5); wr(PLAYER + 0x3580 + 4 * 4, "<f", 20); run(0.05)
  assert(readInteger(PARAM + 0x40C) == 40); near(readFloat(PLAYER + 0x3580 + 4 * 4), 0)
  run(0.5); assert(readInteger(PARAM + 0x40C) == 40)
  until_roll("normal", 0); run(0.05); assert(readInteger(PARAM + 0x40C) == 3)
  until_roll("rapid", 5); run(0.05); records[21].Active = false; assert(readInteger(PARAM + 0x40C) == 3)
end)
test("Rapid does not write to settings that are gone", function()
  zero(PARAM, 0x40); q(PLAYER + 0x35F0 + 8 * 4, PARAM); wr(PARAM + 0xC, "<i4", 3); wr(PLAYER + 0x3550 + 4 * 5, "<i4", 4)
  start(5); until_roll("rapid", 5); run(0.05); assert(readInteger(PARAM + 0xC) == 40)
  list(9, {}); wr(PARAM + 0xC, "<i4", 77); run(1); assert(readInteger(PARAM + 0xC) == 77)
end)
test("Rapid puts the limit back in the next stage when the stage was left while it was on", function()
  zero(PARAM, 0x40); q(PLAYER + 0x35F0 + 8 * 4, PARAM); wr(PARAM + 0xC, "<i4", 3); wr(PLAYER + 0x3550 + 4 * 5, "<i4", 4)
  start(5); until_roll("rapid", 5); run(0.05); assert(readInteger(PARAM + 0xC) == 40)
  list(9, {}); run(1); list(9, { PLAYER }); run(0.1); assert(readInteger(PARAM + 0xC) == 40, readInteger(PARAM + 0xC))   -- and the old number is not lost
  until_roll("normal", 0); run(0.05); assert(readInteger(PARAM + 0xC) == 3, readInteger(PARAM + 0xC))
end)
test("Rapid also works for the Buster settings", function()
  zero(PARAM, 0xA00); zero(PARAM + 0x1000, 0x100); q(PLAYER + 0x2E70, PARAM + 0x1000); q(PARAM + 0x1080, PARAM)
  zero(INV + 0x388C, 4); wr(INV + 0x388C, "<i4", 2); wr(PARAM + 0x448, "<i4", 3); wr(PARAM + 0x950, "<i4", 1)
  start(5); until_roll("rapid", 0); run(0.05); assert(readInteger(PARAM + 0x448) == 40 and readInteger(PARAM + 0x950) == 40)
  until_roll("normal", 0); run(0.05); assert(readInteger(PARAM + 0x448) == 3 and readInteger(PARAM + 0x950) == 1)
end)
-- Block Dropper: limit 0 counts as 1 for the game, so a single block left on the screen stops the next shot
test("Rapid: Block Dropper can fire while blocks are there", function()
  zero(PARAM, 0x40); q(PLAYER + 0x35F0 + 8 * 1, PARAM); wr(PLAYER + 0x3550 + 4 * 1, "<i4", 1)
  start(5); until_roll("rapid", 1); run(0.05); assert(readInteger(PARAM + 0xC) == 40, readInteger(PARAM + 0xC))
  until_roll("normal", 0); run(0.05); assert(readInteger(PARAM + 0xC) == 0)
end)
test("Rapid: Bounce Ball has another limit while a gear is on", function()
  zero(PARAM, 0x40); q(PLAYER + 0x35F0 + 8 * 4, PARAM); wr(PARAM + 0xC, "<i4", 6); wr(PARAM + 0x10, "<i4", 12); wr(PLAYER + 0x3550 + 4 * 5, "<i4", 4)
  start(5); until_roll("rapid", 5); run(0.05); assert(readInteger(PARAM + 0x10) == 40, readInteger(PARAM + 0x10))
  until_roll("normal", 0); run(0.05); assert(readInteger(PARAM + 0x10) == 12 and readInteger(PARAM + 0xC) == 6)
end)
test("Homing steers a shot that starts at speed 0 without holding it in place", function()
  start(5); until_roll("homing", 0); list(11, { enemy(E1, "uEm001", 100, 900, 5) })
  list(13, { shot(S1, "uShellPlBuster", 1, 0, 0) }); run(0.05); wr(S1 + 0x1430, "<f", 20); run(0.4)
  near(readFloat(S1 + 0x1430), 20); near(angle(S1), 90, 8)
end)
test("Swift leaves a shot with speed 0 alone", function()
  start(5); until_roll("swift", 0); list(13, { shot(S1, "uShellPlBuster", 1, 0, 0) }); run(0.05); wr(S1 + 0x1430, "<f", 20); run(0.1)
  near(readFloat(S1 + 0x1430), 20)
end)
test("Triple turns the extra call on and off with the roll, and fans the three shots out", function()
  start(5); assert(assembled == 1); until_roll("triple", 0); run(0.02); assert(readInteger(CAVE) == 2)
  list(13, { shot(S1, "uShellPlBuster"), shot(S2, "uShellPlBuster"), shot(S3, "uShellPlBuster") }); run(0.05)
  local a = { angle(S1), angle(S2), angle(S3) }; table.sort(a); near(a[1], -12); near(a[2], 0); near(a[3], 12)
  until_roll("normal", 5); run(0.02); assert(readInteger(CAVE) == 0)
  records[21].Active = false; assert(calls_original())
  records[21].Active = true; assert(not calls_original())
end)
test("Triple also works for the Acid shot, Chain Blast and Blazing Torch", function()
  start(5); for _, slot in ipairs({ 2, 3, 6 }) do until_roll("triple", slot); run(0.02); assert(readInteger(CAVE) == 2) end
end)
test("Triple is never rolled when the game code is not the known one", function()
  mem[GAME + 0x270C95 + 1] = 0x11; start(5); assert(assembled == 0)
  for _ = 1, 1500 do run(5, 0.2); assert(state().trait ~= "triple") end
end)
test("Wave swings around its first direction", function()
  start(5); until_roll("wave", 0); list(13, { shot(S1, "uShellPlBuster") }); local lo, hi = 0, 0
  for _ = 1, 60 do run(1 / 60); lo, hi = math.min(lo, angle(S1)), math.max(hi, angle(S1)) end
  assert(lo < -30 and hi > 30 and lo > -61 and hi < 61, lo .. " " .. hi)
end)
test("Boomerang comes back to Mega Man", function()
  start(5); until_roll("boomerang", 0); wr(PLAYER + 0x50, "<f", 100); wr(PLAYER + 0x54, "<f", 0)
  local far = 0; local d = fly(99999, 0, 1.6); near(readFloat(S1 + 0x1420) < 0 and 1 or 0, 1)
end)
test("Grow makes a shot bigger while it flies, up to 3 times", function()
  start(5); until_roll("grow", 0); shot(S1, "uShellPlBuster"); wr(S1 + 0x1694, "<i4", 2); wr(S1 + 0x1690, "<f", 20); list(13, { S1 })
  run(0.3); local a = readFloat(S1 + 0x70); assert(a > 1.2 and a < 2.5, a); near(readFloat(S1 + 0x1690), 20 * a, 1)
  run(2); near(readFloat(S1 + 0x70), 3); near(readFloat(S1 + 0x1690), 60, 0.5)
end)

-- ---- traits of the fourth round: ----------------------------------------
local function moving(a, vx, vy)                     -- the game moves the shot itself, whatever its speed field says
  frame = function() script_running = false
    writeFloat(a + 0x50, readFloat(a + 0x50) + vx); writeFloat(a + 0x54, readFloat(a + 0x54) + vy) end
end
local function hp(a) return readInteger(a + 0x183C, true) end
local function hit(tr, slot, e, class, damage)       -- one hit of a weapon with this trait
  start(5); until_roll(tr, slot); list(11, { e }); list(13, { shot(S1, class) }); run(0.1)
  wr(e + 0x183C, "<i4", hp(e) - damage); run(0.03)
end
test("Knockback throws an enemy up and away from Mega Man, fast at first, but never a boss", function()
  hit("knockback", 7, enemy(E1, "uEm001", -500, 50, 40), "uShellPlWe002", 4); run(0.12); local x, y = pos(E1); assert(x < -900 and y > 100, x)
  run(0.36); x, y = pos(E1); near(x, -1700, 5); near(y, 400, 12); assert(hp(E1) == 36)
  hit("knockback", 7, enemy(E2, "uEm900", 500, 50, 40), "uShellPlWe002", 4); run(1); near((pos(E2)), 500, 0.1)
end)
test("Heavy hits the trains of Blast Man's mid boss twice, Knockback leaves them on the rails", function()
  local function train(tr) list(13, {}); run(0.2); hit(tr, 7, enemy(E2, "uEm001", 900, 0, 5), "uShellPlWe002", 0); list(12, { enemy(E1, "uEm051Ride", 500, 50, 40) }); wr(E1 + 0x1838, "<i4", 40)
    list(25, { object(0x70020000, "uFreeCamera", 0, 0) }); run(0.05); wr(E1 + 0x183C, "<i4", 36); run(0.1); return hp(E1), (pos(E1)) end
  local h, x = train("heavy"); assert(h == 32, h); near(x, 500)
  h, x = train("knockback"); assert(h == 36, h); near(x, 500)
end)
-- (The user saw it: some enemies stayed up there. Flying ones have no gravity of their own.)
test("Knockback: an enemy that stays up comes down to its old height", function()
  hit("knockback", 7, enemy(E1, "uEm001", 500, 50, 40), "uShellPlWe002", 4); run(1.6); local x, y = pos(E1); near(x, 1700, 5); near(y, 50, 1)
end)
test("Knockback: a second hit while it comes down does not lift it for good", function()
  hit("knockback", 7, enemy(E1, "uEm001", 500, 50, 40), "uShellPlWe002", 4); run(0.7); wr(E1 + 0x183C, "<i4", 30); run(1.8); local _, y = pos(E1); near(y, 50, 1)
end)
test("Knockback: a floor on the way down stops it", function()
  hit("knockback", 7, enemy(E1, "uEm001", 500, 50, 40), "uShellPlWe002", 4)
  frame = function() if readFloat(E1 + 0x54) < 200 and readFloat(E1 + 0x50) > 1500 then writeFloat(E1 + 0x54, 200) end end
  run(1.6); near(select(2, pos(E1)), 200, 1); frame = nil; run(0.3); near(select(2, pos(E1)), 200, 1)
end)
test("Knockback: an enemy that falls by itself is left to the game", function()
  hit("knockback", 7, enemy(E1, "uEm001", 500, 50, 40), "uShellPlWe002", 4); run(0.45)
  frame = function() writeFloat(E1 + 0x54, math.max(-500, readFloat(E1 + 0x54) - 8)) end
  run(2.5); near(select(2, pos(E1)), -500, 1)
end)
-- (The user saw it: the big frog of Bounce Man's stage was thrown off the screen. There the game deletes it, and its tongue then crashes the game.)
local CAM = 0x70020000
local function mid_boss(x, y, camera, name)
  hit("knockback", 7, enemy(E1, name or "uEm035", x, y, 40), "uShellPlWe002", 0); wr(E1 + 0x1838, "<i4", 46)
  list(25, camera == false and {} or { object(CAM, "uFreeCamera", 0, 0) })
end
local function farthest(n, own)                        -- hits it n times; where it was at most, and the highest place
  local lo, hi, top = 1e9, -1e9, -1e9
  frame = function()
    if own then own() end
    local x, y = pos(E1); lo, hi, top = math.min(lo, x), math.max(hi, x), math.max(top, y)
  end
  for _ = 1, n do wr(E1 + 0x183C, "<i4", hp(E1) - 1); run(0.15) end
  run(1); frame = nil; return lo, hi, top
end
-- (The user saw it: pushed like an ordinary enemy, the bird of Torch Man's stage was held at the edge in the air for the whole fight.)
test("Knockback: a mid boss recoils a little and comes back to its place, without going up", function()
  mid_boss(300, -600); local lo, hi, top = farthest(1); local x, y = pos(E1)
  assert(hi > 480 and hi < 560, hi); near(lo, 300, 1); near(x, 300, 1); near(y, -600, 0.1); near(top, -600, 0.1)
end)
test("Knockback: many hits on a mid boss do not add up", function()
  mid_boss(300, -600); local _, hi = farthest(15); assert(hi < 560, hi); near((pos(E1)), 300, 1)
end)
test("Knockback: the recoil of a mid boss ends at the edge of the screen", function()
  mid_boss(900, -600); local _, hi = farthest(5); near(hi, 1000, 1); near((pos(E1)), 900, 1)
  mid_boss(-900, -600); local lo = farthest(5); near(lo, -1000, 1); near((pos(E1)), -900, 1)
  mid_boss(1200, -600); lo, hi = farthest(5); near(lo, 1200, 1); near(hi, 1200, 1)
end)
test("Knockback: a mid boss keeps its own movement during the recoil", function()
  mid_boss(300, -600); local own = 300
  farthest(6, function() own = own - 2; writeFloat(E1 + 0x50, readFloat(E1 + 0x50) - 2) end); near((pos(E1)), own, 1)
end)
test("Knockback: a mid boss that jumps fast against the push is not taken for one that stands", function()
  mid_boss(900, -600); local own, seen = 900, 0
  farthest(8, function()
    own = own - 24; writeFloat(E1 + 0x50, readFloat(E1 + 0x50) - 24); if readFloat(E1 + 0x50) - own > 100 then seen = seen + 1 end
  end)
  near((pos(E1)), own, 1); assert(seen > 8, seen)
end)
test("Knockback: a mid boss that puts itself back on its place is left there after three times", function()
  mid_boss(300, -600); local n = 0
  farthest(30, function() if math.abs(readFloat(E1 + 0x50) - 300) > 90 then writeFloat(E1 + 0x50, 300); n = n + 1 end end)
  near((pos(E1)), 300, 1); assert(n == 3, n)
end)
test("Knockback: without a camera a mid boss is not pushed", function()
  mid_boss(500, -600, false); local lo, hi = farthest(3); near(lo, 500, 0.1); near(hi, 500, 0.1)
end)
test("Knockback: ordinary enemies still fly off the screen", function()
  list(25, { object(CAM, "uFreeCamera", 0, 0) })
  hit("knockback", 7, enemy(E1, "uEm024", 500, 50, 12), "uShellPlWe002", 0); wr(E1 + 0x1838, "<i4", 12); wr(E1 + 0x183C, "<i4", 11); run(0.6); near((pos(E1)), 1700, 5)
end)
test("A roll without another trait has the trait Normal", function()
  start(5); until_roll("normal", 0); assert(records[21].Description:find('^"Normal Mega Buster'), records[21].Description)
end)
test("Knockback: the strongest ordinary enemy (20 HP) is no mid boss", function()
  list(25, { object(CAM, "uFreeCamera", 0, 0) })
  hit("knockback", 7, enemy(E1, "uEm008", 500, 50, 20), "uShellPlWe002", 0); wr(E1 + 0x1838, "<i4", 20); wr(E1 + 0x183C, "<i4", 19); run(0.6); near((pos(E1)), 1700, 5)
end)
test("Knockback: a mid boss has half the HP on the easiest difficulty and still only recoils", function()
  local function hit_once() wr(E1 + 0x1838, "<i4", 23); wr(E1 + 0x183C, "<i4", 20); return select(2, farthest(1)) end
  zero(INV + 0x388C, 4); wr(INV + 0x388C, "<i4", 0); mid_boss(300, -600); assert(hit_once() < 560)
  wr(INV + 0x388C, "<i4", 2); mid_boss(300, -600); assert(hit_once() > 1400)
end)
test("Gemini fires two shots side by side", function()
  start(5); until_roll("gemini", 0); run(0.02); assert(readInteger(CAVE) == 1)
  list(13, { shot(S1, "uShellPlBuster"), shot(S2, "uShellPlBuster") }); run(0.05)
  local _, a = pos(S1); local _, b = pos(S2); near(math.abs(a - b), 90, 1); near((a + b) / 2, 100, 1)
end)
local function jumping() frame = function() writeFloat(PLAYER + 0x54, readFloat(PLAYER + 0x54) + 9) end end
local function six(class) local l = {}; for i = 1, 6 do l[i] = shot(0x68000000 + i * 0x10000, class) end; list(13, l); return l end
local function sorted_angles(l) local a = {}; for i, x in ipairs(l) do a[i] = math.floor(angle(x) + 0.5) % 360 end; table.sort(a); return table.concat(a, " ") end
test("Nova in the air fires six shots all around", function()
  start(5); until_roll("nova", 3); jumping(); run(0.2); assert(readInteger(CAVE) == 5); local l = six("uShellPlWe007"); run(0.05)
  assert(sorted_angles(l) == "0 60 120 180 240 300", sorted_angles(l))
end)
test("Nova on the ground uses the upper half, so no shot is lost in the floor", function()
  for _, way in ipairs({ 1, -1 }) do
    start(5); until_roll("nova", 0); run(0.2); local l = six("uShellPlBuster"); for _, a in ipairs(l) do wr(a + 0x1420, "<f", way) end; run(0.05)
    assert(sorted_angles(l) == "0 36 72 108 144 180", sorted_angles(l)); list(13, {}); run(0.1)
  end
end)
local function picture(a)                            -- where the picture points; it was made for the first direction
  local z, w = readFloat(a + 0x68), readFloat(a + 0x6C); near(z * z + w * w, 1, 0.001); return math.deg(2 * math.atan(z, w))
end
test("the picture of a Buster shot turns with its direction", function()
  start(5); until_roll("nova", 0); run(0.2); local l = six("uShellPlBuster"); run(0.05)
  for _, a in ipairs(l) do near((picture(a) - angle(a) + 180) % 360, 180, 0.5) end; list(13, {}); run(0.1)
  until_roll("wave", 0); list(13, { shot(S1, "uShellPlBuster") })
  for _ = 1, 20 do run(1 / 60); near(picture(S1), angle(S1), 0.5) end
end)
test("a picture that the game made for the left side is turned from there", function()
  start(5); until_roll("wave", 0); shot(S1, "uShellPlBuster", -1, 0); wr(S1 + 0x64, "<f", 1); wr(S1 + 0x6C, "<f", 0); list(13, { S1 }); run(0.05)
  local th = math.rad((angle(S1) - 180) / 2)         -- turn around z after the half turn around y
  near(math.abs(readFloat(S1 + 0x60) * math.sin(th) * -1 + readFloat(S1 + 0x64) * math.cos(th)), 1, 0.001)
end)
test("pictures of other weapons and of straight shots are left alone", function()
  start(5); until_roll("wave", 5); list(13, { shot(S1, "uShellPlWe003") }); run(0.1); near(readFloat(S1 + 0x68), 0)
  until_roll("swift", 0); list(13, { shot(S2, "uShellPlBuster") }); writes = {}; run(0.1); assert(not writes[S2 + 0x68])
end)
test("Triple on Bounce Ball fans out whole groups of balls", function()
  start(5); until_roll("triple", 5); run(0.02); assert(readInteger(CAVE) == 2); local l, n = {}, {}
  for i = 1, 9 do l[i] = shot(0x68000000 + i * 0x10000, "uShellPlWe003") end; list(13, l); run(0.05)
  for i = 1, 9 do local d = math.floor(angle(l[i]) + 0.5); n[d] = (n[d] or 0) + 1 end
  local kinds = 0; for _, c in pairs(n) do kinds = kinds + 1; assert(c == 3) end; assert(kinds == 3)
end)
test("Swift works on Block Dropper, whose speed can not be written", function()
  start(5); until_roll("swift", 1); list(13, { shot(S1, "uShellPlWe000", 0, -1, 0) }); run(0.03)
  moving(S1, 0, -10); local _, y = pos(S1); run(0.5); local _, z = pos(S1); near((y - z) / (30 * 10), 1.6, 0.12); near(readFloat(S1 + 0x1430), 0)
end)
test("Wave swings Block Dropper blocks sideways", function()
  start(5); until_roll("wave", 1); list(13, { shot(S1, "uShellPlWe000", 0, -1, 0) }); run(0.03); moving(S1, 0, -10); local lo, hi = 1e9, -1e9
  for _ = 1, 60 do run(1 / 60); local x = pos(S1); lo, hi = math.min(lo, x), math.max(hi, x) end; near(hi - lo, 400, 30)
end)
test("Rocket leaves the arm at normal speed before it hangs", function()
  start(5); until_roll("rocket", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.04); near(readFloat(S1 + 0x1430), 44.8, 0.1)
end)
test("Rocket almost hangs in the air first, then shoots off at once", function()
  start(5); until_roll("rocket", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.3); assert(readFloat(S1 + 0x1430) < 44.8 * 0.1, readFloat(S1 + 0x1430))
  run(0.25); near(readFloat(S1 + 0x1430), 44.8 * 2.5, 0.1)
end)
test("Rocket starts slow and gets fast", function()
  start(5); until_roll("rocket", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.15); assert(readFloat(S1 + 0x1430) < 44.8 * 0.5)
  run(1); near(readFloat(S1 + 0x1430), 44.8 * 2.5, 0.5)
end)
test("Mine flies a short way and then drifts slowly", function()
  for _, w in ipairs({ { 0, "uShellPlBuster" }, { 2, "uShellPlWe001Buster" } }) do
    start(5); until_roll("mine", w[1]); list(13, { shot(S1, w[2], 1, 0, 20) })
    frame = function() local v = w[1] == 0 and readFloat(S1 + 0x1430) or 20; writeFloat(S1 + 0x50, readFloat(S1 + 0x50) + v) end
    run(0.25); assert(pos(S1) > 300); run(0.2); local x = pos(S1); run(1); near(pos(S1) - x, 60 * 20 * 0.12, 30); frame = nil; list(13, {}); run(0.1)
    for _, site in ipairs({ 0x270C3B }) do for a, t in pairs(CALLS) do for i = 0, 4 do mem[GAME + a + i] = tonumber(t:sub(2 * i + 1, 2 * i + 2), 16) end end end
  end
end)
test("Mine sets a steady low speed on Block Dropper, but only once the block moves", function()
  start(5); until_roll("mine", 1); list(13, { shot(S1, "uShellPlWe000", 0, -1, 0) }); run(0.5); near(readFloat(S1 + 0x1430), 0)
  wr(S1 + 0x1430, "<f", 40); run(0.05); near(readFloat(S1 + 0x1430), 6)
end)
test("Meteor falls from above the nearest enemy", function()
  start(5); until_roll("meteor", 0); list(11, { enemy(E1, "uEm001", 800, 60, 5), enemy(E2, "uEm002", 1500, 60, 5) })
  list(13, { shot(S1, "uShellPlBuster") }); run(0.05); local x, y = pos(S1); near(x, 800, 1); assert(y > 400); near(angle(S1), -90)
end)
local function flags(a, v) if v then wr(a + 0x1400, "<I4", v) end return readInteger(a + 0x1400) end
local function meteor(slot, class, camera_y)               -- an enemy at 800/60, the screen around it, one shot
  start(5); until_roll("meteor", slot); list(11, { enemy(E1, "uEm001", 800, 60, 5) }); list(25, { object(0x70020000, "uFreeCamera", 800, camera_y or 500) })
  shot(S1, class); flags(S1, 0x105); list(13, { S1 }); run(0.05)
end
test("Meteor starts at the top of the screen", function() meteor(0, "uShellPlBuster"); near(select(2, pos(S1)), 1200, 1) end)
test("Meteor under the top of the screen still starts above the enemy", function() meteor(0, "uShellPlBuster", -600); near(select(2, pos(S1)), 60 + 200, 1) end)
test("Meteor falls through ceilings and platforms until it is just above the enemy, then walls count again", function()
  for slot, class in pairs({ [0] = "uShellPlBuster", [2] = "uShellPlWe001Shot", [3] = "uShellPlWe007" }) do
    meteor(slot, class); assert(flags(S1) == 0x101, class); run(0.1); assert(flags(S1) == 0x101, class)
    wr(S1 + 0x54, "<f", 200); run(0.05); assert(flags(S1) == 0x105, class); wr(S1 + 0x54, "<f", 900); run(0.05); assert(flags(S1) == 0x105, class)
  end
end)
test("Meteor leaves a shot alone that has no wall check", function()
  start(5); until_roll("meteor", 0); list(11, { enemy(E1, "uEm001", 800, 60, 5) }); shot(S1, "uShellPlBuster"); flags(S1, 0x101); list(13, { S1 }); run(0.05)
  wr(S1 + 0x54, "<f", 100); run(0.05); assert(flags(S1) == 0x101)
end)
test("Meteor with Bounce Ball: its own wall check waits too", function()
  meteor(5, "uShellPlWe003"); assert(flags(S1) == 0x40000101, string.format("%X", flags(S1)))
  wr(S1 + 0x54, "<f", 200); run(0.05); assert(flags(S1) == 0x105)
end)
test("Meteor bounces off a tall enemy: walls count again as soon as it goes up", function()
  meteor(5, "uShellPlWe003"); wr(S1 + 0x54, "<f", 400); run(0.05); assert(flags(S1) == 0x40000101)
  wr(S1 + 0x54, "<f", 440); run(0.05); assert(flags(S1) == 0x105, string.format("%X", flags(S1)))
end)
test("Meteor with Bounce Ball: the three balls fall next to each other", function()
  start(5); until_roll("meteor", 5); list(11, { enemy(E1, "uEm001", 800, 60, 5) })
  list(13, { shot(S1, "uShellPlWe003", 1, 0), shot(S2, "uShellPlWe003", 0.95, 0.3), shot(S3, "uShellPlWe003", 0.95, -0.3) }); run(0.05)
  near((pos(S1)), 800, 1); near((pos(S2)), 890, 12); near((pos(S3)), 710, 12)
  for _, s in ipairs({ S1, S2, S3 }) do near(angle(s), -90) end
end)
test("other traits keep the wall check", function()
  start(5); until_roll("swift", 0); shot(S1, "uShellPlBuster"); flags(S1, 0x105); list(13, { S1 }); run(0.1); assert(flags(S1) == 0x105)
end)
test("Meteor without an enemy falls a bit ahead", function()
  start(5); until_roll("meteor", 0); list(13, { shot(S1, "uShellPlBuster", -1, 0) }); run(0.05); near((pos(S1)), -400, 1); near(angle(S1), -90)
end)

test("Legendary is never rolled at 0 percent", function()
  LEGENDARY = 0; timers, records = {}, {}; load_script(); LEGENDARY = nil; start(5)
  for _ = 1, 2000 do run(5, 0.5); assert(not state().trait:find("+", 1, true)) end
end)
-- ---- Legendary: two traits at once --------------------------------------------------------------
local function both(a, b, slot) FORCE = { a, b }; timers, records = {}, {}; load_script(); start(5); until_roll(a .. "+" .. b, slot) end
test("Legendary Nova + Wave: six directions, each one swings", function()
  both("nova", "wave", 0); jumping(); run(0.2); assert(readInteger(CAVE) == 5); local l, lo, hi = {}, {}, {}
  for i = 1, 6 do l[i] = shot(0x68000000 + i * 0x10000, "uShellPlBuster"); lo[i], hi[i] = 999, -999 end; list(13, l); run(0.03)
  for _ = 1, 60 do run(1 / 60); for i = 1, 6 do local d = (angle(l[i]) - 60 * (i - 1) + 180) % 360 - 180; lo[i], hi[i] = math.min(lo[i], d), math.max(hi[i], d) end end
  for i = 1, 6 do assert(lo[i] < -50 and hi[i] > 50 and lo[i] > -61 and hi[i] < 61, i .. ": " .. lo[i] .. " " .. hi[i]) end
end)
test("Legendary Triple + Meteor: three shots fall in a fan from above the enemy", function()
  both("triple", "meteor", 0); list(11, { enemy(E1, "uEm001", 800, 60, 5) })
  list(13, { shot(S1, "uShellPlBuster"), shot(S2, "uShellPlBuster"), shot(S3, "uShellPlBuster") }); run(0.05)
  local a = { angle(S1), angle(S2), angle(S3) }; table.sort(a); near(a[1], -102); near(a[2], -90); near(a[3], -78); near((pos(S2)), 800, 1)
end)
test("Legendary Nova + Meteor uses the full circle, also on the ground", function()
  both("nova", "meteor", 0); run(0.2); local l = six("uShellPlBuster"); run(0.05); assert(sorted_angles(l) == "30 90 150 210 270 330", sorted_angles(l))
end)
test("Legendary Heavy + Knockback does both on one hit", function()
  both("heavy", "knockback", 7); list(11, { enemy(E1, "uEm001", 500, 50, 40) }); list(13, { shot(S1, "uShellPlWe002") }); run(0.1)
  wr(E1 + 0x183C, "<i4", 36); run(1); assert(hp(E1) == 32, hp(E1)); near((pos(E1)), 1700, 5)
end)
test("Legendary Giant + Swift: size and speed", function()
  both("giant", "swift", 0); list(13, { shot(S1, "uShellPlBuster") }); run(0.1); near(readFloat(S1 + 0x70), 2); near(readFloat(S1 + 0x1430), 44.8 * 1.6)
end)
test("Legendary Rapid + Triple: more shots at once and three per press", function()
  zero(PARAM, 0x40); q(PLAYER + 0x35F0 + 8 * 4, PARAM); wr(PARAM + 0xC, "<i4", 3); wr(PLAYER + 0x3550 + 4 * 5, "<i4", 4)
  both("rapid", "triple", 5); run(0.05); assert(readInteger(PARAM + 0xC) == 40 and readInteger(CAVE) == 2)
end)

-- The game runs on while the script works: a shot or an enemy can be deleted and its memory used again at any moment.
-- (Seen on 2026-12-25: the turned picture of a Triple shot was written into another object, the game crashed.)
local function deleted_any_time(tr, slot, name)
  LEGENDARY = 0; load_script(); LEGENDARY = nil; start(1); until_roll(tr, slot); if tr == "nova" then jumping() end
  local ends, other = false, class("uEffect")
  for _, victim in ipairs({ S2, E1 }) do
    local k = 0
    repeat
      k = k + 1
      list(11, { enemy(E1, "uEm001", 700, 300, 40) })
      list(13, { shot(S1, name, -1, 0), shot(S2, name, -1, 0), shot(S3, name, -1, 0) }); run(0.03)
      for i, a in ipairs({ S1, S2, S3 }) do wr(a + 0x1404, "<f", 300 - 1); wr(a + 0x50, "<f", 100 + 9 * k % 50) end
      wr(E1 + 0x183C, "<i4", 36)
      gone = { a = victim, reuse = function() local v = string.pack("<i8", other); for i = 1, 8 do mem[victim + i - 1] = v:byte(i) end end }; delete_at = k
      run(0.012, 0.012); ends = delete_at ~= nil                -- a whole tick without reaching read k: all moments were tried
      assert(not stray, string.format("%s, slot %d: wrote to %s of a deleted %s (read %d)", tr, slot, stray or "", victim == E1 and "enemy" or "shot", k))
      delete_at, gone = nil, nil
      list(13, {}); list(11, {}); run(0.03)
    until ends or k > 600
    assert(k > 5 and ends, "reads " .. k)
  end
end
test("a shot or enemy in its last two frames (state 3, 4) is not written to", function()
  LEGENDARY = 0; load_script(); LEGENDARY = nil; start(1); until_roll("knockback", 0)
  list(11, { enemy(E1, "uEm001", 700, 300, 40) }); list(13, { shot(S1, "uShellPlBuster") }); run(0.1)
  wr(E1 + 0x183C, "<i4", 36); run(0.02); assert(pos(E1) ~= 700)                          -- it flies away
  wr(E1 + 0x10, "<I4", 0x10C63); run(0.02); local x = pos(E1); run(0.1); assert(pos(E1) == x)
  list(13, {}); list(11, {})
  timers, records = {}, {}; load_script(); start(1); until_roll("grow", 0)
  list(13, { shot(S1, "uShellPlBuster") }); run(0.3); local size = readFloat(S1 + 0x70); assert(size > 1.2, size)
  wr(S1 + 0x10, "<I4", 0x10C64); run(0.02); size = readFloat(S1 + 0x70); run(0.3); assert(readFloat(S1 + 0x70) == size)
end)
test("a shot that is not ready yet (state 1) gets its trait as soon as it is", function()
  start(5); until_roll("giant", 0); list(13, { shot(S1, "uShellPlBuster") }); wr(S1 + 0x10, "<I4", 0x14C61); run(0.05); near(readFloat(S1 + 0x70), 1)
  wr(S1 + 0x10, "<I4", 0x14C62); run(0.05); near(readFloat(S1 + 0x70), 2)
end)
for _, t in ipairs({ { "giant", 0 }, { "wild", 0 }, { "swift", 0 }, { "homing", 0 }, { "heavy", 0 }, { "wave", 0 }, { "boomerang", 0 }, { "grow", 0 },
  { "triple", 0 }, { "knockback", 0 }, { "rocket", 0 }, { "mine", 0 }, { "meteor", 0 }, { "gemini", 0 }, { "nova", 0 },
  { "wave", 1, "uShellPlWe000" }, { "swift", 1, "uShellPlWe000" }, { "mine", 1, "uShellPlWe000" }, { "rocket", 5, "uShellPlWe003" } }) do
  test("nothing is written to a deleted shot or enemy: " .. t[1] .. ", weapon " .. t[2], function() deleted_any_time(t[1], t[2], t[3] or "uShellPlBuster") end)
end

local part, parts = (arg[1] or "1/1"):match("^(%d+)/(%d+)$")
local name = not part and arg[1]                     -- or only the tests with this text in their name
local mine = {}
for i, t in ipairs(tests) do if name and t[1]:find(name, 1, true) or not name and (i - part) % parts == 0 then mine[#mine + 1] = t end end
tests = mine
for _, t in ipairs(tests) do
  local ok, err = pcall(function() new_game(); t[2]() end)
  script_running = false
  print((ok and "ok    " or "FAIL  ") .. t[1] .. (ok and "" or "\n        " .. tostring(err)))
  if not ok then failed = failed + 1 end
end
print(#tests - failed .. " of " .. #tests .. " passed")
os.exit(failed == 0)
