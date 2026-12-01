-- DeathScreen (ReplicatedStorage.Shared.DeathScreen), started by PixelClient: the defeat screens (the user, 2026-11-10: the
-- death screen was a bare line of text; then "improve the death screen / caught screen").
--   death   E.vmHook.death(lost, why), when the server has woken us at Camp 1 after a fall ("fell") or a faint in the lake:
--           the view tumbles, the dark closes in from the edges with drifting soot, the HUD steps away, and a card shows a
--           snuffed lantern, the lost ore counting down and a bar that fills while you wake. Then embers at the campfire.
--   grabbed Fx "grabbed" (a Gloomling holds you for a few seconds): soot presses in from the edges, a card counts the hold
--           down and tells you to flare (R). It ends on a rescue or on the catch.
--   caught  Fx "caught" (it took ore): the card shows what it took and the golden shield running out.
-- cave.caughtUI tells Shared.GloomClient these cards replace its toasts.
local M = {}

function M.start(E)
	local RunService = game:GetService("RunService")
	local new, text, tween, top, C = E.new, E.text, E.tween, E.top, E.C
	local DARK, SOOT, PLUM, EDGE = Color3.fromRGB(22, 14, 36), Color3.fromRGB(60, 38, 92), Color3.fromRGB(44, 30, 64), Color3.fromRGB(128, 100, 176)
	local GOLD, PINK, MINT = E.GOLD, E.PINK, E.MINT
	local calm = false
	pcall(function() calm = game:GetService("GuiService").ReducedMotionEnabled end)
	local UIS = game:GetService("UserInputService")
	local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled -- a phone has no R key: name the flare button instead

	local layer = new("Frame", top, { Name = "DeathScreen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = DARK, BackgroundTransparency = 1, Visible = false, ZIndex = 60 })
	local edges = {}
	for i, rot in { 0, 180, 90, 270 } do -- four soft bands of dark that close in from the edges
		local f = new("Frame", layer, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = SOOT, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 61 })
		new("UIGradient", f, { Rotation = rot, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(1, 1) }) })
		edges[i] = f
	end
	local function soot(n, color)
		if calm then return end
		for _ = 1, n do -- small dark flakes drift from the edges to the middle
			local a = math.random() * math.pi * 2
			local s = math.random(6, 16)
			local p = new("Frame", layer, { Size = UDim2.fromOffset(s, s), Position = UDim2.fromScale(0.5 + math.cos(a) * 0.62, 0.5 + math.sin(a) * 0.62), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = (color or SOOT):Lerp(Color3.new(0, 0, 0), math.random() * 0.5), BorderSizePixel = 0, Rotation = math.random(0, 90), ZIndex = 62 })
			tween(p, 1.1 + math.random() * 0.8, { Position = UDim2.fromScale(0.5 + math.cos(a) * 0.2, 0.5 + math.sin(a) * 0.2), BackgroundTransparency = 1, Rotation = p.Rotation + 180 }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
			task.delay(2, function() p:Destroy() end)
		end
	end
	-- Master Directive v15 (@neochampy DgEHgjvNcDm, frame 5): on a fall, a faint, a grab or a catch, sharp crimson-plum
	-- fracture lines creep in from the four edges as if the screen's glass cracks (behind the card at 63; HatchSignature's
	-- edge-crack segments, thinner and with side branches). With reduced motion they are simply there, no creep.
	local shatter = new("CanvasGroup", layer, { Name = "Shatter", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, Visible = false, ZIndex = 62 })
	local tints = {}
	for i, rot in { 0, 180, 90, 270 } do -- round 2 (Gemini v15_r1 3/10: thin scribbles over an untinted scene): a crimson tint closes in from every edge
		local tint = new("Frame", shatter, { Name = "Tint" .. i, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(150, 14, 46), BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 62 })
		tints[i] = tint
		new("UIGradient", tint, { Rotation = rot, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.22, 0.9), NumberSequenceKeypoint.new(0.38, 1), NumberSequenceKeypoint.new(1, 1) }) })
	end
	-- the cracks are four edge sprites (art/pd_ui_cracks.py; Roblox Build Conventions 2026-12-01: a picture, not the 500 square
	-- Frames of before), each revealed from its own edge inward by sliding a UIGradient's hard edge across it
	local CRACK = C.UI_BRASS and C.UI_BRASS.crack or {}
	local crackEdges = {}
	for _, d in { { "left", 0, 1 }, { "right", 0, -1 }, { "top", 90, 1 }, { "bottom", 90, -1 } } do
		local img = new("ImageLabel", shatter, { Name = "Crack_" .. d[1], Image = CRACK[d[1]] or "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ZIndex = 62 })
		local seq = d[3] > 0 and NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.97, 0), NumberSequenceKeypoint.new(1, 1) })
			or NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.03, 0), NumberSequenceKeypoint.new(1, 0) })
		table.insert(crackEdges, { g = new("UIGradient", img, { Rotation = d[2], Transparency = seq }), x = d[2] == 0, s = d[3] })
	end
	local crackT0, crackOn, crackBack = 0, false, nil
	local function placeCracks(u) -- u = how far in from its edge each crack shows (0 none, 1 all of it)
		for _, e in crackEdges do
			local o = e.s > 0 and (u - 1) or (1 - u)
			e.g.Offset = e.x and Vector2.new(o, 0) or Vector2.new(0, o)
		end
	end
	RunService.Heartbeat:Connect(function()
		if crackBack then -- the cracks draw back from their tips to the edges (the CanvasGroup's GroupTransparency did not hide them: Studio drew it as a plain frame, show1130)
			local u = 1 - math.clamp((os.clock() - crackBack) / 0.45, 0, 1)
			placeCracks(u)
			if u <= 0 then crackBack = nil shatter.Visible = false end
			return
		end
		if not crackOn then return end
		local u = calm and 1 or math.clamp((os.clock() - crackT0) / 0.65, 0, 1)
		placeCracks(u)
		if u >= 1 then crackOn = false end
	end)
	local crackGen = 0
	local function cracks(on, fade) -- fade: the death's cracks are a flash under the 3D cut, not a pane over it (show1130: they hid the lunge)
		crackGen += 1
		crackBack = nil
		if on then
			shatter.Visible, shatter.GroupTransparency = true, 0.05
			for _, t in tints do t.BackgroundTransparency = fade and 0.45 or 0 end
			crackT0, crackOn = os.clock(), true
			placeCracks(calm and 1 or 0)
			local g = crackGen
			if fade then task.delay(0.25, function() -- the death: a flash under the 3D cut, gone by the snuffed lantern
				if g ~= crackGen then return end
				crackOn, crackBack = false, os.clock()
				for _, t in tints do tween(t, fade, { BackgroundTransparency = 1 }) end
			end) end
		else
			crackOn = false
			tween(shatter, 0.35, { GroupTransparency = 1 })
			for _, t in tints do tween(t, 0.35, { BackgroundTransparency = 1 }) end
		end
	end
	-- one card for all three screens: a dark glass plate with a soft edge, an icon, a title, a big line, a note and a bar
	local card = new("Frame", layer, { Size = UDim2.fromScale(0.36, 0.4), Position = UDim2.fromScale(0.5, 0.48), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = PLUM, BackgroundTransparency = 0.06, BorderSizePixel = 0, Visible = false, ZIndex = 63 })
	new("UIAspectRatioConstraint", card, { AspectRatio = 1.75 })
	new("UICorner", card, { CornerRadius = UDim.new(0.09, 0) })
	local stroke = new("UIStroke", card, { Color = EDGE, Thickness = 3 })
	local scale = new("UIScale", card, { Scale = 1 })
	local function block(parent, size, pos, color, z)
		local f = new("Frame", parent, { Size = size, Position = pos, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z or 64 })
		new("UICorner", f, { CornerRadius = UDim.new(0.18, 0) })
		return f
	end
	-- the icon: a small voxel lantern (cap, glass, base) whose wick is lit or snuffed
	local icon = new("Frame", card, { Size = UDim2.fromScale(0.16, 0.3), Position = UDim2.fromScale(0.5, 0.19), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 64 })
	new("UIAspectRatioConstraint", icon, { AspectRatio = 0.8 })
	local CREAM = Color3.fromRGB(255, 235, 175) -- a pale lantern: the lilac one sank into the card
	block(icon, UDim2.fromScale(0.5, 0.12), UDim2.fromScale(0.5, 0.06), CREAM)
	block(icon, UDim2.fromScale(0.86, 0.14), UDim2.fromScale(0.5, 0.2), CREAM)
	local glass = block(icon, UDim2.fromScale(0.7, 0.52), UDim2.fromScale(0.5, 0.53), Color3.fromRGB(104, 88, 140))
	block(icon, UDim2.fromScale(0.86, 0.14), UDim2.fromScale(0.5, 0.88), CREAM)
	local wick = block(glass, UDim2.fromScale(0.34, 0.5), UDim2.fromScale(0.5, 0.58), GOLD, 65)
	local title = text(card, "", UDim2.fromScale(0.88, 0.17), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5), E.LILAC, 700)
	local big = text(card, "", UDim2.fromScale(0.8, 0.17), UDim2.fromScale(0.5, 0.63), Vector2.new(0.5, 0.5), PINK, 700, false)
	local note = text(card, "", UDim2.fromScale(0.84, 0.13), UDim2.fromScale(0.5, 0.785), Vector2.new(0.5, 0.5), E.CREAM, 700, false) -- 0.1 (was 0.085) and the grab cards at scale 0.7 (was 0.62): their note read as micro-text (Orchestrator round 2)
	title.ZIndex, big.ZIndex, note.ZIndex = 64, 64, 64
	local caps = {}
	for _, l in { title, note } do caps[l] = new("UITextSizeConstraint", l, { MinTextSize = 14 }) end
	note.TextWrapped = true -- the hint may take two lines instead of one squeezed hairline (Orchestrator final grade) -- never micro-text on the grab cards (Orchestrator round 3)
	if E.GLASS then -- cut-glass kit: the big line is jelly, taking each screen's own colour and landing with a pop
		big.Size = UDim2.fromScale(0.86, 0.22)
		require(script.Parent:WaitForChild("JellyText")).mirror(big, { color = PINK, followColor = true, popOnChange = true, glow = true, maxLen = 26 })
	end
	local track = block(card, UDim2.fromScale(0.7, 0.05), UDim2.fromScale(0.5, 0.9), Color3.fromRGB(84, 64, 112))
	local fill = new("Frame", track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 65 })
	new("UICorner", fill, { CornerRadius = UDim.new(0.5, 0) })

	local playing = false -- the death screen is up (declared here: show and hide below read it)
	local token = 0 -- every show takes a new number: a later screen cancels an earlier one's timers
	local function show(opts)
		token += 1
		local my = token
		layer.Visible, card.Visible = true, true
		cracks(opts.shatter == true, opts.crackFade)
		E.vmHook.cardUp = true
		if opts.hud == false then E.gui.Enabled = false end
		title.Text, title.TextColor3 = opts.title, opts.titleColor or E.LILAC
		big.Text, big.TextColor3 = opts.big or "", opts.bigColor or PINK
		note.Text = opts.note or ""
		local short = workspace.CurrentCamera.ViewportSize.Y < 520 -- a phone in landscape (~390 px tall): 14 px could not fit the note in the small grab card and it ran out of it (v15 text scan); 12 there, 14 on bigger screens
		caps[note].MinTextSize, caps[title].MinTextSize = short and 12 or 14, short and 12 or 14
		stroke.Color, fill.BackgroundColor3 = opts.edge or EDGE, opts.bar or GOLD
		wick.BackgroundColor3, wick.Size = opts.lit and GOLD or Color3.fromRGB(86, 80, 96), opts.lit and UDim2.fromScale(0.34, 0.5) or UDim2.fromScale(0.2, 0.2)
		card.Position = UDim2.fromScale(0.5, opts.y or 0.48)
		scale.Scale = 0.8
		tween(scale, 0.3, { Scale = short and math.max(opts.scale or 1, 0.95) or opts.scale or 1 }, Enum.EasingStyle.Back) -- a phone gets the small cards near full size
		fill.Size = UDim2.fromScale(opts.drain and 1 or 0, 1)
		tween(fill, opts.secs, { Size = UDim2.fromScale(opts.drain and 0 or 1, 1) }, Enum.EasingStyle.Linear)
		tween(layer, 0.4, { BackgroundTransparency = opts.dark or 1 })
		for _, f in edges do
			f.BackgroundColor3 = opts.edgeColor or SOOT
			tween(f, 0.3, { BackgroundTransparency = opts.edges or 0 })
		end
		return my
	end
	local function hide(my, after)
		if my ~= token then return end
		cracks(false)
		tween(scale, 0.2, { Scale = scale.Scale * 0.9 }) -- shrinks as it goes (0.85 grew the death's 0.5 caption)
		tween(layer, after or 0.5, { BackgroundTransparency = 1 })
		for _, f in edges do tween(f, after or 0.5, { BackgroundTransparency = 1 }) end
		task.delay(0.2, function() if my == token then card.Visible = false end end)
		task.delay((after or 0.5) + 0.05, function()
			if my == token then
				layer.Visible = false
				E.vmHook.cardUp = false
				if not playing then E.gui.Enabled = true end
			end
		end)
	end

	local tumbleAt = -10
	RunService:BindToRenderStep("PD_DeathTumble", Enum.RenderPriority.Camera.Value + 3, function()
		local t = (os.clock() - tumbleAt) / 0.9
		if t >= 1 or calm then return end
		local k = (1 - t) ^ 2 -- the view rolls over and looks up at the way we fell, then settles
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame * CFrame.Angles(0.9 * k, 0, 1.4 * k * math.sin(t * 5))
	end)

	-- Director's Canvas pass 2 (2026-11-29): the death as a 2.2 s staged 3D sequence (marks gloomLunge, gloomSnuff, gloomAwake):
	--   "Shadow lunge" (0-0.4 s): a soot shape with two pink eyes flies at the lens (anticipation: it rears back first), shake.
	--   "Lantern snuffed" (0.4-1.0 s): a 0.1 s hitstop on the impact, then soot drifts across the view in 3D and the light dies.
	--   "Wake at camp" (1.0-2.2 s): the view cranes up and round onto the camp's fire (the server has already moved you there),
	--   the depth of field locks on the flames as embers re-ignite, the field of view eases 70 -> 55 and back. The card shrinks to a
	--   caption under it (title and the lost ore). Bound after the camera step; never longer than 2.2 s (input is already free).
	local Cine
	do local ok, m = pcall(function() return require(script.Parent:WaitForChild("Cine", 3)) end) if ok then Cine = m end end
	local function deathCut()
		local cam = workspace.CurrentCamera
		local h = E.hrp()
		if calm or not Cine or not h then tumbleAt = os.clock() return end
		local set = Instance.new("Folder")
		set.Name, set.Parent = "DeathCut", workspace:FindFirstChild("ClientFX") or workspace
		local hidVm = {} -- the first-person pick and torch ride the camera: hidden for the cut (they floated in the campfire dolly and snapped back at its end: anim doctor)
		for _, d in cam:GetDescendants() do if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 table.insert(hidVm, d) end end -- (all of them: a cut cut short by the next keeps none hidden for good)
		local function part(sz, col, mat, tr)
			local q = Instance.new("Part")
			q.Size, q.Color, q.Material, q.Transparency = sz, col, mat or Enum.Material.SmoothPlastic, tr or 0
			q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
			q.Parent = set
			return q
		end
		local body = part(Vector3.new(3.8, 4.8, 1), Color3.fromRGB(10, 6, 16)) -- bigger, with a crimson rim: at 2.6 x 3.4 the lunge read as a speck (Gemini ev2 4/10)
		local rimH = Instance.new("Highlight")
		rimH.FillTransparency, rimH.OutlineColor, rimH.OutlineTransparency, rimH.DepthMode, rimH.Parent = 1, Color3.fromRGB(255, 70, 130), 0, Enum.HighlightDepthMode.AlwaysOnTop, body
		local limbs = {} -- horns and reaching claws: a plain slab read as a door, not a creature (Gemini ev4)
		for _, d in { { -1.3, 2.9, 0.6, 1.6, 0.55 }, { 1.3, 2.9, 0.6, 1.6, -0.55 }, { -2.5, 0.4, 0.7, 2.6, 1.0 }, { 2.5, 0.4, 0.7, 2.6, -1.0 }, { -2.9, -1.0, 0.45, 1.5, 1.6 }, { 2.9, -1.0, 0.45, 1.5, -1.6 } } do
			local q = part(Vector3.new(d[3], d[4], 0.6), Color3.fromRGB(10, 6, 16))
			table.insert(limbs, { q, CFrame.new(d[1], d[2], 0) * CFrame.Angles(0, 0, d[5]) })
		end
		local eyeL = part(Vector3.new(0.7, 0.36, 0.1), Color3.fromRGB(255, 80, 170), Enum.Material.Neon)
		local eyeR = part(Vector3.new(0.7, 0.36, 0.1), Color3.fromRGB(255, 80, 170), Enum.Material.Neon)
		-- the real voxel Gloomling (Shared.CharRigs), grown to 6.4 studs, lunges instead of the slab (overhaul v2 Phase 5, 2026-12-01:
		-- "the slab with thin claws still reads as a door"); the slab stays as the fallback if the rig cannot be built
		local okCR, CR = pcall(function() return require(script.Parent:WaitForChild("CharRigs", 1)) end)
		local rig = okCR and CR and (select(2, pcall(CR.make, "Gloomling", 7.2))) or nil
		if typeof(rig) ~= "Instance" then rig = nil end
		if rig then
			rig.Parent = set
			pcall(CR.play, rig, "roar")
			local hl = Instance.new("Highlight")
			hl.FillColor, hl.FillTransparency, hl.OutlineColor, hl.OutlineTransparency, hl.DepthMode = Color3.fromRGB(70, 10, 34), 0.62, Color3.fromRGB(255, 96, 156), 0, Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = rig
			local back = Instance.new("PointLight") -- a crimson back light carves its horns and claws out of the dark
			back.Color, back.Range, back.Brightness, back.Shadows = Color3.fromRGB(255, 60, 110), 14, 2.2, false
			back.Parent = rig.PrimaryPart or rig:FindFirstChildWhichIsA("BasePart", true)
			body.Transparency, eyeL.Transparency, eyeR.Transparency, rimH.Enabled = 1, 1, 1, false
			for _, l in limbs do l[1].Transparency = 1 end
		end
		local sootP = {}
		for i = 1, 18 do sootP[i] = part(Vector3.one * (0.12 + (i % 4) * 0.06), Color3.fromRGB(14, 10, 20), nil, 1) end
		local caves = workspace:FindFirstChild("Caves")
		local fire = caves and (caves:FindFirstChild("HearthBase", true) or caves:FindFirstChild("Campfire", true))
		local fireP = fire and (fire:IsA("Model") and fire:GetPivot().Position or fire.Position) or (h.Position + h.CFrame.LookVector * 5 - Vector3.new(0, 2, 0))
		local start, fov0, t0, beat = cam.CFrame, cam.FieldOfView, os.clock(), 0
		local focus
		local emb = false
		local RS = game:GetService("RunService")
		pcall(function() RS:UnbindFromRenderStep("PD_DeathCut") end)
		RS:BindToRenderStep("PD_DeathCut", Enum.RenderPriority.Camera.Value + 60, function(dt)
			local t = os.clock() - t0
			local b = (t < 0.4 and 1) or (t < 1.0 and 2) or 3
			if b ~= beat then
				beat = b
				Cine.mark(({ "gloomLunge", "gloomSnuff", "gloomAwake" })[b])
				if b == 3 then focus = Cine.focus(function() return fireP end, { far = 0.6 }) end
			end
			if b == 1 then
				local u = t / 0.4
				local d = u < 0.25 and (12 + 2 * math.sin(u / 0.25 * math.pi)) or (12 - 10.6 * ((u - 0.25) / 0.75) ^ 2.2) -- rears back, then the lunge
				local at = start * CFrame.new(0, -0.2, -d)
				body.CFrame = at * CFrame.Angles(0, 0, math.sin(t * 30) * 0.08)
				for _, l in limbs do l[1].CFrame = body.CFrame * l[2] * CFrame.Angles(0, 0, math.sin(t * 24 + l[2].X) * 0.25) end -- the claws flex as it comes
				eyeL.CFrame, eyeR.CFrame = at * CFrame.new(-0.8, 1.3, -0.55), at * CFrame.new(0.8, 1.3, -0.55)
				if rig and rig.Parent then -- faces the lens, its feet under the frame, the limbs flail as it comes
					rig:PivotTo(at * CFrame.Angles(0, math.pi, math.sin(t * 30) * 0.08) * CFrame.new(0, -3.4 + CR.ROOT_Y * rig:GetScale(), 0))
					pcall(CR.animate, rig, t, dt or 1 / 60, true)
				end
				cam.CFrame = start * Cine.shake(t, 0.6 * u, 17)
			elseif b == 2 then
				if body.Parent then body:Destroy() eyeL:Destroy() eyeR:Destroy() for _, l in limbs do l[1]:Destroy() end if rig then rig:Destroy() end end
				local u = math.max(0, t - 0.5) / 0.5 -- the first 0.1 s is held still: the hitstop
				for i, s in sootP do
					local a = i * 2.39
					s.CFrame = start * CFrame.new(math.cos(a) * (0.6 + (i % 5) * 0.5), math.sin(a * 1.3) * 0.8 - u * 0.6, -2.4 - (i % 4) * 0.7) * CFrame.Angles(u * 2 + i, u, 0)
					s.Transparency = 0.15 + 0.6 * u
				end
				cam.CFrame = start * CFrame.Angles(0, 0, t < 0.5 and 0.18 or 0.18 * (1 - u))
				cam.FieldOfView = fov0
			else
				local u = Cine.inOut(math.min(1, (t - 1.0) / 1.0))
				local eye = h.Position + Vector3.new(0, 1.5, 0)
				local flat = (eye - fireP) * Vector3.new(1, 0, 1)
				if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, 6) end
				local view = fireP + flat.Unit * 9 + Vector3.new(0, 4.2, 0) -- the camp round the fire, not the flame alone (Gemini ev2: an unreadable close-up)
				local pos = Cine.bezier(eye, eye + Vector3.new(0, 3, 0), view + Vector3.new(0, 2.5, 0), view, u)
				cam.CFrame = CFrame.lookAt(pos, fireP + Vector3.new(0, 1, 0))
				cam.FieldOfView = fov0 - 8 * math.sin(math.min(1, (t - 1.0) / 1.2) * math.pi)
				for _, s in sootP do s.Transparency = math.min(1, s.Transparency + 0.05) end
				if not emb and t > 1.3 then emb = true if E.burst then pcall(E.burst, fireP + Vector3.new(0, 1, 0), Vector3.yAxis, Color3.fromRGB(255, 170, 84), 30) end end
			end
			if t >= 2.2 then
				RS:UnbindFromRenderStep("PD_DeathCut")
				if focus then focus.stop() end
				cam.FieldOfView = fov0
				set:Destroy()
				task.spawn(function() RS.RenderStepped:Wait() RS.RenderStepped:Wait() for _, d in hidVm do if d.Parent then d.LocalTransparencyModifier = 0 end end end) -- two drawn frames on, once the view is back at the eye
			end
		end)
	end

	E.vmHook.death = function(lost, why)
		if playing then return end
		playing = true
		lost = lost or 0
		deathCut()
		E.sfx("land", 0.6)
		local my = show({ shatter = true, title = why == "fell" and "LOST TO THE GLOOM" or "THE LAKE TOOK YOU", big = lost > 0 and ("-" .. E.commas(lost) .. " ORE") or "NOTHING LOST",
			note = "Waking by the campfire...", secs = 2.2, dark = 1, edges = 0.6, y = 0.9, scale = 0.5, crackFade = 0.45 }) -- dark 1: the layer's own fill (0 made it opaque and blacked out the 3D beats, show1130) -- a caption under the 3D sequence, not a card over it
		E.gui.Enabled = false -- at once (was 0.4 s: the HUD sat on the start of the 3D cut, anim doctor hudleak); the card is on the top layer
		card.Visible = false -- the lunge and the snuffed lantern own the screen; the caption comes with the wake at camp (show1130: the card covered the beats)
		task.delay(0.4, function() if my == token then for _, f in edges do tween(f, 0.5, { BackgroundTransparency = 1 }) end end end)
		task.delay(1.35, function()
			if my ~= token then return end
			local k = workspace.CurrentCamera.ViewportSize.Y < 520 and 0.95 or 0.5 -- a phone keeps its near-full-size card (show)
			card.Visible, scale.Scale = true, k * 0.8
			tween(scale, 0.25, { Scale = k }, Enum.EasingStyle.Back)
		end)
		task.delay(1.4, function()
			E.sfx("error", 0.7)
			if lost > 0 then -- the lost ore counts down to nothing
				local t0 = os.clock()
				while os.clock() - t0 < 0.9 and my == token do
					big.Text = "-" .. E.commas(math.ceil(lost * (1 - (os.clock() - t0) / 0.9))) .. " ORE"
					task.wait(0.04)
				end
				if my == token then big.Text = "-" .. E.commas(lost) .. " ORE" end
			end
		end)
		task.delay(2.25, function()
			playing = false
			hide(my, 0.5)
		end)
		task.delay(2.6, function() -- the HUD after the game camera has settled at camp: at 2.25 its world markers swept across the screen (anim doctor pop)
			if not playing then E.gui.Enabled = true end
		end)
	end
	E.vmHook.deathPlaying = function() return playing end
	if RunService:IsStudio() then -- test hook (spike/motion_verify.py death): DevDeath = true plays the death sequence alone
		E.plr:GetAttributeChangedSignal("DevDeath"):Connect(function()
			if E.plr:GetAttribute("DevDeath") then E.plr:SetAttribute("DevDeath", nil) E.vmHook.death(120, "fell") end
		end)
	end

	-- the Gloomling screens
	if E.cave then E.cave.caughtUI = true end
	E.R.Fx.OnClientEvent:Connect(function(kind, a, b)
		if playing then return end
		if kind == "grabbed" then
			local secs = a or C.GLOOM.grab
			soot(16)
			local my = show({ shatter = true, title = "GRABBED!", titleColor = PINK, big = touch and "TAP THE FLARE!" or "FLARE NOW   [ R ]", bigColor = GOLD, note = "a friend can free you", secs = secs, drain = true,
				bar = PINK, edge = PINK, lit = true, y = 0.62, scale = 0.7, dark = 0.82, edges = 0.15 }) -- pass 2: the HUD (and its flare slot) stays up: the player must be able to flare out of it -- low and small: centred it hid the Gloomling and the boss arena (Gemini full1119h)
			task.spawn(function() -- the plate shivers while it holds you
				while my == token and layer.Visible do
					card.Rotation = calm and 0 or math.noise(os.clock() * 16, 4) * 5
					task.wait()
				end
				card.Rotation = 0
			end)
			task.delay(secs + 0.4, function() hide(my) end)
		elseif kind == "caught" and (a or 0) >= 0 then
			soot(20)
			local hr = E.hrp()
			local who = (hr and (hr.Position - E.C.CAVE2_ORIGIN).Magnitude < 130) and "CLAYLING" or "GLOOMLING" -- the Clay Caves hall has claylings (server: Gloom kind 2)
			local my = show({ shatter = true, title = a > 0 and ("A " .. who .. " GOT YOUR ORE") or ("A " .. who .. " GOT YOU"), titleColor = PINK, big = a > 0 and ("-" .. E.commas(a) .. " ORE") or "NOTHING LOST",
				note = "Shield up: RUN to light!", secs = C.GLOOM.shield, drain = true, bar = GOLD, edge = GOLD, y = 0.62, scale = 0.7, dark = 0.9, edges = 0.86, edgeColor = GOLD }) -- pass 2: the HUD (and its flare slot) stays up: the player must be able to flare out of it -- edges 0.86 (was 0.74): in the amber Clay hall the gold edges washed the whole view out (Gemini full1121b) -- golden edges: the shield the card promises
			task.delay(2.4, function() hide(my) end)
		elseif kind == "rescued" then
			local my = show({ title = b and "FLARED FREE!" or "RESCUED!", titleColor = MINT, big = "NOTHING LOST", bigColor = MINT, note = b and "" or ("by " .. tostring(a)), secs = 1.2,
				bar = MINT, edge = MINT, lit = true, y = 0.4, scale = 0.8, dark = 1, edges = 1 })
			task.delay(1.3, function() hide(my, 0.3) end)
		end
	end)
end

return M
