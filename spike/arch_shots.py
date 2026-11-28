"""Architecture stills for the CaveKit pass (2026-11-28, vault Briefs/Coherent Cave Architecture and Blueprint Protocol, Part 4):
Camp 1 hearth, an L1 timber corridor, the Root Cathedral threshold, the Root Warden's arena, the Camp 2 Kiln Keeper and hall,
the Jar Gallery pedestals. Rides down for real (Q), then server teleports and a scripted client camera per view.
    NIGHT_SERIAL=1 python spike/arch_shots.py <tag>      stills: captures/night/<tag>_<view>.png (Studio in Edit mode)"""
import pathlib, sys, time
here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here))
import night as N
tag = sys.argv[1] if len(sys.argv) > 1 else "arch"
def S(code): return (N.lua(code, "Server").splitlines() or ["?"])[-1]
def C(code): return (N.lua(code, "Client").splitlines() or ["?"])[-1]
P = "local p=game.Players:GetPlayers()[1] local h=p.Character.HumanoidRootPart local cv=workspace.Caves local C=require(game.ReplicatedStorage.Shared.Config) "


def view(name, eye_expr, at_expr, stand_expr=None):
    """eye_expr / at_expr: Luau expressions (Server side) for the camera position and its target; the player stands at stand_expr
    (default: 3 studs under and behind the eye) so the place is loaded and lit as in play."""
    r = S(P + "local eye=" + eye_expr + " local at=" + at_expr + " local st=" + (stand_expr or "eye+(eye-at)*Vector3.new(1,0,1).Unit*2") + " "
          "local rp=RaycastParams.new() rp.FilterDescendantsInstances={p.Character} rp.FilterType=Enum.RaycastFilterType.Exclude "
          "local f=workspace:Raycast(st+Vector3.new(0,2,0),Vector3.new(0,-30,0),rp) h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.new((f and f.Position or st)+Vector3.new(0,3,0)) "
          "p:SetAttribute('ShotEye',eye) p:SetAttribute('ShotAt',at) return string.format('%.0f,%.0f,%.0f',eye.X,eye.Y,eye.Z)")
    time.sleep(1.2)
    C("local p=game.Players.LocalPlayer local eye,at=p:GetAttribute('ShotEye'),p:GetAttribute('ShotAt') local RS=game:GetService('RunService') _G.ArchN=(_G.ArchN or 0)+1 local nm='ArchCam'.._G.ArchN "
      "p:SetAttribute('HidePetsUntil',os.clock()+4) RS:BindToRenderStep(nm,2000,function() local c=workspace.CurrentCamera c.CameraType=Enum.CameraType.Scriptable c.FieldOfView=70 c.CFrame=CFrame.lookAt(eye,at) end) "
      "task.delay(3.5,function() pcall(function() RS:UnbindFromRenderStep(nm) end) if _G.ArchN==tonumber(string.sub(nm,8)) then workspace.CurrentCamera.CameraType=Enum.CameraType.Custom end end) return 1")
    time.sleep(1.6)
    out = N.shot(f"{tag}_{name}")
    print(name, r, out, flush=True)
    time.sleep(1.4)


N.play(False); N.restore()
N.run("start_stop_play", {"is_start": True})
time.sleep(16)
N.key("Q"); time.sleep(30)
# 1 Camp 1: the hearth plaza from above the rune channel
view("1_hearth", "C.CAVE_ORIGIN+Vector3.new(26,11,30)", "cv.Camp.Hearthstone.Position+Vector3.new(0,-1,0)")
# 2 an L1 timber corridor: the first frame along the main route, seen from 12 studs back down the tunnel at eye height
FL = "local rq=RaycastParams.new() rq.FilterType=Enum.RaycastFilterType.Include rq.FilterDescendantsInstances={cv.Walls,cv.Floor,cv.Ramps} local function onF(q,u) local r=workspace:Raycast(q+Vector3.new(0,6,0),Vector3.new(0,-40,0),rq) return r and r.Position+Vector3.new(0,u,0) or q end "
FR = "(function() local f,fh for _,m in cv.Kit:GetChildren() do if m.Name=='TimberPortalFrame' then local h=m.FramePost.Size.Y if not fh or h<fh then f,fh=m,h end end end return f end)()"  # the lowest frame: a tube, not the tall canyon
P = P + FL
view("2_corridor", "(" + FR + ".FrameLintel.CFrame*CFrame.new(0,-5,10)).Position", "(" + FR + ".FrameLintel.CFrame*CFrame.new(0,-6.5,-14)).Position")
# 3 the cathedral threshold: the frame nearest the cathedral, from 12 studs on the camp side, looking through it into the hall
NF = ("(function() local s=cv:FindFirstChild('Spot_Cathedral') local c=s and s.Value and s.Value.WorldPosition local best,bd for _,m in cv.Kit:GetChildren() do "
      "if m.Name=='TimberPortalFrame' and c then local d=(m:GetPivot().Position-c).Magnitude if not bd or d<bd then best,bd=m,d end end end return best end)()")
CA = "cv:FindFirstChild('Spot_Cathedral').Value.WorldPosition"
CP = "cv:FindFirstChild('Spot_Camp').Value.WorldPosition"
view("3_threshold", "(" + NF + ".FrameLintel.CFrame*CFrame.new(0,-5,10)).Position", "(" + NF + ".FrameLintel.CFrame*CFrame.new(0,-4,-30)).Position")  # through the last frame into the cathedral
# 4 the Root Warden's arena from the tour's boss stance (the player's own view, as the showcase took it)
import subprocess
subprocess.run([sys.executable, str(here / "boss_stance.py"), "Warden", f"{tag}_4_warden"], capture_output=True, text=True, cwd=here)
print("4_warden", flush=True)
S(P + "h.CFrame=cv:FindFirstChild('LiftLanding',true).CFrame+Vector3.new(0,3,0) task.wait(1) p:SetAttribute('DevClay',2) return 1"); time.sleep(17)
# 5 Camp 2: the Kiln Keeper on his podium, the stall and the hall behind
view("5_keeper", "(CFrame.new(C.CAVE2_ORIGIN)*CFrame.new(-10,0,-10)*CFrame.Angles(0,0.5,0)*CFrame.new(0,6.5,11)).Position", "(CFrame.new(C.CAVE2_ORIGIN)*CFrame.new(-10,0,-10)*CFrame.Angles(0,0.5,0)*CFrame.new(0.4,4.5,-1.9)).Position")
# 6 the Jar Gallery from inside its door: the arch, the stepped pads, the cornices
view("6_gallery", "(CFrame.new(C.CAVE2_ORIGIN)*CFrame.new(11,7,-55)).Position", "(CFrame.new(C.CAVE2_ORIGIN)*CFrame.new(11,3,-92)).Position", "(CFrame.new(C.CAVE2_ORIGIN)*CFrame.new(11,1,-50)).Position")
# 7 the Clay hall: the end wall piers and the kiln camp
view("7_hall", "(CFrame.new(C.CAVE2_ORIGIN)*CFrame.new(-40,14,30)).Position", "(CFrame.new(C.CAVE2_ORIGIN)*CFrame.new(30,6,-10)).Position")
N.play(False)
