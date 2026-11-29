"""Shared parts of the UI and animation doctors (spike/ui_doctor.py, spike/anim_doctor.py; the terrain doctor came first and keeps
its own copy): run a Luau scan in Studio and page its findings out, score a selftest against DocExpect labels, find the source
line that names a widget or part, and write the markdown report with the --vs diff."""
import json, pathlib, re, sys
here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here))
import night as N
SRC = here.parent / "src"
OUT = here.parent / "captures" / "doctor"; OUT.mkdir(parents=True, exist_ok=True)
VENV = r"C:\Users\kgsat\Documents\Roblox\Hunyuan3D\.venv\Scripts\python.exe"
W = {"H": 10, "M": 2, "L": 0.5}


def run_json(code, where):
    txt = N.lua(code, where)
    for line in reversed(txt.splitlines()):
        line = line.strip()
        if line.startswith(("{", "[")): return json.loads(line)
    raise SystemExit("no JSON from Studio:\n" + txt[-800:])


def run_scan(code, where, store, page_n=300):
    """Runs the scan, then pages _G.<store>.findings out page_n at a time (a reply over 100,000 characters is cut off)."""
    d = run_json(code, where)
    if "error" in d: raise SystemExit(d["error"])
    allf, s = [], 1
    while True:
        page = run_json(f"local HS=game:GetService('HttpService') local r=_G.{store} local s={s} local out={{}} for i=s,math.min(s+{page_n - 1},#r.findings) do out[#out+1]=r.findings[i] end "
                        "return HS:JSONEncode({n=#r.findings,f=out,expected=(s==1) and r.expected or nil})", where)
        allf += page["f"]
        if s == 1: d["expected"] = page.get("expected") or {}
        s += page_n
        if s > page["n"]: break
    d["findings"] = allf
    if not isinstance(d.get("counts"), dict): d["counts"] = {}  # an empty Luau table encodes as []
    if not isinstance(d.get("expected"), dict): d["expected"] = {}
    return d


def score(d, SEV):
    """Selftest: every labelled widget must be found by its rule and nothing else may be. Returns True when perfect."""
    exp = {}
    for path, rules in d["expected"].items():
        for r in str(rules).split(","): exp.setdefault(r.strip(), set()).add(path)
    got = {}
    for f in d["findings"]: got.setdefault(f["rule"], {})[f["path"]] = f["why"]
    rules = sorted(set(SEV) | set(exp) | set(got), key=lambda r: ("HML".index(SEV.get(r, "L")), r))
    fp_all, fn_all = [], []
    print(f"{'rule':12s} sev  TP  FP  FN  precision recall")
    for r in rules:
        e, g = exp.get(r, set()), got.get(r, {})
        tp = [p for p in g if p in e]
        fp = [(p, g[p]) for p in g if p not in e]
        fn = [p for p in e if p not in g]
        prec = len(tp) / (len(tp) + len(fp)) if (tp or fp) else 1.0
        rec = len(tp) / (len(tp) + len(fn)) if (tp or fn) else 1.0
        if fp or fn or "-v" in sys.argv: print(f"{r:12s}  {SEV.get(r, '?')}  {len(tp):3d} {len(fp):3d} {len(fn):3d}   {prec * 100:6.1f}% {rec * 100:6.1f}%")
        fp_all += [(r, p, w) for p, w in fp]
        fn_all += [(r, p) for p in fn]
    untested = [r for r in SEV if r not in exp]
    for r, p, w in fp_all: print("  FALSE ALARM", r, p, "-", w)
    for r, p in fn_all: print("  MISSED     ", r, p)
    if untested: print("  rules with no fixture:", ", ".join(untested))
    ok = not fp_all and not fn_all and not untested
    print("SELFTEST", "PASS" if ok else "FAIL", f"({sum(len(v) for v in exp.values())} labelled problems, {len(d['findings'])} findings, {len(SEV)} rules)")
    return ok


_files = None
def lines_for(names, limit=2):
    """Source lines that create something with this name: '"Name"' literals in src/*.luau. names = (name, parent, ...): a common
    name ('Title', 'Icon') is narrowed to the files that also name its parent."""
    global _files
    if _files is None: _files = {f: f.read_text(encoding="utf-8").splitlines() for f in sorted(SRC.glob("*.luau"))}
    name = names[0]
    hits = [(f, i) for f, ls in _files.items() for i, l in enumerate(ls, 1) if f'"{name}"' in l]
    for extra in names[1:]:
        if len(hits) <= limit or not extra: break
        near = [(f, i) for f, i in hits if any(f'"{extra}"' in l for l in _files[f][max(0, i - 40):i + 40])]
        if near: hits = near
    return [f"src/{f.name}:{i}" for f, i in hits[:limit]]


