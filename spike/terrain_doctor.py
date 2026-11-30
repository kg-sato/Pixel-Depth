"""Terrain doctor (2026-11-28): measures the caves against fixed rules and says WHICH parts break them and WHICH source line built
them, so cave fixes stop being guesses from a still. Studio Play running; NIGHT_SERIAL=1. Commands:
    python spike/terrain_doctor.py selftest
        builds a fixture arena far from the game (spike/terrain_doctor_fixtures.luau: one sealed room per bug kind, plus rooms of
        designs that look odd but are correct), scans it and checks every finding against the labels: precision and recall per
        rule, every false alarm and every miss. Exit code 0 only when both are 100%. Run it after any change to the rules.
    python spike/terrain_doctor.py scan <tag> [--vs <old tag>]
        every cave part against the rules (spike/terrain_doctor.luau has the list and the thresholds); writes
        captures/doctor/<tag>_scan.md (counts by severity, the worst parts per rule with folder, size, place, the source lines that
        build a part of that name and the generator knob behind the rule) and <tag>_findings.json (every finding). --vs prints the
        change per rule and the findings that are NEW against the old scan (a fix must remove its own and add none).
    python spike/terrain_doctor.py gate <tag> --vs <old tag>
        scan, then exit 1 if any H (broken) rule has a finding or any rule grew against the old scan.
    python spike/terrain_doctor.py view <tag> [--eye x,y,z --at x,y,z] [--scan <tag>]
        what fills the camera frame (the player's view, or a scripted camera): 48 x 27 rays name the part in every cell (decor with
        CanQuery off is switched on for the scan); writes <tag>_view.png (the still, the ten biggest parts outlined and numbered),
        <tag>_view.md (share of the frame, Neon / pale / lit / near-lens flags, any finding a scan made on that part, its source).
        Rays that leave the cave in a cave view are holes. Use it on any still that looks wrong BEFORE touching code.
    python spike/terrain_doctor.py inspect <tag> <rule> [first] [count]
        for findings first .. first+count-1 of a rule in scan <tag>: finds an open-air spot that sees the place (rock does not
        block the line), stands the player there and runs `view` on it with the spot marked; writes <tag>_<rule>_<k>_view.png and
        prints what fills the frame. This is how a rule's findings are checked by eye (true bug or false alarm).
    python spike/terrain_doctor.py audit-seeds <tag> [seed ...]
        v2 (2026-11-29): the caves of three seeds (workspace DevCaveSeed, set in Edit; default 1 2 3) and the town (roots Hub),
        one scan each: <tag>_seed<n>_scan.md, <tag>_hub_scan.md; prints the H count of each and fails if any has one. Clears
        DevCaveSeed afterwards and leaves Play running on the hour's own seed.
    --play starts Play first (and stops it after)."""
import json, pathlib, re, subprocess, sys, time
here = pathlib.Path(__file__).resolve().parent
game = here.parent
sys.path.insert(0, str(here))
import night as N
SRC = game / "src"
OUT = game / "captures" / "doctor"; OUT.mkdir(parents=True, exist_ok=True)
VENV = r"C:\Users\kgsat\Documents\Roblox\Hunyuan3D\.venv\Scripts\python.exe"
SEV = {"leak": "H", "gap": "H", "zfight": "H", "intruder": "H", "unanchored": "H", "water": "H", "slab": "H", "deposit": "H", "unreachable": "H",
       "floating": "H", "budget": "H", "floatrock": "H", "waterstep": "H", "overlap": "H", "step": "M", "lowceiling": "M", "zip": "M", "glare": "M",
       "buried": "M", "dup": "M", "sunk": "M", "flatceiling": "M", "boxycorner": "M", "rockpimple": "M",
       "longwall": "L", "flatfloor": "L", "contrast": "L", "thin": "L", "neon": "L"}
