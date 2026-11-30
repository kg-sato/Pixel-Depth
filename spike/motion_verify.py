"""Multi-frame motion verification (2026-11-29; CLAUDE.md "Creative craft bar", gate 5; vault Briefs/High-Craft Animations).
   NIGHT_SERIAL=1 python spike/motion_verify.py <scene> [tag]      scenes: npc, title, ouro, ninering, rare, boss, modal
Every cinematic beat sets the player attribute CineMark as it starts (Shared.Cine.mark). This script captures Studio's window
continuously on a thread (PrintWindow, about 20 fps; Studio is brought to the front, its viewport only redraws while active),
shows each mark as a coloured square in the viewport's bottom-left corner (colours cycle per mark), finds the first frame of
each square, and writes captures/motion/<tag>_<scene>.jpg: one row per beat, five frames at +0.0, 0.2, 0.4, 0.8 and 1.4 s.
Read the sheet: the motion has to be visible between the columns (a pose, a camera move, an effect), not just a state flag.
Studio Play must be running (title restarts it with NIGHT_TITLE=1)."""
import ctypes, io, os, pathlib, sys, threading, time
from ctypes import wintypes
here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here))
import night as N
import numpy as np
from PIL import Image, ImageDraw

scene = sys.argv[1] if len(sys.argv) > 1 else "npc"
tag = sys.argv[2] if len(sys.argv) > 2 else time.strftime("mv%m%d")
OUT = here.parent / "captures" / "motion"
OUT.mkdir(parents=True, exist_ok=True)
TIMES = [0.0, 0.2, 0.4, 0.8, 1.4]
PALETTE = [(255, 0, 255), (0, 255, 255), (255, 255, 0), (0, 255, 0), (255, 128, 0), (0, 96, 255)]
VP = (0.0055, 0.2184, 0.9945, 0.924)  # Studio's viewport inside its maximised window (left, top, right, bottom fractions)


def C(code): return (N.lua(code, "Client").splitlines() or ["?"])[-1]
def S(code): return (N.lua(code, "Server").splitlines() or ["?"])[-1]


MARKER = """
local plr=game.Players.LocalPlayer local pg=plr.PlayerGui
local old=pg:FindFirstChild('MotionMark') if old then old:Destroy() end
local g=Instance.new('ScreenGui') g.Name='MotionMark' g.IgnoreGuiInset=true g.DisplayOrder=10000 g.ResetOnSpawn=false g.Parent=pg
game:GetService('RunService').Heartbeat:Connect(function() if g.Parent and not g.Enabled then g.Enabled=true end end) -- the title menu switches off every new gui while it shows
local f=Instance.new('Frame') f.Name='Sq' f.BorderSizePixel=0 f.Size=UDim2.fromOffset(18,18) f.Position=UDim2.new(0,4,1,-22) f.Visible=false f.Parent=g
local PAL={%s}
_G.MotionMarks={} local n=0
if _G.MotionMarkConn then _G.MotionMarkConn:Disconnect() end
_G.MotionMarkConn=plr:GetAttributeChangedSignal('CineMark'):Connect(function()
  local v=plr:GetAttribute('CineMark') if not v then return end
  n+=1 local c=PAL[(n-1)%%#PAL+1] f.BackgroundColor3=c f.Visible=true
  table.insert(_G.MotionMarks, (string.gsub(v,'^%%d+:','')))
end)
return 'marker ready'""" % ",".join(f"Color3.fromRGB({r},{g},{b})" for r, g, b in PALETTE)

user32, gdi32 = ctypes.windll.user32, ctypes.windll.gdi32
try: ctypes.windll.shcore.SetProcessDpiAwareness(2)
except Exception: pass


def studio():
    found = []
    @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    def enum(hwnd, _):
        if user32.IsWindowVisible(hwnd):
            n = user32.GetWindowTextLengthW(hwnd)
            if n:
                b = ctypes.create_unicode_buffer(n + 1)
                user32.GetWindowTextW(hwnd, b, n + 1)
                if "roblox studio" in b.value.lower(): found.append(hwnd)
        return True
    user32.EnumWindows(enum, 0)
    return found[0]


