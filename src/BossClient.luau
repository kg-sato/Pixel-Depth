-- BossClient (ReplicatedStorage.Shared.BossClient), started by PixelClient: what the Root Warden fight looks like for the player
-- fighting it (server: ServerScriptService.Boss). The Warden wakes (amber eyes, a rumble), a boss bar shows its knots, each slam
-- is telegraphed (it rises, a pink ring spreads on the floor, JUMP!), cracked knots go dark, and a win opens the Deep Gate:
-- its roots fade and stop colliding for this player (for good once tips.gate1 is saved).
local M = {}

function M.start(E)
	local C = require(script.Parent:WaitForChild("Config"))
	local okCR, CR = pcall(function() return require(script.Parent:WaitForChild("CharRigs", 10)) end) -- the v17 voxel boss and NPC rigs (2026-11-28)
	if okCR and CR then CR.start() else CR = nil end
	local RIGACT = { bossStart = "roar", bossSlam = "rear", bossSweep = "armflex", bossRings = "stomp", bossKnot = "shake", bossLose = "roar", bossHit = "look" } -- the rig's act per boss event: wake roar, slam hoist, sweep cleave, ring stomp, knot flinch
	local R, plr, gui, new, S, fit, panel, text, toast, sfx, shake, burst, tween = E.R, E.plr, E.gui, E.new, E.S, E.fit, E.panel, E.text, E.toast, E.sfx, E.shake, E.burst, E.tween
	local okEnd, ChapterEnd = pcall(require, script.Parent:WaitForChild("ChapterEnd", 10)) -- Finish Pass 2026-12-04: the Golem win ends Chapter One
	if okEnd and ChapterEnd then ChapterEnd.attach(E) end
	local INK, PINK, GOLD, MINT = E.INK, E.PINK, E.GOLD, E.MINT
	local AMBER, FIRE = Color3.fromRGB(255, 186, 92), Color3.fromRGB(255, 132, 56)
	-- two bosses share this client (server: Boss.DEFS): every Fx event carries the boss number last, use(id) switches to it
	local NAMES, TITLES = { "Warden", "KilnGolem" }, { "ROOT WARDEN", "KILN GOLEM" }
	local now, bases = 1, {}
	local function warden() return workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild(NAMES[now], true) end

	-- the boss frame (phase C, 2026-11-13): a smoked glass bar with the name in jelly and one glass segment per knot
	local bar = panel(gui, S(440, 74), S(640, 70), Vector2.new(0.5, 0.5), "pill") -- over the tip ribbon, which sits under it
	fit(bar, 440, 74)
	bar.Name, bar.Visible = "BossBar", false
	bar:GetPropertyChangedSignal("Visible"):Connect(function() game:GetService("Players").LocalPlayer:SetAttribute("BossFight", bar.Visible or nil) end) -- read by ToastManager and the camp pill (audit 2026-11-26 UI 9)
	local barTitle = text(bar, "ROOT WARDEN", UDim2.fromScale(0.8, 0.44), UDim2.fromScale(0.5, 0.3), Vector2.new(0.5, 0.5), Color3.fromRGB(236, 224, 255), 700, false)
	barTitle.Font = Enum.Font.FredokaOne -- Shared.JellyHUD turns this font into jelly letters
	local pips = {}
	for k = 1, 3 do
		local p = new("Frame", bar, { Size = UDim2.fromScale(0.27, 0.24), Position = UDim2.fromScale(0.21 + (k - 1) * 0.29, 0.72), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255, 0, 127), BorderSizePixel = 0, ZIndex = 3 })
		new("UICorner", p, { CornerRadius = UDim.new(0.4, 0) })
		new("UIStroke", p, { Color = Color3.fromRGB(255, 236, 190), Thickness = 1.5, Transparency = 0.3 })
		new("UIGradient", p, { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 150, 110)) }) -- a lit top edge, as on the glass pills
		pips[k] = p
	end
	for _, x in { -0.02, 1.02 } do -- a turquoise crystal spur at each end of the bar, like the ones on the Warden's back (Gemini, 2026-11-13: the bar had nothing of the boss in it)
		local spur = new("Frame", bar, { Size = UDim2.fromScale(0.07, 0.42), Position = UDim2.fromScale(x, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = Color3.fromRGB(155, 31, 232), BorderSizePixel = 0, ZIndex = 4 })
		new("UIAspectRatioConstraint", spur, { AspectRatio = 1 })
		new("UIStroke", spur, { Color = Color3.fromRGB(200, 255, 246), Thickness = 1.5 })
		new("UIGradient", spur, { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 200, 200)) })
	end
	-- the name lands big when the boss wakes
	local banner = text(gui, "ROOT WARDEN", S(520, 80), S(640, 182), Vector2.new(0.5, 0.5), AMBER, 700, false) -- top third, smaller: centred it covered the fight (full1119d 221 s, 2026-11-19)
	banner.Name, banner.Visible, banner.Font = "BossBanner", false, Enum.Font.FredokaOne
	local bannerScale = new("UIScale", banner, { Scale = 1 })
	game:GetService("RunService").Heartbeat:Connect(function() -- beside the dial while a Perfect Strike is up: at the top it lay on the strike's title
		if not bar.Visible then return end
		local hud = gui:FindFirstChild("CaveHud")
		local ps = hud and hud:FindFirstChild("PerfectStrike")
		bar.Position = S(640, 70) -- directive v10 re-run: the strike dial now hangs on the knot in the world with no title bar, so the boss bar keeps its place (Gemini: "kicked out of top-centre")
	end)
	local jump = text(gui, "JUMP!", S(420, 100), S(640, 238), Vector2.new(0.5, 0.5), PINK, 700, false) -- tour1128a 296 s: at 300 STEP ASIDE! sat on the KNOT CRACKED notice (the boss-fight toast lane, 0.6)
	jump.Visible, jump.Font = false, Enum.Font.FredokaOne
	new("UIStroke", jump, { Color = INK, Thickness = 4 })

	local base -- the boss's resting pivot
	local function use(id)
		if type(id) ~= "number" or id == now or not NAMES[id] then return end
		bases[now] = base
		now = id
		base = bases[now]
		barTitle.Text = TITLES[now]
	end
	local function floorAt(w) -- the point on the floor under the boss (its pivot is the middle of its body): attacks are drawn there
		local o = w.PrimaryPart.Position
		local rp = RaycastParams.new()
		rp.FilterDescendantsInstances = { w, plr.Character }
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local hit = workspace:Raycast(o, Vector3.new(0, -14, 0), rp)
		return Vector3.new(o.X, (hit and hit.Position.Y or o.Y - 3.6) + 0.15, o.Z)
	end
	local function crew(hide) -- directive v10: the crew pets stand back for the fight (a white pet beside the boss was taken for the boss)
		local PETS = require(script.Parent.Config).PETS
		for _, m in workspace:GetDescendants() do
			if m:IsA("Model") and PETS[m.Name] and not m:FindFirstAncestor("Hub") and not m:FindFirstAncestor("Caves") and not m:FindFirstAncestor("TrophyFX") then
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") then p.LocalTransparencyModifier = hide and 1 or 0 elseif p:IsA("Light") or p:IsA("BillboardGui") then p.Enabled = not hide end
				end
			end
		end
	end
	-- v10: while the boss bar is up the exploring HUD steps back (coins, the menu, the quest card, the map, the how-to card), so
	-- the boss and the strike dial own the picture
	-- directive v13 ("the camera stands at its feet"): while a boss fight runs and no strike dial is up, the view widens from 70
	-- to 82 degrees (E.vmHook.bossFov, added by PixelClient), the camera tips up toward its chest as it winds up a slam or a sweep,
	-- and a cool turquoise (Warden) or magma (Golem) rim light stands behind it, so its silhouette fills the frame head to toe
	local RunServiceB = game:GetService("RunService")
	local rim, tilt, tiltGoalUntil = nil, 0, 0
	E.vmHook.bossFov = 0
	R.Fx.OnClientEvent:Connect(function(kind)
		if kind == "bossSlam" or kind == "bossSweep" then tiltGoalUntil = os.clock() + 1.1 end
	end)
	RunServiceB:BindToRenderStep("BossFraming", Enum.RenderPriority.Camera.Value + 3, function(dt)
		local fight = bar.Visible
		local w = fight and warden()
		local busy = E.cave and E.cave.mgBusy
		E.vmHook.bossFov += (((fight and not busy) and 12 or 0) - E.vmHook.bossFov) * math.min(1, dt * 2.5)
		local tg = (fight and not busy and os.clock() < tiltGoalUntil) and math.rad(4) or 0
		tilt += (tg - tilt) * math.min(1, dt * (tg > tilt and 6 or 3))
		if math.abs(tilt) > 0.0005 then
			local cam = workspace.CurrentCamera
			cam.CFrame = cam.CFrame * CFrame.Angles(tilt, 0, 0)
		end
		if w and w.PrimaryPart then
			if not rim then
				rim = Instance.new("Part")
				rim.Name, rim.Anchored, rim.CanCollide, rim.CanQuery, rim.CanTouch, rim.Transparency, rim.Size = "BossRim", true, false, false, false, 1, Vector3.one
				local l = Instance.new("PointLight")
				l.Range, l.Brightness, l.Shadows = 26, 2.2, false
				l.Parent = rim
				local sl = Instance.new("SpotLight") -- round 2 (Gemini: "add a strong rim backlight"): a back light aimed past the boss at the player, so its edges glow
				sl.Name, sl.Face, sl.Angle, sl.Range, sl.Brightness, sl.Shadows = "RimSpot", Enum.NormalId.Front, 70, 44, 5, true
				sl.Parent = rim
				rim.Parent = workspace:FindFirstChild("ClientFX") or workspace
			end
			local h = E.hrp and E.hrp()
			local bp = w.PrimaryPart.Position
			local away = h and (bp - h.Position) * Vector3.new(1, 0, 1) or Vector3.zAxis
			away = away.Magnitude > 0.1 and away.Unit or Vector3.zAxis
			rim.CFrame = CFrame.lookAt(bp + away * 7 + Vector3.new(0, 7.5, 0), h and h.Position or bp) -- behind and above, facing the player
			local rc = now == 2 and Color3.fromRGB(255, 120, 50) or Color3.fromRGB(80, 230, 220)
			rim.PointLight.Color, rim.RimSpot.Color = rc, rc
			rim.PointLight.Enabled, rim.RimSpot.Enabled = true, true
		elseif rim then
			rim.PointLight.Enabled, rim.RimSpot.Enabled = false, false
		end
	end)
	local stepped = {}
	game:GetService("RunService"):BindToRenderStep("BossHudStepBack", Enum.RenderPriority.Last.Value + 20, function() -- last in the frame: the HUD's own code shows these again between two strikes
		local fight = bar.Visible
		for _, n in { "LeftColumn", "StepCard", "Minimap", "HowTo", "DepthGauge" } do
			local o = E.gui:FindFirstChild(n, true)
			if o then
				if fight then
					if o.Visible then
						stepped[o] = true
						o.Visible = false
					end
				elseif stepped[o] then
					stepped[o] = nil
					if n ~= "HowTo" then o.Visible = true end
				end
			end
		end
	end)
	local function eyes(on)
		crew(on)
		local w = warden()
		if not w then return end
		for _, p in w:GetDescendants() do
			if p.Name == "WardenEye" then
				p.Color = on and Color3.fromRGB(120, 255, 240) or Color3.fromRGB(24, 90, 96) -- awake: wide turquoise eyes (directive v10, the crystalline look)
				p.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
				p.Size = on and Vector3.new(1.1, 0.75, 0.1) or Vector3.new(0.9, 0.25, 0.1)
			end
		end
	end
	local function openDoor(animate)
		local caves = workspace:FindFirstChild("Caves")
		if not caves then return end
		for _, p in caves:GetDescendants() do
			if now == 1 and p:IsA("BasePart") and p:GetAttribute("GateDoor") then
				p.CanCollide = false
				if animate then tween(p, 1.2, { Transparency = 1 }) else p.Transparency = 1 end
				for _, l in p:GetChildren() do if l:IsA("PointLight") then l.Enabled = false end end
			end
		end
		local w = warden()
		if w and w.PrimaryPart then -- the Warden steps aside and nods off again
			base = base or w:GetPivot()
			w:PivotTo(base * CFrame.new(7, 0, 2) * CFrame.Angles(0, 0.5, 0))
		end
	end
	local function prompt(on) -- the Challenge prompt steps aside while the fight runs
		local w = warden()
		local pr = w and w.PrimaryPart and w.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
		if pr then pr.Enabled = on end
	end
	local TENT = { TentSide = true, TentStripe = true, TentBack = true, Door = true, Bedroll = true }
	local function tents(fade) -- Camp 1's tents step back while a fight runs: from the arena a tent roof cut across a quarter of the view (Orchestrator round 3)
		local cv = workspace:FindFirstChild("Caves")
		for _, d in cv and cv:GetDescendants() or {} do
			if d:IsA("BasePart") and TENT[d.Name] then d.LocalTransparencyModifier = fade and 0.85 or 0
			elseif d:IsA("Texture") and d.Parent and TENT[d.Parent.Name] then d.Transparency = fade and 0.85 or 0 end -- the panel's cream stripes: a Texture ignores LocalTransparencyModifier (Finish Pass: they stayed as white beams)
		end
	end
	local function resetKnots()
		local w = warden()
		if not w then return end
		for k = 1, 3 do
			local kn = w:FindFirstChild("Knot" .. k)
			if kn and kn.PrimaryPart then kn.PrimaryPart.Transparency = 0 end
		end
		for _, p in pips do p.BackgroundColor3 = Color3.fromRGB(255, 0, 127) end
		local old = w:FindFirstChild("Cracks")
		if old then old:Destroy() end
	end
	local function crackBody(n) -- each cracked knot splits the stone a little more (Gemini full1119j: "pristine until the last knot")
		local w = warden()
		local body = w and (w:FindFirstChild("WardenBody", true) or w.PrimaryPart)
		if not body then return end
		local f = w:FindFirstChild("Cracks") or Instance.new("Folder")
		f.Name, f.Parent = "Cracks", w
		local rnd = Random.new(n * 7)
		for _ = 1, 3 do
			local c = Instance.new("Part")
			c.Name, c.Material, c.Color = "Crack", Enum.Material.Neon, Color3.fromRGB(255, 170, 70)
			c.Size = Vector3.new(0.14, 1.2 + rnd:NextNumber() * 1.4, 0.08)
			c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow, c.Massless, c.Anchored = false, false, false, false, true, false
			local x, y = rnd:NextNumber(-0.4, 0.4) * body.Size.X, rnd:NextNumber(-0.35, 0.35) * body.Size.Y
			c.CFrame = body.CFrame * CFrame.new(x, y, -body.Size.Z / 2 - 0.03) * CFrame.Angles(0, 0, rnd:NextNumber(-0.9, 0.9))
			local wc = Instance.new("WeldConstraint")
			wc.Part0, wc.Part1, wc.Parent = body, c, c
			c.Parent = f
		end
	end

	local ID_AT = { bossPhase = 2, bossShatter = 1, bossStart = 2, bossKnot = 3, bossSlam = 2, bossWin = 3, bossLose = 1, bossLocked = 2, bossOpen = 1, bossHit = 2, bossDodge = 1, bossHold = 1, bossSweep = 3, bossRings = 2 }
	-- the Boss Awakening Cut (2026-11-29, vault Briefs/High-Craft Animations, Redo D; Director's Canvas, 1.2 s):
	--   Stalk (0-0.2 s): the arena dims (a grade on the camera), a low look up from the player's knees at the sleeping bulk
	--   Foreshadow (0.2-0.7 s): a crane swoops up a Bezier curve to its face, FOV 70 -> 52, the face held in depth of field
	--   Impact (0.7-0.9 s): the roar: its eye light flares (0.4 -> 4.5, then the fight's 2.2), a shock ring rolls out over the floor,
	--   trauma on the camera, the frame held on the face
	--   Settle (0.9-1.2 s): the camera eases back into the fight view and the grade lifts; the name banner slams in after it
	-- a cinematic veil: an invisible modal, so the HUD, the step card and every world prompt step away while a boss cut plays
	-- (forgeUI.cine keeps the modal scrim and blur off: the cut grades and focuses its own frame)
	local veil = Instance.new("Frame")
	veil.Name, veil.BackgroundTransparency, veil.Size, veil.Visible, veil.Active = "CineVeil", 1, UDim2.fromScale(1, 1), false, false
	veil.Parent = E.gui
	veil:SetAttribute("Modal", true)
	if E.vmHook.modals then table.insert(E.vmHook.modals, veil) end -- this module's E has no addModal: join the modal list itself
	local held = {}
	local function veiled(on)
		veil.Visible = on
		E.vmHook.cine = on or nil
		if on then E.vmHook.promptsQuietUntil = os.clock() + 2.4 end
		for _, n in { "BossBar", "BossPhaseBanner" } do -- the fight's own bar and banner shrink to nothing for the cut (anim doctor
			-- hudleak); not Visible (the bar's Visible is the BossFight flag) and not Position (a Heartbeat places the bar each frame)
			local o = E.gui:FindFirstChild(n)
			if o and n == "BossPhaseBanner" then -- it has its own pop UIScale: hide it plainly and bring it back after
				if on then held[o] = o.Visible o.Visible = false elseif held[o] ~= nil then o.Visible = held[o] held[o] = nil end
			elseif o then
				local sc = o:FindFirstChild("CineHide") or Instance.new("UIScale")
				sc.Name, sc.Scale = "CineHide", on and 0 or 1
				sc.Parent = o
			end
		end
	end
	local function wakeCut()
		local w = warden()
		local h = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") -- this module's E carries no hrp()
		if not (w and w.PrimaryPart and h) or (E.cave and E.cave.mgBusy) then plr:SetAttribute("BossWakeCut", "skip: " .. tostring(w) .. " " .. tostring(h) .. " busy=" .. tostring(E.cave and E.cave.mgBusy)) return end
		local okC, Cine = pcall(function() return require(script.Parent:WaitForChild("Cine", 5)) end)
		if not okC or not Cine then return end
		local cf, size = w:GetBoundingBox()
		if (h.Position - cf.Position).Magnitude > 160 then plr:SetAttribute("BossWakeCut", "skip: far") return end
		local RS = game:GetService("RunService")
		local cam = workspace.CurrentCamera
		local toP = (h.Position - cf.Position) * Vector3.new(1, 0, 1)
		toP = toP.Magnitude > 0.1 and toP.Unit or Vector3.zAxis
		local H = math.max(size.Y, 6)
		local face = cf.Position + Vector3.new(0, H * 0.42, 0) + toP * math.min(size.X, size.Z) * 0.3
		local feet = cf.Position - Vector3.new(0, H / 2, 0)
		local p0 = h.Position + toP * 2.5 + Vector3.new(0, -1.4, 0)
		local p3 = face + toP * math.max(9, H * 0.85) + Vector3.new(0, H * 0.08, 0)
		local hidden = {}
		for _, d in cam:GetDescendants() do if d:IsA("BasePart") then hidden[d] = d.LocalTransparencyModifier d.LocalTransparencyModifier = 1 end end -- the first-person pick and torch
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "BossWakeGrade"
		cc.Parent = cam
		local focus = Cine.focus(function() return face end, { far = 0.5 })
		local g = CR and CR.find and CR.BOSSNAME and CR.find(CR.BOSSNAME[now])
		local t0, flared, ring, slammed, wave, roared = os.clock(), false, nil, false, nil, false
		local name = CR and CR.BOSSNAME and CR.BOSSNAME[now]
		local function act(a) if name and CR.act then pcall(CR.act, name, a) end end
		veiled(true)
		act("rear") -- anticipation: the chest heaves up as the camera starts its climb
		Cine.mark("bossWake")
		local fov0 = cam.FieldOfView
		pcall(function() RS:UnbindFromRenderStep("BossWakeCut") end)
		RS:BindToRenderStep("BossWakeCut", Enum.RenderPriority.Camera.Value + 60, function()
			local t = os.clock() - t0
			local live = cam.CFrame
			local shot, fov
			if t < 0.2 then
				local a = Cine.smooth(t / 0.2)
				cc.Brightness, cc.Contrast = -0.14 * a, 0.14 * a
				shot, fov = CFrame.lookAt(p0, feet:Lerp(face, 0.45)), 70
			elseif t < 0.7 then
				local u = Cine.quintOut((t - 0.2) / 0.5)
				local lift = Vector3.new(0, H * 0.7, 0)
				local pos = Cine.bezier(p0, p0 + lift * 0.35, p3 + lift * 0.45, p3, u)
				shot, fov = CFrame.lookAt(pos, feet:Lerp(face, 0.45 + 0.55 * u)), 70 - 18 * u
			elseif t < 0.9 then
				if not flared then
					flared = true
					if g and g.eyeLight then g.eyeLight.Brightness = 4.5 end
					ring = Instance.new("Part")
					ring.Name, ring.Shape, ring.Material, ring.Color = "WakeRing", Enum.PartType.Cylinder, Enum.Material.Neon, now == 2 and Color3.fromRGB(255, 150, 70) or Color3.fromRGB(120, 255, 240)
					ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
					ring.Size, ring.CFrame = Vector3.new(0.3, 2, 2), CFrame.new(feet + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
					ring.Parent = workspace:FindFirstChild("ClientFX") or workspace
					shake(0.5)
				end
				local k = (t - 0.7) / 0.2
				shot, fov = CFrame.lookAt(p3, face) * Cine.shake(t, (1 - k) * 1.4, 7), 52 - 4 * math.sin(k * math.pi)
			elseif t < 1.45 then -- the arm slam: a beat of hold on the roar, then the slam, a ground wave and a crash-down
				if not slammed and t >= 1.0 then
					slammed = true
					act("stomp")
					Cine.mark("bossSlam")
					wave = Instance.new("Part")
					wave.Name, wave.Shape, wave.Material, wave.Color = "SlamWave", Enum.PartType.Cylinder, Enum.Material.Neon, now == 2 and Color3.fromRGB(255, 110, 40) or Color3.fromRGB(90, 255, 200)
					wave.Anchored, wave.CanCollide, wave.CanQuery, wave.CanTouch, wave.CastShadow = true, false, false, false, false
					wave.Size, wave.CFrame = Vector3.new(0.25, 3, 3), CFrame.new(feet + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2)
					wave.Parent = workspace:FindFirstChild("ClientFX") or workspace
					shake(0.8)
				end
				local k = math.clamp((t - 0.9) / 0.55, 0, 1)
				local drop = slammed and Cine.backOut(math.clamp((t - 1.0) / 0.25, 0, 1), 2) or 0
				shot = CFrame.lookAt(p3 - Vector3.new(0, H * 0.06 * drop, 0), face - Vector3.new(0, H * 0.12 * drop, 0)) * Cine.shake(t, slammed and (1 - k) * 2.2 or 0.3, 11)
				fov = 52 + (slammed and 7 * math.sin(math.clamp((t - 1.0) / 0.3, 0, 1) * math.pi) or 0) -- the FOV kick on impact
			else
				local u = Cine.smooth((t - 1.45) / 0.45) -- the settle arcs up and over back to the player's view (a straight lerp cut through the boss: a dark frame, p0b)
				local up = Vector3.new(0, H * 0.55, 0)
				local pos = Cine.bezier(p3, p3 + up, live.Position + up, live.Position, u)
				shot, fov = CFrame.new(pos) * CFrame.lookAt(p3, face).Rotation:Lerp(live.Rotation, u), 52 + (fov0 - 52) * u
				cc.Brightness, cc.Contrast = -0.14 * (1 - u), 0.14 * (1 - u)
			end
			if not roared and t >= 0.62 then roared = true act("roar") end -- the roar lands as the eyes flare (it reads a frame early)
			if wave then
				local k = math.clamp((t - 1.0) / 0.7, 0, 1)
				wave.Size = Vector3.new(0.25, 3 + k * H * 5, 3 + k * H * 5)
				wave.Transparency = 0.05 + k * 0.95
			end
			if ring then
				local k = math.clamp((t - 0.7) / 0.6, 0, 1)
				ring.Size = Vector3.new(0.3, 2 + k * H * 4, 2 + k * H * 4)
				ring.Transparency = 0.1 + k * 0.9
			end
			cam.CFrame, cam.FieldOfView = shot, fov
			if t >= 1.9 then
				RS:UnbindFromRenderStep("BossWakeCut")
				focus.stop()
				cc:Destroy()
				veiled(false)
				if ring then ring:Destroy() end
				if wave then wave:Destroy() end
				task.spawn(function() local R = game:GetService("RunService") R.RenderStepped:Wait() R.RenderStepped:Wait() for p in hidden do if p.Parent then p.LocalTransparencyModifier = 0 end end end) -- (0, not the value saved: a cut begun inside another saved 1 and hid the pick for good) two drawn frames on, once the view and the pick are back together (anim doctor: shown sooner they sat in the shot)
				plr:SetAttribute("BossWakeCut", string.format("done %.2f s", t))
			end
		end)
	end
	E.vmHook.bossWakeCut = wakeCut
	-- Director's Canvas pass 2 (2026-11-29): the fight's other turning points as staged cuts, on the wake cut's pattern (veil, focus,
	-- a camera bound after the camera step, rig acts, Cine.mark per beat):
	--   phase  ENRAGED / OVERDRIVE (1.1 / 1.2 s; marks bossPhase2, bossPhase3): "It seethes" (low, close) -> "ENRAGED" (a Bezier push
	--          to the chest, the roar, a red or white-hot ring at the feet, shake; OVERDRIVE adds a 6 degree Dutch roll) -> "Charge"
	--          (a shake as the roar plays on, the view settles home). Acts rear, roar.
	--   shatter the finisher (1.5 s; mark bossShatter): "Hold it" (a 0.12 s hitstop on a still frame) -> "Orbit" (a 140 degree sweep
	--          round the boss, FOV 62 -> 48) -> "Shatter" (glowing core shards burst, a white flash). Acts shake, roar.
	--   reveal the reward (2.2 s from the win; marks bossReveal, bossChest): "Roots tear" (a crane from the player to the Deep Gate
	--          as its roots fall away; the Kiln Golem: its cooling vent) -> "Relic!" (a push to the relic chest as it bursts gold).
	local function bossCut(kind, phase)
		local w = warden()
		local h = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if not (w and w.PrimaryPart and h) or (E.cave and E.cave.mgBusy) then return end
		local okC, Cine = pcall(function() return require(script.Parent:WaitForChild("Cine", 5)) end)
		if not okC or not Cine then return end
		local cf, size = w:GetBoundingBox()
		if (h.Position - cf.Position).Magnitude > 160 then return end
		local RS = game:GetService("RunService")
		local cam = workspace.CurrentCamera
		local toP = (h.Position - cf.Position) * Vector3.new(1, 0, 1)
		toP = toP.Magnitude > 0.1 and toP.Unit or Vector3.zAxis
		local side = toP:Cross(Vector3.yAxis).Unit
		local H = math.max(size.Y, 6)
		local r0 = math.min(size.X, size.Z) * 0.3
		local face = cf.Position + Vector3.new(0, H * 0.42, 0) + toP * r0
		local chest = cf.Position + Vector3.new(0, H * 0.12, 0) + toP * r0
		local feet = cf.Position - Vector3.new(0, H / 2, 0)
		local dur = kind == "phase" and (phase == 3 and 1.2 or 1.1) or (kind == "shatter" and 1.5 or 2.2)
		local hidden = {}
		for _, d in cam:GetDescendants() do if d:IsA("BasePart") then hidden[d] = d.LocalTransparencyModifier d.LocalTransparencyModifier = 1 end end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name, cc.Parent = "BossCutGrade", cam
		local gate
		if kind == "reveal" and now == 1 then
			for _, p in (workspace:FindFirstChild("Caves") and workspace.Caves:GetDescendants() or {}) do
				if p:IsA("BasePart") and p:GetAttribute("GateDoor") then gate = p.Position break end
			end
		end
		local subject = kind == "reveal" and (gate or feet) or face
		local focus = Cine.focus(function() return subject end, { far = 0.5 })
		local name = CR and CR.BOSSNAME and CR.BOSSNAME[now]
		local function act(a) if name and CR.act then pcall(CR.act, name, a) end end
		local hot = now == 2 and Color3.fromRGB(255, 110, 40) or Color3.fromRGB(255, 70, 90)
		if kind == "phase" and phase == 3 then hot = Color3.fromRGB(255, 236, 200) end
		local ring, fired, t0, fov0 = nil, {}, os.clock(), cam.FieldOfView
		local live0 = cam.CFrame
		local function once(k, fn) if not fired[k] then fired[k] = true fn() end end
		local function newRing(at, col)
			local r = Instance.new("Part")
			r.Name, r.Shape, r.Material, r.Color = "CutRing", Enum.PartType.Cylinder, Enum.Material.Neon, col
			r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch, r.CastShadow = true, false, false, false, false
			r.Size, r.CFrame = Vector3.new(0.3, 2, 2), CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			r.Parent = workspace:FindFirstChild("ClientFX") or workspace
			return r
		end
		veiled(true)
		Cine.mark(kind == "phase" and ("bossPhase" .. tostring(phase)) or (kind == "shatter" and "bossShatter" or "bossReveal"))
		pcall(function() RS:UnbindFromRenderStep("BossCut") end)
		RS:BindToRenderStep("BossCut", Enum.RenderPriority.Camera.Value + 60, function()
			local t = os.clock() - t0
			local live = cam.CFrame
			local shot, fov
			if kind == "phase" then
				local p0 = h.Position + toP * 2 + Vector3.new(0, -1.2, 0)
				local p3 = chest + toP * math.max(8, H * 0.75)
				once("rear", function() act("rear") end)
				if t < 0.3 then -- It seethes
					shot, fov = CFrame.lookAt(p0, chest), 70
					cc.Contrast, cc.TintColor = 0.15 * t / 0.3, Color3.new(1, 1, 1):Lerp(hot, 0.25 * t / 0.3)
				elseif t < 0.75 then -- ENRAGED / OVERDRIVE
					once("roar", function() act("roar") ring = newRing(feet, hot) shake(0.6) end)
					local u = Cine.quintOut((t - 0.3) / 0.45)
					local pos = Cine.bezier(p0, p0 + Vector3.new(0, H * 0.3, 0), p3 + side * 2, p3, u)
					shot = CFrame.lookAt(pos, chest:Lerp(face, u)) * Cine.shake(t, 1.6 * (1 - u * 0.5), 9) * CFrame.Angles(0, 0, phase == 3 and math.rad(6) * u or 0)
					fov = 70 - 14 * u
				else -- Charge
					once("stomp", function() shake(0.5) end) -- the roar plays on (2.1 s): a stomp act cut it off mid-pose and the jaw snapped 36 degrees (anim doctor rotpop)
					local u = Cine.smooth((t - 0.75) / (dur - 0.75))
					local hold = CFrame.lookAt(p3, face) * CFrame.Angles(0, 0, phase == 3 and math.rad(6) * (1 - u) or 0)
					shot, fov = hold:Lerp(live0, u), 56 + (fov0 - 56) * u
					cc.Contrast = 0.15 * (1 - u)
				end
			elseif kind == "shatter" then
				local R = H * 1.4
				local function orbit(a) local d = (toP * math.cos(a) + side * math.sin(a)) return cf.Position + d * R + Vector3.new(0, H * 0.25, 0) end
				if t < 0.25 then -- Hold it: a still frame, the world held
					once("hold", function() act("shake") end)
					shot, fov = CFrame.lookAt(orbit(0), face), 62
					cc.Saturation = -0.4 * math.min(1, t / 0.12)
				elseif t < 1.1 then -- Orbit
					local u = Cine.inOut((t - 0.25) / 0.85)
					shot, fov = CFrame.lookAt(orbit(math.rad(140) * u), face), 62 - 14 * u
					cc.Saturation = -0.4 * (1 - u)
				else -- Shatter
					once("burst", function()
						act("roar")
						for _, col in { Color3.fromRGB(120, 255, 240), Color3.fromRGB(255, 190, 80), Color3.new(1, 1, 1) } do pcall(burst, face, Vector3.yAxis, col, 18) end
						ring = newRing(feet, Color3.fromRGB(150, 255, 245))
						shake(0.9)
					end)
					local u = math.clamp((t - 1.1) / 0.4, 0, 1)
					cc.Brightness = 0.6 * (1 - u)
					shot, fov = CFrame.lookAt(orbit(math.rad(140)), face):Lerp(live0, Cine.smooth(u)) * Cine.shake(t, 1.2 * (1 - u), 11), 48 + (fov0 - 48) * u
				end
			else -- reveal
				local target = gate or (feet + Vector3.new(0, H * 0.2, 0))
				local p0 = h.Position + Vector3.new(0, 1.5, 0)
				local view = target + (toP + side * 0.6).Unit * 14 + Vector3.new(0, 5, 0)
				if t < 1.2 then -- Roots tear
					local u = Cine.quintOut(t / 1.2)
					local pos = Cine.bezier(p0, p0 + Vector3.new(0, 6, 0), view + Vector3.new(0, 4, 0), view, u)
					shot, fov = CFrame.lookAt(pos, target), 64 - 6 * u
				else -- Relic!
					once("chest", function() Cine.mark("bossChest") end)
					local box = workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild("BossRelicChest", true)
					local at = box and box:GetPivot().Position or target
					once("burst", function()
						if box then pcall(burst, at + Vector3.new(0, 1.5, 0), Vector3.yAxis, Color3.fromRGB(255, 214, 107), 24) ring = newRing(at, Color3.fromRGB(255, 214, 107)) end
					end)
					local u = Cine.smooth((t - 1.2) / 1.0)
					local push = CFrame.lookAt(view:Lerp(at + (view - at).Unit * 7, u), at:Lerp(at + Vector3.new(0, 1, 0), u))
					shot, fov = push, 58 - 8 * u
				end
			end
			if ring then
				local k = math.clamp((t - (kind == "shatter" and 1.1 or (kind == "reveal" and 1.2 or 0.3))) / 0.7, 0, 1)
				ring.Size = Vector3.new(0.3, 2 + k * H * 4, 2 + k * H * 4)
				ring.Transparency = 0.1 + 0.9 * k
			end
			cam.CFrame, cam.FieldOfView = shot, fov
			if t >= dur then
				RS:UnbindFromRenderStep("BossCut")
				focus.stop()
				cc:Destroy()
				cam.FieldOfView = fov0
				veiled(false)
				if ring then ring:Destroy() end
				task.spawn(function() local R = game:GetService("RunService") R.RenderStepped:Wait() R.RenderStepped:Wait() for p in hidden do if p.Parent then p.LocalTransparencyModifier = 0 end end end) -- (0, not the value saved: a cut begun inside another saved 1 and hid the pick for good) two drawn frames on, once the view and the pick are back together (anim doctor: shown sooner they sat in the shot)
			end
		end)
	end
	E.vmHook.bossCut = bossCut
	if game:GetService("RunService"):IsStudio() then -- test hook (spike/motion_verify.py bossfx): DevBossFx = "p2", "p3", "shatter" or "reveal"
		plr:GetAttributeChangedSignal("DevBossFx"):Connect(function()
			local v = plr:GetAttribute("DevBossFx")
			if not v then return end
			plr:SetAttribute("DevBossFx", nil)
			if v == "p2" or v == "p3" then bossCut("phase", v == "p2" and 2 or 3) else bossCut(v) end
		end)
	end
	if game:GetService("RunService"):IsStudio() then -- test hook (spike/motion_verify.py boss): DevBossWake plays the cut alone, even after a win
		plr:GetAttributeChangedSignal("DevBossWake"):Connect(function() if plr:GetAttribute("DevBossWake") then plr:SetAttribute("DevBossWake", nil) wakeCut() end end)
	end
	R.Fx.OnClientEvent:Connect(function(kind, a, b, c)
		if ID_AT[kind] then use(({ a, b, c })[ID_AT[kind]]) end
		if CR and RIGACT[kind] then CR.act(CR.BOSSNAME[now], RIGACT[kind]) end
		if kind == "bossPhase" and (a == 2 or a == 3) then task.spawn(bossCut, "phase", a) -- pass 2: the fight's turning points
		elseif kind == "bossShatter" then task.spawn(bossCut, "shatter")
		elseif kind == "bossWin" then task.delay(0.1, bossCut, "reveal") end
		if kind == "bossStart" then
			local w = warden()
			base = base or (w and w:GetPivot())
			if w and base then w:PivotTo(base) end -- up again after a win's slump
			resetKnots()
			prompt(false)
			tents(true)
			bar.Visible = true
			task.spawn(wakeCut)
			task.delay(1.95, function() -- after the whole wake cut (1.9 s), so the face shot is clean: the name slams in on a Back overshoot
				banner.Text, banner.Visible, bannerScale.Scale = TITLES[now], true, 1.7
				tween(bannerScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
				task.delay(1.2, function()
					tween(bannerScale, 0.2, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					task.delay(0.22, function() banner.Visible = false end)
				end)
			end)
			eyes(true)
			shake(0.6)
			sfx("breakRock", 0.5)
			local n = now
			task.delay(1.6, function() toast(n == 2 and "THE KILN GOLEM WAKES!  SEAL ITS 3 VENTS" or "THE ROOT WARDEN WAKES!  CRACK ITS 3 KNOTS", AMBER, true) end) -- directive v14: after the banner, so bar, banner and toast never stack
		elseif kind == "bossKnot" then
			for k = 1, math.clamp(3 - a, 0, 3) do pips[k].BackgroundColor3 = Color3.fromRGB(90, 80, 110) end -- a staggered crack takes two (2026-11-27)
			if b and b.PrimaryPart then
				burst(b.PrimaryPart.Position, Vector3.yAxis, AMBER, 40)
				b.PrimaryPart.Transparency = 1
			end
			sfx("breakRock", 0.8)
			crackBody(math.clamp(3 - a, 1, 3))
			toast(a > 0 and ("KNOT CRACKED!  " .. a .. " TO GO") or "THE LAST KNOT CRACKS!", MINT, true)
		elseif kind == "bossHold" then
			toast("The knot holds! Two PERFECT swings crack it", PINK, false)
		elseif kind == "bossSlam" then -- it rises, a ring spreads, then it lands at the server time `a`
			local w = warden()
			if not w or not w.PrimaryPart then return end
			base = base or w:GetPivot()
			local land = a
			jump.Text = "JUMP!"
			local ring = new("Part", workspace, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 1, 1), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = PINK, Transparency = 0.35,
				CFrame = CFrame.new(floorAt(w)) * CFrame.Angles(0, 0, math.pi / 2) })
			local conn
			conn = game:GetService("RunService").RenderStepped:Connect(function()
				local left = land - workspace:GetServerTimeNow()
				local k = math.clamp(1 - left / 1.1, 0, 1)
				w:PivotTo(base * CFrame.new(0, math.sin(k * math.pi * 0.5) * 2.2 * (left > 0 and 1 or 0), 0))
				ring.Size = Vector3.new(0.2, 2 + k * 44, 2 + k * 44)
				jump.Visible = left < 0.55 and left > -0.1
				if left <= 0 then
					conn:Disconnect()
					w:PivotTo(base)
					shake(0.8)
					sfx("breakRock", 0.6)
					burst(base.Position + Vector3.new(0, 1, 0), Vector3.yAxis, Color3.fromRGB(150, 120, 100), 50)
					local fl = floorAt(w) -- directive v10 (reference De5J8mwAd_1): crystal spikes erupt round it, one after another
					for i = 1, 8 do
						task.delay(i * 0.04, function()
							local ang = i / 8 * math.pi * 2
							local sp = new("Part", workspace, { Size = Vector3.new(1.1, 0.4, 1.1), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Glass,
								Color = now == 2 and Color3.fromRGB(255, 150, 60) or Color3.fromRGB(64, 224, 208), Transparency = 0.15,
								CFrame = CFrame.new(fl + Vector3.new(math.cos(ang) * 7, 0, math.sin(ang) * 7)) * CFrame.Angles(math.cos(ang) * 0.25, ang, math.sin(ang) * 0.25) })
							tween(sp, 0.16, { Size = Vector3.new(1.1, 5.5, 1.1) }, Enum.EasingStyle.Back)
							task.delay(0.7, function() tween(sp, 0.35, { Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }).Completed:Connect(function() sp:Destroy() end) end)
						end)
					end
					tween(ring, 0.4, { Transparency = 1 }).Completed:Connect(function() ring:Destroy() end)
					jump.Visible = false
				end
			end)
		elseif kind == "bossSweep" then -- a lane from the boss through where you stood glows, then roots (or flames) tear along it at the server time `a`
			local w = warden()
			if not w or not w.PrimaryPart then return end
			base = base or w:GetPivot()
			local land, dir, ATK, hot = a, b, C.BOSS_ATK, now == 2 and FIRE or PINK
			local len = (now == 2 and C.BOSS2 or C.BOSS).leash
			local o = floorAt(w)
			local lane = new("Part", workspace, { Size = Vector3.new(ATK.sweepW, 0.2, len), CFrame = CFrame.lookAt(o + dir * len / 2, o + dir * len), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = hot, Transparency = 0.8 })
			jump.Text = "STEP ASIDE!"
			sfx("swing", 0.5)
			local conn
			conn = game:GetService("RunService").RenderStepped:Connect(function()
				local left = land - workspace:GetServerTimeNow()
				local k = math.clamp(1 - left / ATK.sweepWind, 0, 1)
				lane.Transparency = 0.8 - k * 0.45 + math.sin(os.clock() * 18) * 0.05 -- brighter and flickering as it nears
				jump.Visible = left < 0.9 and left > -0.1
				if left <= 0 then
					conn:Disconnect()
					jump.Visible = false
					shake(0.7)
					sfx("breakRock", 0.7)
					for i = 1, 8 do -- spikes shoot up along the lane, the near ones first
						local at = o + dir * (i / 8 * len - 1.5) + dir:Cross(Vector3.yAxis) * ((i % 3) - 1) * ATK.sweepW * 0.25
						local sp = new("Part", workspace, { Size = Vector3.new(1.5, 0.4, 1.5), CFrame = CFrame.new(at) * CFrame.Angles(0, i, 0), Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
							Material = now == 2 and Enum.Material.Neon or Enum.Material.Wood, Color = now == 2 and FIRE or Color3.fromRGB(96, 66, 50) })
						task.delay(i * 0.03, function()
							local h = 5 + (i % 3) * 1.5
							tween(sp, 0.14, { Size = Vector3.new(1.5, h, 1.5), CFrame = CFrame.new(at + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0.12 * ((i % 3) - 1), i, 0) })
							burst(at, Vector3.yAxis, hot, 10)
							task.delay(0.5, function() tween(sp, 0.35, { Size = Vector3.new(1.2, 0.2, 1.2), CFrame = CFrame.new(at), Transparency = 1 }).Completed:Connect(function() sp:Destroy() end) end)
						end)
					end
					tween(lane, 0.45, { Transparency = 1 }).Completed:Connect(function() lane:Destroy() end)
				end
			end)
		elseif kind == "bossRings" then -- three bands round the boss, shown at once, land one after another from the server time `a`: stand in a gap
			local w = warden()
			if not w or not w.PrimaryPart then return end
			base = base or w:GetPivot()
			local t0, ATK, hot = a, C.BOSS_ATK, now == 2 and FIRE or Color3.fromRGB(255, 0, 127) -- magenta, not pale pink: at Brightness 2 the pink rings bloomed white over the floor (Gemini v10n_r7)
			local o = floorAt(w) - Vector3.new(0, 0.03, 0)
			local made = {}
			for k, r in ATK.rings do
				local d = 2 * r + ATK.ringW
				local p = new("Part", workspace, { Size = Vector3.new(d, 0.1, d), CFrame = CFrame.new(o), Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
				local sg = new("SurfaceGui", p, { Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 12, LightInfluence = 0, Brightness = 1.2 })
				local f = new("Frame", sg, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale((2 * r - ATK.ringW) / d, (2 * r - ATK.ringW) / d), BackgroundTransparency = 1 })
				new("UICorner", f, { CornerRadius = UDim.new(0.5, 0) })
				made[k] = { part = p, stroke = new("UIStroke", f, { Color = hot, Thickness = ATK.ringW * 12, Transparency = 0.75 }), r = r }
			end
			jump.Text = "FIND A GAP!"
			sfx("swing", 0.6)
			local conn
			conn = game:GetService("RunService").RenderStepped:Connect(function()
				local t = workspace:GetServerTimeNow()
				jump.Visible = t0 - t < 1 and t0 - t > -0.1
				local live = false
				for k, m in made do
					local left = t0 + (k - 1) * ATK.ringGap - t
					if not m.done then
						live = true
						m.stroke.Transparency = math.clamp(0.75 - (1 - left / ATK.ringWind) * 0.4, 0.3, 0.75) + math.sin(os.clock() * 16 + k) * 0.04
						if left <= 0 then
							m.done = true
							m.stroke.Color, m.stroke.Transparency = Color3.new(1, 1, 1), 0
							shake(0.45)
							sfx("breakRock", 0.7 + k * 0.12)
							for q = 0, 5 do burst(o + Vector3.new(math.cos(q * 1.05 + k) * m.r, 0.5, math.sin(q * 1.05 + k) * m.r), Vector3.yAxis, hot, 8) end
							tween(m.stroke, 0.4, { Transparency = 1 }).Completed:Connect(function() m.part:Destroy() end)
						end
					end
				end
				if not live then
					conn:Disconnect()
					jump.Visible = false
				end
			end)
		elseif kind == "bossHit" then
			toast(c == "sweep" and "SWEPT!  STEP OUT OF THE LANE" or c == "rings" and "CAUGHT!  STAND BETWEEN THE RINGS" or "SLAMMED!  JUMP WHEN IT LANDS", PINK, true)
		elseif kind == "bossDodge" then
			toast("DODGED!", MINT, false)
		elseif kind == "bossWin" then
			bar.Visible = false
			tents(false)
			eyes(false)
			local w0 = warden() -- this boss's own prompt: a later boss event changes which boss warden() finds (Codex review)
			local pr0 = w0 and w0.PrimaryPart and w0.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
			task.spawn(function() -- v16.1 (audit 8:32): no [F] Challenge over the defeat; it comes back once the win's notices have played
				local t0 = os.clock()
				task.wait(6.5)
				local okT, T = pcall(require, game:GetService("ReplicatedStorage").Shared:FindFirstChild("ToastManager"))
				while okT and T and T.busy and T.busy() and os.clock() - t0 < 14 do task.wait(0.5) end
				if not bar.Visible and pr0 then pr0.Enabled = true end -- not if a new fight has begun meanwhile
			end)
			openDoor(true)
			sfx("upgrade", 1)
			do -- the stone gives: a spill of basalt chunks rolls off the beaten boss (Gemini full1119k), client only, gone in 5 s
				local w = warden()
				local body = w and (w:FindFirstChild("WardenBody", true) or w.PrimaryPart)
				if body then
					local rnd = Random.new()
					for k = 1, 10 do
						local c = Instance.new("Part")
						local sz = rnd:NextNumber(0.5, 1.2)
						c.Name, c.Size, c.Color, c.Material = "Rubble", Vector3.new(sz, sz * rnd:NextNumber(0.6, 1), sz), Color3.fromRGB(46, 42, 58), Enum.Material.Slate
						c.CFrame = body.CFrame * CFrame.new(rnd:NextNumber(-2.5, 2.5), rnd:NextNumber(0, 2.5), rnd:NextNumber(-2.5, 2.5)) * CFrame.Angles(rnd:NextNumber(0, 6), rnd:NextNumber(0, 6), 0)
						c.CanQuery, c.CanTouch, c.CastShadow = false, false, true
						c.Parent = workspace
						c.AssemblyLinearVelocity = Vector3.new(rnd:NextNumber(-10, 10), rnd:NextNumber(8, 16), rnd:NextNumber(-10, 10))
						game:GetService("Debris"):AddItem(c, 5)
						if k % 3 == 0 then c.Material, c.Color = Enum.Material.Glass, Color3.fromRGB(0, 240, 255) end -- a few crystal shards in the spill
					end
				end
			end
			do -- directive v13 (Gemini round 1: the beaten boss stood as it fought): it sinks and bows forward over 1.4 s, eyes out
				local w = warden()
				if w then
					base = base or w:GetPivot()
					local from, t0 = base, os.clock()
					local slump = from * CFrame.new(0, -1.4, 0) * CFrame.Angles(-0.2, 0, 0)
					local conn
					conn = game:GetService("RunService").RenderStepped:Connect(function()
						local k = math.clamp((os.clock() - t0) / 1.4, 0, 1)
						if not w.Parent then conn:Disconnect() return end
						w:PivotTo(from:Lerp(slump, 1 - (1 - k) ^ 3))
						if k >= 1 then conn:Disconnect() end
					end)
				end
			end
			local won = now
			toast(won == 2 and "THE KILN GOLEM YIELDS!" or "THE DEEP GATE IS OPEN!", GOLD, true)
			task.delay(2.2, function() -- the reward: the 3D chest of the daily reward with the boss's name (the server has already paid)
				local chest = E.vmHook and E.vmHook.rewardChest
				-- a short title: "ROOT WARDEN CHEST" ran out of the ribbon and read "ROOT W" (Gemini full1122d 298 s)
				if chest then chest(a, b, ({ "WARDEN", "GOLEM" })[won] .. " CHEST", won == 2 and "The Kiln Golem yields its hoard!" or "The Deep Gate is open!") else toast("+" .. a .. " COINS  +" .. b .. " GEMS", GOLD, true) end
			end)
			task.delay(4.4, function()
				if won == 2 and okEnd and ChapterEnd then ChapterEnd.show(E) -- the chapter card after the chest (it promised a next camp that World 1 does not have)
				else toast(won == 2 and "Chapter One is yours. The deeper layers wait." or "LANTERN FOUND! Old Gran's first lost lantern", MINT, true) end
			end)
		elseif kind == "bossLose" then
			bar.Visible = false
			tents(false)
			eyes(false)
			prompt(true)
			local w = warden()
			if w and base then w:PivotTo(base) end
			resetKnots()
			toast(now == 2 and "The Golem pushed you back. Catch your breath and try again!" or "The Warden pushed you back. Catch your breath and try again!", PINK, true)
		elseif kind == "bossLocked" then
			toast("TOO TOUGH FOR THAT PICK. HOLD THE " .. string.upper(a) .. " (BOLT CAN FORGE IT)", PINK, true)
		elseif kind == "bossOpen" then
			toast(now == 2 and "The Golem sleeps. You have already beaten it." or "The Warden is asleep. The way to the Clay Caves is open for you.", MINT, false)
		end
	end)
	task.spawn(function() -- Finish Pass (open since 2026-11-28): from the stance spot outside a fight a camp tent filled the left third of the view; near the boss the tents step back too
		local faded, lastBar = false, false
		while true do
			task.wait(0.4)
			local fight, w = bar.Visible, warden()
			local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			local near = w ~= nil and hrp ~= nil and plr:GetAttribute("InCave") == true and (w:GetPivot().Position - hrp.Position).Magnitude < 26
			if not fight and (near ~= faded or lastBar) then faded = near tents(near) end -- after a fight its own tents(false) ran: set them again
			lastBar = fight
		end
	end)
	-- a returning player who already won: the door is open for them
	task.spawn(function()
		while true do
			local st = E.getState()
			if st and st.tips and st.tips.gate1 and plr:GetAttribute("InCave") then
				openDoor(false)
				break
			end
			task.wait(2)
		end
	end)
end

return M
