#!/usr/bin/env python3
"""Packs everything the browser engine reads into one gzip file: python3 engine/pack.py OUT_DIR

Layout: 4-byte little-endian length, JSON [[path, size], ...], then the files back to back. Also writes
pack.json: {"v": content hash, "pob": version, "bytes": size} (the app downloads the pack again only when v changes).
Every Lua file is compiled first with the engine's own Lua, so new PoB syntax it can't read fails here, not in the app.
"""
import gzip, hashlib, json, os, re, struct, subprocess, sys

E = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(E)
POB = os.path.join(ROOT, 'vendor/PathOfBuilding-PoE2')
SKIP = {'runtime/lua/sha1/lua53_ops.lua'}  # Lua 5.3 only, never loaded


def lua_files(top):
    for d, dirs, files in os.walk(os.path.join(POB, top)):
        dirs.sort()
        for f in sorted(files):
            if f.endswith('.lua'):
                yield os.path.relpath(os.path.join(d, f), POB)


def collect():
    main = open(os.path.join(POB, 'src/GameVersions.lua'), encoding='utf-8').read()
    tree = re.search(r'treeVersionList = \{([^}]*)\}', main).group(1).split(',')[-1].strip(' "')
    files = {}
    for f in [p for top in ('src/Modules', 'src/Classes', 'src/Data', f'src/TreeData/{tree}', 'runtime/lua') for p in lua_files(top)]:
        files[f] = os.path.join(POB, f)
    for f in sorted(os.listdir(os.path.join(POB, 'src'))):
        if f.endswith('.lua'):
            files['src/' + f] = os.path.join(POB, 'src', f)
    files['manifest.xml'] = os.path.join(POB, 'manifest.xml')
    for f in ('prelude.lua', 'api.lua'):
        files['lab/' + f] = os.path.join(E, 'src', f)
    for f in ('lab.lua', 'fight.lua'):
        files['lab/' + f] = os.path.join(ROOT, 'lua', f)
    files['lab/configs/standard.json'] = os.path.join(ROOT, 'configs/standard.json')
    return {k: v for k, v in files.items() if k not in SKIP}, tree


def licenses():
    """The notices the MIT and zlib licenses ask to ship with the engine."""
    def tail(path, start):
        t = open(os.path.join(ROOT, path), encoding='utf-8').read()
        return t[t.index(start):].split('*/')[0]
    zlib = open(os.path.join(ROOT, 'vendor/engine/zlib/LICENSE'), encoding='utf-8').read()
    lua = re.sub(r'(?m)^\* ?', '', tail('vendor/engine/lua/lua.h', '* Copyright (C) 1994'))
    lua = lua.replace('*' * 77, '').rstrip('* \n/') + '\n'
    parts = [('Path of Building Community (PoE2)', open(os.path.join(POB, 'LICENSE.md'), encoding='utf-8').read()),
             ('Lua 5.2 (atty303/lua fork, changed further in engine/patches)', lua),
             ('luautf8', open(os.path.join(ROOT, 'vendor/luautf8/LICENSE'), encoding='utf-8').read()), ('zlib', zlib)]
    return '\n'.join(f"{'=' * 80}\n{name}\n{'=' * 80}\n{text.strip()}\n" for name, text in parts)


def main():
    out = sys.argv[1]
    files, tree = collect()
    lua = '\n'.join(v for k, v in files.items() if k.endswith('.lua'))
    r = subprocess.run([os.path.join(E, 'build/engine-native'), '--check'], input=lua, text=True, capture_output=True)
    if r.returncode:
        sys.exit("The engine's Lua can't read these files (new LuaJIT syntax? extend engine/patches/):\n" + r.stdout)
    index, blob = [], []
    for name, path in files.items():
        data = open(path, 'rb').read()
        index.append([name, len(data)])
        blob.append(data)
    head = json.dumps(index, separators=(',', ':')).encode()
    raw = struct.pack('<I', len(head)) + head + b''.join(blob)
    packed = gzip.compress(raw, 9, mtime=0)
    open(os.path.join(out, 'pob.pack'), 'wb').write(packed)
    open(os.path.join(out, 'LICENSES.txt'), 'w', encoding='utf-8').write(licenses())
    wasm = open(os.path.join(out, 'engine.wasm'), 'rb').read() if os.path.exists(os.path.join(out, 'engine.wasm')) else b''
    pob = re.search(r'<Version number="([^"]+)"', open(files['manifest.xml'], encoding='utf-8').read()).group(1)
    info = {'v': hashlib.sha256(raw + wasm).hexdigest()[:12], 'pob': pob, 'bytes': len(packed)}
    json.dump(info, open(os.path.join(out, 'pack.json'), 'w'))
    print(f"pob.pack: PoB {pob}, tree {tree}, {len(index)} files, {len(raw) / 1e6:.1f} MB -> {len(packed) / 1e6:.1f} MB, version {info['v']}")


if __name__ == '__main__':
    main()
