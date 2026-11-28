"""NpcStage test (2026-11-28, vault Briefs/3D Visual Novel Dialogue and Emotions, gate 1): for all nine named NPCs, stand in front
of the rig, open its stage (DevNpcStage), play an emotion, read the stage's own check (NpcStageCheck: where the NPC sits on screen,
the ray to the camera clear, FOV 42, a Scriptable camera, the blur, two lights, the 16 px text floor, the plate's span) and take a
still; close it and read NpcStageClosed (camera handed back, no lights left, nothing still hidden). Bolt also cycles all eight
emotions. Writes the portrait sheet captures/chars/vn_stage_sheet.png from six of the stills (for the blind Gemini check).
    NIGHT_SERIAL=1 python spike/npc_stage_test.py <tag>      (Studio in Edit mode)"""
import pathlib, re, subprocess, sys, time
here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here))
import night as N
tag = sys.argv[1] if len(sys.argv) > 1 else "vn"
game = here.parent
def C(code): return (N.lua(code, "Client").splitlines() or ["?"])[-1]
CAST = [("Bolt", "proud"), ("Maribel", "happy"), ("Pip", "excited"), ("Juniper", "happy"), ("Tock", "thinking"), ("Wick", "thinking"), ("Smudge", "shy"), ("Moss", "worried"), ("KilnKeeper", "proud")]
EMOS = ["neutral", "happy", "proud", "excited", "surprised", "worried", "shy", "thinking"]
N.play(False); N.restore()
N.play(True)
time.sleep(6)
fails, stills = [], {}
for name, emo in CAST:
    r = C("local p=game.Players.LocalPlayer local h=p.Character.HumanoidRootPart local v=workspace:FindFirstChild('CharRigsVis') local m=v and v:FindFirstChild('" + name + "') if not m then return 'no rig' end "
          "local cf=m:GetPivot() local pos=cf.Position+cf.LookVector*6 h.AssemblyLinearVelocity=Vector3.zero h.CFrame=CFrame.lookAt(pos+Vector3.new(0,3,0),Vector3.new(cf.X,pos.Y+3,cf.Z)) return 'ok'")
    time.sleep(1.5)
    C("local p=game.Players.LocalPlayer p:SetAttribute('NpcStageCheck',nil) p:SetAttribute('DevNpcStage','" + name + "') return 1")
    time.sleep(1.4)
    C("game.Players.LocalPlayer:SetAttribute('DevNpcEmotion','" + emo + "') return 1")
    time.sleep(0.7 if emo != "thinking" else 2.0)
    chk = C("return tostring(game.Players.LocalPlayer:GetAttribute('NpcStageCheck'))")
    stills[name] = N.shot(f"{tag}_{name}")
    if name == "Bolt":
        for e in EMOS:
            C("game.Players.LocalPlayer:SetAttribute('DevNpcEmotion','" + e + "') return 1"); time.sleep(0.45)
        C("game.Players.LocalPlayer:SetAttribute('DevNpcPick',2) return 1"); time.sleep(0.6)  # a choice that says more (Forge Temper): the stage stays open
        print("  after choice 2:", C("local g=game.Players.LocalPlayer.PlayerGui:FindFirstChild('NpcStage') local l=g and g.Stage.Plate.Line return l and l.Text or 'none'"))
    C("local p=game.Players.LocalPlayer p:SetAttribute('NpcStageClosed',nil) p:SetAttribute('DevNpcStage','') return 1")
    time.sleep(0.9)
    closed = C("return tostring(game.Players.LocalPlayer:GetAttribute('NpcStageClosed'))")
    C("game.Players.LocalPlayer:SetAttribute('DevNpcPick',nil) return 1")
    m = re.search(r"x=([\d.]+) y=([\d.]+) clear=(\w+) fov=(\d+) camera=(\w+) blur=([\d.-]+) lights=(\d+) minText=(\d+)", chk)
    ok = bool(m) and float(m.group(1)) < 0.45 and m.group(3) == "true" and m.group(4) == "42" and m.group(5) == "Scriptable" and int(m.group(7)) >= 2 and int(m.group(8)) >= 16
    okc = "lights=0" in closed and "open=false" in closed and "hidden=0" in closed
    print(f"{name:10s} {emo:9s} {'PASS' if ok and okc else 'FAIL'} | {chk} | closed: {closed}", flush=True)
    if not (ok and okc): fails.append(name)
print("client errors:", C("local t={} for _,m in game:GetService('LogService'):GetLogHistory() do if m.messageType==Enum.MessageType.MessageError and (string.find(m.message,'NpcStage') or string.find(m.message,'CharRigs')) then t[#t+1]=string.sub(m.message,1,160) end end return #t..' '..table.concat(t,' ## ')"))
N.play(False)
# the portrait sheet: six NPCs in four poses (proud, happy, worried, thinking ...)
sheet = game / "captures" / "chars" / "vn_stage_sheet.png"
sheet.parent.mkdir(parents=True, exist_ok=True)
pick = [stills[n] for n in ("Bolt", "Maribel", "Pip", "Wick", "KilnKeeper", "Moss") if n in stills]
code = ("from PIL import Image, ImageDraw\nimport sys\nfs=sys.argv[2:]\nW,H=960,372\ns=Image.new('RGB',(W*2,H*3))\n"
        "for i,f in enumerate(fs):\n    s.paste(Image.open(f).convert('RGB').resize((W,H)),((i%2)*W,(i//2)*H))\ns.save(sys.argv[1])\n")
subprocess.run([r"C:\Users\kgsat\Documents\Roblox\Hunyuan3D\.venv\Scripts\python.exe", "-I", "-c", code, str(sheet)] + [str(p) for p in pick])
print("sheet:", sheet)
print("RESULT:", "PASS" if not fails else "FAIL " + " ".join(fails))
