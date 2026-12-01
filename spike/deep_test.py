"""Deep-run streak end to end (overnight 2026-12-01, P2.3): with the streak preset to 9 (Studio hook DevDeepRun), one flawless
Vein Rush on a deposit below layer 1 (moved beside one outside the Camp 1 ring) makes it 10, so the server sets player attribute
DeepStreak = 1.5; then a Gloom catch (Studio hook DevGrab, nobody rescues) must clear it.
    python spike/deep_test.py"""
import time
import night as N
S1 = lambda code: (N.lua(code, "Server").splitlines() or ["?"])[-1]
C1 = lambda code: (N.lua(code, "Client").splitlines() or ["?"])[-1]
N.play(True); time.sleep(6)
N.key("Q"); time.sleep(30)
pick = S1("""local deps=workspace.Caves.Deposits:GetChildren() local best local hp=game.Players:GetPlayers()[1].Character.HumanoidRootPart.Position _G.deepCampCF=game.Players:GetPlayers()[1].Character.HumanoidRootPart.CFrame
table.sort(deps,function(a,b) return (a:GetPivot().Position-hp).Magnitude<(b:GetPivot().Position-hp).Magnitude end)
local function ok(a) return a:GetAttribute('OreName')~='Root Knot' and a:GetAttribute('OreName')~='Kiln Vent' and a.PrimaryPart and a.PrimaryPart.Transparency<1 end
local CF=require(game.ReplicatedStorage.Shared.Config) local near for _,a in deps do if (a:GetPivot().Position-hp).Magnitude<450 and ok(a) and not CF.campAt(a:GetPivot().Position) and not CF.campAt(a:GetPivot().Position+Vector3.new(7,0,0)) then near=a break end end -- layer-2 deposits lie far from Camp 1: bring one beside the nearest deposit (its Layer attribute is what counts)
for _,b in deps do if near and (b:GetAttribute('Layer') or 1)>=2 and (b:GetAttribute('Ore') or 0)>=3 and ok(b) then b:PivotTo(near:GetPivot()*CFrame.new(7,0,0)) best=b break end end
if not best then return 'none' end
local p=game.Players:GetPlayers()[1] local c=best.PrimaryPart local rp=RaycastParams.new() rp.FilterDescendantsInstances={p.Character,best}
local at=c.Position+Vector3.new(4,3,0) local op=OverlapParams.new() op.FilterType=Enum.RaycastFilterType.Exclude op.FilterDescendantsInstances={p.Character,best} op.RespectCanCollide=true for i=0,31 do local a=i*math.pi/8 local r=i<16 and 5 or 7 local q=c.Position+Vector3.new(math.cos(a)*r,3,math.sin(a)*r) local fl=workspace:Raycast(q,Vector3.new(0,-8,0),rp) if fl and fl.Instance.CanCollide and not workspace:Raycast(q,c.Position-q,rp) and #workspace:GetPartBoundsInBox(CFrame.new(fl.Position+Vector3.new(0,3.2,0)),Vector3.new(2,5,2),op)==0 then at=fl.Position+Vector3.new(0,3,0) break end end
p:SetAttribute('FastCine',true) p:SetAttribute('DevEquip',require(game.ReplicatedStorage.Shared.Config).minTier(best:GetAttribute('Layer'),best:GetAttribute('Ore'))) -- 2026-11-27: deposits now need the pickaxe tier their hardness asks for (FastCine: no forge scene, which put the player back where it began)
p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(at,Vector3.new(c.Position.X,at.Y,c.Position.Z)) best:SetAttribute('VeinTest',true) p:SetAttribute('DevDeepRun',9) return best:GetFullName()..' L'..tostring(best:GetAttribute('Layer'))""")
print("deposit:", pick)
time.sleep(1.5)  # 2026-11-28: let the teleport replicate and DevEquip land before the prompt (it fired too soon: no rush)
print(C1("""local p=game.Players.LocalPlayer local R=game.ReplicatedStorage.Remotes local got={} local seq
R.Fx.OnClientEvent:Connect(function(k,a,b,c,d) if k=='mgStart' and b=='rush' then seq=d end if k=='sold' then got.sold=true end end)
local dep for _,d in workspace.Caves.Deposits:GetChildren() do if d:GetAttribute('VeinTest') then dep=d end end
local pr=dep.PrimaryPart:FindFirstChildOfClass('ProximityPrompt') workspace.CurrentCamera.CFrame=CFrame.lookAt(workspace.CurrentCamera.CFrame.Position,dep.PrimaryPart.Position)
task.wait(0.4) pr:InputHoldBegin() task.wait(0.1) pr:InputHoldEnd()
local t=os.clock() while not seq and os.clock()-t<4 do task.wait(0.05) end
if not seq then return 'no rush started' end
task.wait(#seq*0.2) local ans={} for i,c in seq do ans[i]= c==1 and 2 or 1 end R.Extract:FireServer('rush',ans)
t=os.clock() while not p:GetAttribute('DeepStreak') and os.clock()-t<5 do task.wait(0.05) end
task.wait(0.3) return 'deep streak: '..tostring(p:GetAttribute('DeepStreak'))..' | seq '..#seq..' | full-bag warning '..tostring(p:GetAttribute('DeepRisk'))"""))
time.sleep(1)
# caught by the Gloom out in the caves (Studio hook DevGrab, nobody rescues): the loss ends the streak
print(S1("local p=game.Players:GetPlayers()[1] local before=tostring(p:GetAttribute('DeepStreak')) p:SetAttribute('DevBanked',true) p:SetAttribute('DevGrab',true) task.wait(require(game.ReplicatedStorage.Shared.Config).GLOOM.grab+2) p:SetAttribute('DevGrab',nil) return 'caught by the Gloom: streak '..before..' -> '..tostring(p:GetAttribute('DeepStreak'))..' | warning after: '..tostring(p:GetAttribute('DeepRisk'))"))
# back into the Camp 1 ring with ore in the bag: the camp banks it, and banking ends the streak
print(S1("local p=game.Players:GetPlayers()[1] local before=tostring(p:GetAttribute('DeepStreak')) p.Character.HumanoidRootPart.CFrame=_G.deepCampCF task.wait(2.5) return 'in the camp ring (it banks the bag): streak '..before..' -> '..tostring(p:GetAttribute('DeepStreak'))"))
print("client errors:", C1("local t={} for _,m in game:GetService('LogService'):GetLogHistory() do if m.messageType==Enum.MessageType.MessageError and not string.find(m.message,'Requester') and not string.find(m.message,'not authorized') then t[#t+1]=string.sub(m.message,1,140) end end return #t..' '..table.concat(t,' | ')"))
N.play(False)
