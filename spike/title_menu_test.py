"""Title menu test (2026-11-28, vault Briefs/Title Menu After Loading Screen, gate 1): Play WITHOUT DevSkipTitleMenu (NIGHT_TITLE=1),
stills of (a) the loading logo's SYNCED moment, (b) the live 3D title, (c) PLAY hovered and WHAT'S NEW, (d) 0.5 s into the PLAY
sweep, (e) settled; then asserts: no TitleBlur or TitleLift left, the HUD guis back on, the camera handed back, walking allowed.
    NIGHT_SERIAL=1 python spike/title_menu_test.py <tag>      (Studio in Edit mode)   stills: captures/night/<tag>_<a..e>.png"""
import os, pathlib, sys, time
os.environ["NIGHT_TITLE"] = "1"
here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here))
import night as N
tag = sys.argv[1] if len(sys.argv) > 1 else "title"
def C(code): return (N.lua(code, "Client").splitlines() or ["?"])[-1]
ST = "return tostring(game.Players.LocalPlayer:GetAttribute('TitleState'))"
N.play(False); N.restore()
N.run("start_stop_play", {"is_start": True})
t0 = time.time()
a = None
while time.time() - t0 < 40:  # the loading logo, then SYNCED as the title takes over
    s = C(ST)
    if s in ("open", "skipped"):
        a = N.shot(f"{tag}_a_synced"); break
    time.sleep(0.4)
print("state:", C(ST), "after", round(time.time() - t0), "s", a)
time.sleep(2.0)
print("b", N.shot(f"{tag}_b_title"))
C("game.Players.LocalPlayer:SetAttribute('DevTitlePanel','WHAT\\'S NEW') game.Players.LocalPlayer:SetAttribute('DevTitleHover','PLAY') return 1")
time.sleep(0.5)
print("c", N.shot(f"{tag}_c_hover"))
C("game.Players.LocalPlayer:SetAttribute('DevTitlePlay',true) return 1")
time.sleep(0.25)
print("d", N.shot(f"{tag}_d_sweep"), C(ST))
time.sleep(1.6)
print("e", N.shot(f"{tag}_e_settled"))
check = C("return tostring(game.Players.LocalPlayer:GetAttribute('TitleCheck'))..' state='..tostring(game.Players.LocalPlayer:GetAttribute('TitleState'))..' blurs='..#(function() local t={} for _,e in game.Lighting:GetChildren() do if e:IsA('BlurEffect') and e.Size>0.5 then table.insert(t,e.Name) end end return t end)()")
print("check:", check)
ok = "blur=false" in check and "lift=false" in check and "state=done" in check and "walk=0" not in check
print("PASS" if ok else "FAIL")
N.play(False)
