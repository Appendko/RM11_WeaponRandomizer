/* Mega Man 11 weapon randomizer without Cheat Engine: Lua 5.3 inside the game, with the few Cheat Engine commands the script uses.
   Works as dinput8.dll (the game loads it; the one function it needs is passed on to Windows) or as RM11Rnd.asi with an ASI loader.
   Built by tools/build_dll.py. With -DHOST it is a Lua program for the offline tests (tests/run_dll.sh). */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <mmsystem.h>
#include <string.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

/* ---- memory: through the system, so a wrong address gives nil and never a crash (as in Cheat Engine) ---- */
static int get(UINT_PTR a, void *to, size_t n) { SIZE_T r = 0; return ReadProcessMemory(GetCurrentProcess(), (void *)a, to, n, &r) && r == n; }
static int put(UINT_PTR a, const void *from, size_t n) {          /* also into code: the system lifts the write protection for the moment */
  SIZE_T r = 0;
  return WriteProcessMemory(GetCurrentProcess(), (void *)a, from, n, &r) && r == n;
}
#define ADDR(L) ((UINT_PTR)luaL_checkinteger(L, 1))
#define READ(name, type, push) static int name(lua_State *L) { type v; if (get(ADDR(L), &v, sizeof v)) { push; } else lua_pushnil(L); return 1; }
#define WRITE(name, type, value) static int name(lua_State *L) { type v = (type)value(L, 2); lua_pushboolean(L, put(ADDR(L), &v, sizeof v)); return 1; }
READ(l_readByte, unsigned char, lua_pushinteger(L, v))
READ(l_readSmallInteger, unsigned short, lua_pushinteger(L, v))
READ(l_readInteger, int, lua_pushinteger(L, lua_toboolean(L, 2) ? (lua_Integer)v : (lua_Integer)(unsigned)v))
READ(l_readQword, long long, lua_pushinteger(L, v))
READ(l_readFloat, float, lua_pushnumber(L, v))
WRITE(l_writeByte, unsigned char, luaL_checkinteger)
WRITE(l_writeSmallInteger, unsigned short, luaL_checkinteger)
WRITE(l_writeInteger, unsigned, luaL_checkinteger)
WRITE(l_writeQword, long long, luaL_checkinteger)
WRITE(l_writeFloat, float, luaL_checknumber)

static int l_readBytes(lua_State *L) {                            /* address, count, as a table */
  unsigned char b[4096]; lua_Integer n = luaL_checkinteger(L, 2);
  if (n < 1 || n > (lua_Integer)sizeof b || !get(ADDR(L), b, (size_t)n)) { lua_pushnil(L); return 1; }
  if (!lua_toboolean(L, 3)) { luaL_checkstack(L, (int)n, "readBytes"); for (int i = 0; i < n; i++) lua_pushinteger(L, b[i]); return (int)n; }
  lua_createtable(L, (int)n, 0);
  for (int i = 0; i < n; i++) { lua_pushinteger(L, b[i]); lua_rawseti(L, -2, i + 1); }
  return 1;
}
static int l_writeBytes(lua_State *L) {                           /* address, byte, byte, ... */
  unsigned char b[256]; int n = lua_gettop(L) - 1;
  luaL_argcheck(L, n >= 1 && n <= (int)sizeof b, 2, "1 to 256 bytes");
  for (int i = 0; i < n; i++) b[i] = (unsigned char)luaL_checkinteger(L, i + 2);
  int ok = put(ADDR(L), b, (size_t)n);
  FlushInstructionCache(GetCurrentProcess(), (void *)ADDR(L), (size_t)n);
  lua_pushboolean(L, ok); return 1;
}
static int l_readString(lua_State *L) {                           /* address, most characters */
  char b[256]; lua_Integer most = luaL_checkinteger(L, 2); int n = 0; UINT_PTR a = ADDR(L);
  if (most > (lua_Integer)sizeof b) most = sizeof b;
  for (; n < most; n++) { if (!get(a + n, b + n, 1)) { lua_pushnil(L); return 1; } if (!b[n]) break; }
  lua_pushlstring(L, b, (size_t)n); return 1;
}
static int l_alloc_near(lua_State *L) {                           /* address, size: memory for code that a 32-bit jump from there reaches */
  UINT_PTR base = ADDR(L); SIZE_T size = (SIZE_T)luaL_checkinteger(L, 2);
  for (UINT_PTR d = 0x10000; d < 0x70000000; d += 0x10000) {
    void *p = base > d ? VirtualAlloc((void *)(base - d), size, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE) : NULL;
    if (p) { lua_pushinteger(L, (lua_Integer)(UINT_PTR)p); return 1; }
  }
  lua_pushnil(L); return 1;
}
static int l_scan_code(lua_State *L) {                            /* module, bytes as a string: address if they are in its code exactly once */
  UINT_PTR base = ADDR(L), found = 0; size_t n; const char *want = luaL_checklstring(L, 2, &n); int count = 0;
  IMAGE_DOS_HEADER dos; IMAGE_NT_HEADERS nt;
  if (n && get(base, &dos, sizeof dos) && dos.e_magic == IMAGE_DOS_SIGNATURE && get(base + dos.e_lfanew, &nt, sizeof nt) && nt.Signature == IMAGE_NT_SIGNATURE) {
    for (int i = 0; i < nt.FileHeader.NumberOfSections; i++) {
      IMAGE_SECTION_HEADER s;
      if (!get(base + dos.e_lfanew + offsetof(IMAGE_NT_HEADERS, OptionalHeader) + nt.FileHeader.SizeOfOptionalHeader + i * sizeof s, &s, sizeof s)) break;
      if (!(s.Characteristics & IMAGE_SCN_MEM_EXECUTE) || s.Misc.VirtualSize < n) continue;
      char *b = HeapAlloc(GetProcessHeap(), 0, s.Misc.VirtualSize);
      if (b && get(base + s.VirtualAddress, b, s.Misc.VirtualSize))
        for (char *p = b, *end = b + s.Misc.VirtualSize - n + 1; p < end && (p = memchr(p, want[0], (size_t)(end - p))); p++)
          if (!memcmp(p, want, n)) { count++; found = base + s.VirtualAddress + (UINT_PTR)(p - b); }
      if (b) HeapFree(GetProcessHeap(), 0, b);
    }
  }
  if (count == 1) lua_pushinteger(L, (lua_Integer)found); else lua_pushnil(L);
  return 1;
}

