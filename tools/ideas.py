#!/usr/bin/env python3
"""ideas.py: find original builds: strong skills that almost nobody plays.

    python3 tools/ideas.py screen  --out out/ideas --usage snapshots/<date>-<league>-skill-usage.json   # every skill alone, equal gear, best 5 supports
    python3 tools/ideas.py short   --out out/ideas --usage <same file>
    python3 tools/ideas.py ascend  --out out/ideas --top 36        # every ascendancy on the shortlist
    python3 tools/ideas.py tree    --out out/ideas --per-skill 2   # grow and optimise a full tree (lua/optimize.lua --points)
    python3 tools/ideas.py finish  --out out/ideas --only "Plasma Blast,Ice Shot"   # gear, supports, Spirit buffs and attributes for the grown trees
    python3 tools/ideas.py report  --out out/ideas --usage <same file>

Every stage runs on all CPU cores, stops after --budget seconds (default 540) and continues when run again.
Each finished piece is a file under --out, so nothing is measured twice.

The numbers are PoB's: one skill on one boss, self-found level 90 gear, no curses, flasks or uptime (Spirit buffs only
after `finish`). Finish the played skills you compare with too, or the comparison is unfair. They pick
candidates; a finalist still needs GUIDE-WORKFLOW steps 4-8 and an in-game test (README 16 lists what PoB gets wrong).
"""
import argparse, json, os, re, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# flags that mean "PoB's number isn't what a player gets by pressing the button"
REFERENCE = ("Eviscerate", "Ice Shot", "Flameblast", "Arc", "Cyclone")  # played builds, measured the same way
MISLEADING = ("triggered", "minion", "persistent", "corpse", "glory")


def safe(name):
    return re.sub(r"[^A-Za-z0-9]+", "_", name)


def load(p):
    return json.load(open(p, encoding="utf-8")) if os.path.exists(p) else None


def lab(args, log, timeout=None):
    with open(log, "a") as f:
        return subprocess.run([os.path.join(ROOT, "bin", "lab")] + args, stdout=f, stderr=subprocess.STDOUT, timeout=timeout).returncode


def pool(jobs, tasks):
    with ThreadPoolExecutor(jobs) as ex:
        return list(ex.map(lambda t: t(), tasks))


def screen(a, out):
    # skills many characters already play aren't measured, except a few to compare with
    skip = []
    if a.usage:
        u = load(a.usage)
        skip = [n for n in set(u["main"]) | set(u["all"]) if max(u["main"].get(n, 0), u["all"].get(n, 0)) > a.max_usage and n not in REFERENCE]
    json.dump(sorted(skip), open(f"{out}/skip.json", "w"))
    part = [lambda i=i: lab([os.path.join(ROOT, "lua/ideas.lua"), "--stage=screen", f"--out={out}", f"--part={i}/{a.jobs}", f"--skip={out}/skip.json",
                             *([f"--kind={a.kind}"] if a.kind else []), *([f"--only={a.only}"] if a.only else []),
                             f"--time-limit={max(60, a.budget - 60)}"], f"{out}/screen-{i}.log") for i in range(1, a.jobs + 1)]
    pool(a.jobs, part)
    done = all("PART DONE" in open(f"{out}/screen-{i}.log").read() for i in range(1, a.jobs + 1))
    print(f"{len(os.listdir(out + '/screen'))} files;", "all skills measured" if done else "budget used; run again to continue")
    return 0 if done else 2


def played(usage, r):
    """Percent of characters with the skill. Skills that share a name (two Lightning Bolts) share the count."""
    n = r.get("skill") or r["name"]
    return max(usage["main"].get(n, 0), usage["all"].get(n, 0))


def comes_from(r):
    s = r.get("source")
    return "gem" if not s and r.get("tier") else "weapon's basic attack" if not s else {"base": s["name"], "unique": f"unique: {s['name']}", "ascendancy": f"{s['name']} passive"}[s["kind"]]


def rows_of(out):
    d = os.path.join(out, "screen")
    return sorted((load(os.path.join(d, f)) for f in os.listdir(d) if f.endswith(".json")), key=lambda r: (-r.get("dps", 0), r["name"]))


