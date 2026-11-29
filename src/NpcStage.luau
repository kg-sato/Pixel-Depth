-- NpcStage (ReplicatedStorage.Shared.NpcStage, started by PixelClient; 2026-11-28, vault Briefs/3D Visual Novel Dialogue and
-- Emotions (2026-11-28).md): talking to a named NPC (Bolt, Maribel, Pip, Wick, Smudge, Moss, the Kiln Keeper, Juniper, Tock)
-- turns the view into a live 3D portrait stage: the camera eases (0.38 s, Quint Out) to a head-to-waist frame with the NPC in
-- the left third (FOV 42, a ray keeps rock out of the face), the world softens behind it (the modal blur at 8, 5 on touch), the
-- cursor sways the lens a little, two client lights (a warm key, a cool rim) light the face, and the player, the pet, the view
-- model and the HUD step away. A smoked-glass plate types the lines (35 letters a second; click or Space finishes a line,
-- then goes on) under a nameplate in the NPC's colour; up to four choices on the right ([1]-[4], click or tap) open the forge,
-- the hatchery, the sell screen, the quests, the Keeper's egg, or say more. Each line and each hovered choice plays an emotion
-- on the rig (Shared.CharRigs.setEmotion). Esc, LEAVE, a ride, the caves changing or a respawn close it and restore everything.
--
-- BLUEPRINT (CLAUDE.md "Pre-build blueprint"):
-- 1 Layout: NPC in the left 36% (the camera turns 13.7 degrees right of it); plate (0.62 x 0.24, touch 0.88 x 0.28) anchored
--   bottom centre at y 0.94; nameplate tab over its top-left; choices x 0.72-0.94, y 0.30-0.66 (touch: over the plate's right).
-- 2 Kit: Shared.CharRigs (rig, setEmotion, setLook), the modal system (E.addModal: HUD off, prompts off), E.vmHook hooks.
-- 3 Bands: the camera at the NPC's eye line, 5.5-7 studs off (small NPCs closer: 1.15 x height, at least 3.4).
-- 4 Light: key warm 0.6 at 35 degrees camera-left, rim cool 0.5 behind; no light over 0.65 (a CAST entry's `lit` scales key and
--   fill for a dark spot: Moss at the bottom of the Swallow Hole); removed on close. A CAST entry's `yaw` replaces the 22 degree
--   turn that puts the NPC in the left third (Pip: his curled tail ran off the frame's left edge).
-- 5 Gameplay: never during a ride, a minigame or another panel; the server prompts keep their own jobs (Moss's find, the Keeper's
--   egg goes through the server's own check); test hooks: player attribute DevNpcStage = name ("" closes), DevNpcEmotion.
-- 6 Cameras: spike/npc_stage_test.py (all nine, a still each, the open and close checks in NpcStageCheck / NpcStageClosed).
local M = {}
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")
local CR = require(script.Parent:WaitForChild("CharRigs"))

local GOLD, MINT, PINK, TERRA, LILAC, MOSS, SKY, BUTTER = Color3.fromRGB(255, 196, 84), Color3.fromRGB(120, 226, 190), Color3.fromRGB(255, 136, 186), Color3.fromRGB(222, 116, 78), Color3.fromRGB(190, 160, 255), Color3.fromRGB(150, 206, 110), Color3.fromRGB(120, 196, 255), Color3.fromRGB(255, 222, 120)
-- each NPC: nameplate, colour, voice pitch, opening lines { emotion, text }, choices { label, hover emotion, act | say }
M.CAST = {
	Bolt = { title = "BOLT  \u{00B7}  MASTER SMITH", color = GOLD, pitch = 0.75, lines = { { "proud", "Bolt here. Finest anvil under the Hollow Mountain." }, { "happy", "Bring me ore and coins and I'll forge you something sharper." } },
		choices = { { "Open the Forge", "excited", act = "forge" }, { "Ask about Forge Temper", "thinking", say = { { "thinking", "Temper is every tune-up you've given a pick. It stays with you, pick after pick." }, { "proud", "Tune often. A tempered pick bites deeper." } } },
			{ "Ask about deeper ores", "surprised", say = { { "excited", "Deeper layers hold harder ore: Titan clay, glitter quartz, ember glass!" }, { "worried", "A weak pick just sparks off them. Forge up first." } } } } },
	Maribel = { title = "MARIBEL  \u{00B7}  EGG KEEPER", color = PINK, pitch = 1.2, lines = { { "happy", "Welcome to the hatchery, dear! Every egg's warm and ready." }, { "shy", "I sing to them at night. Don't tell Bolt." } },
		choices = { { "Buy / Hatch Eggs", "excited", act = "eggs" }, { "Show Egg Odds", "thinking", act = "eggs" }, { "Tell me about Rare Pets", "surprised", say = { { "excited", "Rare pets glow! Legendary ones wear halos, and a Secret... oh, you'll know." }, { "happy", "Keep hatching. Luck likes the patient." } } } } },
	Pip = { title = "PIP  \u{00B7}  SCOUT & TRADER", color = MINT, pitch = 1.35, yaw = 13, far = 1.12, lines = { { "excited", "Pip's stall! Best prices this side of the World Tree!" }, { "happy", "Ore from deeper layers sells for a lot more." } },
		choices = { { "Sell my ore", "happy", act = "sell" }, { "Today's layer prices", "thinking", say = { { "thinking", "Hollow ore pays plain. Clay ore pays double. Deeper still? Even more!" }, { "proud", "And rare veins always beat common rock." } } } } },
	Wick = { title = "WICK  \u{00B7}  CAMP KEEPER", color = MINT, pitch = 1.1, lines = { { "happy", "Welcome to Camp 1. One rule down here: stay in the light." }, { "worried", "If your torch runs low, come back to my fire. I'll relight it." } },
		choices = { { "Any tips?", "thinking", say = { { "thinking", "Gloomlings hate flares. Press R when one gets close." }, { "proud", "And bank your ore at camp. Banked ore is safe ore." } } }, { "Tell me about the caves", "surprised", say = { { "surprised", "Past the Deep Gate sleeps the Root Warden. Crack its three knots!" }, { "worried", "Mind the Swallow Hole. My apprentice Moss fell in." } } }, { "Show my quests", "happy", act = "quests" } } },
	Smudge = { title = "SMUDGE  \u{00B7}  SOOT SPRITE", color = LILAC, pitch = 1.5, lines = { { "shy", "...oh. You can see me?" }, { "worried", "The dark is SO dark. Can I sit by your light?" } },
		choices = { { "Are you okay?", "shy", say = { { "shy", "I'm not scary. Promise. I just like warm things." }, { "happy", "You're warm. Thank you." } } }, { "Why hide here?", "worried", say = { { "worried", "The other gloomlings are grumpy. I'm not like them." } } } } },
	Moss = { title = "MOSS  \u{00B7}  LOST APPRENTICE", color = MOSS, pitch = 1.25, lit = 1.6, lines = { { "surprised", "Oh! A light! I fell down the hole..." }, { "worried", "I'm fine. Mostly. My lamp's out." } },
		choices = { { "How did you fall?", "worried", say = { { "worried", "I chased a copper glint and the floor just... stopped." }, { "shy", "Don't tell Wick. Okay, tell Wick." } } }, { "Need a hand?", "happy", say = { { "happy", "Climb the rope up and tell Wick I'm here. He'll come!" }, { "excited", "And there's copper down here. Lots!" } } } } },
	KilnKeeper = { title = "KILN KEEPER  \u{00B7}  POTTER", color = TERRA, pitch = 0.6, lines = { { "proud", "The kiln stays lit. You're safe in my ring." }, { "thinking", "I sell eggs fired in clay. Warm ones." } },
		choices = { { "Buy an egg", "happy", act = "clayEgg" }, { "Any advice?", "thinking", say = { { "worried", "Claylings creep when you look away. Stare them down!" }, { "thinking", "Brush the pale slabs gently. Fossils crack." } } }, { "The quick way home?", "proud", say = { { "proud", "The rope on the high ledge. Mind the vents, they throw you to the roof." } } } } },
	Juniper = { title = "JUNIPER  \u{00B7}  CAMPFIRE COOK", color = BUTTER, pitch = 1.15, lines = { { "happy", "Pull up a log! Marshmallows are almost golden." }, { "thinking", "Tock says the mine hums at night. I say that's his stomach." } },
		choices = { { "What's cooking?", "excited", say = { { "excited", "Glowcap stew! It tastes like a sunrise." } } }, { "Any news?", "thinking", say = { { "surprised", "The roots stir every hour. Bank your ore before they wake!" } } }, { "Show my quests", "happy", act = "quests" } } },
	Tock = { title = "TOCK  \u{00B7}  OLD MINER", color = SKY, pitch = 0.7, lines = { { "thinking", "Hrm. Another bright-eyed digger." }, { "proud", "Forty years down there. Never lost a pick. Lost a boot once." } },
		choices = { { "Any mining advice?", "proud", say = { { "proud", "Strike on the beat. A Perfect Strike cracks a vein clean." }, { "happy", "And hit the gold ring on the geode bench. Pays well." } } }, { "Tell me a story", "surprised", say = { { "surprised", "Once I saw the Kiln Golem blink. Swear on my boot." }, { "shy", "...the other boot." } } } } },
}

function M.start(E)
	local plr = E.plr or Players.LocalPlayer
	local hook = E.vmHook or {}
	hook.npcStageOn = true
	local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
	local sg = Instance.new("ScreenGui")
	sg.Name, sg.ResetOnSpawn, sg.IgnoreGuiInset, sg.DisplayOrder, sg.ZIndexBehavior = "NpcStage", false, true, 40, Enum.ZIndexBehavior.Sibling
	sg.Parent = plr:WaitForChild("PlayerGui")
	local root = Instance.new("Frame")
	root.Name, root.Size, root.BackgroundTransparency, root.Visible = "Stage", UDim2.fromScale(1, 1), 1, false
	root.Parent = sg
	if E.addModal then E.addModal(root) end -- the HUD and the world prompts step back while it shows
	local prevNoScrim = hook.noScrim
	hook.noScrim = function() return root.Visible or (prevNoScrim ~= nil and prevNoScrim()) end
	local FONT = Enum.Font.FredokaOne -- drawn plain (NoGum): the kit's HEAD face is a thin condensed one
	local function new(class, parent, props)
		local o = Instance.new(class)
		for k, v in props do o[k] = v end
		if o:IsA("TextLabel") or o:IsA("TextButton") then o:SetAttribute("NoGum", true) o:SetAttribute("IconPass", true) end -- the typewriter drives MaxVisibleGraphemes itself (GumText hides plain text with it)
		o.Parent = parent
		return o
	end
	local plate = new("Frame", root, { Name = "Plate", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.94), Size = touch and UDim2.fromScale(0.88, 0.28) or UDim2.fromScale(0.62, 0.24), BackgroundColor3 = Color3.fromRGB(22, 16, 36), BackgroundTransparency = 0.16 })
	new("UICorner", plate, { CornerRadius = UDim.new(0, 18) })
	local edge = new("UIStroke", plate, { Color = GOLD, Thickness = 2, Transparency = 0.25 })
	new("UIGradient", plate, { Rotation = 90, Transparency = NumberSequence.new(0, 0.12) })
	local tab = new("Frame", plate, { Name = "Nameplate", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.03, 0, 0, 10), Size = UDim2.fromScale(0.46, 0.26), Rotation = -2, BackgroundColor3 = GOLD, ZIndex = 3 })
	new("UICorner", tab, { CornerRadius = UDim.new(0, 10) })
	new("UIStroke", tab, { Color = Color3.fromRGB(30, 20, 44), Thickness = 2 })
	local name = new("TextLabel", tab, { Name = "Name", Size = UDim2.fromScale(0.92, 0.72), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(30, 20, 44), Text = "", ZIndex = 4 })
	new("UITextSizeConstraint", name, { MinTextSize = 14, MaxTextSize = 30 })
	local body = new("TextLabel", plate, { Name = "Line", Size = UDim2.fromScale(0.92, 0.6), Position = UDim2.fromScale(0.04, 0.24), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(250, 244, 255), Text = "", ZIndex = 3 })
	new("UITextSizeConstraint", body, { MinTextSize = 16, MaxTextSize = 30 })
	local more = new("TextLabel", plate, { Name = "More", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.97, 0.94), Size = UDim2.fromScale(0.2, 0.16), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GOLD, Text = touch and "TAP \u{25B8}" or "SPACE \u{25B8}", ZIndex = 3 })
	new("UITextSizeConstraint", more, { MinTextSize = 14, MaxTextSize = 20 })
	local list = new("Frame", root, { Name = "Choices", AnchorPoint = Vector2.new(1, 0), Position = touch and UDim2.fromScale(0.94, 0.3) or UDim2.fromScale(0.94, 0.3), Size = touch and UDim2.fromScale(0.42, 0.36) or UDim2.fromScale(0.22, 0.36), BackgroundTransparency = 1, Visible = false })
	new("UIListLayout", list, { Padding = UDim.new(0.04, 0), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center })
	local pills = {}
	for i = 1, 4 do
		local b = new("TextButton", list, { Name = "Choice" .. i, LayoutOrder = i, Size = UDim2.fromScale(1, 0.22), BackgroundColor3 = Color3.fromRGB(30, 22, 50), BackgroundTransparency = 0.12, AutoButtonColor = false, Text = "", Visible = false })
		new("UICorner", b, { CornerRadius = UDim.new(0.5, 0) })
		local st = new("UIStroke", b, { Color = GOLD, Thickness = 2, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local t = new("TextLabel", b, { Name = "Label", Size = UDim2.fromScale(0.86, 0.62), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(250, 244, 255), Text = "" })
		new("UITextSizeConstraint", t, { MinTextSize = 16, MaxTextSize = 26 })
		t:SetAttribute("IconPass", true)
		pills[i] = { b = b, t = t, st = st }
	end

	local st -- the open stage
	local function sfx(n, p) if E.sfx then pcall(E.sfx, n, p) end end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true -- decor without collision (logs, leaves) may stand in the frame's edge; rock and counters may not

	local function setLine(emo, text)
		st.line, st.shown, st.typing = text, 0, true
		body.Text, body.MaxVisibleGraphemes = text, 0
		more.Visible = false
		CR.setEmotion(st.g, emo)
		st.emo = emo
		if emo == "excited" then st.punch = -2 end
	end
	local function showChoices(on)
		list.Visible = on
		if not on then return end
		local c = M.CAST[st.char]
		local opts = table.clone(c.choices)
		table.insert(opts, { "Leave", "neutral", act = "leave" })
		st.opts = opts
		for i, p in pills do
			local o = opts[i]
			p.b.Visible = o ~= nil
			if o then p.t.Text = "[" .. i .. "]  " .. o[1] end
		end
	end
	local function close()
		if not st then return end
		local s = st
		st = nil
		RunService:UnbindFromRenderStep("NpcStageCam")
		for _, c in s.conns do c:Disconnect() end
		if s.lights then s.lights:Destroy() end
		for p, v in s.hidden do if p.Parent then p.LocalTransparencyModifier = v end end
		local cam = workspace.CurrentCamera
		cam.FieldOfView = s.saved.fov
		cam.CFrame = s.saved.cf
		cam.CameraType = s.saved.type
		plr:SetAttribute("HidePetsUntil", s.saved.pets)
		CR.setEmotion(s.g, "neutral")
		CR.setLook(s.char, nil)
		root.Visible = false
		list.Visible = false
		hook.npcStage = false
		task.delay(0.35, function()
			local blur = game:GetService("Lighting"):FindFirstChild("ModalBlur")
			local lit = workspace:FindFirstChild("NpcStageLights")
			plr:SetAttribute("NpcStageClosed", string.format("camera=%s fov=%.0f lights=%d blur=%.1f hidden=%d open=%s", cam.CameraType.Name, cam.FieldOfView, lit and #lit:GetChildren() or 0, blur and blur.Size or 0, (function() local n = 0 for p in s.hidden do if p.Parent and p.LocalTransparencyModifier > 0.5 then n += 1 end end return n end)(), tostring(st ~= nil)))
		end)
	end
	local function act(a)
		close()
		task.delay(0.15, function()
			if a == "forge" then if hook.open then hook.open() elseif hook.toggle then hook.toggle() end
			elseif a == "eggs" then if hook.hatchery then hook.hatchery() end
			elseif a == "sell" then if hook.openSell then hook.openSell() end
			elseif a == "quests" then if hook.quests then hook.quests() end
			elseif a == "clayEgg" then -- the Keeper's egg: the server's own prompt check and price (ClayCaves)
				local caves = workspace:FindFirstChild("Caves")
				for _, d in caves and caves:GetDescendants() or {} do
					if d:IsA("ProximityPrompt") and d:GetAttribute("ClayEgg") then
						local r = E.R and E.R:FindFirstChild("Clay")
						if r then r:FireServer("buyEgg") end
						break
					end
				end
			end
		end)
	end
	local function pick(i)
		if not st or not list.Visible or not st.opts or not st.opts[i] then return end
		local o = st.opts[i]
		sfx("click", 1)
		if o.act == "leave" then close() return end
		if o.act then act(o.act) return end
		st.queue = table.clone(o.say or {})
		showChoices(false)
		local first = table.remove(st.queue, 1)
		if first then setLine(first[1], first[2]) end
	end
	local function advance()
		if not st then return end
		if st.typing then
			st.shown = #st.line
			body.MaxVisibleGraphemes = -1
			st.typing = false
			more.Visible = true
			return
		end
		local nxt = st.queue and table.remove(st.queue, 1)
		if nxt then setLine(nxt[1], nxt[2]) else more.Visible = false showChoices(true) end
	end
	for i, p in pills do
		p.b.Activated:Connect(function() pick(i) end)
		p.b.MouseEnter:Connect(function()
			if not st or not st.opts or not st.opts[i] then return end
			TweenService:Create(p.b, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Position = UDim2.new(0, -6, p.b.Position.Y.Scale, 0) }):Play()
			p.st.Transparency = 0
			CR.setEmotion(st.g, st.opts[i][2], 1.1, st.emo) -- the NPC reacts to the hovered choice, then goes back to its line
		end)
		p.b.MouseLeave:Connect(function()
			TweenService:Create(p.b, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Position = UDim2.new(0, 0, p.b.Position.Y.Scale, 0) }):Play()
			p.st.Transparency = 0.4
		end)
	end
	plate.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then advance() end
	end)
	UIS.InputBegan:Connect(function(input, gp)
		if not st then return end
		local k = input.KeyCode
		if k == Enum.KeyCode.Escape then close()
		elseif k == Enum.KeyCode.Space or k == Enum.KeyCode.Return then advance()
		elseif k.Value >= Enum.KeyCode.One.Value and k.Value <= Enum.KeyCode.Four.Value then pick(k.Value - Enum.KeyCode.One.Value + 1) end
	end)

	local function frame(g, c) -- the stage camera: head-to-waist above the plate, the NPC in the left third (Gemini vn3: centred, sunk behind the plate, bulky props in front)
		local rig = g.rig
		local rootCF = rig.PrimaryPart.CFrame
		local d = CR.CHAR[g.char]
		local h = d.height * g.s
		local feet = rootCF.Position - rootCF.UpVector * CR.ROOT_Y * g.s
		local look = (rootCF.LookVector * Vector3.new(1, 0, 1)).Unit
		local right = look:Cross(Vector3.yAxis)
		local aim = feet + Vector3.new(0, h * 0.5, 0) -- the waist-to-chest line: it lands a little under the screen's middle
		local face = feet + Vector3.new(0, h * 0.8, 0)
		local D = math.clamp(h * 1.9, 3.2, 9.5) * (c.far or 1) -- small NPCs (Wick, Smudge) closer (Gemini vn4: dwarfed by the campfire)
		local skip = { plr.Character, workspace.CurrentCamera, workspace:FindFirstChild("GloomVis"), workspace:FindFirstChild("NpcStageLights") }
		for p in g.parts or {} do table.insert(skip, p) end -- its own hidden placeholder
		for _, m in (workspace:FindFirstChild("CharRigsVis") or Instance.new("Folder")):GetChildren() do if m ~= rig then table.insert(skip, m) end end -- other NPCs may stand in the back
		rp.FilterDescendantsInstances = skip
		local start = face + look * math.max(h * 0.3, 0.8) -- just in front of the face: its own backpack, tail or tool counts as clutter
		local best, clear, bestF = nil, false, -1
		for _, k in { 1, 0.85, 0.7 } do -- a sphere (0.6) down the sight line: a pot or a post at its edge counts too
			for _, a in { 0, 14, -14, 26, -26, 38, -38, 52, -52, 66, -66 } do
				for _, side in { 0.23, -0.23 } do
					local off = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(look * D * k + right * D * k * side + Vector3.new(0, h * 0.12, 0))
					local hit = workspace:Spherecast(start, 0.6, off, rp)
					if not hit then best, clear = start + off, true break end
					local f = hit.Distance / off.Magnitude
					if f > bestF then bestF, best = f, start + off.Unit * math.max(hit.Distance - 0.4, 2.5) end
				end
				if clear then break end
			end
			if clear then break end
		end
		local cf = CFrame.lookAt(best, aim) * CFrame.Angles(0, -math.rad(c.yaw or 22), 0) * CFrame.Angles(math.rad(2), 0, 0)
		return cf, clear, h, feet, look, right
	end

	local function open(char)
		if st or not M.CAST[char] then return end
		if (E.isBusy and E.isBusy()) or plr:GetAttribute("Seated") or hook.modalOpen then return end
		local g = CR.find(char)
		if not g or not g.rig or not g.rig.PrimaryPart then return end
		local cam = workspace.CurrentCamera
		st = { char = char, g = g, conns = {}, hidden = {}, t0 = os.clock(), punch = 0, px = 0, py = 0,
			saved = { type = cam.CameraType, cf = cam.CFrame, fov = cam.FieldOfView, pets = plr:GetAttribute("HidePetsUntil") } }
		hook.npcStage = true
		local c = M.CAST[char]
		local cf, clear, h, feet, look, right = frame(g, c)
		local lit = c.lit or 1
		st.from, st.to = cam.CFrame, cf
		-- the portrait lights (client only)
		local folder = Instance.new("Folder")
		folder.Name = "NpcStageLights"
		local function lamp(pos, color, b, range)
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.Position = "StageLight", true, false, false, false, 1, Vector3.new(0.2, 0.2, 0.2), pos
			local l = Instance.new("PointLight")
			l.Color, l.Brightness, l.Range, l.Shadows = color, b, range, false
			l.Parent = p
			p.Parent = folder
		end
		local keyDir = CFrame.Angles(0, math.rad(35), 0):VectorToWorldSpace(look)
		lamp(feet + Vector3.new(0, h * 0.72, 0) + keyDir * math.max(h * 0.45, 2.2), Color3.fromRGB(255, 226, 190), 0.65 * lit, math.max(h * 1.8, 8) * lit) -- under the face line, close: it lights under a hat brim (Gemini vn3: Maribel's face in shadow)
		lamp(feet + Vector3.new(0, h * 0.95, 0) - look * math.max(h * 0.5, 1.8) - right * 0.6, Color3.fromRGB(150, 190, 255), 0.5, math.max(h * 1.6, 6))
		lamp(cf.Position + Vector3.new(0, 0.4, 0), Color3.fromRGB(255, 240, 225), 0.4 * lit, ((cf.Position - feet).Magnitude + 3) * lit) -- a soft fill from the lens: faces read over the bright forge and campfire behind them (Gemini vn4)
		folder.Parent = workspace
		st.lights = folder
		-- out of the frame: the player's body and view model, the pet
		local function hideIn(m) for _, p in m:GetDescendants() do if (p:IsA("BasePart") or p:IsA("Decal")) and st.hidden[p] == nil then st.hidden[p] = p.LocalTransparencyModifier p.LocalTransparencyModifier = 1 end end end
		if plr.Character then hideIn(plr.Character) end
		hideIn(workspace.CurrentCamera) -- the first-person pickaxe and torch (show1129: in the caves the torch's flame covered Moss's face; PixelClient parks the torch while hook.npcStage)
		plr:SetAttribute("HidePetsUntil", os.clock() + 3600)
		CR.setLook(char, cf.Position)
		name.Text = c.title
		tab.BackgroundColor3, edge.Color = c.color, c.color
		root.Visible = true
		list.Visible = false
		st.queue = {}
		for i = 2, #c.lines do table.insert(st.queue, c.lines[i]) end
		setLine(c.lines[1][1], c.lines[1][2])
		sfx("open", c.pitch)
		task.delay(0.3, function() -- the modal blur (16) softened to a portrait's depth of field
			local blur = hook.blur or game:GetService("Lighting"):FindFirstChild("ModalBlur")
			if blur and st then TweenService:Create(blur, TweenInfo.new(0.3), { Size = touch and 5 or 8 }):Play() end
		end)
		local fovTo = 42
		RunService:BindToRenderStep("NpcStageCam", 2001, function(dt)
			if not st then return end
			local t = os.clock() - st.t0
			local a = 1 - (1 - math.clamp(t / 0.38, 0, 1)) ^ 5 -- Quint Out
			local mp = UIS:GetMouseLocation()
			local vp = cam.ViewportSize
			local mx, my = math.clamp((mp.X / math.max(vp.X, 1)) * 2 - 1, -1, 1), math.clamp((mp.Y / math.max(vp.Y, 1)) * 2 - 1, -1, 1)
			if touch then mx, my = 0, 0 end
			st.px += (mx - st.px) * math.min(1, dt * 4)
			st.py += (my - st.py) * math.min(1, dt * 4)
			st.punch += (0 - st.punch) * math.min(1, dt * 5)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = st.from:Lerp(st.to, a) * CFrame.Angles(-math.rad(0.8) * st.py * a, -math.rad(1.5) * st.px * a, 0)
			cam.FieldOfView = st.saved.fov + (fovTo + st.punch - st.saved.fov) * a
			for _, p in cam:GetDescendants() do -- the first-person torch, hands and pick ride on the camera
				if (p:IsA("BasePart") or p:IsA("Decal")) and st.hidden[p] == nil then st.hidden[p] = p.LocalTransparencyModifier p.LocalTransparencyModifier = 1 end
			end
			if st.typing then -- the typewriter: 35 letters a second, a soft voice blip every few
				local before = math.floor(st.shown)
				st.shown = math.min(#st.line, st.shown + dt * 35)
				body.MaxVisibleGraphemes = math.floor(st.shown)
				if math.floor(st.shown / 4) > math.floor(before / 4) then sfx("pluck", (M.CAST[st.char].pitch or 1) + math.random() * 0.06) end
				if st.shown >= #st.line then st.typing = false more.Visible = true end
			end
		end)
		table.insert(st.conns, plr:GetAttributeChangedSignal("InCave"):Connect(close))
		table.insert(st.conns, plr:GetAttributeChangedSignal("Seated"):Connect(close))
		table.insert(st.conns, plr.CharacterRemoving:Connect(close))
		-- the self-check the test reads (spike/npc_stage_test.py): where the NPC sits on screen, the ray, the text floor
		task.delay(0.6, function()
			if not st or st.g ~= g then return end
			local v = cam:WorldToViewportPoint(feet + Vector3.new(0, h * 0.65, 0))
			local blur = game:GetService("Lighting"):FindFirstChild("ModalBlur")
			plr:SetAttribute("NpcStageCheck", string.format("%s x=%.2f y=%.2f clear=%s fov=%.0f camera=%s blur=%.1f lights=%d minText=%d plate=%.2f,%.2f", char, v.X / cam.ViewportSize.X, v.Y / cam.ViewportSize.Y, tostring(clear), cam.FieldOfView, cam.CameraType.Name, blur and blur.Size or -1, #folder:GetChildren(), body:FindFirstChildOfClass("UITextSizeConstraint").MinTextSize, plate.AbsolutePosition.X / cam.ViewportSize.X, (plate.AbsolutePosition.X + plate.AbsoluteSize.X) / cam.ViewportSize.X))
		end)
	end
	M.open, M.close = open, close

	-- Talk prompts: the NPCs with no prompt of their own get a client "Talk" (F) over the head; the Keeper's and Moss's own
	-- prompts open the stage too (their server jobs still run)
	local made = {}
	local OWN = { KilnKeeper = "Keeper", Moss = "FindMoss" }
	task.spawn(function()
		while true do
			task.wait(1)
			for _, g in CR.list() do
				local c = M.CAST[g.char]
				if c and g.anchor and g.anchor.Parent and not made[g.anchor] then
					local own = false
					if OWN[g.char] then
						for _, p in (g.key or g.anchor.Parent):GetDescendants() do
							if p:IsA("ProximityPrompt") and p:GetAttribute(OWN[g.char]) ~= nil and p.Enabled then own = true break end
						end
					end
					made[g.anchor] = true
					if not own then
						local at = Instance.new("Attachment")
						at.Name = "TalkPoint"
						at.WorldPosition = g.rig.PrimaryPart.Position + Vector3.new(0, CR.CHAR[g.char].height * g.s * 0.4, 0)
						local pr = Instance.new("ProximityPrompt")
						pr.ActionText, pr.ObjectText, pr.KeyboardKeyCode, pr.GamepadKeyCode = "Talk", c.title:match("^([^\u{00B7}]+)"):gsub("%s+$", ""), Enum.KeyCode.F, Enum.KeyCode.ButtonY
						pr.MaxActivationDistance, pr.RequiresLineOfSight, pr.Style, pr.HoldDuration = 10, false, Enum.ProximityPromptStyle.Custom, 0
						pr:SetAttribute("NpcTalk", g.char)
						pr.Parent = at
						at.Parent = g.anchor
					end
				end
			end
		end
	end)
	PPS.PromptTriggered:Connect(function(prompt)
		local who = prompt:GetAttribute("NpcTalk") or (prompt:GetAttribute("Keeper") and "KilnKeeper") or (prompt:GetAttribute("FindMoss") ~= nil and "Moss")
		if who then open(who) end
	end)
	-- Studio test hooks (spike/npc_stage_test.py): DevNpcStage = a name opens (forced past the busy checks), "" closes;
	-- DevNpcEmotion = an emotion name plays on the open NPC
	plr:GetAttributeChangedSignal("DevNpcStage"):Connect(function()
		local n = plr:GetAttribute("DevNpcStage")
		if n == nil or n == "" then close() else close() open(n) end
	end)
	plr:GetAttributeChangedSignal("DevNpcEmotion"):Connect(function()
		local e = plr:GetAttribute("DevNpcEmotion")
		if st and e then CR.setEmotion(st.g, e) st.emo = e end
	end)
	plr:GetAttributeChangedSignal("DevNpcPick"):Connect(function()
		local i = plr:GetAttribute("DevNpcPick")
		if i and st then st.queue, st.typing = {}, false body.MaxVisibleGraphemes = -1 showChoices(true) pick(i) end
	end)
end

return M
