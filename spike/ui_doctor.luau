-- UI doctor (Client, Play), 2026-11-28 (the user: "do the exact same [as the terrain doctor] for UI / HUD"). Measures every
-- visible widget of the player's guis against fixed rules and returns JSON findings for spike/ui_doctor.py. Rules, by severity
-- (H broken: the player cannot read or use it; M wrong but usable; L style):
--   offscreen   H  a drawn widget partly past the screen edge by more than 2 px (fully off-screen panels count as hidden;
--                  decor under 8 px and full-bleed art 60%+ of the screen wide or tall may bleed off on purpose)
--   textclip    H  words whose ink (the full TextBounds, both axes) runs 3+ px out of their own box or out of the nearest
--                  painted card around them (a rounded card's UICorner counts: glyphs past the curve are cut), or a label that
--                  reports TextFits = false (cut or "...")
--   bleed       H  v2 (2026-11-29): a painted widget, 40%+ inside the nearest painted box around it, spilling 2+ px past it with
--                  nothing clipping it (no upper cap; a non-text sticker centred on its disc pops out evenly on purpose; names
--                  Shadow/Glow/Halo/Aura/Outline/Shine and the attribute Overhang = true are drawn outside on purpose)
--   offcenter   M  v2: a centred word (TextXAlignment/TextYAlignment Center) or a painted icon meant for the middle of its card
--                  (within 8 px or 6% of it, at most 14 px) but 2.5+ px off it; a widget with a sibling beside it on that
--                  axis (an icon and its label) is a group, not judged alone; attribute OffCenterOK skips it
--   cramped     M  v2: words whose glyphs sit under 3 px from their card's border (no UIPadding), or TextScaled words crushed
--                  under 11 px a line (smalltext judges the rest); truncated short titles are textclip (TextFits = false)
--   textoverlap H  two different words whose ink overlaps (a same-text copy within 8 px is a drop shadow, not an overlap)
--   covered     H  a button whose centre is under another widget that takes the click (a button, a text box or an Active
--                  frame that is not the button's own part): it cannot be pressed there
--   dup         M  two copies of one widget: same class, parent, name, text, box, turn, colour, image and children (a UI
--                  built twice)
--   contrast    M  own-drawn words under 3:1 against the colour behind it, with no stroke (drop-shadow copies excepted; a lone
--                  symbol with no letter or digit, the "?" of an empty slot, is an icon glyph muted on purpose)
--   smalltext   M  own-drawn text under 10.5 px a line (Gumdrop ink under 8 px)
--   tap         M  a button under 28 px on its short side (a screen gui only)
--   zfight      L  two drawn siblings, one a solid box, that partly overlap by 16+ px square on screen at the same ZIndex: the
--                  draw order is left to chance (a layer laid wholly inside another, a gloss on a skin, is a stack on purpose)
--   edge        L  a drawn button or word fully on screen but under 6 px from the screen edge
--   misalign    L  in a row (or column) of 3+ same-size siblings 8+ px big, one whose top (left) is 0.5+ px off the others (v2: no
--                  upper cap; the row itself only holds boxes that share half their height)
-- SurfaceGuis (the 3D spatial panels) are judged in their own canvas pixels: offscreen and edge against the canvas size.
--   textsize    L  in a row of 3+ sibling words, one whose drawn line height is 1 to 3 px off the others
-- _G.UID_ROOTS = { "Name", ... } scans only those guis; _G.UID_FORCE = true also opens each hidden top-level panel in turn
-- (a panel opened that way skips its open animation and its scrim, so offscreen, covered and edge are not judged on it).
-- The Roblox guis Freecam, Chat, BubbleChat and TouchGui are not ours and are skipped.
-- Results stay in _G.UIDResult = { findings, expected } (the driver pages them); expected = DocExpect labels (selftest).
local HS = game:GetService("HttpService")
local GS = game:GetService("GuiService")
local pg = game.Players.LocalPlayer:WaitForChild("PlayerGui")
local t0 = os.clock()
local vp = workspace.CurrentCamera.ViewportSize
local inset = GS:GetGuiInset()
local NOTOURS = { Freecam = true, Chat = true, BubbleChat = true, TouchGui = true }
local ROOTS
if _G.UID_ROOTS then ROOTS = {} for _, n in _G.UID_ROOTS do ROOTS[n] = true end end

local findings, counts, flagged, expected = {}, {}, {}, {}
local function rel(o) return (o:GetFullName():gsub("^Players%.[^%.]+%.PlayerGui%.", "")) end
local function pid(o) local p = o.AbsolutePosition return rel(o) .. string.format("@%.0f,%.0f", p.X, p.Y) end
local layerOf, offOf = {}, {}
local function R(o) -- the widget's box in screen pixels
	local off = offOf[layerOf[o]] or Vector2.zero
	local p, s = o.AbsolutePosition + off, o.AbsoluteSize
	return Rect.new(p, p + s)
end
local forced = ""
local CHROME = { Timers = true, Hotbar = true, Survival = true, Minimap = true, HubMinimap = true, DepthGauge = true } -- 2026-12-01: HUD chrome is held to 0 off-centre / cramped
local function add(rule, o, why)
	if rule == "offcenter" or rule == "cramped" then
		local a = o
		while a and not a:IsA("LayerCollector") do
			if CHROME[a.Name] then rule = "hud" .. rule break end
			a = a.Parent
		end
	end
	local key = rule .. "|" .. pid(o)
	if flagged[key] then return end
	flagged[key] = true
	counts[rule] = (counts[rule] or 0) + 1
	local r = R(o)
	table.insert(findings, { rule = rule, path = pid(o), name = o.Name, gui = layerOf[o] and layerOf[o].Name or "?", cls = o.ClassName,
		parent = o.Parent and o.Parent.Name or "", text = (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox")) and o.Text:sub(1, 40) or nil,
		rect = { math.floor(r.Min.X), math.floor(r.Min.Y), math.floor(r.Width), math.floor(r.Height) }, why = forced .. why })
end

-- WALK: every shown GuiObject of each gui, in tree order (parents first)
local items, layers = {}, {}
local function isTextObj(o) return o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") end
local function walk(o, layer)
	for _, c in o:GetChildren() do
		if c:IsA("GuiObject") and c.Visible and not (c:IsA("CanvasGroup") and c.GroupTransparency > 0.95) then
			layerOf[c] = layer
			table.insert(items, c)
			if c:GetAttribute("DocExpect") then expected[pid(c)] = c:GetAttribute("DocExpect") end
			-- a word's own renderer (Gumdrop's glyph sprites, the 3D jelly row) is judged as the word's ink, not part by part
			if not isTextObj(c) then walk(c, layer) else
				for _, k in c:GetChildren() do
					if k:IsA("GuiObject") and k.Name ~= "Gum" and k.Name ~= "Jelly" and k.Visible then layerOf[k] = layer table.insert(items, k) walk(k, layer) end
				end
			end
		end
	end
end
for _, g in pg:GetChildren() do
	if g:IsA("LayerCollector") and g.Enabled and not NOTOURS[g.Name] and (not ROOTS or ROOTS[g.Name]) then
		offOf[g] = g:IsA("ScreenGui") and inset or Vector2.zero -- AbsolutePosition starts under the top bar even with IgnoreGuiInset
		table.insert(layers, g)
	end
end

local function isText(o) return (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox")) and o.Text ~= "" end
local function ownText(o) return isText(o) and o.TextTransparency < 0.9 end
local function inkOf(l) -- the drawn words (Gumdrop's GumBox, the 3D jelly row, or plain TextBounds), in screen pixels
	if not isText(l) or l.AbsoluteSize.X < 2 or l.AbsoluteSize.Y < 2 then return nil end
	local off = offOf[layerOf[l]] or Vector2.zero
	local jel = l:FindFirstChild("Jelly")
	if jel and jel:IsA("GuiObject") and jel.Visible then
		local p, s = jel.AbsolutePosition + off, jel.AbsoluteSize
		return Rect.new(p.X + 1, p.Y + s.Y * 0.08, p.X + s.X - 1, p.Y + s.Y * 0.92), "jelly"
	end
	local gum = l:FindFirstChild("Gum")
	if gum and gum:IsA("GuiObject") and gum.Visible and l:GetAttribute("GumBox") then
		local r, p = l:GetAttribute("GumBox"), gum.AbsolutePosition + off
		return Rect.new(p.X + r.Min.X, p.Y + r.Min.Y, p.X + r.Max.X, p.Y + r.Max.Y), "gum"
	end
	if l.TextTransparency >= 0.9 or l.MaxVisibleGraphemes == 0 then return nil end
	local tb, p, s = l.TextBounds, l.AbsolutePosition + off, l.AbsoluteSize
	if tb.X < 1 then return nil end
	local pad = l:FindFirstChildOfClass("UIPadding")
	local L = pad and (pad.PaddingLeft.Scale * s.X + pad.PaddingLeft.Offset) or 0
	local Rr = pad and (pad.PaddingRight.Scale * s.X + pad.PaddingRight.Offset) or 0
	local T = pad and (pad.PaddingTop.Scale * s.Y + pad.PaddingTop.Offset) or 0
	local B = pad and (pad.PaddingBottom.Scale * s.Y + pad.PaddingBottom.Offset) or 0
	local w, h = s.X - L - Rr, s.Y - T - B
	local xa, ya = l.TextXAlignment, l.TextYAlignment
	local x = p.X + L + (xa == Enum.TextXAlignment.Left and 0 or (xa == Enum.TextXAlignment.Right and w - tb.X or (w - tb.X) / 2))
	local y = p.Y + T + (ya == Enum.TextYAlignment.Top and 0 or (ya == Enum.TextYAlignment.Bottom and h - tb.Y or (h - tb.Y) / 2))
	return Rect.new(x, y, x + tb.X, y + tb.Y), "text" -- v2: the full line box (the old 15% trim hid vertical bleed)
end
local function glyphOf(l) -- the visible glyphs: TextBounds less the empty ascender and descender bands
	local ink, kind = inkOf(l)
	if not ink or kind ~= "text" then return ink, kind end
	return Rect.new(ink.Min.X, ink.Min.Y + ink.Height * 0.15, ink.Max.X, ink.Max.Y - ink.Height * 0.15), kind
end
local function paints(o) -- draws a box of its own (a colour or an image, or the kit's full-size "Skin" image child)
	if not (o:IsA("GuiObject") and o.AbsoluteSize.X >= 1 and o.AbsoluteSize.Y >= 1) then return false end
	if o.BackgroundTransparency < 0.5 or ((o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.ImageTransparency < 0.5) then return true end
	local sk = o:FindFirstChild("Skin")
	return sk ~= nil and sk:IsA("ImageLabel") and sk.Visible and sk.Image ~= "" and sk.ImageTransparency < 0.5 and sk.AbsoluteSize.X >= o.AbsoluteSize.X * 0.9
end
local function cardOf(o, self) -- the nearest painted box around o (o itself when self); nil past a ScrollingFrame or the gui
	if self and paints(o) then return o end
	local a = o.Parent
	while a and a:IsA("GuiObject") do
		if a:IsA("ScrollingFrame") then return nil end
		if paints(a) then return a end
		a = a.Parent
	end
	return nil
end
local function cornerOf(a)
	local c = a:FindFirstChildOfClass("UICorner")
	if not c then return 0 end
	local m = math.min(a.AbsoluteSize.X, a.AbsoluteSize.Y)
	return math.min(m / 2, c.CornerRadius.Scale * m + c.CornerRadius.Offset)
end
local function spill(full, glyph, box, rad) -- how far the words run past a box: straight edges by the line box, a rounded corner by the glyphs
	local out = math.max(box.Min.X - full.Min.X, full.Max.X - box.Max.X, box.Min.Y - full.Min.Y, full.Max.Y - box.Max.Y)
	if rad > 2 and glyph then
		for _, c in { { glyph.Min.X, glyph.Min.Y }, { glyph.Max.X, glyph.Min.Y }, { glyph.Min.X, glyph.Max.Y }, { glyph.Max.X, glyph.Max.Y } } do
			local x0, y0 = box.Min.X + rad, box.Min.Y + rad
			local cx, cy = math.clamp(c[1], x0, math.max(x0, box.Max.X - rad)), math.clamp(c[2], y0, math.max(y0, box.Max.Y - rad))
			local d = math.sqrt((c[1] - cx) ^ 2 + (c[2] - cy) ^ 2) - rad
			if d > out then out = d end
		end
	end
	return out
end
local OUTSIDE = { "shadow", "glow", "halo", "aura", "outline", "shine", "sheen" }
local function drawnOutside(o)
	local a = o
	while a and a:IsA("GuiObject") do -- the widget or the badge it belongs to (a keycap's skin and letter)
		if a:GetAttribute("Overhang") then return true end
		a = a.Parent
	end
	local n = o.Name:lower()
	for _, k in OUTSIDE do if n:find(k, 1, true) then return true end end
	return false
end
local function drawn(o) -- paints pixels of its own
	if o.AbsoluteSize.X < 1 or o.AbsoluteSize.Y < 1 then return false end
	if o.BackgroundTransparency < 0.5 then return true end
	if (o:IsA("ImageLabel") or o:IsA("ImageButton")) and o.Image ~= "" and o.ImageTransparency < 0.5 then return true end
	if o:IsA("ViewportFrame") or o:IsA("VideoFrame") then return true end
	return inkOf(o) ~= nil
end
local function inter(a, b) -- overlap area
	local w = math.min(a.Max.X, b.Max.X) - math.max(a.Min.X, b.Min.X)
	local h = math.min(a.Max.Y, b.Max.Y) - math.max(a.Min.Y, b.Min.Y)
	return (w > 0 and h > 0) and w * h or 0, w, h
end
local function lineH(o) -- the drawn height of one line
	local ink, kind = inkOf(o)
	if not ink then return nil end
	if kind ~= "text" then return ink.Height, kind end
	local lines = math.max(1, select(2, string.gsub(o.Text, "\n", "")) + 1)
	return o.TextBounds.Y / lines, kind
end
local KIND = { -- the kit's skins are images: their middle colour (spike/hud_contrast.luau)
	panel = Color3.fromRGB(246, 241, 251), card = Color3.fromRGB(255, 250, 240), pill = Color3.fromRGB(255, 250, 243), dark = Color3.fromRGB(72, 56, 100),
	mint = Color3.fromRGB(140, 222, 188), pink = Color3.fromRGB(255, 170, 188), lilac = Color3.fromRGB(196, 178, 240), butter = Color3.fromRGB(255, 222, 130),
	sky = Color3.fromRGB(150, 204, 255), off = Color3.fromRGB(206, 202, 216), keycap = Color3.fromRGB(250, 248, 255), keycapDown = Color3.fromRGB(230, 226, 240),
	slot = Color3.fromRGB(240, 234, 248), tab = Color3.fromRGB(214, 204, 240), tabOn = Color3.fromRGB(255, 240, 200), ribbonPink = Color3.fromRGB(255, 170, 188),
	ribbonLilac = Color3.fromRGB(196, 178, 240), pillButter = Color3.fromRGB(255, 232, 170), pillLilac = Color3.fromRGB(214, 204, 240), pillMint = Color3.fromRGB(180, 234, 210), pillPink = Color3.fromRGB(255, 200, 214),
}
local function backOf(o)
	if o.BackgroundTransparency < 0.5 then return o.BackgroundColor3 end
	local a = o.Parent
	while a and a:IsA("GuiObject") do
		local kind = a:GetAttribute("Kind")
		if kind and KIND[kind] then return KIND[kind] end
		if a.BackgroundTransparency < 0.5 then return a.BackgroundColor3 end
		a = a.Parent
	end
	return nil
end
local function stroked(o)
	if o.TextStrokeTransparency < 0.5 then return true end
	for _, s in o:GetChildren() do if s:IsA("UIStroke") and s.Transparency < 0.5 and s.Enabled then return true end end
	return false
end

local function scanSet(set)
	-- one pass of every rule over the widgets in `set`
	local texts = {}
	for _, o in set do
		local ink = glyphOf(o) -- two lines may share their empty ascender bands: only glyphs overlap
		if ink and ink.Width > 2 then table.insert(texts, { o = o, r = ink }) end
	end
	local shadow = {}
	for i, a in texts do for j = i + 1, #texts do
		local b = texts[j]
		if a.o.Text == b.o.Text and (a.o.AbsolutePosition - b.o.AbsolutePosition).Magnitude < 8 and a.o.AbsolutePosition ~= b.o.AbsolutePosition then
			if a.o.ZIndex < b.o.ZIndex or (a.o.ZIndex == b.o.ZIndex and i < j) then shadow[a.o] = true else shadow[b.o] = true end
		end
	end end
	local offDone = {}
	local screenR = Rect.new(0, 0, vp.X, vp.Y)
	for _, o in set do
		local lay = layerOf[o]
		local isScreen = lay and lay:IsA("ScreenGui")
		local isSurf = lay and lay:IsA("SurfaceGui") and lay.AbsoluteSize.X > 1
		local vp = isSurf and lay.AbsoluteSize or vp -- a 3D panel is judged on its own canvas
		local r = R(o)
		-- offscreen: the part that survives every clipping ancestor, against the screen (or the canvas)
		local content = math.min(r.Width, r.Height) >= 8 and r.Width < vp.X * 0.6 and r.Height < vp.Y * 0.6
		if (isScreen or isSurf) and drawn(o) and content and forced == "" then
			local vis, a, under = r, o.Parent, false
			while a and a:IsA("GuiObject") do
				if offDone[a] then under = true end
				if a.ClipsDescendants then
					local ar = R(a)
					vis = Rect.new(math.max(vis.Min.X, ar.Min.X), math.max(vis.Min.Y, ar.Min.Y), math.min(vis.Max.X, ar.Max.X), math.min(vis.Max.Y, ar.Max.Y))
				end
				a = a.Parent
			end
			if not under and vis.Width > 0 and vis.Height > 0 then
				local onW = math.min(vis.Max.X, vp.X) - math.max(vis.Min.X, 0)
				local onH = math.min(vis.Max.Y, vp.Y) - math.max(vis.Min.Y, 0)
				local cut = math.max(-vis.Min.X, vis.Max.X - vp.X, -vis.Min.Y, vis.Max.Y - vp.Y)
				if onW > 0 and onH > 0 and cut > 2 then
					offDone[o] = true
					local side = (-vis.Min.X == cut and "left") or (vis.Max.X - vp.X == cut and "right") or (-vis.Min.Y == cut and "top") or "bottom"
					add("offscreen", o, string.format("cut off %.0f px past the %s edge of a %.0fx%.0f %s", cut, side, vp.X, vp.Y, isSurf and "panel canvas" or "screen"))
				end
			end
			-- edge: fully on screen, under 6 px from an edge (buttons and words only)
			if forced == "" and (o:IsA("GuiButton") or inkOf(o)) and r.Min.X >= 0 and r.Min.Y >= 0 and r.Max.X <= vp.X and r.Max.Y <= vp.Y then
				local m = math.min(r.Min.X, r.Min.Y, vp.X - r.Max.X, vp.Y - r.Max.Y)
				if m < 6 then add("edge", o, string.format("%.0f px from the screen edge", m)) end
			end
		end
		-- textclip: the words against their own box and against the painted card around them
		local ink, kind = inkOf(o)
		local glyph = glyphOf(o)
		local clipped = false
		if ink then
			local box = R(o)
			local out = spill(ink, glyph, box, paints(o) and cornerOf(o) or 0)
			local card = cardOf(o, false)
			local cout, cr = 0, nil
			if card and drawnOutside(o) then -- a badge set across its card's edge: its words are judged in the badge only
				local a = o
				while a and not a:GetAttribute("Overhang") do a = a.Parent end
				if a and a:IsA("GuiObject") and a ~= card and not card:IsDescendantOf(a) then card = paints(a) and a or nil end
			end
			if card then
				cr = R(card)
				-- words set beside a card (a caption over it) are not in it
				if inter(ink, cr) / math.max(ink.Width * ink.Height, 1) >= 0.5 then cout = spill(ink, glyph, cr, cornerOf(card)) end
			end
			if out > 3 then clipped = true add("textclip", o, string.format("the words run %.0f px out of their %.0fx%.0f box", out, box.Width, box.Height))
			elseif cout > 3 then clipped = true add("textclip", o, string.format("the words run %.0f px out of the card %s (%.0fx%.0f%s)", cout, card.Name, cr.Width, cr.Height, cornerOf(card) > 2 and ", rounded" or ""))
			elseif kind == "text" and not o.TextFits and not o.TextScaled then clipped = true add("textclip", o, "TextFits is false: the words are cut" .. (o.TextTruncate ~= Enum.TextTruncate.None and " to \"...\"" or ""))
			end
		end
		-- cramped: glyphs under 3 px from their card's border (the card is the label itself when it paints)
		if not clipped and glyph and ownText(o) and not shadow[o] then
			local card = cardOf(o, true)
			if card then
				local cr = R(card)
				if inter(glyph, cr) / math.max(glyph.Width * glyph.Height, 1) >= 0.5 then
					local gap = math.min(glyph.Min.X - cr.Min.X, cr.Max.X - glyph.Max.X, glyph.Min.Y - cr.Min.Y, cr.Max.Y - glyph.Max.Y)
					if gap < 3 and gap >= -3 then add("cramped", o, string.format("its words sit %.0f px from the border of %s (no padding)", gap, card == o and "its own box" or card.Name)) end
				end
			end
		end
		-- contrast and small text (own-drawn words)
		if ownText(o) and ink and not shadow[o] and string.find(o.Text, "%w") then
			local bg = backOf(o)
			if bg then
				local ratio = o.TextColor3:GetContrastRatio(bg)
				if ratio < 3 and not stroked(o) then add("contrast", o, string.format("%.1f:1 against the colour behind it, no stroke", ratio)) end
			end
		end
		local lh, lk = lineH(o)
		if lh and isScreen and lk == "text" and o.TextScaled then
			if (lh < 11 or not o.TextFits) and ownText(o) then add("cramped", o, string.format("TextScaled crushes it to %.1f px a line%s", lh, o.TextFits and "" or " and still cannot fit")) end
		elseif lh and isScreen and ((lk == "text" and lh < 10.5) or (lk ~= "text" and lh < 8)) then add("smalltext", o, string.format("%.1f px a line", lh)) end
		-- tap
		if isScreen and o:IsA("GuiButton") and o.Active and o.Interactable then
			local s = math.min(o.AbsoluteSize.X, o.AbsoluteSize.Y)
			if s < 28 and s > 0 then add("tap", o, string.format("a %.0fx%.0f button", o.AbsoluteSize.X, o.AbsoluteSize.Y)) end
		end
		-- bleed: a painted widget past the nearest painted box around it (a word's own box is not seen: textclip judges words)
		if paints(o) and not drawnOutside(o) then
			local a, clip = o.Parent, false
			while a and a:IsA("GuiObject") and not paints(a) do
				if a.ClipsDescendants or a:IsA("ScrollingFrame") then clip = true end
				a = a.Parent
			end
			if a and a:IsA("GuiObject") and not clip and not a.ClipsDescendants and not a:IsA("ScrollingFrame") then
				local pr = R(a)
				local l, rr, t, b = pr.Min.X - r.Min.X, r.Max.X - pr.Max.X, pr.Min.Y - r.Min.Y, r.Max.Y - pr.Max.Y
				local out = math.max(l, rr, t, b)
				local even = not isText(o) and math.abs(l - rr) <= 1.5 and math.abs(t - b) <= 1.5
				local inside = inter(r, pr) / math.max(r.Width * r.Height, 1)
				if out >= 2 and inside >= 0.4 and not even then
					local side = (l == out and "left") or (rr == out and "right") or (t == out and "top") or "bottom"
					add("bleed", o, string.format("spills %.0f px past the %s of %s", out, side, a.Name))
				end
			end
		end
	end
	-- textoverlap
	for i, a in texts do for j = i + 1, #texts do
		local b = texts[j]
		-- words on two different world canvases (SurfaceGuis) live in two pixel spaces: never compared
		local la, lb = layerOf[a.o], layerOf[b.o]
		local apart = la ~= lb and not (la and lb and la:IsA("ScreenGui") and lb:IsA("ScreenGui"))
		local related = apart or a.o:IsAncestorOf(b.o) or b.o:IsAncestorOf(a.o)
		local sh = a.o.Text == b.o.Text and (a.o.AbsolutePosition - b.o.AbsolutePosition).Magnitude < 8
		local area, w, h = inter(a.r, b.r)
		if not related and not sh and w > 2 and h > 2 then
			add("textoverlap", a.o, string.format("its words overlap \"%s\" (%s)", b.o.Text:sub(1, 20), b.o.Name))
			add("textoverlap", b.o, string.format("its words overlap \"%s\" (%s)", a.o.Text:sub(1, 20), a.o.Name))
		end
	end end
	-- circleclip (2026-12-01): a round CanvasGroup mask (UICorner 0.45+, square) that is itself turned: its texture's square
	-- corners and its rim turn with it (the cave radar). Turn a frame inside the mask instead.
	for _, o in set do
		local cr = o:IsA("CanvasGroup") and o:FindFirstChildOfClass("UICorner")
		local sz = o.AbsoluteSize
		if cr and cr.CornerRadius.Scale >= 0.45 and sz.X > 8 and math.abs(sz.X - sz.Y) < 0.1 * sz.X then
			local turn = o.AbsoluteRotation % 90
			if math.min(turn, 90 - turn) > 1 then add("circleclip", o, string.format("a round mask turned %.0f degrees: its square corners show; turn an inner frame", o.AbsoluteRotation)) end
		end
	end
	-- siblings: dup, zfight, misalign, textsize
	local byParent = {}
	for _, o in set do local p = o.Parent if p then byParent[p] = byParent[p] or {} table.insert(byParent[p], o) end end
	for _, kids in byParent do
		-- offcenter: a centred word or icon near the middle of its card but not on it
		for _, a in kids do
			local card = cardOf(a, false)
			local ink = not paints(a) and inkOf(a)
			if card and a.Parent == card and (ink or paints(a)) and not a:GetAttribute("OffCenterOK") and not drawnOutside(a) then
				local me, cr = ink or R(a), R(card)
				for _, ax in (inter(me, cr) >= 0.5 * me.Width * me.Height) and { "X", "Y" } or {} do -- set mostly beside its card: not in it
					local centred = (not ink) or (ax == "X" and a.TextXAlignment == Enum.TextXAlignment.Center) or (ax == "Y" and a.TextYAlignment == Enum.TextYAlignment.Center)
					local size, csize = (ax == "X" and me.Width or me.Height), (ax == "X" and cr.Width or cr.Height)
					if centred and size >= 4 and size < csize * 0.95 then
						local beside = false -- a sibling sharing this row (or column): the pair is centred as a group
						local ra = R(a)
						for _, b in kids do
							if b ~= a and drawn(b) then
								local rb = R(b)
								if ax == "X" then
									local band = math.min(ra.Max.Y, rb.Max.Y) - math.max(ra.Min.Y, rb.Min.Y)
									if band > 0.5 * math.min(ra.Height, rb.Height) and (rb.Max.X <= ra.Min.X + 2 or rb.Min.X >= ra.Max.X - 2) then beside = true break end
								else
									local band = math.min(ra.Max.X, rb.Max.X) - math.max(ra.Min.X, rb.Min.X)
									if band > 0.5 * math.min(ra.Width, rb.Width) and (rb.Max.Y <= ra.Min.Y + 2 or rb.Min.Y >= ra.Max.Y - 2) then beside = true break end
								end
							end
						end
						local dev = ax == "X" and math.abs((me.Min.X + me.Max.X) / 2 - (cr.Min.X + cr.Max.X) / 2) or math.abs((me.Min.Y + me.Max.Y) / 2 - (cr.Min.Y + cr.Max.Y) / 2)
						local lim = math.clamp(csize * 0.06, 8, 14)
						if not beside and dev > 2.5 and dev <= lim then
							add("offcenter", a, string.format("%.1f px off the %s centre of %s", dev, ax == "X" and "horizontal" or "vertical", card.Name))
							break
						end
					end
				end
			end
		end
		local seen = {}
		for i, a in kids do
			local ra = R(a)
			local k = string.format("%s|%s|%s|%.0f,%.0f,%.0f,%.0f|%.1f|%s|%.2f|%s|%d", a.ClassName, a.Name, isText(a) and a.Text or "", ra.Min.X, ra.Min.Y, ra.Width, ra.Height,
				a.Rotation, a.BackgroundColor3:ToHex(), a.BackgroundTransparency, (a:IsA("ImageLabel") or a:IsA("ImageButton")) and a.Image or "", #a:GetDescendants())
			if seen[k] then add("dup", a, "a second copy of this widget in the same place") add("dup", seen[k], "a second copy of this widget in the same place") else seen[k] = a end
			for j = i + 1, #kids do
				local b = kids[j]
				-- at least one paints a solid box (two images may overlap only in their see-through margins: unknowable here)
				if a.ZIndex == b.ZIndex and (a.BackgroundTransparency < 0.5 or b.BackgroundTransparency < 0.5)
					and (a.BackgroundTransparency < 0.5 or (a:IsA("ImageLabel") or a:IsA("ImageButton")) and a.Image ~= "")
					and (b.BackgroundTransparency < 0.5 or (b:IsA("ImageLabel") or b:IsA("ImageButton")) and b.Image ~= "") and drawn(a) and drawn(b) then
					local lay = layerOf[a]
					local sa, sb = ra, R(b)
					if lay and lay:IsA("ScreenGui") then -- only the overlap on the screen is seen
						local function clip(x) return Rect.new(math.max(x.Min.X, 0), math.max(x.Min.Y, 0), math.min(x.Max.X, vp.X), math.min(x.Max.Y, vp.Y)) end
						sa, sb = clip(sa), clip(sb)
					end
					local area = inter(sa, sb)
					local small = math.min(sa.Width * sa.Height, sb.Width * sb.Height)
					if area >= 16 and area < small * 0.95 then
						add("zfight", a, string.format("overlaps %s at the same ZIndex %d", b.Name, a.ZIndex))
						add("zfight", b, string.format("overlaps %s at the same ZIndex %d", a.Name, a.ZIndex))
					end
				end
			end
		end
		-- rows and columns of same-size siblings of one class
		for _, axis in { "row", "col" } do
			local done = {}
			for _, a in kids do
				if not done[a] and drawn(a) and math.min(a.AbsoluteSize.X, a.AbsoluteSize.Y) >= 8 then
					local ra = R(a)
					local grp = { a }
					done[a] = true
					for _, b in kids do
						if not done[b] and b.ClassName == a.ClassName and drawn(b) then
							local rb = R(b)
							local same = math.abs(ra.Width - rb.Width) <= 2 and math.abs(ra.Height - rb.Height) <= 2
							local band = axis == "row" and (math.min(ra.Max.Y, rb.Max.Y) - math.max(ra.Min.Y, rb.Min.Y)) / math.min(ra.Height, rb.Height)
								or (math.min(ra.Max.X, rb.Max.X) - math.max(ra.Min.X, rb.Min.X)) / math.min(ra.Width, rb.Width)
							if same and band > 0.5 then table.insert(grp, b) done[b] = true end
						end
					end
					if #grp >= 3 then
						local tally = {}
						for _, g in grp do local v = math.floor((axis == "row" and R(g).Min.Y or R(g).Min.X) + 0.5) tally[v] = (tally[v] or 0) + 1 end
						local mode, mn = nil, 1
						for v, c in tally do if c > mn or (c == mn and mode and v < mode) then mode, mn = v, c end end
						if mode and mn >= 2 then
							for _, g in grp do
								local v = axis == "row" and R(g).Min.Y or R(g).Min.X
								local d = math.abs(v - mode)
								if d >= 0.5 then add("misalign", g, string.format("its %s is %.0f px off its %d siblings", axis == "row" and "top" or "left edge", d, #grp - 1)) end
							end
						end
					end
				end
			end
		end
		-- textsize: rows of 3+ words
		local done = {}
		for _, a in kids do
			local ha = not done[a] and lineH(a)
			if ha then
				local ra = R(a)
				local grp = { { a, ha } }
				done[a] = true
				for _, b in kids do
					local hb = not done[b] and b.ClassName == a.ClassName and lineH(b)
					if hb then
						local rb = R(b)
						if (math.min(ra.Max.Y, rb.Max.Y) - math.max(ra.Min.Y, rb.Min.Y)) / math.min(ra.Height, rb.Height) > 0.5 then table.insert(grp, { b, hb }) done[b] = true end
					end
				end
				if #grp >= 3 then
					local tally = {}
					for _, g in grp do local v = math.floor(g[2] + 0.5) tally[v] = (tally[v] or 0) + 1 end
					local mode, mn = nil, 1
					for v, c in tally do if c > mn then mode, mn = v, c end end
					if mode and mn >= 2 then
						for _, g in grp do
							local d = math.abs(g[2] - mode)
							if d >= 1 and d <= 3 then add("textsize", g[1], string.format("%.0f px words in a row of %.0f px words", g[2], mode)) end
						end
					end
				end
			end
		end
	end
	-- covered: what takes the click at a button's centre
	for _, o in set do
		local lay = layerOf[o]
		if forced == "" and lay and lay:IsA("ScreenGui") and o:IsA("GuiButton") and o.Active and o.AbsoluteSize.X > 4 and o.AbsoluteSize.Y > 4 then
			local c = o.AbsolutePosition + o.AbsoluteSize / 2
			local list
			for _, off in { Vector2.zero, inset } do
				local l = pg:GetGuiObjectsAtPosition(c.X + off.X, c.Y + off.Y)
				for _, h in l do if h == o or h:IsDescendantOf(o) then list = l break end end
				if list then break end
			end
			for _, h in list or {} do
				if h == o or h:IsDescendantOf(o) then break end
				if not o:IsDescendantOf(h) and (h:IsA("GuiButton") or h:IsA("TextBox") or h.Active) then
					add("covered", o, string.format("its centre is under %s (%s), which takes the click", h.Name, h.ClassName))
					break
				end
			end
		end
	end
end

for _, g in layers do walk(g, g) end
local nItems = #items
scanSet(items)
if _G.UID_FORCE then -- each hidden top-level panel, opened alone
	for _, g in layers do
		for _, panel in g:GetChildren() do
			if panel:IsA("GuiObject") and not panel.Visible then
				panel.Visible = true
				task.wait(0.35) -- Gumdrop lays out on the next frame
				local set = { panel }
				layerOf[panel] = g
				items = {}
				walk(panel, g)
				for _, it in items do table.insert(set, it) end
				forced = "[opened " .. panel.Name .. "] "
				scanSet(set)
				panel.Visible = false
			end
		end
	end
	forced = ""
end
local timing = os.clock() - t0
_G.UIDResult = { findings = findings, expected = expected }
return HS:JSONEncode({ counts = counts, n = nItems, nFindings = #findings, vp = { vp.X, vp.Y }, inset = { inset.X, inset.Y }, seconds = timing })
