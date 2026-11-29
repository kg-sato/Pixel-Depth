"""Verification showcase (2026-11-29 owner brief, step 2A): every item the full tour (loop_rec5.py) does not show, seen for real in one
window recording: the title menu and the PLAY sweep; six 3D dialogue stages with their emotions (Bolt into the Forge, Maribel into
the hatchery, Pip, Wick, Moss, the Kiln Keeper); the town from above, the Guide me picker and its gold trail, the Deep Chronicle,
the Forge on its 3D panel and flat, the Codex, the bag, the Journey, the look-around settings; an Epic hatch vignette and a Mythic
hatch with SKIP; Camp 1's hearth, an L1 timber corridor, the Root Cathedral and a World Root zipline ride; a swim in a banked
cave pool and its rimstone curb; an ore close-up and a vein too hard for the pick; a Gloomling in the dark; the Root Warden's
arena; the glass lift, the sealed Clay hall, the Jar Gallery and the Fossil Dig; a Clayling; the whole Kiln Golem fight.
Shortcuts (say so to a grader): server teleports, scripted cameras, Dev attributes (DevNpcStage/Emotion/Pick, DevGuide,
DevJourney, DevFlatUI, DevCodex, DevBanked, DevTorchAge, DevClay, DevHeroSlow), hatches fired through the Fx remote, the Golem
fight played by spike/boss3_play.py. Studio open in Edit mode and in front.
    NIGHT_SERIAL=1 python spike/show1129.py <name>     video: captures/loop/<name>.mp4, stills: captures/night/<name>_NN.png,
    contact sheets: captures/loop/<name>_sheet_*.jpg"""
import os, pathlib, subprocess, sys, time
os.environ["NIGHT_TITLE"] = "1"  # this clip records the title menu (night.py otherwise skips it for scripted Play)
here = pathlib.Path(__file__).resolve().parent
game, ws = here.parent, here.parent.parent.parent
sys.path.insert(0, str(here))
import night as N
from prompt_test import trigger
name = sys.argv[1] if len(sys.argv) > 1 else "show1129_verify"
VENV = r"C:\Users\kgsat\Documents\Roblox\Hunyuan3D\.venv\Scripts\python.exe"
video = game / "captures" / "loop" / f"{name}.mp4"; video.parent.mkdir(parents=True, exist_ok=True)
SECS, FPS = 1500, 12  # an upper bound: the clip ends through the recorder's stop file when the script is done
def S(code): return (N.lua(code, "Server").splitlines() or ["?"])[-1]
def C(code): return (N.lua(code, "Client").splitlines() or ["?"])[-1]
def key(k, wait): N.key(k); time.sleep(wait)
P = "local p=game.Players:GetPlayers()[1] local h=p.Character.HumanoidRootPart local cv=workspace:FindFirstChild('Caves') local C=require(game.ReplicatedStorage.Shared.Config) "
ERRS = ("local t={} for _,m in game:GetService('LogService'):GetLogHistory() do if m.messageType==Enum.MessageType.MessageError and not string.find(m.message,'not authorized') "
        "then t[string.sub(m.message,1,140)]=true end end local e={} for k in t do table.insert(e,k) end return #e..' '..table.concat(e,' ## ')")


