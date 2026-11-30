-- Animation doctor fixtures (Client, Play). spike/anim_doctor.py selftest builds these, lets them run, and watches only them
-- (_G.ANIM_ROOTS = { "DocAnimFixture", "DocAnimUI" }): every moving part, rig or widget that MUST be flagged carries
-- DocExpect = "rule"; the rest must pass. Correct motion that looks suspicious: a smooth orbit, an idle bob, a part that rests
-- and is set somewhere new (a reset, not a pop), a walking rig whose limb swings, eased tweens (Out, InOut), a marquee that never
-- stops, a pulsing size. Parts move on Heartbeat and widgets on RenderStepped, the frame events the doctor samples them on.
-- _G.DOC_ANIM_CLEAN = true stops and removes them.
local RunService = game:GetService("RunService")
local TS = game:GetService("TweenService")
local pg = game.Players.LocalPlayer:WaitForChild("PlayerGui")
_G.DocAnimRun = false
for _, c in _G.DocAnimConns or {} do c:Disconnect() end
_G.DocAnimConns = {}
for _, n in { "DocAnimFixture" } do local o = workspace:FindFirstChild(n) if o then o:Destroy() end end
for _, n in { "DocAnimUI", "DocHUD" } do local o = pg:FindFirstChild(n) if o then o:Destroy() end end
pcall(function() RunService:UnbindFromRenderStep("DocAnimCam") end)
local lp = game.Players.LocalPlayer
if _G.DOC_ANIM_CLEAN then lp:SetAttribute("CineMarkAt", nil) lp:SetAttribute("CineLive", 0) return "cleaned" end
local PHASE = _G.DOC_ANIM_PHASE or "main" -- main: parts, rigs, widgets; camLin, camEased, camFrozen, camLens: one camera case each
_G.DocAnimRun = true
local run = function() return _G.DocAnimRun end
local function beat(fn) table.insert(_G.DocAnimConns, RunService.Heartbeat:Connect(fn)) end

local O = Vector3.new(9000, 600, 9000)
local root = Instance.new("Folder")
root.Name = "DocAnimFixture"
root.Parent = workspace
local function part(name, at, expect, parent)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery, p.Position = name, Vector3.new(1, 1, 1), true, false, false, at
	if expect then p:SetAttribute("DocExpect", expect) end
	p.Parent = parent or root
	return p
end
local clock = os.clock()
local function T() return os.clock() - clock end

