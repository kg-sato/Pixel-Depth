-- CaveWeather (ReplicatedStorage.Shared.CaveWeather), started by PixelClient: the look and sound of the two cave events that
-- ServerScriptService.CaveEvents runs (the user's overnight directive, 2026-11-10).
--   * Roots Stirring: while workspace.RootsStirAt is ahead, a ribbon at the bottom centre carries the warning with a
--     countdown (the top centre holds the step card and prompt bubbles), the ground rumbles and the view trembles harder as the time comes. Fx "rootsSweep": the roots
--     carried us to Camp 1: a root-brown wipe and one line.
--   Director's Canvas pass 4 (2026-11-29), marks rootsCreep, rootsSurge, rootsHome:
--     "Roots creep": with each rumble a root tendril grows out of a nearby wall (a ray from the camera finds it), eight
--     segments climbing the rock, up to six at once; the caves' lanterns near you flicker harder as the time runs out.
--     "Roots surge" (0.55 s): on the sweep a wall of root spikes rushes at the lens from the dark, a shake, then the wipe.
--     "Carried home": the wipe fades on the camp. The tendrils pull back into the rock when the warning ends.
--   * Spore storm: while workspace.SporeStorm is ahead and we are in the caves, the air turns turquoise and hazy, glowing
--     spores drift past, and every deposit glints twice as bright. One line when it starts and one when it ends.
local M = {}

function M.start(E)
	local Lighting, RunService = game:GetService("Lighting"), game:GetService("RunService")
	local plr, hook, tween, sfx, new = E.plr, E.vmHook, E.tween, E.sfx, E.new
	local BASE = E.C.CAVE_LIGHT.Atmosphere
	local TEAL = Color3.fromRGB(72, 214, 196)
	local calm = false
	pcall(function() calm = game:GetService("GuiService").ReducedMotionEnabled end)

	-- spores: one emitter on a block that rides with the camera
	local box = new("Part", workspace:FindFirstChild("ClientFX") or workspace, { Name = "SporeBox", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(60, 24, 60) })
	local spores = new("ParticleEmitter", box, {
		Rate = 0, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.6, 2), SpreadAngle = Vector2.new(180, 180), Color = ColorSequence.new(TEAL),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		LightEmission = 0.6, Shape = Enum.ParticleEmitterShape.Box, Acceleration = Vector3.new(0.4, 0.15, 0.2),
		Texture = "rbxasset://textures/particles/smoke_main.dds",
	})
	local wipe = new("Frame", E.top, { Name = "RootsWipe", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(22, 12, 8), BackgroundTransparency = 1, Visible = false, ZIndex = 55 })

	local ribbon = new("Frame", E.gui, { Size = E.S(560, 42), Position = E.S(640, 436), AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(36, 18, 54), BorderSizePixel = 0 }) -- 2026-11-18: obsidian amethyst with a pulsing rose rim (Gemini UI round 1: the hot magenta slab fought the cave light); was warning red (Gemini, 2026-11-10: a pale pink pill had no urgency) -- 436 (was 462): its bottom touched the toast lane and the two bars stacked (Orchestrator round 3)
	E.fit(ribbon, 560, 42)
	new("UICorner", ribbon, { CornerRadius = UDim.new(0.5, 0) })
	local rstroke = new("UIStroke", ribbon, { Color = Color3.fromRGB(255, 107, 151), Thickness = 2.5 })
	new("UIGradient", ribbon, { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 235, 255), Color3.fromRGB(150, 125, 175)) }) -- multiplies the fill: lit top, deeper bottom
	game:GetService("TweenService"):Create(rstroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.55, Thickness = 1.5 }):Play() -- the urgency now pulses in the rim
	ribbon.Name, ribbon.Visible = "RootsRibbon", false
	local ribbonText = E.text(ribbon, "", UDim2.fromScale(0.84, 0.56), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Color3.fromRGB(255, 214, 140), 700) -- inside the round ends: the countdown touched the rim (Gemini round 1)
	local cc = new("ColorCorrectionEffect", Lighting, { Name = "SporeTint", TintColor = Color3.new(1, 1, 1) })
	local storm, glints, nextRumble, lastLeft = false, {}, 0, nil
	local Cine
	do local ok, m = pcall(function() return require(script.Parent:WaitForChild("Cine", 3)) end) if ok then Cine = m end end
	local ROOT, ROOT2 = Color3.fromRGB(150, 104, 70), Color3.fromRGB(196, 140, 86) -- lighter than the rock: dark roots read as faint wisps in the caves (p4g sheet)
	local tendrils, lamps, creeping = {}, nil, false
	local tf = Instance.new("Folder")
	tf.Name, tf.Parent = "RootTendrils", workspace:FindFirstChild("ClientFX") or workspace
	local function rootPart(size, col, parent)
		local q = Instance.new("Part")
		q.Size, q.Color, q.Material, q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = size, col, Enum.Material.SmoothPlastic, true, false, false, false, false
		q.Transparency, q.Parent = 1, parent or tf
		return q
	end
	local AMBER = Color3.fromRGB(255, 160, 70)
	local function rim(m, through) -- an amber outline and a faint glow: brown roots on brown rock read as dark rock (fz4_roots); through: seen through the rock too
		local hl = Instance.new("Highlight")
		hl.FillColor, hl.FillTransparency, hl.OutlineColor, hl.OutlineTransparency = AMBER, 0.84, Color3.fromRGB(255, 196, 120), 0 -- 0.72 read as flat orange plastic (ev3)
		hl.DepthMode = through and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
		hl.Parent = m
		return hl
	end
	local function growTendril() -- a ray from the camera to a wall within 18 studs; the tendril climbs the rock from there
		local cam = workspace.CurrentCamera
		local caves = workspace:FindFirstChild("Caves")
		if not caves or #tendrils >= 6 then return end
		local rp = RaycastParams.new()
		rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { caves }
		local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		look = look.Magnitude > 0.1 and look.Unit or Vector3.zAxis
		local function grow(base, normal, a, sc) -- eight thick segments climbing from base, an amber rim round the lot and a lit ember tip; sc shrinks it on a near wall
			local side = normal:Cross(Vector3.yAxis)
			side = side.Magnitude > 0.1 and side.Unit or Vector3.xAxis
			local m = Instance.new("Model")
			m.Name, m.Parent = "Tendril", tf
			local segs, at = {}, base
			for i = 1, 8 do
				local step = (Vector3.yAxis * (0.9 - i * 0.05) + side * math.sin(i * 0.9 + a) * 0.7 + normal * (0.12 + i * 0.07)).Unit * 1.1 * sc -- it climbs, sways and curls out of the rock toward you (overhaul v2 Phase 5: "rigid blocks")
				local w = (1.15 - i * 0.08) * sc -- half again as thick as the wisps they were (fz4_roots)
				local seg = rootPart(Vector3.new(w, w, 1.3 * sc), i % 3 == 0 and ROOT2 or ROOT, m)
				seg.CFrame = CFrame.lookAt(at + step / 2 + normal * 0.25, at + step + normal * 0.25)
				segs[i] = seg
				at += step
			end
			for k = 1, 3 do -- rock chips burst from where it broke out
				local chip = rootPart(Vector3.one * (0.22 + k * 0.08) * sc, Color3.fromRGB(70, 56, 60), m)
				chip.Material = Enum.Material.Slate
				chip.CFrame = CFrame.new(base + normal * (0.3 + k * 0.25) * sc + side * (k - 2) * 0.5 * sc - Vector3.new(0, 0.2 * k, 0)) * CFrame.Angles(k, k * 2, 0)
			end
			local tip = rootPart(Vector3.one * 0.32 * math.max(sc, 0.6), Color3.fromRGB(255, 130, 60), m) -- an ember at the growing tip (Gemini p4l); smaller: 0.5 blew out to a yellow block (ev3)
			tip.Material = Enum.Material.Neon
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness, l.Shadows = AMBER, 11, 0, false
			l.Parent = tip
			table.insert(tendrils, { segs = segs, born = os.clock(), tip = tip, m = m, light = l, hl = rim(m) })
			if Cine then Cine.mark("rootsTendril") end
		end
		for k = 1, 10 do -- a wall in the frame (35 degrees either side of the look, then wider), 1.5 to 15 studs off: close enough to read
			local a = (math.random() - 0.5) * math.rad(k <= 6 and 70 or 140)
			local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(look)
			local hit = workspace:Raycast(cam.CFrame.Position, dir * 15 + Vector3.new(0, -1.5, 0), rp)
			if hit and math.abs(hit.Normal.Y) < 0.6 and hit.Distance > 1.5 then -- a near wall takes a smaller one: full size at your shoulder filled the lens (p4n sheet)
				return grow(hit.Position - Vector3.new(0, 1.2 * math.clamp(hit.Distance / 9, 0.3, 1), 0), hit.Normal, a, math.clamp(hit.Distance / 9, 0.3, 1))
			end
		end
		local a = (math.random() - 0.5) * math.rad(50) -- no wall in the frame: one breaks out of the floor ahead instead
		local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(look)
		local fwd = workspace:Raycast(cam.CFrame.Position, dir * 8, rp) -- short of any wall: a point inside the rock grew it unseen
		local free = fwd and fwd.Distance - 1.5 or 8
		local down = free > 3 and workspace:Raycast(cam.CFrame.Position + dir * free, Vector3.new(0, -12, 0), rp)
		if down then grow(down.Position - Vector3.new(0, 0.6, 0), -look, a, 1) end
	end
	local function lampFlicker(k) -- the caves' lanterns within 40 studs flicker harder as k (0..1) rises; nil restores them
		if k == nil then
			for l, b in lamps or {} do if l.Parent then l.Brightness = b end end
			lamps = nil
			return
		end
		if not lamps then
			lamps = {}
			local pos = workspace.CurrentCamera.CFrame.Position
			for _, d in (workspace:FindFirstChild("Caves") and workspace.Caves:GetDescendants() or {}) do
				if d:IsA("PointLight") and d.Name ~= "Glint" and d.Parent:IsA("BasePart") and (d.Parent.Position - pos).Magnitude < 40 then lamps[d] = d.Brightness end
			end
		end
		local t = os.clock()
		for l, b in lamps do
			if l.Parent then l.Brightness = b * (1 - k * 0.6 * math.clamp(math.noise(t * 9, b * 7) + 0.5, 0, 1)) end
		end
	end
	local function setStorm(on, inCave)
		if on == storm then return end
		storm = on
		local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmo and (on or inCave) then -- when you leave the caves mid-storm PixelClient sets the town's air: no tween back to cave values
			tween(atmo, 2.5, on and { Color = TEAL:Lerp(BASE.Color, 0.45), Decay = TEAL:Lerp(BASE.Decay, 0.6), Density = BASE.Density + 0.16, Haze = 2.4 }
				or { Color = BASE.Color, Decay = BASE.Decay, Density = BASE.Density, Haze = BASE.Haze })
		end
		tween(cc, 2.5, { TintColor = on and Color3.fromRGB(196, 255, 244) or Color3.new(1, 1, 1), Brightness = on and 0.04 or 0 })
		spores.Rate = (on and not calm) and 160 or 0
		local deps = workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild("Deposits")
		if on then
			for _, d in deps and deps:GetDescendants() or {} do
				if d:IsA("PointLight") and d.Name == "Glint" then glints[d] = d.Brightness d.Brightness *= 1.5 end -- x2 burned the nearest vein out to a white ball
			end
			E.toast("SPORE STORM! FLAWLESS STRIKES GIVE +50% ORE", TEAL, true)
			sfx("sparkle", 0.7)
		else
			for d, b in glints do if d.Parent then d.Brightness = b end end
			table.clear(glints)
			if inCave then E.toast("The spores settle.", TEAL, false) end
		end
	end

	E.R.Fx.OnClientEvent:Connect(function(kind)
		if kind ~= "rootsSweep" then return end
		if Cine and not calm then -- the surge: a wall of root spikes rushes at the lens, then the wipe (header)
			Cine.mark("rootsSurge")
			local spikes = {}
			local sm = Instance.new("Model")
			sm.Name, sm.Parent = "Surge", tf
			rim(sm, true).FillTransparency = 0.95 -- through the rock: from a wall's face the surge came from behind it unseen (ev1/ev2 sheets); outline only, a filled one read as cardboard (ev3)
			local guiOn = E.gui.Enabled -- the surge is a cut: the HUD steps away for it and the wipe (Gemini ev3)
			E.gui.Enabled = false
			task.delay(1.3, function() if not E.gui.Enabled then E.gui.Enabled = guiOn end end)
			for i = 1, 22 do spikes[i] = rootPart(Vector3.new(1.0, 1.0, 3.6 + (i % 4) * 0.9), i % 2 == 0 and ROOT2 or ROOT, sm) end -- 22 thick spikes (14 thin ones were missed between frames, Gemini p4l)
			local t0 = os.clock()
			E.shake(0.4)
			sfx("breakRock", 0.6)
			while os.clock() - t0 < 0.55 do
				local u = (os.clock() - t0) / 0.55
				local cf = workspace.CurrentCamera.CFrame
				for i, s in spikes do
					local x, y = ((i - 1) % 7 - 3) * 1.5, ((i - 1) // 7 - 1.2) * 1.3 + math.sin(i * 2.1) * 0.4
					local z = -10 + 7.5 * (u ^ 1.6) - (i % 3) * 0.6 -- 10 studs in to 2.5 (was 18 to 6: a near wall hid it); stops short of the lens, the wipe takes over
					s.CFrame = cf * CFrame.new(x * (1 - u * 0.4), y * (1 - u * 0.4), z) * CFrame.Angles(math.sin(i) * 0.3, math.cos(i) * 0.3, 0)
					s.Transparency = 0
				end
				wipe.Visible, wipe.BackgroundTransparency = true, 1 - 0.55 * u -- the dark closes in as they come
				task.wait()
			end
			sm:Destroy()
		end
		wipe.Visible, wipe.BackgroundTransparency = true, 0
		task.delay(0.6, function() if Cine then Cine.mark("rootsHome") end end)
		sfx("land", 0.5)
		E.shake(0.5)
		tween(wipe, 1.2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(1.25, function() wipe.Visible = false end)
		E.toast("The roots carried you back to camp. Nothing lost.", E.MINT, true, 0.6)
	end)

	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		local inCave = plr:GetAttribute("InCave") == true
		box.Position = workspace.CurrentCamera.CFrame.Position
		local ends = workspace:GetAttribute("SporeStorm")
		setStorm(inCave and ends ~= nil and now < ends, inCave)
		local at = workspace:GetAttribute("RootsStirAt")
		local left = at and inCave and math.ceil(at - now) or nil
		if left and left > 0 then
			if left ~= lastLeft then
				lastLeft = left
				ribbonText.Text = ("THE WORLD TREE ROOTS ARE STIRRING  -  RETURN TO CAMP  %d:%02d"):format(left // 60, left % 60)
				local TS = game:GetService("TweenService") -- a soft swell each second (E.pop snapped the 680 px ribbon 8% in one frame: anim doctor jitter)
				local rs = ribbon:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", ribbon)
				TS:Create(rs, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.035 }):Play()
				task.delay(0.09, function() TS:Create(rs, TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Scale = 1 }):Play() end)
			end
			local k = 1 - math.clamp(left / E.C.EVENTS.rootsWarn, 0, 1)
			if not creeping then creeping = true if Cine then Cine.mark("rootsCreep") end end
			if os.clock() >= nextRumble then -- a rumble and a tremble, closer together and harder as the time comes
				nextRumble = os.clock() + 4 - 3 * k
				sfx("land", 0.45 + 0.1 * k)
				if not calm then E.shake(0.08 + 0.3 * k) growTendril() end
			end
			if not calm then lampFlicker(k) end
		else
			lastLeft = nil
			if creeping then creeping = false lampFlicker(nil) end
		end
		for i = #tendrils, 1, -1 do -- grow (0.12 s a segment) while it stirs; pull back into the rock after
			local td = tendrils[i]
			if creeping then
				local n = (os.clock() - td.born) / 0.07
				local wr = os.clock() * 3 + td.born -- the grown roots writhe a little as they creep
				for j, s in td.segs do
					s.Transparency = j <= n and 0 or 1
					s.LocalTransparencyModifier = 0
				end
				local k = math.clamp(math.floor(n), 1, #td.segs)
				td.tip.CFrame = td.segs[k].CFrame * CFrame.new(0, 0, -0.65) * CFrame.Angles(wr, wr * 0.7, 0)
				td.tip.Transparency = n >= 1 and 0.1 + 0.3 * (0.5 + 0.5 * math.sin(wr * 2)) or 1
				td.light.Brightness = math.min(n / 8, 1) * (1.1 + 0.4 * math.sin(wr * 2)) -- six at 1.6-2.2 washed the whole wall orange (ev3)
			else
				td.gone = td.gone or os.clock()
				local n = #td.segs - (os.clock() - td.gone) / 0.06
				for j, s in td.segs do s.Transparency = j <= n and 0 or 1 end
				td.tip.Transparency, td.light.Brightness = 1, 0
				td.hl.Enabled = n > 1
				if n <= 0 then td.m:Destroy() table.remove(tendrils, i) end
			end
		end
		local hud = E.gui:FindFirstChild("CaveHud")
		local loot = hud and hud:FindFirstChild("ResultDim")
		ribbon.Visible = left ~= nil and left > 0 and not (E.isBusy and E.isBusy()) and not (loot and loot.Visible) and not (Cine and Cine.active()) -- not under a minigame, its loot card or a cut (it sat on the boss cuts: anim doctor hudleak)
	end)
end

return M
