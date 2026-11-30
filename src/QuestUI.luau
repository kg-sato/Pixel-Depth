-- QuestUI (ReplicatedStorage.Shared.QuestUI), started by PixelClient. The quest menu and the tutorial guide, v1 (the user,
-- 2026-11-10). Rules and data: Shared.Quests; the server counts, pays and saves (remote "Quest").
--   * the QUESTS panel (the QUESTS button in the left column, the J key, or the notice board in town): STORY and DAILY tabs,
--     three rows each with a progress bar, the reward and a CLAIM button
--   * the tutorial: the open story quest's hint shows in the game's step card (E.vmHook.questHint) and a bobbing marker
--     hangs over the place it leads to (the cart, a deposit, Bolt's stall, the forge, the incubator, the relic chest)
local Quests = require(script.Parent:WaitForChild("Quests"))
local M = {}

function M.start(E)
	local R, plr, gui, new, S, fit, text, panel, button = E.R, E.plr, E.gui, E.new, E.S, E.fit, E.text, E.panel, E.button
	local openPanel, closePanel, ribbonTitle, closeButton, sfx, pop, tween, setKind, toast = E.openPanel, E.closePanel, E.ribbonTitle, E.closeButton, E.sfx, E.pop, E.tween, E.setKind, E.toast
	local INK, WHITE, MINT, GOLD, LILAC = E.INK, E.WHITE, E.MINT, E.GOLD, E.LILAC
	local MUTED, DEEP_MINT = Color3.fromRGB(107, 90, 128), Color3.fromRGB(32, 156, 92)
	local UIS, RunService = game:GetService("UserInputService"), game:GetService("RunService")
	local QuestR = R:WaitForChild("Quest", 20)
	if not QuestR then return end
	local hook = E.vmHook
	local q = Quests.clean(nil, Quests.day())
	local tab = "story"

	local win = panel(gui, S(820, 470), S(640, 300), Vector2.new(0.5, 0.5), "panel")
	fit(win, 820, 470)
	win.Name, win.Visible = "Quests", false
	if E.addModal then E.addModal(win) end
	ribbonTitle(win, "QUESTS", "ribbonLilac", 0.36)
	local close = closeButton(win, "QuestsClose")
	local tabs = {}
	for i, k in { "story", "daily" } do
		local b = button(win, k:upper(), UDim2.fromScale(0.2, 0.1), UDim2.fromScale(0.06 + (i - 1) * 0.22, 0.13), nil, "tab")
		b.ZIndex = 6
		tabs[k] = b
	end
	local note = text(win, "", UDim2.fromScale(0.4, 0.06), UDim2.fromScale(0.94, 0.18), Vector2.new(1, 0.5), MUTED, 700, false)
	note.TextXAlignment, note.ZIndex = Enum.TextXAlignment.Right, 6

	local rows = {}
	for i = 1, 3 do
		local f = panel(win, UDim2.fromScale(0.9, 0.205), UDim2.fromScale(0.5, 0.27 + (i - 1) * 0.225), Vector2.new(0.5, 0), "card")
		f.ZIndex = 6
		local r = { f = f }
		r.title = text(f, "", UDim2.fromScale(0.6, 0.34), UDim2.fromScale(0.04, 0.22), Vector2.new(0, 0.5), INK, 700, false)
		r.title.TextXAlignment, r.title.ZIndex = Enum.TextXAlignment.Left, 7
		r.reward = text(f, "", UDim2.fromScale(0.36, 0.28), UDim2.fromScale(0.04, 0.58), Vector2.new(0, 0.5), MUTED, 700, false)
		r.reward.TextXAlignment, r.reward.ZIndex = Enum.TextXAlignment.Left, 7 -- title 0.05-0.39, reward 0.44-0.72: they touched (ui_align_audit 2026-11-27, quests: 3 overlaps)
		local bar = new("Frame", f, { Size = UDim2.fromScale(0.6, 0.14), Position = UDim2.fromScale(0.04, 0.84), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = E.GLASS and Color3.fromRGB(44, 24, 72) or Color3.fromRGB(240, 234, 246), -- a pale, outlined, taller track: a filled-in empty bar read as a full one (Gemini UI review, twice)
		 BorderSizePixel = 0, ZIndex = 7 })
		new("UIStroke", bar, { Color = Color3.fromRGB(190, 176, 214), Thickness = 1.5 })
		new("UICorner", bar, { CornerRadius = UDim.new(0.5, 0) })
		r.fill = new("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = MINT, BorderSizePixel = 0, ZIndex = 8 })
		new("UICorner", r.fill, { CornerRadius = UDim.new(0.5, 0) })
		r.count = text(f, "", UDim2.fromScale(0.28, 0.44), UDim2.fromScale(0.82, 0.5), Vector2.new(0.5, 0.5), MUTED, 700, false)
		r.count.ZIndex = 7
		r.claim = button(f, "CLAIM", UDim2.fromScale(0.24, 0.56), UDim2.fromScale(0.82, 0.5), Vector2.new(0.5, 0.5), "mint")
		r.claim.ZIndex = 8
		r.claim.Activated:Connect(function()
			if r.id then QuestR:FireServer("claim", r.id) end
		end)
		rows[i] = r
	end

	local function rewardText(d) return d.coins and ("+" .. d.coins .. " COINS") or ("+" .. (d.gems or 0) .. " GEMS") end
	local function items() -- up to three { def, progress, state } for the open tab; state: "open" | "done" | "claimed" | "locked"
		local out = {}
		if tab == "story" then
			for k = q.story, math.min(q.story + 2, #Quests.STORY) do
				local d = Quests.STORY[k]
				local p = k == q.story and q.sp or (k == q.story + 1 and (q.np or 0) or 0) -- the next quest already counts while this one waits
				table.insert(out, { d, p, k > q.story and "locked" or (p >= d.n and "done" or "open") })
			end
		else
			for _, d in Quests.dailies(q.day) do
				local p = q.d[d.id] or 0
				table.insert(out, { d, p, q.c[d.id] and "claimed" or (p >= d.n and "done" or "open") })
			end
		end
		return out
	end
	local function claimable()
		local st = Quests.STORY[q.story]
		if st and q.sp >= st.n then return true end
		for _, d in Quests.dailies(q.day) do if (q.d[d.id] or 0) >= d.n and not q.c[d.id] then return true end end
		return false
	end

	local btn, dot
	local readyLine, readySince = nil, nil -- the claim line and when it came due (the caves show it in short bursts)
	local function readyShown() -- the claim line, or nil while the caves rest from it (6 s when it comes due, then 6 s every 90 s)
		if not readyLine or not readySince then return nil end
		local age = os.clock() - readySince
		local okT, T = pcall(require, script.Parent:FindFirstChild("ToastManager"))
		if okT and T and T.busy and T.busy() then return nil end -- v16.1 (audit 6:00, 9:58): never beside QUEST COMPLETE or an arrival banner
		if age < 2.5 then return nil end -- the QUEST COMPLETE toast says it first; the card waits so the two never stack (Gemini full1121c)
		return (not E.plr:GetAttribute("InCave") or age < 8.5 or (age % 90) < 6) and readyLine or nil -- 6 s in the caves, not 12 (Gemini full1122e 180-188 s: a pinned banner on arrival)
	end
	local function refresh()
		for k, b in tabs do setKind(b, k == tab and "tabOn" or "tab") end
		local list = items()
		for i, r in rows do
			local it = list[i]
			r.f.Visible = it ~= nil
			if it then
				local d, p, state = it[1], it[2], it[3]
				r.id = state == "done" and d.id or nil
				r.title.Text = state == "locked" and ("NEXT: " .. d.title) or d.title
				r.title.TextTransparency = state == "locked" and 0.45 or 0
				r.reward.Text = rewardText(d)
				r.fill.BackgroundColor3 = state == "open" and MINT or DEEP_MINT
				tween(r.fill, 0.3, { Size = UDim2.fromScale(math.clamp(p / d.n, 0, 1), 1) })
				r.claim.Visible = state == "done"
				r.count.Visible = state ~= "done"
				r.count.Text = state == "claimed" and "CLAIMED" or (state == "locked" and p == 0) and "LOCKED" or (p .. " / " .. d.n)
			end
		end
		if tab == "story" then
			note.Text = q.story > #Quests.STORY and "ALL STORY QUESTS DONE. MORE SOON!" or ("QUEST " .. q.story .. " OF " .. #Quests.STORY)
		end
		local can = claimable()
		if dot then dot.Visible = can end
		-- the tutorial line in the step card
		local st = Quests.STORY[q.story]
		local g, gp = Quests.guide(q) -- a finished quest keeps leading: the next step, plus where the reward waits
		if g and st and q.sp >= st.n and gp >= g.n then g = nil end -- the next step is done too: only the claim is left to do
		local UIS = game:GetService("UserInputService")
		local keys = UIS.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and not E.plr:GetAttribute("DevTouch") -- a phone or pad has no J key: point at the QUESTS button
		-- directive v13: one or two crisp lines (34 characters at most); a waiting reward is the one call to action
		hook.questCave = st ~= nil and st.cave == true and q.sp < st.n -- a cave-only step: in town the card says to ride down instead
		local ready = st ~= nil and q.sp >= st.n
		readyLine = ready and (keys and "Reward ready! Press J to claim" or "Reward ready! Tap QUESTS") or nil
		if ready then readySince = readySince or os.clock() else readySince = nil end
		hook.questHint = st and (ready and readyShown() or (not ready and st.hint) or nil) or nil -- state updates come often: the burst rule applies here too
	end
	-- directive v13 (Gemini full1121a: "Reward ready" stayed pinned through a whole cave run): in the caves the waiting reward
	-- shows for 12 s when it comes due, then for 6 s every 90 s; in town it stays until claimed
	task.spawn(function()
		local wasIn = nil
		while true do
			task.wait(0.5)
			local inCave = E.plr:GetAttribute("InCave") == true
			if inCave ~= wasIn then -- down in the caves the 12 s showing starts again
				wasIn = inCave
				if inCave and readySince then readySince = os.clock() end
			end
			if readyLine and readySince then
				hook.questHint = readyShown()
			end
		end
	end)
	for k, b in tabs do
		b.Activated:Connect(function()
			tab = k
			sfx("tab")
			refresh()
		end)
	end

	local function open()
		if win.Visible or (E.isBusy and E.isBusy()) then return end
		QuestR:FireServer("get")
		refresh()
		openPanel(win)
		sfx("sparkle", 1.2)
		for i, r in rows do -- the rows drop in one after another
			local sc = r.f:FindFirstChild("Pop") or new("UIScale", r.f, { Name = "Pop" })
			sc.Scale = 0.86
			task.delay(0.05 * i, function() tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back) end)
		end
	end
	local function shut() if win.Visible then closePanel(win) end end
	if E.vmHook then E.vmHook.quests = function() if win.Visible then shut() else open() end end end -- the utility wheel and the notebook's ribbon
	close.Activated:Connect(shut)
	UIS.InputBegan:Connect(function(io, gp)
		if gp then return end
		if io.KeyCode == Enum.KeyCode.J then if win.Visible then shut() else open() end end
	end)
	btn = button(gui, "QUESTS", S(76, 76), S(20, 320), nil, "lilac", "star", true)
	fit(btn, 1, 1)
	btn.Name = "QuestsButton"
	btn.Activated:Connect(function() if win.Visible then shut() else open() end end)
	dot = new("Frame", btn, { Name = "Dot", Size = UDim2.fromScale(0.26, 0.26), Position = UDim2.fromScale(0.9, 0.1), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(216, 69, 107), BorderSizePixel = 0, ZIndex = 5, Visible = false }) -- a berry wax seal with a bark edge (was a pink dot with a white ring)
	dot:SetAttribute("Overhang", true) -- a notification dot on the corner
	new("UICorner", dot, { CornerRadius = UDim.new(0.5, 0) })
	new("UIStroke", dot, { Color = Color3.fromRGB(59, 36, 22), Thickness = 3 })
	task.spawn(function()
		for _ = 1, 50 do
			if E.addRow then E.addRow(btn, 76) return end
			task.wait(0.1)
		end
	end)

	local got = false
	QuestR.OnClientEvent:Connect(function(state, paid)
		got = true
		local was = claimable()
		q = Quests.clean(state, type(state) == "table" and tonumber(state.day) or Quests.day())
		q.day = type(state) == "table" and tonumber(state.day) or q.day
		refresh()
		if paid then -- a claim went through: the row pops, coins fly to the purse, the miner cheers
			sfx("claim")
			toast(paid.coins and ("QUEST DONE  +" .. paid.coins .. " COINS") or ("QUEST DONE  +" .. (paid.gems or 0) .. " GEMS"), GOLD, true)
			for _, r in rows do if r.f.Visible then pop(r.f, 1.06, 0.3) end end
			if paid.coins and E.fly and E.goldPill and win.Visible then
				local at = win.AbsolutePosition + win.AbsoluteSize / 2 + game:GetService("GuiService"):GetGuiInset()
				E.fly("coin", UDim2.fromOffset(at.X, at.Y), E.goldPill, 8, 0.05)
			end
			if hook.emote then hook.emote("cheer") end
		elseif claimable() and not was then
			sfx("sparkle", 1.4)
			toast(game:GetService("UserInputService").KeyboardEnabled and "QUEST COMPLETE!  PRESS J TO CLAIM" or "QUEST COMPLETE!  OPEN QUESTS TO CLAIM", MINT, true, 1.5) -- a beat later: on arrival it landed with the step card and a tip
			if btn.Visible then pop(btn, 1.3, 0.4) end
		end
	end)
	R.Fx.OnClientEvent:Connect(function(kind) if kind == "openQuests" then open() end end)
	task.spawn(function() -- the first request can arrive before the profile has loaded: ask until answered
		for _ = 1, 20 do
			if got then return end
			QuestR:FireServer("get")
			task.wait(1.5)
		end
	end)

	-- the guide marker: a small sign over the place the open story quest leads to. It is drawn on the HUD from the place's
	-- screen position (like the ore glints), so it shows through walls and slides to the screen edge when the place is out of view
	local marker = new("Frame", gui, { Name = "QuestMarker", Size = S(82, 48), AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 1 })
	local tip = new("Frame", marker, { Size = UDim2.fromScale(0.2, 0.35), Position = UDim2.fromScale(0.5, 0.72), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, BackgroundColor3 = GOLD, BorderSizePixel = 0 })
	new("UIAspectRatioConstraint", tip, { AspectRatio = 1 })
	new("UIStroke", tip, { Color = INK, Thickness = 2 })
	-- a small wooden plank with cream capitals (Field Notebook pass 2026-11-12; was a white pill)
	local tag = new("Frame", marker, { Size = UDim2.fromScale(1, 0.6), BackgroundColor3 = E.GLASS and Color3.fromRGB(60, 42, 120) or Color3.fromRGB(138, 90, 51), BackgroundTransparency = E.GLASS and 0.12 or 0, BorderSizePixel = 0, ZIndex = 2 }) -- cut-glass kit: a smoked glass tag with a light edge
	new("UICorner", tag, { CornerRadius = UDim.new(0.14, 0) })
	new("UIStroke", tag, { Color = E.GLASS and Color3.fromRGB(236, 226, 255) or Color3.fromRGB(59, 36, 22), Thickness = E.GLASS and 1.5 or 3 })
	new("UIGradient", tag, { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 176, 160)) })
	local tagText = text(tag, "", UDim2.fromScale(0.84, 0.72), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Color3.fromRGB(255, 247, 226), 700)
	tagText.Font, tagText.TextStrokeColor3 = E.HEAD or Enum.Font.Bangers, E.GLASS and Color3.fromRGB(30, 20, 66) or Color3.fromRGB(59, 36, 22)
	tagText.ZIndex = 3
	local PLACE = { cart = { "HubCart", "RIDE" }, sell = { "SellStall", "SELL" }, forge = { "Forge", "FORGE" }, egg = { "Incubator", "EGG" }, chest = { "DailyChest", "OPEN" } }
	-- chapter 2's places in the caves (2026-11-27): the prompt attribute to look for, the word on the sign
	local CAVEPT = { warden = { "BossGate", "WARDEN" }, clay = { "ClayPortal", "DOWN" }, jars = { "ClayJar", "SMASH" }, echo = { "Echo", "TAP" }, geode = { "GeodeAnvil", "CRACK" }, fossil = { "Fossil", "BRUSH" } }
	local caveCache, caveAt = {}, 0
	local function cavePrompts(attr) -- the prompts with that attribute in the caves, scanned at most every 10 s
		if os.clock() - caveAt > 10 then
			caveAt, caveCache = os.clock(), {}
			local caves = workspace:FindFirstChild("Caves")
			for _, d in caves and caves:GetDescendants() or {} do
				if d:IsA("ProximityPrompt") then
					for k in CAVEPT do
						local a = CAVEPT[k][1]
						if d:GetAttribute(a) ~= nil then caveCache[a] = caveCache[a] or {} table.insert(caveCache[a], d) end
					end
				end
			end
		end
		return caveCache[attr] or {}
	end
	local function target() -- the world position and the word, or nil
		local st, sp = Quests.guide(q)
		if not st or sp >= st.n or not st.point then return nil end -- chapter 2 quests have no place to point at
		local inCave = plr:GetAttribute("InCave")
		local hub, caves = workspace:FindFirstChild("Hub"), workspace:FindFirstChild("Caves")
		local function over(m, word)
			if not m then return nil end
			local cf, size = m:GetBoundingBox()
			return cf.Position + Vector3.new(0, size.Y / 2 + 2.5, 0), word
		end
		if st.point == "deposit" then
			if not inCave then return over(hub and hub:FindFirstChild("HubCart", true), "RIDE") end
			local h, deps = E.hrp(), caves and caves:FindFirstChild("Deposits")
			local best, bd
			for _, d in deps and h and deps:GetChildren() or {} do
				local c = d.PrimaryPart
				if c and c.Transparency < 1 then -- an extracted deposit hides until it grows back
					local m = (c.Position - h.Position).Magnitude
					if not bd or m < bd then best, bd = c, m end
				end
			end
			if best then return best.Position + Vector3.new(0, 3.5, 0), "MINE" end
			return nil
		end
		local cp = CAVEPT[st.point]
		if cp then
			if not inCave then return over(hub and hub:FindFirstChild("HubCart", true), "RIDE") end
			local h, best, bd = E.hrp(), nil, nil
			for _, pr in cavePrompts(cp[1]) do
				local v = pr:GetAttribute(cp[1])
				local par = pr.Parent
				local at = par and (par:IsA("Attachment") and par.WorldPosition or (par:IsA("BasePart") and par.Position))
				if at and pr.Enabled and h and (st.point ~= "warden" or v == true or v == 1) then
					local m = (at - h.Position).Magnitude
					if not bd or m < bd then best, bd = at, m end
				end
			end
			if best then return best + Vector3.new(0, 3.5, 0), cp[2] end
			return nil
		end
		if inCave then -- the place is up in town: lead back to the camp's cart
			local body = caves and caves:FindFirstChild("CartBody", true)
			if body then return body.Position + Vector3.new(0, 4.5, 0), "RIDE UP" end
			return nil
		end
		local p = PLACE[st.point]
		return over(p and hub and hub:FindFirstChild(p[1], true), p and p[2])
	end
	local nextScan, pos = 0, nil
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now >= nextScan then
			nextScan = now + 0.5
			local word
			pos, word = target()
			if word then tagText.Text = word end
			if dot and dot.Visible and btn.Visible then pop(dot, 1.35, 0.4) end -- the claim dot keeps beating
		end
		local busy = E.isBusy and E.isBusy() or plr:GetAttribute("Seated") == true or hook.wheelOpen == true or hook.arOpen == true or hook.homeHolding == true or (hook.noScrim ~= nil and hook.noScrim()) -- (homeHolding: the hearthstone ring sits mid-screen, wheel_test 2026-11-22) not in a minigame, a cart ride, or under the wheel or the settings
		for _, m in hook.modals or {} do if m.Visible then busy = true end end
		local h = E.hrp()
		local far = pos and h and (pos - h.Position).Magnitude or 0
		if h and not busy then -- v16.1 (audit 4:10): reading the Deep Chronicle, no RIDE sign floats over the slab
			local hub = workspace:FindFirstChild("Hub")
			local ch = hub and hub:FindFirstChild("Chronicle")
			if ch and ch:IsA("Model") and (ch:GetPivot().Position - h.Position).Magnitude < 26 then busy = true end
			local rm = hub and hub:FindFirstChild("RefineryMouth") -- and none beside the refinery's STIR prompt (tour full1126v161 view 15)
			if rm and rm:IsA("BasePart") and (rm.Position - h.Position).Magnitude < 16 then busy = true end
		end
		-- a sign near its place, not a pill hanging in the air all through the caves (the user, 2026-11-10)
		hook.bossBarUI = hook.bossBarUI or gui:FindFirstChild("BossBar", true) -- found once, not searched every frame
		local boss = hook.bossBarUI
		marker.Visible = pos ~= nil and not busy and far <= (tagText.Text == "RIDE UP" and 14 or 60) and not (tagText.Text == "MINE" and far < 9) and not (tagText.Text == "RIDE" and far < 24) and not (boss and boss.Visible) -- at the ore or in a boss fight the sign only clutters (views full1122h 06, 07)
		if not marker.Visible then return end
		local cam = workspace.CurrentCamera
		local v = cam:WorldToViewportPoint(pos)
		local vp = cam.ViewportSize
		local x, y = v.X, v.Y
		if v.Z < 0 then x, y = vp.X - x, vp.Y * 0.9 end -- behind you: point along the bottom edge
		x = math.clamp(x, vp.X * 0.27, vp.X * 0.8) -- stay between the side columns
		y = math.clamp(y - math.abs(math.sin(now * 3)) * vp.Y * 0.02, vp.Y * 0.28, vp.Y * 0.66) -- under the step card and the currency pills (0.24 touched the gem pill by a pixel), over the talisman
		local sc = gui:FindFirstChild("StepCard") -- 2026-11-28 (play1128c): a MINE / RIDE sign beside the step card read as part of it; it drops below the card
		if sc and sc.Visible and x > sc.AbsolutePosition.X - 60 then y = math.max(y, sc.AbsolutePosition.Y + sc.AbsoluteSize.Y + (gui.IgnoreGuiInset and 0 or game:GetService("GuiService"):GetGuiInset().Y) + 40) end
		marker.Position = UDim2.fromOffset(x, y - (gui.IgnoreGuiInset and 0 or game:GetService("GuiService"):GetGuiInset().Y))
		do -- held at the screen edge, the gold tip leaves the tag's foot and points the way (Gemini town_n2: a RIDE tag floating over empty grass)
			local tx, ty = v.X, v.Y
			if v.Z < 0 then tx, ty = vp.X - v.X, vp.Y * 1.5 end
			local dx, dy = tx - x, ty - y
			local m = math.sqrt(dx * dx + dy * dy)
			tip.Position = m > 40 and UDim2.fromScale(0.5 + dx / m * 0.62, 0.3 + dy / m * 0.62) or UDim2.fromScale(0.5, 0.72)
			if m > 40 and not plr:GetAttribute("InCave") then marker.Visible = false end -- in town the step card and the minimap already point the way; a tag held at the screen edge read as a stray prompt over the grass (Gemini town_n5)
		end
		local mp, ms = marker.AbsolutePosition, marker.AbsoluteSize
		local hud = gui:FindFirstChild("CaveHud")
		local over = { gui:FindFirstChild("StepCard"), hud and hud.Visible and hud:FindFirstChild("TipBanner") or nil }
		for _, c in gui:GetChildren() do if c.Name == "PromptUI" or c.Name == "Toast" then table.insert(over, c) end end
		for _, c in over do -- a prompt bubble says what to do, and the step card, tip ribbon and toast lane are taken: the marker yields where it would sit on one
			if c.Visible then
				local cp, cs = c.AbsolutePosition, c.AbsoluteSize
				local pad = 12
				if mp.X < cp.X + cs.X + pad and cp.X < mp.X + ms.X + pad and mp.Y < cp.Y + cs.Y + pad and cp.Y < mp.Y + ms.Y + pad then marker.Visible = false end
			end
		end
	end)
end

return M