def short(a, out):
    usage = load(a.usage)
    keep, lines = [], ["| # | Skill | Comes from | Type | Damage, no passives | Weapon | Played by | Verdict |", "|---:|---|---|---|---:|---|---:|---|"]
    for i, r in enumerate(x for x in rows_of(out) if x.get("dps", 0) > 1):
        used = played(usage, r)
        bad = [f for f in r.get("flags") or [] if f in MISLEADING]
        verdict = f"PoB can't judge it: {', '.join(bad)}" if bad else "played" if used > a.max_usage else "**rare**"
        if verdict == "**rare**":
            keep.append(r["name"])
        lines.append(f"| {i + 1} | {r['name']} | {comes_from(r)} | {r['type']} | {r['dps']:,.0f} | {r['weapon']} | {used or '<0.1'}% | {verdict} |")
    open(f"{out}/shortlist.md", "w").write("\n".join(lines) + "\n")
    json.dump(keep, open(f"{out}/shortlist.json", "w"), indent=1)
    print("\n".join(lines[:2 + a.top]))
    print(f"{len(keep)} rare skills with damage; full list in {out}/shortlist.md")
    return 0


def ascend(a, out):
    os.makedirs(f"{out}/ascend", exist_ok=True)
    names = (a.only.split(",") if a.only else load(f"{out}/shortlist.json")[:a.top])
    t0 = time.time()

    def one(n):
        if os.path.exists(f"{out}/ascend/{safe(n)}.json"):
            return "done"
        if time.time() - t0 > a.budget - 90:
            return "waiting"
        lab([os.path.join(ROOT, "lua/ideas.lua"), "--stage=ascend", f"--out={out}", f"--build={out}/screen/{safe(n)}.xml", f"--skill={n}"], f"{out}/ascend/{safe(n)}.log")
        return "done" if os.path.exists(f"{out}/ascend/{safe(n)}.json") else "FAILED"
    res = pool(a.jobs, [lambda n=n: one(n) for n in names])
    for n, s in zip(names, res):
        d = load(f"{out}/ascend/{safe(n)}.json")
        print(f"{n}: {s}", ", ".join(f"{r['name']} {r['dpsGain']:+.0%}" for r in (d or {"rows": []})["rows"][:3]))
    return 2 if "waiting" in res else 1 if "FAILED" in res else 0


def tree(a, out):
    os.makedirs(f"{out}/tree", exist_ok=True)
    names = (a.only.split(",") if a.only else load(f"{out}/shortlist.json")[:a.top])
    todo = []
    for n in names:
        d = load(f"{out}/ascend/{safe(n)}.json")
        todo += [(n, r) for r in (d["rows"][:a.per_skill] if d else []) if r.get("xml")]  # ascend keeps the best 3
    t0 = time.time()

    def one(n, r):
        p = f"{out}/tree/{safe(n)}--{safe(r['name'])}"
        s = load(p + ".state.json")
        if s and (s.get("converged") or not a.more):
            return "done"
        left = a.budget - (time.time() - t0)
        if left < a.seconds + 60:
            return "waiting"
        args = [os.path.join(ROOT, "lua/optimize.lua"), f"--build={r['xml']}", f"--profile={out}/ascend/{safe(n)}.profile.json", f"--out={p}",
                f"--time-limit={a.seconds}", "--resume" if s else f"--points={a.points}"]
        lab(args, p + ".log")
        return "done" if load(p + ".state.json") else "FAILED"
    res = pool(a.jobs, [lambda t=t: one(*t) for t in todo])
    print(f"{res.count('done')} of {len(todo)} trees grown", f"({res.count('FAILED')} failed)" if "FAILED" in res else "")
    if "waiting" in res:
        print("budget used; run again to continue")
        return 2
    return report(a, out)


