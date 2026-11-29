"""Terrain doctor (2026-11-28): measures the caves against the briefs' rules and says WHICH parts break them and WHICH source line
built them, so cave fixes stop being guesses from a still. Two modes (Studio Play running; NIGHT_SERIAL=1):
    python spike/terrain_doctor.py scan <tag>
        every cave part against the rules in spike/terrain_doctor.luau (flat box walls, featureless floors, checkerboard
        contrast, box steps with no ramp, floating or buried dressing, glare, paper slabs, the part budget); writes
        captures/doctor/<tag>_scan.md: counts, the worst parts per rule with their folder, size and place, the source lines
        that create a part of that name, and the generator knob that controls the rule
        add --vs <older tag> to print each rule's change against that scan (every scan also saves <tag>_scan.json)
    python spike/terrain_doctor.py view <tag> [--eye x,y,z --at x,y,z]
        what fills the camera frame (the player's view, or a scripted camera at --eye looking at --at): 48 x 27 rays name the
        part in every cell; writes captures/doctor/<tag>_view.png (the still with the biggest parts outlined and numbered) and
        <tag>_view.md (each part: share of the frame, Neon / pale / lit hard / a blocker near the lens, its source lines).
        Use it on any still that looks wrong BEFORE changing code: it names the part instead of guessing (the Warden's "white
        beams" took three guesses on 2026-11-28: crystals, then tent panels, then the tent stripes).
    --play starts Play first (and stops it after)."""
import json, pathlib, re, subprocess, sys, time
here = pathlib.Path(__file__).resolve().parent
game = here.parent
sys.path.insert(0, str(here))
import night as N
SRC = game / "src"
OUT = game / "captures" / "doctor"; OUT.mkdir(parents=True, exist_ok=True)
VENV = r"C:\Users\kgsat\Documents\Roblox\Hunyuan3D\.venv\Scripts\python.exe"
# which builder owns each top folder of workspace.Caves (the L2_ prefix is layer 2 of Cave v2)
OWNER = {"Walls": "CaveV2", "Floor": "CaveV2", "Ramps": "CaveV2", "Decor": "CaveV2", "Landmark": "CaveV2", "Lights": "CaveV2", "Moss": "CaveV2",
         "RimGuides": "CaveV2", "V2Water": "CaveV2", "Deposits": "CaveV2", "Camp": "CaveBuilder", "Gate": "CaveBuilder", "Shrines": "CaveBuilder",
         "Nests": "CaveBuilder", "Altar": "CaveBuilder", "Clay": "ClayCaves", "Kit": "CaveKit", "Props": "CaveProps", "Vignettes": "CaveProps",
         "Wayfinding": "GroundSnap", "Ziplines": "Travel", "Hub": "HubBuilder"}
# the generator knob behind each rule (grep anchors in the owning file), so a finding says where the fix goes
KNOB = {
    "longwall": [("CaveV2", r"-- MESH: every solid voxel", "the mesh merges up to 8 x 8 x 6 voxels into one box per colour key: long boxes = long flat walls"),
                 ("CaveV2", r"-- CRUMPLE:", "crumple strength decides how far walls break from flat planes"),
                 ("ClayCaves", r"local function open\(cx, cy, cz\)", "the Clay hall keeps flat planes below 26 studs on purpose (KEEP zones)")],
    "flatfloor": [("CaveV2", r"-- DECOR:", "decor density on floors (stalagmites, boulders, rubble)"),
                  ("CaveV2", r"no per-block floor noise; the floors merge into big slabs", "one tone per place: floors merge into big flat slabs")],
    "contrast": [("CaveV2", r"local function strata\(", "the rock bed formula (bed height, dip, warp)"),
                 ("CaveV2", r"local STRATA = ", "the four bed colours: neighbours must stay within 0.08 lightness"),
                 ("ClayCaves", r"local SB = ", "the Clay hall's bed colours")],
    "step": [("CaveV2", r"-- SMOOTH:", "which ledges get filled"), ("CaveV2", r"-- RAMPS:", "which one-voxel steps get a wedge")],
    "floating": [("CaveProps", r"-- where props may not go", "prop placement"), ("CaveKit", r"function M.WallFootTalus", "kit dressing")],
    "buried": [("CaveProps", r"local function fromMesh", "prop placement and sinking")],
    "glare": [("CaveBuilder", r"local function lantern\(", "camp lantern brightness (its 7th argument)"), ("CaveProps", r"Core = function", "crystal cores are Neon")],
    "thin": [("CaveV2", r"local function part\(g, name", "part sizes")],
}