OWNER = {"Walls": "CaveV2", "Floor": "CaveV2", "Ramps": "CaveV2", "Decor": "CaveV2", "Landmark": "CaveV2", "Lights": "CaveV2", "Moss": "CaveV2",
         "RimGuides": "CaveV2", "V2Water": "CaveV2", "Deposits": "CaveV2", "Camp": "CaveBuilder", "Gate": "CaveBuilder", "Shrines": "CaveBuilder",
         "Nests": "CaveBuilder", "Altar": "CaveBuilder", "Clay": "ClayCaves", "Kit": "CaveKit", "Props": "CaveProps", "Vignettes": "CaveProps",
         "Wayfinding": "GroundSnap", "Ziplines": "Travel", "Hub": "HubBuilder", "Shafts": "PixelServer.server"}
KNOB = {
    "longwall": [("CaveV2", r"-- MESH: every solid voxel", "the mesh merges up to 8 x 8 x 6 voxels into one box per colour key"),
                 ("CaveV2", r"-- CRUMPLE:", "how far walls break from flat planes"), ("ClayCaves", r"local function open\(cx, cy, cz\)", "the Clay hall keeps flat planes below 26 studs")],
    "flatfloor": [("CaveV2", r"-- DECOR:", "decor density on floors"), ("CaveV2", r"no per-block floor noise; the floors merge", "one tone per place: floors merge into big slabs")],
    "contrast": [("CaveV2", r"local function strata\(", "the rock bed formula"), ("CaveV2", r"local STRATA = ", "the bed colours"),
                 ("CaveV2", r"k = \(isAir\(get\(x, y - 1, z\)\) and 20", "the ceiling / upper-wall colour keys"), ("ClayCaves", r"local SB = ", "the Clay hall's bed colours")],
    "step": [("CaveV2", r"-- SMOOTH:", "which ledges get filled"), ("CaveV2", r"-- RAMPS:", "which risers get a wedge")],
    "lowceiling": [("CaveV2", r"-- CEILING POCKETS", "roof pockets"), ("CaveV2", r"local function passage\(", "passage headroom")],
    "floating": [("CaveV2", r"-- DECOR:", "decor placement"), ("CaveProps", r"-- where props may not go", "prop placement"), ("CaveKit", r"function M.WallFootTalus", "kit dressing")],
    "buried": [("CaveV2", r"-- DECOR:", "decor placement"), ("CaveProps", r"local function fromMesh", "prop placement and sinking")],
    "glare": [("CaveBuilder", r"local function lantern\(", "camp lantern brightness (7th argument)")],
    "neon": [("CaveProps", r"Core = function", "crystal cores are Neon"), ("ClayCaves", r"VioletCrystal", "the Clay hall's crystals")],
    "zfight": [("ZFix", r"function M.fix", "the z-fight nudger")],
    "leak": [("CaveV2", r"local function set\(x, y, z, v\)", "the outer voxels stay rock"), ("ClayCaves", r"-- the shell \(directive v14", "the Clay hall's voxel shell and vault roof")],
    "water": [("CaveV2", r"FillBlock\(.*Material\.Water", "terrain water fill (a lone layer is 2 deep)"), ("CaveKit", r"function M\.RimstoneCurb", "curbs round pool edges")],
    "unreachable": [("CaveV2", r'SetAttribute\("Reach_"', "the walk from camp (one cell sideways, one voxel up)"), ("CaveV2", r"-- RAMPS:", "which risers get a wedge")],
    "intruder": [("PixelServer.server", r"inCaveSpace", "the old mine refresh is skipped in cave space")],
    "deposit": [("GroundSnap", r"function M.snap", "deposits snapped onto rock")],
    "zip": [("GroundSnap", r"function M.clearZips", "props cleared round zip lines")],
    "floatrock": [("CaveV2", r"-- MESH: every solid voxel", "the voxel mesh: a lone solid cluster left in the air"), ("ClayCaves", r"local function open\(cx, cy, cz\)", "the Clay hall's carve")],
    "waterstep": [("CaveV2", r"FillBlock\(.*Material\.Water", "terrain water fill levels"), ("CaveKit", r"function M\.RimstoneCurb", "curbs round pool edges")],
    "overlap": [("CaveV2", r"-- DECOR:", "decor placement"), ("CaveProps", r"-- where props may not go", "prop placement")],
    "sunk": [("CaveProps", r"local function fromMesh", "prop placement and sinking"), ("GroundSnap", r"function M.snap", "snapping props onto rock")],
    "flatceiling": [("CaveV2", r"-- CEILING POCKETS", "roof pockets"), ("CaveKit", r"function M.StoneButtressArch", "ribs under a vault")],
    "boxycorner": [("CaveKit", r"function M.WallFootTalus", "talus along wall feet")],
    "rockpimple": [("CaveV2", r"-- SMOOTH:", "which lone voxels get smoothed away")],
}


