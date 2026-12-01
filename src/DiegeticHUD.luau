-- DiegeticHUD (ReplicatedStorage.Shared.DiegeticHUD), started by SurvivalHUD when the cut-glass kit is on (Config.UI_KIT = "glass").
-- Directive v8 (2026-11-12): the wooden survival disc becomes two liquid glass orbs with a cut-glass hex hotbar between them
-- (refs: Instagram De32zOxqhxU and DeFJqVLj_wV, dual vitals orbs beside a glass hotbar; DfbjiL-TBuK, radial cooldown sweeps).
--   * left orb   = Lantern: warm amber oil, its level is the torch fuel; it turns violet and gutters when nearly out
--   * hex slots  = FLARE [R] with its count and recharge sweep, SONAR [T] with its cooldown, PING [Z]; since directive v9
--                  (2026-11-13) they are a hotbar of their own at the bottom centre ("Hotbar"), and the corner holds the two orbs only
--   * right orb  = Vitality: rose crystal light, its level is HP, the number sits in the glass
--   * fear       = frost creeps in from the screen edges (the old disc showed a face instead)
-- The liquid is a swirl image turning inside two CanvasGroups (a round one for the ball, a flat one for the level): a rotated
-- image is only clipped by a CanvasGroup. Values: E.cave (fuel, fear), player attributes HP and Flares (server), the actions
-- call the same functions as their keys. The root keeps the name "Survival" so the focus and tracker code still find it.
local M = {}