def cam(eye, at, secs=5):  # a scripted client camera: eye and target are Luau expressions worked out on the SERVER (P's names), bound after the game's camera
    print("  cam:", S(P + "local eye,at=" + eye + "," + at + " p:SetAttribute('ShotEye',eye) p:SetAttribute('ShotAt',at) return string.format('%.0f,%.0f,%.0f',eye.X,eye.Y,eye.Z)"), flush=True)
    time.sleep(0.3)
    return C("local p=game.Players.LocalPlayer local eye,at=p:GetAttribute('ShotEye'),p:GetAttribute('ShotAt') "
             "p:SetAttribute('HidePetsUntil',os.clock()+" + str(secs) + ") local RS=game:GetService('RunService') _G.ShowN=(_G.ShowN or 0)+1 local nm='ShowCam'.._G.ShowN "
             "local hid={} local function hide(root) for _,d in root:GetDescendants() do if d:IsA('BasePart') then if hid[d]==nil then hid[d]=d.LocalTransparencyModifier end d.LocalTransparencyModifier=1 "
             "elseif (d:IsA('ParticleEmitter') or d:IsA('Trail') or d:IsA('Beam')) and d.Enabled then hid[d]=true d.Enabled=false end end end "
             "RS:BindToRenderStep(nm,2000,function() local c=workspace.CurrentCamera c.CameraType=Enum.CameraType.Scriptable c.FieldOfView=70 c.CFrame=CFrame.lookAt(eye,at) hide(c) if p.Character then hide(p.Character) end end) "
             "task.delay(" + str(secs) + ",function() pcall(function() RS:UnbindFromRenderStep(nm) end) for d,v in hid do if d:IsA('BasePart') then d.LocalTransparencyModifier=v else d.Enabled=true end end "
             "if _G.ShowN==tonumber(string.sub(nm,8)) then workspace.CurrentCamera.CameraType=Enum.CameraType.Custom end end) return 'ok'")


def stand(at, back=None):  # server teleport of the player onto the floor under a point (Luau expression)
    return S(P + "local st=" + at + " local rp=RaycastParams.new() rp.FilterDescendantsInstances={p.Character} rp.FilterType=Enum.RaycastFilterType.Exclude "
             "local f=workspace:Raycast(st+Vector3.new(0,2,0),Vector3.new(0,-30,0),rp) h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.new((f and f.Position or st)+Vector3.new(0,3,0)) return 'ok'")


def view(what, eye, at, standat=None, secs=4.5):  # a held establishing shot (the arch_shots.py views)
    mark(what)
    stand(standat or ("(" + eye + ")+((" + eye + ")-(" + at + "))*Vector3.new(1,0,1).Unit*2")); time.sleep(1.2)
    cam(eye, at, secs); time.sleep(secs * 0.6); snap(); time.sleep(secs * 0.4 + 0.3)


def rig_front(n, back=7, up=1.5):  # in front of a rig, not merely near it: the side its face looks to
    C("local h=game.Players.LocalPlayer.Character.HumanoidRootPart local m=workspace:FindFirstChild('CharRigsVis') and workspace.CharRigsVis:FindFirstChild('" + n + "') if not m then return 1 end local cf=m:GetPivot() "
      "local pos=cf.Position+cf.LookVector*" + str(back) + " h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.lookAt(pos+Vector3.new(0,3,0),Vector3.new(cf.X,pos.Y+3,cf.Z)) return 1")
    time.sleep(0.8)


def stage(n, emo, pick=None, back=6):  # the 3D dialogue stage: typewriter lines, the emotion and its comic cue, the [1]-[4] choices
    mark(f"dialogue: {n} ({emo})")
    rig_front(n, back)
    C("local p=game.Players.LocalPlayer p:SetAttribute('DevNpcPick',nil) p:SetAttribute('DevNpcStage','" + n + "') return 1"); time.sleep(1.6)
    snap()  # the typewriter mid-line
    C("game.Players.LocalPlayer:SetAttribute('DevNpcEmotion','" + emo + "') return 1"); time.sleep(1.2); snap()
    for _ in range(8):  # Space finishes a typed line, then brings the next; after the last line the choices come up
        if C("local g=game.Players.LocalPlayer.PlayerGui:FindFirstChild('NpcStage') local l=g and g:FindFirstChild('Choices',true) return tostring(l~=nil and l.Visible)") == "true": break
        key("Space", 0.8)
    time.sleep(1.2); snap()  # the [1]-[4] choices
    if pick:
        C("game.Players.LocalPlayer:SetAttribute('DevNpcPick'," + str(pick) + ") return 1"); time.sleep(3.0); snap()
    C("local p=game.Players.LocalPlayer p:SetAttribute('DevNpcStage','') p:SetAttribute('DevNpcPick',nil) return 1"); time.sleep(1.0)


