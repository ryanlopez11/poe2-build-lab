#!/usr/bin/env python3
"""guidecheck.py: check a guide's game-mechanic claims against PoB game data before publishing.

Usage:
  bin/lab lua/dumpgamedata.lua            # once per PoB pin: writes out/gamedata.json
  python3 tools/guidecheck.py FILE [FILE ...] [--strict] [--ranking out/rank-SKILL.json ...]

FILE can be a guide (.md), buildbook/src/library.js, a builds/<slug>/planner.json, or a .filter.
Checks (GUIDE-WORKFLOW step "Fact check", GOTCHAS #72-#74):
  GEM      every "Name II"-style gem name exists in PoB
  TIER     "Name (tier N)", "Support tiers: Name N", Tier table columns match PoB
  UNLOCK   "tier N = L", "Gems | Name L" and planner skill levels match the tier's unlock level
  SUPPORT  each support listed for a skill can actually support it (PoB's own type rules)
  BUFF     a spell-only buff recommended in a guide whose skills are attacks (Sigil of Power case)
  SOURCE   "X gives/builds Rage / Power Charges": X must have a Rage / charge stat in PoB (Rend case)
  QUEST    "<quest> +N Spirit" matches PoB quest rewards
  ITEM     "<base or unique> level N" / "N Str, M Int" matches PoB requirements
  RANK     with --ranking (from lua/stagesupports.lua --json): a support the guide picks that adds
           nothing in PoB, or isn't in PoB's top 25 for that stage, must say why
  SOCKETS  planner skills with "granted": "item" / "ascendancy" (Talisman Rend, ...) can't take
           Jeweller's Orbs: no level may list more supports than the game gives (2, 3 at 36,
           4 at 64, 5 at 90; GRANTED_SOCKETS, GOTCHAS #83)
  ROTATION a guide with a Rage-consuming skill (Flame Breath) needs a boss rotation from lua/fight.lua: a heading with "rotation" and the words
           "fight simulator", plus its open assumptions in "What's checked" (GOTCHAS #84-#86)
  FILTER   every BaseType / Class name in a .filter exists in the game (tools/filtercheck.py;
           the game refuses the whole filter at the first unknown name, GOTCHAS #88)
  NOTE     claims marked as not checked ("old guide", "not re-checked", "guess", ...) are listed,
           and the guide must have a "What's checked" section so readers see them
Exit code 1 if any ERROR (or any WARN with --strict).
"""
import json, re, sys, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "out", "gamedata.json")
# Support sockets on item- and ascendancy-granted skills by level (1.0). Source: guides-factory
# 1.0 skill gem guide; fits Grisst's Talisman Rend (3 sockets at 53, Ryan in game). Not read from
# game data (PoB doesn't export GrantedSkillSocketNumbers); item level vs player level not checked.
GRANTED_SOCKETS = [(90, 5), (64, 4), (36, 3), (1, 2)]

def granted_sockets(level):
    return next(n for lv, n in GRANTED_SOCKETS if level >= lv)

def load():
    if not os.path.exists(DATA):
        sys.exit("out/gamedata.json missing: run  bin/lab lua/dumpgamedata.lua  first")
    d = json.load(open(DATA))
    gems = {}
    for g in d["gems"]:
        # several ids can share a name (e.g. item-granted copies); keep the one with a known tier
        if g["name"] not in gems or (gems[g["name"]]["tier"] == 0 and g["tier"]):
            gems[g["name"]] = g
    bases = {b["name"]: b for b in d["bases"]}
    uniques = {u["name"]: u for u in d["uniques"]}
    return d, gems, bases, uniques

def type_match(expr, types, minion=()):
    """PoB calcLib.doesTypeExpressionMatch: an RPN list of type names with AND/OR/NOT."""
    stack = []
    for t in expr:
        if t == "OR":
            b = stack.pop(); stack[-1] = stack[-1] or b
        elif t == "AND":
            b = stack.pop(); stack[-1] = stack[-1] and b
        elif t == "NOT":
            stack[-1] = not stack[-1]
        else:
            stack.append(t in types or t in minion)
    return any(stack)