/* ---- time, keys, sound ---- */
static int l_clock(lua_State *L) {
  LARGE_INTEGER f, c; QueryPerformanceFrequency(&f); QueryPerformanceCounter(&c);
  lua_pushnumber(L, (double)c.QuadPart / (double)f.QuadPart); return 1;
}
static int l_sleep(lua_State *L) { Sleep((DWORD)luaL_checkinteger(L, 1)); return 0; }
static int l_key_down(lua_State *L) { lua_pushboolean(L, GetAsyncKeyState((int)luaL_checkinteger(L, 1)) & 0x8000); return 1; }
static int l_in_front(lua_State *L) { DWORD p = 0; GetWindowThreadProcessId(GetForegroundWindow(), &p); lua_pushboolean(L, p == GetCurrentProcessId()); return 1; }
static DWORD WINAPI beeps(void *on) { if (on) Beep(880, 120); else { Beep(440, 90); Sleep(60); Beep(440, 90); } return 0; }
static int l_beep(lua_State *L) { HANDLE h = CreateThread(NULL, 0, beeps, (void *)(UINT_PTR)lua_toboolean(L, 1), 0, NULL); if (h) CloseHandle(h); return 0; }
static int l_module(lua_State *L) {                               /* the game: address, build time, size */
  UINT_PTR base = (UINT_PTR)GetModuleHandleA(NULL); IMAGE_NT_HEADERS *nt = (IMAGE_NT_HEADERS *)(base + ((IMAGE_DOS_HEADER *)base)->e_lfanew);
  lua_pushinteger(L, (lua_Integer)base); lua_pushinteger(L, nt->FileHeader.TimeDateStamp); lua_pushinteger(L, nt->OptionalHeader.SizeOfImage); return 3;
}

#define F(n) { #n, l_##n }
static const luaL_Reg api[] = { F(readByte), F(readSmallInteger), F(readInteger), F(readQword), F(readFloat), F(writeByte), F(writeSmallInteger), F(writeInteger),
  F(writeQword), F(writeFloat), F(readBytes), F(writeBytes), F(readString), F(alloc_near), F(scan_code), F(clock), F(sleep), F(key_down), F(in_front), F(beep),
  F(module), { NULL, NULL } };

