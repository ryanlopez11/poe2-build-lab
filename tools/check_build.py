#!/usr/bin/env python3
"""Check a PoE2 Build Planner .build file against GGG's documented schema (version 1, experimental,
https://www.pathofexile.com/developer/docs/game#buildplanner) and, if the PoB checkout is present, that every
passive / ascendancy / gem / inventory id exists in Path of Building's copy of the game data.
Usage: python3 tools/check_build.py FILE.build [FILE.build ...]"""
import json, re, sys, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
POB = os.path.join(ROOT, "vendor", "PathOfBuilding-PoE2", "src")
COLOURS = {"red", "orange", "yellow", "green", "blue", "indigo", "violet", "black", "white", "grey", "bronze",
           "silver", "gold", "unique"}
FONTS = {"r", "b", "i", "u", "s", "m", "l"}


def pob_sets():
    if not os.path.isdir(POB):
        return None
    tree = open(os.path.join(POB, "TreeData", "1_0", "tree.lua"), encoding="utf-8").read()
    gems = open(os.path.join(POB, "Data", "Gems.lua"), encoding="utf-8").read()
    inv = open(os.path.join(POB, "Data", "InventorySlots.lua"), encoding="utf-8").read()
    # nodes that need an ascendancy notable first (Oracle's The Unseen Path etc., GOTCHAS #53/#87)
    locked = set()
    for m in re.finditer(r'stringId="([^"]+)"(.*?)(?=stringId=|\Z)', tree, re.S):
        if re.search(r'unlockConstraint=\{\s*ascendancy=', m.group(2)):
            locked.add(m.group(1))
    return {
        "locked": locked,
        "passive": set(re.findall(r'stringId="([^"]+)"', tree)),
        "ascendancy": set(re.findall(r'internalId="([^"]+)"', tree)),
        "gem": set(re.findall(r'gameId = "([^"]+)"', gems)),
        "inventory": set(re.findall(r'id = "([^"]+)"', inv)),
    }


def check_markup(s, where, errs):
    depth = 0
    for ch in s:
        depth += ch == "{"
        depth -= ch == "}"
        if depth < 0:
            errs.append(f"{where}: unbalanced }}")
            return
    if depth:
        errs.append(f"{where}: unbalanced {{")
    for tag in re.findall(r"<([^<>{}]+)>\{", s):
        if tag not in COLOURS and tag not in FONTS and not re.fullmatch(r"rgb\(\s*\d+\s*,\s*\d+\s*,\s*\d+\s*\)", tag):
            errs.append(f"{where}: unknown markup tag <{tag}>")


def check_interval(v, where, errs):
    if v is None:
        return
    if isinstance(v, int) and v >= 0:
        return
    if isinstance(v, list) and len(v) == 2 and all(isinstance(x, int) and x >= 0 for x in v) and v[0] <= v[1]:
        return
    errs.append(f"{where}: level_interval must be a uint or [min, max] with min <= max, got {v!r}")


