#!/usr/bin/env python3
"""Ladder snapshots: save what was scraped, then rank it under one standard config.

  python3 tools/snapshot.py new  --league conquerorsofwraeclast --class Tactician [--skills "Explosive Shot"] OUT.json
  python3 tools/snapshot.py add  SNAP.json --name CHAR --account ACC --code-file code.txt [--level 95 --skill "X" --ninja-dps 1234 --url URL]
  python3 tools/snapshot.py import SNAP.json characters.json      # list produced by tools/ninja_extract.js
  python3 tools/snapshot.py validate SNAP.json
  python3 tools/snapshot.py rank SNAP.json [--profile builds/x/profile.json] [--top 20] [--out out/rank.md]

A snapshot is the record of one scrape: when, from where, what poe.ninja said, every PoB
code, and which Path of Building commit later evaluated it. Commit snapshots to the repo so a
ranking can be reproduced or compared after a patch. Format: docs/snapshot-format.md.
"""
import argparse, datetime, json, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCHEMA = 1
sys.path.insert(0, os.path.join(ROOT, "tools"))
from decode import decode  # noqa: E402


def versions():
    v = {}
    for line in open(os.path.join(ROOT, "versions.lock")):
        if "=" in line and not line.startswith("#"):
            k, val = line.strip().split("=", 1)
            v[k] = val
    return v


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def save(path, snap):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(snap, f, indent=1, ensure_ascii=False)
        f.write("\n")


def cmd_new(a):
    v = versions()
    url = f"https://poe.ninja/poe2/builds/{a.league}?class={a.cls}" + (f"&skills={a.skills}" if a.skills else "")
    snap = {
        "schema": SCHEMA,
        "capturedAt": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "league": a.league,
        "gamePatch": v.get("GAME_PATCH"),
        "source": url,
        "filter": {"class": a.cls, "skills": a.skills},
        "foundCharacters": a.found,
        "notes": "",
        "characters": [],
    }
    save(a.out, snap)
    print(f"created {a.out}")


def add_char(snap, c):
    decode(c["code"])  # fail now, not later, if the code is broken
    c.setdefault("rank", len(snap["characters"]) + 1)
    snap["characters"].append(c)


def cmd_add(a):
    snap = load(a.snap)
    add_char(snap, {
        "name": a.name, "account": a.account, "level": a.level, "mainSkill": a.skill,
        "ninjaDps": a.ninja_dps, "url": a.url, "code": open(a.code_file).read().strip(),
    })
    save(a.snap, snap)
    print(f"{a.snap}: {len(snap['characters'])} characters")


def cmd_import(a):
    snap = load(a.snap)
    for c in load(a.chars):
        add_char(snap, c)
    save(a.snap, snap)
    print(f"{a.snap}: {len(snap['characters'])} characters")


def cmd_validate(a):
    snap = load(a.snap)
    errs = []
    for k in ("schema", "capturedAt", "league", "source", "characters"):
        if k not in snap:
            errs.append(f"missing {k}")
    seen = set()
    for c in snap.get("characters", []):
        tag = f"#{c.get('rank')} {c.get('name')}"
        for k in ("name", "code"):
            if not c.get(k):
                errs.append(f"{tag}: missing {k}")
        if c.get("name") in seen:
            errs.append(f"{tag}: duplicate")
        seen.add(c.get("name"))
        try:
            xml = decode(c.get("code", ""))
            if "<PathOfBuilding2" not in xml:
                errs.append(f"{tag}: not a PoE2 PoB code")
        except Exception as e:  # noqa: BLE001
            errs.append(f"{tag}: code does not decode ({e})")
    print("\n".join(errs) if errs else f"OK: {len(snap['characters'])} characters")
    return 1 if errs else 0


