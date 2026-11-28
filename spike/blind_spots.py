"""The two blind spots of the 2026-11-28 showcase, seen for real (brief Phase 1): the look-around settings (ARSettings, N) in a real
capture, and a Gloomling (Camp 1's caves) and a Clayling (the Clay Caves) on screen in the dark. Server teleports out of the camp
rings, DevBanked + DevTorchAge to put the torch out, then the client camera turns to the nearest one in GloomVis.
    NIGHT_SERIAL=1 python spike/blind_spots.py <tag>      stills: captures/night/<tag>_settings*.png, _gloomling.png, _clayling.png"""
import pathlib, sys, time
here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here))
import night as N
tag = sys.argv[1] if len(sys.argv) > 1 else "blind"
def S(code): return (N.lua(code, "Server").splitlines() or ["?"])[-1]
def C(code): return (N.lua(code, "Client").splitlines() or ["?"])[-1]
P = "local p=game.Players:GetPlayers()[1] local h=p.Character.HumanoidRootPart local cv=workspace.Caves local C=require(game.ReplicatedStorage.Shared.Config) "
LOOK = ("local g=workspace:FindFirstChild('GloomVis') local cam=workspace.CurrentCamera local best,bd for _,m in (g and g:GetDescendants() or {}) do if m:IsA('Model') and m.Parent==g and m.PrimaryPart then "
        "local d=(m.PrimaryPart.Position-cam.CFrame.Position).Magnitude if not bd or d<bd then best,bd=m,d end end end "
        "if best then cam.CFrame=CFrame.lookAt(cam.CFrame.Position,best.PrimaryPart.Position) return string.format('%s %.0f studs',best.Name,bd) end return 'none'")


def dark_and_find(name):
    for _ in range(40):
        r = C(LOOK)
        if r != "none":
            time.sleep(0.3); r = C(LOOK); time.sleep(0.2)
            print(name, r, N.shot(f"{tag}_{name}"), flush=True)
            return True
        time.sleep(0.5)
    print(name, "none spawned", flush=True)
    return False


N.play(False); N.restore()
N.play(True)
time.sleep(4)
N.key("N"); time.sleep(2.5)
print("settings", N.shot(f"{tag}_settings"))
N.key("D"); time.sleep(1.5)
print("settings right", N.shot(f"{tag}_settings_r"))
N.key("N"); time.sleep(1.2)
N.key("Q"); time.sleep(30)
print("out of camp:", S(P + "local s=cv:FindFirstChild('Spot_Canyon') local at=s and s.Value and s.Value.WorldPosition or (C.CAVE_ORIGIN+Vector3.new(76,0,-6)) "
      "local rp=RaycastParams.new() rp.FilterDescendantsInstances={p.Character} rp.FilterType=Enum.RaycastFilterType.Exclude local f=workspace:Raycast(at+Vector3.new(0,6,0),Vector3.new(0,-30,0),rp) "
      "h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.new((f and f.Position or at)+Vector3.new(0,3,0)) task.wait(0.6) p:SetAttribute('DevBanked',true) p:SetAttribute('DevTorchAge',900) return 'ok'"))
dark_and_find("gloomling")
S(P + "p:SetAttribute('DevTorchAge',nil) h.CFrame=cv:FindFirstChild('LiftLanding',true).CFrame+Vector3.new(0,3,0) task.wait(1) p:SetAttribute('DevClay',2) return 1")
time.sleep(18)
print("clay hall:", S(P + "local O=CFrame.new(C.CAVE2_ORIGIN) h.AssemblyLinearVelocity=Vector3.zero h.CFrame=O*CFrame.new(-50,3,30) task.wait(0.6) p:SetAttribute('DevBanked',true) p:SetAttribute('DevTorchAge',901) return 'ok'"))
dark_and_find("clayling")
S(P + "p:SetAttribute('DevTorchAge',nil) return 1")
N.play(False)