def finish(a, out):
    folder = "finish-strong" if a.gear == "strong" else "finish"
    os.makedirs(f"{out}/{folder}", exist_ok=True)
    names = {safe(n): n for n in (a.only.split(",") if a.only else load(f"{out}/shortlist.json")[:a.top])}
    todo = [f[:-4] for f in sorted(os.listdir(f"{out}/tree")) if f.endswith(".xml") and f.split("--")[0] in names]
    t0 = time.time()

    def one(n):
        p = f"{out}/{folder}/{n}"
        if os.path.exists(p + ".json"):
            return "done"
        if a.budget - (time.time() - t0) < 240:  # one takes 1 to 4 minutes
            return "waiting"
        lab([os.path.join(ROOT, "lua/ideas.lua"), "--stage=finish", f"--out={out}", f"--build={out}/tree/{n}.xml",
             f"--skill={names[n.split('--')[0]]}", f"--name={n}", f"--gear={a.gear}"], p + ".log")
        return "done" if os.path.exists(p + ".json") else "FAILED"
    res = pool(a.jobs, [lambda n=n: one(n) for n in todo])
    print(f"{res.count('done')} of {len(todo)} builds finished", f"({res.count('FAILED')} failed)" if "FAILED" in res else "")
    if "waiting" in res:
        print("budget used; run again to continue")
        return 2
    return report(a, out)


def report(a, out):
    usage = load(a.usage) if a.usage else {"main": {}, "all": {}}
    rows = []
    for f in sorted(os.listdir(f"{out}/tree")):
        if f.endswith(".state.json"):
            s, (skill, asc) = load(f"{out}/tree/{f}"), f[:-11].split("--")
            sc = load(f"{out}/screen/{skill}.json")
            fin = load(f"{out}/finish/{f[:-11]}.json")  # finished numbers replace the bare tree's
            if fin:
                s, sc = fin, dict(sc, supports=fin["supports"] + [f"+ {b}" for b in fin["buffs"]])
            top = load(f"{out}/finish-strong/{f[:-11]}.json")
            s["strong"] = f"{top['dps']:,.0f}" if top else ""
            rows.append((s["dps"], sc, asc.replace("_", " ") + ("" if fin else " (tree only)"), s))
    rows.sort(key=lambda r: -r[0])
    lines = ["| # | Skill | Comes from | Ascendancy | Damage | With strong gear | EHP | Healing/s | Mana | Weapon | Supports | Flags | Played by |", "|---:|---|---|---|---:|---:|---:|---:|---|---|---|---|---:|"]
    for i, (dps, sc, asc, s) in enumerate(rows, 1):
        su, n = s["sustain"], sc["name"]
        used = played(usage, sc)
        lines.append(f"| {i} | {n} | {comes_from(sc)} | {asc} | {dps:,.0f} | {s['strong']} | {s['defense']['ehp']:,.0f} | {su['lifeNetPct']:.1f}% | " +
                     (f"{su['manaSeconds']:.0f} s" if su.get("manaSeconds") else "ok") + f" | {sc['weapon']} | {', '.join(sc['supports'])} | {', '.join(sc.get('flags') or [])} | {used or '<0.1'}% |")
    open(f"{out}/report.md", "w").write("\n".join(lines) + "\n")
    print("\n".join(lines))
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("stage", choices=["screen", "short", "ascend", "tree", "finish", "report"])
    p.add_argument("--out", required=True)
    p.add_argument("--usage")
    p.add_argument("--max-usage", type=float, default=0.6, help="a skill played by more characters than this percent isn't original")
    p.add_argument("--top", type=int, default=36)
    p.add_argument("--only", help="comma list of skills instead of the shortlist")
    p.add_argument("--gear", choices=["typical", "strong"], default="typical", help="finish: self-found rares, or six top-tier mods on every item")
    p.add_argument("--kind", choices=["gems", "granted"], help="screen only gems, or only skills that come with a weapon, unique or ascendancy")
    p.add_argument("--per-skill", type=int, default=2, help="ascendancies per skill")
    p.add_argument("--points", type=int, default=100, help="main passive points (weapon-set points are left out)")
    p.add_argument("--seconds", type=int, default=100, help="CPU seconds of optimising per tree")
    p.add_argument("--more", action="store_true", help="keep optimising trees that haven't converged")
    p.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    p.add_argument("--budget", type=float, default=540)
    a = p.parse_args()
    out = os.path.abspath(a.out)
    os.makedirs(out + "/screen", exist_ok=True)
    return {"screen": screen, "short": short, "ascend": ascend, "tree": tree, "finish": finish, "report": report}[a.stage](a, out)


if __name__ == "__main__":
    sys.exit(main())