#ifdef HOST
/* Real memory at the addresses the tests use. */
static int l_map(lua_State *L) {                                  /* address: a fresh 4 KB page there */
  UINT_PTR a = ADDR(L) & ~(UINT_PTR)0xFFF;
  VirtualAlloc((void *)(a & ~(UINT_PTR)0xFFFF), 0x10000, MEM_RESERVE, PAGE_EXECUTE_READWRITE);
  lua_pushboolean(L, VirtualAlloc((void *)a, 0x1000, MEM_COMMIT, PAGE_EXECUTE_READWRITE) != NULL); return 1;
}
static int l_unmap(lua_State *L) { lua_pushboolean(L, VirtualFree((void *)(ADDR(L) & ~(UINT_PTR)0xFFF), 0x1000, MEM_DECOMMIT)); return 1; }
static int l_call(lua_State *L) {                                 /* address, rcx, rdx: runs the code there */
  typedef lua_Integer (*fn)(lua_Integer, lua_Integer);
  lua_pushinteger(L, ((fn)ADDR(L))(luaL_checkinteger(L, 2), luaL_checkinteger(L, 3))); return 1;
}
static const luaL_Reg host[] = { F(map), F(unmap), F(call), { NULL, NULL } };
int main(int argc, char **argv) {
  lua_State *L = luaL_newstate(); luaL_openlibs(L);
  luaL_newlib(L, api); luaL_setfuncs(L, host, 0); lua_setglobal(L, "RM11_HOST");
  lua_createtable(L, argc, 0); for (int i = 1; i < argc; i++) { lua_pushstring(L, argv[i]); lua_rawseti(L, -2, i - 1); } lua_setglobal(L, "arg");
  if (argc < 2 || luaL_dofile(L, argv[1])) { puts(argc < 2 ? "file?" : lua_tostring(L, -1)); return 1; }
  return 0;
}
#else
#include "embedded.h"                                             /* ce_lua, table_lua, rm11_lua: made by tools/build_dll.py */
static HMODULE self;
static int l_script(lua_State *L) {                               /* name: the script as a function */
  const char *n = luaL_checkstring(L, 1);
  for (int i = 0; embedded[i].name; i++)
    if (!strcmp(n, embedded[i].name)) { if (luaL_loadbufferx(L, (const char *)embedded[i].text, embedded[i].size, embedded[i].chunk, "t")) return lua_error(L); return 1; }
  return luaL_error(L, "no script %s", n);
}
static DWORD WINAPI run(void *unused) {
  char path[MAX_PATH]; (void)unused;
  DWORD n = GetModuleFileNameA(self, path, MAX_PATH); char *cut = n && n < MAX_PATH ? strrchr(path, '\\') : NULL;
  if (!cut) return 0;
  cut[1] = 0;
  lua_State *L = luaL_newstate(); if (!L) return 0;
  timeBeginPeriod(1);
  luaL_openlibs(L);
  luaL_newlib(L, api); lua_pushcfunction(L, l_script); lua_setfield(L, -2, "script"); lua_pushstring(L, path); lua_setfield(L, -2, "folder"); lua_setglobal(L, "RM11_DLL");
  lua_pushcfunction(L, l_script); lua_pushstring(L, "ce");
  if (lua_pcall(L, 1, 1, 0) || lua_pcall(L, 0, 0, 0)) OutputDebugStringA(lua_tostring(L, -1));
  lua_close(L); timeEndPeriod(1);
  return 0;
}
typedef HRESULT (WINAPI *create_fn)(HINSTANCE, DWORD, const void *, void **, void *);
__declspec(dllexport) HRESULT WINAPI DirectInput8Create(HINSTANCE a, DWORD b, const void *c, void **d, void *e) {
  static create_fn real;
  if (!real) {
    char p[MAX_PATH]; UINT n = GetSystemDirectoryA(p, MAX_PATH - 16);
    if (n && n < MAX_PATH - 16) { strcpy(p + n, "\\dinput8.dll"); HMODULE h = LoadLibraryA(p); if (h) real = (create_fn)(void *)GetProcAddress(h, "DirectInput8Create"); }
  }
  return real ? real(a, b, c, d, e) : E_FAIL;
}
BOOL WINAPI DllMain(HINSTANCE h, DWORD why, LPVOID unused) {
  (void)unused;
  if (why == DLL_PROCESS_ATTACH) {
    HMODULE pin; self = h; DisableThreadLibraryCalls(h);
    GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, (const char *)h, &pin);
    HANDLE t = CreateThread(NULL, 0, run, NULL, 0, NULL); if (t) CloseHandle(t);
  }
  return TRUE;
}
#endif
