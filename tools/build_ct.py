"""Put lua/rm11.lua into the <LuaScript> part of RM11_WeaponRandomizer.CT, and its VERSION into the top line.
  python tools/build_ct.py            write the table
  python tools/build_ct.py --check    only say whether the table is up to date (exit 1 if not)
  python tools/build_ct.py --extract  the other way: table -> lua/rm11.lua (after editing in Cheat Engine)
The rest of the table is left byte for byte as it is."""
import html, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
CT, LUA = ROOT / 'RM11_WeaponRandomizer.CT', ROOT / 'lua' / 'rm11.lua'
PART = re.compile(rb'(<LuaScript>)(.*?)(</LuaScript>)', re.S)
TITLE = re.compile(rb'(<ID>21</ID>\s*<Description>)[^<]*(</Description>)')

def escape(s):
    return s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')

def main():
    ct = CT.read_bytes()
    found = PART.findall(ct)
    if len(found) != 1:
        sys.exit('expected one LuaScript part, found %d' % len(found))
    eol = b'\r\n' if b'\r\n' in found[0][1] else b'\n'
    if '--extract' in sys.argv:
        text = html.unescape(found[0][1].decode('utf-8')).replace('\r\n', '\n')
        LUA.write_bytes(text.encode('utf-8'))
        return print('wrote', LUA)
    text = LUA.read_bytes().decode('utf-8').replace('\r\n', '\n')
    new = PART.sub(lambda m: m[1] + escape(text).encode('utf-8').replace(b'\n', eol) + m[3], ct)
    version = re.search(r'^local VERSION = "([^"]+)"', text, re.M)[1]
    title = escape('""%s -- press CTRL-A to start --""' % version).encode('utf-8')
    new, n = TITLE.subn(lambda m: m[1] + title + m[2], new)
    if n != 1:
        sys.exit('expected one top line (ID 21), found %d' % n)
    ids = set(re.findall(r'<ID>(\d+)</ID>', ct.decode('utf-8')))
    missing = set(re.findall(r'getMemoryRecordByID\((\d+)\)', text)) - ids
    if missing:
        sys.exit('the Lua uses table entries that do not exist: ' + ', '.join(sorted(missing)))
    if '--check' in sys.argv:
        if new != ct:
            sys.exit('the table is not up to date: run tools/build_ct.py')
        return print('table is up to date')
    CT.write_bytes(new)
    print('wrote', CT)

if __name__ == '__main__':
    main()