def lines_for(name, owner=None, limit=3):
    """Source lines that create a part with this name: '"Name"' literals in the owning builder's file (a name that is not a literal
    there was made by a helper or a mesh template, and that is said instead of pointing at an unrelated file)."""
    pat = '"' + name + '"'
    def scan(f):
        return [f"src/{f.name}:{i}" for i, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1) if pat in line and "(" in line]
    if owner and (SRC / (owner + ".luau")).exists():
        hits = scan(SRC / (owner + ".luau"))
        return hits[:limit] if hits else [f"not a literal in {owner}.luau (a helper argument or a mesh part)"]
    hits = []
    for f in sorted(SRC.glob("*.luau")): hits += scan(f)
    return hits[:limit]


def knob_lines(rule):
    out = []
    for owner, anchor, what in KNOB.get(rule, []):
        f = SRC / (owner + ".luau")
        if not f.exists(): continue
        for i, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if re.search(anchor, line): out.append(f"src/{f.name}:{i} ({what})"); break
    return out


def run_json(code, where):
    txt = N.lua(code, where)
    for line in reversed(txt.splitlines()):
        line = line.strip()
        if line.startswith("{"): return json.loads(line)
    raise SystemExit("no JSON from Studio:\n" + txt[-800:])


def setg(**kv):
    lua = " ".join(f"_G.{k} = {v}" for k, v in kv.items())
    N.lua(lua + " return 1", "Server")


def run_scan():
    d = run_json((here / "terrain_doctor.luau").read_text(encoding="utf-8"), "Server")
    if "error" in d: raise SystemExit(d["error"])
    allf, s = [], 1
    while True:
        page = run_json("local HS=game:GetService('HttpService') local r=_G.DocResult local s=" + str(s) + " local out={} for i=s,math.min(s+399,#r.findings) do out[#out+1]=r.findings[i] end "
                        "return HS:JSONEncode({n=#r.findings,f=out,expected=(s==1) and r.expected or nil})", "Server")
        allf += page["f"]
        if s == 1: d["expected"] = page.get("expected") or {}
        s += 400
        if s > page["n"]: break
    d["findings"] = allf
    return d


