-- UI doctor fixtures (Client, Play). spike/ui_doctor.py selftest builds this screen, scans it with _G.UID_ROOTS = { "DocUIFixture" }
-- and checks every finding against the labels: every widget that MUST be flagged carries DocExpect = "rule[,rule]"; every
-- other one must stay clean. Room 0 holds correct designs that look like bugs (a drop shadow, an icon laid on a button, a
-- see-through hit area over a card, a label inside a clipping strip, scaled and wrapped text); every other room holds one
-- labelled case per rule next to a near-miss just under the rule's threshold. The game's own screen guis are switched off while
-- the fixture is up. _G.UID_FIX_CLEAN = true removes it and switches them back on.
local pg = game.Players.LocalPlayer:WaitForChild("PlayerGui")
local old = pg:FindFirstChild("DocUIFixture")
if old then old:Destroy() end
if _G.UID_FIX_CLEAN then
	for _, n in _G.UID_FIX_OFF or {} do local g = pg:FindFirstChild(n) if g then g.Enabled = true end end
	_G.UID_FIX_OFF = nil
	return "cleaned"
end
_G.UID_FIX_OFF = _G.UID_FIX_OFF or {}
for _, g in pg:GetChildren() do
	if g:IsA("ScreenGui") and g.Enabled then g.Enabled = false table.insert(_G.UID_FIX_OFF, g.Name) end
end
local vp = workspace.CurrentCamera.ViewportSize
local w, h = math.floor((vp.X - 40) / 3) - 16, math.floor((vp.Y - 110) / 2) - 16
if w < 520 or h < 280 then return string.format("viewport too small for the fixtures: %.0fx%.0f (need about 1660x700)", vp.X, vp.Y) end

local gui = Instance.new("ScreenGui")
gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn, gui.ZIndexBehavior = "DocUIFixture", true, 999, false, Enum.ZIndexBehavior.Sibling
local NAVY, BTN, WHITE = Color3.fromRGB(20, 24, 40), Color3.fromRGB(60, 70, 110), Color3.new(1, 1, 1)
local function new(class, parent, props, expect)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	if expect then o:SetAttribute("DocExpect", expect) end
	o.Parent = parent
	return o
end
local function at(x, y, wd, ht) return UDim2.fromOffset(x, y), UDim2.fromOffset(wd, ht) end
local function label(parent, name, text, x, y, wd, ht, size, props, expect)
	local p = { Name = name, Text = text, TextSize = size or 14, Font = Enum.Font.GothamBold, TextColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 2 }
	p.Position, p.Size = at(x, y, wd, ht)
	for k, v in props or {} do p[k] = v end
	return new("TextLabel", parent, p, expect)
end
local function button(parent, name, text, x, y, wd, ht, props, expect)
	local p = { Name = name, Text = text, TextSize = 14, Font = Enum.Font.GothamBold, TextColor3 = WHITE, BackgroundColor3 = BTN, BorderSizePixel = 0, AutoButtonColor = false, ZIndex = 2 }
	p.Position, p.Size = at(x, y, wd, ht)
	for k, v in props or {} do p[k] = v end
	return new("TextButton", parent, p, expect)
end
local function box(parent, name, x, y, wd, ht, props, expect, class)
	local p = { Name = name, BackgroundColor3 = Color3.fromRGB(90, 100, 150), BorderSizePixel = 0, ZIndex = 2 }
	p.Position, p.Size = at(x, y, wd, ht)
	for k, v in props or {} do p[k] = v end
	return new(class or "Frame", parent, p, expect)
end
local function room(i)
	local c, r = i % 3, i // 3
	local o = new("Frame", gui, { Name = "Room" .. i, BackgroundColor3 = NAVY, BorderSizePixel = 0, ZIndex = 1 })
	o.Position, o.Size = at(20 + c * (w + 16), 20 + r * (h + 16), w, h)
	return o
end
local CLEAR = { BackgroundTransparency = 1 }

-- 0: CORRECT DESIGNS (must stay clean)
do
	local r = room(0)
	label(r, "Title", "SETTINGS", 12, 10, 200, 28, 22)
	button(r, "Bag", "BAG", 12, 50, 90, 40)
	button(r, "Quests", "QUESTS", 112, 50, 90, 40)
	button(r, "Done", "DONE", 212, 50, 90, 40)
	box(r, "Badge", 47, 60, 20, 20, { BackgroundColor3 = Color3.fromRGB(255, 200, 80), ZIndex = 3 }, nil, "ImageLabel") -- laid on BAG, takes no click
	label(r, "ScoreShadow", "SCORE", 14, 104, 120, 24, 16, { TextColor3 = Color3.new(0, 0, 0) }) -- a drop shadow
	label(r, "Score", "SCORE", 12, 102, 120, 24, 16, { ZIndex = 3 })
	box(r, "Card", 320, 50, 140, 90, { BackgroundColor3 = Color3.fromRGB(40, 46, 70) })
	button(r, "CardHit", "", 320, 50, 140, 90, { BackgroundTransparency = 1, ZIndex = 3 }) -- a see-through hit area over the card
	local strip = box(r, "Clip", 12, 150, 200, 60, { BackgroundColor3 = Color3.fromRGB(30, 34, 56), ClipsDescendants = true })
	label(strip, "LongClip", "INSIDE A CLIPPED STRIP", 0, 0, 300, 24, 14, { TextXAlignment = Enum.TextXAlignment.Left })
	label(r, "Scaled", "BIG TITLE", 12, 220, 160, 30, 14, { TextScaled = true })
	label(r, "Wrapped", "TWO LINES OF WORDS THAT WRAP", 320, 160, 160, 60, 14, { TextWrapped = true })
