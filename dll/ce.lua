-- The parts of Cheat Engine that lua/rm11.lua uses, for the DLL (see rm11rnd.c). Returns a table for the tests; inside the game it runs everything.
local api = RM11_DLL or RM11_HOST
local CE  = {}

-- ---- timers ------------------------------------------------------------------------------------
function CE.new_timer(now) return { on = true, ms = 1000, due = now + 1 } end
function CE.set_interval(t, ms, now) t.ms = ms; t.due = now + ms / 1000 end
function CE.set_enabled(t, on, now) if on and not t.on then t.due = now + t.ms / 1000 end; t.on = on end
function CE.run_due(timers, now, call)
  for _, t in ipairs(timers) do
    if t.on and t.f and now >= t.due then t.due = now + t.ms / 1000; call(t.f) end
  end
end

-- ---- lines of the table ------------------------------------------------------------------------
-- Active = true / false first asks OnActivate / OnDeactivate (before = true; false means no), then runs the line's own script, then tells it.
function CE.new_record(id, switch)
  local active, hotkey = false, {}
  return setmetatable({ ID = id, Description = "", getHotkeyByID = function() return hotkey end }, {
    __index = function(_, k) if k == "Active" then return active end end,
    __newindex = function(t, k, x)
      if k ~= "Active" then rawset(t, k, x); return end
      if active == x then return end
      local h = rawget(t, x and "OnActivate" or "OnDeactivate")
      if h and not h(t, true) then return end
      if switch and not switch(id, x) then return end
      active = x
      if h then h(t, false) end
    end })
end