def knob_lines(KNOB, rule):
    out = []
    for owner, anchor, what in KNOB.get(rule, []):
        f = SRC / (owner + ".luau")
        if not f.exists(): continue
        for i, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if re.search(anchor, line): out.append(f"src/{f.name}:{i} ({what})"); break
        else: out.append(f"{what} (anchor not found in {owner}.luau)")
    return out


def report(tool, tag, d, SEV, KNOB, src_of, unit, vs=None):
    """Writes captures/doctor/<tag>_scan.md and <tag>_findings.json; prints counts, health and the --vs change."""
    c, fs = d["counts"], d["findings"]
    n = max(d.get("n", 1), 1)
    health = sum(W[SEV.get(k, "L")] * v for k, v in c.items()) * 100 / n
    md = [f"# {tool} scan `{tag}`", "", f"{n} {unit} checked in {d.get('seconds', 0):.1f} s.", "",
          f"Health: {health:.1f} weighted problems per 100 {unit} (H x10, M x2, L x0.5; lower is better).", "", "| sev | rule | count |", "|---|---|---|"]
    for k in sorted(c, key=lambda r: ("HML".index(SEV.get(r, "L")), -c[r])): md.append(f"| {SEV.get(k, '?')} | {k} | {c[k]} |")
    todo = {}
    for f in fs:
        key = (src_of(f), f["rule"])
        todo[key] = todo.get(key, 0) + 1
    md += ["", "## What to modify first", "", "| # | source line | rule | findings | knob |", "|---|---|---|---|---|"]
    ranked = sorted(todo.items(), key=lambda kv: (-"LMH".index(SEV.get(kv[0][1], "L")), -kv[1]))
    for i, ((src, rule), k) in enumerate(ranked[:25], 1):
        md.append(f"| {i} | {src} | {SEV.get(rule, '?')} {rule} | {k} | {(knob_lines(KNOB, rule) or ['-'])[0]} |")
    new = None
    if vs and (OUT / f"{vs}_findings.json").exists():
        old = json.loads((OUT / f"{vs}_findings.json").read_text(encoding="utf-8"))
        seen = {(f["rule"], f["path"]) for f in old["findings"]}
        new = [f for f in fs if (f["rule"], f["path"]) not in seen]
        oc = old["counts"]
        md += ["", f"## Against `{vs}`", "", ", ".join(f"{k} {oc.get(k, 0)}->{c.get(k, 0)}" for k in sorted(set(oc) | set(c)) if oc.get(k, 0) != c.get(k, 0)) or "no change", "",
               f"{len(new)} new findings:"] + [f"- {f['rule']} `{f['path']}`: {f['why']}" for f in new[:40]]
    for rule in sorted({f["rule"] for f in fs}, key=lambda r: ("HML".index(SEV.get(r, "L")), r)):
        ex = [f for f in fs if f["rule"] == rule]
        md += ["", f"## {SEV.get(rule, '?')} {rule} ({len(ex)})", "", "Knob: " + ("; ".join(knob_lines(KNOB, rule)) or "-"), ""]
        md += [f"- `{f['path']}`: {f['why']} ({src_of(f)})" for f in ex[:15]]
    (OUT / f"{tag}_scan.md").write_text("\n".join(md), encoding="utf-8")
    d["health"] = round(health, 1)
    (OUT / f"{tag}_findings.json").write_text(json.dumps({"counts": c, "health": d["health"], "findings": fs}), encoding="utf-8")
    print("counts:", ", ".join(f"{SEV.get(k, '?')} {k} {v}" for k, v in sorted(c.items(), key=lambda kv: ("HML".index(SEV.get(kv[0], "L")), -kv[1]))) or "none",
          f"| {unit} {n} | health {d['health']} | seconds {d.get('seconds', 0):.1f}")
    if new is not None:
        print("vs", vs + ":", ", ".join(f"{k} {oc.get(k, 0)}->{c.get(k, 0)}" for k in sorted(set(oc) | set(c)) if oc.get(k, 0) != c.get(k, 0)) or "no change", f"| {len(new)} new findings")
    print("report:", OUT / f"{tag}_scan.md")
    return new


def gate(d, SEV, tag, vs):
    old = json.loads((OUT / f"{vs}_findings.json").read_text(encoding="utf-8"))["counts"] if vs and (OUT / f"{vs}_findings.json").exists() else {}
    high = {k: v for k, v in d["counts"].items() if SEV.get(k) == "H" and v > 0}
    grew = {k: (old.get(k, 0), v) for k, v in d["counts"].items() if v > old.get(k, 0)} if old else {}
    ok = not high and not grew
    print("GATE", "PASS" if ok else "FAIL", "| broken:", high or "none", "| grew:", grew or "none")
    return ok
