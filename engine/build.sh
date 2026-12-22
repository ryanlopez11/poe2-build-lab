#!/usr/bin/env bash
# Builds the Build Book's Path of Building engine into buildbook/site/engine/.
#   engine/build.sh            native test build + data pack (needs ../setup.sh first, clang or gcc)
#   engine/build.sh --native   only the native test build (tests/engine)
#   engine/build.sh --wasm     also rebuilds engine.wasm (downloads the Emscripten SDK, ~1.6 GB, first time only)
# engine.wasm only changes when src/host.c, patches/ or versions.lock change. The data pack changes with every
# PoB update, lab.lua / fight.lua change, or engine Lua change.
set -euo pipefail
E="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(dirname "$E")"
V="$ROOT/vendor/engine"; OUT="$ROOT/buildbook/site/engine"
mkdir -p "$V" "$OUT" "$E/build"
# shellcheck disable=SC1090
source <(grep -E '^[A-Z0-9_]+=' "$E/versions.lock" | sed -E 's/^([A-Z0-9_]+)=(.*)$/\1="\2"/')
[ -d "$ROOT/vendor/PathOfBuilding-PoE2/src" ] || { echo "Run ./setup.sh first" >&2; exit 1; }

if [ "$(cat "$V/.lua_commit" 2>/dev/null)" != "$LUA_COMMIT $(cat "$E"/patches/*.patch | cksum)" ]; then
  rm -rf "$V/lua"; git init -q "$V/lua"
  git -C "$V/lua" fetch -q --depth 1 "$LUA_REPO" "$LUA_COMMIT"
  git -C "$V/lua" -c advice.detachedHead=false checkout -q FETCH_HEAD
  for p in "$E"/patches/*.patch; do git -C "$V/lua" apply "$p"; done
  echo "$LUA_COMMIT $(cat "$E"/patches/*.patch | cksum)" > "$V/.lua_commit"
fi
[ -d "$V/zlib" ] || git -c advice.detachedHead=false clone -q --depth 1 -b "$ZLIB_TAG" "$ZLIB_REPO" "$V/zlib"

SRC=("$E/src/host.c" "$ROOT/vendor/luautf8/lutf8lib.c")
for f in "$V"/lua/*.c; do case "$f" in */lua.c|*/ltests.c) ;; *) SRC+=("$f") ;; esac; done
for f in adler32 crc32 deflate inflate inftrees inffast trees zutil compress; do SRC+=("$V/zlib/$f.c"); done
FLAGS=(-w -DLUA_COMPAT_ALL -I"$V/lua" -I"$V/zlib")

# luaconf.h includes emscripten.h even in a native build
mkdir -p "$V/shim"; printf '#define EM_ASM(...)\n#define EMSCRIPTEN_KEEPALIVE\n' > "$V/shim/emscripten.h"
"${CC:-cc}" -O2 -DLUA_USE_POSIX -DHAVE_UNISTD_H -I"$V/shim" "${FLAGS[@]}" "${SRC[@]}" -o "$E/build/engine-native" -lm

[ "${1:-}" = "--native" ] && exit 0
if [ "${1:-}" = "--wasm" ]; then
  [ -d "$V/emsdk" ] || git clone -q --depth 1 "$EMSDK_REPO" "$V/emsdk"
  "$V/emsdk/emsdk" install "$EMSDK_VERSION" >/dev/null && "$V/emsdk/emsdk" activate "$EMSDK_VERSION" >/dev/null
  # shellcheck disable=SC1091
  source "$V/emsdk/emsdk_env.sh" 2>/dev/null
  emcc -O3 -flto "${FLAGS[@]}" "${SRC[@]}" -o "$OUT/engine.mjs" -sMODULARIZE -sEXPORT_ES6 -sENVIRONMENT=worker,node \
    -sALLOW_MEMORY_GROWTH -sMAXIMUM_MEMORY=2GB -sMEMORY_GROWTH_LINEAR_STEP=32MB -sSTACK_SIZE=2MB -sMALLOC=mimalloc \
    -sFORCE_FILESYSTEM -sSUPPORT_LONGJMP=wasm -sEXPORTED_RUNTIME_METHODS=ccall,FS,HEAPU8
fi
python3 "$E/pack.py" "$OUT"
