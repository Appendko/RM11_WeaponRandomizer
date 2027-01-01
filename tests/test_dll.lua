-- Tests of the DLL's own parts (dll/rm11rnd.c, dll/ce.lua). Run by tests/run_dll.sh.
local H, CE = RM11_HOST, dofile("dll/ce.lua")
local GAME, DATA = 0x140000000, 0x50000000
local failed, count = 0, 0
local function test(name, f) count = count + 1; local ok, e = pcall(f); if not ok then failed = failed + 1; print("FAIL  " .. name .. "\n        " .. tostring(e)) end end
local function same(a, b, what) assert(a == b, (what or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a)) end
local function map(a, n) for p = a // 4096, (a + n - 1) // 4096 do assert(H.map(p * 4096)) end end
local function hex(b) local s = {}; for i, v in ipairs(b) do s[i] = string.format("%02X", v) end; return table.concat(s, " ") end

test("memory: all sizes, signs, and nil for a wrong address", function()
  map(DATA, 64)
  H.writeInteger(DATA, 0xFFFFFFFE); same(H.readInteger(DATA), 0xFFFFFFFE); same(H.readInteger(DATA, true), -2); same(H.readSmallInteger(DATA), 0xFFFE); same(H.readByte(DATA), 0xFE)
  H.writeQword(DATA, -5); same(H.readQword(DATA), -5); H.writeFloat(DATA, 1.5); same(H.readFloat(DATA), 1.5); H.writeByte(DATA, 255); same(H.readByte(DATA), 255)
  H.writeBytes(DATA, 77, 97, 110, 0, 9); same(H.readString(DATA, 64), "Man"); same(H.readString(DATA, 2), "Ma"); same(hex(H.readBytes(DATA, 5, true)), "4D 61 6E 00 09")
  for _, a in ipairs({ 0, 1, 0x10, 0x7FFFFFFF0000, -1, 0x49000000 }) do
    for _, f in ipairs({ "readByte", "readSmallInteger", "readInteger", "readQword", "readFloat" }) do same(H[f](a), nil, f) end
    same(H.readBytes(a, 4, true), nil); same(H.readString(a, 9), nil); same(H.writeInteger(a, 1), false); same(H.writeBytes(a, 1), false)
  end
  same(pcall(H.readFloat, nil), false); same(pcall(H.readFloat, 1.5), false)
end)

-- The parts of the script that make the new code for Triple, Gemini, Nova
local f = io.open("lua/rm11.lua", "rb"); local script = f:read("a"):gsub("\r\n", "\n"); f:close()
local part = script:sub(script:find("local TRIPLE_SITES", 1, true), script:find("local triple_flag", 1, true) - 1)
local SITES, START, SITE = load(part .. " return TRIPLE_SITES, TRIPLE_START, TRIPLE_SITE")()
local function triple_text()
  local code, calls = START, ""
  for n, s in ipairs(SITES) do
    code  = code .. (s[4] and "label(rm11_triple_N)\n" .. s[4] or SITE):gsub("_N", "_" .. n):gsub("TARGET", string.format("%X", s[2]))
    calls = calls .. string.format("game.exe+%X:\n  call rm11_triple_%d\n", s[1], n)
  end
  return code .. calls
