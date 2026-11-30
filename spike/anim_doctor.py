"""Animation doctor (2026-11-28, the user: "do the exact same [as the terrain doctor] for ... animations"): watches everything
that moves for a few seconds, frame by frame, and says WHICH part, rig or widget moves wrong, HOW (the rule and the moment) and
WHICH source line names it. Studio Play running; NIGHT_SERIAL=1. Commands:
    python spike/anim_doctor.py selftest [-v]
        starts the fixture motions (spike/anim_doctor_fixtures.luau: each fault beside correct motion that looks like it), watches
        only them and scores every finding against the labels. Exit 0 only at 100% precision and recall on every rule.
    python spike/anim_doctor.py scan <tag> [--window s] [--vs <old>] [--fx <event>] [--dev Attr=luaValue]
        watches the live game (default 3 s): every part that moves, every widget on the screen guis, every rig. Writes
        captures/doctor/<tag>_scan.md (counts, health, "What to modify first") and <tag>_findings.json (each with its speed curve).
        Run it while the thing to judge is happening (a pet following, a ride); --fx openForge has the server fire that client
        Fx event 1.2 s into the window, so a menu's real opening is judged (hidden top-level panels are watched too).
    python spike/anim_doctor.py gate <tag> --vs <old>
        scan, then exit 1 if an H rule has a finding or any rule grew.
    python spike/anim_doctor.py inspect <tag> <rule> [first] [count]
        draws each finding's speed curve (speed per frame over the window, the moment marked): captures/doctor/<tag>_<rule>_<k>.png.
        A pop is a lone spike, jitter a comb, a stutter gaps to zero, linear a flat-topped box, an In easing a ramp up to a wall.
    python spike/anim_doctor.py rigs <tag> [name ...] [--live]
        v2 (2026-11-29): builds every pet and NPC/boss rig of Shared.PetVoxels far away (one Studio call each) and drives it through
        rest, idle, walk and every act, frame by frame: detached bones, joints drifting off their sockets, limbs sinking into the
        body, rotation pops; findings name the rig, bone, pose and builder. --live also opens the NPC portrait stage on each
        town NPC and plays its six emotions (Shared.CharRigs' emotion transforms), watching the live rig."""
import json, subprocess, sys, time
import doctor_common as C
from doctor_common import N, OUT, here
SEV = {"pop": "H", "jitter": "H", "detached": "H", "pivotdrift": "H", "rotpop": "H", "hudleak": "H", "stutter": "M", "slide": "M", "linear": "M",
       "slow": "M", "meshclip": "M", "camcurve": "M", "hardstop": "L"}
KNOB = {
    "linear": [("PixelClient.client", r"^local function tween\(", "the client's tween helper: pass an Out or InOut easing")],
    "hardstop": [("PixelClient.client", r"^local function tween\(", "the client's tween helper: an entrance eases Out, not In")],
    "slow": [("PixelClient.client", r"^local function tween\(", "the client's tween helper: UI moves 0.15 to 0.4 s")],
    "pop": [("Juice", r"^local", "the juice helpers (a snap between two tweens, a reset mid-move)")],
    "stutter": [("Juice", r"^local", "a motion that waits on a yield each step (task.wait in a loop) instead of a frame event")],
    "jitter": [("Juice", r"^local", "two motions fighting over one property (a tween and a per-frame set)")],
    "slide": [("CharRigs", r"^function M\.", "the rig's walk cycle (play a walk track while it travels)")],
    "detached": [("PetVoxels", r"^rigAnimate = function", "the plate rig's per-frame bone transforms (xfOf)"), ("CharRigs", r"local function emote", "emotion transforms on bone sets")],
    "pivotdrift": [("CharRigs", r"local function emote", "an emotion turns a bone set about one pivot: a child outside the set drifts"), ("PetVoxels", r"local function xfOf", "joint pivots")],
    "meshclip": [("CharRigs", r"^local POSE", "emotion pose amplitudes"), ("PetVoxels", r"^local ACT = ", "act amplitudes")],
    "rotpop": [("PetVoxels", r"^local ACT = ", "an act that snaps a turn in one frame")],
    "hudleak": [("PixelClient.client", r"local modal = forge.Visible", "the modal state that hides the HUD and prompts"), ("Cine", r"^function M\.focus", "a cinematic's focus")],
    "camcurve": [("Cine", r"^function M\.bezier", "Shared.Cine curves (bezier, quintOut)")],
}
SCAN = (here / "anim_doctor.luau").read_text(encoding="utf-8")


def src_of(f):
    if f.get("src"): return f["src"]
    if f.get("kind") == "camera": return "the scripted camera of the cinematic (Shared.Cine users)"
    if f.get("kind") == "ui":
        import ui_doctor
        return ui_doctor.src_of(f)
    return (C.lines_for((f["name"], f.get("parent")), 1) or [f"no \"{f['name']}\" literal in src (a helper builds it)"])[0]