def close_btn(btn, win):  # a panel with no key: click its close button, else hide it
    path = C("for _,d in game.Players.LocalPlayer.PlayerGui:GetDescendants() do if d.Name=='" + btn + "' and d:IsA('GuiButton') then return d:GetFullName() end end return 'none'")
    if path.startswith("Players."):
        N.run("user_mouse_input", {"actions": [{"action": "mouseButtonClick", "mouse_button": "left", "instance_path": path}], "datamodel_type": "Client"})
    time.sleep(1.0)
    print("  close", btn, C("for _,d in game.Players.LocalPlayer.PlayerGui:GetDescendants() do if d.Name=='" + win + "' and d:IsA('GuiObject') and d.Visible then d.Visible=false return 'hidden by script' end end return 'closed'"), flush=True)


def look_gloom(kind=None):
    return C("local g=workspace:FindFirstChild('GloomVis') local cam=workspace.CurrentCamera local best,bd for _,m in (g and g:GetChildren() or {}) do if m:IsA('Model') "
             + ("and m.Name=='" + kind + "' " if kind else "") + "then local d=(m:GetPivot().Position-cam.CFrame.Position).Magnitude if d<80 and (not bd or d<bd) then best,bd=m,d end end end "
             "if best then cam.CFrame=CFrame.lookAt(cam.CFrame.Position,best:GetPivot().Position) return string.format('%s %.0f studs',best.Name,bd) end return 'none'")


def hatch(pet, secs):
    mark(f"hatch: {pet}")
    S("game.ReplicatedStorage.Remotes.Fx:FireClient(game.Players:GetPlayers()[1], 'hatch', '" + pet + "') return 1")
    t = time.time()
    time.sleep(2.5); snap()
    skip = C("for _,d in game.Players.LocalPlayer.PlayerGui:GetDescendants() do if (d:IsA('TextButton') or d:IsA('TextLabel')) and string.find(string.upper(d.Text),'SKIP') and d.Visible and d.AbsoluteSize.X>4 then return d:GetFullName() end end return 'no SKIP'")
    print("  skip:", skip, flush=True)
    time.sleep(max(0.5, secs * 0.5 - (time.time() - t))); snap()
    time.sleep(max(0.5, secs - (time.time() - t))); snap()
    for _ in range(60):  # the reveal waits for a tap or 6 s: let the scene hand back before anything else
        if C("local g=game.Players.LocalPlayer.PlayerGui:FindFirstChild('HatchSceneGui') return tostring(g~=nil and g.Enabled)") != "true": break
        time.sleep(0.5)


