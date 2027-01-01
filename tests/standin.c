/* Stand-in for the game: real memory image of game.exe at its real address, a Mega Man made of zeros, and the real DLL file.
   standin.exe DLL IMAGE CASE   (CASE: normal | late | version | table). No window, no real keys: the DLL's questions about keys are answered here. */
#include <windows.h>
#include <stdio.h>
#include <string.h>
#define BASE ((BYTE *)0x140000000)
#define SIZE 0xD08000
#define CODE 0x9AF000
static volatile int keys, front = 1, beep_on, beep_off;
static SHORT WINAPI my_key(int k) { return keys && (k == 0x11 || k == VK_F8) ? (SHORT)0x8000 : 0; }
static DWORD WINAPI my_thread(HWND w, DWORD *p) { (void)w; *p = front ? GetCurrentProcessId() : 4; return 1; }
static BOOL WINAPI my_beep(DWORD f, DWORD ms) { (void)ms; if (f > 600) beep_on++; else beep_off++; return TRUE; }
static void swap(HMODULE m, const char *name, void *to) {
  BYTE *b = (BYTE *)m; IMAGE_NT_HEADERS *nt = (IMAGE_NT_HEADERS *)(b + ((IMAGE_DOS_HEADER *)b)->e_lfanew); DWORD old;
  IMAGE_IMPORT_DESCRIPTOR *d = (IMAGE_IMPORT_DESCRIPTOR *)(b + nt->OptionalHeader.DataDirectory[1].VirtualAddress);
  for (; d->Name; d++) for (int i = 0; ((ULONGLONG *)(b + d->OriginalFirstThunk))[i]; i++) {
    ULONGLONG n = ((ULONGLONG *)(b + d->OriginalFirstThunk))[i]; void **f = (void **)(b + d->FirstThunk) + i;
    if (!(n >> 63) && !strcmp((char *)b + n + 2, name)) { VirtualProtect(f, 8, PAGE_READWRITE, &old); *f = to; return; }
  }
  printf("not imported: %s\n", name);
}
static BYTE *page(ULONGLONG a, SIZE_T n) { return VirtualAlloc((void *)a, n, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE); }
static int differ(const BYTE *image, int show) { int n = 0; for (DWORD i = 0x1000; i < CODE; i++) if (BASE[i] != image[i]) { if (show && n < 4) printf("  +%lX is %02X, was %02X\n", i, BASE[i], image[i]); n++; } return n; }
static int bad; static void check(const char *what, int ok) { printf("%s %s\n", ok ? "ok   " : "FAIL ", what); bad += !ok; }
static void press(void) { keys = 1; Sleep(80); keys = 0; Sleep(700); }
int main(int argc, char **argv) {
  if (argc < 4) return 2;
  setvbuf(stdout, NULL, _IONBF, 0);
  const char *c = argv[3]; DWORD old, got; BYTE *image = VirtualAlloc(NULL, SIZE, MEM_COMMIT, PAGE_READWRITE);
  HANDLE f = CreateFileA(argv[2], GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
  if (!ReadFile(f, image, SIZE, &got, NULL) || got != SIZE || VirtualAlloc(BASE, SIZE, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE) != BASE) { puts("no image"); return 2; }
  BYTE *mgr = page(0x10000000, 0x1000), *pl = page(0x20000000, 0x4000), *gear = page(0x30000000, 0x1000), *inv = page(0x40000000, 0x5000), *scene = page(0x50000000, 0x1000);
  *(BYTE **)(image + 0xC3EFA8) = mgr; *(BYTE **)(image + 0xB87A58) = gear; *(BYTE **)(image + 0xC3F710) = inv; *(BYTE **)(image + 0xB87690) = scene;
  *(BYTE **)pl = BASE + 0xA161E0; *(DWORD *)(pl + 0x10) = 0x14C62; *(int *)(pl + 0x183C) = 28; pl[0x2A10] = 1; *(int *)(pl + 0x1844) = 1;
  *(BYTE **)(mgr + 0x1D0) = pl; *(BYTE **)(mgr + 0x1D8) = pl; gear[0x4B8] = 3; *(int *)(inv + 0x388C) = 2;
  static const DWORD shop[] = { 0x235374, 0x235380, 0x235399, 0x2353B2, 0x2353CB, 0x2353FC, 0x235423, 0x23543C, 0x235455, 0x23546E, 0x235487 };
  if (!strcmp(c, "version")) *(DWORD *)(image + *(DWORD *)(image + 60) + 8) ^= 1;
  if (!strcmp(c, "table")) for (int i = 0; i < 11; i++) memcpy(image + shop[i], "\xB0\x01\x90", 3);
  memcpy(BASE, image, SIZE);
  if (!strcmp(c, "late")) for (DWORD i = 0x1000; i < CODE; i++) BASE[i] ^= 0x5A;
  else VirtualProtect(BASE + 0x1000, CODE - 0x1000, PAGE_EXECUTE_READ, &old);
  *(BYTE **)(__readgsqword(0x60) + 0x10) = BASE;          /* this program now looks like the game */
  HMODULE m = LoadLibraryA(argv[1]); if (!m) { printf("DLL not loaded: %lu\n", GetLastError()); return 1; }
  swap(m, "GetAsyncKeyState", my_key); swap(m, "GetWindowThreadProcessId", my_thread); swap(m, "Beep", my_beep);
  typedef HRESULT (WINAPI *create)(HINSTANCE, DWORD, const void *, void **, void *); create di = (create)(void *)GetProcAddress(m, "DirectInput8Create");
  static const GUID id = { 0xBF798031, 0x483A, 0x4DA2, { 0xAA, 0x99, 0x5D, 0x64, 0xED, 0x36, 0x97, 0x00 } }; void *o = NULL;
  check("DirectInput8Create is passed on to Windows", di && di((HINSTANCE)GetModuleHandleA("kernel32.dll"), 0x800, &id, &o, NULL) == 0 && o);
  Sleep(800);
  if (!strcmp(c, "late")) { press(); check("nothing happens before the code is unpacked", beep_on == 0); memcpy(BASE, image, SIZE); VirtualProtect(BASE + 0x1000, CODE - 0x1000, PAGE_EXECUTE_READ, &old); Sleep(300); }
  check("loading it changes no code", !differ(image, 1));
  if (!strcmp(c, "version") || !strcmp(c, "table")) { press(); check("another version / the table is on: does nothing", !differ(image, 1) && !beep_on); return bad; }
  front = 0; press(); check("keys for another window do not count", !beep_on && !differ(image, 1)); front = 1;
  for (int round = 1; round <= 3; round++) {
    press(); int n = differ(image, 0);
    printf("      on: %d bytes of code changed, weapon %d, beeps %d\n", n, *(int *)(pl + 0x341C), beep_on);
    check("on: shop, prices, Rush and the calls for more shots", beep_on == round && !memcmp(BASE + 0x235374, "\xB0\x01\x90", 3) && BASE[0x911686 + 2] == 0xD2 && BASE[0x247E37] == 0x90 && memcmp(BASE + 0x270D42, image + 0x270D42, 5));
    Sleep(1200); check("weapons are unlocked", *(WORD *)(inv + 0x3C70) != 0);
    if (round == 3) {                                     /* a mark instead of the weapon: the next roll writes over it, also when it picks the same weapon */
      int *w = (int *)(pl + 0x341C), t = 0; *w = 99; while (*w == 99 && t < 340) { Sleep(100); t++; }
      printf("      next roll %.1f s later: weapon %d\n", 1.9 + t / 10.0, *w); check("a new roll after 30 seconds", *w >= 0 && *w <= 8 && t > 260 && t < 320);
    }
    press(); check("off: all code is the game's own again", beep_off == 2 * round && !differ(image, 1));
  }
  return bad;
}