-- ---- assembler: only what the script and the table use; anything else gives an error, and nothing is written ------------------------------
local function le(v, n) local s = {}; for i = 1, n do s[i] = v & 255; v = v >> 8 end; return s end
local R64 = { rbx = 3, rsi = 6, rdi = 7 }
local PLAIN = {
  ["sub rsp,20"] = { 0x48, 0x83, 0xEC, 0x20 }, ["add rsp,20"] = { 0x48, 0x83, 0xC4, 0x20 }, ["ret"] = { 0xC3 }, ["mov rbx,rcx"] = { 0x48, 0x8B, 0xD9 },
  ["mov rcx,rbx"] = { 0x48, 0x8B, 0xCB }, ["mov edi,edx"] = { 0x8B, 0xFA }, ["mov edx,edi"] = { 0x8B, 0xD7 }, ["test esi,esi"] = { 0x85, 0xF6 }, ["dec esi"] = { 0xFF, 0xCE },
}
-- -> bytes, and for the last ones: what they point to, how many bytes that is
local function instruction(s)
  if PLAIN[s] then return PLAIN[s] end
  local a, b = s:match("^(%a+) (r%a%a)$")
  if R64[b] and (a == "push" or a == "pop") then return { (a == "push" and 0x50 or 0x58) + R64[b] } end
  a = s:match("^dd (%x+)$"); if a then return le(tonumber(a, 16), 4) end
  a = s:match("^db ([%x ]+)$")
  if a then local r = {}; for x in a:gmatch("%x+") do assert(#x <= 2, s); r[#r + 1] = tonumber(x, 16) end; return r end
  a, b = s:match("^test dword ptr %[rcx%+(%x+)%],(%x+)$")
  if a then local r = { 0xF7, 0x81 }; for _, v in ipairs({ a, b }) do for _, x in ipairs(le(tonumber(v, 16), 4)) do r[#r + 1] = x end end; return r end
  a = s:match("^mov %[rcx%+(%x+)%],eax$"); if a then return { 0x89, 0x81, table.unpack(le(tonumber(a, 16), 4)) } end
  a, b = s:match("^mov (e%a%a),%[(.+)%]$"); if a == "eax" then return { 0x8B, 0x05 }, b, 4 elseif a == "esi" then return { 0x8B, 0x35 }, b, 4 end
  a = s:match("^call (.+)$"); if a then return { 0xE8 }, a, 4 end
  a = s:match("^je (.+)$");   if a then return { 0x0F, 0x84 }, a, 4 end
  a = s:match("^jle (.+)$");  if a then return { 0x7E }, a, 1 end
  a = s:match("^jmp (.+)$");  if a then return { 0xEB }, a, 1 end
  error("unknown instruction: " .. s)
end
CE.symbols = {}
function CE.assemble(text, base, alloc)                -- -> list of { address, bytes }: new memory first, then the game's code
  local labels, chunks, public, at, chunk, fixes = {}, {}, {}, nil, nil, {}
  local function address(n) local x = n:match("^game%.exe%+(%x+)$"); return x and base + tonumber(x, 16) or labels[n] end
  for line in text:gmatch("[^\r\n]+") do
    local s = line:gsub("//.*", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, size = s:match("^alloc%(([%w_]+),(%d+),game%.exe%)$")
    if s == "" or s:match("^label%([%w_]+%)$") then    -- nothing to do
    elseif name then labels[name] = assert(alloc(base, tonumber(size)), "no memory near the game"); chunks.size, chunks.start = tonumber(size), labels[name]
    elseif s:match("^registersymbol") then public[#public + 1] = s:match("%(([%w_]+)%)")
    elseif s:match(":$") then
      name = s:sub(1, -2)
      local known = address(name)
      if known then at = known; chunk = { at, {} }; chunks[#chunks + 1] = chunk else labels[name] = assert(at, s) end
    elseif s == "align 10" then while at % 16 ~= 0 do chunk[2][#chunk[2] + 1] = 0xCC; at = at + 1 end
    else
      local bytes, target, n = instruction(s)
      for _, b in ipairs(bytes) do chunk[2][#chunk[2] + 1] = b end
      at = at + #bytes
      if target then
        fixes[#fixes + 1] = { chunk[2], #chunk[2], n, at + n, target }
        for _ = 1, n do chunk[2][#chunk[2] + 1] = 0 end
        at = at + n
      end
    end
  end
  for _, f in ipairs(fixes) do
    local d, most = assert(address(f[5]), f[5]) - f[4], f[3] == 1 and 127 or 0x7FFFFFFF
    assert(d <= most and d >= -most - 1, "too far: " .. f[5])
    for i, b in ipairs(le(d, f[3])) do f[1][f[2] + i] = b end
  end
  for _, c in ipairs(chunks) do assert(not chunks.start or c[1] ~= chunks.start or #c[2] <= chunks.size, "new code too long") end
  for _, n in ipairs(public) do CE.symbols[n] = assert(labels[n], n) end
  return chunks
end
function CE.auto_assemble(text, base, write)           -- true, or false and the reason
  local ok, chunks = pcall(CE.assemble, text, base, api.alloc_near)
  if not ok then return false, chunks end
  for _, c in ipairs(chunks) do
    for i = 1, #c[2], 200 do if not write(c[1] + i - 1, table.unpack(c[2], i, math.min(i + 199, #c[2]))) then return false, "not written" end end
  end
  return true
end

-- ---- settings ----------------------------------------------------------------------------------
CE.defaults = { weaponrandomizer = "1", autocharge = "1", autorestore = "1", seed = "", hotkey = "Ctrl+0", sound = "1", autostart = "1" }
function CE.settings(text)                             -- "Name=value" lines; ; and # start a comment
  local r = {}
  for k, v in pairs(CE.defaults) do r[k] = v end
  for line in ((text or ""):gsub("^\xEF\xBB\xBF", "") .. "\n"):gmatch("(.-)\r?\n") do
    local k, v = line:gsub("[;#].*", ""):match("^%s*(%w+)%s*=%s*(.-)%s*$")
    if k and r[k:lower()] then r[k:lower()] = v end
  end
  return r
end
function CE.hotkey(text)                               -- "Ctrl+A" -> list of key codes, or nil
  local codes, last = {}, false
  for w in text:upper():gmatch("[^%+%s]+") do
    local f = tonumber(w:match("^F(%d%d?)$"))
    local code = ({ CTRL = 0x11, SHIFT = 0x10, ALT = 0x12 })[w]
    if last then return nil end
    if not code then
      last = true; code = f and f >= 1 and f <= 12 and 0x6F + f or not f and w:match("^[%u%d]$") and w:byte() or nil
      if not code then return nil end
    end
    codes[#codes + 1] = code
  end
  return last and codes or nil
end

if not RM11_DLL then return CE end

-- ---- inside the game ---------------------------------------------------------------------------
local folder   = api.folder .. "RM11Rnd\\"
local log_file = io.open(folder .. "RM11Rnd.log", "w")
local began    = api.clock()
local function log(...) if log_file then log_file:write(string.format("%8.2f  ", api.clock() - began), string.format(...), "\n"); log_file:flush() end end
local function read_settings() local f = io.open(folder .. "RM11Rnd.ini", "r"); local s = f and f:read("a"); if f then f:close() end; return CE.settings(s) end

local function main()
  local base, built, size = api.module()
  log("game.exe at %X, build %X, size %X", base, built, size)
  if built ~= 0x68A7D8EA or size ~= 0xD08000 then return log("This is not the known version of Mega Man 11: nothing is done.") end

  -- The code is unpacked some time after the start. The shop places say when, and whether another tool has already changed them.
  local scripts = api.script("table")()                -- id -> { on = text, off = text }
  local function code_is(text)
    for _, c in ipairs(CE.assemble(text, base)) do
      local now = api.readBytes(c[1], #c[2], true)
      for i, b in ipairs(c[2]) do if not now or now[i] ~= b then return false end end
    end
    return true
  end
  while not code_is(scripts[21].off) do
    if code_is(scripts[21].on) then return log("The shop code is already changed: is the Cheat Engine table on? Nothing is done.") end
    if api.clock() - began > 120 then return log("The known code did not appear: nothing is done.") end
    api.sleep(50)
  end
  log("the game's code is ready")

  for _, n in ipairs({ "readByte", "readSmallInteger", "readInteger", "readQword", "readFloat", "readBytes", "readString", "writeByte", "writeSmallInteger",
    "writeInteger", "writeQword", "writeFloat", "writeBytes" }) do _G[n] = api[n] end
  os.clock = api.clock
  local timers, records, settings = {}, {}, read_settings()
  function getAddress() return base end
  function getAddressSafe(n) return CE.symbols[n] end
  function getCEVersion() return 7.7 end
  function autoAssemble(text) local ok, why = CE.auto_assemble(text, base, api.writeBytes); if not ok then log("assembler: %s", why) end; return ok end
  function AOBScanModuleUnique(_, pattern) return api.scan_code(base, (pattern:gsub("(%x%x)%s*", function(x) return string.char(tonumber(x, 16)) end))) end
  function createTimer() local t = CE.new_timer(os.clock()); timers[#timers + 1] = t; return t end
  function timer_onTimer(t, f) t.f = f end
  function timer_setInterval(t, ms) CE.set_interval(t, ms, os.clock()) end
  function timer_setEnabled(t, on) CE.set_enabled(t, on, os.clock()) end
  function getAutoAttachList() return { add = function() end } end
  function inputQuery() return settings.seed end
  MainForm = { SaveDialog1 = { Filename = "" }, OpenDialog1 = { Filename = folder .. "RM11Rnd.ini" } }
  local function switch(id, on) local s = scripts[id]; return not s or autoAssemble(on and s.on or s.off) end
  local function record(id) records[id] = records[id] or CE.new_record(id, switch); return records[id] end
  function getAddressList() return { getMemoryRecordByID = record } end
  RM11_OFF = {}                                        -- sub items that stay off

  api.script("rm11")()
  local keys = CE.hotkey(settings.hotkey)
  if not keys then log("Hotkey=%s is not understood, using Ctrl+0", settings.hotkey); keys = CE.hotkey("Ctrl+0") end
  log("ready: %s turns it on and off", settings.hotkey)

  local function toggle()
    local line = record(21)
    if not line.Active then
      settings = read_settings()
      for id, name in pairs({ [49] = "weaponrandomizer", [42] = "autocharge", [47] = "autorestore" }) do RM11_OFF[id] = settings[name] == "0" end
      record(48).Active = false
      if settings.seed ~= "" then record(48).Active = true end
    end
    line.Active = not line.Active
    log("%s %s", line.Active and "on" or "off", line.Active and record(48).Description or "")
    if settings.sound ~= "0" then api.beep(line.Active) end
  end

  local errors, slowest, held = 0, 0, false
  local function call(f, ...)
    local t, ok, why = os.clock(), xpcall(f, debug.traceback, ...)
    slowest = math.max(slowest, os.clock() - t)
    if not ok then errors = errors + 1; if errors <= 20 then log("ERROR %s", why) end end
  end
  local report = os.clock() + 60
  local auto   = settings.autostart ~= "0"              -- turn on by itself, as soon as the game has its item list
  while true do
    CE.run_due(timers, os.clock(), call)
    if auto and (readQword(base + 0xC3F710) or 0) ~= 0 then auto = false; if not record(21).Active then call(toggle) end end
    local down = api.in_front()
    for _, k in ipairs(keys) do down = down and api.key_down(k) end
    if down and not held then call(toggle) end
    held = down
    if os.clock() > report then report = report + 60; if record(21).Active then log("slowest step %.1f ms, errors %d", slowest * 1000, errors) end; slowest = 0 end
    api.sleep(1)
  end
end
local ok, why = xpcall(main, debug.traceback)
if not ok then log("ERROR %s", why) end
if log_file then log_file:close() end
return CE