def can_support(sup, skill):
    """PoB calcLib.canGrantedEffectSupportActiveSkill, tried on the gem's main and extra effects."""
    if skill.get("cannotBeSupported"):
        return False
    for eff in [skill] + skill.get("extraEffects", []):
        types = set(eff["skillTypes"])
        minion = () if sup.get("ignoreMinionTypes") else set(eff.get("minionTypes", []))
        if sup["exclude"] and type_match(sup["exclude"], types):
            continue
        if not sup["require"] or type_match(sup["require"], types, minion):
            return True
    return False

NEG = re.compile(r"\b(no|not|none|never|nothing|skip|don't|doesn't|does nothing|isn't|without|instead of|makes none|0%)\b", re.I)
UNVERIFIED = re.compile(r"old guide|not re-?checked|not (?:yet )?(?:checked|tested|verified|measured)|unverified|a guess|my judgement|untested", re.I)
ROMAN = r"(?:I|II|III|IV|V)"

class Checker:
    def __init__(self):
        self.d, self.gems, self.bases, self.uniques = load()
        self.skills = {n: g for n, g in self.gems.items() if not g["support"]}
        self.supports = {n: g for n, g in self.gems.items() if g["support"]}
        names = sorted(self.gems, key=len, reverse=True)
        self.gem_re = re.compile(r"(?<![\w'])(" + "|".join(re.escape(n) for n in names if len(n) > 3) + r")(?![\w'])")
        self.out = []
        self.picks = []  # (where, skill, support) for --ranking

    def report(self, level, kind, where, msg):
        self.out.append((level, kind, where, msg))

    # ------------------------------------------------------------------ text checks
    def gems_in(self, text):
        return [m.group(1) for m in self.gem_re.finditer(text)]

    INDIRECT = {"SummonsTotem", "Meta", "Companion", "CreatesCompanion", "TriggersOtherSkill"}

    def check_supports(self, where, skill, sups):
        """skill: a name or a list of names sharing one support list (e.g. "Cast on Dodge + Tornado")."""
        names = [skill] if isinstance(skill, str) else skill
        sks = [self.skills[n] for n in names if n in self.skills]
        if not sks:
            return
        label = " / ".join(names)
        for s in sups:
            for n in names:
                self.picks.append((where, n, s))
            sp = self.supports.get(s)
            if not sp or any(can_support(sp, sk) for sk in sks):
                continue
            why = f"{s} cannot support {label} (needs {' '.join(sp['require']) or '-'}; excludes {' '.join(sp['exclude']) or '-'}; {label} is {', '.join(sorted(set(t for sk in sks for t in sk['skillTypes'])))})"
            if any(self.INDIRECT & set(sk["skillTypes"]) for sk in sks):
                self.report("WARN", "SUPPORT", where, why + ". This skill uses another skill's types (totem, meta, companion): check in PoB with the real setup")
            else:
                self.report("ERROR", "SUPPORT", where, why)

    def check_text(self, path, text):
        lines = text.split("\n")
        mentioned = [self.skills[n] for n in set(self.gems_in(text)) if n in self.skills]
        damaging_spell = any("Spell" in g["skillTypes"] and ("Hit" in g["skillTypes"] or "DamageOverTime" in g["skillTypes"]) for g in mentioned)
        attack_guide = not path.endswith(".js") and not damaging_spell and sum(1 for g in mentioned if "Attack" in g["skillTypes"]) >= 3
        has_checked_section = bool(re.search(r"^#+ .*(what'?s checked|how i checked|checked and)", text, re.I | re.M))
        unverified = []
        header = None
        for i, line in enumerate(lines, 1):
            where = f"{os.path.relpath(path, ROOT)}:{i}"
            # unknown gem-like names: "Word Word II"
            for m in re.finditer(r"\b((?:[A-Z][a-z']+ (?:(?:of|for|the|and|on) )?){1,3}" + ROMAN + r")\b", line):
                words = m.group(1).split(" ")
                suffixes = [" ".join(words[k:]) for k in range(len(words) - 1)]
                if any(x in self.gems for x in suffixes):
                    continue
                stem = " ".join(words[-2:-1])
                if words[-1] == "I" and not any(" ".join(words[k:-1]) + " II" in self.gems for k in range(len(words) - 1)):
                    continue  # "How I", "then I": a pronoun, not a gem
                if not re.match(r"(Act|Interlude|Tier|Path|Exile|Phase|Map|Level|Trial|Stage|Point|The) ", words[-2] + " "):
                    self.report("ERROR", "GEM", where, f"'{suffixes[-1]}' is not a gem in PoB data")
            # tier claims
            for m in re.finditer(r"\*{0,2}([A-Z][\w' ]+?)\*{0,2} \(tier (\d+)\)", line):
                self.cmp_tier(where, m.group(1).strip(), int(m.group(2)))
            if re.search(r"support tiers?:", line, re.I):
                for m in re.finditer(r"([A-Z][\w' ]+?" + ROMAN + r"?) (\d)\b", line.split(":", 1)[1]):
                    self.cmp_tier(where, m.group(1).strip(), int(m.group(2)))
            for m in re.finditer(r"tier (\d+) = (\d+)|\b(\d+) = (\d+)\b", line if re.search(r"tier \d+ = \d+", line, re.I) else ""):
                t, lv = (m.group(1), m.group(2)) if m.group(1) else (m.group(3), m.group(4))
                self.cmp_unlock_tier(where, int(t), int(lv))
            # tables: remember header, check Tier / Supports columns
            if line.startswith("|"):
                cells = [c.strip() for c in line.strip().strip("|").split("|")]
                if all(re.fullmatch(r":?-+:?", c) or c == "" for c in cells):
                    continue
                low = [re.sub(r"\W", "", c.lower()) for c in cells]
                if header is None or ("supports" in low or "tier" in low or "support" in low):
                    if any(h in low for h in ("supports", "tier", "support", "skill", "mainskillwhatyoupress")) and not any(self.gems_in(c) for c in cells[:1]):
                        header = low
                        continue
                if header:
                    row = dict(zip(header, cells))
                    first = re.sub(r"\*", "", cells[0])
                    skills = [n for n in self.gems_in(first) if n in self.skills]
                    if "tier" in row and re.fullmatch(r"\d+", row["tier"]):
                        names = [n for n in self.gems_in(row.get("support", "") + " " + first)]
                        if names:
                            self.cmp_tier(where, names[0], int(row["tier"]))
                    supcell = row.get("supports") or row.get("supportsinit")
                    if supcell and skills:
                        self.check_supports(where, skills, [n for n in self.gems_in(supcell) if n in self.supports])
            else:
                header = None
            # inline "Skill (Support, Support)" and "Skill: Support, Support"
            for m in re.finditer(r"\*{0,2}([A-Z][\w' ]+?)\*{0,2}:? \(([^)]*)\)", line):
                sk = m.group(1).strip()
                if sk in self.skills:
                    self.check_supports(where, sk, [n for n in self.gems_in(m.group(2)) if n in self.supports])
            # "Skill: Support, Support" (cells and sentences)
            for m in re.finditer(r"\*{0,2}([A-Z][\w' ]+?)\*{0,2}(?: supports)?: ([^|;]+)", line):
                sk = m.group(1).strip()
                if sk in self.skills:
                    part = re.split(r"\. [A-Z]", m.group(2))[0]
                    part = re.sub(r"\bnot [A-Z][\w ]+?" + ROMAN + r"?\b", "", part)  # "Not Burgeon I" is a rejection
                    self.check_supports(where, sk, [n for n in self.gems_in(part) if n in self.supports])
            # skill unlock levels in "Gems | Name 22, Name 31" style lists
            if re.search(r"\bgems?\b.*\|", line, re.I):
                for m in re.finditer(r"([A-Z][\w' ]+?) (\d{1,2})\b(?![%\d,.]|k\b| DPS)", line):
                    n = m.group(1).strip()
                    if n in self.skills and self.skills[n].get("unlockLevel") is not None and int(m.group(2)) < self.skills[n]["unlockLevel"]:
                        self.report("ERROR", "UNLOCK", where, f"{n} at {m.group(2)}, but tier {self.skills[n]['tier']} unlocks at {self.skills[n]['unlockLevel']}")
            # spell-only buffs recommended to an attack build
            for sent in re.split(r"(?<=[.!?])\s|\|", line):
                for n in self.gems_in(sent):
                    g = self.skills.get(n)
                    if attack_guide and g and "Spell" in g["skillTypes"] and "Attack" not in g["skillTypes"] \
                            and "Hit" not in g["skillTypes"] and "DamageOverTime" not in g["skillTypes"] \
                            and ("Buff" in g["skillTypes"] or "GainsStages" in g["skillTypes"]) and not NEG.search(sent):
                        st = " ".join(g["stats"]).lower()
                        if "spell" in (g.get("description") or "").lower() + st:
                            self.report("ERROR", "BUFF", where, f"{n} is a spell buff; this guide's skills are attacks. Toggle it in PoB and quote the change")
                # resource sources
                self.check_source(where, sent)
            # quest Spirit
            for m in re.finditer(r"([A-Z][\w' ]+?)(?:'s)? \+(\d+) Spirit", line):
                self.cmp_quest(where, m.group(1).strip(), int(m.group(2)))
            # item requirements
            self.check_items(where, line)
            if UNVERIFIED.search(line):
                unverified.append((where, line.strip()[:140]))
        for where, l in unverified:
            self.report("NOTE", "NOTE", where, "marked not checked: " + l)
        # skills whose damage depends on a resource refilled between uses (Rage channels): the rotation decides it
        timed = sorted(g["name"] for g in mentioned if "ConsumesRage" in g["skillTypes"])
        if path.endswith(".md") and timed:
            has_rotation = bool(re.search(r"^#+ .*rotation", text, re.I | re.M)) and "fight simulator" in text.lower()
            if not has_rotation:
                self.report("ERROR", "ROTATION", os.path.relpath(path, ROOT),
                            f"{', '.join(timed)}: timing decides the damage. Add a \"Boss rotation (fight simulator)\" section from lua/fightsim.lua (README 14b) and list its open assumptions in \"What's checked\"")
        if path.endswith(".md") and not has_checked_section:
            self.report("WARN", "NOTE", os.path.relpath(path, ROOT), "no \"What's checked\" section: readers can't see which claims are unverified")

    RES = {"rage": ("Rage", ["rage"]), "power charge": ("Power Charge", ["power_charge", "GeneratesCharges"])}
    VERB = re.compile(r"\b(gives?|grants?|builds?|generates?|makes?|regenerates?|source|from|get)\b", re.I)

    def check_source(self, where, sent):
        low = sent.lower()
        for key, (label, toks) in self.RES.items():
            if not re.search(r"\b" + key + r"s?\b", low) or not self.VERB.search(sent):
                continue
            for n in self.gems_in(sent):
                g = self.gems.get(n)
                if not g or g["support"] and n != "Raging Cry":
                    continue
                pos = low.find(n.lower())
                # only the gem that is the subject: "<Gem> gives/builds ... Rage" or "Rage from <Gem>"
                after = low[pos + len(n): pos + len(n) + 40]
                before = low[max(0, pos - 30): pos]
                subj = re.match(r"[ *)(\w,]*?\b(gives?|grants?|builds?|generates?|makes?|regenerates?)\b", after) or re.search(r"\b(from|source:?)\s*\**$", before)
                if not subj:
                    continue
                if NEG.search(after[:30]):
                    continue
                if self.gains(g, key):
                    continue
                # a support in the same sentence that adds the resource (e.g. "Rage I on Rend") covers it
                if any(self.gains(self.gems[o], key) for o in self.gems_in(sent) if self.gems[o]["support"]):
                    continue
                if True:
                    self.report("ERROR", "SOURCE", where, f"says {n} is a {label} source, but PoB has no {label} stat on it")

    @staticmethod
    def gains(g, key):
        """True if PoB gives this gem a stat or skill type that ADDS the resource."""
        ids = [x.lower() for x in g["stats"]]
        if key == "rage":
            return any(re.search(r"(gain|grant|regenerat).*rage|rage.*regenerat", x) and "cannot" not in x for x in ids)
        return "GeneratesCharges" in g["skillTypes"] or any("power_charge" in x and re.search(r"gain|chance|grant", x) and "cannot" not in x for x in ids)

    def cmp_tier(self, where, name, tier):
        name = re.sub(r"^(the|cut|a|an) ", "", name, flags=re.I).strip("* ")
        g = self.gems.get(name)
        if g is None:
            return
        if g["tier"] and g["tier"] != tier:
            self.report("ERROR", "TIER", where, f"{name} tier {tier}, PoB says tier {g['tier']}")
        elif not g["tier"]:
            self.report("WARN", "TIER", where, f"{name}: PoB has no tier (0 = unknown or item-granted); check the gemcutting window")

    def cmp_unlock_tier(self, where, tier, level):
        lv = {g["tier"]: g["unlockLevel"] for g in self.skills.values() if g.get("unlockLevel") is not None}
        if tier in lv and lv[tier] != level:
            self.report("ERROR", "UNLOCK", where, f"tier {tier} = {level}, PoB says level {lv[tier]}")

    def cmp_quest(self, where, who, n):
        qs = [q for q in self.d["quests"] if "Spirit" in (q.get("stat") or "")]
        for q in qs:
            giver = (q.get("from") or "").split(", ", 1)[-1].lower()  # "Act 3, Ignagduk"
            if any(x and (x in who.lower() or who.lower() in x) for x in (q["name"].lower(), giver)):
                if f"+{n} to Spirit" != q["stat"]:
                    self.report("ERROR", "QUEST", where, f"{who} +{n} Spirit, PoB says {q['stat']}")
                return
        if not re.search(r"rune|talisman|ring|amulet|belt|gloves|helmet|boots|body|^(that|this|the|its|their)$", who, re.I):
            self.report("WARN", "QUEST", where, f"'{who} +{n} Spirit': no PoB quest reward with that name")

    def check_items(self, where, line):
        for name, rec, lvl in [(n, b, b["level"]) for n, b in self.bases.items()] + [(n, u, u["level"]) for n, u in self.uniques.items()]:
            if name not in line or len(name) < 6:
                continue
            seg = line[line.find(name) + len(name):][:60]
            m = re.match(r"\*{0,2}\)?(?:,| base)?(?: becomes wearable)?\s*(?:\(|:)?\s*(?:requires )?(?:level |L)?(\d{1,2})\b(?!%| DPS| Rage)", seg, re.I)
            if m and int(m.group(1)) != lvl:
                self.report("ERROR", "ITEM", where, f"{name} level {m.group(1)}, PoB says {lvl}")
            if rec in self.bases.values():
                for att, key in (("Str", "str"), ("Dex", "dex"), ("Int", "int")):
                    m = re.search(r"(\d+) " + att + r"\b", seg)
                    if m and int(m.group(1)) != rec[key]:
                        self.report("ERROR", "ITEM", where, f"{name} needs {rec[key]} {att}, guide says {m.group(1)}")

    # ------------------------------------------------------------------ planner.json
    def check_planner(self, path):
        p = json.load(open(path))
        rel = os.path.relpath(path, ROOT)
        for s in p.get("skills", []):
            n, lv = s["gem"], s.get("levels", [1])[0]
            where = f"{rel} skill {n}"
            g = self.gems.get(n)
            if not g:
                self.report("ERROR", "GEM", where, "not a gem in PoB data"); continue
            if not g["support"] and g.get("unlockLevel") and lv < g["unlockLevel"]:
                self.report("ERROR", "UNLOCK", where, f"starts at level {lv}, tier {g['tier']} unlocks at {g['unlockLevel']}")
            sups = [x if isinstance(x, str) else x["gem"] for x in s.get("supports", [])]
            for x in sups:
                if x not in self.gems:
                    self.report("ERROR", "GEM", where, f"support '{x}' is not a gem in PoB data")
            self.check_supports(where, n, [x for x in sups if x in self.supports])
            self.check_source(where, s.get("text", ""))
            if s.get("granted") and s.get("finalSupportsFrom"):
                self.report("ERROR", "SOCKETS", where, "finalSupportsFrom adds the final build's supports on top: list a granted skill's supports by hand")
            if s.get("granted"):
                seen = set()
                for L in range(1, 101):
                    on = [x["gem"] for x in s.get("supports", []) if isinstance(x, dict)
                          and x.get("levels", [1, 100])[0] <= L <= x.get("levels", [1, 100])[-1]]
                    cap = granted_sockets(L)
                    if len(on) > cap and (cap, len(on)) not in seen:
                        seen.add((cap, len(on)))
                        self.report("ERROR", "SOCKETS", where, f"level {L}: {len(on)} supports ({', '.join(on)}) but a {s['granted']}-granted skill has {cap} sockets then")

    def check_ranking(self, path):
        """Compare the guide's support picks with a lua/stagesupports.lua --json ranking."""
        r = json.load(open(path))
        single = {x["name"]: x["pct"] for x in r["singles"]}
        best = r["sets"][0]["names"].split(" + ") if r["sets"] else []
        rel = os.path.relpath(path, ROOT)
        for where, skill, sup in self.picks:
            if skill != r["skill"]:
                continue
            if sup in single and single[sup] <= 0.5:
                self.report("WARN", "RANK", where, f"{sup} on {skill} adds {single[sup]:+.1f}% in PoB ({rel}). Say why (game-tested, or PoB can't model it) or drop it")
            elif sup not in single and self.gems.get(sup, {}).get("tier", 0) <= r["tier"]:
                self.report("WARN", "RANK", where, f"{sup} on {skill} is not in PoB's top 25 for this stage ({rel})")
        self.report("NOTE", "RANK", rel, f"best {r['slots']}-support set for {r['skill']} (tier <= {r['tier']}): {' + '.join(best)}")

    def check_filter(self, path):
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import filtercheck
        names, removed, ver = filtercheck.load_names()
        rel = os.path.relpath(path, ROOT)
        for ln, kind, v, why in filtercheck.check_text(open(path, encoding="utf-8-sig").read(), names, removed):
            self.report("ERROR", "FILTER", f"{rel}:{ln}", f'{kind} "{v}": {why} (game data {ver}); the game will refuse this filter')

    def run(self, path):
        if path.endswith(".filter"):
            self.check_filter(path)
        elif path.endswith(".json"):
            self.check_planner(path)
        else:
            self.check_text(path, open(path, encoding="utf-8").read())

def main():
    argv = sys.argv[1:]
    rankings = []
    while "--ranking" in argv:
        i = argv.index("--ranking"); rankings.append(argv[i + 1]); del argv[i:i + 2]
    args = [a for a in argv if not a.startswith("--")]
    strict = "--strict" in argv
    if not args:
        sys.exit(__doc__)
    c = Checker()
    for a in args:
        c.run(os.path.abspath(a))
    for rk in rankings:
        c.check_ranking(os.path.abspath(rk))
    order = {"ERROR": 0, "WARN": 1, "NOTE": 2}
    seen = set()
    for lvl, kind, where, msg in sorted(c.out, key=lambda r: (order[r[0]], r[2])):
        if (where, msg) in seen:
            continue
        seen.add((where, msg))
        print(f"{lvl:5} {kind:7} {where}: {msg}")
    n = {k: sum(1 for r in c.out if r[0] == k) for k in order}
    print(f"\n{n['ERROR']} errors, {n['WARN']} warnings, {n['NOTE']} unverified claims listed (PoB {c.d['pob']})")
    sys.exit(1 if n["ERROR"] or (strict and n["WARN"]) else 0)

if __name__ == "__main__":
    main()
