-- UiType (ReplicatedStorage.Shared.UiType), started by PixelClient: one native Roblox type family on every screen (vault
-- Briefs/Native Typography and UI Layout Overhaul (2026-11-29)). It replaces the Gumdrop sprite font (Shared.GumText, now off:
-- Config.GUM.on = false) with real vector text in three roles:
--   display  FredokaOne, ink stroke 2-3 px     titles, buttons, badges, banners, toast headers, short all-caps words
--   body     Nunito Bold, ink stroke 1-1.5 px  sentences, descriptions, dialogue, hints
--   mono     RobotoMono Bold, stroke 1.5-2 px  coins, gems, timers, depth, counts (a fixed width: timers stop wobbling)
-- A label's attribute UiRole ("display" | "body" | "mono") wins over the guess; NoType leaves it alone. The loading logo keeps
-- its baked wordmark. M.role(label) guesses, M.apply(label, role?) styles one label, M.font(role) gives the Font.
local M = {}
local INK = Color3.fromRGB(28, 18, 44)
M.INK = INK
M.FONTS = {
	display = Font.fromEnum(Enum.Font.FredokaOne),
	body = Font.fromName("Nunito", Enum.FontWeight.Bold),
	mono = Font.fromName("RobotoMono", Enum.FontWeight.Bold),
}
local STROKE = { display = { 2, 3, 0 }, body = { 1, 1.5, 0.25 }, mono = { 1.5, 2, 0.1 } } -- added thickness, the most any text stroke may have, its transparency
local HEADS = { [Enum.Font.FredokaOne] = true, [Enum.Font.Bangers] = true, [Enum.Font.Oswald] = true, [Enum.Font.LuckiestGuy] = true, [Enum.Font.GothamBlack] = true, [Enum.Font.FredokaOne] = true }
function M.font(role) return M.FONTS[role] or M.FONTS.body end

local function plain(s) return (s:gsub("<[^>]->", "")) end
function M.role(l)
	local r = l:GetAttribute("UiRole")
	if M.FONTS[r] then return r end
	local s = plain(l.Text):gsub("^%s+", ""):gsub("%s+$", "")
	if s:find("%d") and s:match("^[%d%s%.,:;%+%-%%/xX\u{00D7}mMsS%(%)#%$]+$") then return "mono" end -- 1,240  03:47  -64 M  x3  +18
	if HEADS[l.Font] or (#s > 0 and #s <= 28 and not s:find("%l")) then return "display" end
	return "body"
end

local function lum(c) return c.R * 0.3 + c.G * 0.59 + c.B * 0.11 end
local styled = setmetatable({}, { __mode = "k" })
function M.apply(l, role)
	if not (l:IsA("TextLabel") or l:IsA("TextButton") or l:IsA("TextBox")) or l:GetAttribute("NoType") then return end
	role = role or M.role(l)
	local f = M.FONTS[role]
	if l.FontFace ~= f then l.FontFace = f end
	local spec = STROKE[role]
	local st
	for _, c in l:GetChildren() do
		if c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then st = c break end
	end
	if st then
		if st.Thickness > spec[2] then st.Thickness = spec[2] end
		if not styled[st] then -- the kit rescales its outlines with the screen: keep them inside this role's limit
			styled[st] = true
			st:GetPropertyChangedSignal("Thickness"):Connect(function()
				local mx = STROKE[M.role(l)][2]
				if st.Thickness > mx then st.Thickness = mx end
			end)
		end
	elseif l.TextStrokeTransparency >= 1 and lum(l.TextColor3) > 0.6 and not l:FindFirstChild("UiTypeStroke") then -- pale words on glass get a thin ink rim
		st = Instance.new("UIStroke")
		st.Name, st.Color, st.Thickness, st.LineJoinMode = "UiTypeStroke", INK, spec[1], Enum.LineJoinMode.Round
		st.Transparency = math.max(spec[3], l.TextTransparency)
		st.Parent = l
		l:GetPropertyChangedSignal("TextTransparency"):Connect(function() st.Transparency = math.max(STROKE[M.role(l)][3], l.TextTransparency) end)
	end
	if not styled[l] then
		styled[l] = true
		if l:GetAttribute("UiRole") == nil then l:GetPropertyChangedSignal("Text"):Connect(function() M.apply(l) end) end -- a counter that starts as "..." becomes digits
	end
end

function M.start(E)
	local pg = E.plr:WaitForChild("PlayerGui")
	local function take(d)
		if not (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) or d:FindFirstAncestor("PixelLoading") or d:FindFirstAncestor("DocUIFixture") or d:FindFirstAncestor("ProximityPrompts") or d:FindFirstAncestor("BubbleChat") or d:FindFirstAncestor("Chat") or d:FindFirstAncestor("Freecam") or d:FindFirstAncestor("TouchGui") then return end -- Roblox's own prompt UI measures its labels by Enum Font (a FontFace font reads as Unknown: a client error) -- the UI doctor's fixtures keep their deliberate faults
		local g = d:FindFirstAncestorWhichIsA("LayerCollector")
		if not g then return end
		M.apply(d)
	end
	local function later(d) if d:IsA("GuiObject") then task.defer(function() if d.Parent then take(d) end end) end end
	for _, d in pg:GetDescendants() do take(d) end
	pg.DescendantAdded:Connect(later)
	local cam = workspace.CurrentCamera -- the town's floating station cards are SurfaceGuis on parts under the camera
	for _, d in cam:GetDescendants() do take(d) end
	cam.DescendantAdded:Connect(later)
end

-- self-check: the guesses the HUD depends on
local function fake(text, font) return { Text = text, Font = font or Enum.Font.TitilliumWeb, GetAttribute = function() return nil end } end
assert(M.role(fake("1,240")) == "mono" and M.role(fake("03:47")) == "mono" and M.role(fake("-64 M")) == "mono", "UiType: numbers")
assert(M.role(fake("FORGE")) == "display" and M.role(fake("Bank ore at the fire.")) == "body" and M.role(fake("Ok", Enum.Font.Oswald)) == "display", "UiType: words")
return M
