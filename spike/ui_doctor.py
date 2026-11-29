"""UI doctor (2026-11-28, the user: "do the exact same [as the terrain doctor] for UI / HUD"): measures every visible widget of
the player's guis against fixed rules and says WHICH widget breaks one and WHICH source line names it. Studio Play running;
NIGHT_SERIAL=1. Commands:
    python spike/ui_doctor.py selftest [-v]
        builds a fixture screen (spike/ui_doctor_fixtures.luau: rooms of labelled bugs, each beside a near-miss just under the
        rule's threshold, plus correct designs that look like bugs), scans it alone and scores every finding against the labels.
        Exit 0 only at 100% precision and recall on every rule. Run it after any change to the rules.
    python spike/ui_doctor.py scan <tag> [--vs <old>] [--force]
        the live screen (whatever is open now) against the rules (spike/ui_doctor.luau has the list and thresholds); --force also
        opens each hidden top-level panel in turn. Writes captures/doctor/<tag>_scan.md (counts, health, "What to modify first":
        the source line that names each widget and the knob behind the rule) and <tag>_findings.json; --vs prints the change.
    python spike/ui_doctor.py gate <tag> --vs <old> [--force]
        scan, then exit 1 if an H (broken) rule has a finding or any rule grew against the old scan.
    python spike/ui_doctor.py inspect <tag> <rule> [first] [count]
        a screenshot with findings first .. first+count-1 of a rule outlined (yellow box, its number) and a 3x zoom of each:
        captures/doctor/<tag>_<rule>_<k>.png. This is how a rule's findings are checked by eye.
    python spike/ui_doctor.py tour <tag> [screen ...]
        the HUD, then each menu opened the way a player opens it (bag B, quests J, settings N, wheel Tab, forge and hatchery by
        their Fx event), each scanned and closed again: <tag>_<screen>_scan.md."""
import json, subprocess, sys, time
import doctor_common as C
from doctor_common import N, OUT, here
SEV = {"offscreen": "H", "textclip": "H", "textoverlap": "H", "covered": "H", "dup": "M", "contrast": "M", "smalltext": "M", "tap": "M",
       "overflow": "L", "zfight": "L", "edge": "L", "misalign": "L", "textsize": "L"}
KNOB = {
    "textclip": [("GumText", r"^function M\.", "Gumdrop's text layout (sizes, wrap)"), ("PixelClient.client", r"local function S\(", "board pixels to scale: the label boxes")],
    "smalltext": [("GumText", r"^function M\.", "Gumdrop's text sizes")],
    "textsize": [("GumText", r"^function M\.", "Gumdrop's text sizes: one size per row")],
    "textoverlap": [("PixelClient.client", r"local function S\(", "board pixels to scale: where each label sits")],
    "offscreen": [("PixelClient.client", r"local function S\(", "board pixels to scale (1280 x 592 board)")],
    "edge": [("PixelClient.client", r"local function S\(", "board pixels to scale: keep 6 px from the edge")],
    "misalign": [("PixelClient.client", r"local function S\(", "board pixels to scale: one top per row")],
    "overflow": [("PixelClient.client", r"local function S\(", "board pixels to scale")],
    "tap": [("PixelClient.client", r"local function S\(", "board pixels to scale: buttons 28 px or more")],
    "contrast": [("JellySkin", r"^local", "the skins' colours")],
    "covered": [("ToastManager", r"^function M\.claim", "one banner at a time"), ("PixelClient.client", r"DisplayOrder", "which gui draws on top")],
    "zfight": [("PixelClient.client", r"ZIndex", "ZIndex of the overlapping siblings")],
    "dup": [("PixelClient.client", r"Instance\.new\(\"ScreenGui\"\)", "a gui built twice (respawn, a second require)")],
}
here_scan = (here / "ui_doctor.luau").read_text(encoding="utf-8")


GENERIC = {"TextLabel", "TextButton", "TextBox", "Frame", "ImageLabel", "ImageButton", "ScrollingFrame", "CanvasGroup", "ViewportFrame", "Face", "Skin",
           "Gloss", "Glow", "Edge", "Icon", "Label", "Title", "Body", "Inner", "Holder", "Content", "Row", "Grid", "Text", "Word",
           "SpatialPanels"}  # the 3D panels' holder: its menus are built by their own modules (it mapped the forge to ArrivalBanner)


def src_of(f):
    """The source line that names the widget: its own name when specific, else the nearest specific ancestor ('Kobold-Copper' in
    Forge.Grid.Card4.Face.TextLabel is built by the line naming 'Card' or 'Grid' near 'Forge')."""
    segs = [s for s in f["path"].split("@")[0].split(".") if s]
    names = [s for s in reversed(segs) if s not in GENERIC and not s.rstrip("0123456789") in GENERIC]
    names = [n.rstrip("0123456789") or n for n in names] or [f["name"]]
    for i in range(len(names)):
        hit = C.lines_for(tuple(names[i:]), 1)
        if hit: return hit[0] + ("" if i == 0 and names[0] == f["name"] else f" (builds {names[i]}, holding {f['name']})")
    return f"no literal for {'.'.join(segs[-3:])} in src (a helper builds it)"


def setg(**kv):
    N.lua(" ".join(f"_G.{k} = {v}" for k, v in kv.items()) + " return 1", "Client")


def run(roots="nil", force=False):
    setg(UID_ROOTS=roots, UID_FORCE="true" if force else "nil")
    return C.run_scan(here_scan, "Client", "UIDResult")


def scan(tag, vs=None, force=False):
    d = run(force=force)
    new = C.report("UI doctor", tag, d, SEV, KNOB, src_of, "widgets", vs)
    return d, new