def run(window=3, roots="nil", fx=None, dev=None):
    N.lua(f"_G.ANIM_ROOTS = {roots} _G.ANIM_WINDOW = {window} return 1", "Client")
    if dev:  # --dev Name=value: the server sets that player attribute 1.2 s in (a Studio test hook plays its cut: DevDeath=true, DevBossFx="p2")
        k, v = dev.split("=", 1)
        N.lua(f"task.delay(1.2, function() game.Players:GetPlayers()[1]:SetAttribute('{k}', {v}) end) return 1", "Server")
    if fx:  # the server fires the client's own Fx event 1.2 s in: the real opening, judged while it plays
        N.lua(f"task.delay(1.2, function() game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], '{fx}') end) return 1", "Server")
    return C.run_scan(SCAN, "Client", "ANDResult", 40)  # each finding carries its curve


def scan(tag, vs=None, window=3, fx=None, dev=None):
    d = run(window, fx=fx, dev=dev)
    C.report("Animation doctor", tag, d, SEV, KNOB, src_of, "moving things", vs)
    return d


CAM_CASES = [("camLin", "camcurve"), ("camEased", None), ("camFrozen", "camcurve"), ("camLens", "camcurve")]


def selftest():
    """The main fixture window (parts, rigs, voxel rigs, widgets), then one window per camera case (the camEased case also holds the
    HUD-leak fixtures); one score over all of them."""
    fx = (here / "anim_doctor_fixtures.luau").read_text(encoding="utf-8")
    d = {"findings": [], "expected": {}, "counts": {}}
    try:
        for phase, cam_expect in [("main", None)] + CAM_CASES:
            print(f"starting fixtures {phase}:", (N.lua(f"_G.DOC_ANIM_CLEAN = nil _G.DOC_ANIM_PHASE = '{phase}' " + fx, "Client").splitlines() or ["?"])[-1])
            time.sleep(1.0)
            tag = "nil" if phase == "main" else f"'#{phase}'"
            exp = f"'{cam_expect}'" if cam_expect else "nil"
            N.lua(f"_G.ANIM_CAM_TAG = {tag} _G.ANIM_CAM_EXPECT = {exp} return 1", "Client")
            p = run(3.6 if phase == "main" else 2.5, '{ "DocAnimFixture", "DocAnimUI", "DocHUD" }')
            if phase == "main": print(f"watched {p.get('parts')} parts, {p.get('widgets')} widgets, {p.get('rigs')} rigs, {p.get('voxelRigs')} voxel rigs over {p.get('frames')} logic frames")
            d["findings"] += p["findings"]; d["expected"].update(p["expected"])
            N.lua("_G.DOC_ANIM_CLEAN = true " + fx, "Client")
    finally:
        N.lua("_G.DOC_ANIM_CLEAN = true " + fx, "Client")
        N.lua("_G.DOC_ANIM_CLEAN = nil _G.ANIM_ROOTS = nil _G.ANIM_CAM_TAG = nil _G.ANIM_CAM_EXPECT = nil _G.DOC_ANIM_PHASE = nil return 1", "Client")
    ok = C.score(d, SEV)
    (OUT / "anim_selftest.json").write_text(json.dumps(d["findings"]), encoding="utf-8")
    sys.exit(0 if ok else 1)


def inspect(tag, rule, first=1, count=3):
    fs = [f for f in json.loads((OUT / f"{tag}_findings.json").read_text(encoding="utf-8"))["findings"] if f["rule"] == rule]
    pick = fs[first - 1:first - 1 + count]
    if not pick: raise SystemExit(f"no {rule} findings in {tag}")
    for k, f in enumerate(pick, first):
        print(f"#{k} {f['path'][:100]}: {f['why']}  | {src_of(f)}")
        if not f.get("curve"): continue
        spec = json.dumps({"curve": f["curve"], "at": f.get("at"), "title": f"{rule}: {f['name']} - {f['why']}"[:110], "out": str(OUT / f"{tag}_{rule}_{k}.png"), "unit": "px/s" if f.get("kind") == "ui" else "studs/s"})
        code = ("import json,sys\nfrom PIL import Image, ImageDraw\ns=json.loads(sys.argv[1])\nc=s['curve']\nW,H=900,300\nim=Image.new('RGB',(W,H),(18,18,28))\nd=ImageDraw.Draw(im)\n"
                "m=max(max(c),1e-6)\nn=len(c)\nX=lambda i:40+i*(W-60)/max(n-1,1)\nY=lambda v:H-30-v/m*(H-70)\n"
                "for g in range(5):\n  y=H-30-g*(H-70)/4\n  d.line([40,y,W-20,y],fill=(40,40,60))\n  d.text((2,y-6),f'{m*g/4:.1f}',fill=(150,150,170))\n"
                "pts=[(X(i),Y(v)) for i,v in enumerate(c)]\nd.line(pts,fill=(120,220,255),width=2)\n"
                "for p in pts: d.rectangle([p[0]-1,p[1]-1,p[0]+1,p[1]+1],fill=(255,255,255))\n"
                "if s.get('at') is not None:\n  x=40+s['at']/3.0*(W-60)\n  d.line([x,20,x,H-30],fill=(255,220,0),width=2)\n"
                "d.text((44,6),s['title']+'   ('+s['unit']+', one point a frame)',fill=(255,255,255))\nim.save(s['out'])\n")
        subprocess.run([C.VENV, "-I", "-c", code, spec], check=True)
        print("   curve:", OUT / f"{tag}_{rule}_{k}.png")


