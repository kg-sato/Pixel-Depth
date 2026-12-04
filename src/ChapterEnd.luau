-- ChapterEnd (ReplicatedStorage.Shared.ChapterEnd), shown by Shared.BossClient. Finish Pass (2026-12-04, vault Briefs/Finish Pass):
-- World 1 ships with two layers, so the Kiln Golem win ends the chapter. Once the Golem's reward chest has closed, a brass card
-- says CHAPTER ONE COMPLETE with the player's own numbers and what is left to chase (the pickaxe ladder, the Codex, the lanterns).
-- Studio hook: player attribute DevChapterEnd = true shows it at once (spike/chapter_test.py).
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local M = {}

local SLATE, BRASS, GOLD = Color3.fromRGB(23, 19, 30), Color3.fromRGB(216, 162, 74), Color3.fromRGB(255, 205, 80)
local CREAM, LILAC = Color3.fromRGB(244, 236, 222), Color3.fromRGB(196, 176, 232)
local BODY = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Bold)
local DIGITS = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

local function make(cls, parent, props)
	local o = Instance.new(cls)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end

local function words(parent, text, size, pos, color, font, align)
	local l = make("TextLabel", parent, { Size = size, Position = pos, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Text = text,
		TextColor3 = color, TextScaled = true, TextWrapped = true, TextXAlignment = align or Enum.TextXAlignment.Center, ZIndex = 3 })
	if typeof(font) == "Font" then l.FontFace = font else l.Font = font end
	return l
end

function M.numbers(C, st) -- the card's rows from the player's state (also read by the test)
	st = st or {}
	local codex = st.codex or {}
	local ores, oreAll, pets, lanterns = 0, 0, 0, 0
	for L = 1, C.OPEN_LAYERS or 3 do oreAll += #C.LAYERS[L][4] end
	for k in codex.ore or {} do if (tonumber(string.match(k, "^(%d+)%.")) or 99) <= (C.OPEN_LAYERS or 3) then ores += 1 end end
	for _ in codex.pet or {} do pets += 1 end
	local petAll = 0
	for _ in C.PETS do petAll += 1 end
	for _, v in st.lanterns or {} do if v then lanterns += 1 end end
	local pick = C.PICKS[st.pick or 1]
	local name = string.gsub(string.upper(pick and pick.name or "WOOD"), "%s*PICKAXE$", "") -- the row already says PICKAXE (a long name shrank its text)
	return {
		{ "PICKAXE", name .. "  (T" .. tostring(st.pick or 1) .. "/" .. #C.PICKS .. ")" },
		{ "ORES FOUND", ores .. "/" .. oreAll },
		{ "PETS FOUND", pets .. "/" .. petAll },
		{ "LANTERNS", lanterns .. "/" .. (C.LANTERN and C.LANTERN.count or 3) },
	}
end

function M.show(E)
	local plr = E.plr
	local pg = plr:WaitForChild("PlayerGui")
	local t0 = os.clock()
	repeat -- the Golem's reward chest owns the screen first: the card waits until the player collects it (a 10 min cap only for a lost chest)
		task.wait(0.25)
		local chest = pg:FindFirstChild("DailyChest")
	until not (chest and chest.Enabled) or os.clock() - t0 > 600
	if pg:FindFirstChild("ChapterEnd") then return end
	local C = require(script.Parent:WaitForChild("Config"))
	local rows = M.numbers(C, E.getState and E.getState())
	local gui = make("ScreenGui", pg, { Name = "ChapterEnd", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 14, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local veil = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 3, 12), BackgroundTransparency = 1, BorderSizePixel = 0 })
	TweenService:Create(veil, TweenInfo.new(0.5), { BackgroundTransparency = 0.35 }):Play()
	local card = make("Frame", gui, { Name = "Card", Size = UDim2.fromScale(0.5, 0.66), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = SLATE, BackgroundTransparency = 0.06, BorderSizePixel = 0, ZIndex = 2 })
	make("UIAspectRatioConstraint", card, { AspectRatio = 1.3 })
	make("UICorner", card, { CornerRadius = UDim.new(0.06, 0) })
	make("UIStroke", card, { Color = BRASS, Thickness = 2 })
	local sc = make("UIScale", card, { Scale = 0.86 })
	TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	words(card, "CHAPTER ONE COMPLETE", UDim2.fromScale(0.86, 0.12), UDim2.fromScale(0.5, 0.11), GOLD, Enum.Font.FredokaOne)
	words(card, "The Kiln Golem yields. Rootholm and the Clay Caves are yours.", UDim2.fromScale(0.84, 0.07), UDim2.fromScale(0.5, 0.22), LILAC, BODY)
	local box = make("Frame", card, { Size = UDim2.fromScale(0.84, 0.4), Position = UDim2.fromScale(0.5, 0.48), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(36, 28, 46), BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 2 })
	make("UICorner", box, { CornerRadius = UDim.new(0.08, 0) })
	for i, r in rows do
		local y = (i - 0.5) / #rows
		words(box, r[1], UDim2.fromScale(0.4, 0.17), UDim2.fromScale(0.25, y), LILAC, BODY, Enum.TextXAlignment.Left)
		words(box, r[2], UDim2.fromScale(0.52, 0.17), UDim2.fromScale(0.7, y), CREAM, DIGITS, Enum.TextXAlignment.Right)
	end
	words(card, "Forge on to the Silver Wing, fill the Codex, find every lantern. The deeper layers wait for the next chapter.",
		UDim2.fromScale(0.84, 0.11), UDim2.fromScale(0.5, 0.76), CREAM, BODY)
	local go = make("TextButton", card, { Name = "Continue", Size = UDim2.fromScale(0.36, 0.1), Position = UDim2.fromScale(0.5, 0.9), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = BRASS, Text = "CONTINUE", TextColor3 = SLATE, TextScaled = true, Font = Enum.Font.FredokaOne, AutoButtonColor = true, ZIndex = 3 })
	make("UICorner", go, { CornerRadius = UDim.new(0.3, 0) })
	make("UIPadding", go, { PaddingTop = UDim.new(0.18, 0), PaddingBottom = UDim.new(0.18, 0) })
	if E.sfx then pcall(E.sfx, "sparkle", 1.4) end
	if E.vmHook then E.vmHook.chapterOpen = true end -- PixelClient frees the first-person mouse for CONTINUE
	local closed = false
	local function close()
		if closed then return end
		closed = true
		if E.vmHook then E.vmHook.chapterOpen = false end
		TweenService:Create(veil, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(sc, TweenInfo.new(0.25), { Scale = 0.9 }):Play()
		task.delay(0.3, function() gui:Destroy() end)
	end
	go.Activated:Connect(close)
	return gui
end

function M.attach(E) -- Studio only: DevChapterEnd shows the card without a fight
	if not RunService:IsStudio() then return end
	E.plr:GetAttributeChangedSignal("DevChapterEnd"):Connect(function()
		if E.plr:GetAttribute("DevChapterEnd") then
			E.plr:SetAttribute("DevChapterEnd", nil)
			task.spawn(M.show, E)
		end
	end)
end

return M