def lines_for(name, owner=None, limit=3):
    """Source lines that create a part with this name: '"Name"' literals in the owning builder's file. A name that is not a literal
    there (made by a helper or a mesh template) says so instead of pointing at an unrelated file with the same word."""
    pat = '"' + name + '"'
    def scan(f):
        out = []
        for i, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if pat in line and "(" in line: out.append(f"src/{f.name}:{i}")
        return out
    if owner and (SRC / (owner + ".luau")).exists():
        hits = scan(SRC / (owner + ".luau"))
        if hits: return hits[:limit]
        return [f"not a literal in {owner}.luau (a helper argument or a mesh part)"]
    hits = []
    for f in sorted(SRC.glob("*.luau")):
        hits += scan(f)
    return hits[:limit]


def knob_lines(rule):
    out = []
    for owner, anchor, what in KNOB.get(rule, []):
        f = SRC / (owner + ".luau")
        if not f.exists(): continue
        for i, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if re.search(anchor, line):
                out.append(f"src/{f.name}:{i} ({what})"); break
    return out


def run_json(code, where):
    txt = N.lua(code, where)
    for line in reversed(txt.splitlines()):
        line = line.strip()
        if line.startswith("{"): return json.loads(line)
    raise SystemExit("no JSON from Studio:\n" + txt[-600:])


def scan(tag, vs=None):
    d = run_json((here / "terrain_doctor.luau").read_text(encoding="utf-8"), "Server")
    if "error" in d: raise SystemExit(d["error"])
    md = [f"# Terrain doctor scan `{tag}` ({time.strftime('%Y-%m-%d %H:%M')})", "", f"{d['parts']} cave parts." + (f" Scan cut short at part {d['truncated']}." if d.get("truncated") else ""), "",
          "| rule | count |", "|---|---|"]
    for k, v in sorted(d["counts"].items(), key=lambda kv: -kv[1]): md.append(f"| {k} | {v} |")
    md += ["", "Budget per folder: " + ", ".join(f"{k} {v}" for k, v in sorted(d["budget"].items(), key=lambda kv: -kv[1])), ""]
    for rule, items in sorted(d["lists"].items(), key=lambda kv: -d["counts"].get(kv[0], 0)):
        md += [f"## {rule} ({d['counts'][rule]})", "", "Knobs: " + "; ".join(knob_lines(rule) or ["(none mapped)"]), ""]
        bn = sorted(d.get("byName", {}).get(rule, {}).items(), key=lambda kv: -kv[1])[:8]
        if bn: md += ["By part: " + ", ".join(f"`{k}` {v} ({', '.join(lines_for(k.split('/', 1)[1], OWNER.get(k.split('/', 1)[0]), 1)) or '?'})" for k, v in bn), ""]
        names = {}
        for it in items:
            owner = OWNER.get(it["folder"], None)
            key = (it["name"], owner)
            if key not in names: names[key] = lines_for(it["name"], owner)
            md.append(f"- `{it['name']}` in `{it['folder']}`{(' / ' + it['model']) if it.get('model') else ''} at {it['pos']}, size {it['size']}: {it['why']}. Built at: {', '.join(names[key]) or '?'}")
        md.append("")
    p = OUT / f"{tag}_scan.md"
    p.write_text("\n".join(md), encoding="utf-8")
    (OUT / f"{tag}_scan.json").write_text(json.dumps({"counts": d["counts"], "budget": d["budget"], "byName": d.get("byName", {})}), encoding="utf-8")
    print("counts:", json.dumps(d["counts"]), "| parts", d["parts"])
    if vs and (OUT / f"{vs}_scan.json").exists():
        old = json.loads((OUT / f"{vs}_scan.json").read_text(encoding="utf-8"))["counts"]
        print("vs", vs + ":", ", ".join(f"{k} {old.get(k, 0)} -> {d['counts'].get(k, 0)}" for k in sorted(set(old) | set(d["counts"]))))
    print("report:", p)
    return d


