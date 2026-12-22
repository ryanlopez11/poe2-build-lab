#!/usr/bin/env python3
"""stagecheck.py: walk a guide's leveling plan and check that a normal player can play every stage.

    python3 tools/stagecheck.py builds/x                     # typical gear, prints a table, writes out/x/stages.md
    python3 tools/stagecheck.py builds/x --gear thin         # worst case: unlucky drops
    python3 tools/stagecheck.py builds/x --only 22,40

For each stage in builds/x/stages.json it builds the character (tools/stagebuild.py), dresses it in self-found gear
for that level, keeps only the supports a player has by then (configs/player.json) and runs lua/stagecheck.lua:
damage, toughness, healing, mana, attributes, Spirit, resistances. Then it compares stages:
  SWITCH   where the main skill changes, the old skill is played at the new level too: the switch must pay off
  DAMAGE   less than half of what Grisst (a real character that cleared the campaign) had at that level
  TOUGH    less than 60% of that character's EHP
  DROP     a later stage does less damage than an earlier one

builds/x/stages.json needs a "plan" next to the stages:
  "plan": { "final": "final.xml", "planner": "X.build", "profile": "profile.json",
            "gear": { "armour": "str", "weapons": { "Weapon 1": "Two Hand Sword" }, "items": { "Ring 2": "<raw>" } } }
A stage can override "gear" and "profile", and set "score": [skills] (default: its "main").
Exit code 1 if any ERROR.
"""
import argparse, json, math, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from decode import decode  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent


def reference(level, key):
    rows = json.loads((ROOT / "configs/player.json").read_text())["reference"]["rows"]
    if level <= rows[0]["level"]:
        return rows[0][key] * level / rows[0]["level"]
    for a, b in zip(rows, rows[1:]):
        if level <= b["level"]:
            f = (level - a["level"]) / (b["level"] - a["level"])
            return math.exp(math.log(a[key]) * (1 - f) + math.log(b[key]) * f)
    return None  # past the last real character: nothing to compare with


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("build")
    ap.add_argument("--gear", default="typical", choices=["thin", "typical", "good"])
    ap.add_argument("--only", default="")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    a = ap.parse_args()
    bdir = Path(a.build).resolve()
    out = ROOT / "out" / bdir.name / f"stages-{a.gear}"
    out.mkdir(parents=True, exist_ok=True)
    stages = json.loads((bdir / "stages.json").read_text())
    plan = stages.pop("plan", None) or sys.exit(f"{bdir.name}/stages.json has no \"plan\" (see --help)")
    final = (bdir / plan["final"]).read_text()
    (out / "final.xml").write_text(final if final.lstrip().startswith("<") else decode(final))
    # stages are named by level; other names are gear variants of the finished build
    names = sorted((s for s in stages if s.isdigit()), key=int)
    if a.only:
        names = [n for n in names if n in a.only.split(",")]

    # one job per stage, plus the previous stage's kit at this level where the main skill changes
    jobs = {}
    for i, n in enumerate(names):
        jobs[n] = (n, n)
        if i and stages[names[i - 1]]["main"] != stages[n]["main"]:
            jobs[f"{n}-old"] = (n, names[i - 1])

    def run(tag):
        at, kit = jobs[tag]
        s = dict(stages[kit], level=int(stages[at].get("level", at)), items={})
        f = out / f"{tag}.stages.json"
        f.write_text(json.dumps({tag: s}))
        gear = {**plan.get("gear", {}), **s.get("gear", {})}
        (out / f"{tag}.gear.json").write_text(json.dumps(gear))
        prof = json.loads((bdir / s.get("profile", plan["profile"])).read_text())
        prof.pop("quests", None)  # the stage view sets quests, enemy and penalty by act
        for k in ("enemyIsBoss", "enemyLevel", "resistancePenalty"):
            prof.get("config", {}).pop(k, None)
        prof["skills"] = s.get("score") or [s["main"]]
        (out / f"{tag}.profile.json").write_text(json.dumps(prof))
        log = open(out / f"{tag}.log", "w")
        for cmd in ([sys.executable, str(ROOT / "tools/stagebuild.py"), "--final", str(out / "final.xml"), "--planner",
                     str(bdir / plan["planner"]), "--stages", str(f), "--stage", tag, "--out", str(out / f"{tag}.xml")],
                    [str(ROOT / "bin/lab"), str(ROOT / "lua/stagecheck.lua"), f"--build={out / tag}.xml", f"--profile={out / tag}.profile.json",
                     f"--gear-plan={out / tag}.gear.json", f"--gear={a.gear}", f"--out={out / tag}.json"]):
            if subprocess.run(cmd, stdout=log, stderr=log).returncode:
                return tag, None
        return tag, json.loads((out / f"{tag}.json").read_text())

    with ThreadPoolExecutor(a.jobs) as ex:
        res = dict(ex.map(run, jobs))

    rows, errors, prev = [], 0, None
    lines = [f"# {bdir.name}: every stage on {a.gear} self-found gear", "",
             "| Level | Main skill | Supports a player has by then | DPS | EHP | Life back per second | Mana |", "|---|---|---|---:|---:|---:|---|"]
    notes = []
    for n in names:
        r = res[n]
        if r is None:
            errors += 1
            notes.append((n, "ERROR", "BROKEN", f"could not be built or scored, see {(out / n).relative_to(ROOT)}.log"))
            continue
        lv, main_skill = r["level"], stages[n]["main"]
        fs = [(f["level"], f["rule"], f["text"]) for f in r["findings"]]
        ref_d, ref_e = reference(lv, "dps"), reference(lv, "ehp")
        if ref_d and r["dps"] < 0.5 * ref_d:
            fs.append(("WARN", "DAMAGE", f"{r['dps']:,.0f} DPS is {r['dps'] / ref_d:.0%} of what Grisst had around level {lv} ({ref_d:,.0f})"))
        if ref_e and r["ehp"] < 0.6 * ref_e:
            fs.append(("WARN", "TOUGH", f"{r['ehp']:,.0f} EHP is {r['ehp'] / ref_e:.0%} of what Grisst had around level {lv} ({ref_e:,.0f})"))
        if prev and r["dps"] < prev["dps"]:
            fs.append(("WARN", "DROP", f"less damage than at level {prev['level']} ({r['dps']:,.0f} vs {prev['dps']:,.0f})"))
        if f"{n}-old" in jobs:
            old, was = res[f"{n}-old"], stages[jobs[f"{n}-old"][1]]["main"]
            if old is None:
                fs.append(("WARN", "SWITCH", f"could not score {was} at level {lv} for comparison"))
            else:
                x = r["dps"] / max(old["dps"], 1)
                fs.append(("NOTE" if x >= 1.1 else ("WARN" if x >= 0.8 else "ERROR"), "SWITCH",
                           f"{main_skill} does {x:.2f}x the damage of {was} at level {lv} on the same kind of gear ({r['dps']:,.0f} vs {old['dps']:,.0f})"))
        s0 = r["skills"][0]
        mana = f"empty in {s0['manaSeconds']:.0f} s" if s0.get("manaSeconds") else "lasts"
        lines.append(f"| {lv} | {main_skill} | {r['used'].get(main_skill) or '-'} | {r['dps']:,.0f} | {r['ehp']:,.0f} | {s0['lifeNetPct']:+.1f}% | {mana} |")
        notes += [(n, *f) for f in fs]
        errors += sum(f[0] == "ERROR" for f in fs)
        prev = r
    lines += ["", "| Level | | Check | Finding |", "|---|---|---|---|"]
    order = {"ERROR": 0, "WARN": 1, "NOTE": 2}
    for n, sev, rule, text in sorted(notes, key=lambda x: (order[x[1]], names.index(x[0]))):
        lines.append(f"| {n} | {sev} | {rule} | {text} |")
    warns = sum(x[1] == "WARN" for x in notes)
    lines += ["", f"{errors} errors, {warns} warnings. Gear, sockets and tiers are typical for our real characters (configs/player.json), not a promise."]
    md = "\n".join(lines) + "\n"
    (out.parent / f"stages-{a.gear}.md").write_text(md)
    print(md)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