def check(path):
    errs, ids = [], pob_sets()
    d = json.load(open(path, encoding="utf-8"))
    allowed = {"name", "author", "link", "description", "ascendancy", "passives", "skills", "inventory_slots"}
    if not isinstance(d, dict):
        return ["top level must be one Build object"]
    for k in d:
        if k not in allowed:
            errs.append(f"unknown key {k}")
    if not isinstance(d.get("name"), str) or not d["name"]:
        errs.append("name (string) is required")
    for k in ("author", "link", "description", "ascendancy"):
        if k in d and not isinstance(d[k], str):
            errs.append(f"{k} must be a string")
    if ids and d.get("ascendancy") and d["ascendancy"] not in ids["ascendancy"]:
        errs.append(f"ascendancy {d['ascendancy']} not found")

    def need_id(o, where, kind):
        if isinstance(o, str):
            i = o
        elif isinstance(o, dict) and isinstance(o.get("id"), str):
            i = o["id"]
        else:
            errs.append(f"{where}: id (string) is required")
            return None
        if ids and i not in ids[kind]:
            errs.append(f"{where}: {kind} id {i} not found in PoB data")
        return i

    seen = set()
    for n, p in enumerate(d.get("passives", [])):
        w = f"passives[{n}]"
        i = need_id(p, w, "passive")
        if isinstance(p, dict):
            extra = set(p) - {"id", "level_interval", "weapon_set", "additional_text"}
            if extra:
                errs.append(f"{w}: unknown keys {extra}")
            check_interval(p.get("level_interval"), w, errs)
            if "weapon_set" in p and p["weapon_set"] not in (0, 1, 2):
                errs.append(f"{w}: weapon_set must be 0-2")
            if "additional_text" in p:
                check_markup(p["additional_text"], w, errs)
        if i in seen:
            errs.append(f"{w}: duplicate passive {i}")
        seen.add(i)
    # GOTCHAS #87: a trial-locked node must never come before a node you can take without the trial. The trial can
    # be far later than any level estimate (Grisst: level 60, no 3rd trial, planner said Calculated Hunter at 58).
    if ids:
        first_locked = None
        for n, p in enumerate(d.get("passives", [])):
            i = p if isinstance(p, str) else p.get("id") if isinstance(p, dict) else None
            text = p.get("additional_text", "") if isinstance(p, dict) else ""
            if not i or i.startswith("Ascendancy") or "already have" in text:
                continue
            if i in ids["locked"]:
                if "Locked until" not in text:
                    errs.append(f"passives[{n}]: {i} needs an ascendancy trial but its text does not say 'Locked until'")
                first_locked = first_locked or (n, i)
            elif first_locked and "Locked until" not in text:
                errs.append(f"passives[{n}]: {i} (open) comes after trial-locked {first_locked[1]} (passives[{first_locked[0]}]); "
                            "locked nodes go last (buildplanner.lua does this)")
    for n, s in enumerate(d.get("skills", [])):
        w = f"skills[{n}]"
        need_id(s, w, "gem")
        if isinstance(s, dict):
            extra = set(s) - {"id", "level_interval", "additional_text", "support_skills"}
            if extra:
                errs.append(f"{w}: unknown keys {extra}")
            check_interval(s.get("level_interval"), w, errs)
            if "additional_text" in s:
                check_markup(s["additional_text"], w, errs)
            for m, sp in enumerate(s.get("support_skills", [])):
                w2 = f"{w}.support_skills[{m}]"
                need_id(sp, w2, "gem")
                if isinstance(sp, dict):
                    extra = set(sp) - {"id", "level_interval", "additional_text"}
                    if extra:
                        errs.append(f"{w2}: unknown keys {extra}")
                    check_interval(sp.get("level_interval"), w2, errs)
                    if "additional_text" in sp:
                        check_markup(sp["additional_text"], w2, errs)
    for n, it in enumerate(d.get("inventory_slots", [])):
        w = f"inventory_slots[{n}]"
        if not isinstance(it, dict) or not isinstance(it.get("inventory_id"), str):
            errs.append(f"{w}: inventory_id (string) is required")
            continue
        if ids and it["inventory_id"] not in ids["inventory"]:
            errs.append(f"{w}: inventory_id {it['inventory_id']} not found")
        extra = set(it) - {"inventory_id", "slot_x", "slot_y", "level_interval", "unique_name", "additional_text"}
        if extra:
            errs.append(f"{w}: unknown keys {extra}")
        for k in ("slot_x", "slot_y"):
            if k in it and not (isinstance(it[k], int) and it[k] >= 0):
                errs.append(f"{w}: {k} must be a uint")
        check_interval(it.get("level_interval"), w, errs)
        if "additional_text" in it:
            check_markup(it["additional_text"], w, errs)
    return errs


if __name__ == "__main__":
    bad = 0
    for f in sys.argv[1:]:
        e = check(f)
        print(f"{'OK ' if not e else 'BAD'} {f}" + ("" if e else ""))
        for x in e:
            print("   ", x)
        bad += bool(e)
    sys.exit(1 if bad else 0)
