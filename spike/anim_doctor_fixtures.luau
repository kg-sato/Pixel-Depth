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
do local o = pg:FindFirstChild("DocAnimUI") if o then o:Destroy() end end
if _G.DOC_ANIM_CLEAN then return "cleaned" end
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
