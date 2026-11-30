-- Trophies (ReplicatedStorage.Shared.Trophies), started by PixelClient. Next Systems Plan, phase E: "trophy cases in town for
-- beaten bosses and Secret pets" (vault Briefs/Trophy Cases (2026-11-14)). Four glass cases stand against the Trophy House's
-- front wall (HubBuilder builds them, each with the attribute Trophy = a key of Config.TROPHIES). What is IN a case is each
-- player's own: the server says which trophies this player has (player attribute Trophies, keys joined by commas) and this
-- module fills the cases on this player's screen: a small voxel figure that turns slowly and the name on the plaque, or a
-- dark block and how to earn it. Display only.
-- Director's Canvas pass 4 (2026-11-29): a newly earned trophy gets an inspect cut (2.8 s, marks trophyFly, trophyGlow,
-- trophyBack) when its case is within 220 studs: "To the case" (a Bezier flight to the glass, the field of view 70 -> 50),
-- "It is yours" (a slow push in, the figure spins up under a warm light, the depth of field locked on it), "Back" (the view
-- eases home). The HUD steps out for it. Studio test hook: player attribute DevTrophyCut = a trophy key.
local RunService = game:GetService("RunService")
local M = {}

function M.start(E)
	local plr, C = E.plr, E.C
	local folder = Instance.new("Folder")
	folder.Name = "TrophyFX"
	folder.Parent = workspace
	local spin = {}
	local function bit(m, size, cf, color, mat, tr)
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color, p.Material, p.Transparency, p.Anchored = size, cf, color, mat or Enum.Material.SmoothPlastic, tr or 0, true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = m
		return p
	end
	-- the figures, about one stud tall, built round `o` (the middle of the case, facing out)
	local FIG = {}
	function FIG.gate1(m, o) -- the Root Warden: basalt with turquoise crystal spikes
		local body = bit(m, Vector3.new(0.7, 0.8, 0.6), o * CFrame.new(0, -0.15, 0), Color3.fromRGB(84, 74, 108), Enum.Material.Slate) -- (46, 40, 60) read as a black cube in its case
		bit(m, Vector3.new(0.5, 0.16, 0.1), o * CFrame.new(0, 0.05, -0.33), Color3.fromRGB(28, 24, 38))
		for _, x in { -0.15, 0.15 } do bit(m, Vector3.new(0.1, 0.1, 0.06), o * CFrame.new(x, 0.05, -0.37), Color3.fromRGB(64, 224, 208), Enum.Material.Neon) end
		for _, s in { { -0.25, 0.42, 0.5, 14 }, { 0.05, 0.5, 0.66, -6 }, { 0.28, 0.4, 0.44, -18 } } do
			bit(m, Vector3.new(0.16, s[3], 0.16), o * CFrame.new(s[1], s[2], 0.05) * CFrame.Angles(0, 0.6, math.rad(s[4])), Color3.fromRGB(64, 224, 208), Enum.Material.Glass, 0.2)
		end
		return body
	end
	function FIG.gate2(m, o) -- the Kiln Golem: fired clay with a glowing kiln mouth
		local body = bit(m, Vector3.new(0.8, 0.6, 0.6), o * CFrame.new(0, -0.25, 0), Color3.fromRGB(196, 108, 70))
		bit(m, Vector3.new(0.46, 0.4, 0.46), o * CFrame.new(0, 0.26, 0), Color3.fromRGB(214, 128, 84))
		bit(m, Vector3.new(0.36, 0.2, 0.06), o * CFrame.new(0, -0.25, -0.32), Color3.fromRGB(255, 150, 50), Enum.Material.Neon)
		for _, x in { -0.1, 0.1 } do bit(m, Vector3.new(0.08, 0.08, 0.06), o * CFrame.new(x, 0.3, -0.25), Color3.fromRGB(255, 200, 90), Enum.Material.Neon) end
		for _, x in { -0.52, 0.52 } do bit(m, Vector3.new(0.24, 0.5, 0.3), o * CFrame.new(x, -0.2, 0), Color3.fromRGB(170, 90, 60)) end
		return body
	end
	local function pet(name)
		return function(m, o) -- a pet in its own two colours (Config.PETS)
			local p = C.PETS[name]
			local c1, c2 = p and p[5] or Color3.new(1, 1, 1), p and p[6] or Color3.new(1, 1, 0.6)
			local body = bit(m, Vector3.new(0.6, 0.45, 0.8), o * CFrame.new(0, -0.3, 0.05), c1)
			bit(m, Vector3.new(0.46, 0.42, 0.42), o * CFrame.new(0, 0.1, -0.3), c1)
			for _, x in { -0.16, 0.16 } do
				bit(m, Vector3.new(0.12, 0.2, 0.1), o * CFrame.new(x, 0.4, -0.25), c2)
				bit(m, Vector3.new(0.08, 0.1, 0.05), o * CFrame.new(x * 0.8, 0.14, -0.53), Color3.fromRGB(30, 22, 44))
			end
			bit(m, Vector3.new(0.14, 0.14, 0.5), o * CFrame.new(0, -0.1, 0.6) * CFrame.Angles(0.6, 0, 0), c2, Enum.Material.Neon)
			return body
		end
	end
	FIG.Ouro, FIG.Ninering = pet("Ouro"), pet("Ninering")

	local function cases()
		local out = {}
		local house = workspace:FindFirstChild("Hub") and workspace.Hub:FindFirstChild("TrophyHouse")
		for _, d in house and house:GetChildren() or {} do
			if d.Name == "TrophyGlass" and d:GetAttribute("Trophy") then out[d:GetAttribute("Trophy")] = d end
		end
		return out, house
	end
	local devShow = {} -- Studio only: DevTrophyCut shows its figure as earned (an unearned case holds a dark rock: the test cut framed a black cube)
	local function fill()
		folder:ClearAllChildren()
		table.clear(spin)
		local have = table.clone(devShow)
		for key in string.gmatch(plr:GetAttribute("Trophies") or "", "[^,]+") do have[key] = true end
		local glass, house = cases()
		for _, t in C.TROPHIES do
			local g = glass[t[1]]
			if g then
				local m = Instance.new("Model")
				m.Name = t[1]
				local o = g.CFrame * CFrame.Angles(0, math.pi, 0) -- the case's front is its +z face, a figure's front is -z
				if have[t[1]] and FIG[t[1]] then
					m.PrimaryPart = FIG[t[1]](m, o)
					m:SetAttribute("Earned", true)
					table.insert(spin, { m, g.CFrame, #spin * 1.7, #spin * 1.7 })
				else
					m.PrimaryPart = bit(m, Vector3.new(0.5, 0.5, 0.5), o * CFrame.new(0, -0.35, 0) * CFrame.Angles(0.3, 0.7, 0.2), Color3.fromRGB(44, 36, 62), Enum.Material.Slate)
				end
				m.Parent = folder
				local plaque
				for _, d in house:GetChildren() do
					if d.Name == "TrophyPlaque" and d:GetAttribute("Trophy") == t[1] then plaque = d end
				end
				local line = plaque and plaque:FindFirstChild("Line", true)
				if line then
					line.Text = have[t[1]] and t[2] or ("???\n" .. t[3])
					line.TextColor3 = have[t[1]] and Color3.fromRGB(255, 214, 107) or Color3.fromRGB(200, 190, 225)
				end
			end
		end
	end
	local Cine
	do local ok, m = pcall(function() return require(script.Parent:WaitForChild("Cine", 3)) end) if ok then Cine = m end end
	local boost, cutting = {}, false
	local function busyElsewhere() -- another cut owns the camera (the hatch that just earned it, the forge, the title, a modal)
		return (Cine and Cine.active()) or (plr:GetAttribute("CineLive") or 0) > 0 or plr:GetAttribute("TitleOpen") or not E.gui.Enabled
			or (E.vmHook and E.vmHook.modalOpen) -- (not the camera type: the town camera is scripted all the time)
	end
	local function inspect(key)
		if cutting then return end
		cutting = true
		local t0w = os.clock()
		while busyElsewhere() and os.clock() - t0w < 40 do task.wait(0.25) end -- a hatch earns the Ouro / Ninering trophy: wait for its scene to end (code review)
		task.wait(0.4)
		local m = folder:FindFirstChild(key)
		local g = cases()[key]
		local h = E.hrp and E.hrp()
		if busyElsewhere() or not (Cine and m and m.PrimaryPart and g and h) or (h.Position - g.Position).Magnitude > 220 then cutting = false return end
		local cam = workspace.CurrentCamera
		local start, fov0, t0, beat = cam.CFrame, cam.FieldOfView, os.clock(), 0
		local fig = m.PrimaryPart.Position
		local front = g.CFrame.ZVector
		local key = Instance.new("Attachment") -- a key light in front of the figure (inside its body the light left the basalt Warden black: p4r sheet)
		key.Parent = m.PrimaryPart
		key.WorldPosition = fig + front * 1.1 + Vector3.new(0, 1.1, 0) -- high, so it rakes the figure and not the cream cap (0.7 blew the cap to white: Gemini p6)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Parent = Color3.fromRGB(255, 214, 140), 6, 0, key
		local focus = Cine.focus(function() return m.PrimaryPart and m.PrimaryPart.Position or fig end, { far = 0.4 })
		local guiOn = E.gui.Enabled
		E.gui.Enabled = false
		boost[m] = true
		RunService:BindToRenderStep("TrophyCut", Enum.RenderPriority.Camera.Value + 60, function()
			local t = os.clock() - t0
			local b = (t < 1.0 and 1) or (t < 2.2 and 2) or 3
			if b ~= beat then beat = b Cine.mark(({ "trophyFly", "trophyGlow", "trophyBack" })[b]) if b == 2 then boost[m] = "face" end end
			local near = fig + CFrame.Angles(0, -0.3, 0):VectorToWorldSpace(front) * 3 + Vector3.new(0, 0.5, 0)
			local close = fig + CFrame.Angles(0, 0.12, 0):VectorToWorldSpace(front) * 1.9 + Vector3.new(0, 0.25, 0) -- close and turning: wider, the next case's neon gem blew out the corner
			if b == 1 then
				local u = Cine.inOut(t / 1.0)
				local pos = Cine.bezier(start.Position, start.Position + Vector3.new(0, 4, 0), near + front * 3 + Vector3.new(0, 3, 0), near, u)
				cam.CFrame = CFrame.new(pos) * start.Rotation:Lerp(CFrame.lookAt(near, fig + Vector3.new(0, 0.18, 0)).Rotation, u)
				cam.FieldOfView = fov0 + (38 - fov0) * u -- tight: at 50 the next case's neon gem blew out the frame's corner (p4q sheet)
			elseif b == 2 then
				local u = Cine.smooth((t - 1.0) / 1.2)
				local dir = CFrame.Angles(0, -0.3 + 0.42 * u, 0):VectorToWorldSpace(front)
				cam.CFrame = CFrame.lookAt(fig + dir * (3 + (1.9 - 3) * u) + Vector3.new(0, 0.5 - 0.25 * u, 0), fig + Vector3.new(0, 0.18, 0)) -- a little above its middle: the crystal spikes touched the top edge (Gemini p6)
				cam.FieldOfView = 38
				light.Brightness = 1.0 * math.sin(u * math.pi) + 0.35 -- 3 burned the case's top to white (Gemini p4m)
			else
				local u = Cine.smooth((t - 2.2) / 0.6)
				cam.CFrame = CFrame.lookAt(close, fig + Vector3.new(0, 0.18, 0)):Lerp(start, u)
				cam.FieldOfView = 38 + (fov0 - 38) * u
				light.Brightness = 0.5 * (1 - u)
			end
			if t >= 2.8 then
				RunService:UnbindFromRenderStep("TrophyCut")
				focus.stop()
				key:Destroy()
				boost[m] = nil
				cam.FieldOfView = fov0
				E.gui.Enabled = guiOn
				cutting = false
			end
		end)
	end
	local prevHave
	local function fillAndCut()
		local had = prevHave
		fill()
		if plr:GetAttribute("Trophies") == nil then return end -- the profile has not loaded: its first value is not "newly earned" (code review)
		prevHave = {}
		for key in string.gmatch(plr:GetAttribute("Trophies") or "", "[^,]+") do prevHave[key] = true end
		if had then for key in prevHave do if not had[key] then task.spawn(inspect, key) break end end end
	end
	plr:GetAttributeChangedSignal("Trophies"):Connect(fillAndCut)
	if RunService:IsStudio() then
		plr:GetAttributeChangedSignal("DevTrophyCut"):Connect(function()
			local k = plr:GetAttribute("DevTrophyCut")
			if k then plr:SetAttribute("DevTrophyCut", nil) devShow[k] = true fill() inspect(k) end
		end)
	end
	task.spawn(function() -- the town may still be building when this starts
		for _ = 1, 60 do
			local c = cases()
			if next(c) then break end
			task.wait(1)
		end
		fillAndCut()
	end)
	local lastHB = os.clock()
	RunService.Heartbeat:Connect(function() -- earned figures turn slowly and bob a little (fast while their inspect cut shows, then face the lens)
		local now = os.clock()
		local dt = math.min(now - lastHB, 0.1)
		lastHB = now
		for _, s in spin do
			if s[1].PrimaryPart then
				local b = boost[s[1]]
				if b == "face" then -- ease to the nearest turn where it faces out of its case (pi: built facing the case's front)
					local d = (math.pi - s[4] + math.pi) % (2 * math.pi) - math.pi
					s[4] += d * (1 - math.exp(-dt * 5))
				else
					s[4] += dt * (b and 2.5 or 0.5) -- an angle kept, not time x rate: switching speed snapped the figure round (p4s sheet)
				end
				s[1]:PivotTo(s[2] * CFrame.new(0, math.sin(now * 1.4 + s[3]) * 0.05, 0) * CFrame.Angles(0, s[4], 0) * CFrame.new(0, -0.15, 0))
			end
		end
	end)
end

return M
