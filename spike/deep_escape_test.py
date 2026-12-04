"""A won minecart escape banks the deep-run streak (P2.3 follow-up, 2026-12-01). Reuses deep_test.py's deposit pick and flawless
Vein Rush (streak preset 9 -> 10 = x1.5), then rides the escape home: the server's escapeDone carries deep = 1.5, the ESCAPED! card
shows a DEEP RUN row, and the streak is cleared because the haul was banked.
    python spike/deep_escape_test.py"""
import pathlib, subprocess, sys, time
import night as N
S1 = lambda code: (N.lua(code, "Server").splitlines() or ["?"])[-1]
C1 = lambda code: (N.lua(code, "Client").splitlines() or ["?"])[-1]
src = (pathlib.Path(__file__).with_name("deep_test.py")).read_text(encoding="utf-8")
PICK = src.split('pick = S1("""', 1)[1].split('""")', 1)[0]
RUSH = src.split('print(C1("""', 1)[1].split('"""))', 1)[0]
N.play(True); time.sleep(6)
N.key("Q"); time.sleep(30)
print("deposit:", S1(PICK))
time.sleep(1.5)
print(C1(RUSH))
C1("local p=game.Players.LocalPlayer p:SetAttribute('DevDeepCard',nil) p:SetAttribute('DevDeepEsc',nil) game.ReplicatedStorage.Remotes.Fx.OnClientEvent:Connect(function(k,a,b) if k=='escapeDone' then "
   "p:SetAttribute('DevDeepEsc', type(b)=='table' and tostring(b.deep) or 'none') "
   "task.spawn(function() local t=os.clock() while os.clock()-t<20 do local e=p.PlayerGui:FindFirstChild('MinecartEscapeGui') for _,d in e and e:GetDescendants() or {} do if d:IsA('TextLabel') and string.find(d.Text,'BANKED') then p:SetAttribute('DevDeepCard',d.Text) return end end task.wait(0.15) end end) end end) return 1")
C1('game.ReplicatedStorage.Remotes.Surface:FireServer("up") return 1')
print("escape:", C1("local p=game.Players.LocalPlayer local t=os.clock() while os.clock()-t<110 and not p:GetAttribute('DevDeepCard') do task.wait(0.5) end "
      "return 'deep '..tostring(p:GetAttribute('DevDeepEsc'))..' | card '..tostring(p:GetAttribute('DevDeepCard'))..' | streak after '..tostring(p:GetAttribute('DeepStreak'))"))
N.shot("deep_escape_card")
print(subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("errs.py"))], capture_output=True, text=True).stdout.lower().strip())
N.play(False)