def view(tag, eye=None, at=None):
    if eye:
        N.lua("local eye,at=Vector3.new(" + eye + "),Vector3.new(" + at + ") local RS=game:GetService('RunService') _G.DocN=(_G.DocN or 0)+1 local nm='DocCam'.._G.DocN "
              "RS:BindToRenderStep(nm,2003,function() local c=workspace.CurrentCamera c.CameraType=Enum.CameraType.Scriptable c.CFrame=CFrame.lookAt(eye,at) end) "
              "task.delay(8,function() pcall(function() RS:UnbindFromRenderStep(nm) end) if _G.DocN==tonumber(string.sub(nm,7)) then workspace.CurrentCamera.CameraType=Enum.CameraType.Custom end end) return 1", "Client")
        time.sleep(1.2)
    d = run_json((here / "terrain_doctor_view.luau").read_text(encoding="utf-8"), "Client")
    still = N.shot(f"doctor_{tag}")
    cols, rows, cells = d["cols"], d["rows"], d["cells"]
    grid = [int(cells[i:i + 3]) for i in range(0, len(cells), 3)]
    parts = d["parts"]
    order = sorted(range(len(parts)), key=lambda i: -parts[i]["n"])
    md = [f"# Terrain doctor view `{tag}`", "", f"Camera at {[round(x, 1) for x in d['cam']]}, FOV {d['fov']:.0f}." + (f" **The lens is inside geometry for {d['inside']} of {cols * rows} rays.**" if d["inside"] else ""), "",
          "| # | share | part | folder / model | material, colour | flags | built at |", "|---|---|---|---|---|---|---|"]
    top = order[:10]
    for rank, i in enumerate(top, 1):
        e = parts[i]
        flags = [f for f, on in (("NEON", e["neon"]), ("PALE", e["pale"]), (f"LIT {e['lit']:.2f}", e["lit"] >= 0.25), (f"NEAR {e['near']:.1f}", e["near"] < 3 and e["n"] > cols * rows * 0.03)) if on]
        owner = OWNER.get(e["folder"])
        md.append(f"| {rank} | {e['n'] * 100 / (cols * rows):.0f}% | `{e['name']}` ({e['cls']}) | {e['folder']}{(' / ' + e['model']) if e.get('model') else ''} | {e['mat']} {tuple(e['color'])} | {' '.join(flags)} | {', '.join(lines_for(e['name'], owner)) or '?'} |")
    p = OUT / f"{tag}_view.md"
    p.write_text("\n".join(md), encoding="utf-8")
    # the overlay: the ten biggest parts tinted and numbered on the still
    spec = json.dumps({"still": str(still), "out": str(OUT / f"{tag}_view.png"), "cols": cols, "rows": rows, "grid": grid, "top": [i + 1 for i in top],
                       "labels": [f"{r}. {parts[i]['name']} ({parts[i]['folder']})" for r, i in enumerate(top, 1)], "cent": [[parts[i]["cx"], parts[i]["cy"]] for i in top]})
    code = ("import json,sys\nfrom PIL import Image, ImageDraw\ns=json.loads(sys.argv[1])\nim=Image.open(s['still']).convert('RGB')\nW,H=im.size\nov=Image.new('RGBA',(W,H),(0,0,0,0))\nd=ImageDraw.Draw(ov)\n"
            "C=[(255,60,60),(60,200,255),(255,210,40),(120,255,120),(255,120,255),(255,150,60),(160,120,255),(60,255,210),(255,255,255),(140,140,140)]\n"
            "cw,ch=W/s['cols'],H/s['rows']\n"
            "for k,pid in enumerate(s['top']):\n  for i,g in enumerate(s['grid']):\n    if g==pid:\n      c,r=i%s['cols'],i//s['cols']\n      x0,y0,x1,y1=c*cw,r*ch,(c+1)*cw,(r+1)*ch\n      d.rectangle([x0,y0,x1,y1],fill=C[k]+(55,))\n      for dc,dr,ln in ((1,0,[x1,y0,x1,y1]),(-1,0,[x0,y0,x0,y1]),(0,1,[x0,y1,x1,y1]),(0,-1,[x0,y0,x1,y0])):\n        cc,rr=c+dc,r+dr\n        if not(0<=cc<s['cols'] and 0<=rr<s['rows']) or s['grid'][rr*s['cols']+cc]!=pid: d.line(ln,fill=C[k]+(255,),width=2)\n"
            "im=Image.alpha_composite(im.convert('RGBA'),ov)\nd=ImageDraw.Draw(im)\n"
            "for k,(cx,cy) in enumerate(s['cent']):\n  x,y=(cx+0.5)*cw,(cy+0.5)*ch\n  d.rectangle([x-12,y-10,x+12,y+10],fill=(0,0,0,220))\n  d.text((x-6,y-7),str(k+1),fill=C[k]+(255,))\n"
            "d.rectangle([0,H-16*len(s['labels'])-8,420,H],fill=(0,0,0,200))\n"
            "for k,l in enumerate(s['labels']):\n  d.text((6,H-16*len(s['labels'])-4+16*k),l,fill=C[k]+(255,))\n"
            "im.convert('RGB').save(s['out'])\n")
    subprocess.run([VENV, "-I", "-c", code, spec], check=True)
    print("frame:", "; ".join(f"{parts[i]['name']}({parts[i]['folder']}) {parts[i]['n'] * 100 // (cols * rows)}%" for i in top[:6]), "| inside rays", d["inside"])
    print("report:", p, "| overlay:", OUT / f"{tag}_view.png")
    return d


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) < 2: raise SystemExit(__doc__)
    play = "--play" in a
    if play: N.play(True); time.sleep(6)
    try:
        if a[0] == "scan": scan(a[1], a[a.index("--vs") + 1] if "--vs" in a else None)
        elif a[0] == "view":
            eye = a[a.index("--eye") + 1] if "--eye" in a else None
            at = a[a.index("--at") + 1] if "--at" in a else None
            view(a[1], eye, at)
    finally:
        if play: N.play(False)