end
-- 1: text cut or overlapping
do
	local r = room(1)
	label(r, "Spill", "A VERY LONG LABEL TEXT", 12, 12, 60, 20, 14, { TextXAlignment = Enum.TextXAlignment.Left }, "textclip")
	label(r, "Fits", "FITS", 12, 44, 160, 20)
	label(r, "Trunc", "TRUNCATED LONG WORDS", 12, 76, 70, 20, 14, { TextTruncate = Enum.TextTruncate.AtEnd }, "textclip")
	label(r, "Hello", "HELLO", 12, 120, 80, 24, 14, nil, "textoverlap")
	label(r, "World", "WORLD", 52, 120, 80, 24, 14, nil, "textoverlap")
	label(r, "Left", "AB", 12, 170, 120, 24, 14, { TextXAlignment = Enum.TextXAlignment.Left }) -- the boxes overlap, the words do not
	label(r, "Right", "CD", 72, 170, 120, 24, 14, { TextXAlignment = Enum.TextXAlignment.Right })
	label(r, "Wrap2", "TWO LINES OF WORDS THAT WRAP", 220, 12, 160, 60, 14, { TextWrapped = true })
end
-- 2: contrast and text size
do
	local r = room(2)
	local dim = Color3.fromRGB(60, 60, 75)
	label(r, "LowContrast", "DIM WORDS", 12, 12, 200, 24, 14, { TextColor3 = dim }, "contrast")
	local o = label(r, "Outlined", "DIM WITH STROKE", 12, 44, 200, 24, 14, { TextColor3 = dim })
	new("UIStroke", o, { Color = WHITE, Thickness = 1 })
	label(r, "Bright", "BRIGHT WORDS", 12, 76, 200, 24)
	label(r, "Placeholder", "?", 240, 12, 40, 40, 30, { TextColor3 = dim }) -- an empty slot's muted glyph
	label(r, "Tiny", "TINY WORDS", 12, 108, 200, 12, 8, nil, "smalltext")
	label(r, "Twelve", "TWELVE PX", 12, 130, 200, 16, 12)
	local row = box(r, "SizeRow", 12, 160, 420, 30, CLEAR)
	for i, s in { 14, 14, 14, 16 } do label(row, i == 4 and "Odd" or ("Even" .. i), "WORD", (i - 1) * 100, 0, 90, 26, s, nil, i == 4 and "textsize" or nil) end
	local hier = box(r, "HierRow", 12, 200, 420, 40, CLEAR)
	for i, s in { 14, 14, 24 } do label(hier, "H" .. i, "WORD", (i - 1) * 100, 0, 90, 36, s) end
end
-- 3: buttons
do
	local r = room(3)
	button(r, "TinyX", "x", 12, 12, 20, 20, nil, "tap")
	button(r, "Ok32", "ok", 44, 12, 32, 32)
	button(r, "Under", "UNDER", 12, 60, 100, 40, nil, "covered")
	box(r, "Blocker", 40, 64, 60, 30, { BackgroundColor3 = Color3.fromRGB(90, 40, 40), Active = true, ZIndex = 4 })
	button(r, "Lower", "LOWER", 140, 60, 100, 40, nil, "covered")
	button(r, "Ghost", "", 140, 60, 100, 40, { BackgroundTransparency = 1, ZIndex = 3 }) -- an invisible button over it
	button(r, "Decorated", "DECOR", 270, 60, 100, 40)
	box(r, "Deco", 300, 66, 40, 28, { BackgroundColor3 = Color3.fromRGB(255, 200, 80), ZIndex = 4 }, nil, "ImageLabel") -- laid on it, takes no click
	local wi = button(r, "WithIcon", "", 400, 60, 100, 40)
	box(wi, "Icon", 30, 6, 40, 28, { BackgroundColor3 = Color3.fromRGB(255, 200, 80), Active = true }, nil, "ImageLabel") -- its own part
