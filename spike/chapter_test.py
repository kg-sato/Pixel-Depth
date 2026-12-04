"""Finish Pass (2026-12-04): World 1 ends at the Kiln Golem. Checks the CHAPTER ONE COMPLETE card (Shared.ChapterEnd, Studio hook
DevChapterEnd), that its CONTINUE closes it, that the Codex counts only findable ore (C.OPEN_LAYERS) and that every pickaxe recipe
asks only for ore the built caves give.
    python spike/chapter_test.py"""
import pathlib, subprocess, sys, time
import night as N
S1 = lambda code: (N.lua(code, "Server").splitlines() or ["?"])[-1]
C1 = lambda code: (N.lua(code, "Client").splitlines() or ["?"])[-1]
N.play(True); time.sleep(6)
N.key("Q"); time.sleep(30)
print("economy:", S1("local C=require(game.ReplicatedStorage.Shared.Config) local bad=0 for i,need in C.PICK_ORE do for k in need do if tonumber(string.match(k,'^(%d+)'))>C.OPEN_LAYERS then bad+=1 end end end "
                    "local up=0 for i=2,#C.PICKS do if C.PICKS[i].cost<=C.PICKS[i-1].cost then up+=1 end end "
                    "return 'codex total '..C.codexTotal()..' | recipes past the open layers '..bad..' | prices not rising '..up..' | silver wing '..C.PICKS[#C.PICKS].cost"))
print("card:", C1("local p=game.Players.LocalPlayer p:SetAttribute('DevChapterEnd',true) local t=os.clock() local g repeat task.wait(0.2) g=p.PlayerGui:FindFirstChild('ChapterEnd') until g or os.clock()-t>10 "
                  "if not g then return 'no card' end task.wait(0.6) local words={} for _,d in g:GetDescendants() do if d:IsA('TextLabel') then table.insert(words,d.Text) end end "
                  "return #words..' labels | '..table.concat(words,' / ')"))
N.shot("chapter_card")
path = C1("local g=game.Players.LocalPlayer.PlayerGui:FindFirstChild('ChapterEnd') local b=g and g:FindFirstChild('Continue',true) return b and b:GetFullName() or 'none'")
if path != "none": N.run("user_mouse_input", {"actions": [{"action": "mouseButtonClick", "mouse_button": "left", "instance_path": path}], "datamodel_type": "Client"}); time.sleep(1.2)
print("continue:", path, "| closed", C1("return tostring(game.Players.LocalPlayer.PlayerGui:FindFirstChild('ChapterEnd')==nil)"))
print(subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("errs.py"))], capture_output=True, text=True).stdout.lower().strip())
N.play(False)