class BMI(ctypes.Structure):
    _fields_ = [("biSize", wintypes.DWORD), ("biWidth", wintypes.LONG), ("biHeight", wintypes.LONG), ("biPlanes", wintypes.WORD),
                ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD), ("biSizeImage", wintypes.DWORD),
                ("biXPelsPerMeter", wintypes.LONG), ("biYPelsPerMeter", wintypes.LONG), ("biClrUsed", wintypes.DWORD), ("biClrImportant", wintypes.DWORD)]


class Recorder(threading.Thread):
    def __init__(self, fps=20):
        super().__init__(daemon=True)
        self.fps, self.frames, self.on = fps, [], True
        self.hwnd = studio()

    def run(self):
        hwnd = self.hwnd
        r = wintypes.RECT(); user32.GetWindowRect(hwnd, ctypes.byref(r))
        w, h = (r.right - r.left) // 2 * 2, (r.bottom - r.top) // 2 * 2
        hdc = user32.GetWindowDC(hwnd); mem = gdi32.CreateCompatibleDC(hdc); bmp = gdi32.CreateCompatibleBitmap(hdc, w, h)
        gdi32.SelectObject(mem, bmp)
        bmi = BMI(); bmi.biSize = ctypes.sizeof(BMI); bmi.biWidth = w; bmi.biHeight = -h; bmi.biPlanes = 1; bmi.biBitCount = 32
        buf = (ctypes.c_ubyte * (w * h * 4))()
        box = (int(VP[0] * w), int(VP[1] * h), int(VP[2] * w), int(VP[3] * h))
        nxt = time.perf_counter()
        k = 0
        while self.on:
            if k % 40 == 0 and user32.GetForegroundWindow() != hwnd:  # Studio only redraws its viewport while it is the active window
                user32.keybd_event(0x12, 0, 0, 0); user32.keybd_event(0x12, 0, 2, 0); user32.SetForegroundWindow(hwnd)
            k += 1
            if user32.PrintWindow(hwnd, mem, 2):
                gdi32.GetDIBits(mem, bmp, 0, h, buf, ctypes.byref(bmi), 0)
                a = np.frombuffer(buf, np.uint8).reshape(h, w, 4)[box[1]:box[3], box[0]:box[2], 2::-1].copy()
                self.frames.append((time.perf_counter(), a))
                if len(self.frames) > 900: self.frames = self.frames[-900:]  # about 45 s at 20 fps
            nxt += 1.0 / self.fps
            d = nxt - time.perf_counter()
            if d > 0: time.sleep(d)
        gdi32.DeleteObject(bmp); gdi32.DeleteDC(mem); user32.ReleaseDC(hwnd, hdc)


class McpRecorder(threading.Thread):
    """The fallback when PrintWindow gives a blank or stale picture (the display is asleep or off: Studio's window then paints
    white, vault Tool Connections 2026-11-12/11-29): MCP screen_capture on its own kept link, about 2.5 fps. Each frame is stamped
    at the middle of its call. Columns in the sheet are then the nearest frame, so read the (real) offset under each one."""
    def __init__(self, fps=None):
        super().__init__(daemon=True)
        self.frames, self.on = [], True
        os.environ.setdefault("STUDIO_PLACE", "Pixel Depth.rbxl")

    def run(self):
        tmp = OUT / "_mcp_frame.png"
        while self.on:
            t = time.perf_counter()
            r = N._persist("screen_capture", {"capture_id": "mv"}, str(tmp), None)
            if r.startswith("saved image"):
                self.frames.append(((t + time.perf_counter()) / 2, np.asarray(Image.open(tmp).convert("RGB")).copy()))
                if len(self.frames) > 400: self.frames = self.frames[-400:]


