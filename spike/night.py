"""Night helper for Pixel Depth (Studio open on the place). Run from anywhere.
    python night.py push            push every src file whose Studio Source differs (creates missing ModuleScripts), prints sizes
    python night.py play | stop     start / stop Play (play waits until the character exists)
    python night.py lua <Server|Client|Edit> "<code>"      or  lua <where> @file.luau
    python night.py shot <name>     capture to captures/night/<name>.png
    python night.py key <K> [K...]  key presses on the Client
    python night.py sizes           character counts of every src file (limit 200,000)"""
import ctypes, json, os, pathlib, subprocess, sys, tempfile, time
game = pathlib.Path(__file__).resolve().parent.parent
root = game.parent.parent  # the Roblox workspace (tools/)
out = game / "captures" / "night"; out.mkdir(parents=True, exist_ok=True)
SSS = {"Shop", "Analytics", "Boss", "HubBuilder", "CaveBuilder", "ZFix", "Gloom", "Glossify", "CaveEvents", "ClayCaves", "SoulTree", "BoonShrine", "PingRelay", "Travel", "Retention", "CaveProps", "CaveV2", "GroundSnap", "CharRigLoader", "CaveKit", "WorldTidy", "Braziers", "VignetteKit"}
SKIP = {"install_pickaxes"}


def path_of(f):
    n = f.name.split(".")[0]
    if n == "PixelServer": return "ServerScriptService.PixelServer", "Script"
    if n == "PixelClient": return "StarterPlayer.StarterPlayerScripts.PixelClient", "LocalScript"
    if n == "Splash": return "ReplicatedFirst.Splash", "LocalScript"  # directive v14: the first-frame cover
    if n in SSS: return "ServerScriptService." + n, "ModuleScript"
    return "ReplicatedStorage.Shared." + n, "ModuleScript"


import contextlib, msvcrt, threading
# NIGHT_SERIAL=1: one Studio call at a time across every process (the tour runs mg_night.py as a child). 2026-11-19: a capture
# overlapping a Lua call hung Studio's MCP for about 5 minutes, five times in one tour.
_TLOCK = threading.Lock()
_LOCKFILE = pathlib.Path(__file__).resolve().parent / ".night.lock"


@contextlib.contextmanager
def _serial():
    with _TLOCK:
        with open(_LOCKFILE, "a+b") as f:
            while True:
                try:
                    f.seek(0); msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1); break
                except OSError:
                    time.sleep(0.05)
            try:
                yield
            finally:
                f.seek(0); msvcrt.locking(f.fileno(), msvcrt.LK_UNLCK, 1)


TITLE = "workspace:SetAttribute('DevSkipTitleMenu', %s) return 1"


def run(tool, args=None, shot=None, file=None, timeout=None):
    """2026-11-28: Play started through here skips the title menu (Shared.TitleMenu reads workspace.DevSkipTitleMenu, in Studio only)
    unless NIGHT_TITLE=1 (loop_rec5.py, title_menu_test.py); stopping clears the flag again so a saved place never carries it."""
    start = tool == "start_stop_play" and isinstance(args, dict) and args.get("is_start")
    if start and not os.environ.get("NIGHT_TITLE"): lua(TITLE % "true", "Edit")
    r = _run_locked(tool, args, shot, file, timeout)
    if tool == "start_stop_play" and isinstance(args, dict) and args.get("is_start") is False: lua(TITLE % "nil", "Edit")
    return r


def _run_locked(tool, args=None, shot=None, file=None, timeout=None):
    if os.environ.get("NIGHT_SERIAL"):
        with _serial():
            return _run(tool, args, shot, file, timeout)
    return _run(tool, args, shot, file, timeout)


_SESS = {}


def _persist(tool, args, shot, file):
    """NIGHT_PERSIST=1 (2026-11-26): one StudioMCP link per process. A fresh link waits about 3 s for the Studio plugin to attach,
    and a tour makes about 150 calls, so the tour ran 75% long and overran its recording; on a kept link a call takes 0.08 s.
    The link is rebuilt once if it dies or loses Studio."""
    import base64
    args = dict(args or {})
    if file: args["code"] = open(file, encoding="utf8").read()
    for _ in range(2):
        if "s" not in _SESS:
            sys.path.insert(0, str(root / "tools")); import studio_live as SL
            sp, rpc = SL.session(); sid = None
            for _ in range(100):  # up to 20 s for the plugin to attach
                st = json.loads(rpc("tools/call", {"name": "list_roblox_studios", "arguments": {}})["result"]["content"][0]["text"]).get("studios", [])
                if st:
                    sid = ([x for x in st if x.get("name") == os.environ.get("STUDIO_PLACE", "Claude.rbxl")] or st)[0]["id"]; break
                time.sleep(0.2)
            _SESS["s"] = (sp, rpc, sid)
        sp, rpc, sid = _SESS["s"]
        a = dict(args)
        if sid and tool != "list_roblox_studios" and "studio_id" not in a: a["studio_id"] = sid
        try:
            r = rpc("tools/call", {"name": tool, "arguments": a})
        except Exception:
            _SESS.pop("s"); sp.kill(); continue
        if "error" in r: return "ERROR " + str(r["error"])
        out = []
        for c in r["result"].get("content", []):
            if c.get("type") == "image":
                o = str(shot or "studio_shot.png"); open(o, "wb").write(base64.b64decode(c["data"])); out.append("saved image " + o)
            else: out.append(c.get("text", str(c)))
        txt = "\n".join(out).strip()
        if "No Roblox Studio" in txt: _SESS.pop("s"); sp.kill(); continue
        return txt
    return "ERROR Studio not reachable"