def report(tag, d, vs=None):
    hdr = sorted(d["counts"].items(), key=lambda kv: ("HML".index(SEV.get(kv[0], "L")), -kv[1]))
    md = [f"# Terrain doctor scan `{tag}` ({time.strftime('%Y-%m-%d %H:%M')})", "", f"{d['parts']} parts scanned in {d['timing'].get('rest', '?')} s.", "",
          "| severity | rule | count |", "|---|---|---|"] + [f"| {SEV.get(k, '?')} | {k} | {v} |" for k, v in hdr]
    md += ["", "Budget per folder: " + ", ".join(f"{k} {v}" for k, v in sorted(d["budget"].items(), key=lambda kv: -kv[1])), ""]
    W = {"H": 10, "M": 2, "L": 0.5}
    health = sum(W[SEV.get(k, "L")] * v for k, v in d["counts"].items()) * 1000 / max(d["parts"], 1)
    md += [f"Health: {health:.1f} weighted problems per 1000 parts (H x10, M x2, L x0.5; lower is better).", ""]
    # what to modify: findings grouped by the source line that builds the part, biggest first
    todo = {}
    for f in d["findings"]:
        if f["name"].startswith("Terrain water"): src = "terrain water fill"
        elif f["rule"] in ("unreachable", "budget"): src = f"the {f['name']} layout as a whole"
        else: src = (lines_for(f["name"], OWNER.get(f["folder"]), 1) or ["?"])[0]
        key = (src, f["rule"])
        todo[key] = todo.get(key, 0) + 1
    md += ["## What to modify first", "", "| # | source line | rule | findings | knob |", "|---|---|---|---|---|"]
    ranked = sorted(todo.items(), key=lambda kv: (-"LMH".index(SEV.get(kv[0][1], "L")), -kv[1]))
    for i, ((src, rule), n) in enumerate(ranked[:20], 1):
        md.append(f"| {i} | {src} | {SEV.get(rule, '?')} {rule} | {n} | {(knob_lines(rule) or ['-'])[0]} |")
    md.append("")
    d["health"] = round(health, 1)
    new = None
    if vs and (OUT / f"{vs}_findings.json").exists():
        old = json.loads((OUT / f"{vs}_findings.json").read_text(encoding="utf-8"))
        oc = old["counts"]
        oldk = {f["rule"] + "|" + f["path"] for f in old["findings"]}
        new = [f for f in d["findings"] if f["rule"] + "|" + f["path"] not in oldk]
        md += [f"## Against `{vs}`", "", ", ".join(f"{k} {oc.get(k, 0)} -> {d['counts'].get(k, 0)}" for k in sorted(set(oc) | set(d["counts"]))), "",
               f"{len(new)} findings are new:", ""] + [f"- {f['rule']}: `{f['path']}` ({f['why']})" for f in new[:40]] + [""]
    for rule, items in sorted(d["lists"].items(), key=lambda kv: ("HML".index(SEV.get(kv[0], "L")), -d["counts"].get(kv[0], 0))):
        md += [f"## {SEV.get(rule, '?')} {rule} ({d['counts'][rule]})", "", "Knobs: " + ("; ".join(knob_lines(rule)) or "(none mapped)"), ""]
        bn = sorted(d.get("byName", {}).get(rule, {}).items(), key=lambda kv: -kv[1])[:8]
        if bn: md += ["By part: " + ", ".join(f"`{k}` {v} ({', '.join(lines_for(k.split('/', 1)[1], OWNER.get(k.split('/', 1)[0]), 1))})" for k, v in bn), ""]
        for it in items:
            src = ", ".join(lines_for(it["name"], OWNER.get(it["folder"]))) if not it["name"].startswith("Terrain water") else "terrain"
            md.append(f"- `{it['name']}` in `{it['folder']}`{(' / ' + it['model']) if it.get('model') else ''} at {it.get('pos')}, size {it.get('size')}: {it['why']}. Built at: {src}")
        md.append("")
    (OUT / f"{tag}_scan.md").write_text("\n".join(md), encoding="utf-8")
    (OUT / f"{tag}_findings.json").write_text(json.dumps({"counts": d["counts"], "budget": d["budget"], "findings": d["findings"]}), encoding="utf-8")
    print("counts:", ", ".join(f"{SEV.get(k, '?')} {k} {v}" for k, v in hdr), "| parts", d["parts"], "| health", d.get("health"), "| seconds", d["timing"].get("rest"))
    if vs and new is not None:
        oc = json.loads((OUT / f"{vs}_findings.json").read_text(encoding="utf-8"))["counts"]
        print("vs", vs + ":", ", ".join(f"{k} {oc.get(k, 0)}->{d['counts'].get(k, 0)}" for k in sorted(set(oc) | set(d["counts"])) if oc.get(k, 0) != d["counts"].get(k, 0)) or "no change", f"| {len(new)} new findings")
    print("report:", OUT / f"{tag}_scan.md")
    return d, new


def scan(tag, vs=None, roots=None):
    setg(DOC_ROOTS="{ " + ", ".join(f'"{r}"' for r in roots) + " }" if roots else "nil", DOC_BUDGET="nil", DOC_EXTRA="nil", DOC_MAX="12")
    return report(tag, run_scan(), vs)


