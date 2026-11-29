"""Animation doctor (2026-11-28, the user: "do the exact same [as the terrain doctor] for ... animations"): watches everything
that moves for a few seconds, frame by frame, and says WHICH part, rig or widget moves wrong, HOW (the rule and the moment) and
WHICH source line names it. Studio Play running; NIGHT_SERIAL=1. Commands:
    python spike/anim_doctor.py selftest [-v]
        starts the fixture motions (spike/anim_doctor_fixtures.luau: each fault beside correct motion that looks like it), watches
        only them and scores every finding against the labels. Exit 0 only at 100% precision and recall on every rule.
    python spike/anim_doctor.py scan <tag> [--window s] [--vs <old>] [--fx <event>]
        watches the live game (default 3 s): every part that moves, every widget on the screen guis, every rig. Writes
        captures/doctor/<tag>_scan.md (counts, health, "What to modify first") and <tag>_findings.json (each with its speed curve).
        Run it while the thing to judge is happening (a pet following, a ride); --fx openForge has the server fire that client
        Fx event 1.2 s into the window, so a menu's real opening is judged (hidden top-level panels are watched too).
    python spike/anim_doctor.py gate <tag> --vs <old>
        scan, then exit 1 if an H rule has a finding or any rule grew.
    python spike/anim_doctor.py inspect <tag> <rule> [first] [count]
        draws each finding's speed curve (speed per frame over the window, the moment marked): captures/doctor/<tag>_<rule>_<k>.png.
        A pop is a lone spike, jitter a comb, a stutter gaps to zero, linear a flat-topped box, an In easing a ramp up to a wall."""
import json, subprocess, sys, time
import doctor_common as C
from doctor_common import N, OUT, here
SEV = {"pop": "H", "jitter": "H", "stutter": "M", "slide": "M", "linear": "M", "slow": "M", "hardstop": "L"}
KNOB = {
    "linear": [("PixelClient.client", r"^local function tween\(", "the client's tween helper: pass an Out or InOut easing")],
    "hardstop": [("PixelClient.client", r"^local function tween\(", "the client's tween helper: an entrance eases Out, not In")],
    "slow": [("PixelClient.client", r"^local function tween\(", "the client's tween helper: UI moves 0.15 to 0.4 s")],
    "pop": [("Juice", r"^local", "the juice helpers (a snap between two tweens, a reset mid-move)")],
    "stutter": [("Juice", r"^local", "a motion that waits on a yield each step (task.wait in a loop) instead of a frame event")],
    "jitter": [("Juice", r"^local", "two motions fighting over one property (a tween and a per-frame set)")],
    "slide": [("CharRigs", r"^function M\.", "the rig's walk cycle (play a walk track while it travels)")],
}
SCAN = (here / "anim_doctor.luau").read_text(encoding="utf-8")


def src_of(f):
    if f.get("kind") == "ui":
        import ui_doctor
        return ui_doctor.src_of(f)
    return (C.lines_for((f["name"], f.get("parent")), 1) or [f"no \"{f['name']}\" literal in src (a helper builds it)"])[0]


def run(window=3, roots="nil", fx=None):
    N.lua(f"_G.ANIM_ROOTS = {roots} _G.ANIM_WINDOW = {window} return 1", "Client")
    if fx:  # the server fires the client's own Fx event 1.2 s in: the real opening, judged while it plays
        N.lua(f"task.delay(1.2, function() game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], '{fx}') end) return 1", "Server")
    return C.run_scan(SCAN, "Client", "ANDResult", 40)  # each finding carries its curve


def scan(tag, vs=None, window=3, fx=None):
    d = run(window, fx=fx)
    C.report("Animation doctor", tag, d, SEV, KNOB, src_of, "moving things", vs)
    return d


def selftest():
    fx = (here / "anim_doctor_fixtures.luau").read_text(encoding="utf-8")
    print("starting fixtures:", (N.lua("_G.DOC_ANIM_CLEAN = nil " + fx, "Client").splitlines() or ["?"])[-1])
    time.sleep(1.0)
    try:
        d = run(3, '{ "DocAnimFixture", "DocAnimUI" }')
    finally:
        N.lua("_G.DOC_ANIM_CLEAN = true " + fx, "Client")
        N.lua("_G.DOC_ANIM_CLEAN = nil _G.ANIM_ROOTS = nil return 1", "Client")
    print(f"watched {d.get('parts')} parts, {d.get('widgets')} widgets, {d.get('rigs')} rigs over {d.get('frames')} logic frames and {d.get('drawn')} drawn frames")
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


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a: raise SystemExit(__doc__)
    opt = lambda k: a[a.index(k) + 1] if k in a else None
    if a[0] == "selftest": selftest()
    elif a[0] == "scan": scan(a[1], opt("--vs"), float(opt("--window") or 3), opt("--fx"))
    elif a[0] == "gate":
        d = scan(a[1], opt("--vs"), float(opt("--window") or 3))
        sys.exit(0 if C.gate(d, SEV, a[1], opt("--vs")) else 1)
    elif a[0] == "inspect": inspect(a[1], a[2], int(a[3]) if len(a) > 3 else 1, int(a[4]) if len(a) > 4 else 3)
    else: raise SystemExit(__doc__)
