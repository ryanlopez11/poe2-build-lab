#!/usr/bin/env python3
"""Check item filters for BaseType / Class names the game does not know.

  python3 tools/filtercheck.py FILE.filter [FILE ...]
  python3 tools/filtercheck.py --update-from /path/to/repoe-poe2/data   (refresh the name list)

The game refuses to load a filter at the FIRST unknown name ("Unable to parse parameter for
BaseType rule: No base types found exactly matching ..."), so one stale name breaks the whole file.
Names come from filters/gamedata/names.json (RePoE snapshot of the game files) plus
filters/gamedata/overrides.json (renames newer than the snapshot, each with a source).

Rules checked (commented-out lines are ignored, like the game does):
  BaseType == "X"   X must be an exact base type name (case-insensitive; GOTCHAS #87)
  BaseType "X"      X must be part of at least one base type name (the game matches substrings)
  Class == / Class  same, against item class names
Exit code 1 if anything is unknown. tools/filter.py runs this on every file it writes.
"""
import argparse, json, os, re, shlex, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GD = os.path.join(ROOT, "filters", "gamedata")
RULE = re.compile(r"^\s*(BaseType|Class)\s*(==|=|!=|!)?\s*(.*)$")


def load_names():
    n = json.load(open(os.path.join(GD, "names.json"), encoding="utf-8"))
    o = json.load(open(os.path.join(GD, "overrides.json"), encoding="utf-8"))
    removed = {e["name"] for e in o.get("removed", [])}
    bases = (set(n["baseTypes"]) | {e["name"] for e in o.get("added", [])}) - removed
    classes = set(n["classes"]) | {e["name"] for e in o.get("addedClasses", [])}
    return {"BaseType": bases, "Class": classes}, removed, n.get("gameVersion", "?")


def strip_comment(s):
    """Drop a trailing # comment that is outside quotes."""
    q = False
    for i, ch in enumerate(s):
        if ch == '"':
            q = not q
        elif ch == "#" and not q:
            return s[:i]
    return s


def check_text(text, names, removed):
    """Return [(line_no, kind, value, why)] for every unknown name."""
    bad = []
    lower = {k: [s.lower() for s in v] for k, v in names.items()}
    lower_set = {k: set(v) for k, v in lower.items()}
    for i, line in enumerate(text.splitlines(), 1):
        if line.lstrip().startswith("#"):
            continue
        m = RULE.match(line)
        if not m:
            continue
        kind, op, rest = m.group(1), m.group(2) or "", strip_comment(m.group(3))
        try:
            vals = shlex.split(rest)
        except ValueError:
            bad.append((i, kind, rest, "unbalanced quotes"))
            continue
        for v in vals:
            if op == "==":  # exact, but case-insensitive: game data has "Fist Of Kalguur", NeverSink "Fist of Kalguur" loads
                ok = v.lower() in lower_set[kind]
            else:  # substring match, case-insensitive
                ok = any(v.lower() in s for s in lower[kind])
            if not ok:
                why = "renamed/removed in game (see filters/gamedata/overrides.json)" if v in removed else "not in game data"
                bad.append((i, kind, v, why))
    return bad


def update_from(datadir, version, date):
    b = json.load(open(os.path.join(datadir, "base_items.json"), encoding="utf-8"))
    c = json.load(open(os.path.join(datadir, "item_classes.json"), encoding="utf-8"))
    out = {"source": "https://github.com/repoe-fork/poe2 data/base_items.json + data/item_classes.json",
           "gameVersion": version, "snapshotDate": date,
           "note": "Names only. Written by tools/filtercheck.py --update-from. Renames newer than this snapshot go in filters/gamedata/overrides.json.",
           "baseTypes": sorted({v["name"] for v in b.values() if v.get("name")}),
           "classes": sorted({v["name"] for v in c.values() if v.get("name")})}
    json.dump(out, open(os.path.join(GD, "names.json"), "w", encoding="utf-8"), indent=0, ensure_ascii=False)
    print(f"names.json: {len(out['baseTypes'])} base types, {len(out['classes'])} classes (game {version})")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("files", nargs="*")
    p.add_argument("--update-from", help="RePoE poe2 data folder (has base_items.json, item_classes.json)")
    p.add_argument("--version", default="?", help="game version of that data (with --update-from)")
    p.add_argument("--date", default="?", help="snapshot date (with --update-from)")
    a = p.parse_args()
    if a.update_from:
        update_from(a.update_from, a.version, a.date)
        return
    names, removed, ver = load_names()
    total = 0
    for f in a.files:
        bad = check_text(open(f, encoding="utf-8-sig").read(), names, removed)
        total += len(bad)
        for ln, kind, v, why in bad:
            print(f"{f}:{ln}: {kind} \"{v}\": {why}")
    print(f"filtercheck: {len(a.files)} file(s), {total} unknown name(s) (game data {ver} + overrides)")
    sys.exit(1 if total else 0)


if __name__ == "__main__":
    main()