function M.start(E)
	local C, plr, cave, caveHud, new, S, text, tween, G = E.C, E.plr, E.cave, E.caveHud, E.new, E.S, E.text, E.tween, E.GLASS
	local hook = E.vmHook
	local UIS = game:GetService("UserInputService")
	local touch = (UIS.TouchEnabled and not UIS.KeyboardEnabled) or plr:GetAttribute("DevTouch") == true
	local MID = Vector2.new(0.5, 0.5)
	local AMBER, VIOLET, ROSE, CYAN = Color3.fromRGB(255, 178, 56), Color3.fromRGB(150, 110, 235), Color3.fromRGB(255, 96, 150), Color3.fromRGB(120, 232, 255)
	local BADGE = (C.uiSkin and C.uiSkin() == "brass") and 108 or 0 -- overhaul v2: the companion badge left of the lantern (board pixels)
	local W, Hh = 232 + BADGE, 112 -- board pixels: the two orbs (the hex slots moved to the bottom centre, directive v9)
	local HEX, HEX_ON = (C.UI_JELLY and G.jelly and G.jelly.hex) or G.hex, (C.UI_JELLY and G.jelly and G.jelly.hexOn) or G.hexOn
	local BR = C.uiSkin and C.uiSkin() == "brass" and C.UI_BRASS -- Master Design Overhaul v2: a brass lantern, a faceted ruby heart, key caps on the tool belt
	local bar = new("Frame", caveHud, { Name = "Hotbar", Size = S(252, 84), Position = S(640, 526), AnchorPoint = MID, BackgroundTransparency = 1, ZIndex = 2 })
	new("UIAspectRatioConstraint", bar, { AspectRatio = 3, DominantAxis = Enum.DominantAxis.Height })

	local root = new("CanvasGroup", caveHud, { Name = "Survival", Size = S(W, Hh), Position = S(31, 569), BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, ZIndex = 2 })
	new("UIAspectRatioConstraint", root, { AspectRatio = W / Hh, DominantAxis = Enum.DominantAxis.Height })
	local function X(px) return px / W end

	-- one smoked glass tray behind the orbs and the slots, so the corner reads as a single piece (Gemini rounds 2 and 3: bubbles,
	-- hexagons and pills looked like three kits)
	local tray = new("Frame", root, { Name = "Tray", Size = UDim2.new(1, -Hh * 0.2, 0.62, 0), Position = UDim2.fromScale(0.5, 0.54), AnchorPoint = MID, BackgroundColor3 = Color3.fromRGB(30, 21, 58), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 1 })
	tray.Size = UDim2.fromScale(1 - X(Hh) * 0.5, 0.62)
	new("UICorner", tray, { CornerRadius = UDim.new(0.5, 0) })
	new("UIStroke", tray, { Color = Color3.fromRGB(214, 200, 255), Thickness = 1.5, Transparency = 0.35 })
	new("UIGradient", tray, { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 150, 220)) })
	if BR then -- one riveted brass plate behind the lantern and the heart
		tray.BackgroundTransparency, tray.Size, tray.Position = 1, UDim2.fromScale(X((W - Hh / 2) - BADGE / 2), 0.62), UDim2.fromScale(X((BADGE / 2 + W - Hh / 2) / 2), 0.54) -- from the badge to the heart: one plate under the three, nothing juts past them
		for _, d in tray:GetChildren() do if d:IsA("UIStroke") then d.Enabled = false end end
		new("ImageLabel", tray, { Name = "Plate", Image = BR.plate or C.UI_GLASS.brass.panel, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(64, 64, 136, 126), SliceScale = 0.22 * math.clamp((workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 720) / 720, 0.5, 3), Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	end
	local function orb(name, cx, tint, iconImage)
		local o = new("Frame", root, { Name = name, Size = UDim2.fromScale(X(Hh), 1), Position = UDim2.fromScale(X(cx), 0.5), AnchorPoint = MID, BackgroundTransparency = 1, ZIndex = 2 })
		new("UIAspectRatioConstraint", o, { AspectRatio = 1 })
		local ball = new("CanvasGroup", o, { Name = "Ball", Size = UDim2.fromScale(0.84, 0.84), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, BackgroundColor3 = Color3.fromRGB(20, 12, 38), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 2 })
		new("UICorner", ball, { CornerRadius = UDim.new(0.5, 0) })
		local level = new("CanvasGroup", ball, { Name = "Level", Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, BorderSizePixel = 0 })
		local liquid = new("ImageLabel", level, { Name = "Liquid", Image = G.orbLiquid, ImageColor3 = tint, BackgroundTransparency = 1, Size = UDim2.fromScale(1.5, 1.5), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID })
		local glow = new("Frame", level, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2 }) -- lighter at the surface, deeper below
		local shade = new("UIGradient", glow, { Rotation = 90, Color = ColorSequence.new(tint:Lerp(Color3.new(1, 1, 1), 0.55), tint:Lerp(Color3.new(0, 0, 0), 0.45)), Transparency = NumberSequence.new(0.85, 0.4) })
		local surf = new("Frame", level, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 3 })
		local shell = new("ImageLabel", o, { Name = "Shell", Image = (C.UI_JELLY and G.jelly and G.jelly.orbShell) or G.orbShell, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		-- (the jelly shell image has the dome crescent, the lit rim and the glint drawn in: art/pd_ui_jelly.py)
		local ic = new("ImageLabel", o, { Name = "Icon", Image = iconImage, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(0.42, 0.42), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, ZIndex = 5 })
		local self = { root = o, shell = shell, icon = ic, liquid = liquid, fill = 1, shown = 1 }
		local flame, core, glow, clip, full
		if BR then -- the lantern's flame shrinks with its oil and turns violet; the heart's ruby drains from the top
			ball.Visible, ic.Visible = false, false
			shell.Image, shell.ScaleType = name == "Lantern" and BR.lantern or BR.heartRim, Enum.ScaleType.Fit
			if name == "Lantern" then
				glow = new("ImageLabel", o, { Name = "Glow", Image = BR.glow, ImageColor3 = tint, ImageTransparency = 0.15, BackgroundTransparency = 1, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.5, 0.55), AnchorPoint = MID, ZIndex = 2 })
				flame = new("ImageLabel", o, { Name = "Flame", Image = BR.flame, ImageColor3 = tint, BackgroundTransparency = 1, Size = UDim2.fromScale(0.2, 0.33), Position = UDim2.fromScale(0.5, 0.76), AnchorPoint = Vector2.new(0.5, 1), ZIndex = 3 })
				core = new("ImageLabel", o, { Name = "Core", Image = BR.flame, ImageColor3 = Color3.fromRGB(255, 240, 210), BackgroundTransparency = 1, Size = UDim2.fromScale(0.1, 0.17), Position = UDim2.fromScale(0.5, 0.75), AnchorPoint = Vector2.new(0.5, 1), ZIndex = 3 })
			else
				new("ImageLabel", o, { Name = "Empty", Image = BR.heartEmpty, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
				clip = new("Frame", o, { Name = "Fill", Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 })
				full = new("ImageLabel", clip, { Image = BR.heartFull, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
			end
		end
		function self.tint(c)
			if flame then flame.ImageColor3, glow.ImageColor3 = c, c end
			liquid.ImageColor3 = c
			shade.Color = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.55), c:Lerp(Color3.new(0, 0, 0), 0.45))
		end
		function self.step(dt, now, spin)
			self.shown += (self.fill - self.shown) * math.min(1, dt * 6) -- the level eases to its value, it never jumps
			local f = math.clamp(self.shown + math.sin(now * 2.2 + cx) * 0.012, 0.02, 1) -- a slow slosh
			level.Size = UDim2.fromScale(1, f)
			liquid.Size = UDim2.fromScale(1.5, 1.5 / f)
			liquid.Position = UDim2.fromScale(0.5, 1 - 0.5 / f)
			liquid.Rotation = now * spin
			surf.Visible = f < 0.97
			if flame then
				local k, fl = 0.35 + 0.65 * self.shown, 1 + math.noise(now * 6, cx) * 0.12
				flame.Size, core.Size = UDim2.fromScale(0.3 * k, 0.44 * k * fl), UDim2.fromScale(0.15 * k, 0.24 * k * fl)
			elseif clip then
				local h = math.clamp(self.shown, 0.02, 1)
				clip.Size = UDim2.fromScale(1, h)
				full.Size, full.Position = UDim2.fromScale(1, 1 / h), UDim2.fromScale(0, 1 - 1 / h)
			end
		end
		return self
	end

	local lantern = orb("Lantern", BADGE + Hh / 2, AMBER, C.HUD_ICON.torch)
	local vital = orb("Vitality", W - Hh / 2, ROSE, C.HUD_ICON.heart)
	local badgeFace
	if BR and BADGE > 0 then -- the companion badge: a brass ring round a dark well, the pet's face shows how the dark feels to it
		local bd = new("Frame", root, { Name = "Badge", Size = UDim2.fromScale(X(Hh), 1), Position = UDim2.fromScale(X(BADGE / 2), 0.5), AnchorPoint = MID, BackgroundTransparency = 1, ZIndex = 3 })
		new("UIAspectRatioConstraint", bd, { AspectRatio = 1 })
		local well = new("Frame", bd, { Size = UDim2.fromScale(0.74, 0.74), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, BackgroundColor3 = Color3.fromRGB(35, 29, 45), BorderSizePixel = 0, ZIndex = 3 })
		new("UICorner", well, { CornerRadius = UDim.new(0.5, 0) })
		new("UIGradient", well, { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(80, 64, 96), Color3.fromRGB(20, 16, 28)) })
		badgeFace = new("ImageLabel", bd, { Name = "Face", Image = C.HUD_ICON.calm or "", BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(0.56, 0.56), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, ZIndex = 4 })
		new("ImageLabel", bd, { Name = "Ring", Image = BR.badge, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	end
	vital.icon.Position, vital.icon.Size = UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.36, 0.36)
	local hpText = text(vital.root, "", UDim2.fromScale(0.5, 0.3), UDim2.fromScale(0.5, 0.68), MID, Color3.new(1, 1, 1), 700)
	hpText.Font, hpText.ZIndex, hpText.TextStrokeColor3 = E.HEAD, 6, Color3.fromRGB(96, 20, 56)
	local fuelText = text(lantern.root, "", UDim2.fromScale(0.62, 0.28), UDim2.fromScale(0.5, 0.7), MID, Color3.new(1, 1, 1), 700) -- the torch fuel as a number, like the HP beside it (Orchestrator 2026-11-23: "no clear fill or %")
	fuelText.Font, fuelText.ZIndex, fuelText.TextStrokeColor3 = E.HEAD, 6, Color3.fromRGB(90, 48, 12)
	-- a burn arc on the lantern's rim (Orchestrator round 2: "zero visual fill difference between 100% and 17%"): it shrinks clockwise and pulses coral under 25%
	local fuelRing = require(script.Parent:WaitForChild("Radial")).arc(lantern.root, { name = "FuelRing", thick = 0.075, color = AMBER, track = Color3.fromRGB(48, 28, 40), trackTransparency = 0.25, z = 5 })
	local CORAL = Color3.fromRGB(255, 110, 90)
	if BR then -- the brass lantern is the gauge: no glass ring; the numbers sit on the lantern's foot and inside the heart
		local fr = lantern.root:FindFirstChild("FuelRing", true)
		if fr and fr:IsA("GuiObject") then fr.Visible = false end
		fuelText.Position, fuelText.Size = UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.58, 0.17)
		hpText.Position = UDim2.fromScale(0.5, 0.46)
	end

	-- the hex hotbar between the orbs (keyboard and gamepad; phones have their own thumb buttons)
	local slots = {}
	local function hex(name, i, key, iconImage, act)
		local b = new("ImageButton", bar, { Name = name, Image = HEX, BackgroundTransparency = 1, AutoButtonColor = false, Size = UDim2.fromScale(0.31, 0.93), Position = UDim2.fromScale((i * 2 - 1) / 6, 0.5), AnchorPoint = MID, ZIndex = 3 }) -- three in a row at the bottom centre
		local press = new("UIScale", b, { Name = "Pop" })
		new("UIAspectRatioConstraint", b, { AspectRatio = 1 })
		local img
		if iconImage then
			img = new("ImageLabel", b, { Image = iconImage, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), AnchorPoint = MID, ZIndex = 4 })
		else -- the sonar has no icon in the kit: three rings
			img = new("Frame", b, { Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), AnchorPoint = MID, BackgroundTransparency = 1, ZIndex = 4 })
			for r = 1, 3 do
				local ring = new("Frame", img, { Size = UDim2.fromScale(r / 3, r / 3), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, BackgroundTransparency = 1, ZIndex = 4 })
				new("UICorner", ring, { CornerRadius = UDim.new(0.5, 0) })
				new("UIStroke", ring, { Color = CYAN, Thickness = 2, Transparency = (r - 1) * 0.25 })
			end
		end
		local cap = new("Frame", b, { Name = "KeyHint", Size = UDim2.fromScale(0.46, 0.36), Position = UDim2.fromScale(0.5, 0.98), AnchorPoint = MID, BackgroundColor3 = Color3.fromRGB(24, 16, 46), BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 5 })
		new("UICorner", cap, { CornerRadius = UDim.new(0.3, 0) })
		cap:SetAttribute("Overhang", true) -- the key tab straddles the slot's bottom edge, on purpose
		new("UIStroke", cap, { Color = Color3.fromRGB(214, 200, 255), Thickness = 1, Transparency = 0.2 })
		local kt = text(cap, key, UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.5, 0.5), MID, Color3.new(1, 1, 1), 700, false)
		kt.Font, kt.ZIndex = E.HEAD, 6
		if BR then -- the key cap rides the slot's upper-left corner; the tool's name sits in the lower lip
			cap.BackgroundTransparency, cap.Size, cap.Position = 1, UDim2.fromScale(0.34, 0.34), UDim2.fromScale(0.12, 0.12)
			cap:FindFirstChildOfClass("UIStroke").Enabled = false
			kt.Size = UDim2.fromScale(0.6, 0.6) -- room inside the cap's brass lip
			new("ImageLabel", cap, { Name = "Cap", Image = C.UI_GLASS.brass.keycap, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(24, 24, 48, 44), SliceScale = 0.25, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
			local cl = text(b, string.upper(name), UDim2.fromScale(0.84, 0.18), UDim2.fromScale(0.5, 0.79), MID, Color3.fromRGB(246, 231, 200), 700, false)
			cl.Name, cl.ZIndex = "Caption", 6
			img.Position, img.Size = UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.4, 0.4)
		end
		local note = text(b, "", UDim2.fromScale(0.36, 0.26), UDim2.fromScale(0.9, 0.3), Vector2.new(1, 0.5), Color3.new(1, 1, 1), 700) -- audit UI 7: inside the slot (x2 jutted out of the [R] hex); tour 1127n 3:36: the lower corner still ran onto the key cap, so the upper right shoulder
		note.Font, note.ZIndex, note.TextStrokeColor3 = E.HEAD, 6, Color3.fromRGB(46, 30, 96)
		local veil = new("ImageLabel", b, { Image = HEX, ImageColor3 = Color3.fromRGB(12, 6, 26), ImageTransparency = 1, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }) -- dims the slot while it recharges
		local function bounce() -- squash and bounce: 0.92, 1.08, 1 (directive v9)
			press.Scale = 0.92
			tween(press, 0.12, { Scale = 1.08 }, Enum.EasingStyle.Quad).Completed:Connect(function() tween(press, 0.14, { Scale = 1 }, Enum.EasingStyle.Quad) end)
		end
		b.Activated:Connect(function() bounce() if act then act() end end)
		b.MouseEnter:Connect(function() b.Image = HEX_ON bounce() end)
		b.MouseLeave:Connect(function() b.Image = HEX end)
		local s = { b = b, img = img, note = note, veil = veil }
		slots[name] = s
		return s
	end
	local flare, sonar
	if not touch then
		flare = hex("Flare", 1, "R", C.HUD_ICON.flare, function() if cave.flare then cave.flare() end end)
		sonar = hex("Sonar", 2, "T", E.ICON.sonar, function() if hook.sonar then hook.sonar() end end)
		hex("Ping", 3, "Z", E.ICON.pin or E.ICON.map, function() if hook.ping then hook.ping() end end)
	end

	plr:GetAttributeChangedSignal("DevTouch"):Connect(function() -- a touch test switched on after the start: the thumb buttons take over, the hex slots go
		bar.Visible = plr:GetAttribute("DevTouch") == nil
	end)
	-- (the HP and LANTERN numbers box is gone, directive v9: the HP number sits in its orb, the lantern's level is its oil)
	-- fear: a shadow closes in from the four screen edges. Directive v9: the pale frost washed the whole picture flat pink when
	-- the lantern was out; now it is a dark violet shadow that stays at the edges
	local frost = {}
	for i, d in { { UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0), 90 }, { UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0.8), 270 }, { UDim2.fromScale(0.13, 1), UDim2.fromScale(0, 0), 0 }, { UDim2.fromScale(0.13, 1), UDim2.fromScale(0.87, 0), 180 } } do
		local f = new("Frame", E.top, { Name = "Frost" .. i, Size = d[1], Position = d[2], BackgroundColor3 = Color3.fromRGB(18, 8, 34), BackgroundTransparency = 0, BorderSizePixel = 0, Visible = false, ZIndex = 1 })
		frost[i] = { f = f, g = new("UIGradient", f, { Rotation = d[3], Transparency = NumberSequence.new(1) }) }
	end

	local function bump(o, from)
		local sc = o:FindFirstChild("Pop") or new("UIScale", o, { Name = "Pop" })
		sc.Scale = from
		tween(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	local shownHp, lastFl, flareAt, lastFrost = -1, nil, 0, -1
	-- GRABBED: the flare slot flashes a red ring and grows a little while a gloomling holds you, so the reflex finds it (Gemini live audit, 2026-11-19)
	local alarmHex = flare and new("ImageLabel", flare.b, { Name = "GrabAlarm", Image = HEX, ImageColor3 = Color3.fromRGB(239, 68, 68), ImageTransparency = 1, BackgroundTransparency = 1, Size = UDim2.fromScale(1.3, 1.3), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, ZIndex = 1 }) -- a red hex halo behind the slot (a UIStroke drew a square)
	local alarm = alarmHex and { }
	local alarmScale = flare and new("UIScale", flare.img, { Name = "GrabPulse" })
	game:GetService("RunService").RenderStepped:Connect(function(dt)
		local inCave = caveHud.Visible and root.Visible
		if alarm then
			local held = inCave and ((E.plr:GetAttribute("GrabbedUntil") or 0) - workspace:GetServerTimeNow()) > 0
			local t = os.clock() * 9
			alarmHex.ImageTransparency = held and (0.15 + 0.45 * (0.5 + 0.5 * math.sin(t))) or 1
			alarmScale.Scale = held and (1.12 + 0.1 * math.sin(t)) or 1
		end
		local fear = inCave and (cave.fear or 0) or 0
		if badgeFace then badgeFace.Image = (fear >= 0.6 and C.HUD_ICON.scared) or (fear >= 0.25 and C.HUD_ICON.uneasy) or C.HUD_ICON.calm or badgeFace.Image end
		local fa = math.floor(math.clamp((fear - 0.25) * 0.9, 0, 0.55) * 50 + 0.5) / 50 -- 0 calm .. 0.55 terrified, in small steps
		if fa ~= lastFrost then
			lastFrost = fa
			for _, fr in frost do
				fr.f.Visible = fa > 0
				fr.g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - fa * 1.5), NumberSequenceKeypoint.new(0.45, 1 - fa * 0.5), NumberSequenceKeypoint.new(1, 1) })
			end
		end
		if not inCave then return end
		local now = os.clock()
		local fuel = cave.fuel or 1
		lantern.fill = fuel
		fuelText.Text = math.ceil(math.clamp(fuel, 0, 1) * 100) .. "%"
		fuelRing.set(fuel)
		fuelRing.color(fuel < 0.25 and AMBER:Lerp(CORAL, 0.5 + 0.5 * math.sin(now * 7)) or AMBER)
		lantern.tint(VIOLET:Lerp(AMBER, math.clamp(fuel * 2.2, 0, 1)))
		lantern.step(dt, now, 34)
		lantern.icon.ImageTransparency = fuel < 0.2 and 0.25 + 0.25 * math.sin(now * 9) or 0
		lantern.icon.Rotation = math.noise(now * 3) * 8
		lantern.shell.ImageColor3 = fuel < 0.2 and Color3.new(1, 1, 1):Lerp(VIOLET, 0.5 + 0.5 * math.sin(now * 6)) or Color3.new(1, 1, 1)
		local hp, maxHp = plr:GetAttribute("HP") or C.GLOOM.hp, C.GLOOM.hp
		vital.fill = hp / maxHp
		-- directive v13 (HUD research #5): calm orbs step back to about half strength; any loss brings them to full at once
		local calmOrbs = fuel > 0.75 and hp >= maxHp and (E.cave.fear or 0) < 0.25
		local want = calmOrbs and 0.45 or 0
		root.GroupTransparency += (want - root.GroupTransparency) * math.min(1, dt * (want > root.GroupTransparency and 1.5 or 8))
		vital.step(dt, now, -26)
		vital.shell.ImageColor3 = hp <= maxHp / 3 and Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 70, 90), 0.5 + 0.5 * math.sin(now * 7)) or Color3.new(1, 1, 1)
		if hp ~= shownHp then
			if shownHp >= 0 then bump(vital.root, hp < shownHp and 1.3 or 1.15) end
			shownHp = hp
			hpText.Text = tostring(hp)
		end
		bar.Visible = not touch and plr:GetAttribute("DevTouch") == nil and not cave.mgBusy and hook.wheelOpen ~= true
		if flare then
			local fl = plr:GetAttribute("Flares") or C.GLOOM.flares
			if fl ~= lastFl then
				if lastFl and fl < lastFl then flareAt = now; bump(flare.b, 1.25) end
				lastFl = fl
				flare.note.Text = "x" .. fl
				flare.note.TextColor3 = fl > 0 and Color3.new(1, 1, 1) or Color3.fromRGB(255, 120, 140)
			end
			flare.veil.ImageTransparency = fl <= 0 and 0.35 or (now - flareAt < 1.5 and 0.35 + 0.65 * (now - flareAt) / 1.5 or 1)
			local left = hook.sonarLeft and hook.sonarLeft() or 0
			sonar.veil.ImageTransparency = left > 0 and 0.35 or 1
			sonar.note.Text = left > 0 and tostring(math.ceil(left)) or ""
		end
	end)
	return root
end

return M
