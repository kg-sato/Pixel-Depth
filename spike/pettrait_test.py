"""P2.4 pet traits (2026-12-01): Ouro's sniff, Glimwisp's lantern, Pixiu's gleam, the greeting at a town station and at Camp 1.
Starts Play itself.    python spike/pettrait_test.py"""
import time
import night as N
C1 = lambda code: N.lua(code, "Client").splitlines()[-1]
S1 = lambda code: N.lua(code, "Server").splitlines()[-1]
TRAIT = "return tostring(game.Players.LocalPlayer:GetAttribute('PetTrait'))"
N.play(True); time.sleep(8)
for pet in ("Ouro", "Glimwisp", "Pixiu"):
    S1(f"game.Players:GetPlayers()[1]:SetAttribute('DevPet','{pet}') return 1"); time.sleep(1.5)
time.sleep(6)
# away from every station for 7 s (the greeting re-arms), then to the sell stall: one client call, so no timing gap
print("town greet:", C1("local p=game.Players.LocalPlayer local h=p.Character.HumanoidRootPart local s=workspace.Hub.SellStall:GetBoundingBox().Position local y=h.Position.Y h.Anchored=true p.Character:PivotTo(CFrame.new(Vector3.new(s.X, y+40, s.Z+90))) task.wait(7.5) p:SetAttribute('PetTrait',nil) p.Character:PivotTo(CFrame.new(Vector3.new(s.X+10, y+2, s.Z+4))) h.Anchored=false local t0=os.clock() while os.clock()-t0<5 do if p:GetAttribute('PetTrait') then return tostring(p:GetAttribute('PetTrait')) end task.wait(0.2) end return 'none'"), "(greet:SellStall expected)")
N.shot("pettrait_town")
N.lua('game.ReplicatedStorage.Remotes.Surface:FireServer("down") return 1', "Client"); time.sleep(20)
print("camp greet:", C1("local C=require(game.ReplicatedStorage.Shared.Config) local p=game.Players.LocalPlayer local h=p.Character.HumanoidRootPart h.Anchored=true p.Character:PivotTo(CFrame.new(C.CAVE_ORIGIN+Vector3.new(70,4,0))) task.wait(7.5) p:SetAttribute('PetTrait',nil) p.Character:PivotTo(CFrame.new(C.CAVE_ORIGIN+Vector3.new(6,4,6))) h.Anchored=false local t0=os.clock() while os.clock()-t0<5 do if p:GetAttribute('PetTrait') then return tostring(p:GetAttribute('PetTrait')) end task.wait(0.2) end return 'none'"), "(greet:camp expected)")
print("glow:", C1("local n=0 for _,d in workspace:GetDescendants() do if d:IsA('PointLight') and d.Parent and d.Parent.Name=='Collar' and d.Range==20 then n+=1 end end return n..' collar lights at 20 studs (1 expected)'"))
# a rare vein far from camp, the player 45 studs from it with no other rare vein within 30: only Ouro's 55-stud nose finds it
print("sniff:", C1("local C=require(game.ReplicatedStorage.Shared.Config) local p=game.Players.LocalPlayer local h=p.Character.HumanoidRootPart local rs={} for _,d in workspace.Caves.Deposits:GetChildren() do if d:GetAttribute('Ore')==3 and d.PrimaryPart and d.PrimaryPart.Transparency<1 then table.insert(rs,d) end end table.sort(rs,function(a,b) return (a.PrimaryPart.Position-C.CAVE_ORIGIN).Magnitude>(b.PrimaryPart.Position-C.CAVE_ORIGIN).Magnitude end) "
      "for _,d in rs do local c=d.PrimaryPart.Position local dir=(C.CAVE_ORIGIN-c)*Vector3.new(1,0,1) dir=dir.Unit local at=c+dir*45+Vector3.new(0,2,0) local ok=true for _,o in rs do if o~=d and (o.PrimaryPart.Position-at).Magnitude<32 then ok=false end end "
      "if ok then p:SetAttribute('PetTrait',nil) h.Anchored=true p.Character:PivotTo(CFrame.new(at)) local t0=os.clock() local got while os.clock()-t0<3 do if p:GetAttribute('PetTrait')=='sniff' then got=workspace.Caves.Deposits:FindFirstChild('PetSniff',true)~=nil break end task.wait(0.1) end h.Anchored=false return got~=nil and ('sniff at 45 studs, outline '..tostring(got)) or ('no sniff: '..tostring(p:GetAttribute('PetTrait'))) end end return 'no clear rare vein'"))
print("gleam:", C1("local p=game.Players.LocalPlayer p:SetAttribute('PetTrait',nil) firesignal = nil local t0=os.clock() return 'armed'"))
S1("local p=game.Players:GetPlayers()[1] local d=workspace.Caves.Deposits:GetChildren()[1] game.ReplicatedStorage.Remotes.Fx:FireClient(p,'mgEnd',d,'Rootflint',3,30,Color3.fromRGB(255,186,92),'good',0) return 1")
time.sleep(0.4)
print("gleam:", C1(TRAIT), "(gleam expected)", C1("local n=0 for _,d in workspace:GetDescendants() do if d:IsA('ParticleEmitter') and d.Name=='Gleam' then n+=1 end end return n..' gleam emitters'"))
N.shot("pettrait_gleam")
import pathlib, subprocess, sys
print(subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("errs.py"))], capture_output=True, text=True).stdout.lower().strip())