def selftest():
    fx = (here / "ui_doctor_fixtures.luau").read_text(encoding="utf-8")
    print("building fixtures:", (N.lua("_G.UID_FIX_CLEAN = nil " + fx, "Client").splitlines() or ["?"])[-1])
    time.sleep(0.8)
    try:
        d = run('{ "DocUIFixture" }')
    finally:
        N.lua("_G.UID_FIX_CLEAN = true " + fx + " ", "Client")
        setg(UID_FIX_CLEAN="nil", UID_ROOTS="nil")
    ok = C.score(d, SEV)
    (OUT / "ui_selftest.json").write_text(json.dumps(d["findings"]), encoding="utf-8")
    sys.exit(0 if ok else 1)


def inspect(tag, rule, first=1, count=3):
    fs = [f for f in json.loads((OUT / f"{tag}_findings.json").read_text(encoding="utf-8"))["findings"] if f["rule"] == rule]
    pick = fs[first - 1:first - 1 + count]
    if not pick: raise SystemExit(f"no {rule} findings in {tag}")
    vp = C.run_json("local v=workspace.CurrentCamera.ViewportSize return game:GetService('HttpService'):JSONEncode({v.X,v.Y})", "Client")
    still = N.shot(f"uidoc_{tag}_{rule}")
    for k, f in enumerate(pick, first): print(f"#{k} {f['path']}: {f['why']}  | {src_of(f)}")
    spec = json.dumps({"still": str(still), "vp": vp, "boxes": [f["rect"] for f in pick], "first": first, "out": str(OUT / f"{tag}_{rule}"), "why": [f["why"][:70] for f in pick]})
    code = ("import json,sys\nfrom PIL import Image, ImageDraw\ns=json.loads(sys.argv[1])\nim=Image.open(s['still']).convert('RGB')\nW,H=im.size\nk=W/s['vp'][0]\n"
            "d=ImageDraw.Draw(im)\nfor i,(x,y,w,h) in enumerate(s['boxes']):\n  x0,y0,x1,y1=x*k,y*k,(x+w)*k,(y+h)*k\n  d.rectangle([x0-2,y0-2,x1+2,y1+2],outline=(255,255,0),width=3)\n"
            "  d.rectangle([x0-2,y0-18,x0+22,y0-2],fill=(0,0,0))\n  d.text((x0+3,y0-16),str(s['first']+i),fill=(255,255,0))\n"
            "im.save(s['out']+'_all.png')\n"
            "for i,(x,y,w,h) in enumerate(s['boxes']):\n  m=40\n  c=im.crop((max(0,int(x*k-m)),max(0,int(y*k-m)),min(W,int((x+w)*k+m)),min(H,int((y+h)*k+m))))\n"
            "  c=c.resize((c.width*3,c.height*3),Image.NEAREST)\n  ImageDraw.Draw(c).text((6,6),s['why'][i],fill=(255,255,0))\n  c.save(s['out']+'_'+str(s['first']+i)+'.png')\n")
    subprocess.run([C.VENV, "-I", "-c", code, spec], check=True)
    print("stills:", OUT / f"{tag}_{rule}_all.png", "and", OUT / f"{tag}_{rule}_<k>.png")


SCREENS = [("hud", None, None), ("bag", ("key", "B"), ("key", "B")), ("quests", ("key", "J"), ("key", "J")), ("settings", ("key", "N"), ("key", "N")),
           ("wheel", ("key", "Tab"), ("key", "Tab")), ("forge", ("fx", "openForge"), ("hide", "Forge")), ("hatchery", ("fx", "openHatchery"), ("hide", "HatcheryUI"))]
HIDE = ("local n='%s' for _,g in game.Players.LocalPlayer.PlayerGui:GetChildren() do for _,o in g:GetDescendants() do "
        "if o.Name==n and o:IsA('GuiObject') and o.Visible then o.Visible=false end end end return 'ok'")
FX = "game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], '%s') return 'ok'"


def tour(tag, only=None):
    """Each screen opened the way a player opens it (spike/ui_audit_run.py's list), scanned, then closed: <tag>_<screen>_scan.md,
    and one summary line per screen."""
    for _ in range(30):  # the loading screen first (a tour started just after Play scanned its wobbling slime as 116 misaligned strips)
        if "up" not in N.lua('local g = game.Players.LocalPlayer.PlayerGui:FindFirstChild("PixelLoading") return (g and g.Enabled) and "up" or "gone"', "Client"): break
        time.sleep(1)
    for name, op, close in SCREENS:
        if only and name not in only: continue
        if op and op[0] == "key": N.key(op[1])
        elif op: N.lua(FX % op[1], "Server")
        time.sleep(1.6)
        print(f"== {name}")
        scan(f"{tag}_{name}")
        if close and close[0] == "key": N.key(close[1])
        elif close: N.lua(HIDE % close[1], "Client")  # a panel with no close key (Escape does not close the forge)
        time.sleep(0.8)


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a: raise SystemExit(__doc__)
    opt = lambda k: a[a.index(k) + 1] if k in a else None
    if a[0] == "selftest": selftest()
    elif a[0] == "scan": scan(a[1], opt("--vs"), "--force" in a)
    elif a[0] == "gate":
        d, _ = scan(a[1], opt("--vs"), "--force" in a)
        sys.exit(0 if C.gate(d, SEV, a[1], opt("--vs")) else 1)
    elif a[0] == "inspect": inspect(a[1], a[2], int(a[3]) if len(a) > 3 else 1, int(a[4]) if len(a) > 4 else 3)
    elif a[0] == "tour": tour(a[1], a[2:] or None)
    else: raise SystemExit(__doc__)