def cmd_rank(a):
    snap = load(a.snap)
    base = os.path.splitext(os.path.abspath(a.snap))[0]
    work = os.path.join(ROOT, "out", os.path.basename(base))
    os.makedirs(work, exist_ok=True)
    rows = []
    for c in snap["characters"][: a.top]:
        safe = "".join(ch if ch.isalnum() else "_" for ch in c["name"])
        xml_path = os.path.join(work, f"{c['rank']:03d}_{safe}.xml")
        with open(xml_path, "w", encoding="utf-8") as f:
            f.write(decode(c["code"]))
        out_json = xml_path[:-4] + ".eval.json"
        cmd = [os.path.join(ROOT, "bin", "lab"), os.path.join(ROOT, "lua", "eval.lua"),
               f"--build={xml_path}", f"--out={out_json}", f"--name={c['name']}"]
        if a.profile:
            cmd.append(f"--profile={os.path.abspath(a.profile)}")
        if c.get("scoreSkills"):
            cmd.append("--skills=" + ",".join(c["scoreSkills"]))
        r = subprocess.run(cmd, capture_output=True, text=True)
        if r.returncode != 0:
            print(f"FAIL {c['name']}: {r.stderr.strip().splitlines()[-1:]}", file=sys.stderr)
            rows.append({"c": c, "err": True})
            continue
        e = load(out_json)
        rows.append({"c": c, "e": e})
        print(f"  evaluated #{c['rank']} {c['name']}", file=sys.stderr)
    ok = [r for r in rows if not r.get("err")]
    ok.sort(key=lambda r: r["e"]["standard"]["dps"], reverse=True)
    v = versions()
    lines = [
        f"# Ranking: {snap['filter'].get('class')} {snap['filter'].get('skills') or ''}".rstrip(),
        "",
        f"Snapshot {os.path.basename(a.snap)} captured {snap['capturedAt']} from {snap['source']}",
        f"Evaluated with PoB {v.get('POB_COMMIT', '')[:10]} (v{v.get('POB_VERSION')}), standard config "
        f"configs/standard.json, profile {a.profile or 'none (each character scored on its main skill)'}.",
        "",
        "| # | Character | Ascendancy | Lvl | Scored skill | Standard DPS | As exported | poe.ninja | EHP | Min max hit |",
        "|---|---|---|---|---|---:|---:|---:|---:|---:|",
    ]
    for i, r in enumerate(ok, 1):
        c, e = r["c"], r["e"]
        s, x = e["standard"], e["exported"]
        lines.append(
            f"| {i} | {c['name']} | {e.get('ascendancy')} | {e.get('level')} | {', '.join(e['skills'])} | "
            f"{s['dps']:,.0f} | {x['dps']:,.0f} | {c.get('ninjaDps') or ''} | {s['defense']['ehp']:,.0f} | {s['defense']['minMaxHit']:,.0f} |"
        )
    failed = [r["c"]["name"] for r in rows if r.get("err")]
    if failed:
        lines += ["", "Failed to evaluate: " + ", ".join(failed)]
    text = "\n".join(lines) + "\n"
    out = a.out or os.path.join(work, "ranking.md")
    with open(out, "w", encoding="utf-8") as f:
        f.write(text)
    print(text)
    print(f"wrote {out}")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = p.add_subparsers(dest="cmd", required=True)
    n = sp.add_parser("new"); n.add_argument("out"); n.add_argument("--league", required=True)
    n.add_argument("--class", dest="cls", required=True); n.add_argument("--skills"); n.add_argument("--found", type=int)
    d = sp.add_parser("add"); d.add_argument("snap"); d.add_argument("--name", required=True); d.add_argument("--account")
    d.add_argument("--code-file", required=True); d.add_argument("--level", type=int); d.add_argument("--skill")
    d.add_argument("--ninja-dps"); d.add_argument("--url")
    i = sp.add_parser("import"); i.add_argument("snap"); i.add_argument("chars")
    v = sp.add_parser("validate"); v.add_argument("snap")
    r = sp.add_parser("rank"); r.add_argument("snap"); r.add_argument("--profile"); r.add_argument("--top", type=int, default=20)
    r.add_argument("--out")
    a = p.parse_args()
    sys.exit({"new": cmd_new, "add": cmd_add, "import": cmd_import, "validate": cmd_validate, "rank": cmd_rank}[a.cmd](a) or 0)


if __name__ == "__main__":
    main()