def gate(tag, vs):
    d, new = scan(tag, vs)
    old = json.loads((OUT / f"{vs}_findings.json").read_text(encoding="utf-8"))["counts"] if vs and (OUT / f"{vs}_findings.json").exists() else {}
    high = {k: v for k, v in d["counts"].items() if SEV.get(k) == "H" and v > 0}
    grew = {k: (old.get(k, 0), v) for k, v in d["counts"].items() if v > old.get(k, 0)} if old else {}
    ok = not high and not grew
    print("GATE", "PASS" if ok else "FAIL", "| broken:", high or "none", "| grew:", grew or "none")
    sys.exit(0 if ok else 1)


def selftest():
    print("building fixtures:", (N.lua("_G.DOC_FIX_CLEAN = nil " + (here / "terrain_doctor_fixtures.luau").read_text(encoding="utf-8"), "Server").splitlines() or ["?"])[-1])
    time.sleep(1.0)
    setg(DOC_ROOTS='{ "DocFixture" }', DOC_BUDGET="10", DOC_EXTRA='{ "DocIntruder" }', DOC_MAX="500")
    try:
        d = run_scan()
    finally:
        setg(DOC_ROOTS="nil", DOC_BUDGET="nil", DOC_EXTRA="nil", DOC_MAX="12", DOC_FIX_CLEAN="true")
        N.lua((here / "terrain_doctor_fixtures.luau").read_text(encoding="utf-8"), "Server")
        setg(DOC_FIX_CLEAN="nil")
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
        print(f"{r:12s}  {SEV.get(r, '?')}  {len(tp):3d} {len(fp):3d} {len(fn):3d}   {prec * 100:6.1f}% {rec * 100:6.1f}%")
        fp_all += [(r, p, w) for p, w in fp]
        fn_all += [(r, p) for p in fn]
    untested = [r for r in SEV if r not in exp]
    for r, p, w in fp_all: print("  FALSE ALARM", r, p, "-", w)
    for r, p in fn_all: print("  MISSED     ", r, p)
    if untested: print("  rules with no fixture:", ", ".join(untested))
    ok = not fp_all and not fn_all and not untested
    print("SELFTEST", "PASS" if ok else "FAIL", f"({sum(len(v) for v in exp.values())} labelled problems, {len(d['findings'])} findings, {d['parts']} parts)")
    (OUT / "selftest.json").write_text(json.dumps({"fp": fp_all, "fn": fn_all, "untested": untested}), encoding="utf-8")
    sys.exit(0 if ok else 1)


def inspect(tag, rule, first=1, count=3):
    fs = [f for f in json.loads((OUT / f"{tag}_findings.json").read_text(encoding="utf-8"))["findings"] if f["rule"] == rule and f.get("pos")]
    for k in range(first, min(first + count, len(fs) + 1)):
        f = fs[k - 1]
        x, y, z = f["pos"]
        m = re.search(r"escapes toward \(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", f["why"])
        if rule == "leak" and m: # look from the sample point along the escaping ray: the hole is in the middle of the frame
            dx, dy, dz = (float(v) for v in m.groups())
            N.lua(f"local p = game.Players:GetPlayers()[1] if p and p.Character then p.Character.HumanoidRootPart.CFrame = CFrame.new({x - dx * 3},{y - dy * 3 + 3},{z - dz * 3}) end", "Server")
            print(f"#{k} {f['name']} in {f['folder']} at {f['pos']}: {f['why']}  | looking along the ray", flush=True)
            time.sleep(1.0)
            view(f"{tag}_{rule}_{k}", f"{x},{y},{z}", f"{x + dx * 40},{y + dy * 40},{z + dz * 40}", tag, target=(x + dx * 40, y + dy * 40, z + dz * 40))
            continue
        nm = "" if f["name"].startswith("Terrain water") else f["name"].replace('"', '')
        spot = (N.lua(f'_G.DOC_SPOT = {{ pos = Vector3.new({x},{y},{z}), name = "{nm}" }} ' + (here / "terrain_doctor_spot.luau").read_text(encoding="utf-8"), "Server").splitlines() or ["none"])[-1]
        print(f"#{k} {f['name']} in {f['folder']} at {f['pos']}: {f['why']}  | eye {spot}", flush=True)
        if spot == "none" or "," not in spot:
            print("   no open spot sees it (inside rock or a closed pocket)")
            continue
        time.sleep(1.0)
        view(f"{tag}_{rule}_{k}", spot, f"{x},{y},{z}", tag, target=(x, y, z), target_path=f["path"])


