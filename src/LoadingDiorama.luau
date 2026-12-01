-- LoadingDiorama (ReplicatedStorage.Shared.LoadingDiorama), built by LoadingScreen when Config.LOADING.diorama is set.
-- Master Design Overhaul v2, Phase 2 (2026-12-01; board art/design_v2/loading_board.html, reference Delve_title.jpg): the
-- loading screen is a hollow-mountain cross-section made of a few stacked images (art/pd_loading.py -> art/loading), not of
-- Frames (Roblox Build Conventions 2026-12-01):
--   * the cavern wall with stepped ledges and stalactites, World Tree roots across the top, crystal clusters on the ledges,
--     two brass lanterns swinging on chains with warm light pools
--   * the 4-band ground: timber rail bed, soil with a fossil and a lost pick head, the crystal seam, the molten glow (breathing)
--   * the miner and the lead pet push the ore cart along the rail: the cart's place on the rail is the load, the percentage
--     rides above it
--   * one short tip (9 words or fewer)
--   * at 100% the cavern parts like a curtain: the ceiling half lifts, the ground half sinks, while LoadingScreen fades it all
-- Display only. Returns { step(dt, now, shown), lift() }.
local M = {}
local MID = Vector2.new(0.5, 0.5)
local TweenService = game:GetService("TweenService")

local TIPS = {
	"Flares hold the Gloom back. Spend them deep.",
	"Strike on the gold for bonus ore.",
	"Stand in camp to bank your bag.",
	"Sonar pings show where ore is hiding.",
}

local function new(cls, parent, props)
	local o = Instance.new(cls)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end

