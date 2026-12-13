#!/usr/bin/env bash
# One-command setup: builds pinned LuaJIT + luautf8 and checks out pinned Path of Building (PoE2)
# into ./vendor, then applies ./patches. Safe to re-run.
# Needs: git, make, gcc. Linux or macOS (on Windows use WSL).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck disable=SC1091
source <(grep -E '^[A-Z0-9_]+=' "$ROOT/versions.lock" | sed -E 's/^([A-Z0-9_]+)=(.*)$/\1="\2"/')
V="$ROOT/vendor"; RT="$V/rt"
mkdir -p "$V"

fetch_commit() { # dir repo commit
  local dir=$1 repo=$2 rev=$3
  if [ ! -d "$dir/.git" ]; then git init -q "$dir"; git -C "$dir" remote add origin "$repo"; fi
  if ! git -C "$dir" cat-file -e "$rev^{commit}" 2>/dev/null; then
    git -C "$dir" fetch -q --depth 1 origin "$rev"
  fi
  git -C "$dir" -c advice.detachedHead=false checkout -q -f "$rev"
}

echo "== LuaJIT $LUAJIT_COMMIT"
if [ ! -x "$RT/bin/luajit" ] || [ "$(cat "$RT/.luajit_commit" 2>/dev/null)" != "$LUAJIT_COMMIT" ]; then
  fetch_commit "$V/LuaJIT" "$LUAJIT_REPO" "$LUAJIT_COMMIT"
  # LuaJIT derives its version from git history; a shallow fetch lacks it, so give it a fixed one
  [ -f "$V/LuaJIT/.relver" ] || echo "0" > "$V/LuaJIT/.relver"
  make -C "$V/LuaJIT" -j"$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)" PREFIX="$RT" >/dev/null
  make -C "$V/LuaJIT" install PREFIX="$RT" >/dev/null
  ln -sf "$(ls "$RT"/bin/luajit-* | head -1)" "$RT/bin/luajit"
  echo "$LUAJIT_COMMIT" > "$RT/.luajit_commit"
fi

echo "== luautf8 $LUAUTF8_TAG"
if [ ! -f "$RT/lib/lua/5.1/lua-utf8.so" ]; then
  [ -d "$V/luautf8/.git" ] || git clone -q "$LUAUTF8_REPO" "$V/luautf8"
  git -C "$V/luautf8" -c advice.detachedHead=false checkout -q "$LUAUTF8_TAG"
  mkdir -p "$RT/lib/lua/5.1"
  SOFLAGS="-shared"; [ "$(uname)" = "Darwin" ] && SOFLAGS="-bundle -undefined dynamic_lookup"
  cc -O2 -fPIC $SOFLAGS -I"$RT/include/luajit-2.1" "$V/luautf8/lutf8lib.c" -o "$RT/lib/lua/5.1/lua-utf8.so"
fi

echo "== Path of Building $POB_COMMIT"
fetch_commit "$V/PathOfBuilding-PoE2" "$POB_REPO" "$POB_COMMIT"
for p in "$ROOT"/patches/*.patch; do
  echo "   patch $(basename "$p")"
  git -C "$V/PathOfBuilding-PoE2" apply "$p"
done

echo "== smoke test"
"$ROOT/bin/lab" "$ROOT/lua/selftest.lua"
echo "Setup OK."