def _run(tool, args=None, shot=None, file=None, timeout=None):
    if os.environ.get("NIGHT_PERSIST") and not timeout: return _persist(tool, args, shot, file)  # captures keep their timeout path
    env = dict(os.environ)
    if shot: env["STUDIO_SHOT"] = str(shot)
    cmd = [sys.executable, str(root / "tools" / "studio_live.py"), tool]
    cmd += ["--file", file, "code", json.dumps(args or {})] if file else [json.dumps(args or {})]
    r = subprocess.run(cmd, capture_output=True, text=True, cwd=root, env=env, encoding="utf-8", errors="replace", timeout=timeout)
    return ((r.stdout or "") + (r.stderr or "")).strip()


def lua(code, where="Server"):
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as t: t.write(code)
    try: return run("execute_luau", {"datamodel_type": where}, file=t.name)
    finally: os.unlink(t.name)


def restore():  # a minimised Studio captures grey: restore it
    u = ctypes.windll.user32
    def cb(h, _):
        n = u.GetWindowTextLengthW(h); b = ctypes.create_unicode_buffer(n + 1); u.GetWindowTextW(h, b, n + 1)
        if b.value.endswith("Roblox Studio") and u.IsIconic(h): u.ShowWindow(h, 9)
        return True
    u.EnumWindows(ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)(cb), 0)


def shot(name):
    restore(); time.sleep(0.25)
    p = out / f"{name}.png"
    run("screen_capture", {"capture_id": name}, shot=p, timeout=20)  # a hung capture stopped the stills thread for good (2026-11-19)
    return p


def key(*ks):
    for k in ks: run("user_keyboard_input", {"actions": [{"action": "keyPress", "key_code": k}], "datamodel_type": "Client"})


def push():
    if "Edit" not in run("get_studio_state").split("Available")[0]: play(False); time.sleep(1.5)  # scripts are pushed in Edit: a push during Play did nothing
    pushed = 0
    # only files that changed since the last push are sent (one Studio call each; a slow Studio needs 5 s a call and there are
    # 80 files). The record is spike/.push_cache.json; "push all" sends and compares every file (use it after a Studio restart).
    import hashlib
    cache_f = game / "spike" / ".push_cache.json"
    cache = {} if "all" in sys.argv else (json.loads(cache_f.read_text()) if cache_f.exists() else {})
    for f in sorted((game / "src").glob("*.luau")):
        if f.name.split(".")[0] in SKIP: continue
        digest = hashlib.sha1(f.read_bytes()).hexdigest()
        if cache.get(f.name) == digest: continue
        path, cls = path_of(f)
        src = f.read_text(encoding="utf-8").replace("\r\n", "\n")
        assert len(src) < 199000, f"{f.name} is {len(src)} characters: over the Roblox limit"
        eq = "=" * next(n for n in range(1, 20) if f"]{'=' * n}]" not in src)
        parent, name = path.rsplit(".", 1)
        code = (f'local par = game\nfor s in string.gmatch("{parent}", "[^.]+") do par = par:FindFirstChild(s) end\n'
                f'local o = par:FindFirstChild("{name}")\nlocal new = [{eq}[\n{src}]{eq}]\n'
                f'if o and o.Source == new then return "same" end\n'
                f'if not o then o = Instance.new("{cls}") o.Name = "{name}" o.Parent = par end\n'
                f'o.Source = new\nreturn "PUSHED {path} " .. #o.Source')
        for _ in range(4):  # a slow Studio sometimes drops a request (empty answer or "Request timeout"): ask again
            r = lua(code, "Edit").splitlines()[-1:]
            if r and ("same" in r[0] or "PUSHED" in r[0]): break
            time.sleep(3)
        assert r and ("same" in r[0] or "PUSHED" in r[0]), f"push failed for {f.name}: {r}"
        if "same" not in r[0]: print(r[0]); pushed += 1
        cache[f.name] = digest
        cache_f.write_text(json.dumps(cache))
    print("push done,", pushed, "changed")


def play(on=True):
    print(run("start_stop_play", {"is_start": on})[-80:])
    if on:
        for _ in range(40):
            time.sleep(1.5)
            if "ready" in lua('local p=game.Players:GetPlayers()[1] return (p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") and workspace:FindFirstChild("Hub")) and "ready" or "wait"'): break
        restore(); time.sleep(2)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[0] == "push": push()
    elif a[0] == "play": play(True)
    elif a[0] == "stop": play(False)
    elif a[0] == "lua": print(lua(open(a[2][1:], encoding="utf-8").read() if a[2].startswith("@") else a[2], a[1]))
    elif a[0] == "shot": print(shot(a[1]))
    elif a[0] == "key": key(*a[1:])
    elif a[0] == "sizes":
        for f in sorted((game / "src").glob("*.luau")): print(f"{len(f.read_text(encoding='utf-8').replace(chr(13), '')):7d} {f.name}")
