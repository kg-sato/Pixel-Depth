-- GloomClient (ReplicatedStorage.Shared.GloomClient), started by PixelClient. The Gloom (roadmap phase 6; server: ServerScriptService.Gloom): the flare key (HP and the flare slot are drawn by Shared.SurvivalHUD), a soot sprite
-- drawn on every server gloomling (bob, blinking eyes, squash when flared), BONK and the catch, the flare burst, the golden shield,
-- and Wick's and Smudge's speech bubbles at Camp 1. The torch follows the server: RelitAt and TorchFrozen attributes.
local M = {}
function M.start(E)
	local R, C, plr, cave, caveHud = E.R, E.C, E.plr, E.cave, E.caveHud
	local panel, fit, S, new, text, button, setKind, tween = E.panel, E.fit, E.S, E.new, E.text, E.button, E.setKind, E.tween
	local burst, sfx, shake, toast, commas, hrp = E.burst, E.sfx, E.shake, E.toast, E.commas, E.hrp
	local INK, PINK, GOLD, CREAM, FONT = E.INK, E.PINK, E.GOLD, E.CREAM, E.FONT
	local UIS, RunService = game:GetService("UserInputService"), game:GetService("RunService")
	local FlareR = R:WaitForChild("Flare", 30)
	local MINT_C = Color3.fromRGB(127, 220, 180)
	local SOOT, EYE = Color3.fromRGB(44, 42, 62), Color3.fromRGB(214, 196, 140) -- charcoal; eyes a soft gold (pale neon bloomed to white)
	-- the HP hearts and the flare slot are drawn by Shared.SurvivalHUD (the talisman); the flare itself fires from here
	local function fire()
		if FlareR and plr:GetAttribute("InCave") and (plr:GetAttribute("Flares") or 0) > 0 and not cave.mgBusy then FlareR:FireServer() end
	end
	cave.flare = fire
	local IG = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("InputGate")) -- the Input Action System (directive v13): a key behind an open panel does nothing
	if not (IG.init(plr) and IG.on("Flare", fire)) then
		UIS.InputBegan:Connect(function(io, gp)
			if not gp and (io.KeyCode == Enum.KeyCode.R or io.KeyCode == Enum.KeyCode.ButtonY) then fire() end
		end)
	end
	-- screen layer: the hit flash and the golden shield
	local layer = new("ScreenGui", plr:WaitForChild("PlayerGui"), { Name = "GloomFx", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 6 })
	local hitFlash = new("Frame", layer, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 80, 120), BackgroundTransparency = 1, BorderSizePixel = 0 })
	local shield = new("Frame", layer, { Size = UDim2.new(1, -20, 1, -20), Position = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, BorderSizePixel = 0 }) -- inset: the stroke draws outside the frame
	local WARN = Color3.fromRGB(255, 84, 104)
	local warnBar = new("Frame", layer, { Name = "GloomWarn", Size = UDim2.fromOffset(120, 16), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = WARN, BorderSizePixel = 0, Visible = false })
	new("UICorner", warnBar, { CornerRadius = UDim.new(1, 0) })
	new("UIStroke", warnBar, { Color = Color3.fromRGB(255, 255, 255), Thickness = 2 })
	local shieldStroke = new("UIStroke", shield, { Color = Color3.fromRGB(255, 210, 90), Thickness = 18, Transparency = 1 })
	-- the torch follows the server: frozen until the first bank, else counted from when you left the ring
	plr:GetAttributeChangedSignal("RelitAt"):Connect(function()
		local at = plr:GetAttribute("RelitAt")
		if at then cave.relitAt = os.clock() - (workspace:GetServerTimeNow() - at) end
	end)

	-- the soot sprites: a squashable ball (a sphere mesh), a fringe of fluff, two glowing eyes that blink
	local visFolder = new("Folder", workspace, { Name = "GloomVis" })
	local vis = {}
	local CLAY, CLAY_D, AMBER = Color3.fromRGB(166, 226, 208), Color3.fromRGB(150, 78, 58), Color3.fromRGB(255, 176, 84) -- mint-glazed pottery: terracotta, then pale buff, vanished against the hall (Gemini 4/10 twice)
	local MINT_SLIP, CHEEK = Color3.fromRGB(250, 236, 208), Color3.fromRGB(255, 150, 170)
	local POSES = { { 0.45, 0.75, 1 }, { -0.5, 0.8, 1 }, { 0.12, 1.0, 1 }, { 0.7, 0.55, 1 }, { -0.75, 0.6, 1 } } -- Director's Canvas pass 2: 20-60 degree silhouette snaps (were 8-28) -- frozen poses, all leaning in to grab: tilt, lean, arms up (0 or 1); a new one each time it is caught moving
	local okCR, CR = pcall(function() return require(script.Parent:WaitForChild("CharRigs", 10)) end) -- the v17 voxel Gloomling and Clayling (2026-11-28)
	if not okCR then CR = nil end
	local RIGACT = { windup = "roar", stun = "shake", flee = "hop", pancake = "shake" }
	local function soot(kind)
		local clay = kind == 2 -- a clayling: a squat clay figure with painted amber eyes (server: Gloom, kind 2)
		local SOOT = clay and CLAY or SOOT
		local m = new("Model", visFolder, { Name = clay and "Clayling" or "Soot" })
		local function p(size, cf, color, props)
			local K = clay and 1.25 or 1 -- claylings are a quarter bigger: knee-high they hid behind floor clutter (Gemini)
			local q = new("Part", m, { Size = size * K, CFrame = cf.Rotation + cf.Position * K, Color = color, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = clay and Enum.Material.Rubber or Enum.Material.SmoothPlastic, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth })
			for k, v in props or {} do q[k] = v end
			return q
		end
		local body = p(Vector3.new(2.2, 2.2, 2.2), CFrame.new(), SOOT)
		-- a thin violet rim: in first person a charcoal sprite vanished against the dark rock (Gemini loop grade, 2026-11-10)
		new("Highlight", m, { FillTransparency = clay and 1 or 0.84, FillColor = Color3.fromRGB(120, 90, 200), OutlineColor = clay and AMBER or Color3.fromRGB(176, 140, 255), OutlineTransparency = 0.1,
			DepthMode = clay and Enum.HighlightDepthMode.Occluded or Enum.HighlightDepthMode.AlwaysOnTop }) -- a gloomling slips through rock: its ghost shows through the wall, so you see it coming (a sliver of fluff in the rock read as a glitch)
		new("PointLight", body, { Color = clay and AMBER or Color3.fromRGB(150, 110, 255), Range = 8, Brightness = 0.28, Shadows = false }) -- its own dim glow: with the torch out it was two red dots in the black
		local mesh = new("SpecialMesh", body, { MeshType = clay and Enum.MeshType.Sphere or Enum.MeshType.Brick }) -- the soot pup is a voxel block (REWORK-GLM-01 Muck-Pup), the clayling a pot
		m.PrimaryPart = body
		local fluff = {}
		if clay then -- a round pot with a lid and knob, two ball arms, two feet, a mint slip band, pink cheeks (every piece an ellipsoid)
			for k, d in { { Vector3.new(0.75, 0.95, 0.75), CFrame.new(-1.25, -0.05, -0.15), CLAY }, { Vector3.new(0.75, 0.95, 0.75), CFrame.new(1.25, -0.05, -0.15), CLAY },
				{ Vector3.new(1.5, 0.5, 1.5), CFrame.new(0, 1.12, 0), CLAY_D }, { Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 1.5, 0), MINT_SLIP },
				{ Vector3.new(0.85, 0.5, 1), CFrame.new(-0.55, -1.05, -0.1), CLAY_D }, { Vector3.new(0.85, 0.5, 1), CFrame.new(0.55, -1.05, -0.1), CLAY_D },
				{ Vector3.new(1.86, 0.3, 1.86), CFrame.new(0, -0.7, 0), MINT_SLIP },
				{ Vector3.new(0.34, 0.24, 0.1), CFrame.new(-0.72, -0.2, -0.98) * CFrame.Angles(0, 0.5, 0), CHEEK }, { Vector3.new(0.34, 0.24, 0.1), CFrame.new(0.72, -0.2, -0.98) * CFrame.Angles(0, -0.5, 0), CHEEK },
				{ Vector3.new(0.62, 0.16, 0.12), CFrame.new(-0.42, 0.66, -0.98) * CFrame.Angles(0, 0, -0.45), CLAY_D }, { Vector3.new(0.62, 0.16, 0.12), CFrame.new(0.42, 0.66, -0.98) * CFrame.Angles(0, 0, 0.45), CLAY_D },
				{ Vector3.new(0.34, 0.1, 0.1), CFrame.new(-0.27, -0.4, -1.03) * CFrame.Angles(0, 0, 0.55), Color3.fromRGB(70, 34, 40) }, { Vector3.new(0.34, 0.1, 0.1), CFrame.new(0, -0.4, -1.06) * CFrame.Angles(0, 0, -0.55), Color3.fromRGB(70, 34, 40) }, { Vector3.new(0.34, 0.1, 0.1), CFrame.new(0.27, -0.4, -1.03) * CFrame.Angles(0, 0, 0.55), Color3.fromRGB(70, 34, 40) } } do -- slanted brows and a zigzag crack of a grin: sneaky, not a pet
				local f = p(d[1], d[2], d[3])
				new("SpecialMesh", f, { MeshType = Enum.MeshType.Sphere })
				table.insert(fluff, { part = f, off = f.CFrame, arm = k <= 2 })
			end
		end
		if not clay then -- the Muck-Pup (reference board REWORK-GLM-01): a stepped voxel body, cat ears, a smoke-wisp tail, smoky paws and huge amber ring eyes
			local DARK, SMOKE = SOOT:Lerp(Color3.new(0, 0, 0), 0.25), SOOT:Lerp(Color3.fromRGB(120, 100, 160), 0.25)
			for _, d in {
				{ Vector3.new(1.8, 0.4, 1.8), CFrame.new(0, 1.2, 0), SOOT }, { Vector3.new(1.8, 0.3, 1.8), CFrame.new(0, -1.15, 0), SOOT }, -- caps round the block's top and bottom
				{ Vector3.new(0.35, 1.6, 1.6), CFrame.new(-1.2, 0, 0), SOOT }, { Vector3.new(0.35, 1.6, 1.6), CFrame.new(1.2, 0, 0), SOOT },
				{ Vector3.new(0.5, 0.6, 0.45), CFrame.new(-0.62, 1.55, 0) * CFrame.Angles(0, 0, 0.25), DARK }, { Vector3.new(0.5, 0.6, 0.45), CFrame.new(0.62, 1.55, 0) * CFrame.Angles(0, 0, -0.25), DARK }, -- ears
				{ Vector3.new(0.26, 0.3, 0.26), CFrame.new(-0.74, 1.95, 0) * CFrame.Angles(0, 0, 0.25), DARK }, { Vector3.new(0.26, 0.3, 0.26), CFrame.new(0.74, 1.95, 0) * CFrame.Angles(0, 0, -0.25), DARK },
				{ Vector3.new(0.5, 0.5, 0.5), CFrame.new(-0.9, 0.1, 1.15), SMOKE, 0.15 }, { Vector3.new(0.38, 0.38, 0.38), CFrame.new(-1.25, 0.55, 1.4), SMOKE, 0.3 }, { Vector3.new(0.26, 0.26, 0.26), CFrame.new(-1.45, 1.0, 1.55), SMOKE, 0.45 }, -- the tail curls up as smoke
				{ Vector3.new(0.55, 0.35, 0.55), CFrame.new(-0.6, -1.3, -0.55), SMOKE, 0.25 }, { Vector3.new(0.55, 0.35, 0.55), CFrame.new(0.6, -1.3, -0.55), SMOKE, 0.25 }, -- smoky paws
				{ Vector3.new(0.55, 0.35, 0.55), CFrame.new(-0.6, -1.3, 0.55), SMOKE, 0.35 }, { Vector3.new(0.55, 0.35, 0.55), CFrame.new(0.6, -1.3, 0.55), SMOKE, 0.35 },
			} do
				local f = p(d[1], d[2], d[3], { Transparency = d[4] or 0 })
				table.insert(fluff, { part = f, off = f.CFrame, still = true })
			end
		end
		local eyes = {}
		for _, x in { -0.48, 0.48 } do -- two round eyes, each with a dark pupil (the soot pup's are big amber rings with a glint)
			if clay then
				local e = p(Vector3.new(0.12, 0.78, 0.78), CFrame.new(x * 0.83, 0.15, -1.0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(196, 118, 40), { Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder })
				table.insert(eyes, { part = e, off = e.CFrame })
				local pu = p(Vector3.new(0.1, 0.44, 0.44), CFrame.new(x * 0.83 + 0.03, 0.12, -1.06) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(26, 18, 40), { Shape = Enum.PartType.Cylinder })
				table.insert(eyes, { part = pu, off = pu.CFrame })
			else
				local e = p(Vector3.new(0.12, 0.95, 0.95), CFrame.new(x, 0.2, -1.12) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(255, 150, 40), { Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder })
				table.insert(eyes, { part = e, off = e.CFrame })
				local iris = p(Vector3.new(0.1, 0.68, 0.68), CFrame.new(x, 0.2, -1.17) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(74, 36, 22), { Shape = Enum.PartType.Cylinder })
				table.insert(eyes, { part = iris, off = iris.CFrame })
				local glint = p(Vector3.new(0.18, 0.18, 0.06), CFrame.new(x + 0.14, 0.36, -1.22), Color3.new(1, 1, 1), { Material = Enum.Material.Neon })
				table.insert(eyes, { part = glint, off = glint.CFrame })
			end
		end
		local puff = new("ParticleEmitter", body, { Rate = 6, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0.5, 1.2), SpreadAngle = Vector2.new(180, 180),
			Size = NumberSequence.new(0.5, 1.1), Transparency = NumberSequence.new(0.45, 1), Color = ColorSequence.new(clay and CLAY or Color3.fromRGB(96, 80, 130)), LightInfluence = 0.3 }) -- soot puffs
		local rig = CR and CR.make(clay and "Clayling" or "Gloomling", clay and 3.4 or 2.9) -- the voxel enemy stands in; the part-built one stays hidden for its Highlight, light and puffs
		if rig then
			rig.Parent = m
			for _, q in m:GetDescendants() do if q:IsA("BasePart") and not q:IsDescendantOf(rig) then q.LocalTransparencyModifier = 1 end end
		end
		return { m = m, body = body, mesh = mesh, fluff = fluff, eyes = eyes, clay = clay, puff = puff, rig = rig }
	end
	local function burstAt(pos, color, n) burst(pos, Vector3.yAxis, color, n) end
	RunService.RenderStepped:Connect(function(dt)
		local folder = workspace:FindFirstChild("Gloom")
		if folder then
			for _, p in folder:GetChildren() do
				if not vis[p] then
					local v = soot(p:GetAttribute("Kind"))
					if v.clay and not cave.claySeen then
						cave.claySeen = true
						toast("A CLAYLING! Watch it: it sneaks up when you look away!", PINK)
					end
					v.cf, v.seed, v.blink, v.state = p.CFrame, math.random() * 6, os.clock() + math.random() * 3, "creep"
					vis[p] = v
				end
			end
		end
		local now = os.clock()
		for p, v in vis do
			if not p.Parent then
				burstAt(v.cf.Position, v.clay and CLAY_D or Color3.fromRGB(80, 60, 110), 10) -- a puff of soot as it slips into a crack
				v.m:Destroy()
				vis[p] = nil
			else
				local state = p:GetAttribute("State") or "creep"
				if state ~= v.state then
					if state == "pancake" then sfx("hit", 0.6) end
					if state == "windup" then sfx("error", 1.4) end -- about to hit: hear it even with your back turned
					v.state, v.since = state, now
				end
				v.cf = v.cf:Lerp(p.CFrame, 1 - math.exp(-dt * 10))
				local bob = math.sin(now * 3 + v.seed) * 0.25
				local still = v.clay and (p:GetAttribute("Seen") or state ~= "creep")
				if v.clay then -- a clayling waddles in hops while unseen and is a statue while seen
					bob = (state == "creep" and not still) and math.abs(math.sin(now * 9 + v.seed)) * 0.4 or 0
					v.puff.Enabled = not still
					if still and not v.wasStill then v.pose = POSES[math.random(#POSES)] v.poseT = now end -- caught mid-step: a new statue pose, snapped in over 0.08 s
					v.wasStill = still
				end
				local pose = (v.clay and still and state == "creep") and v.pose or nil
				local sy, sxz, tilt = 1, 1, 0
				if state == "pancake" then
					local k = math.min((now - (v.since or now)) / 0.12, 1)
					sy, sxz = 1 - 0.7 * k, 1 + 0.6 * k
				elseif state == "stun" then -- a hard square-wave stagger that dies away over the stun (pass 2: bolder silhouette snaps)
					local age = now - (v.stunT or now)
					if not v.stunT or age > 2 then v.stunT, age = now, 0 end
					tilt = (math.sin(now * 22) >= 0 and 1 or -1) * 0.75 * math.max(0.25, 1 - age / 1.5)
				elseif state == "windup" then -- rears up and shivers, eyes red
					sy, sxz, tilt = 1.3, 1.15, math.sin(now * 40) * 0.12
				elseif state == "flee" then
					sy, sxz = 0.8, 0.9
				end
				if state ~= "stun" then v.stunT = nil end
				local pk = pose and math.clamp((now - (v.poseT or 0)) / 0.08, 0, 1) or 1
				local base = v.cf * CFrame.new(0, bob - (1 - sy) * 1.1, 0) * CFrame.Angles(pose and pose[2] * pk or 0, 0, tilt + (pose and pose[1] * pk or 0))
				v.body.CFrame = base
				v.mesh.Scale = Vector3.new(sxz, sy, sxz)
				for _, f in v.fluff do f.part.CFrame = base * CFrame.new(f.off.Position * Vector3.new(sxz, sy, sxz) + ((f.arm and pose and pose[3] == 1) and Vector3.new(0, 0.8, -1.0) or Vector3.zero)) * f.off.Rotation * CFrame.Angles(0, (v.clay or f.still) and 0 or now * 0.8, 0) end
				if v.rig then -- its feet under the old body; a clayling seen is a statue, its pose holds
					v.rig:PivotTo(base * CFrame.new(0, -1.1 * (v.clay and 1.25 or 1) + CR.ROOT_Y * v.rig:GetScale(), 0))
					if v.rigState ~= state then v.rigState = state CR.play(v.rig, RIGACT[state]) end
					if not still then CR.animate(v.rig, now, dt, state == "creep") end
				end
				local shut = now > v.blink and now < v.blink + 0.12
				if now > v.blink + 0.12 then v.blink = now + 2 + math.random() * 2 end
				for _, e in v.eyes do
					e.part.CFrame = base * CFrame.new(e.off.Position * Vector3.new(sxz, sy, sxz)) * e.off.Rotation -- z too: a rearing box body swallowed the eyes (Codex)
					e.part.Transparency = ((shut and state ~= "windup") or state == "flee") and 1 or 0
					e.col = e.col or e.part.Color
					e.part.Color = (state == "windup" and e.part.Material == Enum.Material.Neon) and WARN or e.col
				end
			end
		end
		-- the warning mark: a red bar at the side of the screen the nearest rearing gloomling is on (first person has no eyes in its back)
		local near, nd
		local cam = workspace.CurrentCamera
		for _, v in vis do
			if v.state == "windup" then
				local d = (v.cf.Position - cam.CFrame.Position).Magnitude
				if not nd or d < nd then near, nd = v, d end
			end
		end
		warnBar.Visible = near ~= nil
		if near then
			local rel = cam.CFrame:PointToObjectSpace(near.cf.Position)
			local a = math.atan2(rel.X, -rel.Z)
			local vp = cam.ViewportSize
			local r = math.min(vp.X, vp.Y) * 0.32
			warnBar.Position = UDim2.fromOffset(vp.X / 2 + math.sin(a) * r, vp.Y / 2 - math.cos(a) * r)
			warnBar.Rotation = math.deg(a)
			warnBar.BackgroundTransparency = 0.15 + 0.25 * math.abs(math.sin(now * 14))
		end
		-- held by a gloomling: slow feet and a pink pulse
		local held = (plr:GetAttribute("GrabbedUntil") or 0) - workspace:GetServerTimeNow()
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if held > 0 then
			hitFlash.BackgroundTransparency = math.min(hitFlash.BackgroundTransparency, 0.72 + 0.12 * math.sin(now * 12))
			if hum and hum.WalkSpeed > 4 then hum:SetAttribute("FreeSpeed", hum.WalkSpeed) hum.WalkSpeed = 4 end
		elseif hum and hum:GetAttribute("FreeSpeed") then
			hum.WalkSpeed = hum:GetAttribute("FreeSpeed")
			hum:SetAttribute("FreeSpeed", nil)
		end
		-- the golden shield after a catch
		local left = (plr:GetAttribute("ShieldUntil") or 0) - workspace:GetServerTimeNow()
		shieldStroke.Transparency = left > 0 and (0.35 + 0.25 * math.sin(now * 10)) or 1
		hitFlash.BackgroundTransparency = math.min(1, hitFlash.BackgroundTransparency + dt * 2.5)
	end)

	-- server moments: BONK, the catch, a flare
	R.Fx.OnClientEvent:Connect(function(kind, a, b)
		if kind == "gloomBonk" then
			shake(0.5)
			sfx("hit", 0.7)
			sfx("breakRock", 1.4)
			hitFlash.BackgroundTransparency = 0.55 -- the flash, the shake and the thud say it: the BONK! pill read as a touch button (Gemini full1119h)
		elseif kind == "caught" then
			shake(0.8)
			sfx("breakRock", 0.8)
			hitFlash.BackgroundTransparency = 0.35
			if a < 0 or not cave.caughtUI then -- Shared.DeathScreen draws the catch as a card; the toasts stay for Fafnir's block
				toast(a < 0 and "FAFNIR BLOCKED THE CATCH!" or (a > 0 and ("BONK! A GLOOMLING GRABBED " .. commas(a) .. " ORE") or "BONK! A GLOOMLING GOT YOU"), a < 0 and GOLD or PINK, true)
				toast("Golden shield for 5 s: run!", GOLD, false, 0.9)
			end
		elseif kind == "grabbed" then -- held for a few seconds: a flare now saves the ore
			shake(0.6)
			sfx("breakRock", 0.6)
			hitFlash.BackgroundTransparency = 0.3
			if not cave.caughtUI then toast("GRABBED!  FLARE NOW (R) OR A FRIEND CAN FLARE YOU FREE", PINK, true) end
		elseif kind == "rescued" then
			if not cave.caughtUI then toast(b and "FLARED FREE! NOTHING LOST" or ("RESCUED BY " .. string.upper(a) .. "!"), MINT_C, true) end
			sfx("sparkle", 1.2)
		elseif kind == "rescuedFriend" then
			toast("YOU RESCUED " .. string.upper(a) .. "!", MINT_C, true)
			sfx("sparkle", 1.3)
		elseif kind == "flareFx" then -- a pocket sunrise: a white-gold ball swells and fades, sparks fly, the cave lights up
			local pos = a
			local ball = new("Part", workspace, { Shape = Enum.PartType.Ball, Size = Vector3.one, CFrame = CFrame.new(pos), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 240, 200) })
			local l = new("PointLight", ball, { Color = Color3.fromRGB(255, 226, 170), Range = 0, Brightness = 1.6 }) -- directive v10: Brightness 4 burned the first-person view white (Realistic style)
			burstAt(pos, Color3.fromRGB(255, 220, 140), 50)
			if b == plr.UserId then sfx("sparkle", 0.7) sfx("swing", 1.5) shake(0.25) end
			if b == plr.UserId then -- flare bloom (directive v10): the light swells through the lens and settles; no flat white flash (the cap is alpha 0.35 for 0.12 s)
				local L = game:GetService("Lighting")
				local bl, cc = L:FindFirstChildOfClass("BloomEffect"), L:FindFirstChildOfClass("ColorCorrectionEffect")
				if bl and not bl:GetAttribute("FlareBusy") then
					bl:SetAttribute("FlareBusy", true)
					local i0, s0 = bl.Intensity, bl.Size
					tween(bl, 0.12, { Intensity = i0 + 0.6, Size = s0 + 20 }).Completed:Connect(function()
						tween(bl, 0.9, { Intensity = i0, Size = s0 }).Completed:Connect(function() bl:SetAttribute("FlareBusy", nil) end)
					end)
				end
				if cc and not cc:GetAttribute("FlareBusy") then
					cc:SetAttribute("FlareBusy", true)
					local t0 = cc.TintColor
					tween(cc, 0.12, { TintColor = t0:Lerp(Color3.fromRGB(255, 226, 180), 0.35) }).Completed:Connect(function()
						tween(cc, 1.1, { TintColor = t0 }).Completed:Connect(function() cc:SetAttribute("FlareBusy", nil) end)
					end)
				end
			end
			tween(ball, 0.35, { Size = Vector3.one * 9, Transparency = 0.65 }, Enum.EasingStyle.Quad).Completed:Connect(function()
				tween(ball, 0.6, { Size = Vector3.one * 12, Transparency = 1 }):Play()
			end)
			tween(l, 0.15, { Range = 40 }).Completed:Connect(function() tween(l, 1.4, { Range = 0, Brightness = 0 }) end)
			task.delay(2, function() ball:Destroy() end)
		end
	end)

	-- Wick and Smudge at Camp 1: a bubble with a line when you are close (Lore and Gameplay Plan, cast table)
	local LINES = {
		Wick = { "One rule down here: stay in the light.", "Torch relit! Your ore's safe with me.", "Hold Tab for your tools.", "Shrine runes give blessings. Pray!", "Ore's out there. Look for sparkles!", "Low torch? Come back to camp.", "Gloomlings hate flares. Press R!", "Banked ore is safe ore." },
		Smudge = { "...is it bright in there? Can I come?", "I'm not scary. Promise.", "The dark is SO dark." },
		Moss = { "Oh! A light! I fell down the hole...", "I'm Moss. Wick's apprentice. Was.", "The rope's there. I'm just... resting.", "Climb up and tell Wick I'm fine!", "There's copper down here. Lots!" }, -- the lost apprentice at the bottom of the Swallow Hole (Cave v2)
	}
	local bubbles = {}
	task.spawn(function()
		while true do
			task.wait(0.4)
			local caves = workspace:FindFirstChild("Caves")
			local h = hrp()
			for name, lines in LINES do
				local head = caves and caves:FindFirstChild(name .. "Head", true)
				if head and not bubbles[name] then
					local bb = new("BillboardGui", head, { Name = "Bubble", Size = UDim2.fromScale(5.6, 1.25), StudsOffset = Vector3.new(0, 3.6, 0), AlwaysOnTop = false, MaxDistance = 40, LightInfluence = 0, Enabled = false })
					local bg = new("Frame", bb, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CREAM, BorderSizePixel = 0 })
					new("UICorner", bg, { CornerRadius = UDim.new(0.4, 0) })
					new("UIStroke", bg, { Color = INK, Thickness = 2 })
					local tail = new("Frame", bb, { Size = UDim2.fromScale(0.07, 0.3), Position = UDim2.fromScale(0.5, 0.97), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = CREAM, BorderSizePixel = 0, ZIndex = 0 }) -- a tail pointing down at the speaker
					new("UIAspectRatioConstraint", tail, { AspectRatio = 1 })
					new("UIStroke", tail, { Color = INK, Thickness = 2 })
					local t = new("TextLabel", bg, { Size = UDim2.fromScale(0.9, 0.7), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = INK, Text = lines[1] })
					bubbles[name] = { bb = bb, t = t, i = 1, next = 0, head = head }
				end
				local bu = bubbles[name]
				if bu and bu.head.Parent and h then
					local near = (bu.head.Position - h.Position).Magnitude < (name == "Wick" and 18 or 12) and plr:GetAttribute("InCave") and not (E.vmHook and (E.vmHook.modalOpen or E.vmHook.homeHolding)) -- v15: quiet under a panel; v16.1 (audit 6:38): and while HOME charges
					if near then -- 2026-11-28 (show1128f): a bubble high in the frame sat on the SPORE STORM timer: it moves beside the head, else it waits
						local cam = workspace.CurrentCamera
						local band = cam.ViewportSize.Y * 0.24
						local hi = cam:WorldToViewportPoint(bu.head.Position + Vector3.new(0, 4.4, 0)).Y < band
						bu.bb.StudsOffset = hi and Vector3.new(3.6, 0.6, 0) or Vector3.new(0, 3.6, 0)
						if (hi and cam:WorldToViewportPoint(bu.head.Position + Vector3.new(0, 1.2, 0)).Y < band) or (E.vmHook and E.vmHook.npcStage) then near = false end
						local at = cam:WorldToViewportPoint(bu.head.Position + bu.bb.StudsOffset)
						if at.Z < 7 or at.Y > cam.ViewportSize.Y * 0.66 then near = false end -- 2026-12-01 live still: Smudge's bubble 4 studs from the lens filled the bottom and hid the tool belt
						local pg = E.plr and E.plr:FindFirstChild("PlayerGui")
						local chest = pg and pg:FindFirstChild("DailyChest")
						if (chest and chest.Enabled) or (E.plr and (E.plr:GetAttribute("CineLive") or 0) > 0) then near = false end -- a reward card or a staged cut owns the screen: the gloomling's chatter waits (Gemini p4i)
					end
					if near and not bu.bb.Enabled then bu.bb.Enabled = true end
					if not near then bu.bb.Enabled = false end
					if near and os.clock() > bu.next then
						bu.t.Text = lines[bu.i]
						bu.i = bu.i % #lines + 1
						bu.next = os.clock() + 4.5
					end
				elseif bu and not bu.head.Parent then
					bubbles[name] = nil
				end
			end
		end
	end)
end

return M
