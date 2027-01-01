"""Build the DLL version (no Cheat Engine needed) and the program for its offline tests.
  python tools/build_dll.py LUA_SOURCE_FOLDER [--host]
LUA_SOURCE_FOLDER: unpacked lua-5.3.6.tar.gz from https://www.lua.org/ftp/ (sha256 fc5fd69bb8736323f026672b1b7235da613d7177e72558893a0bdcd320466d60)
Needs the 64-bit MinGW gcc. Result: work/dll/out/dinput8.dll, with --host only work/dll/out/host.exe.
The shop places come from the table and the script from lua/rm11.lua, so both versions stay the same."""
import html, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'work' / 'dll' / 'out'
FLAGS = ['-O2', '-Wall', '-Wextra', '-std=gnu99', '-fno-strict-aliasing']

def table_scripts():
    """Lua text: id -> what the line of the table writes when it is turned on and off"""
    ct = (ROOT / 'RM11_WeaponRandomizer.CT').read_text('utf-8')
    out = []
    for entry in re.findall(r'<ID>(\d+)</ID>(.*?)(?=<ID>|\Z)', ct, re.S):
        m = re.search(r'<AssemblerScript>\[ENABLE\](.*?)\[DISABLE\](.*?)</AssemblerScript>', entry[1], re.S)
        if m and (m[1] + m[2]).strip():
            on, off = (html.unescape(x).replace('\r\n', '\n') for x in m.groups())
            out.append('[%s] = { on = [==[%s]==], off = [==[%s]==] },' % (entry[0], on, off))
    assert len(out) == 1, 'expected one line with code (ID 21), found %d' % len(out)
    return 'return { ' + '\n'.join(out) + ' }'

def run(*c):
    r = subprocess.run([str(x) for x in c], capture_output=True, text=True)
    if r.returncode or r.stderr.strip():
        print(r.stderr.strip())
    if r.returncode:
        sys.exit('failed: ' + ' '.join(map(str, c))[:200])

def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if len(args) != 1:
        sys.exit(__doc__)
    src = pathlib.Path(args[0]).resolve() / 'src'
    obj = OUT / 'obj'
    obj.mkdir(parents=True, exist_ok=True)
    (OUT / 'table.lua').write_text(table_scripts(), 'utf-8', newline='\n')
    files = [f for f in sorted(src.glob('*.c')) if f.name not in ('lua.c', 'luac.c')]
    def compile_one(f):
        o = obj / (f.stem + '.o')
        if not o.exists() or o.stat().st_mtime < f.stat().st_mtime:
            run('gcc', '-c', '-O2', '-std=gnu99', f, '-o', o)
        return o
    with ThreadPoolExecutor(4) as pool:
        objects = list(pool.map(compile_one, files))
    c = ROOT / 'dll' / 'rm11rnd.c'
    if '--host' in sys.argv:
        run('gcc', *FLAGS, '-DHOST', '-include', 'stdio.h', '-I', src, c, *objects, '-static', '-Wl,--image-base,0x7FF600000000', '-lwinmm', '-o', OUT / 'host.exe')
        return print('wrote', OUT / 'host.exe')
    text = '#include <stddef.h>\n'
    parts = [('ce', ROOT / 'dll' / 'ce.lua'), ('table', OUT / 'table.lua'), ('rm11', ROOT / 'lua' / 'rm11.lua')]
    for name, f in parts:
        b = f.read_bytes().replace(b'\r\n', b'\n')
        text += 'static const unsigned char %s_lua[] = {%s};\n' % (name, ','.join(map(str, b)))
    text += 'static const struct { const char *name, *chunk; const unsigned char *text; size_t size; } embedded[] = {%s {0,0,0,0} };\n' % ''.join(
        ' {"%s","@%s",%s_lua,sizeof %s_lua},' % (n, f.name, n, n) for n, f in parts)
    (obj / 'embedded.h').write_text(text, 'ascii')
    run('gcc', *FLAGS, '-shared', '-s', '-I', src, '-I', obj, c, *objects, '-static', '-lwinmm', '-o', OUT / 'dinput8.dll')
    print('wrote', OUT / 'dinput8.dll', (OUT / 'dinput8.dll').stat().st_size, 'bytes')

if __name__ == '__main__':
    main()