function M.build(all, ids, pct)
	local PIX = Enum.ResamplerMode.Pixelated
	local function img(parent, name, id, size, pos, anchor, z, props)
		local o = new("ImageLabel", parent, { Name = name, Image = id, BackgroundTransparency = 1, ResampleMode = PIX, ScaleType = Enum.ScaleType.Stretch, Size = size, Position = pos, AnchorPoint = anchor or Vector2.zero, ZIndex = z or 1 })
		for k, v in props or {} do o[k] = v end
		return o
	end
	local function upright(o, w, h) -- a sprite keeps its own shape whatever the screen's
		o.SizeConstraint = Enum.SizeConstraint.RelativeYY
		new("UIAspectRatioConstraint", o, { AspectRatio = w / h })
		return o
	end
	-- the curtain halves: everything above the rail lifts away at 100%, everything from the rail down sinks
	local upper = new("Frame", all, { Name = "DioramaUpper", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0 })
	local lower = new("Frame", all, { Name = "DioramaLower", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 0 })
	img(upper, "BackTop", ids.back, UDim2.fromScale(1, 0.5), UDim2.fromScale(0, 0), nil, 1, { ImageRectOffset = Vector2.new(0, 0), ImageRectSize = Vector2.new(1024, 288) })
	img(lower, "BackBottom", ids.back, UDim2.fromScale(1, 0.5), UDim2.fromScale(0, 0.5), nil, 1, { ImageRectOffset = Vector2.new(0, 288), ImageRectSize = Vector2.new(1024, 288) })
	local pools = {}
	for _, x in { 0.12, 0.88 } do
		table.insert(pools, img(upper, "LightPool", ids.glow, UDim2.fromScale(0.6, 0.6), UDim2.fromScale(x, 0.2), MID, 1, { ImageColor3 = Color3.fromRGB(255, 168, 80), ImageTransparency = 0.55, SizeConstraint = Enum.SizeConstraint.RelativeYY }))
	end
	img(upper, "Roots", ids.roots, UDim2.fromScale(1, 0.35), UDim2.fromScale(0, 0), nil, 2)
	local lanterns = {}
	local YY = Enum.SizeConstraint.RelativeYY
	for i, d in { { 0.12, 0.1 }, { 0.88, 0.07 } } do -- a square pivot centred on the ceiling: the chain and lantern hang in its lower half and swing round it
		local drop, lampH = d[2], 0.15
		local H = 2 * (drop + lampH)
		local piv = new("Frame", upper, { Name = "LanternPivot", Size = UDim2.fromScale(H, H), SizeConstraint = YY, Position = UDim2.fromScale(d[1], 0), AnchorPoint = MID, BackgroundTransparency = 1, ZIndex = 3 })
		new("ImageLabel", piv, { Name = "Chain", Image = ids.chain, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromScale(1, 0.025 / drop), ResampleMode = PIX, Size = UDim2.fromScale(0.012 / H, drop / H), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 3 })
		local lamp = img(piv, "Lantern", ids.lantern, UDim2.fromScale(lampH * 160 / 224 / H, lampH / H), UDim2.fromScale(0.5, 0.5 + drop / H), Vector2.new(0.5, 0), 4)
		img(lamp, "Flame", ids.flame, UDim2.fromScale(0.3, 0.34), UDim2.fromScale(0.5, 0.77), Vector2.new(0.5, 1), 3, { ImageColor3 = Color3.fromRGB(255, 170, 70) })
		lanterns[i] = { piv = piv, phase = i * 1.7 }
	end
	for _, c in { { ids.crystalMint, 0.006, 0.31 }, { ids.crystalCyan, 0.925, 0.31 }, { ids.crystalAmethyst, 0.006, 0.55 } } do
		upright(img(upper, "Crystal", c[1], UDim2.fromScale(0.18, 0.18), UDim2.fromScale(c[2], c[3]), Vector2.new(0, 1), 2), 1, 1)
	end
	local strataTop = 0.7
	img(lower, "Strata", ids.strata, UDim2.fromScale(1, 1 - strataTop), UDim2.fromScale(0, strataTop), nil, 2)
	local molten = img(lower, "Molten", ids.glow, UDim2.new(1.4, 0, 0.16, 0), UDim2.fromScale(0.5, 1.02), MID, 3, { ImageColor3 = Color3.fromRGB(255, 150, 60), ImageTransparency = 0.5 })
	-- the pushers and the cart, on the rail (its top edge is strataTop)
	local rail = strataTop + 0.006
	local cart = img(lower, "Cart", ids.cart, UDim2.fromScale(0.28, 0.21), UDim2.fromScale(0.2, rail), Vector2.new(0.5, 0.86), 5, { SizeConstraint = YY })
	local miner = img(lower, "Miner", ids.miner, UDim2.fromScale(0.17 * 111 / 153, 0.17), UDim2.fromScale(0.12, rail), Vector2.new(0.5, 1), 5, { SizeConstraint = YY })
	local pet = img(lower, "Pet", ids.pet, UDim2.fromScale(0.13 * 181 / 230, 0.13), UDim2.fromScale(0.07, rail), Vector2.new(0.5, 1), 5, { SizeConstraint = YY })
	local tip = new("TextLabel", all, { Name = "Tip", Text = TIPS[math.random(#TIPS)], Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.fromRGB(246, 231, 200),
		TextStrokeColor3 = Color3.fromRGB(26, 16, 8), TextStrokeTransparency = 0, BackgroundTransparency = 1, Size = UDim2.fromScale(0.5, 0.04), Position = UDim2.fromScale(0.5, 0.465), AnchorPoint = MID, ZIndex = 7 })
	new("UITextSizeConstraint", tip, { MinTextSize = 14, MaxTextSize = 30 })
	if pct then pct.AnchorPoint, pct.Size, pct.ZIndex = Vector2.new(0.5, 1), UDim2.fromScale(0.08, 0.04), 7 end

	local self = {}
	function self.step(dt, now, shown)
		local x = 0.2 + 0.62 * shown
		local bob = math.sin(now * 9) * 0.003
		cart.Position = UDim2.fromScale(x, rail + math.abs(math.sin(now * 14)) * -0.002)
		miner.Position = UDim2.fromScale(x - 0.085, rail + bob)
		pet.Position = UDim2.fromScale(x - 0.14, rail - bob)
		if pct then pct.Position = UDim2.fromScale(x, rail - 0.13) end
		for _, l in lanterns do l.piv.Rotation = math.sin(now * 2.4 + l.phase) * 4 end
		for i, p in pools do p.ImageTransparency = 0.55 + math.sin(now * 2.4 + i * 1.7) * 0.05 end
		molten.ImageTransparency = 0.5 + math.sin(now * 2.1) * 0.08
	end
	function self.lift()
		local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(upper, info, { Position = UDim2.fromScale(0, -0.65) }):Play()
		TweenService:Create(lower, info, { Position = UDim2.fromScale(0, 0.55) }):Play()
		TweenService:Create(tip, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	return self
end

return M
