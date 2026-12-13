#!/usr/bin/env python3
"""Multi-start tree optimisation: run lua/optimize.lua from several real players' trees on
one gear set, resume across chunks, and keep the best finished tree.

  python3 tools/multistart.py --base BASE.xml --profile P.json --out out/x/ms \
      [--donor a.xml --donor b.xml ...] [--snapshot SNAP.json --top 5] [--budget 540]

BASE supplies gear, gems and config; it is always start 0 (its own tree). Each --donor (or
the top N characters of --snapshot with the same ascendancy as BASE) gives another starting
tree. The script stops after --budget seconds of wall time (default 540, under the ~9-minute
foreground limit) and can simply be run again with the same arguments: finished starts are
skipped, unfinished ones resume. When every start has converged it writes
<out>/best.xml, <out>/best-code.txt and <out>/summary.md.
"""
import argparse, json, os, re, shutil, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from decode import decode, encode  # noqa: E402


def ascendancy(xml):
    m = re.search(r'ascendClassName="([^"]*)"', xml)
    return m.group(1) if m else None


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--base", required=True)
    p.add_argument("--profile", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--donor", action="append", default=[])
    p.add_argument("--snapshot")
    p.add_argument("--top", type=int, default=5)
    p.add_argument("--budget", type=float, default=540)
    p.add_argument("--extra", default="", help="extra args for optimize.lua, e.g. '--cands=8 --patience=6'")
    a = p.parse_args()
    t0 = time.time()
    out = os.path.abspath(a.out)
    os.makedirs(out, exist_ok=True)

    base_xml = open(a.base, encoding="utf-8").read()
    if not base_xml.lstrip().startswith("<"):
        base_xml = decode(base_xml)
    base_path = os.path.join(out, "base.xml")
    open(base_path, "w", encoding="utf-8").write(base_xml)
    asc = ascendancy(base_xml)

    starts = [("start0-own-tree", None)]
    for i, d in enumerate(a.donor, 1):
        starts.append((f"start{i}-{os.path.splitext(os.path.basename(d))[0]}", os.path.abspath(d)))
    if a.snapshot:
        snap = json.load(open(a.snapshot, encoding="utf-8"))
        n = 0
        for c in snap["characters"]:
            if n >= a.top:
                break
            x = decode(c["code"])
            if ascendancy(x) != asc:
                continue
            n += 1
            dp = os.path.join(out, f"donor-{c['rank']:03d}.xml")
            open(dp, "w", encoding="utf-8").write(x)
            safe = re.sub(r"\W+", "_", c["name"])
            starts.append((f"start{len(starts)}-{safe}", dp))

    for tag, donor in starts:
        prefix = os.path.join(out, tag)
        state_file = prefix + ".state.json"
        if os.path.exists(state_file) and json.load(open(state_file)).get("converged"):
            continue
        left = a.budget - (time.time() - t0)
        if left < 60:
            print(f"budget used; re-run the same command to continue ({tag} next)")
            return 2
        cmd = [os.path.join(ROOT, "bin", "lab"), os.path.join(ROOT, "lua", "optimize.lua"),
               f"--build={base_path}", f"--profile={os.path.abspath(a.profile)}", f"--out={prefix}",
               f"--time-limit={max(30, int(left - 45))}"] + a.extra.split()
        if os.path.exists(state_file):
            cmd.append("--resume")
        elif donor:
            cmd.append(f"--tree-from={donor}")
        print(f"== {tag}", flush=True)
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=open(prefix + ".log", "a"), text=True)
        sys.stdout.write(r.stdout)
        if r.returncode != 0:
            print(f"{tag} FAILED (see {prefix}.log)")
        if not (os.path.exists(state_file) and json.load(open(state_file)).get("converged")):
            print("budget used; re-run the same command to continue")
            return 2

    rows = []
    for tag, donor in starts:
        sf = os.path.join(out, tag + ".state.json")
        if os.path.exists(sf):
            s = json.load(open(sf))
            rows.append((tag, s))
    rows.sort(key=lambda r: (r[1]["violation"] > 0, -r[1]["objective"]))
    best_tag = rows[0][0]
    shutil.copy(os.path.join(out, best_tag + ".xml"), os.path.join(out, "best.xml"))
    open(os.path.join(out, "best-code.txt"), "w").write(encode(open(os.path.join(out, "best.xml"), encoding="utf-8").read()))
    lines = ["| Start | Objective | Score | DPS | EHP | Min max hit | Guard violation |", "|---|---:|---:|---:|---:|---:|---:|"]
    for tag, s in rows:
        d = s["defense"]
        if s.get("unfit"):
            lines.append(f"| {tag} | unfit: different point budget | | | | | |")
            continue
        lines.append(f"| {tag} | {s['objective']:.4g} | {s['score']:.4g} | {s['dps']:,.0f} | {d['ehp']:,.0f} | {d['minMaxHit']:,.0f} | {s['violation']:.1f} |")
    text = f"# Multi-start result\n\nBest: **{best_tag}** -> best.xml / best-code.txt\n\n" + "\n".join(lines) + "\n"
    open(os.path.join(out, "summary.md"), "w").write(text)
    print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