TOWN_NPCS = ["Bolt", "Maribel", "KilnKeeper", "Smudge", "Pip", "Juniper", "Tock"]
EMOS = ["proud", "excited", "surprised", "worried", "shy", "thinking"]


def rigs(tag, names=None, live=False):
    """Every rig through its poses (one Studio call per rig), then (--live) the town NPCs' emotions on the live portrait stage."""
    if not names:
        names = C.run_json("local PV = require(game.ReplicatedStorage.Shared.PetVoxels) local t = {} for n in PV.RIG or {} do t[#t+1] = n end "
                           "for n in PV.CHAR or {} do t[#t+1] = n end table.sort(t) return game:GetService('HttpService'):JSONEncode(t)", "Client")
    d = {"findings": [], "expected": {}, "counts": {}, "n": 0, "seconds": 0}
    for name in names:
        N.lua(f"_G.ANIM_RIGS = {{ '{name}' }} return 1", "Client")
        try:
            p = C.run_scan(SCAN, "Client", "ANDResult", 40)
        finally:
            N.lua("_G.ANIM_RIGS = nil return 1", "Client")
        print(f"  {name}: {', '.join(f'{k} {v}' for k, v in p['counts'].items()) or 'clean'}{' (NOT BUILT)' if p.get('unbuilt') else ''} | {p.get('frames')} frames {p.get('seconds', 0):.1f} s")
        d["findings"] += p["findings"]; d["n"] += 1; d["seconds"] += p.get("seconds", 0)
        for k, v in p["counts"].items(): d["counts"][k] = d["counts"].get(k, 0) + v
    if live:
        for npc in TOWN_NPCS:
            N.lua(f"game.Players.LocalPlayer:SetAttribute('DevNpcStage', '{npc}') return 1", "Client"); time.sleep(2.2)
            for emo in EMOS:
                N.lua(f"game.Players.LocalPlayer:SetAttribute('DevNpcEmotion', '{emo}') _G.ANIM_ONLY_RIGS = true _G.ANIM_POSE = '{emo}' return 1", "Client")
                try:
                    p = run(1.8, '{ "CharRigsVis" }')
                finally:
                    N.lua("_G.ANIM_ONLY_RIGS = nil _G.ANIM_POSE = nil return 1", "Client")
                for f in p["findings"]: f["why"] = f"[{npc} {emo}] " + f["why"]
                d["findings"] += p["findings"]
                for k, v in p["counts"].items(): d["counts"][k] = d["counts"].get(k, 0) + v
            N.lua("game.Players.LocalPlayer:SetAttribute('DevNpcStage', '') return 1", "Client"); time.sleep(1.2)
    C.report("Animation doctor (rigs)", tag, d, SEV, KNOB, src_of, "rigs", None)
    print("RIGS H:", sum(v for k, v in d["counts"].items() if SEV.get(k) == "H"))
    return d


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a: raise SystemExit(__doc__)
    opt = lambda k: a[a.index(k) + 1] if k in a else None
    if a[0] == "selftest": selftest()
    elif a[0] == "scan": scan(a[1], opt("--vs"), float(opt("--window") or 3), opt("--fx"), opt("--dev"))
    elif a[0] == "gate":
        d = scan(a[1], opt("--vs"), float(opt("--window") or 3))
        sys.exit(0 if C.gate(d, SEV, a[1], opt("--vs")) else 1)
    elif a[0] == "inspect": inspect(a[1], a[2], int(a[3]) if len(a) > 3 else 1, int(a[4]) if len(a) > 4 else 3)
    elif a[0] == "rigs": rigs(a[1], [x for x in a[2:] if not x.startswith("--")] or None, "--live" in a)
    else: raise SystemExit(__doc__)