end
-- 4: layout
do
	local r = room(4)
	local mis = box(r, "MisRow", 12, 12, 300, 50, CLEAR)
	for i, y in { 4, 4, 6, 4 } do box(mis, i == 3 and "Off" or ("Cell" .. i), (i - 1) * 60, y, 40, 40, nil, i == 3 and "misalign" or nil) end
	local good = box(r, "GoodRow", 12, 70, 300, 50, CLEAR)
	for i = 1, 4 do box(good, "Cell" .. i, (i - 1) * 60, 4, 40, 40) end
	local stag = box(r, "Stagger", 12, 130, 300, 70, CLEAR)
	for i = 1, 4 do box(stag, "Step" .. i, (i - 1) * 60, (i - 1) * 10, 40, 40) end
	local col = box(r, "MisCol", 330, 12, 60, 200, CLEAR)
	for i, x in { 4, 4, 7 } do box(col, i == 3 and "ColOff" or ("Row" .. i), x, (i - 1) * 50, 40, 40, nil, i == 3 and "misalign" or nil) end
	box(r, "ZA", 420, 12, 60, 60, nil, "zfight")
	box(r, "ZB", 450, 42, 60, 60, { BackgroundColor3 = Color3.fromRGB(150, 90, 120) }, "zfight")
	box(r, "ZC", 420, 120, 60, 60)
	box(r, "ZD", 450, 150, 60, 60, { BackgroundColor3 = Color3.fromRGB(150, 90, 120), ZIndex = 3 })
	label(r, "Coins", "COINS", 12, 220, 100, 24, 14, nil, "dup")
	label(r, "Coins", "COINS", 12, 220, 100, 24, 14, nil, "dup")
	local panel = box(r, "Panel", 220, 210, 120, 60, { BackgroundColor3 = Color3.fromRGB(40, 46, 70) })
	box(panel, "Hang", 95, -6, 30, 30, nil, "overflow", "ImageLabel") -- mostly inside, spills 6 px over the top
	box(panel, "Beside", 126, 10, 30, 30, nil, nil, "ImageLabel") -- set beside the panel, not spilling out of it
	box(panel, "Inside", 5, 5, 30, 30, nil, nil, "ImageLabel")
	local holder = box(r, "Holder", 360, 210, 80, 60, CLEAR)
	box(holder, "Pokes", 60, -8, 30, 30, nil, nil, "ImageLabel") -- out of a frame that draws nothing
	local bead = box(r, "Bead", 470, 220, 36, 36, { BackgroundColor3 = Color3.fromRGB(50, 40, 80) })
	box(bead, "Sticker", -4, -4, 44, 44, nil, nil, "ImageLabel") -- centred, a little bigger than its bead: on purpose
end
-- 5: correct designs on a light card (dark words on cream read well), a gloss laid inside its skin at the same ZIndex, two
-- spokes of one wheel (one box, two turns), a row of 4 px dots a pixel apart, a 0 x 0 button nobody can press
do
	local r = room(5)
	box(r, "Skin", 330, 12, 200, 100, { BackgroundColor3 = Color3.fromRGB(70, 60, 110) })
	box(r, "Gloss", 340, 20, 180, 40, { BackgroundColor3 = Color3.fromRGB(120, 110, 170), BackgroundTransparency = 0.3 })
	box(r, "Spoke", 330, 160, 120, 4, { Rotation = 0 })
	box(r, "Spoke", 330, 160, 120, 4, { Rotation = 90 })
	for i, yy in { 230, 230, 231, 230 } do box(r, "Dot" .. i, 330 + i * 12, yy, 4, 4) end
	button(r, "Zero", "", 300, 250, 0, 0)
	local card = box(r, "Cream", 12, 12, 300, 120, { BackgroundColor3 = Color3.fromRGB(255, 250, 240) })
	label(card, "Ink", "DARK WORDS ON CREAM", 10, 10, 280, 24, 16, { TextColor3 = Color3.fromRGB(60, 40, 70) })
	button(card, "Go", "GO", 10, 60, 120, 44, { BackgroundColor3 = Color3.fromRGB(120, 200, 150), TextColor3 = Color3.fromRGB(20, 40, 30) })
end
-- the bottom strip, straight on the screen gui: a widget cut off by the screen edge, one hugging the edge, their near-misses
local y = vp.Y - 40
box(gui, "CutOff", vp.X - 50, y, 120, 24, { BackgroundColor3 = BTN, Text = "CUT OFF", TextColor3 = WHITE, TextSize = 14, Font = Enum.Font.GothamBold }, "offscreen", "TextLabel")
label(gui, "InsideEdge", "INSIDE", vp.X - 160, y, 100, 24)
box(gui, "Hidden", vp.X + 50, y, 100, 24, { BackgroundColor3 = BTN }) -- a slid-out panel, fully off the screen
label(gui, "EdgeHug", "EDGE", 2, y, 100, 24, 14, nil, "edge")
label(gui, "Margin", "MARGIN", 130, y, 100, 24)
box(gui, "Star", vp.X - 1, vp.Y - 60, 3, 3) -- decor bleeding off the edge
box(gui, "Backdrop", -20, vp.Y - 72, vp.X + 40, 8, { BackgroundColor3 = Color3.fromRGB(30, 30, 50), ZIndex = 1 }) -- full-bleed art
gui.Parent = pg
task.wait(0.2)
return "rooms 6, screen " .. math.floor(vp.X) .. "x" .. math.floor(vp.Y)