def view(tag, eye=None, at=None, scan_tag=None, target=None, target_path=None):
    if eye:
        N.lua("local eye,at=Vector3.new(" + eye + "),Vector3.new(" + at + ") local RS=game:GetService('RunService') _G.DocN=(_G.DocN or 0)+1 local nm='DocCam'.._G.DocN "
              "RS:BindToRenderStep(nm,2003,function() local c=workspace.CurrentCamera c.CameraType=Enum.CameraType.Scriptable c.CFrame=CFrame.lookAt(eye,at) end) "
              "task.delay(8,function() pcall(function() RS:UnbindFromRenderStep(nm) end) if _G.DocN==tonumber(string.sub(nm,7)) then workspace.CurrentCamera.CameraType=Enum.CameraType.Custom end end) return 1", "Client")
        time.sleep(1.2)
    pre = ("_G.DOC_TARGET = Vector3.new(" + ",".join(str(v) for v in target) + ") ") if target else "_G.DOC_TARGET = nil "
    d = run_json(pre + (here / "terrain_doctor_view.luau").read_text(encoding="utf-8"), "Client")
    still = N.shot(f"doctor_{tag}")
    cols, rows, cells = d["cols"], d["rows"], d["cells"]
    grid = [int(cells[i:i + 3]) for i in range(0, len(cells), 3)]
    parts = d["parts"]
    byPath = {}
    st = scan_tag
    if st is None:
        js = sorted(OUT.glob("*_findings.json"), key=lambda p: p.stat().st_mtime)
        st = js[-1].name.replace("_findings.json", "") if js else None
    if st and (OUT / f"{st}_findings.json").exists():
        for f in json.loads((OUT / f"{st}_findings.json").read_text(encoding="utf-8"))["findings"]: byPath.setdefault(f["path"], []).append(f["rule"])
    order = sorted(range(len(parts)), key=lambda i: -parts[i]["n"])
    void = grid.count(0)
    md = [f"# Terrain doctor view `{tag}`", "", f"Camera at {[round(x, 1) for x in d['cam']]}, FOV {d['fov']:.0f}." + (f" Findings from scan `{st}`." if st else ""),
          (f"**The lens is inside geometry for {d['inside']} of {cols * rows} rays.** " if d["inside"] else "") + (f"**{void} rays ({void * 100 // (cols * rows)}%) hit nothing: in a cave that is a hole or open sky.**" if void else ""), "",
          "| # | share | part | folder / model | material, colour | flags | findings | built at |", "|---|---|---|---|---|---|---|---|"]
    top = order[:10]
    for rank, i in enumerate(top, 1):
        e = parts[i]
        flags = [f for f, on in (("NEON", e["neon"]), ("PALE", e["pale"]), (f"LIT {e['lit']:.2f}", e["lit"] >= 0.25), (f"NEAR {e['near']:.1f}", e["near"] < 3 and e["n"] > cols * rows * 0.03)) if on]
        md.append(f"| {rank} | {e['n'] * 100 / (cols * rows):.0f}% | `{e['name']}` ({e['cls']}) | {e['folder']}{(' / ' + e['model']) if e.get('model') else ''} | {e['mat']} {tuple(e['color'])} | {' '.join(flags)} | {', '.join(sorted(set(byPath.get(e['path'], [])))) or '-'} | {', '.join(lines_for(e['name'], OWNER.get(e['folder']))) or '?'} |")
    flagged = [(parts[i], byPath[parts[i]["path"]]) for i in order if parts[i]["path"] in byPath]
    if flagged: md += ["", "Parts in view with scan findings: " + "; ".join(f"`{e['name']}` ({e['folder']}): {', '.join(sorted(set(r)))}" for e, r in flagged[:20])]
    (OUT / f"{tag}_view.md").write_text("\n".join(md), encoding="utf-8")
    spec = json.dumps({"still": str(still), "out": str(OUT / f"{tag}_view.png"), "cols": cols, "rows": rows, "grid": grid, "top": [i + 1 for i in top],
                       "labels": [f"{r}. {parts[i]['name']} ({parts[i]['folder']})" + (" !" + ",".join(sorted(set(byPath[parts[i]['path']]))) if parts[i]["path"] in byPath else "") for r, i in enumerate(top, 1)],
                       "cent": [[parts[i]["cx"], parts[i]["cy"]] for i in top], "target": d.get("target"),
                       "tpid": next((i + 1 for i, e in enumerate(parts) if target_path and e["path"] == target_path), 0), "raw": str(OUT / f"{tag}_raw.png")})
    code = ("import json,sys\nfrom PIL import Image, ImageDraw\ns=json.loads(sys.argv[1])\nim=Image.open(s['still']).convert('RGB')\nW,H=im.size\n"
            "raw=im.copy()\nrd=ImageDraw.Draw(raw)\ncw,ch=W/s['cols'],H/s['rows']\n"
            "if s.get('tpid'):\n  for i,g in enumerate(s['grid']):\n    if g==s['tpid']:\n      c,r=i%s['cols'],i//s['cols']\n      x0,y0,x1,y1=c*cw,r*ch,(c+1)*cw,(r+1)*ch\n"
            "      for dc,dr,ln in ((1,0,[x1,y0,x1,y1]),(-1,0,[x0,y0,x0,y1]),(0,1,[x0,y1,x1,y1]),(0,-1,[x0,y0,x1,y0])):\n        cc,rr=c+dc,r+dr\n"
            "        if not(0<=cc<s['cols'] and 0<=rr<s['rows']) or s['grid'][rr*s['cols']+cc]!=s['tpid']: rd.line(ln,fill=(255,255,0),width=3)\n"
            "t=s.get('target')\nif t:\n  x,y=t[0]*W,t[1]*H\n  rd.ellipse([x-20,y-20,x+20,y+20],outline=(255,255,0),width=3)\n"
            "from PIL import ImageEnhance, ImageOps\nraw=ImageOps.autocontrast(raw,cutoff=1)\nraw=ImageEnhance.Brightness(raw).enhance(1.3)\n"
            "raw.save(s['raw'])\nov=Image.new('RGBA',(W,H),(0,0,0,0))\nd=ImageDraw.Draw(ov)\n"
            "C=[(255,60,60),(60,200,255),(255,210,40),(120,255,120),(255,120,255),(255,150,60),(160,120,255),(60,255,210),(255,255,255),(140,140,140)]\n"
            "cw,ch=W/s['cols'],H/s['rows']\nG=s['grid'];cols=s['cols'];rows=s['rows']\n"
            "for i,g in enumerate(G):\n  if g==0:\n    c,r=i%cols,i//cols\n    d.rectangle([c*cw,r*ch,(c+1)*cw,(r+1)*ch],fill=(255,0,255,90))\n"
            "for k,pid in enumerate(s['top']):\n  for i,g in enumerate(G):\n    if g==pid:\n      c,r=i%cols,i//cols\n      x0,y0,x1,y1=c*cw,r*ch,(c+1)*cw,(r+1)*ch\n      d.rectangle([x0,y0,x1,y1],fill=C[k]+(50,))\n"
            "      for dc,dr,ln in ((1,0,[x1,y0,x1,y1]),(-1,0,[x0,y0,x0,y1]),(0,1,[x0,y1,x1,y1]),(0,-1,[x0,y0,x1,y0])):\n        cc,rr=c+dc,r+dr\n"
            "        if not(0<=cc<cols and 0<=rr<rows) or G[rr*cols+cc]!=pid: d.line(ln,fill=C[k]+(255,),width=2)\n"
            "im=Image.alpha_composite(im.convert('RGBA'),ov)\nd=ImageDraw.Draw(im)\n"
            "for k,(cx,cy) in enumerate(s['cent']):\n  x,y=(cx+0.5)*cw,(cy+0.5)*ch\n  d.rectangle([x-12,y-10,x+12,y+10],fill=(0,0,0,220))\n  d.text((x-6,y-7),str(k+1),fill=C[k]+(255,))\n"
            "t=s.get('target')\nif t:\n  x,y=t[0]*W,t[1]*H\n  for r in (18,20,22): d.ellipse([x-r,y-r,x+r,y+r],outline=(255,255,0,255),width=2)\n  d.line([x-30,y,x-12,y],fill=(255,255,0,255),width=3)\n  d.line([x+12,y,x+30,y],fill=(255,255,0,255),width=3)\n"
            "d.rectangle([0,H-16*len(s['labels'])-8,480,H],fill=(0,0,0,200))\n"
            "for k,l in enumerate(s['labels']):\n  d.text((6,H-16*len(s['labels'])-4+16*k),l,fill=C[k]+(255,))\n"
            "im.convert('RGB').save(s['out'])\n")
    subprocess.run([VENV, "-I", "-c", code, spec], check=True)
    print("frame:", "; ".join(f"{parts[i]['name']}({parts[i]['folder']}) {parts[i]['n'] * 100 // (cols * rows)}%" + ("!" + ",".join(sorted(set(byPath[parts[i]['path']]))) if parts[i]["path"] in byPath else "") for i in top[:6]),
          "| inside", d["inside"], "| void", void)
    print("report:", OUT / f"{tag}_view.md", "| overlay:", OUT / f"{tag}_view.png")
    return d


