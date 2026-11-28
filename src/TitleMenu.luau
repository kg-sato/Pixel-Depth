-- TitleMenu (ReplicatedStorage.Shared.TitleMenu, started by PixelClient; 2026-11-28, vault Briefs/Title Menu After Loading Screen
-- (2026-11-28).md): after the loading logo, the first spawn of a session opens on a living town instead of the HUD. The camera
-- holds a low hero shot (the Mine Arch, the Forge chimney's embers, fireflies, the miner and the pet idling on the plaza) behind
-- a soft blur (10, 6 on touch) that sways a little with the mouse; a left rail carries the PIXEL DEPTH emblem and PLAY, JOURNEY,
-- SETTINGS and WHAT'S NEW; a welcome card bottom right greets the player with their pick, their deepest camp and three patch
-- notes. PLAY (or Enter / Space) chimes, fades the menu (0.3 s) under a soft luminance lift, eases the blur 10 -> 0 (0.9 s) and
-- glides the camera (1.1 s, Quint Out) into the live town camera; the HUD and the arrival banner come back after it settles.
--
-- BLUEPRINT (CLAUDE.md "Pre-build blueprint"):
-- 1 Layout: rail x 0.06, width 0.28, emblem then four buttons (narrow screens under 750 px: centred, buttons 44+ px tall);
--   welcome card bottom right, width 0.26; nothing in the middle third (the hero stands there).
-- 2 Kit: E.button (the matte kit buttons), the town's own models, Shared.JourneyUI (hook.journey), ARSettings (hook.notebook).
-- 3 Bands: camera 4.5 studs over the plaza, 22 studs off the player, looking past them up at the Mine Arch.
-- 4 Light: the town's night as it is; a soft luminance lift (0 -> 0.2 -> 0) on PLAY, none with reduced motion.
-- 5 Gameplay: first spawn of the session only (never on a return from the caves); the character cannot walk while it shows;
--   a respawn closes it; Studio tests skip it with workspace.DevSkipTitleMenu (ignored outside Studio; spike/night.py sets it
--   for every scripted Play unless NIGHT_TITLE=1); player attributes DevTitlePlay / DevTitleHover / DevTitlePanel drive it in
--   tests, TitleState and TitleCheck report.
-- 6 Cameras: spike/title_menu_test.py (SYNCED, the title, PLAY hovered + WHAT'S NEW, mid-sweep, settled), loop_rec5.py's start.
local M = {}
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

M.NOTES = { "New 3D NPC conversations", "Improved karst caves", "3-phase bosses" }
local shown = false

function M.start(E)
	local plr = E.plr or Players.LocalPlayer
	if shown then return end
	shown = true
	if RunService:IsStudio() and workspace:GetAttribute("DevSkipTitleMenu") then plr:SetAttribute("TitleState", "skipped") return end
	if plr:GetAttribute("InCave") then return end
	local C = E.C
	local hook = E.vmHook or {}
	local pg = plr:WaitForChild("PlayerGui")
	local calm = false
	pcall(function() calm = game:GetService("GuiService").ReducedMotionEnabled end)
	local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
	plr:SetAttribute("TitleOpen", true)
	plr:SetAttribute("TitleState", "waiting")
	-- the loading logo finishes first (Shared.LoadingScreen destroys PixelLoading as it fades)
	local t0 = os.clock()
	while pg:FindFirstChild("PixelLoading") and os.clock() - t0 < 40 do
		local lg = pg.PixelLoading
		local all = lg:FindFirstChildWhichIsA("CanvasGroup", true)
		if all and all.GroupTransparency > 0.05 then break end -- it has started its fade out
		task.wait(0.1)
	end
	local char = plr.Character or plr.CharacterAdded:Wait()
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp then plr:SetAttribute("TitleOpen", nil) return end

	local FONT = Enum.Font.FredokaOne
	local GOLD, CREAM, INK = Color3.fromRGB(255, 206, 96), Color3.fromRGB(255, 246, 226), Color3.fromRGB(26, 18, 46)
	local function new(class, parent, props)
		local o = Instance.new(class)
		for k, v in props do o[k] = v end
		o.Parent = parent
		return o
	end
	local sg = new("ScreenGui", pg, { Name = "TitleMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local ui = new("CanvasGroup", sg, { Name = "UI", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1 })
	local vp = workspace.CurrentCamera.ViewportSize
	local narrow = vp.X < 750
	local rail = new("Frame", ui, { Name = "Rail", BackgroundTransparency = 1, AnchorPoint = narrow and Vector2.new(0.5, 0.5) or Vector2.new(0, 0.5), Position = narrow and UDim2.fromScale(0.5, 0.42) or UDim2.fromScale(0.06, 0.5), Size = narrow and UDim2.fromScale(0.7, 0.6) or UDim2.fromScale(0.28, 0.66) })
	new("UIListLayout", rail, { Padding = UDim.new(0.025, 0), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = narrow and Enum.HorizontalAlignment.Center or Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Center })
	local emblem = new("TextLabel", rail, { Name = "Emblem", LayoutOrder = 1, Size = UDim2.fromScale(1, 0.2), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "PIXEL DEPTH", TextColor3 = GOLD, TextXAlignment = narrow and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left, TextStrokeTransparency = 1 })
	new("UIStroke", emblem, { Color = Color3.fromRGB(70, 36, 20), Thickness = 3 })
	new("UIGradient", emblem, { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 236, 160), Color3.fromRGB(255, 170, 60)) })
	local tag = new("TextLabel", rail, { Name = "Tagline", LayoutOrder = 2, Size = UDim2.fromScale(1, 0.06), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "MINE THE DEEP, STAY IN THE LIGHT", TextColor3 = CREAM, TextXAlignment = narrow and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left })
	new("UITextSizeConstraint", tag, { MinTextSize = 14, MaxTextSize = 24 })
	new("UIStroke", tag, { Color = INK, Thickness = 1.5 })
	local buttons = {}
	local function railButton(i, label, skin, icon, fn)
		local main = i == 1 -- PLAY leads: wider, taller, the gold skin; the rest share one quiet skin (Gemini title1: four candy colours, no primary)
		local holder = new("Frame", rail, { Name = "Row" .. i, LayoutOrder = 2 + i, BackgroundTransparency = 1, Size = UDim2.new(narrow and (main and 0.95 or 0.8) or (main and 0.92 or 0.72), 0, main and 0.14 or 0.085, 0) })
		new("UISizeConstraint", holder, { MinSize = Vector2.new(0, 44) })
		local b = E.button(holder, label, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0), skin, icon)
		b.Name = "Title" .. label:gsub("[^%w]", "")
		for _, t in b:GetDescendants() do if t:IsA("TextLabel") then new("UITextSizeConstraint", t, { MinTextSize = 14, MaxTextSize = 34 }) end end
		local sc = b:FindFirstChildOfClass("UIScale") or new("UIScale", b, {})
		local function over(on)
			TweenService:Create(b, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(on and 8 or 0, 0) }):Play()
			TweenService:Create(sc, TweenInfo.new(0.14, Enum.EasingStyle.Back), { Scale = on and 1.07 or 1 }):Play()
		end
		b.MouseEnter:Connect(function() over(true) end)
		b.MouseLeave:Connect(function() over(false) end)
		b.Activated:Connect(fn)
		buttons[label] = { b = b, over = over }
		return b
	end
	-- the welcome card
	local card = new("Frame", ui, { Name = "Welcome", AnchorPoint = Vector2.new(1, 1), Position = narrow and UDim2.fromScale(0.96, 0.97) or UDim2.fromScale(0.97, 0.94), Size = narrow and UDim2.fromScale(0.6, 0.26) or UDim2.fromScale(0.26, 0.3), BackgroundColor3 = Color3.fromRGB(24, 18, 40), BackgroundTransparency = 0.2 })
	new("UICorner", card, { CornerRadius = UDim.new(0, 16) })
	local cardEdge = new("UIStroke", card, { Color = GOLD, Thickness = 2, Transparency = 0.35 })
	new("UIPadding", card, { PaddingLeft = UDim.new(0.07, 0), PaddingRight = UDim.new(0.06, 0), PaddingTop = UDim.new(0.07, 0), PaddingBottom = UDim.new(0.06, 0) })
	new("UIListLayout", card, { Padding = UDim.new(0.03, 0), SortOrder = Enum.SortOrder.LayoutOrder })
	local function line(order, text, h, color, max)
		local t = new("TextLabel", card, { LayoutOrder = order, Size = UDim2.fromScale(1, h), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = text, TextColor3 = color or CREAM, TextXAlignment = Enum.TextXAlignment.Left })
		new("UITextSizeConstraint", t, { MinTextSize = 14, MaxTextSize = max or 22 })
		return t
	end
	line(1, "WELCOME BACK, " .. string.upper(plr.DisplayName), 0.17, GOLD, 30)
	local stats = line(2, "", 0.13, Color3.fromRGB(196, 176, 255), 20)
	line(3, "WHAT'S NEW", 0.12, GOLD, 18)
	for i, n in M.NOTES do line(3 + i, "\u{2022}  " .. n, 0.12, CREAM, 20) end
	local function refresh(st)
		if type(st) ~= "table" then return end
		local pick = C.PICKS and C.PICKS[st.pick or 1]
		stats.Text = string.upper((pick and pick.name or "Pickaxe") .. "  -  DEEPEST CAMP " .. tostring((st.tips and st.tips.clay) and 2 or 1))
	end
	if E.getState then refresh(E.getState()) end
	local stateConn = E.R and E.R:FindFirstChild("State") and E.R.State.OnClientEvent:Connect(refresh)
	-- SYNCED: hairline brackets snap round the word as the loading bar completes
	local synced = new("TextLabel", sg, { Name = "Synced", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.88), Size = UDim2.fromScale(0.16, 0.04), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "SYNCED", TextColor3 = CREAM, TextTransparency = 0 })
	for _, s in { -1, 1 } do
		local br = new("Frame", synced, { Name = "Bracket", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + s * 0.9, 0.5), Size = UDim2.new(0, 10, 1.3, 0), BackgroundTransparency = 1 })
		new("UIStroke", br, { Color = GOLD, Thickness = 1.5 })
		TweenService:Create(br, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5 + s * 0.62, 0.5) }):Play()
	end
	task.delay(1.2, function() TweenService:Create(synced, TweenInfo.new(0.4), { TextTransparency = 1 }):Play() for _, b in synced:GetChildren() do if b:IsA("Frame") then local s = b:FindFirstChildOfClass("UIStroke") if s then TweenService:Create(s, TweenInfo.new(0.4), { Transparency = 1 }):Play() end end end end)
	task.delay(1.7, function() synced:Destroy() end)

	-- the gameplay HUD steps away while the title shows; the character stands still
	local hidden = {}
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g ~= sg and g.Enabled and g.Name ~= "PixelLoading" and g.Name ~= "Splash" then hidden[g] = true g.Enabled = false end
	end
	local addGuard = pg.ChildAdded:Connect(function(g) if g:IsA("ScreenGui") and g.Name ~= "NpcStage" and g ~= sg and g.Name ~= "PixelLoading" then hidden[g] = true g.Enabled = false end end)
	local speed, jump = hum and hum.WalkSpeed, hum and hum.JumpPower
	local jumpH = hum and hum.JumpHeight
	if hum then hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = 0, 0, 0 end
	-- the hero shot: from the plaza, past the miner, up at the Mine Arch; the forge's embers and fireflies drift in the air
	local hub = workspace:FindFirstChild("Hub")
	local arch = hub and (hub:FindFirstChild("HubCart", true) or hub:FindFirstChild("MineShaft", true))
	local archP = arch and (arch:IsA("Model") and arch:GetPivot().Position or arch.Position) or (hrp.Position + Vector3.new(0, 0, -30))
	local away = (hrp.Position - archP) * Vector3.new(1, 0, 1)
	away = away.Magnitude > 1 and away.Unit or Vector3.new(0, 0, 1)
	local side = Vector3.yAxis:Cross(away)
	local eye = hrp.Position + away * 16 + side * 6 + Vector3.new(0, 3.2, 0) -- low, behind the miner: they look up at the Mine Arch with the camera
	local look = archP + Vector3.new(0, 6, 0) - side * 2
	local titleCF = CFrame.lookAt(eye, look)
	local fx = new("Part", workspace, { Name = "TitleAir", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(30, 10, 30), CFrame = CFrame.new((eye + look) / 2) })
	new("ParticleEmitter", fx, { Name = "Fireflies", Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 6, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.2, 0.8), SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Color = ColorSequence.new(Color3.fromRGB(255, 236, 150)), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.22), NumberSequenceKeypoint.new(1, 0) }), Acceleration = Vector3.new(0, 0.3, 0) })
	local forge = hub and hub:FindFirstChild("Forge")
	if forge and forge:IsA("Model") then -- embers rise off the forge's chimney
		local cf, size = forge:GetBoundingBox()
		local em = new("Part", workspace, { Name = "TitleEmbers", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(2, 1, 2), CFrame = CFrame.new(cf.Position + Vector3.new(0, size.Y / 2, 0)) })
		new("ParticleEmitter", em, { Rate = 10, Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(18, 18), LightEmission = 0.9, Color = ColorSequence.new(Color3.fromRGB(255, 160, 70)), Size = NumberSequence.new(0.2, 0), Acceleration = Vector3.new(0.6, 1.5, 0) })
		em.Parent = fx
	end
	local blur = new("BlurEffect", Lighting, { Name = "TitleBlur", Size = 0 })
	TweenService:Create(blur, TweenInfo.new(0.6), { Size = touch and 6 or 10 }):Play()
	TweenService:Create(ui, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { GroupTransparency = 0 }):Play()
	local cam = workspace.CurrentCamera
	local fov0 = cam.FieldOfView
	local px, py = 0, 0
	local sweep -- set by PLAY: { t0, from }
	local closed = false
	plr:SetAttribute("TitleState", "open")
	RunService:BindToRenderStep("TitleMenuCam", 2002, function(dt)
		local live = cam.CFrame -- the town camera Pixel's own code set this frame: where the sweep lands
		local mp = UIS:GetMouseLocation()
		local v = cam.ViewportSize
		local mx, my = math.clamp(mp.X / math.max(v.X, 1) * 2 - 1, -1, 1), math.clamp(mp.Y / math.max(v.Y, 1) * 2 - 1, -1, 1)
		if touch or calm then mx, my = 0, 0 end
		px += (mx - px) * math.min(1, dt * 2.5)
		py += (my - py) * math.min(1, dt * 2.5)
		local held = titleCF * CFrame.new(px * 2.5, -py * 0.8, 0) * CFrame.Angles(0, -math.rad(3) * px, 0)
		cam.CameraType = Enum.CameraType.Scriptable
		if sweep then
			local a = 1 - (1 - math.clamp((os.clock() - sweep.t0) / 1.1, 0, 1)) ^ 5
			cam.CFrame = sweep.from:Lerp(live, a)
			cam.FieldOfView = fov0
		else
			cam.CFrame = held
		end
	end)
	local lift
	local function finish()
		if closed then return end
		closed = true
		RunService:UnbindFromRenderStep("TitleMenuCam")
		if stateConn then stateConn:Disconnect() end
		addGuard:Disconnect()
		for g in hidden do if g.Parent then g.Enabled = true end end
		if hum and hum.Parent then hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = speed or 16, jump or 50, jumpH or 7.2 end
		if blur.Parent then blur:Destroy() end
		if lift and lift.Parent then lift:Destroy() end
		fx:Destroy()
		sg:Destroy()
		plr:SetAttribute("TitleOpen", nil)
		plr:SetAttribute("TitleState", "done")
		task.delay(0.5, function()
			local left = Lighting:FindFirstChild("TitleBlur")
			local hud = 0
			for _, g in pg:GetChildren() do if g:IsA("ScreenGui") and g.Enabled then hud += 1 end end
			plr:SetAttribute("TitleCheck", string.format("blur=%s lift=%s camera=%s guis=%d walk=%s", tostring(left ~= nil), tostring(Lighting:FindFirstChild("TitleLift") ~= nil), cam.CameraType.Name, hud, tostring(hum and hum.WalkSpeed)))
		end)
	end
	local function play()
		if sweep or closed then return end
		plr:SetAttribute("TitleState", "sweep")
		if E.sfx then pcall(E.sfx, "open", 1.15) end
		sweep = { t0 = os.clock(), from = cam.CFrame }
		TweenService:Create(ui, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { GroupTransparency = 1 }):Play()
		TweenService:Create(blur, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = 0 }):Play()
		if not calm then
			lift = new("ColorCorrectionEffect", Lighting, { Name = "TitleLift", Brightness = 0 })
			local up = TweenService:Create(lift, TweenInfo.new(0.25, Enum.EasingStyle.Sine), { Brightness = 0.2 })
			up.Completed:Connect(function() if lift.Parent then TweenService:Create(lift, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { Brightness = 0 }):Play() end end)
			up:Play()
		end
		task.delay(1.15, finish)
	end
	local okRail = pcall(railButton, 1, "PLAY", "butter", "pick", play)
	if not okRail then finish() return end -- never a title with no way out: the world and the HUD come straight back
	railButton(2, "JOURNEY", "dark", "map", function() if hook.journey then hook.journey() end end) -- smoked glass under the gold PLAY (Gemini title2: candy pills read as a mobile template)
	railButton(3, "SETTINGS", "dark", "gear", function() if hook.notebook then hook.notebook() end end)
	railButton(4, "WHAT'S NEW", "dark", "scroll", function()
		cardEdge.Transparency = 0
		TweenService:Create(card, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Size = card.Size + UDim2.fromScale(0.01, 0.01) }):Play()
		task.delay(0.6, function() TweenService:Create(card, TweenInfo.new(0.2), { Size = narrow and UDim2.fromScale(0.6, 0.26) or UDim2.fromScale(0.26, 0.3) }):Play() cardEdge.Transparency = 0.35 end)
	end)
	local keyConn = UIS.InputBegan:Connect(function(input, gp)
		if closed or sweep then return end
		if input.KeyCode == Enum.KeyCode.Return or (input.KeyCode == Enum.KeyCode.Space and not gp) then play() end
	end)
	local deathConn = plr.CharacterRemoving:Connect(finish)
	-- Studio test hooks
	local tc = plr:GetAttributeChangedSignal("DevTitlePlay"):Connect(function() if plr:GetAttribute("DevTitlePlay") then play() end end)
	local th = plr:GetAttributeChangedSignal("DevTitleHover"):Connect(function()
		local n = plr:GetAttribute("DevTitleHover")
		for k, b in buttons do b.over(k == n) end
	end)
	local tp = plr:GetAttributeChangedSignal("DevTitlePanel"):Connect(function()
		local n = plr:GetAttribute("DevTitlePanel")
		local b = n and buttons[n]
		if b then b.over(true) if n == "JOURNEY" and hook.journey then hook.journey() elseif n == "WHAT'S NEW" then cardEdge.Transparency = 0 end end
	end)
	sg.Destroying:Connect(function() keyConn:Disconnect() deathConn:Disconnect() tc:Disconnect() th:Disconnect() tp:Disconnect() end)
end

return M
