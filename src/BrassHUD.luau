-- BrassHUD (ReplicatedStorage.Shared.BrassHUD), started by PixelClient. Master Design Overhaul v2, Phase 1 (2026-12-01; board
-- art/design_v2/ui_v2_board.html, sprites art/pd_ui_v2.py): with Config.uiSkin() == "brass" every 9-slice skin already comes from
-- Config.UI_GLASS.brass; this dresses the hand-built chrome the skin tables never reach:
--   * the Perfect Strike dial: the carved brass resonance ring, a smoked glass face, the ember needle, a faceted brass hub, and
--     the gold zone drawn as a band inside the ring's slate track instead of a flat wedge (the 2D dial is dressed, so
--     MiningReticle's world copy and its per-frame sync carry the same look onto the rock)
--   * the town radar gets the astrolabe bezel; the cave depth tag sits on a brass plate
-- Display only; names the tests and doctors read (PerfectStrike, Arc, Needle, HubMinimap, DepthGauge) stay as they are.
local M = {}

function M.start(E)
	local C = E.C
	if not (C.uiSkin and C.uiSkin() == "brass") then return end
	local B, new = C.UI_BRASS, E.new
	local MID = Vector2.new(0.5, 0.5)
	local GOLD_BAND = Color3.fromRGB(255, 204, 96)

	-- 1. the strike dial
	local ps = E.caveHud:WaitForChild("PerfectStrike", 15)
	local arc = ps and ps:FindFirstChild("Arc", true)
	local dial = arc and arc.Parent
	if dial then
		dial.BackgroundTransparency = 1
		for _, c in dial:GetChildren() do
			if c:IsA("Frame") and c ~= arc and c.Name ~= "Needle" then c:Destroy() end -- the old case, bezel, notches, runes and rivets: the ring sprite draws them (about 90 Frames gone)
		end
		local glass = new("Frame", dial, { Name = "BrassGlass", Size = UDim2.fromScale(0.72, 0.72), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, BackgroundColor3 = Color3.fromRGB(23, 19, 30), BackgroundTransparency = 0.42, BorderSizePixel = 0, ZIndex = 10 })
		new("UICorner", glass, { CornerRadius = UDim.new(0.5, 0) })
		new("ImageLabel", dial, { Name = "BrassRing", Image = B.strikeRing, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, ZIndex = 10 })
		new("ImageLabel", dial, { Name = "BrassHub", Image = B.hub, BackgroundTransparency = 1, Size = UDim2.fromScale(0.16, 0.16), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, ZIndex = 13 })
		local needle = dial:FindFirstChild("Needle")
		if needle then
			for _, c in needle:GetChildren() do
				if c:IsA("Frame") then c:Destroy() elseif c:IsA("ImageLabel") then c.ImageColor3 = Color3.fromRGB(255, 150, 60) end
			end
			-- the sprite's pivot boss sits 94% down the image, its ember tip reaches the middle of the track
			new("ImageLabel", needle, { Name = "BrassNeedle", Image = B.needle, BackgroundTransparency = 1, Size = UDim2.fromScale(0.083, 0.44), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.94), ZIndex = 12 })
		end
		-- the gold zone: each 1.5 degree spoke of the old wedge becomes a short segment of the ring's track (radius 0.343 to 0.417)
		local function band(o)
			if o:IsA("Frame") and o.BackgroundTransparency == 0 then
				o.Size, o.Position, o.BackgroundColor3 = UDim2.fromScale(0.034, 0.072), UDim2.fromScale(0.5, 0.085), GOLD_BAND
			end
		end
		for _, o in arc:GetDescendants() do band(o) end
		arc.DescendantAdded:Connect(band)
		local howTo = E.caveHud:FindFirstChild("HowTo") -- the brass dial's own [SPACE] STRIKE plate is the lesson: no how-to card over the rock
		if howTo then howTo:GetPropertyChangedSignal("Visible"):Connect(function() if howTo.Visible then howTo.Visible = false end end) end
		for _, o in ps:GetChildren() do -- the hit pips become cut gems in brass settings, a little below the ring
			local st = o:IsA("Frame") and o:FindFirstChildOfClass("UIStroke")
			if st and st.Color == Color3.fromRGB(111, 88, 176) then
				o.Rotation, st.Color, st.Thickness = 45, Color3.fromRGB(124, 83, 32), 2.5
				o.Position += UDim2.fromScale(0, 26 / 592)
			elseif st and st.Color == Color3.fromRGB(214, 168, 84) and o.Size == UDim2.fromScale(130 / 1280, 36 / 592) then
				o.Position += UDim2.fromScale(0, 26 / 592)
				local cr = o:FindFirstChildOfClass("UICorner")
				if cr then cr.CornerRadius = UDim.new(0.15, 0) end
			end
		end
	end

	-- 2. the town radar: an astrolabe bezel instead of the violet glass rim
	task.spawn(function()
		local hub = E.gui:WaitForChild("HubMinimap", 20)
		if not hub then return end
		for _, d in hub:GetDescendants() do
			if d:IsA("UIStroke") then d.Enabled = false end
			if d.Name == "Shine" or d.Name == "North" then d.Visible = false end
		end
		new("ImageLabel", hub, { Name = "Astrolabe", Image = B.astrolabe, BackgroundTransparency = 1, Size = UDim2.fromScale(1.24, 1.24), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, ZIndex = 8 })
	end)

	-- 4. icon buttons (PixelClient button(): an icon at the left, the words centred in the rest) left a gap that read as
	-- off-centre words (the owner, 2026-12-01). The icon and the words now sit side by side, centred as one group; the label keeps
	-- its box, so its scaled text size never changes while it moves.
	local function centre(b)
		local lab = b:FindFirstChild("Label")
		local ic
		for _, c in b:GetChildren() do
			if c:IsA("ImageLabel") and c.Name ~= "Skin" and c.AnchorPoint == Vector2.new(0, 0.5) and math.abs(c.Position.X.Scale - 0.08) < 0.01 then ic = c end
		end
		if not (lab and lab:IsA("TextLabel") and ic) or b:GetAttribute("GroupCentred") then return end
		b:SetAttribute("GroupCentred", true)
		lab.TextXAlignment, lab.AnchorPoint = Enum.TextXAlignment.Left, Vector2.new(0, 0.5)
		local function lay()
			local bw, iw, tw = b.AbsoluteSize.X, ic.AbsoluteSize.X, lab.TextBounds.X
			if bw < 8 or iw < 1 or tw < 1 then return end
			local gap = iw * 0.22
			local start = math.max(bw * 0.05, (bw - (iw + gap + tw)) / 2)
			ic.Position = UDim2.new(0, math.floor(start + 0.5), 0.5, 0)
			lab.Position = UDim2.new(0, math.floor(start + iw + gap + 0.5), lab.Position.Y.Scale, 0)
		end
		lab:GetPropertyChangedSignal("TextBounds"):Connect(lay)
		b:GetPropertyChangedSignal("AbsoluteSize"):Connect(lay)
		lay()
	end
	local pg = E.plr:WaitForChild("PlayerGui")
	for _, d in pg:GetDescendants() do if d:IsA("TextButton") then task.defer(centre, d) end end
	pg.DescendantAdded:Connect(function(d) if d:IsA("TextButton") then task.defer(centre, d) end end)

	-- 3. the cave depth tag on a brass plate
	task.spawn(function()
		local tag = E.caveHud:WaitForChild("DepthGauge", 20)
		if not tag then return end
		tag.BackgroundTransparency = 1
		for _, d in tag:GetChildren() do
			if d:IsA("UIStroke") then d.Enabled = false end
		end
		local k = 0.3 * math.clamp((workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 720) / 720, 0.5, 3)
		new("ImageLabel", tag, { Name = "Plate", Image = C.UI_GLASS.brass.pill, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(40, 31, 136, 37), SliceScale = k, Size = UDim2.fromScale(1.12, 1.3), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = MID, ZIndex = 8 })
	end)
end

return M