def audit_seeds(tag, seeds=(1, 2, 3)):
    out = {}
    def H(d): return sum(v for k, v in d["counts"].items() if SEV.get(k) == "H")
    try:
        for s in seeds:
            N.play(False); time.sleep(1.5)
            N.lua(f"workspace:SetAttribute('DevCaveSeed', {s}) return 1", "Edit")
            N.play(True); time.sleep(16)  # the late passes (kit, tidy, z-fix, settle) end about 12 s in: 5 s scanned half-built caves
            d, _ = scan(f"{tag}_seed{s}")
            out[f"seed{s}"] = H(d)
    finally:
        N.play(False); time.sleep(1.5)
        N.lua("workspace:SetAttribute('DevCaveSeed', nil) return 1", "Edit")
        N.play(True); time.sleep(16)
    d, _ = scan(f"{tag}_hub", roots=["Hub"])
    out["hub"] = H(d)
    print("AUDIT", tag, " ".join(f"{k}:{v}H" for k, v in out.items()), "| PASS" if not any(out.values()) else "| FAIL")
    return out


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a: raise SystemExit(__doc__)
    opt = lambda k: a[a.index(k) + 1] if k in a else None
    play = "--play" in a
    if play: N.play(True); time.sleep(6)
    try:
        if a[0] == "selftest": selftest()
        elif a[0] == "scan": scan(a[1], opt("--vs"))
        elif a[0] == "gate": gate(a[1], opt("--vs"))
        elif a[0] == "audit-seeds": sys.exit(0 if not any(audit_seeds(a[1], [int(x) for x in a[2:] if x.isdigit()] or (1, 2, 3)).values()) else 1)
        elif a[0] == "view": view(a[1], opt("--eye"), opt("--at"), opt("--scan"))
        elif a[0] == "inspect": inspect(a[1], a[2], int(a[3]) if len(a) > 3 and a[3].isdigit() else 1, int(a[4]) if len(a) > 4 and a[4].isdigit() else 3)
        else: raise SystemExit(__doc__)
    finally:
        if play: N.play(False)