if PHASE ~= "main" then
	-- the camera cases: a fake cinematic (Shared.Cine.mark's clock re-set every half second) over a scripted camera
	local A, B = O + Vector3.new(0, 8, -40), O + Vector3.new(30, 8, -40)
	local look = O + Vector3.new(15, 0, 0)
	if PHASE == "camLens" then
		local rock = part("LensRock", O + Vector3.new(0, 8, -40))
		rock.Size, rock.CanQuery = Vector3.new(6, 6, 6), true
	end
	if PHASE == "camEased" then -- the HUD during that cinematic: chrome left on, chrome hidden, a live prompt, a switched-off prompt
		local hud = Instance.new("ScreenGui")
		hud.Name, hud.ResetOnSpawn = "DocHUD", false
		hud:SetAttribute("HudChrome", true)
		local on = Instance.new("Frame")
		on.Name, on.Size, on.Position, on.BackgroundColor3 = "LeakChrome", UDim2.fromOffset(120, 40), UDim2.fromOffset(40, 200), Color3.fromRGB(200, 120, 90)
		on:SetAttribute("DocExpectLeak", "hudleak")
		on.Parent = hud
		local off = Instance.new("Frame")
		off.Name, off.Size, off.Position, off.Visible = "HiddenChrome", UDim2.fromOffset(120, 40), UDim2.fromOffset(40, 260), false
		off.Parent = hud
		local modal = Instance.new("Frame")
		modal.Name, modal.Size, modal.Position = "CutscenePanel", UDim2.fromOffset(200, 60), UDim2.fromOffset(300, 200)
		modal:SetAttribute("Modal", true) -- the cinematic's own panel
		modal.Parent = hud
		hud.Parent = pg
		local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		local base = hrp and hrp.Position or O
		local a1 = part("PromptLive", base + Vector3.new(0, 1, -5))
		local pp = Instance.new("ProximityPrompt") pp.Name, pp.ActionText, pp.MaxActivationDistance = "LivePrompt", "Talk", 12 pp.Parent = a1
		pp:SetAttribute("DocExpectLeak", "hudleak")
		local a2 = part("PromptOff", base + Vector3.new(2, 1, -5))
		local p2 = Instance.new("ProximityPrompt") p2.Name, p2.ActionText, p2.Enabled = "OffPrompt", "Talk", false p2.Parent = a2
		A, B, look = base + Vector3.new(-8, 6, 10), base + Vector3.new(8, 6, 10), base + Vector3.new(0, 1, -5)
	end
	local t0c = os.clock()
	local lastMark = -1
	local cam = workspace.CurrentCamera
	RunService:BindToRenderStep("DocAnimCam", 2001, function()
		if not run() then return end
		local t = os.clock() - t0c
		if t - lastMark > 0.5 then lastMark = t lp:SetAttribute("CineMarkAt", workspace:GetServerTimeNow()) lp:SetAttribute("CineLive", 1) end -- a fake live focus
		cam.CameraType = Enum.CameraType.Scriptable
		local u = (t % 2.2) / 1.1 -- a move each way, then a rest at each end
		local a = u <= 1 and u or 2 - u
		a = math.clamp(a * 1.25 - 0.125, 0, 1) -- short rests at the ends
		local pos
		if PHASE == "camLin" then pos = A:Lerp(B, a)
		elseif PHASE == "camFrozen" then pos = A
		elseif PHASE == "camLens" then pos = A + Vector3.new(math.sin(t * 2) * 0.5, 0, 0)
		else local e = a * a * (3 - 2 * a) pos = A:Lerp(B, e) end -- eased: smoothstep
		cam.CFrame = CFrame.lookAt(pos, look)
	end)
	return "fixtures running: camera case " .. PHASE
end
-- 3D
local smooth = part("Smooth", O)
local popper = part("Popper", O + Vector3.new(20, 0, 0), "pop")
local buzz = part("Buzz", O + Vector3.new(40, 0, 0), "jitter")
local bob = part("Bob", O + Vector3.new(60, 0, 0))
local hitch = part("Hitch", O + Vector3.new(80, 0, 0), "stutter")
local rest = part("Rest", O + Vector3.new(100, 0, 0))
local drawnP = part("Drawn", O + Vector3.new(170, 0, 0)) -- moved on RenderStepped, which Studio draws slower than it steps
table.insert(_G.DocAnimConns, RunService.RenderStepped:Connect(function()
	local t = T()
	drawnP.Position = O + Vector3.new(170 + math.cos(t * 2) * 3, 0, math.sin(t * 2) * 3)
end))
local frame, hAng = 0, 0
beat(function()
	local t = T()
	frame += 1
	smooth.Position = O + Vector3.new(math.cos(t * 2) * 3, 0, math.sin(t * 2) * 3)
	popper.Position = O + Vector3.new(20 + math.cos(t * 1.5) * 4 + (math.floor(t) % 2) * 2.5, 0, math.sin(t * 1.5) * 4)
	buzz.Position = O + Vector3.new(40 + (frame % 2 == 0 and 0.15 or -0.15), 0, 0)
	bob.Position = O + Vector3.new(60, math.sin(t * math.pi * 2 * 0.8) * 0.5, 0)
	if frame % 30 >= 2 then hAng += 1.5 / 60 end -- holds two frames in every thirty, then goes on from where it stood
	hitch.Position = O + Vector3.new(80 + math.cos(hAng) * 4, 0, math.sin(hAng) * 4)
	rest.Position = O + Vector3.new(100 + (math.floor(t / 0.4) % 2) * 3, 0, 0) -- still, set aside, still: a reset
end)
local function rig(name, x, swing, expect)
	local m = Instance.new("Model")
	m.Name = name
	local r = part("Root", O + Vector3.new(x, 0, 0), nil, m)
	local limb = part("Limb", O + Vector3.new(x, -1.5, 0), nil, m)
	limb.Size = Vector3.new(0.4, 1.6, 0.4)
	m.PrimaryPart = r
	Instance.new("AnimationController", m)
	if expect then m:SetAttribute("DocExpect", expect) end
	m.Parent = root
	beat(function()
		local t = T()
		r.CFrame = CFrame.new(O + Vector3.new(x + math.cos(t * 0.8) * 4, 0, math.sin(t * 0.8) * 4)) -- 3.2 studs a second
		limb.CFrame = r.CFrame * CFrame.new(0, -0.8, 0) * CFrame.Angles(swing and math.sin(t * 6) * 0.5 or 0, 0, 0) * CFrame.new(0, -0.8, 0)
	end)
end
rig("Slider", 130, false, "slide")
rig("Walker", 150, true)

-- v2: articulated voxel-style rigs (DocRig): bones, parents and joints by attribute, posed every frame like Shared.PetVoxels
local function vrig(name, x)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("DocRig", true)
	m.Parent = root
	local at = O + Vector3.new(x, 0, 30)
	local body = part("Body", at, nil, m)
	body.Size = Vector3.new(2, 2, 2)
	body:SetAttribute("DocBone", "Body")
	return m, body, at
end
local function bone(m, name, parentName, size, cf, pivot, grp, expect)
	local p = part(name, cf.Position, nil, m)
	p.Size, p.CFrame = size, cf
	p:SetAttribute("DocBone", name) p:SetAttribute("DocParent", parentName) p:SetAttribute("DocPivot", pivot)
	if grp then p:SetAttribute("DocGroup", grp) end
	if expect then p:SetAttribute("DocExpectRig", expect) end
	return p
end
do -- RigGood: an arm swinging 40 degrees about its shoulder, the joint inside both the arm and the body (correct)
	local m, body, at = vrig("RigGood", 0)
	local P = at + Vector3.new(1.0, 0.9, 0)
	local arm = bone(m, "Arm", "Body", Vector3.new(0.6, 2.2, 0.6), CFrame.new(P - Vector3.new(0, 1, 0)), P, "arm")
	beat(function() arm.CFrame = CFrame.new(P) * CFrame.Angles(0, 0, math.sin(T() * 3) * math.rad(40)) * CFrame.new(0, -1, 0) end)
end
do -- RigDetach: a tail drifting 0.6 studs off its body; RigNear: 0.08 (under the rule)
	for _, c in { { "RigDetach", 20, 0.6, "detached,pivotdrift", 0 }, { "RigNear", 40, 0.08, nil, 20 } } do -- RigNear also wags 20 degrees about its joint (a correct move)
		local m, body, at = vrig(c[1], c[2])
		local P = at + Vector3.new(0, 0, 1)
		local tail = bone(m, "Tail", "Body", Vector3.new(0.5, 0.5, 1.6), CFrame.new(P + Vector3.new(0, 0, 0.8)), P, "tail", c[4])
		beat(function() local g = (0.5 + 0.5 * math.sin(T() * 4)) * c[3] tail.CFrame = CFrame.new(P + Vector3.new(0, 0, g)) * CFrame.Angles(0, math.sin(T() * 5) * math.rad(c[5]), 0) * CFrame.new(0, 0, 0.8) end)
	end
end
do -- RigOrbit: an arm turning about its own middle, not its declared shoulder: the joint drifts, the arm stays touching
	local m, body, at = vrig("RigOrbit", 60)
	local P = at + Vector3.new(1.3, 0.9, 0)
	local mid = at + Vector3.new(1.3, -0.1, 0)
	local arm = bone(m, "Arm", "Body", Vector3.new(0.6, 2, 0.6), CFrame.new(mid), P, "arm", "pivotdrift") -- the arm stays touching
	beat(function() arm.CFrame = CFrame.new(mid) * CFrame.Angles(0, 0, math.sin(T() * 3) * math.rad(30)) end)
end
do -- RigClip: a leg on a hip, swung 90 degrees into the body; RigSwing: 25 degrees (under the rule)
	for _, c in { { "RigClip", 80, 90, "meshclip" }, { "RigSwing", 100, 25, nil } } do
		local m, body, at = vrig(c[1], c[2])
		bone(m, "Hip", "Body", Vector3.new(0.6, 0.6, 0.6), CFrame.new(at + Vector3.new(1.3, 0, 0)), at + Vector3.new(1, 0, 0), nil, nil)
		local P = at + Vector3.new(1.3, -0.3, 0)
		local leg = bone(m, "Leg", "Hip", Vector3.new(0.6, 2, 0.6), CFrame.new(P - Vector3.new(0, 1, 0)), P, "leg", c[4])
		beat(function() leg.CFrame = CFrame.new(P) * CFrame.Angles(0, 0, -(0.5 + 0.5 * math.sin(T() * 3)) * math.rad(c[3])) * CFrame.new(0, -1, 0) end)
	end
end
do -- rotpop: a turning part that snaps 90 degrees once a second; Spinner: a steady fast spin (20 degrees a frame)
	local snapper = part("Snapper", O + Vector3.new(0, 0, 60), "rotpop")
	local spinner = part("Spinner", O + Vector3.new(20, 0, 60))
	local turned, last = 0, 0
	beat(function()
		local t = T()
		turned += math.rad(2)
		if math.floor(t) ~= last then last = math.floor(t) turned += math.rad(90) end
		snapper.CFrame = CFrame.new(snapper.Position) * CFrame.Angles(0, turned, 0)
		spinner.CFrame = CFrame.new(spinner.Position) * CFrame.Angles(0, t * math.rad(20) * 60, 0)
	end)
end

-- UI
local gui = Instance.new("ScreenGui")
gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "DocAnimUI", true, 998, false
local lane = 0
local function box(name, expect)
	local f = Instance.new("Frame")
	f.Name, f.Size, f.Position, f.BackgroundColor3, f.BorderSizePixel = name, UDim2.fromOffset(40, 40), UDim2.fromOffset(100, 60 + lane * 50), Color3.fromRGB(120, 140, 220), 0
	if expect then f:SetAttribute("DocExpect", expect) end
	f.Parent = gui
	lane += 1
	return f
end
local function pingpong(f, secs, style, dir, pause)
	local y = f.Position.Y.Offset
	task.spawn(function()
		local right = true
		while run() and f.Parent do
			local tw = TS:Create(f, TweenInfo.new(secs, style, dir), { Position = UDim2.fromOffset(right and 300 or 100, y) })
			tw:Play()
			tw.Completed:Wait()
			right = not right
			task.wait(pause)
		end
	end)
end
pingpong(box("Eased"), 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0.4)
pingpong(box("Robot", "linear"), 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0.4)
pingpong(box("Drag", "slow"), 1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0.3)
pingpong(box("StopHard", "hardstop"), 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0.4)
pingpong(box("InOut"), 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0.4)
pingpong(box("Snappy"), 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0.5) -- fast and eased: a few big steps, not a pop
local shiver, glide, pulse, jump = box("Shiver", "jitter"), box("Glide"), box("Pulse"), box("Jump", "pop")
local uf = 0
table.insert(_G.DocAnimConns, RunService.RenderStepped:Connect(function() -- widgets move when frames are drawn
	local t = T()
	uf += 1
	shiver.Position = UDim2.fromOffset(200 + (uf % 2 == 0 and 2 or -2), shiver.Position.Y.Offset)
	glide.Position = UDim2.fromOffset(100 + t * 40, glide.Position.Y.Offset) -- a marquee: never rests, one speed
	local s = 40 + math.sin(t * 4) * 8
	pulse.Size = UDim2.fromOffset(s, s)
	jump.Position = UDim2.fromOffset(100 + t * 50 + (math.floor(t) % 2) * 40, jump.Position.Y.Offset)
end))
gui.Parent = pg
return "fixtures running: 9 parts, 2 rigs, 10 widgets"