end
test("the code for more shots really runs: each site calls the game's function 1 + n times with the same rcx and edx", function()
  local COUNT, SUM, RCX = GAME + 0x900000, GAME + 0x900004, GAME + 0x900008
  map(COUNT, 32); map(DATA, 0x3000)
  local function rel(at, to) local d = to - at - 4 & 0xFFFFFFFF; return d & 255, d >> 8 & 255, d >> 16 & 255, d >> 24 end
  local targets = {}
  for _, s in ipairs(SITES) do
    map(GAME + s[1], 6); H.writeBytes(GAME + s[1], table.unpack(s[3])); H.writeBytes(GAME + s[1] + 5, 0xC3)
    local t = GAME + s[2]
    if not targets[t] then
      targets[t] = true; map(t, 32); local p = t
      for _, i in ipairs({ { { 0xFF, 0x05 }, COUNT }, { { 0x01, 0x15 }, SUM }, { { 0x48, 0x89, 0x0D }, RCX } }) do
        H.writeBytes(p, table.unpack(i[1])); p = p + #i[1]; H.writeBytes(p, rel(p, i[2])); p = p + 4
      end
      H.writeBytes(p, 0x33, 0xD2, 0x33, 0xC9, 0xC3)        -- the game's function forgets edx and rcx
    end
  end
  assert(CE.auto_assemble(triple_text(), GAME, H.writeBytes)); local on = CE.symbols.rm11_triple_on
  assert(math.abs(on - GAME) < 0x7FFF0000)
  for n, s in ipairs(SITES) do
    for _, more in ipairs({ 0, 2, 5 }) do
      H.writeInteger(COUNT, 0); H.writeInteger(SUM, 0); H.writeInteger(on, more)
      H.writeInteger(DATA + 0x1400, 0); H.call(GAME + s[1], DATA, 3)
      local calls = s[4] and 1 or 1 + more
      same(H.readInteger(COUNT), calls, "site " .. n); same(H.readInteger(SUM), 3 * calls); same(H.readQword(RCX), DATA)
    end
    if s[4] then                                           -- Bounce Ball with Meteor: no search for walls, "no wall" is the answer
      map(GAME + 0xB9DE30, 16); for i = 0, 2 do H.writeInteger(GAME + 0xB9DE30 + 4 * i, 70 + i) end
      H.writeInteger(COUNT, 0); H.writeInteger(DATA + 0x1400, 0x40000001); H.call(GAME + s[1], DATA, 3); same(H.readInteger(COUNT), 0)
      for i = 0, 2 do same(H.readInteger(DATA + 0x2A00 + 4 * i), 70 + i) end
    end
  end
end)
test("assembler: what it does not know is an error, and nothing is written", function()
  local wrote = false
  for _, s in ipairs({ "nop", "mov eax,ebx", "call nowhere", "db 123", "jmp game.exe+10", "call" }) do
    local ok, why = CE.auto_assemble("game.exe+1000:\n  ret\n  " .. s, GAME, function() wrote = true; return true end); same(ok, false, s); assert(why)
  end
  assert(not wrote)
end)
test("the shop places of the table: on and off have the same addresses and lengths", function()
  local t = dofile("work/dll/out/table.lua"); local n = 0
  local on, off = CE.assemble(t[21].on, GAME), CE.assemble(t[21].off, GAME)
  for i, c in ipairs(on) do same(c[1], off[i][1]); same(#c[2], 3); same(#off[i][2], 3); same(hex(c[2]), "B0 01 90"); n = n + 1 end
  same(n, 11); same(#off, 11)
end)
test("settings: defaults, comments, spaces, capitals, a file from another editor", function()
  local s = CE.settings(nil); same(s.seed, ""); same(s.hotkey, "Ctrl+0"); same(s.sound, "1")
  s = CE.settings("\xEF\xBB\xBFSeed = 123 ; my run\r\nAUTOCHARGE=0\r\n;Sound=0\r\nNonsense=4\r\nhotkey= Shift+F5 ")
  same(s.seed, "123"); same(s.autocharge, "0"); same(s.sound, "1"); same(s.hotkey, "Shift+F5"); same(s.nonsense, nil); same(s.autorestore, "1")
  f = io.open("dll/RM11Rnd.ini"); s = CE.settings(f:read("a")); f:close(); for k, v in pairs(CE.defaults) do same(s[k], v, k) end
end)
test("hotkeys", function()
  local function k(s) local r = CE.hotkey(s); return r and hex(r) end
  same(k("Ctrl+A"), "11 41"); same(k("Ctrl+0"), "11 30"); same(k("ctrl + shift + f12"), "11 10 7B"); same(k("F1"), "70"); same(k("7"), "37"); same(k("Ctrl"), nil); same(k(""), nil); same(k("Ctrl+F13"), nil); same(k("A+B"), nil); same(k("Ctrl+Ä"), nil)
end)
test("lines of the table: can say no, run their code between the two calls, tell only about changes", function()
  local seen, allow = "", true
  local r = CE.new_record(5, function(id, on) seen = seen .. (on and "S" or "s") .. id; return allow end)
  r.OnActivate = function(_, before) seen = seen .. (before and "b" or "a"); return before end
  r.Active = true; same(seen, "bS5a"); same(r.Active, true); r.Active = true; same(seen, "bS5a"); r.Active = false; same(seen, "bS5as5"); same(r.Active, false)
  allow = false; r.Active = true; same(r.Active, false); allow = true; r.OnActivate = function() return false end; r.Active = true; same(r.Active, false)
end)
test("search in the program's code: found once, or not at all", function()
  local base = H.module(); assert(base)
  same(H.scan_code(base, "\x01\x02\x03\x04\x05\x06\x07\x99\x98\x97"), nil); same(H.scan_code(base, "\x90"), nil, "many"); same(H.scan_code(0x1000, "\x90"), nil)
  local code = H.readBytes(base + 0x1000, 4096, true); local hits = 0
  for i = 1, 3000, 250 do local s = string.char(table.unpack(code, i, i + 60)); local a = H.scan_code(base, s); if a then same(a, base + 0x1000 + i - 1); hits = hits + 1 end end
  assert(hits > 5, hits)
end)
print(string.format("DLL parts: %d of %d passed", count - failed, count))
os.exit(failed == 0)