N.play(False); N.restore()
if video.exists(): video.unlink()
rec = subprocess.Popen([VENV, "-I", str(ws / "tools" / "record_window.py"), str(video), str(SECS), str(FPS), "Roblox Studio", "--front"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
t0 = time.time()
def mark(what): print(f"{time.time() - t0:5.0f} s  {what}", flush=True)
STILLS = []
def snap():
    p = N.shot(f"{name}_{len(STILLS):02d}"); STILLS.append(p)
time.sleep(1.5)

# 1 loading, title menu, PLAY
mark("Play: the loading logo"); N.run("start_stop_play", {"is_start": True})
for _ in range(60):
    if C("return tostring(game.Players.LocalPlayer:GetAttribute('TitleState'))") in ("open", "skipped", "done"): break
    time.sleep(0.5)
mark("the 3D title menu: arch, forge embers, the idle miner and pet, the welcome card"); time.sleep(2.5); snap()
C("game.Players.LocalPlayer:SetAttribute('DevTitlePanel','WHAT\\'S NEW') game.Players.LocalPlayer:SetAttribute('DevTitleHover','PLAY') return 1"); time.sleep(2.0); snap()
mark("PLAY: the blur eases 10 -> 0 and the camera sweeps into town")
C("game.Players.LocalPlayer:SetAttribute('DevTitlePlay',true) return 1"); time.sleep(0.6); snap(); time.sleep(2.4); snap()
S("game.Players:GetPlayers()[1]:SetAttribute('DevPet','Shinemane') return 1")

# 2 town
mark("town from above: six single-job stations")
cam("Vector3.new(0,64,86)", "Vector3.new(0,0,-4)", 6); time.sleep(3.5); snap(); time.sleep(2.8)
stage("Bolt", "proud", 1)  # "Open the Forge": the stage hands over to the forge
key("G", 1.0)
stage("Maribel", "happy", 1)  # "Buy / Hatch Eggs": the hatchery
C("local p=game.Players.LocalPlayer p:SetAttribute('DevHatchery',nil) p:SetAttribute('DevHatchery','close') return 1"); time.sleep(1.2)
stage("Pip", "excited")
mark("the signpost: GUIDE ME TO")
trigger("Station", "'guide'"); time.sleep(2.5); snap()
C("local p=game.Players.LocalPlayer p:SetAttribute('DevGuide',nil) p:SetAttribute('DevGuide','forge') return 1"); time.sleep(1.0)
mark("the gold floor trail to the forge"); time.sleep(2.0); snap(); time.sleep(2.0)
mark("the Deep Chronicle, full height")
S(P + "local s=workspace.Hub.Chronicle.ChronicleSlab h.CFrame=CFrame.lookAt((s.CFrame*CFrame.new(1.5,-5.4,10)).Position,(s.CFrame*CFrame.new(0,-5.4,0)).Position) return 1"); time.sleep(1.2)
cam("(workspace.Hub.Chronicle.ChronicleSlab.CFrame*CFrame.new(3,1,17)).Position", "workspace.Hub.Chronicle.ChronicleSlab.Position", 5); time.sleep(3); snap(); time.sleep(2.3)
mark("the Forge on its 3D panel"); key("G", 3.5); snap(); key("G", 1.2)
mark("the Forge flat"); C("game.Players.LocalPlayer:SetAttribute('DevFlatUI',true) return 1"); time.sleep(0.5); key("G", 3.5); snap(); key("G", 1.0)
C("game.Players.LocalPlayer:SetAttribute('DevFlatUI',nil) return 1"); time.sleep(0.5)
S(P + "p:SetAttribute('DevCodex',12) return 1"); time.sleep(1.0)
mark("the Codex"); key("K", 3.5); snap(); key("K", 1.0)
mark("the bag: the Sell Stall footer"); key("B", 3.0); snap(); key("B", 1.0)
mark("YOUR JOURNEY"); C("local p=game.Players.LocalPlayer p:SetAttribute('DevJourney',nil) p:SetAttribute('DevJourney',true) return 1"); time.sleep(3.0); snap(); key("M", 1.0)
C("game.Players.LocalPlayer:SetAttribute('DevJourney',nil) return 1")
mark("the look-around settings (window capture)"); key("N", 3.0); snap(); key("A", 2.0); snap(); key("D", 1.0); key("D", 2.0); snap(); key("N", 1.2)
hatch("Glimwisp", 9)  # an Epic: the short vignette
time.sleep(2.0)
S("workspace:SetAttribute('DevHeroSlow',nil) return 1")
hatch("Ouro", 17)  # a Mythic: the multi-act cutscene
for _ in range(40):  # its acts run longer than an Epic's: wait for the scene to hand back
    if C("local g=game.Players.LocalPlayer.PlayerGui:FindFirstChild('HatchSceneGui') return tostring(g~=nil and g.Enabled and g:FindFirstChild('HatchSkip')~=nil and g.HatchSkip.Visible)") != "true": break
    time.sleep(0.5); snap() if _ in (8, 20) else None
time.sleep(2.0)

# 3 Camp 1 and layer 1
mark("Q: ride down"); key("Q", 30)
HS = "(cv:FindFirstChild('Hearthstone',true) and cv:FindFirstChild('Hearthstone',true).Position or cv.Spot_Camp.Value.WorldPosition)"
view("Camp 1: the stepped hearth, the inlaid camp ring, the tunnel mouth frame", HS + "+Vector3.new(13,9,13)", HS + "+Vector3.new(0,-1,0)")
stage("Wick", "thinking")
# two frames about 20 studs apart down one tube: stand behind the first and look through both
PAIR = ("(function() local fs={} for _,m in cv.Kit:GetChildren() do if m.Name=='TimberPortalFrame' and m:FindFirstChild('FrameLintel') then table.insert(fs,m) end end "
        "local best,bs for _,a in fs do for _,b in fs do if a~=b then local d=b:GetPivot().Position-a:GetPivot().Position local al=math.abs(d.Unit:Dot(a.FrameLintel.CFrame.LookVector)) "
        "local sc=math.abs(d.Magnitude-20)+(1-al)*30 if al>0.85 and (not bs or sc<bs) then best,bs={a,b},sc end end end end "
        "if not best then local a=fs[1] return {a,a} end return best end)()")
S(P + "local pr=" + PAIR + " workspace:SetAttribute('PairA',pr[1]:GetPivot().Position) workspace:SetAttribute('PairB',pr[2]:GetPivot().Position) return 1")
view("an L1 timber corridor: frames every 20 studs, strata, the wall-foot talus", "workspace:GetAttribute('PairA')+(workspace:GetAttribute('PairA')-workspace:GetAttribute('PairB')).Unit*9+Vector3.new(0,1.5,0)", "workspace:GetAttribute('PairB')+Vector3.new(0,0.5,0)")
NF = ("(function() local s=cv:FindFirstChild('Spot_Cathedral') local c=s and s.Value and s.Value.WorldPosition local best,bd for _,m in cv.Kit:GetChildren() do "
      "if m.Name=='TimberPortalFrame' and m:FindFirstChild('FrameLintel') and c then local d=(m:GetPivot().Position-c).Magnitude if not bd or d<bd then best,bd=m,d end end end return best end)()")
view("the Root Cathedral through its last frame", "(" + NF + ".FrameLintel.CFrame*CFrame.new(0,-5,10)).Position", "(" + NF + ".FrameLintel.CFrame*CFrame.new(0,-4,-30)).Position")
mark("a World Root zipline ride")
ZIP = "local pr for _,d in workspace.Caves.Ziplines:GetDescendants() do if d:GetAttribute('Zip')==1 then pr=d end end "
S(P + ZIP + "h.CFrame=CFrame.new(pr.Parent.Position+Vector3.new(-3,0,0)) return 1"); time.sleep(1.2)
C(ZIP + "local cam=workspace.CurrentCamera cam.CFrame=CFrame.lookAt(cam.CFrame.Position,pr.Parent.Position) task.wait(0.4) pr:InputHoldBegin() task.wait(0.1) pr:InputHoldEnd() task.wait(0.3) "
        "local r=pr.Parent.Parent:FindFirstChild('ZipRope') cam.CFrame=CFrame.lookAt(cam.CFrame.Position,r:GetAttribute('ZipB')) return 1"); time.sleep(2.5); snap(); time.sleep(3.0); snap(); time.sleep(3.0)
mark("a banked cave pool: the rimstone curb, then a swim")
FIND = ("local C=require(game.ReplicatedStorage.Shared.Config) local o=C.CAVE_ORIGIN local r=Region3.new(o-Vector3.new(256,96,256), o+Vector3.new(256,64,256)):ExpandToGrid(4) "
        "local mats,occ=workspace.Terrain:ReadVoxels(r,4) local sz=mats.Size local best,bd for x=1,sz.X do for z=1,sz.Z do local d=0 local top for y=1,sz.Y do if mats[x][y][z]==Enum.Material.Water then d+=1 top=y end end "
        "if d>=2 then local q=r.CFrame.Position-r.Size/2+Vector3.new((x-0.5)*4,(top-0.5)*4,(z-0.5)*4) local cd,cp=math.huge,nil for _,c in curbs do local m=(c-q).Magnitude if m<cd then cd,cp=m,c end end "
        "local score=cd*3-math.min(d,4) if not bd or score<bd then bd,best,bc=score,q,cp end end end end "
        "if not best then return 'none' end workspace:SetAttribute('ShowPool',best) workspace:SetAttribute('ShowCurb',bc) return string.format('curb %.0f studs off',(bc and (bc-best).Magnitude or -1))")
FIND = FIND.replace("local sz=mats.Size local best,bd ", "local sz=mats.Size local best,bd,bc local curbs={} for _,c in workspace.Caves:GetDescendants() do if c.Name=='RimstoneCurb' and c:IsA('BasePart') then table.insert(curbs,c.Position) end end ")
print("pool:", S(FIND))
stand("workspace:GetAttribute('ShowPool')+Vector3.new(8,3,8)"); time.sleep(1.0)
cam("workspace:GetAttribute('ShowPool')+Vector3.new(8,8,8)", "workspace:GetAttribute('ShowCurb') or workspace:GetAttribute('ShowPool')", 4.5); time.sleep(2.5); snap(); time.sleep(2.2)
S(P + "h.CFrame=CFrame.new(workspace:GetAttribute('ShowPool')+Vector3.new(0,4,0)) return 1"); time.sleep(1.5)
C("local cam=workspace.CurrentCamera cam.CFrame=CFrame.lookAt(cam.CFrame.Position,cam.CFrame.Position+Vector3.new(0.6,-0.8,0.2)) return 1"); time.sleep(2.5)
print("swim state:", C("return tostring(game.Players.LocalPlayer.Character.Humanoid:GetState())")); snap()
key("Space", 1.5); key("Space", 1.5); snap()
mark("an ore in the rock: flush, no gap")
print("ore:", S(P + "local best,bd for _,d in cv:GetDescendants() do if d:IsA('Model') and d:GetAttribute('Ore') and d:GetAttribute('Layer')==1 then local m=(d:GetPivot().Position-h.Position).Magnitude if not bd or m<bd then best,bd=d,m end end end "
                "if not best then return 'none' end local bp=best:GetPivot().Position local dir=(h.Position-bp)*Vector3.new(1,0,1) dir=dir.Magnitude>0.1 and dir.Unit or Vector3.new(1,0,0) "
                "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.lookAt(bp+dir*4.5+Vector3.new(0,1,0),bp) workspace:SetAttribute('ShowOre',bp) return best.Name"))
time.sleep(0.8)
cam("workspace:GetAttribute('ShowOre')+((h.Position-workspace:GetAttribute('ShowOre'))*Vector3.new(1,0,1)).Unit*4+Vector3.new(0,1.5,0)", "workspace:GetAttribute('ShowOre')", 4); time.sleep(2.5); snap(); time.sleep(1.8)
mark("a vein too hard for the pick: bounce sparks, NEEDS TIER")
r = S(P + "local eq=1 local best,bd for _,d in cv:GetDescendants() do if (d:IsA('BasePart') or d:IsA('Model')) and d:GetAttribute('Ore') and d:GetAttribute('Layer') and not string.find(d.Name,'^Knot') then local need=C.minTier(d:GetAttribute('Layer'),d:GetAttribute('Ore')) "
          "if need and need>eq then local lone=true for _,o in cv:GetDescendants() do if o~=d and o:IsA('Model') and o:GetAttribute('Ore') and (o:GetPivot().Position-d:GetPivot().Position).Magnitude<12 then lone=false break end end "
          "local m=(d:GetPivot().Position-h.Position).Magnitude if lone and (not bd or m<bd) then best,bd=d,m end end end end if not best then return 'none' end "
          "p:SetAttribute('ShowVein',best:GetFullName()) local bp=best:GetPivot().Position local dir=(h.Position-bp)*Vector3.new(1,0,1) dir=dir.Magnitude>0.1 and dir.Unit or Vector3.new(1,0,0) "
          "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.lookAt(bp+dir*5+Vector3.new(0,1,0),bp) return best.Name..' needs T'..C.minTier(best:GetAttribute('Layer'),best:GetAttribute('Ore'))")
print("vein:", r); time.sleep(0.8)
C("local p=game.Players.LocalPlayer local n=p:GetAttribute('ShowVein') local d=game for s in string.gmatch(n or '','[^%.]+') do d=d and d:FindFirstChild(s) end if d and d ~= game then local cam=workspace.CurrentCamera cam.CFrame=CFrame.lookAt(cam.CFrame.Position,d:GetPivot().Position) end return 1")
time.sleep(1.2); key("E", 0.5); snap(); key("E", 0.8); snap(); key("E", 1)
mark("Moss at the bottom of the Swallow Hole")
stage("Moss", "worried", None, 5)
mark("the dark: the torch dies and a Gloomling stalks, amber eyes")
S(P + "local s=cv:FindFirstChild('Spot_Canyon') local at=s and s.Value and s.Value.WorldPosition or (C.CAVE_ORIGIN+Vector3.new(76,0,-6)) "
      "local rp=RaycastParams.new() rp.FilterDescendantsInstances={p.Character} rp.FilterType=Enum.RaycastFilterType.Exclude local f=workspace:Raycast(at+Vector3.new(0,6,0),Vector3.new(0,-30,0),rp) "
      "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.new((f and f.Position or at)+Vector3.new(0,3,0)) task.wait(0.6) p:SetAttribute('DevBanked',true) p:SetAttribute('DevTorchAge',900) return 'ok'")
for _ in range(50):
    g = look_gloom("Soot")
    if g != "none": break
    time.sleep(0.5)
print("gloomling:", g); time.sleep(1.2); look_gloom("Soot"); snap(); time.sleep(1.5); look_gloom("Soot"); snap()
S(P + "p:SetAttribute('DevTorchAge',nil) return 1")
mark("the Root Warden's arena: clean, no white beams")
subprocess.run([sys.executable, str(here / "boss_stance.py"), "Warden", f"{name}_warden"], capture_output=True, text=True, cwd=here)
time.sleep(2.5); snap(); time.sleep(1.5)

# 4 Camp 2
mark("the glass lift down to the Clay Caves")
S(P + "h.CFrame=cv:FindFirstChild('LiftLanding',true).CFrame+Vector3.new(0,3,0) task.wait(1) p:SetAttribute('DevClay',2) return 1"); time.sleep(17)
stage("KilnKeeper", "proud", None, 8)
O = "CFrame.new(C.CAVE2_ORIGIN)"
view("the Clay hall: sealed walls, trimmed floor, buttress arch bays", "(" + O + "*CFrame.new(-40,14,30)).Position", "(" + O + "*CFrame.new(30,6,-10)).Position")
view("the hall's south wall from the floor (where the sky leaked)", "(" + O + "*CFrame.new(-20,6,-40)).Position", "(" + O + "*CFrame.new(40,6,-58)).Position")
view("the Jar Gallery: spore-cap pedestals on the floor", "(" + O + "*CFrame.new(11,7,-55)).Position", "(" + O + "*CFrame.new(11,3,-92)).Position", "(" + O + "*CFrame.new(11,1,-50)).Position")
FS = "cv:FindFirstChild('FossilSlab',true)"
view("the Fossil Dig: a framed fossil slab", "(" + FS + ".CFrame*CFrame.new(0,1.5,9)).Position", FS + ".Position", "(" + FS + ".CFrame*CFrame.new(0,0,11)).Position")
mark("a Clayling: still while you look")
S(P + "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=" + O + "*CFrame.new(-50,3,30) task.wait(0.6) p:SetAttribute('DevBanked',true) p:SetAttribute('DevTorchAge',901) return 1")
for _ in range(50):
    g = look_gloom("Clayling")
    if g != "none": break
    time.sleep(0.5)
print("clayling:", g); time.sleep(2.0); look_gloom("Clayling"); snap(); time.sleep(1.5); snap()
S(P + "p:SetAttribute('DevTorchAge',0.01) return 1"); time.sleep(0.6)  # a fresh torch: a new value relights it (nil leaves the old age); HP back in the Kiln Camp ring
C("game.Players.LocalPlayer:SetAttribute('DevTorchAge',0.01) return 1")
S(P + "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=" + O + "*CFrame.new(-10,3,-2) return 1"); time.sleep(3.0)
print("hp before the Golem:", S(P + "return tostring(p:GetAttribute('HP'))"))

mark("a steam vent: it throws you up, then you glide down under the clay-cloth umbrella")
print("vent:", S(P + "local v for _,d in cv:GetDescendants() do if d:IsA('BasePart') and d:GetAttribute('SteamVent') then v=d break end end if not v then return 'none' end "
                 "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.new(v.Position+Vector3.new(0,3,0)) workspace:SetAttribute('ShowVent',v.Position) return 'ok'"))
C("local cam=workspace.CurrentCamera local v=workspace:GetAttribute('ShowVent') if v then cam.CFrame=CFrame.lookAt(cam.CFrame.Position,v+Vector3.new(12,6,0)) end return 1")
for _ in range(16):  # it blows 3.2 s out of every 6
    if C("local h=game.Players.LocalPlayer.Character.HumanoidRootPart return tostring(h.Position.Y-workspace:GetAttribute('ShowVent').Y>8)") == "true": break
    time.sleep(0.5)
time.sleep(0.6); snap(); time.sleep(1.5); snap(); time.sleep(3)

# 5 the Kiln Golem fight
mark("the Kiln Golem: wake, Magma Rain, the steam vent over the Lava Tide, the relic chest")
r = subprocess.run([sys.executable, str(here / "boss3_play.py"), f"{name}_golem", "2", "noflare"], capture_output=True, text=True, cwd=here)
print("  golem:", " | ".join(l for l in r.stdout.splitlines() if l.strip())[-900:], flush=True)
time.sleep(4.0); snap(); time.sleep(3.0)

mark("the minecart escape from Camp 2: the SAFE / RISKY fork board, the Gloom behind, the ESCAPED! card")
S(P + "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.new(C.CAVE2_ORIGIN+Vector3.new(0,3,0)) return 1"); time.sleep(2.0)
C("game.ReplicatedStorage.Remotes.Surface:FireServer('up') return 1")
for k in range(12):
    time.sleep(4.0); snap() if k % 3 == 2 else None
time.sleep(6.0); snap()

mark("done")
(video.parent / (video.name + ".stop")).write_text("stop")
print(rec.communicate(timeout=900)[0][-300:])
print("client errors:", C(ERRS))
print("server errors:", S(ERRS))
N.play(False)
if STILLS:  # the stills as a high-res slideshow and contact sheets of them
    NL = chr(10)
    lst = game / "captures" / "loop" / f"{name}_stills.txt"
    lst.write_text("".join(f"file '{pathlib.Path(p).as_posix()}'" + NL + "duration 2" + NL for p in STILLS) + f"file '{pathlib.Path(STILLS[-1]).as_posix()}'" + NL, encoding="utf-8")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-vf", "scale=1920:-2,fps=15", "-pix_fmt", "yuv420p", str(game / "captures" / "loop" / f"{name}_stills.mp4")])
    code = ("from PIL import Image\nimport sys,math\nout=sys.argv[1]\nfs=sys.argv[2:]\nW,H=960,540\nfor k in range(0,len(fs),12):\n    g=fs[k:k+12]\n    s=Image.new('RGB',(W*3,H*math.ceil(len(g)/3)))\n"
            "    for i,f in enumerate(g):\n        s.paste(Image.open(f).convert('RGB').resize((W,H)),((i%3)*W,(i//3)*H))\n    s.save(out+'_sheet_%d.jpg'%(k//12+1),quality=90)\n    print('wrote',out+'_sheet_%d.jpg'%(k//12+1))\n")
    r = subprocess.run([VENV, "-I", "-c", code, str(game / "captures" / "loop" / name)] + [str(p) for p in STILLS], capture_output=True, text=True)
    print(r.stdout.strip(), r.stderr[-300:])