def make_recorder():  # PrintWindow at 20 fps when it sees a real picture, else the MCP fallback (MV_MCP=1 forces MCP)
    if os.environ.get("MV_MCP"):
        print("MV_MCP=1: MCP capture, about 2.5 fps")
        return McpRecorder()
    r = Recorder(); r.start(); time.sleep(0.6); r.on = False; r.join()
    if r.frames:
        a = r.frames[-1][1]
        h, w = a.shape[:2]
        mid = a[h // 4: h * 3 // 4, w // 4: w * 3 // 4]  # the middle of the 3D view: flat white (display asleep) or flat dark (Studio repainted nothing)
        if mid.std() > 6: return Recorder()
    print("PrintWindow picture is blank (display asleep?): MCP capture fallback, about 2.5 fps")
    return McpRecorder()


def square(a):  # the marker colour in the frame's bottom-left corner, or None
    h = a.shape[0]
    c = a[h - 40:h - 4, 2:38].reshape(-1, 3).astype(int)
    for i, (r, g, b) in enumerate(PALETTE):
        if (np.abs(c - (r, g, b)).sum(1) < 90).sum() > 60: return i
    return None


def sheet(frames, names, path):
    marks, last = [], None  # (frame index where each new colour first shows, its palette index)
    for i, (t, a) in enumerate(frames):
        s = square(a)
        if s is not None and s != last:
            marks.append((i, s)); last = s
    rows = []
    for k, (i0, s) in enumerate(marks):
        k = s if len(names) <= len(PALETTE) else k  # the colour says which mark it is (a mark drawn under a gui that was off is skipped, not shifted)
        t0 = frames[i0][0]
        row = []
        for dt in TIMES:
            j = min(range(len(frames)), key=lambda j: abs(frames[j][0] - (t0 + dt)))
            row.append((dt, frames[j][0] - t0, frames[j][1]))
        rows.append((names[k] if k < len(names) else f"mark{k + 1}", row))
    if not rows:
        print("no marks seen"); return None
    W = 384
    hh = int(W * rows[0][1][0][2].shape[0] / rows[0][1][0][2].shape[1])
    img = Image.new("RGB", (W * 5 + 150, (hh + 4) * len(rows)), (16, 12, 24))
    d = ImageDraw.Draw(img)
    for r, (name, row) in enumerate(rows):
        d.text((6, r * (hh + 4) + hh // 2 - 6), name[:22], fill=(255, 230, 160))
        for c, (dt, real, a) in enumerate(row):
            img.paste(Image.fromarray(a).resize((W, hh)), (150 + c * W, r * (hh + 4)))
            d.text((150 + c * W + 6, r * (hh + 4) + 4), f"+{dt:.1f}s ({real:.2f})", fill=(255, 255, 255))
    img.save(path, quality=88)
    for r, (name, row) in enumerate(rows):  # one large strip per beat, to read the pose and the focus
        W2 = 640; h2 = int(W2 * row[0][2].shape[0] / row[0][2].shape[1])
        st = Image.new("RGB", (W2 * 5, h2), (16, 12, 24)); d2 = ImageDraw.Draw(st)
        for c, (dt, real, a) in enumerate(row):
            st.paste(Image.fromarray(a).resize((W2, h2)), (c * W2, 0)); d2.text((c * W2 + 8, 6), f"{name}  +{dt:.1f}s", fill=(255, 255, 255))
        st.save(str(path).replace(".jpg", f"_{r + 1}.jpg"), quality=88)
    print("sheet:", path, "rows:", [n for n, _ in rows])
    return path


def run(setup, triggers, secs):
    """setup(): before the clip; triggers: list of (delay before, callable); secs: how long to keep capturing after the last"""
    setup()
    print(C(MARKER))
    rec = make_recorder(); rec.start()
    time.sleep(0.8)
    for wait, fn in triggers:
        time.sleep(wait)
        fn()
    time.sleep(secs)
    rec.on = False; rec.join()
    names = C("return table.concat(_G.MotionMarks or {}, '|')").split("|")
    print("marks:", names, "frames:", len(rec.frames), "fps %.1f" % ((len(rec.frames) - 1) / max(rec.frames[-1][0] - rec.frames[0][0], 1e-3)))
    if "--grid" in sys.argv or scene == "escape":  # a scene that hides every other gui (the escape) hides the marker too: a timeline grid of 30 frames instead
        fr = rec.frames
        if fr:
            idx = [round(i * (len(fr) - 1) / 29) for i in range(30)] if len(fr) >= 30 else list(range(len(fr)))
            W = 320; hh = int(W * fr[0][1].shape[0] / fr[0][1].shape[1])
            g = Image.new("RGB", (W * 6, (hh + 2) * ((len(idx) + 5) // 6)), (16, 12, 24)); dg = ImageDraw.Draw(g)
            for n, i in enumerate(idx):
                g.paste(Image.fromarray(fr[i][1]).resize((W, hh)), ((n % 6) * W, (n // 6) * (hh + 2)))
                dg.text(((n % 6) * W + 6, (n // 6) * (hh + 2) + 4), f"{fr[i][0] - fr[0][0]:.1f}s", fill=(255, 255, 255))
            g.save(OUT / f"{tag}_{scene}_grid.jpg", quality=85); print("grid:", OUT / f"{tag}_{scene}_grid.jpg")
    return sheet(rec.frames, names, OUT / f"{tag}_{scene}.jpg")


def before(name, dist=6):
    return C("local p=game.Players.LocalPlayer local h=p.Character.HumanoidRootPart local v=workspace:FindFirstChild('CharRigsVis') local m=v and v:FindFirstChild('" + name + "') if not m then return 'no rig' end "
             f"local cf=m:GetPivot() local pos=cf.Position+cf.LookVector*{dist} h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.lookAt(pos+Vector3.new(0,3,0),Vector3.new(cf.X,pos.Y+3,cf.Z)) return 'ok'")


ERRS = "local t={} for _,m in game:GetService('LogService'):GetLogHistory() do if m.messageType==Enum.MessageType.MessageError then t[#t+1]=string.sub(m.message,1,160) end end return #t..' '..table.concat(t,' ## ')"

if scene == "npc":
    who = sys.argv[3] if len(sys.argv) > 3 else "Bolt"
    def setup():
        C("game.Players.LocalPlayer:SetAttribute('DevNpcStage','') return 1"); time.sleep(0.6)
        if who in ("Wick", "Moss", "KilnKeeper") and S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":  # a cave stage: ride down first (its key and rim spots need InCave)
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        print("before:", before(who)); time.sleep(1.5)
    trig = [(0.2, lambda: C(f"game.Players.LocalPlayer:SetAttribute('DevNpcStage','{who}') return 1"))]
    for e in ["proud", "excited", "surprised", "worried", "shy", "thinking"]:
        trig.append((2.2, (lambda e=e: C(f"game.Players.LocalPlayer:SetAttribute('DevNpcEmotion','{e}') return 1"))))
    run(setup, trig, 2.6)
    C("game.Players.LocalPlayer:SetAttribute('DevNpcStage','') return 1")
elif scene == "title":
    N.play(False)
    os.environ["NIGHT_TITLE"] = "1"
    def setup():
        N.play(True)
    def wait_open():
        for _ in range(60):
            if C("return tostring(game.Players.LocalPlayer:GetAttribute('TitleState'))") == "open": return
            time.sleep(0.5)
    run(setup, [(0, lambda: C("return 1")), (0, wait_open), (4.0, lambda: C("game.Players.LocalPlayer:SetAttribute('DevTitlePlay', true) return 1"))], 3.0)
    print("title:", C("local p=game.Players.LocalPlayer return tostring(p:GetAttribute('TitleState'))..' '..tostring(p:GetAttribute('TitleCheck'))"))
    N.play(False)
    os.environ.pop("NIGHT_TITLE", None)
    N.play(True)
elif scene in ("ouro", "ninering", "rare", "hatch"):  # hatch <Pet,Pet,...>: any pets' hatch cuts in a row
    pets = {"ouro": ["Ouro"], "ninering": ["Ninering"], "rare": ["Pixiu", "Selkie", "Zharbird"]}.get(scene) or sys.argv[3].split(",")
    def setup(): pass
    trig = []
    for i, pet in enumerate(pets):
        trig.append((0.2 if i == 0 else 16.0, (lambda pet=pet: S("game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], 'hatch', '" + pet + "') return 1"))))
    run(setup, trig, 26.0 if scene != "rare" else 14.0)
elif scene == "boss":
    # boss [1|2] [live]: live starts a real fight (DevBossFresh lets a Studio fight run again after a saved win, the save
    # untouched) so the wake cut plays the way a player meets it; without live, DevBossWake plays the cut alone
    which = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] in ("1", "2") else "1"
    live = "live" in sys.argv[3:]
    model = "Warden" if which == "1" else "KilnGolem"
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        print("setup", S('''local p=game.Players:GetPlayers()[1] p:SetAttribute("DevEquip", 6)
local w=workspace.Caves:FindFirstChild("''' + model + '''", true) if not w then return "no boss" end
local b=w.PrimaryPart local look=b.CFrame.LookVector*Vector3.new(1,0,1) if look.Magnitude<0.1 then look=Vector3.zAxis end
local at=b.Position+look.Unit*12 p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(Vector3.new(at.X,b.Position.Y,at.Z), Vector3.new(b.Position.X,b.Position.Y,b.Position.Z)) return "ok"'''))
        time.sleep(2.0)
    trig = (lambda: S(f'local p=game.Players:GetPlayers()[1] p:SetAttribute("DevBossFresh", true) p:SetAttribute("DevBoss", {which}) return 1')) if live else (lambda: C('game.Players.LocalPlayer:SetAttribute("DevBossWake", true) return 1'))
    run(setup, [(0.3, trig)], 3.0)
    if live: S('local p=game.Players:GetPlayers()[1] p:SetAttribute("DevBossFresh", nil) return 1')
    print("wake:", C("return tostring(game.Players.LocalPlayer:GetAttribute('BossWakeCut'))"))
elif scene == "hearth":  # pass 1: the camp recall ritual (DevHearth plays it alone, in the cave)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        time.sleep(1.0)
    run(setup, [(0.3, lambda: C("game.Players.LocalPlayer:SetAttribute('DevHearth', true) return 1"))], 4.2)
elif scene == "lift":  # pass 1: the glass lift's four beats (DevLift rides it alone from the cave)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        time.sleep(1.0)
    run(setup, [(0.3, lambda: C("game.Players.LocalPlayer:SetAttribute('DevLift', 6) return 1"))], 7.2)
elif scene == "tunnel":  # pass 1: the clay tunnel cart ride back up (DevClay = 2 rides the lift down first, DevClay = 1 comes back by cart)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        S('game.Players:GetPlayers()[1]:SetAttribute("DevClay", 2) return 1'); time.sleep(16)
    run(setup, [(0.3, lambda: S('game.Players:GetPlayers()[1]:SetAttribute("DevClay", 1) return 1'))], 4.0)
elif scene == "ore":  # pass 4: the rarest-ore reveal (DevOreReveal plays the Worldheart)
    def setup(): C("game.Players.LocalPlayer:SetAttribute('DevOreReveal', nil) return 1")
    run(setup, [(0.3, lambda: C("game.Players.LocalPlayer:SetAttribute('DevOreReveal', true) return 1"))], 3.0)
    C("game.Players.LocalPlayer:SetAttribute('DevOreReveal', nil) return 1")
elif scene == "bossfx":  # pass 2: bossfx <p2|p3|shatter|reveal> [1|2]: the fight's turning-point cuts (DevBossFx plays one alone)
    which = sys.argv[4] if len(sys.argv) > 4 and sys.argv[4] in ("1", "2") else "1"
    fx = sys.argv[3] if len(sys.argv) > 3 else "p2"
    model = "Warden" if which == "1" else "KilnGolem"
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        print("setup", S('''local p=game.Players:GetPlayers()[1]
local w=workspace.Caves:FindFirstChild("''' + model + '''", true) if not w then return "no boss" end
local b=w.PrimaryPart local look=b.CFrame.LookVector*Vector3.new(1,0,1) if look.Magnitude<0.1 then look=Vector3.zAxis end
local at=b.Position+look.Unit*12 p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(Vector3.new(at.X,b.Position.Y,at.Z), Vector3.new(b.Position.X,b.Position.Y,b.Position.Z)) return "ok"'''))
        time.sleep(1.5)
    run(setup, [(0.3, lambda: C(f"game.Players.LocalPlayer:SetAttribute('DevBossFx', '{fx}') return 1"))], 2.6)
elif scene == "death":  # pass 2: the death sequence (DevDeath plays it alone, in the cave)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        time.sleep(1.0)
    run(setup, [(0.3, lambda: C("game.Players.LocalPlayer:SetAttribute('DevDeath', true) return 1"))], 2.6)
elif scene == "forge":  # pass 3: the forging cutscene alone (Stone pickaxe theme), with the PERFECT FORGE blow (DevForgePerfect)
    def setup(): C("game.Players.LocalPlayer:SetAttribute('DevForgePerfect', true) return 1")
    run(setup, [(0.3, lambda: C("task.spawn(function() require(game.ReplicatedStorage.Shared.ForgeCutscene).play({ name = 'Stone Pickaxe', model = 'StonePickaxe', rarity = { 'Common', '', Color3.fromRGB(200, 200, 210) } }) end) return 1"))], 9.0)
    C("game.Players.LocalPlayer:SetAttribute('DevForgePerfect', nil) return 1")
elif scene == "roots":  # pass 4: Roots Stirring (an 8 s warning: tendrils and flicker), then the real sweep's surge and wipe
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        print("setup", S("""local p=game.Players:GetPlayers()[1] local h=p.Character.HumanoidRootPart local best,bd=nil,0
for _,d in workspace.Caves.Deposits:GetChildren() do local pp=d.PrimaryPart if pp then local m=(pp.Position-h.Position).Magnitude if m>60 and m<110 and (not best or m<bd) then best,bd=pp,m end end end
if not best then return 'no spot' end h.Anchored=true h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.new(best.Position+Vector3.new(3,3,3), best.Position) task.wait(0.5) h.Anchored=false return 'ok '..math.floor(bd)..' camp '..tostring(game.ReplicatedStorage.Shared.Config and require(game.ReplicatedStorage.Shared.Config).campAt(h.Position))"""))  # away from camp: the sweep skips players already there
        time.sleep(1.5)
    run(setup, [(0.3, lambda: S("workspace:SetAttribute('DevRoots', 8) return 1"))], 12.0)  # CaveEvents' own Studio hook: the warning, then the real sweep
elif scene == "chest":  # pass 4: the daily chest (display only: the Fx alone, nothing is granted)
    def setup(): pass
    run(setup, [(0.3, lambda: S("game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], 'dailyChest', 500, 3, 5) return 1"))], 4.0)
    C("game.Players.LocalPlayer:SetAttribute('DevChestClose', true) return 1")
elif scene == "sell":  # pass 4: the sell geyser (the Fx alone, nothing is paid); the player stands by the town's sell stall
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') == "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("up") return 1'); time.sleep(14)
        print("setup", S("""local p=game.Players:GetPlayers()[1] local st for _,d in workspace.Hub:GetDescendants() do if d:IsA('BasePart') and d:GetAttribute('Station')=='sell' then st=d break end end
if not st then return 'no stall' end local at=st.Position+Vector3.new(7,0,7) p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(Vector3.new(at.X,st.Position.Y+3,at.Z),Vector3.new(st.Position.X,st.Position.Y+3,st.Position.Z)) return 'ok'"""))
        time.sleep(1.5)
    run(setup, [(0.3, lambda: S("game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], 'sold', 1200, {}, {['1.1']=3}) return 1"))], 3.0)
elif scene == "trophy":  # pass 4: the trophy inspect cut (DevTrophyCut plays it for a case, earned or not)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') == "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("up") return 1'); time.sleep(14)
        print("setup", S("""local p=game.Players:GetPlayers()[1] local h=workspace.Hub:FindFirstChild('TrophyHouse') if not h then return 'no house' end
local c=h:GetPivot() local at=c.Position+c.LookVector*-30 p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(Vector3.new(at.X,c.Y+4,at.Z),Vector3.new(c.X,c.Y+4,c.Z)) return 'ok'"""))
        time.sleep(1.5)
    run(setup, [(0.3, lambda: C("game.Players.LocalPlayer:SetAttribute('DevTrophyCut', 'gate1') return 1"))], 3.4)
elif scene == "soul":  # pass 4: the soul tree's beam and ripple (the panel opened by DevOpen, then the Fx alone: nothing is bought)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        C("game.Players.LocalPlayer:SetAttribute('DevOpen', 'soul') return 1"); time.sleep(1.2)
    run(setup, [(0.3, lambda: S("game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], 'soulBought', 'flare') return 1"))], 2.0)
    C("game.Players.LocalPlayer:SetAttribute('DevOpen', nil) return 1")
elif scene == "escape":  # pass 1: the minecart escape's beats (the real ride up from Camp 1, about 50 s)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') != "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1'); time.sleep(16)
        time.sleep(1.0)
    run(setup, [(0.3, lambda: C('game.ReplicatedStorage.Remotes.Surface:FireServer("up") return 1'))], 62.0)
elif scene == "geode":  # pass 3: the geode cleave on the refinery bench (DevCleave alone: nothing is paid)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') == "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("up") return 1'); time.sleep(14)
        print("setup", S("""local p=game.Players:GetPlayers()[1] local an for _,d in workspace.Hub:GetDescendants() do if d:IsA('ProximityPrompt') and d:GetAttribute('GeodeCrack') then an=d.Parent break end end
if not an then return 'no bench' end local at=an.Position+Vector3.new(5,0,5) p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(Vector3.new(at.X,an.Position.Y+3,at.Z),an.Position) return 'ok'"""))
        time.sleep(1.5)
    run(setup, [(0.3, lambda: C("game.Players.LocalPlayer:SetAttribute('DevCleave', 'perfect') return 1"))], 2.5)
elif scene == "refine":  # pass 3: the refinery stir (the Fx alone: no job is touched)
    def setup():
        if S('return tostring(game.Players:GetPlayers()[1]:GetAttribute("InCave"))') == "true":
            C('game.ReplicatedStorage.Remotes.Surface:FireServer("up") return 1'); time.sleep(14)
        print("setup", S("""local p=game.Players:GetPlayers()[1] local m=workspace:FindFirstChild('CrucibleMelt', true) if not m then return 'no melt' end
local at=m.Position+Vector3.new(6,0,6) p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(Vector3.new(at.X,m.Position.Y+3,at.Z),m.Position) return 'ok'"""))
        time.sleep(1.5)
    run(setup, [(0.3, lambda: S("game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], 'refine', 'stir', 30) return 1"))], 2.0)
elif scene == "modal":
    def setup(): pass
    run(setup, [(0.2, lambda: C("game.Players.LocalPlayer:SetAttribute('DevJourney', true) return 1")),
                (2.0, lambda: C("game.Players.LocalPlayer:SetAttribute('DevJourney', nil) return 1")),
                (1.5, lambda: C("game.Players.LocalPlayer:SetAttribute('DevCodex', true) return 1"))], 2.2)
    C("local p=game.Players.LocalPlayer p:SetAttribute('DevCodex', nil) p:SetAttribute('DevJourney', nil) return 1")
print("client errors:", C(ERRS))
