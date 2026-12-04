-- ServerScriptService.PixelServer: the shared camp hub, private 3D voxel mines, digging, backpack, selling, upgrades, frenzy, eggs, crew.
-- The server decides everything. Everyone shares the hub (HubBuilder, at the origin); each player owns a mine far away
-- (MINE_X0 + slot * PLOT_GAP) made of B-stud cells; the lift in the hub moves you between them.
-- Cells: row r (1 = first row under the crust, down), column c (+x) and depth d (+z), 1..MINE_W. Only rock surfaces
-- that face the open cave around the player are Parts: a flood fill from the player's cell decides which (refresh).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local SS = game:GetService("ServerStorage")
local IS_STUDIO = game:GetService("RunService"):IsStudio()
local C = require(RS:WaitForChild("Shared"):WaitForChild("Config"))
local ProfileStore = require(game:GetService("ServerScriptService"):WaitForChild("ProfileStore"))
local HubBuilder = require(game:GetService("ServerScriptService"):WaitForChild("HubBuilder"))
local CaveBuilder = require(game:GetService("ServerScriptService"):WaitForChild("CaveBuilder"))
local Retention = require(game:GetService("ServerScriptService"):WaitForChild("Retention")) -- playtime gifts and the Lantern Tether
local Store = ProfileStore.New(C.SAVE_STORE, C.SAVE_TEMPLATE)
local SoulTree = require(game:GetService("ServerScriptService"):WaitForChild("SoulTree")) -- the Soul Tree (C.SOUL_TREE.on, true since 2026-11-11; saved field soul, default in C.SAVE_TEMPLATE)

do -- the forge cutscene (client, ReplicatedStorage.Shared.ForgeCutscene) shows the real pickaxe models: a copy for clients
	local lib = SS:FindFirstChild("Pickaxes")
	if lib and not RS:FindFirstChild("PickaxeArt") then
		local art = lib:Clone()
		art.Name = "PickaxeArt"
		art.Parent = RS
	end
end
pcall(function() require(RS.Shared:WaitForChild("PickModels")).serverLoad(C) end) -- the hybrid pickaxes replace the old models (2026-11-17)

local B, W = C.B, C.MINE_W
local ROWS = #C.LAYERS * C.LAYER_ROWS
local E1, E2, DROP = C.ENTRY[1], C.ENTRY[2], C.ENTRY_DROP
local TOP = -C.CRUST * B -- y of the mine's top face (the crust is above it)

-- Remotes
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local DigR, SellR, BuyR, SurfaceR, StateR, FxR = remote("Dig"), remote("Sell"), remote("Buy"), remote("Surface"), remote("State"), remote("Fx")
local WearR = remote("Wear") -- the wardrobe (Shared.WardrobeUI): cosmetics only, the server keeps and applies what is worn
local Wardrobe = require(RS:WaitForChild("Shared"):WaitForChild("WardrobeUI"))
local Quests = require(RS:WaitForChild("Shared"):WaitForChild("Quests")) -- story (the tutorial chain) and daily quests; menu: Shared.QuestUI
local QuestR = remote("Quest")
-- The player's own settings (Shared.ARSettings; the owner said yes to saving them, 2026-11-13): sound volume 0..10, screen
-- shake, key hints, darker nights, fast cutscenes, Dynamic HUD. They only change what that player sees and hears. Only these fields, of these types,
-- are kept; anything else a client sends is dropped.
local function cleanOpts(t)
	local o = {}
	if type(t) ~= "table" then return o end
	if type(t.vol) == "number" and t.vol == t.vol then o.vol = math.clamp(math.floor(t.vol + 0.5), 0, 10) end
	for _, k in { "shake", "hints", "dark", "fast", "hudDynamic" } do
		if type(t[k]) == "boolean" then o[k] = t[k] end
	end
	return o
end
local OptsR = remote("Opts")
local function quest(s, ev, n) -- count a quest event for this player; the client hears only when something moved
	if not s or not s.quests then return end
	if s.quests.day ~= Quests.day() then s.quests = Quests.clean(s.quests, Quests.day()) end
	if Quests.bump(s.quests, ev, n or 1) then QuestR:FireClient(s.player, s.quests) end
end
remotes.Parent = RS

local oldHub = workspace:FindFirstChild("Hub") -- always build the current hub (an Edit-mode preview may be saved in the place)
if oldHub then oldHub:Destroy() end
local hub = HubBuilder.build(workspace, Vector3.zero)
local HUB_SPAWN = hub:FindFirstChild("SpawnPoint").CFrame
local HUB_SELL = hub:FindFirstChild("SellPoint", true)
local PetJobs = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("PetJobs")) -- crew pets' cave jobs (phase 7)
task.spawn(function() require(game:GetService("ServerScriptService"):WaitForChild("CharRigLoader")).start() end) -- the v17 voxel NPC meshes into ReplicatedStorage.CharMeshes (2026-11-28)
task.spawn(function() require(RS.Shared:WaitForChild("PetVoxels")).serverLoad() end) -- the voxel pet meshes into ReplicatedStorage.PetMeshes (2026-11-17)
local Shop = require(game:GetService("ServerScriptService"):WaitForChild("Shop")) -- gems for Robux, receipts, paid random items
local A = require(game:GetService("ServerScriptService"):WaitForChild("Analytics")) -- funnel, economy and custom events (phase 11)
local function crewOf(s) local n = {} for i, p in s.pets do n[i] = p.name end return n end
local HUB_CART = hub:FindFirstChild("HubCart", true) -- the minecart the ride down starts from (HubBuilder)

-- Caves (cave exploration rework): one shared cave world per server, built from the hour's seed at C.CAVE_ORIGIN.
-- The lift takes players to Camp 1 instead of their private block mine while C.CAVES_ON is true (the old mine code stays).
local caveLanding
if C.CAVES_ON then
	local oldCaves = workspace:FindFirstChild("Caves") -- an Edit-mode preview may be saved in the place
	if oldCaves then oldCaves:Destroy() end
	local caveSeed = workspace:GetAttribute("DevCaveSeed") or os.time() // 3600 -- the hour's seed; DevCaveSeed (set in Edit) pins it so a terrain doctor scan compares one layout before and after a fix
	local caves = CaveBuilder.build(workspace, C.CAVE_ORIGIN, caveSeed)
	caveLanding = caves:FindFirstChild("LiftLanding", true)
	require(game:GetService("ServerScriptService"):WaitForChild("ClayCaves")).build(caves) -- Camp 2's hall; its ore joins Caves.Deposits
	if C.CAVE_V2 and C.CAVE_V2_L2 then -- Cave v2 layer 2 round the Clay hall (in progress, off by default): its folders join workspace.Caves
		local l2 = require(game:GetService("ServerScriptService"):WaitForChild("CaveV2")).build(workspace, C.CAVE2_ORIGIN, caveSeed, { layer = 2, hall = true })
		for _, f in l2:GetChildren() do
			local mine = caves:FindFirstChild(f.Name)
			if mine and f:IsA("Folder") then for _, c in f:GetChildren() do c.Parent = mine end f:Destroy() else f.Name = "L2_" .. f.Name f.Parent = caves end
		end
		l2:Destroy()
	end
	require(game:GetService("ServerScriptService"):WaitForChild("CaveProps")).build(caves) -- set dressing against the cave walls (crystals, mushrooms, supports, roots)
	pcall(function() require(game:GetService("ServerScriptService"):WaitForChild("CaveProps")).vignettes(caves, C) end) -- the small stories by the routes (directive v13)
	pcall(function() require(game:GetService("ServerScriptService"):WaitForChild("VignetteKit")).yield(caves) end) -- wedges and fork braziers make room before the tidy pass (overnight 2026-12-01)
	if C.CAVE_V2 and C.CAVE_V2_L2 then require(game:GetService("ServerScriptService"):WaitForChild("CaveV2")).tintProps(caves, 2, C.CAVE2_ORIGIN, 320) end -- layer 2's crystals in its own amber
	if C.CAVE_V2 then pcall(function() caves:SetAttribute("Tidy", game:GetService("HttpService"):JSONEncode(require(game:GetService("ServerScriptService"):WaitForChild("WorldTidy")).caves(caves))) end) end -- seat hovering props, clear jammed clutter (terrain doctor v2)
	if C.CAVE_V2 then caves:SetAttribute("ZFixedProps", require(game:GetService("ServerScriptService"):WaitForChild("ZFix")).fix(caves)) end -- the props came after the builder's own pass: a pebble lay flush on a floor
	if C.CAVE_V2 and (workspace.StreamingEnabled or workspace:GetAttribute("DevCaveChunks")) then -- the streaming foundation (directive v13): rooms stream in whole
		caves:SetAttribute("CaveChunks", require(game:GetService("ServerScriptService"):WaitForChild("CaveV2")).chunk(caves, 64))
	end
	local ids = { CaveNest = 0, CaveShrine = 0 } -- a number per nest and shrine prompt, for the saved cooldown keys
	for _, d in caves:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			for kind in ids do
				if d:GetAttribute(kind) then
					ids[kind] += 1
					d:SetAttribute("CoolId", ids[kind])
				end
			end
		end
	end
end

local plots = Instance.new("Folder")
plots.Name = "Shafts"
plots.Parent = workspace

-- Night (key art scene_night.png): moonlit lilac camp outdoors; under the crust it is dark, light comes from the lantern and glowing things
Lighting.ClockTime = 0.4
Lighting.Brightness = 0.8
Lighting.ExposureCompensation = -0.25
Lighting.Ambient = Color3.fromRGB(30, 24, 50)
Lighting.OutdoorAmbient = Color3.fromRGB(80, 74, 136) -- cool indigo shadows; the lanterns carry the warm light
Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.3, 0.25
Lighting.GlobalShadows, Lighting.ShadowSoftness = true, 0.3
local function effect(cls, props)
	local e = Lighting:FindFirstChildOfClass(cls) or Instance.new(cls)
	for k, v in props do e[k] = v end
	e.Parent = Lighting
end
effect("Atmosphere", { Density = 0.3, Offset = 0.12, Haze = 1.4, Glare = 0, Color = Color3.fromRGB(86, 70, 140), Decay = Color3.fromRGB(34, 22, 66) })
effect("BloomEffect", { Intensity = 0.45, Size = 22, Threshold = 1.1 })
effect("ColorCorrectionEffect", { Saturation = 0.06, Contrast = 0.12, Brightness = 0.02, TintColor = Color3.fromRGB(242, 234, 255) })
effect("Sky", { StarCount = 3000, MoonAngularSize = 18, CelestialBodiesShown = true })
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
clouds.Cover, clouds.Density, clouds.Color, clouds.Parent = 0.45, 0.5, Color3.fromRGB(120, 110, 176), workspace.Terrain
do -- the glass and reflections pass (overnight 2026-11-09): realistic lighting with full reflections, a glossy hub, wet caves, glass ores
	local Glossify = require(game:GetService("ServerScriptService"):WaitForChild("Glossify"))
	Glossify.lighting(false)
	local ok, err = pcall(function()
		Glossify.hub(hub)
		local caves = workspace:FindFirstChild("Caves")
		if caves then Glossify.caves(caves) end
	end)
	if not ok then warn("[Glossify] " .. tostring(err)) end
end

local proto = Instance.new("Part")
proto.Anchored = true
proto.Size = Vector3.new(B, B, B)
proto.Material = Enum.Material.SmoothPlastic
proto.TopSurface, proto.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth

local data = {} -- [player] = plot state
local equipPick -- defined with the held pickaxe below
local dress -- the wardrobe, defined with its remote below
local slots = {}

local function layerOf(r)
	return math.clamp(math.ceil(r / C.LAYER_ROWS), 1, #C.LAYERS)
end
local function keyOf(r, c, d)
	return (r + 8) * 4096 + (c + 4) * 64 + (d + 4)
end
local function cellPos(s, r, c, d)
	return Vector3.new(s.ox + (c - 0.5 - W / 2) * B, TOP - (r - 0.5) * B, s.oz + (d - 0.5 - W / 2) * B)
end
local function cellOf(s, pos) -- row, column, depth of a world position (rows < 1 are in the crust or the sky)
	return math.floor((TOP - pos.Y) / B) + 1, math.floor((pos.X - s.ox) / B + W / 2) + 1, math.floor((pos.Z - s.oz) / B + W / 2) + 1
end

-- Neighbours: dr, dc, dd and the face of a block that looks at that neighbour
local NB = {
	{ -1, 0, 0, Enum.NormalId.Top }, { 1, 0, 0, Enum.NormalId.Bottom }, { 0, 1, 0, Enum.NormalId.Right },
	{ 0, -1, 0, Enum.NormalId.Left }, { 0, 0, 1, Enum.NormalId.Back }, { 0, 0, -1, Enum.NormalId.Front },
}

local SHRINE = {} -- [row] = room rows (3 rows from each shrine row; columns and depths 3..7)
for _, r0 in C.SHRINE_ROWS do for r = r0, r0 + 2 do SHRINE[r] = true end end
local function inShrine(r, c, d)
	return SHRINE[r] and c >= 3 and c <= 7 and d >= 3 and d <= 7
end

-- Generation (pure, deterministic per plot seed)
local function caveAt(s, r, c, d)
	if r < 4 or r > ROWS or c < 1 or c > W or d < 1 or d > W then return false end
	if r < C.CAVE_START and math.abs(c - E1 - 0.5) < 5 and math.abs(d - E2 - 0.5) < 5 then return false end -- the tutorial column stays solid
	local sx, sy = C.CAVE_SCALE[1], C.CAVE_SCALE[2]
	local L = layerOf(r)
	if math.noise(c / sx + s.nx, r / sy + 0.31, d / sx + s.nz) > C.CAVE_LEVEL - math.min(L - 1, 3) * 0.03 then return true end
	local w = C.WORM_WIDTH
	if math.abs(math.noise(c / 11 + s.nx + 40.7, r / 9, d / 11 + s.nz)) > w then return false end
	return math.abs(math.noise(c / 11 + s.nx, r / 9 + 70.3, d / 11 + s.nz + 20.9)) < w
end

local H4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local function wetAt(s, r, c, d) -- a pool sits on a cave floor where no open neighbour would let it spill
	if caveAt(s, r + 1, c, d) then return false end
	if math.noise(c / 7 + s.nx + 9.1, r / 5 + 0.7, d / 7 + s.nz) < 0.08 then return false end
	for _, o in H4 do
		local cc, dd = c + o[1], d + o[2]
		if caveAt(s, r, cc, dd) and caveAt(s, r + 1, cc, dd) then return false end
	end
	return Random.new(s.seed * 13 + keyOf(r, c, d)):NextNumber() < C.WATER_CHANCE
end

local function genKind(s, r, c, d)
	if c < 1 or c > W or d < 1 or d > W or r > ROWS then return "bedrock" end
	local hole = (c == E1 or c == E1 + 1) and (d == E2 or d == E2 + 1)
	if r < 1 then return "crust" end
	if hole then
		if r <= DROP then return "air" end
		local k = C.START[r - DROP]
		if k then return k end
	end
	if inShrine(r, c, d) then return "air" end
	if caveAt(s, r, c, d) then return wetAt(s, r, c, d) and "water" or "air" end
	local rng = Random.new(s.seed * 7919 + keyOf(r, c, d))
	local x = rng:NextNumber()
	local deep = r > DROP + C.START_ROWS
	if deep and x < C.EGG_CHANCE then return "egg" end
	if x < C.ORE3_CHANCE then return (deep and rng:NextNumber() < C.GILDED_CHANCE * 8) and "gild" or "ore3" end
	if x < C.ORE3_CHANCE + C.ORE2_CHANCE then return "ore2" end
	return "base"
end

local function genAt(s, k, r, c, d)
	local g = s.gen[k]
	if g == nil then
		g = genKind(s, r, c, d)
		s.gen[k] = g
	end
	return g
end
local function kindAt(s, r, c, d)
	local k = keyOf(r, c, d)
	return s.mods[k] or genAt(s, k, r, c, d)
end
local function isOpen(kind)
	return kind == "air" or kind == "water"
end
local UNBREAKABLE = { bedrock = true, crust = true }

local function cellInfo(kind, r) -- ore name, colour, value and hp of a solid cell
	local L = layerOf(r)
	local hpScale, valScale = 2 ^ (L - 1), C.layerValueMult(L)
	if kind == "egg" then
		return { ore = "Fossil Egg", col = C.EGG_COLOR, v = 0, hp = 2 * hpScale }
	end
	local o = C.LAYERS[L][4][(kind == "ore2" and 2) or ((kind == "ore3" or kind == "gild") and 3) or 1]
	local info = { ore = o[1], col = o[2], v = o[4] * valScale, hp = math.ceil(o[3] * hpScale) }
	if kind == "gild" then
		info.ore, info.col, info.v = "Gilded " .. o[1], C.GILD_COLOR, info.v * C.GILD_MULT
	end
	return info
end

local GILD_ODDS = math.floor(1 / (C.ORE3_CHANCE * C.GILDED_CHANCE * 8) + 0.5) -- true per-block odds for the tags
local EGG_ODDS = math.floor(1 / C.EGG_CHANCE + 0.5)

local function texFor(kind, r, c, d)
	if kind == "gild" then return C.TEX.gilded end
	if kind == "egg" then return C.TEX.egg end
	local nm = C.LAYER_TEX[layerOf(math.max(r, 1))]
	if kind == "bedrock" then return C.TEX[nm .. "_wall"] end
	if kind == "ore2" or kind == "ore3" then return C.TEX[nm .. "_" .. kind] end
	return C.TEX[nm .. "_base" .. ((r * 7 + c * 13 + d * 5) % 2)]
end

local function shade(col, r, c, d)
	local h, sat, v = col:ToHSV()
	return Color3.fromHSV(h, sat, math.clamp(v * (0.85 + ((r * 7 + c * 13 + d * 3) % 3) * 0.07), 0, 1))
end

local FACE_SHADE = { [Enum.NormalId.Top] = 1, [Enum.NormalId.Front] = 0.86, [Enum.NormalId.Back] = 0.86, [Enum.NormalId.Left] = 0.78, [Enum.NormalId.Right] = 0.78, [Enum.NormalId.Bottom] = 0.6 }
-- A block shows its texture on every face that looks into open space; a natural cave floor gets a mossy top
local function updateFaces(s, p, r, c, d, kind)
	for _, n in NB do
		local face = n[4]
		if not p:FindFirstChild(face.Name) then
			local rr, cc, dd = r + n[1], c + n[2], d + n[3]
			local nk = rr >= 1 and kindAt(s, rr, cc, dd) or "crust"
			if isOpen(nk) then
				local dc = Instance.new("Decal")
				dc.Name, dc.Face = face.Name, face
				local mossy = face == Enum.NormalId.Top and kind ~= "gild" and kind ~= "egg" and not s.mods[keyOf(rr, cc, dd)] and rr >= C.CAVE_START
				dc.Texture = mossy and C.TEX.moss_top or texFor(kind, r, c, d)
				local k = FACE_SHADE[face]
				dc.Color3 = Color3.new(k, k, k * 1.04)
				dc.Parent = p
			end
		end
	end
end

local function buildBlock(s, k, r, c, d, fake)
	local p = proto:Clone()
	p.Name = r .. "_" .. c .. "_" .. d
	p.Position = cellPos(s, r, c, d)
	p:SetAttribute("R", r)
	p:SetAttribute("C", c)
	p:SetAttribute("D", d)
	if fake then -- closes the view where the open cave goes on past the render box: reads as darkness
		p.Color, p.Material = Color3.fromRGB(6, 4, 12), Enum.Material.SmoothPlastic
		p.CastShadow, p.CanCollide = false, false
		p:SetAttribute("Fake", true)
	else
		local kind = kindAt(s, r, c, d)
		local base = C.LAYERS[layerOf(math.max(r, 1))][4][1][2]
		p.Color = shade(kind == "bedrock" and base:Lerp(Color3.new(), 0.5) or base, r, c, d)
		updateFaces(s, p, r, c, d, kind)
		if kind == "gild" or kind == "egg" then -- rare: glowing block with a rarity outline and a true 1 IN N tag (the client draws the tag)
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness = kind == "gild" and Color3.fromRGB(255, 210, 110) or Color3.fromRGB(255, 220, 236), 10, 0.6
			l.Parent = p
			p:SetAttribute("Tag", "1 IN " .. (kind == "gild" and GILD_ODDS or EGG_ODDS))
			p:SetAttribute("TagColor", kind == "gild" and Color3.fromRGB(255, 206, 70) or Color3.fromRGB(255, 157, 176))
		end
		if kind == "bedrock" then p:SetAttribute("Bedrock", true) end
		if kind == "ore3" then p:SetAttribute("Ore", C.LAYERS[layerOf(r)][4][3][2]) end
	end
	p.Parent = s.folder
	s.parts[k] = p
	return p
end

-- Cave dressing (only in natural caves): glowing pastel mushrooms and crystals on floors, stalactites on ceilings, pebbles, pools
local function decoPart(f, size, cf, color, neon, shape)
	local q = Instance.new("Part")
	q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
	q.Size, q.CFrame, q.Color = size, cf, color
	q.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	q.TopSurface, q.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then q.Shape = shape end
	q.Parent = f
	return q
end

local function buildDeco(s, k, r, c, d)
	if s.mods[k] or s.noDeco[k] then return end -- dug cells stay bare
	local kind = genAt(s, k, r, c, d)
	local f = Instance.new("Folder")
	f.Name = "D" .. k
	local pos = cellPos(s, r, c, d)
	local floorY, ceilY = pos.Y - B / 2, pos.Y + B / 2
	local rng = Random.new(s.seed * 31 + k)
	local L = layerOf(r)
	local wall = C.LAYERS[L][4][1][2]
	if kind == "water" then
		local w = decoPart(f, Vector3.new(B, B * 0.6, B), CFrame.new(pos.X, floorY + B * 0.3, pos.Z), Color3.fromRGB(70, 150, 200))
		w.Transparency, w.Name = 0.5, "Water"
		local surf = decoPart(f, Vector3.new(B, 0.05, B), CFrame.new(pos.X, floorY + B * 0.6 + 0.03, pos.Z), Color3.fromRGB(150, 225, 240))
		surf.Transparency, surf.Name = 0.55, "WaterSurface"
		local t = Instance.new("Texture")
		t.Texture, t.Face, t.StudsPerTileU, t.StudsPerTileV, t.Transparency = C.TEX.water_top, Enum.NormalId.Top, B, B, 0.1
		t.Parent = surf
		surf:SetAttribute("Ripple", true)
	elseif r < ROWS and not isOpen(kindAt(s, r + 1, c, d)) and r >= C.CAVE_START then
		local x = rng:NextNumber()
		local tint = C.PASTEL[rng:NextInteger(1, #C.PASTEL)]
		if x < C.DECO.mushroom then
			for i = 1, rng:NextInteger(1, 3) do
				local h = rng:NextNumber(0.7, 1.8) * (i == 1 and 1.3 or 1)
				local px, pz = pos.X + rng:NextNumber(-1.3, 1.3), pos.Z + rng:NextNumber(-1.3, 1.3)
				decoPart(f, Vector3.new(0.35, h, 0.35), CFrame.new(px, floorY + h / 2, pz), Color3.fromRGB(240, 228, 220))
				local cap = decoPart(f, Vector3.new(h * 0.9, h * 0.45, h * 0.9), CFrame.new(px, floorY + h, pz), tint, true)
				cap.Shape = Enum.PartType.Ball
				cap:SetAttribute("Glow", true)
				if i == 1 and rng:NextNumber() < 0.5 then
					local l = Instance.new("PointLight")
					l.Color, l.Range, l.Brightness = tint, 9, 0.9
					l.Parent = cap
				end
			end
		elseif x < C.DECO.mushroom + C.DECO.crystal then
			for i = 1, rng:NextInteger(2, 4) do
				local h = rng:NextNumber(1, 2.6)
				local cf = CFrame.new(pos.X + rng:NextNumber(-1, 1), floorY + h * 0.4, pos.Z + rng:NextNumber(-1, 1)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4))
				local q = decoPart(f, Vector3.new(0.55, h, 0.55), cf, tint, true)
				q:SetAttribute("Glow", true)
				if i == 1 then
					local l = Instance.new("PointLight")
					l.Color, l.Range, l.Brightness = tint, 11, 1.2
					l.Parent = q
				end
			end
		elseif x < 0.55 then
			for _ = 1, rng:NextInteger(2, 5) do -- pebbles and grass tufts
				local sz = rng:NextNumber(0.3, 0.8)
				decoPart(f, Vector3.new(sz, sz * 0.6, sz), CFrame.new(pos.X + rng:NextNumber(-1.6, 1.6), floorY + sz * 0.3, pos.Z + rng:NextNumber(-1.6, 1.6)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
					rng:NextNumber() < 0.5 and Color3.fromRGB(110, 199, 166) or wall:Lerp(Color3.new(1, 1, 1), 0.25))
			end
		end
	end
	if kind == "air" and r > 1 and not isOpen(kindAt(s, r - 1, c, d)) and rng:NextNumber() < C.DECO.drip then
		for _ = 1, rng:NextInteger(1, 3) do -- pixel stalactites: stacked shrinking blocks
			local px, pz = pos.X + rng:NextNumber(-1.4, 1.4), pos.Z + rng:NextNumber(-1.4, 1.4)
			local y, w = ceilY, rng:NextNumber(0.7, 1.1)
			for _ = 1, rng:NextInteger(2, 3) do
				local h = w * 0.9
				decoPart(f, Vector3.new(w, h, w), CFrame.new(px, y - h / 2, pz), wall:Lerp(Color3.fromRGB(200, 180, 230), 0.25))
				y -= h
				w *= 0.6
			end
			if rng:NextNumber() < 0.35 then
				decoPart(f, Vector3.new(0.22, 0.22, 0.22), CFrame.new(px, y - 0.3, pz), Color3.fromRGB(140, 227, 192), true):SetAttribute("Drip", true)
			end
		end
	end
	if #f:GetChildren() == 0 then
		f:Destroy()
		return
	end
	f.Parent = s.decoFolder
	s.decos[k] = f
end

-- Render pass: flood the open cells around the player (inside the view box); every solid neighbour is a visible surface
local function refresh(s)
	local pr, pc, pd = s.pr, s.pc, s.pd
	local queue = {}
	if pr < 1 then -- in the hub: keep the landing under the lift ready
		for _, cc in { E1, E1 + 1 } do for _, dd in { E2, E2 + 1 } do table.insert(queue, { 1, cc, dd }) end end
		pr, pc, pd = 1 + C.VIEW_UP, E1, E2
	else
		table.insert(queue, { pr, pc, pd })
		table.insert(queue, { pr - 1, pc, pd })
	end
	local seen, need, open = {}, {}, {}
	local R, UP, DN = C.VIEW_R, C.VIEW_UP, C.VIEW_DOWN
	local head = 1
	while head <= #queue and head <= C.VIEW_MAX do
		local q = queue[head]
		head += 1
		local r, c, d = q[1], q[2], q[3]
		local k = keyOf(r, c, d)
		if not seen[k] and r >= 1 then
			seen[k] = true
			if isOpen(kindAt(s, r, c, d)) then
				open[k] = q
				for _, n in NB do
					local rr, cc, dd = r + n[1], c + n[2], d + n[3]
					if rr >= 1 then
						local nk = keyOf(rr, cc, dd)
						if not seen[nk] then
							if math.abs(cc - pc) > R or math.abs(dd - pd) > R or rr < pr - UP or rr > pr + DN then
								seen[nk] = true
								need[nk] = { rr, cc, dd, isOpen(kindAt(s, rr, cc, dd)) }
							else
								table.insert(queue, { rr, cc, dd })
							end
						end
					end
				end
			else
				need[k] = q
			end
		end
	end
	for k, p in s.parts do
		local n = need[k]
		if not n or (n[4] or false) ~= (p:GetAttribute("Fake") or false) then
			p:Destroy()
			s.parts[k] = nil
		end
	end
	for k, n in need do
		local p = s.parts[k]
		if not p then
			buildBlock(s, k, n[1], n[2], n[3], n[4])
		elseif not n[4] then
			updateFaces(s, p, n[1], n[2], n[3], kindAt(s, n[1], n[2], n[3]))
		end
	end
	for k, f in s.decos do
		if not open[k] then
			f:Destroy()
			s.decos[k] = nil
		end
	end
	for k, q in open do
		if not s.decos[k] then buildDeco(s, k, q[1], q[2], q[3]) end
	end
end

local function cap(s)
	return C.PACKS[s.pack].cap
end

local function target(s) -- tutorial target cell {r, c, d}
	local t = (s.step == 1 and { DROP + 1, E1, E2 }) or (s.step == 2 and { DROP + 4, E1, E2 }) or (s.step == 5 and { DROP + 6, E1, E2 })
	if t and isOpen(kindAt(s, t[1], t[2], t[3])) then
		if s.step == 2 or s.step == 5 then -- that cell is gone: point at any remaining cell of the same row
			for _, cc in { E1, E1 + 1 } do for _, dd in { E2, E2 + 1 } do
				if not isOpen(kindAt(s, t[1], cc, dd)) then return { t[1], cc, dd } end
			end end
		end
		return nil
	end
	return t or nil
end

-- Reward cooldowns that must survive a rejoin (cave nests, shrine chests, clay jars, echo walls): s.cool[key] = the os.time() it
-- ends, saved with the profile (Codex review, 2026-11-10: they lived in memory, so leaving and rejoining paid again).
local function coolLeft(s, key) return math.max(0, ((s.cool and s.cool[key]) or 0) - os.time()) end
local function coolSet(s, key, secs)
	s.cool = s.cool or {}
	s.cool[key] = os.time() + secs
end
local function nearPrompt(plr, prompt, reach) -- the server's own distance check: a client can fire a prompt from anywhere
	local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	local par = prompt.Parent
	local at = par and (par:IsA("Attachment") and par.WorldPosition or (par:IsA("BasePart") and par.Position))
	return hrp ~= nil and at ~= nil and (hrp.Position - at).Magnitude <= (reach or prompt.MaxActivationDistance + 8)
end
local function save(s) -- mirror the saved fields into the ProfileStore session (it autosaves and saves on leave)
	local d = s.profile and s.profile.Data
	if not d then return end
	d.gold, d.pick, d.pack, d.best, d.hatched, d.pity, d.step = s.gold, s.pick, s.pack, s.best, s.hatched, s.pity, s.step
	d.eggs, d.lastSeen, d.deepest = s.eggs, os.time(), s.deepest
	d.gems, d.lv, d.equip, d.tips, d.ores = s.gems, s.lv, s.equip, s.tips, s.ores
	d.temper = s.temper -- Forge Temper, account-wide (2026-11-27)
	d.wear, d.quests, d.lanterns, d.found = s.wear, s.quests, s.lanterns, s.found
	d.opts = s.opts or {}
	d.gift = s.gift -- the playtime gift ladder of today (ServerScriptService.Retention)
	d.refine = s.refine or 0 -- when the geode in the refinery is done (0 = empty)
	d.refineN = s.refineN or 0 -- refinery jobs ever started (the first one is short, C.REFINE.first)
	d.refineStir = s.refineStir or 0 -- v15: the number (refineN) of the last job stirred at the crucible: one stir a job
	d.rare = s.rare or {} -- Mythic and Secret pets ever hatched (the trophy cases)
	d.codex = s.codex -- ores and pets ever found (Shared.CodexUI)
	d.charms = s.charms -- the forge's charms bought (C.CHARMS ids)
	d.crewDay = s.crewDay or 0 -- the day the first-crew-ride gem was last paid (C.CREW.gem)
	d.escapes = s.escapes or 0 -- minecart escapes made (shown on the Crew Hearth pedestal)
	d.shards, d.fossils, d.geodes = s.shards or 0, s.fossils or {}, s.geodes or 0
	if C.SOUL_TREE.on then d.soul = s.soul end -- flag off: the field is never written
	d.cool = {}
	for k, v in s.cool or {} do if v > os.time() then d.cool[k] = v end end -- only cooldowns still running
	if s.altarOwed then d.gold += s.altarOwed end -- left between paying the altar and its hatch: the coins come back
	local names = {}
	for i, p in s.pets do names[i] = p.name end
	d.pets = names
end

local function codexFound(s) -- how many ores and pets this player has in the Codex
	local n = 0
	for _ in s.codex.ore do n += 1 end
	for _ in s.codex.pet do n += 1 end
	return n
end
local function trophies(s) -- which trophy cases this player has filled (Shared.Trophies reads the attribute)
	local luck = math.floor(C.codexLuck(codexFound(s)) * 100 + 0.5) -- and the Codex's egg luck, for the odds panel
	if s.player:GetAttribute("CodexLuck") ~= luck then s.player:SetAttribute("CodexLuck", luck) end
	local t = {}
	for _, d in C.TROPHIES do
		if s.tips[d[1]] or (s.rare and s.rare[d[1]]) then t[#t + 1] = d[1] end
	end
	local str = table.concat(t, ",")
	if s.player:GetAttribute("Trophies") ~= str then s.player:SetAttribute("Trophies", str) end
end
local function sendState(s)
	if s.temper then for i = 1, s.pick do s.lv[tostring(i)] = s.temper end end -- Forge Temper: every owned pickaxe uses the one account-wide level
	save(s)
	trophies(s)
	local pets = {}
	for i, p in s.pets do pets[i] = p.name end
	StateR:FireClient(s.player, {
		gold = s.gold, bag = s.bag, cap = cap(s), pick = s.pick, pack = s.pack, step = s.step, target = target(s),
		pets = pets, ox = s.ox, oz = s.oz, folder = s.folder.Name, best = s.best, pity = s.pity, eggs = s.eggs, codex = s.codex,
		deepest = s.deepest, goal = s.goal, gems = s.gems, lv = s.lv, equip = s.equip, tips = s.tips,
		ores = s.ores, bagOres = s.bagOres, wear = s.wear, lanterns = s.lanterns, soul = s.soul, opts = s.opts, charms = s.charms,
	})
end

local function spawnCFrame()
	return HUB_SPAWN * CFrame.new(math.random(-30, 30) / 10, 0, math.random(-10, 10) / 10)
end

local function landingCFrame(s) -- standing on the first tutorial blocks under the lift in your mine
	local p = cellPos(s, DROP, E1, E2) + Vector3.new(B / 2, 0.5, B / 2)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

local HIGH = { Legendary = true, Mythic = true, Secret = true }
local function rollRarity(s) -- the disclosed odds; at the pity limit only Legendary or better, by their own odds
	local odds = C.eggOdds(Retention.friendCount(s.player), C.codexLuck(codexFound(s))) -- with the friends and Codex luck that the odds panel shows
	local pool = s.pity >= C.PITY - 1 and { odds[4], odds[5], odds[6] } or odds
	local total = 0
	for _, t in pool do total += t[2] end
	local x, acc = s.rng:NextNumber() * total, 0
	for _, t in pool do
		acc += t[2]
		if x < acc then return t[1] end
	end
	return pool[#pool][1]
end

local function herald(s, name) -- everyone in the server is told of a Mythic or Secret hatch (Shared.Marquee)
	local rarity = C.PETS[name] and C.PETS[name][1]
	if rarity then s.codex.pet[name] = true end -- the Codex keeps every pet ever hatched
	if rarity == "Mythic" or rarity == "Secret" then
		s.rare = s.rare or {}
		s.rare[name] = true -- kept for good: its trophy case in town (C.TROPHIES)
		trophies(s)
		FxR:FireAllClients("marquee", s.player.DisplayName, name, rarity)
	end
end
local function hatch(s)
	local name = C.FIRST_PET
	if s.hatched > 0 then -- roll the rarity, then a pet of that rarity
		local rarity = rollRarity(s)
		s.pity = HIGH[rarity] and 0 or s.pity + 1
		local pool = {}
		for n, p in C.PETS do if p[1] == rarity then table.insert(pool, n) end end
		table.sort(pool)
		name = pool[s.rng:NextInteger(1, #pool)]
	end
	s.hatched += 1
	if #s.pets < C.MAX_PETS then
		table.insert(s.pets, { name = name, next = os.clock() + C.HATCH_TIME })
	end
	if s.step == 5 then s.step = 6 end
	quest(s, "hatch")
	FxR:FireClient(s.player, "hatch", name)
	herald(s, name)
end

local function hatchFrom(s, minIdx) -- an Egg Altar egg: a rarity from minIdx up (by their own odds), then a pet of that rarity
	local pool, total, odds = {}, 0, C.eggOdds(Retention.friendCount(s.player), C.codexLuck(codexFound(s)))
	for i = minIdx, #odds do table.insert(pool, odds[i]) total += odds[i][2] end
	local x, acc, rarity = s.rng:NextNumber() * total, 0, pool[#pool][1]
	for _, t in pool do
		acc += t[2]
		if x < acc then rarity = t[1] break end
	end
	local names = {}
	for n, p in C.PETS do if p[1] == rarity then table.insert(names, n) end end
	table.sort(names)
	if #names == 0 then return hatch(s) end
	local name = names[s.rng:NextInteger(1, #names)]
	s.hatched += 1
	if #s.pets < C.MAX_PETS then table.insert(s.pets, { name = name, next = os.clock() + C.HATCH_TIME }) end
	quest(s, "hatch")
	FxR:FireClient(s.player, "hatch", name)
	herald(s, name)
end

local function hrpOf(plr)
	local ch = plr.Character
	return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function stir(s, r, c, d) -- Titan's Stir: a loose boulder drops down the dug column from a few rows up
	local top = r - 3
	if top < 1 then return end
	local start = isOpen(kindAt(s, top, c, d)) and top or top + 1
	FxR:FireClient(s.player, "stir", cellPos(s, start, c, d))
	task.delay(C.STIR_WARN, function()
		if data[s.player] ~= s then return end
		local land
		for rr = start, ROWS do
			if not isOpen(kindAt(s, rr, c, d)) then break end
			land = rr
		end
		if not land then return end
		local pos = cellPos(s, land, c, d)
		FxR:FireClient(s.player, "fell", pos)
		local hrp = hrpOf(s.player)
		if hrp and math.abs(hrp.Position.X - pos.X) < B * 0.9 and math.abs(hrp.Position.Z - pos.Z) < B * 0.9 and math.abs(hrp.Position.Y - pos.Y) < B * 1.4 then
			local lost = math.floor(s.bag * C.STIR_LOSS) -- it bursts on your helmet: stun and spill, no rubble
			if s.bag > 0 then s.bagV -= math.floor(s.bagV * lost / s.bag) end
			s.bag -= lost
			s.nextDig = os.clock() + C.STIR_STUN
			FxR:FireClient(s.player, "bonk", lost)
			sendState(s)
			return
		end
		s.mods[keyOf(land, c, d)] = "base" -- otherwise it lands as rubble and refills the hole
		s.hp[keyOf(land, c, d)] = nil
		refresh(s)
	end)
end

local function breakCell(s, k, r, c, d)
	local p = s.parts[k]
	if p then p:Destroy() end
	s.parts[k] = nil
	s.mods[k] = "air"
	s.hp[k] = nil
	for _, nk in { keyOf(r - 1, c, d), keyOf(r + 1, c, d) } do -- the floor or ceiling under the cave dressing is gone
		s.noDeco[nk] = true
		if s.decos[nk] then s.decos[nk]:Destroy(); s.decos[nk] = nil end
	end
	refresh(s)
end

local function hit(s, r, c, d, dmg, who, crit)
	local k = keyOf(r, c, d)
	local kind = kindAt(s, r, c, d)
	if isOpen(kind) or UNBREAKABLE[kind] then return end
	local info = cellInfo(kind, r)
	local hp = (s.hp[k] or info.hp) - dmg
	local p = s.parts[k]
	if hp > 0 then
		s.hp[k] = hp
		FxR:FireClient(s.player, "hit", p, hp / info.hp, who, crit)
		return
	end
	local pos = cellPos(s, r, c, d)
	breakCell(s, k, r, c, d)
	if s.step == 1 then s.step = 2 end
	if r > s.deepest then
		local L0, L1 = layerOf(math.max(s.deepest, 1)), layerOf(r)
		s.deepest = r
		if L1 > L0 and s.deepest > 1 then -- first time into a new layer: a depth reward
			local bonus = 25 * C.layerValueMult(L1)
			s.gold += bonus
			FxR:FireClient(s.player, "newLayer", L1, bonus)
		end
	end
	if kind == "egg" then
		FxR:FireClient(s.player, "break", pos, info.ore, 0, who, 0, info.col, crit, kind)
		if s.hatched == 0 then
			hatch(s) -- the tutorial egg hatches on the spot
		else
			s.eggs += 1
			FxR:FireClient(s.player, "egg", s.eggs)
		end
		sendState(s)
		return
	end
	local now, v = os.clock(), info.v
	if kind == "gild" and now > s.frenzyUntil then
		s.frenzyUntil, s.combo, s.bank = now + C.FRENZY_TIME, 0, 0
		FxR:FireClient(s.player, "frenzy", C.FRENZY_TIME)
	end
	local combo = 0
	if now < s.frenzyUntil then
		s.combo += 1
		combo = s.combo
		v = math.floor(v * (1 + C.COMBO_STEP * (combo - 1)) + 0.5)
		s.bank += v
	end
	s.bag += 1
	s.bagV += v
	if layerOf(r) == C.STIR_LAYER and s.rng:NextNumber() < C.STIR_CHANCE then stir(s, r, c, d) end
	FxR:FireClient(s.player, "break", pos, info.ore, v, who, combo, info.col, crit, kind)
	if s.step == 2 and s.bag >= cap(s) then s.step = 3 end
	sendState(s)
end

DigR.OnServerEvent:Connect(function(plr, part)
	local s = data[plr]
	if not s or typeof(part) ~= "Instance" or part.Parent ~= s.folder then return end
	local now = os.clock()
	if now < s.nextDig then return end
	local r, c, d = part:GetAttribute("R"), part:GetAttribute("C"), part:GetAttribute("D")
	if type(r) ~= "number" or type(c) ~= "number" or type(d) ~= "number" then return end
	local k = keyOf(r, c, d)
	local ch = plr.Character
	local headPart = ch and (ch:FindFirstChild("Head") or ch:FindFirstChild("HumanoidRootPart"))
	if s.parts[k] ~= part or part:GetAttribute("Fake") or not headPart or (headPart.Position - part.Position).Magnitude > C.REACH then return end
	local kind = kindAt(s, r, c, d)
	if UNBREAKABLE[kind] then
		FxR:FireClient(plr, "bedrock", part.Position)
		return
	end
	s.nextDig = now + C.DIG_COOLDOWN
	if s.bag >= cap(s) and kind ~= "egg" then
		FxR:FireClient(plr, "full")
		return
	end
	-- hit-timing crit, decided on the server clock: the ring restarts on a new block and after each crit
	local dmg, crit = C.PICKS[s.equip].power, false
	local t = workspace:GetServerTimeNow()
	if s.critKey ~= k then
		s.critKey, s.critT0 = k, t
		FxR:FireClient(plr, "ring", part, t)
	else
		local since = t - s.critT0
		local inCycle = since % C.CRIT_PERIOD
		local closing = inCycle / C.CRIT_PERIOD >= C.CRIT_FROM or (since > C.CRIT_PERIOD and inCycle <= C.CRIT_LATE)
		if closing and now - s.lastHit >= C.CRIT_GAP then
			crit, dmg = true, dmg * C.CRIT_MULT
			s.critT0 = t
			FxR:FireClient(plr, "ring", part, t)
		end
	end
	s.lastHit = now
	hit(s, r, c, d, dmg, "you", crit)
end)

local function loseShare(s, frac) -- a gloomling catch or passing out in the lake: lose a share of the unbanked ore, per kind too
	s.deepRun = 0 -- the deep-run streak ends with any loss (C.DEEP_RUN)
	if s.player then s.player:SetAttribute("DeepStreak", nil) s.player:SetAttribute("DeepRisk", nil) end
	local lost = math.floor(s.bag * frac)
	if lost <= 0 then return 0 end
	s.bagV -= math.floor(s.bagV * lost / s.bag)
	s.bag -= lost
	-- the lost units come out of the kinds, one at a time from the largest, so the kinds still sum to the bag
	-- (Codex 2026-11-27: rounding each kind down kept all four of four single ores while the bag lost one)
	local left = lost
	while left > 0 do
		local top, most = nil, 0
		for k, n in s.bagOres do if n > most then top, most = k, n end end
		if not top then break end
		s.bagOres[top] = most > 1 and most - 1 or nil
		left -= 1
	end
	return lost
end
if game:GetService("RunService"):IsStudio() then -- self-check of the share above
	local t = { bag = 4, bagV = 40, bagOres = { a = 1, b = 1, c = 1, d = 1 } }
	local n, sum = loseShare(t, 0.25), 0
	for _, v in t.bagOres do sum += v end
	assert(n == 1 and t.bag == 3 and sum == 3 and t.bagV == 30, "loseShare self-check")
	assert(C.deepRunMult(2) == 1 and C.deepRunMult(3) == 1.1 and C.deepRunMult(7) == 1.25 and C.deepRunMult(40) == 1.5, "deepRunMult self-check")
end
local function sell(s)
	if s.bag <= 0 then return end
	local moved = s.bagOres
	for k, n in moved do
		s.ores[k] = (s.ores[k] or 0) + n -- banked ore also goes into the ore bank (forging needs it)
		s.codex.ore[k] = true -- and into the Codex, for good
	end
	s.bagOres = {}
	s.deepRun = 0 -- banking ends the deep-run streak (C.DEEP_RUN)
	s.player:SetAttribute("DeepStreak", nil)
	s.player:SetAttribute("DeepRisk", nil)
	-- playtest 2 (the user, 2026-11-09): banking keeps the ore for forging and for selling at Bolt; coins come from selling
	-- (SellPick below). The old block mines (C.CAVES_ON false) still pay on banking.
	local paid = C.CAVES_ON and 0 or s.bagV
	if paid > 0 then
		s.gold += paid
		A.earn(s, "Coins", paid, s.gold, "SellStall")
		quest(s, "sell")
		quest(s, "coins", paid)
	end
	if s.player:GetAttribute("InCave") then A.step(s, "FirstBank") end
	FxR:FireClient(s.player, "sold", paid, s.bag, moved)
	s.bag, s.bagV = 0, 0
	if s.step <= 3 then s.step = 4 end
	sendState(s)
end

SellR.OnServerEvent:Connect(function(plr) -- the lift: ride up to the sell stall and sell
	local s = data[plr]
	local hrp = hrpOf(plr)
	if not s or not hrp or plr:GetAttribute("InCave") or plr:GetAttribute("Seated") then return end -- the caves go home by minecart; not during a ride
	hrp.CFrame = HUB_SELL and (HUB_SELL.CFrame * CFrame.Angles(0, math.pi, 0) + Vector3.new(0, 1, 0)) or spawnCFrame() -- face the stall
	plr:SetAttribute("InMine", false)
	plr:SetAttribute("InCave", false)
	FxR:FireClient(plr, "lift", false)
	sell(s)
end)

local enterMine -- defined below: enterMine(s, camp2)
local riding = {} -- players on the minecart ride down (MinecartRide on the client): anchored until the client says it arrived
local function endRide(plr, trip) -- trip: only end that ride (a stale timer must not end a later one)
	if not riding[plr] or (trip and riding[plr] ~= trip) then return end
	local was = riding[plr]
	if was.down and os.clock() - was.down >= 1.2 then quest(data[plr], "ride") end -- a ride down counts once the cut to the cave has passed
	riding[plr] = nil
	local hrp = hrpOf(plr)
	if hrp then hrp.Anchored = false end
	plr:SetAttribute("Seated", nil) -- the client stops the sit pose
end
-- the minecart escape (ride up from the caves): the server keeps the clock, checks the run was possible and pays the bonus
local escaping = {}
local function deepOf(plr) -- the deep-run step a rider takes into the escape (the Camp 1 ring may bank the bag before the ride ends)
	local s = data[plr]
	local m = s and C.deepRunMult(s.deepRun or 0) or 1
	return m > 1 and m or nil
end
local function standIn(plr, cf, seat) -- anchor the character in a cart whose rail base is cf; seat: a crew ride's seat number (C.CREW.seats)
	local hrp = hrpOf(plr)
	if not hrp then return end
	local hum = plr.Character:FindFirstChildOfClass("Humanoid")
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.Anchored = true
	local so = seat and C.CREW.seats[seat]
	hrp.CFrame = cf * CFrame.new(so and so[1] or 0, 1.05 + hrp.Size.Y / 2 + 0.7, so and so[2] or 0.3) -- seated (playtest 2: "the player should be sitting down")
	plr:SetAttribute("Seated", true) -- the client plays the sit pose on its own character (replicates to everyone)
end
local function finishEscape(plr, report)
	local e = escaping[plr]
	if not e then return end
	local run = e.crew
	if run and not e.crewDone then -- a crew run ends for every rider on the driver's report (or its timeout), never on a passenger's
		if plr ~= run.host then return end
		local alive = {}
		for _, m in run.members do
			if escaping[m] and escaping[m].crew == run then alive[#alive + 1] = m end
		end
		for i, m in alive do escaping[m].crewDone, escaping[m].mult, escaping[m].seat, escaping[m].n = true, C.CREW.mult[#alive] or 1, i, #alive end
		for _, m in alive do
			if m ~= plr then finishEscape(m, report) end
		end
	end
	escaping[plr] = nil
	local s = data[plr]
	local bonus, gem, forkGems, deep = 0, 0, 0, nil
	local el = os.clock() - e.t0
	if s and type(report) == "table" and el >= C.ESCAPE.dist / (C.ESCAPE.speed * (C.ESCAPE.top or 1) * 1.6 * (run and C.CREW.stoke.fast or 1)) then -- the fastest legal run: top of the speed wave with three boosts
		-- shortcut: dodges, boosts and caught are the client's word, bounded by the run time and the 40-coin cap; replay the seed on the server if the bonus ever grows
		local dodges = math.clamp(math.floor(tonumber(report.dodges) or 0), 0, math.floor(el))
		local boosts = math.clamp(math.floor(tonumber(report.boosts) or 0), 0, math.floor(el / 2))
		-- the tail's gold beads (directive v13): the tail's word like dodges and boosts, so bounded by the ride time (one bead
		-- spawns every 3 s at most) and inside the same capped bonus (Codex review 2026-11-20: outside the cap they added 16 coins)
		local beads = run and math.clamp(run.beads or 0, 0, math.min(8, math.floor(el / 3))) or 0
		bonus = math.clamp(C.ESCAPE.bonus[1] + dodges * 2 + boosts * 2 + beads * 2 + (run and (run.moHit or 0) * C.CREW.moment.coins or 0), C.ESCAPE.bonus[1], C.ESCAPE.bonus[2])
		local caught = report.caught == true
		if run and run.tick then run.tick(run, workspace:GetServerTimeNow()) caught = run.caught == true end -- v15: a crew's catch is the server's own (run.tick = crew.gloomTo, declared below)
		if caught then bonus = math.floor(bonus / 2) end -- the Gloom nipped you (playtest 2 pursuer)
		bonus = math.floor(bonus * (e.mult or 1)) -- a crew's shared bonus (C.CREW.mult)
		forkGems = math.clamp(math.floor(tonumber(report.risky) or 0), 0, 2) -- the fork's risky side: a gem each, two forks a run (the cart's word, bounded like the bonus)
		if forkGems > 0 then
			s.gems += forkGems
			A.earn(s, "Gems", forkGems, s.gems, "EscapeFork")
		end
		s.gold += bonus
		A.earn(s, "Coins", bonus, s.gold, "EscapeBonus")
		A.event(s, "EscapeSeconds", math.floor(el))
		A.step(s, "Escaped")
		quest(s, "escape")
		s.escapes = (s.escapes or 0) + 1 -- the tally on the player's Crew Hearth pedestal in town (directive v13)
		deep = math.max(e.deep or 1, C.deepRunMult(s.deepRun or 0)) -- a won escape banks the deep-run haul (P2.3 follow-up, 2026-12-01); the card shows the step
		if deep > 1 then sell(s) else deep = nil end
		local day = math.floor(os.time() / 86400)
		if run and s.crewDay ~= day then -- the first crew ride of the day
			s.crewDay, gem = day, C.CREW.gem
			s.gems += gem
			A.earn(s, "Gems", gem, s.gems, "CrewRide")
		end
	end
	if HUB_CART then standIn(plr, HUB_CART:GetPivot(), e.seat) else local h = hrpOf(plr) if h then h.CFrame = spawnCFrame() end end
	plr:SetAttribute("InMine", false)
	plr:SetAttribute("InCave", false)
	local trip = {}
	riding[plr] = trip -- anchored in the town cart until the client's burst out of the shaft ends ("arrived")
	task.delay(12, function() endRide(plr, trip) end)
	if s then sendState(s) end -- the bag pill switches back from the cave's unbanked count
	FxR:FireClient(plr, "escapeDone", bonus, run and { n = e.n or 1, mult = e.mult or 1, hits = run.hits or 0, flares = run.flares or 0, moHit = run.moHit or 0, moN = run.moN or 0, calls = run.calls or 0, beads = run.beads or 0, gem = gem, gems = forkGems, deep = deep } or ((forkGems > 0 or deep) and { gems = forkGems, deep = deep } or nil)) -- the crew's numbers and the fork's gems for the result card
end
local function startEscape(s)
	local plr = s.player
	if escaping[plr] or riding[plr] then return end
	local body = workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild("CartBody", true)
	if body then standIn(plr, body.CFrame * CFrame.new(0, -1.65, 0)) end
	local e = { t0 = os.clock(), deep = deepOf(plr) }
	escaping[plr] = e
	FxR:FireClient(plr, "escape", math.random(1, 1e6))
	task.delay(150, function() if escaping[plr] == e then finishEscape(plr, nil) end end) -- a client that never reports still gets home (no bonus)
end
-- The crew ride, step 1 (vault Briefs/Group Cart Escape (2026-11-14 plan)): a sign over Camp 1's cart with its own prompt.
-- The first player to press it takes the driver's seat and starts a boarding clock everyone can read on the sign; others
-- board until it runs out, the cart is full or the driver presses again. One rider alone gets the solo escape. A crew gets
-- ONE run: the driver's client plays it and sends what happens (where the cart is, what appears on the rail, what it hits)
-- through the remote Crew; the server checks every message and passes it to the other riders, who watch the same run from
-- their seats. The driver's report ends the run for everyone and each rider is paid the bonus times C.CREW.mult.
-- shortcut: the passengers only watch (their jobs are steps 2 and 3), and when the driver leaves the game the others go
-- home with no bonus (the next seat taking over is a later step).
-- Studio hook: player attribute DevCrewBot = true rides as a passenger of a driver the server plays itself.
local crew = { lobby = nil }
local CrewR = remote("Crew")
function crew.of(plr)
	local L = crew.lobby
	return L and table.find(L.members, plr) or nil
end
function crew.body() return workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild("CartBody", true) end
function crew.show() -- the signs over the crew carts: Camp 1's, and the Kiln Camp's (directive v13), which boards the same crew
	local L = crew.lobby
	for _, sg in crew.signs or {} do
		if sg.line.Parent then
			sg.line.Text = L and string.format("%sCREW  %d/%d  0:%02d", sg.pre, #L.members, C.CREW.max, math.max(0, math.ceil(L.ends - os.clock()))) or (sg.pre .. "V  CREW RIDE") -- one short pill (v16 4.1, Df0G1CTSQWj)
		end
	end
end
function crew.seat() -- everyone aboard sits in seat order
	local L, body = crew.lobby, crew.body()
	if not L then return end
	for i, p in L.members do
		p:SetAttribute("CrewSeat", i)
		if body then standIn(p, body.CFrame * CFrame.new(0, -1.65, 0), i) end
	end
end
function crew.launch()
	local L = crew.lobby
	if not L then return end
	crew.lobby = nil
	local m = {}
	for _, p in L.members do
		p:SetAttribute("CrewSeat", nil)
		if p.Parent and data[p] and hrpOf(p) and p:GetAttribute("InCave") and not escaping[p] and not riding[p] then m[#m + 1] = p end
	end
	crew.show()
	if #m == 0 then return end
	if #m == 1 then return startEscape(data[m[1]]) end
	local seed = math.random(1, 1e6)
	local jobs = C.CREW.jobs[#m] or {}
	local run = { members = m, host = m[1], sec = 0, n = 0, seed = seed, t0 = workspace:GetServerTimeNow(), jobs = jobs, seatOf = {}, last = {}, heat = 0, heatAt = os.clock(), hits = 0 }
	crew.gloom(run)
	local ids = {}
	for i, p in m do ids[i] = p.UserId end
	for i, p in m do
		run.seatOf[p] = i
		escaping[p] = { t0 = os.clock(), crew = run, deep = deepOf(p) }
		FxR:FireClient(p, "escape", seed, { host = i == 1, seat = i, riders = ids, job = jobs[i], seed = seed, t0 = run.t0, stoker = table.find(jobs, "stoker") ~= nil, lookout = table.find(jobs, "lookout") ~= nil,
			flare = jobs[i] == "tail" or (jobs[i] == "stoker" and not table.find(jobs, "tail")) })
	end
	task.delay(150, function() -- a driver that never reports: everyone still gets home (no bonus)
		local e = escaping[run.host]
		if e and e.crew == run then finishEscape(run.host, nil) end
	end)
end
function crew.board(plr)
	local s = data[plr]
	local hrp = hrpOf(plr)
	if not s or not hrp or not plr:GetAttribute("InCave") or riding[plr] or escaping[plr] then return end
	local L = crew.lobby
	local at = L and table.find(L.members, plr)
	if at == 1 then return crew.launch() end -- the driver presses again: go now
	if at then -- a passenger presses again: step out, back to where they boarded
		table.remove(L.members, at)
		plr:SetAttribute("CrewSeat", nil)
		plr:SetAttribute("Seated", nil)
		hrp.Anchored = false
		if L.from[plr] then hrp.CFrame = L.from[plr] end
	elseif L then
		if #L.members >= C.CREW.max then return end
		L.from[plr] = hrp.CFrame
		table.insert(L.members, plr)
	else
		L = { members = { plr }, ends = os.clock() + C.CREW.wait, from = { [plr] = hrp.CFrame } }
		crew.lobby = L
		task.spawn(function()
			while crew.lobby == L and os.clock() < L.ends do
				crew.show()
				task.wait(0.5)
			end
			if crew.lobby == L then crew.launch() end
		end)
	end
	crew.seat()
	crew.show()
	if #L.members >= C.CREW.max then crew.launch() end
end
function crew.drop(plr) -- a player left the game
	local L = crew.lobby
	local at = L and table.find(L.members, plr)
	if at then
		table.remove(L.members, at)
		if #L.members == 0 then crew.lobby = nil else crew.seat() end
		crew.show()
	end
	local e = escaping[plr]
	local run = e and e.crew
	if run and not e.crewDone then -- step 4: the run goes on without this rider; if it was the driver, the next rider drives
		escaping[plr] = nil
		local at2 = table.find(run.members, plr)
		if at2 then table.remove(run.members, at2) end
		local alive = {}
		for _, m in run.members do
			if escaping[m] and escaping[m].crew == run then alive[#alive + 1] = m end
		end
		if #alive == 0 then return end
		run.jobs = table.clone(run.jobs)
		if run.seatOf[plr] then run.jobs[run.seatOf[plr]] = nil end
		if run.host == plr then
			run.host = alive[1]
			run.jobs[run.seatOf[alive[1]]] = "driver"
		end
		crew.reseat(run, plr.UserId)
	end
end
function crew.reseat(run, leftId) -- tell every rider who drives now, its own job, which jobs are still aboard and who left
	local has = {}
	for _, m in run.members do
		local j = run.jobs[run.seatOf[m] or 0]
		if j then has[j] = true end
	end
	for _, m in run.members do
		if escaping[m] and escaping[m].crew == run then
			local j = run.jobs[run.seatOf[m] or 0]
			CrewR:FireClient(m, "h", typeof(run.host) == "Instance" and run.host.UserId or 0, j, has.stoker == true, has.lookout == true, j == "tail" or (j == "stoker" and not has.tail), leftId)
		end
	end
end
function crew.tell(run, ...) -- to every rider of a run
	for _, m in run.members do
		if escaping[m] and escaping[m].crew == run then CrewR:FireClient(m, ...) end
	end
end
-- v15 (Codex 2026-11-22, Backlog: the crew's Gloom gap was the driver's word): the server runs a crew's Gloom on its own clock.
-- It creeps in from the end of the 3.2 s countdown, a flare the server accepts pushes it back, a stumble the driver reports
-- pulls it in (at most one a second), and the catch is judged here. Every rider gets the gap 4x a second ("G").
function crew.gloomTo(run, now)
	if not run.gapAt or now <= run.gapAt then return end
	local F = C.CREW.flare
	run.gap = math.clamp(run.gap + math.min(now - run.gapAt, 1) * (0.045 * F.slowGloom - F.creep), 0, 1)
	run.gapAt = now
	if run.gap <= 0.02 then run.caught = true end
end
function crew.gloom(run)
	run.gap, run.gapAt, run.tick = 1, run.t0 + 3.2, crew.gloomTo
	task.spawn(function()
		while true do
			task.wait(0.25)
			local live = false
			for _, m in run.members do
				local e = escaping[m]
				if e and e.crew == run and not e.crewDone then live = true break end
			end
			if not live then return end
			crew.gloomTo(run, workspace:GetServerTimeNow())
			crew.tell(run, "G", run.gap, run.caught == true)
			if IS_STUDIO then for _, m in run.members do m:SetAttribute("DevCrewGap", math.floor(run.gap * 1000 + 0.5) / 1000) end end -- for spike/coop2_test.py
		end
	end)
end
-- Step 2: what a passenger with a job may send. A lookout's jump and duck go to the driver, whose cart makes the move for
-- everyone. A stoker's press is judged here, on the server's clock, and the steam it leaves is told to the whole crew.
function crew.job(plr, run, kind, a)
	local job = run.jobs[run.seatOf[plr] or 0]
	local now = os.clock()
	if job == "lookout" and (kind == "j" or kind == "d") then
		if now - (run.last[plr] or 0) < 0.25 then return end
		run.last[plr] = now
		run.calls = (run.calls or 0) + 1
		if run.host == "bot" then crew.tell(run, kind) else CrewR:FireClient(run.host, string.upper(kind)) end
	elseif job == "tail" and kind == "b" then -- directive v13: a gold bead grabbed by the tail. Beads hang on a fixed schedule
		-- (C.CREW.beads: bead k at first + (k - 1) * every seconds of ride time); the server takes each id once and never before
		-- its time (the client's ride clock starts after the countdown and only runs late, so there is no upper bound short of the
		-- ride's own 150 s limit). Codex 2026-11-20: a bare "b" could be sent once a second whether a bead was there or not.
		-- shortcut: the grab itself is the client's word (as every rider job is); the schedule caps it at one per real bead
		local B = C.CREW.beads
		local k = type(a) == "number" and a == a and a % 1 == 0 and a >= 1 and a <= B.n and a or nil
		run.beadGot = run.beadGot or {}
		if not k or run.beadGot[k] then return end
		local el, due = workspace:GetServerTimeNow() - run.t0, B.first + (k - 1) * B.every
		if el < due - 0.5 then return end
		run.beadGot[k] = true
		run.beads = math.min((run.beads or 0) + 1, 8)
	elseif job == "stoker" and kind == "k" then
		local S = C.CREW.stoke
		if now - (run.last[plr] or 0) < S.cool then return end
		run.last[plr] = now
		run.heat = math.max(0, run.heat - S.decay * (now - run.heatAt))
		run.heatAt = now
		local z, ts, ok = C.stokeZone(run.seed, run.hits), workspace:GetServerTimeNow(), false
		for k = 0, 6 do -- the press may be up to `late` seconds old: anywhere the needle was in that time counts
			local p = C.stokeAt(run.t0, ts - S.late + k * (S.late + 0.03) / 6)
			if p >= z and p <= z + S.zone then
				ok = true
				break
			end
		end
		if ok then
			run.hits += 1
			run.heat = math.min(1, run.heat + S.hit)
		else
			run.heat = math.max(0, run.heat - S.miss)
		end
		crew.tell(run, "k", ok, run.heat, run.hits)
	elseif kind == "f" and (job == "tail" or (job == "stoker" and not table.find(run.jobs, "tail"))) then -- step 3: a flare at the Gloom
		local F = C.CREW.flare
		if now - (run.lastF or 0) < F.cool or (run.flares or 0) >= F.stock then return end
		run.lastF, run.flares = now, (run.flares or 0) + 1
		crew.gloomTo(run, workspace:GetServerTimeNow())
		if run.gap then run.gap = math.min(1, run.gap + F.push) end -- v15: the push happens here, not on the driver's cart
		crew.tell(run, "t", F.stock - run.flares) -- the driver's cart pushes the Gloom back; everyone sees the throw
	end
end
-- Step 3, crew moments: the driver's cart calls a move, the server opens a window, every rider answers, the server says
-- whether all were in time. shortcut: that a rider pressed the RIGHT key is its client's word; the prize is two boosts and
-- three coins under the bonus cap.
function crew.moment(run, side)
	local Mo = C.CREW.moment
	if (side ~= "left" and side ~= "right" and side ~= "duck") or run.mo or (run.moN or 0) >= #Mo.at or os.clock() - (run.moAt or 0) < 8 then return end
	run.moN, run.moAt = (run.moN or 0) + 1, os.clock()
	local mo = { got = {}, n = 0 }
	run.mo = mo
	crew.tell(run, "m", side, Mo.window)
	task.delay(Mo.window + Mo.late, function()
		if run.mo ~= mo then return end
		run.mo = nil
		local need = 0
		for _, m in run.members do
			if escaping[m] and escaping[m].crew == run then need += 1 end
		end
		local ok = need > 0 and mo.n >= need
		if ok then run.moHit = (run.moHit or 0) + 1 end
		crew.tell(run, "M", ok)
	end)
end
function crew.answer(plr, run)
	local mo = run.mo
	if mo and not mo.got[plr] then
		mo.got[plr] = true
		mo.n += 1
	end
end
-- what the driver may send, and the bounds of every value; anything else is dropped
local function crewOk(kind, a, b, c, d)
	local function num(x, lo, hi) return type(x) == "number" and x == x and x >= lo and x <= hi end
	local function lane(x, lo) return num(x, lo, 3) and x % 1 == 0 end
	local far = C.ESCAPE.dist + 400
	if kind == "s" then return num(a, -10, far) and num(b, 0, 200) and num(c, -1, 1) and num(d, 0, 1), 4 -- distance, speed, lean, the Gloom's gap
	elseif kind == "r" then return lane(a, 1) and num(b, 0, far) and type(c) == "boolean", 3 -- a rock: lane, where, aimed at the cart
	elseif kind == "o" then return lane(a, 1) and num(b, 0, far), 2 -- a boost bead: lane, where
	elseif kind == "b" then return num(a, 0, far), 1 -- a beam: where
	elseif kind == "g" then return num(a, 0, far) and lane(b, 0), 2 -- buckled rails: where, lane (0 = all)
	elseif kind == "c" then return num(a, 0, far) and lane(b, 1), 2 -- a parked cart: where, lane
	elseif kind == "f" then return (a == 1 or a == 3) and num(b, 0, far), 2 -- a fork's signpost: the gold side, where
	elseif kind == "j" or kind == "d" then return true, 0 -- jump, duck
	elseif kind == "p" then return num(a, 1, 5000) and a % 1 == 0 and type(b) == "boolean" and (c == nil or type(c) == "boolean"), 3 end -- hazard number, struck, a boost bead (v15)
	return false, 0
end
CrewR.OnServerEvent:Connect(function(plr, kind, a, b, c, d)
	local e = escaping[plr]
	local run = e and e.crew
	if not run or e.crewDone or type(kind) ~= "string" then return end
	if kind == "a" then return crew.answer(plr, run) end -- any rider's answer to a crew moment
	if run.host ~= plr then return crew.job(plr, run, kind, a) end
	if kind == "m" then return crew.moment(run, a) end -- the driver's cart calls a crew moment
	local now = math.floor(os.clock())
	if run.sec ~= now then run.sec, run.n = now, 0 end
	run.n += 1
	if run.n > 60 then return end -- ten states a second plus what appears and what is hit
	local ok, n = crewOk(kind, a, b, c, d)
	if not ok then return end
	local args = table.pack(a, b, c, d)
	if kind == "s" and run.gap then args[4] = run.gap end -- v15: riders see the server's gap, never the driver's
	if kind == "s" then run.dist = a end
	if kind == "r" or kind == "o" or kind == "b" or kind == "g" or kind == "c" then -- v15 (Codex): every hazard the driver's cart puts on the rail, in order: a hazard's number is its place here
		run.haz = run.haz or {}
		if #run.haz < 600 then table.insert(run.haz, { at = (kind == "r" or kind == "o") and b or a, orb = kind == "o" }) end
	end
	local hz = kind == "p" and run.haz and run.haz[a]
	if hz and b == true and not hz.orb and not hz.used and run.gap and workspace:GetServerTimeNow() >= run.gapAt and math.abs((run.dist or 0) - hz.at) < 25 and os.clock() - (run.stumbleAt or 0) > 1 then -- a stumble lets the Gloom close in
		-- shortcut: that the cart hit something is the driver's word (as every hazard is); only a real hazard the cart has reached, each
		-- one once, one a second at most, never in the countdown (Codex 2026-11-23: a driver could repeat hits to grief the crew's catch)
		hz.used = true
		run.stumbleAt = os.clock()
		crew.gloomTo(run, workspace:GetServerTimeNow())
		run.gap = math.max(0, run.gap - 0.35)
		if run.gap <= 0.02 then run.caught = true end
	end
	for _, m in run.members do
		if m ~= plr and escaping[m] and escaping[m].crew == run then CrewR:FireClient(m, kind, table.unpack(args, 1, n)) end
	end
end)
task.spawn(function() -- the sign and its prompt over Camp 1's cart, and (directive v13) over the Kiln Camp's parked cart
	local body
	for _ = 1, 180 do
		body = crew.body()
		if body then break end
		task.wait(1)
	end
	if not body or body.Parent:FindFirstChild("CrewAnchor") then return end
	crew.signs = {}
	local function sign(over, parent, name, pre)
	local a = Instance.new("Part")
	a.Name, a.Size, a.Transparency, a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch = name, Vector3.new(1, 1, 1), 1, true, false, false, false
	a.CFrame = over.CFrame * CFrame.new(0, 5.4, 0) -- above the cart's own Ride up card; 5.4 (was 7): from beside the cart the sign was cut by the top of the screen (Gemini full1121c)
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Size, bb.MaxDistance, bb.LightInfluence, bb.StudsOffset = "CrewSign", UDim2.fromScale(5.6, 1.05), 40, 0, Vector3.new(0, 1.9, 0) -- lifted over its own V prompt card, which sat on the middle of the sign (2026-11-19) -- MaxDistance 40 (was 70): from the deposits round camp it hung cut off at the top edge (Orchestrator tour 3)
	local t = Instance.new("TextLabel")
	t.Name, t.Size, t.BackgroundColor3, t.BackgroundTransparency, t.TextScaled, t.Font = "Line", UDim2.fromScale(1, 1), Color3.fromRGB(36, 17, 56), 0.2, true, Enum.Font.FredokaOne
	t.TextColor3, t.Text = Color3.fromRGB(255, 214, 107), pre .. "V  CREW RIDE"
	local st = Instance.new("UIStroke") -- the minimalist single pill: dark plum, a thin gold rim
	st.ApplyStrokeMode, st.Color, st.Thickness, st.Transparency = Enum.ApplyStrokeMode.Border, Color3.fromRGB(232, 186, 96), 1.5, 0.2
	st.Parent = t
	table.insert(crew.signs, { line = t, pre = pre })
	local uc = Instance.new("UICorner")
	uc.CornerRadius = UDim.new(0.5, 0)
	uc.Parent = t
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0.05, 0), UDim.new(0.05, 0), UDim.new(0.18, 0), UDim.new(0.18, 0)
	pad.Parent = t
	t.Parent = bb
	bb.Parent = a
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.KeyboardKeyCode, pr.GamepadKeyCode = "Crew ride", "Board together", Enum.KeyCode.V, Enum.KeyCode.ButtonY
	pr.MaxActivationDistance, pr.RequiresLineOfSight, pr.HoldDuration, pr.Style = 12, false, 0, Enum.ProximityPromptStyle.Custom
	pr:SetAttribute("CrewRide", true)
	pr.Parent = a
	a.Parent = parent
	end
	sign(body, body.Parent, "CrewAnchor", "")
	-- the Kiln Camp's cart (ClayCaves "KilnCartBody"): pressing V there boards the same crew, carried to Camp 1's cart, which
	-- is where every escape starts (the Clay hall has no tunnel of its own yet)
	for _ = 1, 60 do
		local kb = workspace.Caves:FindFirstChild("KilnCartBody", true)
		if kb then sign(kb, kb.Parent, "CrewAnchor2", "TO CAMP 1 \u{00B7} ") break end
		task.wait(1)
	end
	-- directive v14 phase 4: the deeper camps (Cave v2 layers 3 and 4) park a "CampCartBody"; each gets the same sign and V prompt
	local function deep(d)
		if d.Name == "CampCartBody" and d:IsA("BasePart") and d.Parent and not d.Parent:FindFirstChild("CrewAnchorDeep") then sign(d, d.Parent, "CrewAnchorDeep", "TO CAMP 1 \u{00B7} ") end
	end
	for _, d in workspace:GetDescendants() do deep(d) end
	workspace.DescendantAdded:Connect(function(d) if d.Name == "CampCartBody" then task.defer(deep, d) end end)
end)
task.spawn(function() -- v15: the Deep Chronicle in town (HubBuilder's monolith, Shared.TownChronicle writes its face): the miners in this server,
	-- deepest camp first (2 = the Kiln Camp, 1 = Camp 1), then bosses beaten, then escapes; names cut to letters, digits and spaces
	local HS = game:GetService("HttpService")
	while true do
		task.wait(6)
		local m = workspace:FindFirstChild("Hub") and workspace.Hub:FindFirstChild("Chronicle")
		if m then
			local rows = {}
			for plr, s in data do
				if plr.Parent and type(s) == "table" and type(s.tips) == "table" then
					local deep = s.tips.clay and 2 or ((s.tips.banked or s.tips.gate1 or (s.escapes or 0) > 0) and 1 or 0)
					local name = string.sub(string.upper((string.gsub(plr.DisplayName, "[^%w_ ]", ""))), 1, 14)
					table.insert(rows, { u = plr.UserId, n = name ~= "" and name or "MINER", d = deep, e = math.floor(s.escapes or 0), b = (s.tips.gate1 and 1 or 0) + (s.tips.gate2 and 1 or 0) })
				end
			end
			table.sort(rows, function(a, b)
				if a.d ~= b.d then return a.d > b.d end
				if a.b ~= b.b then return a.b > b.b end
				if a.e ~= b.e then return a.e > b.e end
				return a.u < b.u
			end)
			while #rows > 40 do table.remove(rows) end -- the stone shows the first six; everyone's own line is in the list for their next mark (Codex)
			local j = HS:JSONEncode(rows)
			if m:GetAttribute("Rows") ~= j then m:SetAttribute("Rows", j) end
		end
	end
end)
if IS_STUDIO then -- DevCrewBot: this player rides as a passenger; the server plays a driver that leans, meets rocks and beads and arrives
	task.spawn(function()
		while true do
			task.wait(1)
			for _, plr in Players:GetPlayers() do
				local bot = plr:GetAttribute("DevCrewBot") -- true or "stoker": seat 2 of a crew of two; "lookout": seat 2 of three
				if bot and data[plr] and not escaping[plr] and not riding[plr] and plr:GetAttribute("InCave") then
					plr:SetAttribute("DevCrewBot", nil)
					local jobs = C.CREW.jobs[bot == "lookout" and 3 or 2]
					local run = { members = { plr }, host = "bot", sec = 0, n = 0, seed = 4242, t0 = workspace:GetServerTimeNow(), jobs = jobs, seatOf = { [plr] = 2 }, last = {}, heat = 0, heatAt = os.clock(), hits = 0 }
					local e = { t0 = os.clock(), crew = run, deep = deepOf(plr) }
					escaping[plr] = e
					crew.gloom(run)
					local body = crew.body()
					if body then standIn(plr, body.CFrame * CFrame.new(0, -1.65, 0), 2) end
					FxR:FireClient(plr, "escape", 4242, { host = false, seat = 2, riders = { plr.UserId }, job = jobs[2], seed = 4242, t0 = run.t0, stoker = true, lookout = bot == "lookout", flare = jobs[2] == "stoker" })
					task.spawn(function()
						task.wait(3.2)
						local dist, id, nextRock, t0 = 0, 0, 1.5, os.clock()
						local open = {}
						while escaping[plr] == e and dist < C.ESCAPE.dist and run.host == "bot" do
							local dt = task.wait(0.1)
							if plr:GetAttribute("DevCrewPromote") then -- the server's driver "leaves": this player drives on
								plr:SetAttribute("DevCrewPromote", nil)
								run.host = plr
								run.jobs = table.clone(run.jobs)
								run.jobs[1], run.jobs[2] = nil, "driver"
								crew.reseat(run, 0)
								break
							end
							local t = os.clock() - t0
							dist += 32 * dt
							CrewR:FireClient(plr, "s", dist, 32, math.sin(t * 0.8), run.gap or 1)
							if dist > 520 and not run.bot1 then -- two crew moments, as a driver's cart would call them
								run.bot1 = true
								crew.moment(run, "left")
							elseif dist > 840 and not run.bot2 then
								run.bot2 = true
								crew.moment(run, "duck")
							end
							if t >= nextRock and dist < C.ESCAPE.dist - 80 then
								nextRock = t + 1.6
								id += 1
								CrewR:FireClient(plr, "r", id % 3 + 1, dist + 58, true)
								open[#open + 1] = { id, dist + 58, false }
								if id % 3 == 0 then
									id += 1
									CrewR:FireClient(plr, "o", 2, dist + 70)
									open[#open + 1] = { id, dist + 70, true }
								end
							end
							for i = #open, 1, -1 do
								if open[i][2] - dist < 0.8 then
									CrewR:FireClient(plr, "p", open[i][1], open[i][3]) -- rocks are dodged, beads are taken
									table.remove(open, i)
								end
							end
						end
						if escaping[plr] == e and run.host == "bot" then
							e.crewDone, e.mult, e.seat, e.n = true, C.CREW.mult[2], 2, 2
							task.wait(0.5)
							finishEscape(plr, { dodges = 4, boosts = 2 })
						end
					end)
				end
			end
		end
	end)
end
SurfaceR.OnServerEvent:Connect(function(plr, dir, report) -- the rail lift button: "down" into your mine, otherwise up to camp
	local s = data[plr]
	local hrp = hrpOf(plr)
	if dir == "arrived" then -- the ride down (or the burst out of the shaft) has ended on this client
		local r = riding[plr]
		if r and r.down and os.clock() - r.down < 1.2 then return end -- too early: the cut to the cave has not happened yet (Codex review)
		endRide(plr)
		return
	end
	if dir == "escaped" then
		finishEscape(plr, report)
		return
	end
	if dir == "drown" then -- out of air in the grotto lake: lose a share of the unbanked ore, wake at Camp 1
		if not s or not hrp or not caveLanding or not plr:GetAttribute("InCave") or riding[plr] or escaping[plr] then return end
		local CaveSwim = require(RS.Shared:WaitForChild("CaveSwim"))
		local top = CaveSwim.waterTop(hrp.Position + Vector3.new(0, 1.5, 0)) -- the cave pools are terrain water since 2026-11-27
		if not top or hrp.Position.Y > top + 1 then return end -- not in the water
		if not s.underSince or os.clock() - s.underSince < C.SWIM.air * 0.8 then return end -- the server saw the head under long enough (Codex 2026-11-27: a client could drown at once to teleport)
		local lost = loseShare(s, C.SWIM.loss)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = caveLanding.CFrame + Vector3.new(0, 3, 0)
		FxR:FireClient(plr, "drowned", lost)
		A.event(s, "Drowned", lost)
		sendState(s)
		return
	end
	if riding[plr] or escaping[plr] then return end
	if s and dir == "down" then
		enterMine(s, report == 2 and s.tips.gate1 == true and s.tips.clay == true) -- Camp 2 only for a player who has been there (Shared.CampChoice asks)
		return
	end
	if s and plr:GetAttribute("InCave") and caveLanding then -- the ride up is the minecart escape
		startEscape(s)
		return
	end
	if s and hrp then
		hrp.CFrame = spawnCFrame()
		plr:SetAttribute("InMine", false)
		plr:SetAttribute("InCave", false)
		FxR:FireClient(plr, "lift", false)
		sendState(s) -- the bag pill switches back from the cave's unbanked count
	end
end)

game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr) -- Camp 1's parked cart: Ride up
	local s = data[plr]
	if s and prompt:GetAttribute("RideUp") and plr:GetAttribute("InCave") and not riding[plr] and not escaping[plr] and not crew.of(plr) then startEscape(s) end
	if s and prompt:GetAttribute("CrewRide") and nearPrompt(plr, prompt) then crew.board(plr) end
end)
if game:GetService("RunService"):IsStudio() then -- Studio test hook (spike/coop2_server.luau, directive v14): player attribute DevBoard boards the crew cart as the V prompt does
	local function watchBoard(p) p:GetAttributeChangedSignal("DevBoard"):Connect(function() if p:GetAttribute("DevBoard") then crew.board(p) end end) end
	for _, p in Players:GetPlayers() do watchBoard(p) end
	Players.PlayerAdded:Connect(watchBoard)
end
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr) -- a cave egg nest: one free egg, once an hour per nest
	if not prompt:GetAttribute("CaveNest") then return end
	local s = data[plr]
	local egg = prompt.Parent
	if not s or not plr:GetAttribute("InCave") or not nearPrompt(plr, prompt) then return end
	local key = "nest" .. tostring(prompt:GetAttribute("CoolId"))
	if coolLeft(s, key) > 0 then
		FxR:FireClient(plr, "nestEmpty", math.ceil(coolLeft(s, key) / 60))
		return
	end
	coolSet(s, key, C.DEPOSIT.nests.regrow)
	s.eggs += 1
	A.event(s, "NestEgg")
	FxR:FireClient(plr, "egg", s.eggs)
	FxR:FireClient(plr, "nestEgg", egg, C.DEPOSIT.nests.regrow)
	sendState(s)
end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr) -- the Egg Altar: pay coins, roll an egg, it hatches
	if not prompt:GetAttribute("EggAltar") then return end
	local s = data[plr]
	if not s or not plr:GetAttribute("InCave") or os.clock() < (s.altarCool or 0) or not nearPrompt(plr, prompt) then return end
	local AL = C.ALTAR
	if s.gold < AL.cost then
		FxR:FireClient(plr, "altarPoor", AL.cost - s.gold)
		return
	end
	s.altarCool = os.clock() + 4
	s.gold -= AL.cost
	s.altarOwed = AL.cost
	A.spend(s, "Coins", AL.cost, s.gold, "EggAltar")
	s.altarPity = (s.altarPity or 0) + 1
	local pick = #AL.eggs
	if s.altarPity < AL.pity then -- the shown odds; the last egg is guaranteed by the pity roll
		local x, acc = s.rng:NextNumber() * 100, 0
		for i, e in AL.eggs do
			acc += e[2]
			if x < acc then pick = i break end
		end
	end
	if pick == #AL.eggs then s.altarPity = 0 end
	A.event(s, "AltarRoll_" .. AL.eggs[pick][1])
	FxR:FireClient(plr, "altarRoll", pick, prompt.Parent)
	sendState(s)
	task.delay(1.6, function()
		if data[plr] == s then
			s.altarOwed = nil
			hatchFrom(s, AL.eggs[pick][3])
			sendState(s)
		end
	end)
end)
do -- selling at Bolt (playtest 2, board PT2_Sell): the player picks stacks from the ore bank; the server checks each and pays
	local SellPickR = remote("SellPick")
	local spots = {}
	for _, d in hub:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Station") == "sell" then table.insert(spots, d) end
	end
	local function orePrice(s, key) -- the same formula the client shows: layer value x 3 per layer x the held pickaxe
		local L, i = string.match(key, "^(%d+)%.(%d+)$")
		L, i = tonumber(L), tonumber(i)
		local o = L and C.LAYERS[L] and C.LAYERS[L][4][i]
		if not o then return nil end
		return math.max(1, math.floor(o[4] * C.layerValueMult(L) * C.pickValue(s.equip, s.lv[tostring(s.equip)]) + 0.5))
	end
	SellPickR.OnServerEvent:Connect(function(plr, list)
		local s = data[plr]
		local hrp = hrpOf(plr)
		if not s or not hrp or typeof(list) ~= "table" or plr:GetAttribute("InCave") or os.clock() < (s.sellCool or 0) then return end
		s.sellCool = os.clock() + 0.5
		local near = false
		for _, p in spots do if (p.Position - hrp.Position).Magnitude < 26 then near = true end end
		if not near then return end -- only at Bolt or the sell stall
		local gold, moved, kinds = 0, {}, 0
		for k, n in list do
			kinds += 1
			if kinds > 40 then break end
			if typeof(k) == "string" and #k <= 8 and typeof(n) == "number" and n == n and n >= 1 then
				local have = s.ores[k] or 0
				local take = math.min(math.floor(n), have)
				local p = take > 0 and orePrice(s, k)
				if p then
					s.ores[k] = have - take > 0 and have - take or nil
					moved[k] = take
					gold += take * p
				end
			end
		end
		if gold <= 0 then return end
		s.gold += gold
		A.earn(s, "Coins", gold, s.gold, "SellAtBolt")
		quest(s, "sell")
		quest(s, "coins", gold)
		FxR:FireClient(plr, "soldPick", gold, moved)
		sendState(s)
	end)
end
do -- kill floor at the chasm bottom (playtest 2): a fall ends the dive like passing out in the lake (a quarter of the unbanked ore)
	local caves = workspace:FindFirstChild("Caves")
	for _, kf in caves and caves:GetDescendants() or {} do
		if kf:IsA("BasePart") and kf:GetAttribute("KillFloor") then
			kf.Touched:Connect(function(hit)
				local plr = hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
				local s = plr and data[plr]
				local hrp = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if not s or not hrp or not caveLanding or riding[plr] or escaping[plr] or os.clock() < (s.fellAt or 0) then return end
				s.fellAt = os.clock() + 3
				local lost = loseShare(s, C.SWIM.loss)
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.CFrame = caveLanding.CFrame + Vector3.new(0, 3, 0)
				FxR:FireClient(plr, "drowned", lost, "fell")
				A.event(s, "FellDeep", lost)
				sendState(s)
			end)
		end
	end
end
if caveLanding then -- a fall out of the cave world (the tour once ended a zipline ride 120 studs under Camp 1 and woke in town,
	-- 2026-11-19): anyone in the caves who drops 30 studs under the lowest cave part is put back at the nearest camp landing, nothing lost
	task.spawn(function()
		local low = math.huge
		for _, d in workspace.Caves:GetDescendants() do
			if d:IsA("BasePart") and d.CanCollide then low = math.min(low, d.Position.Y - d.Size.Y / 2) end
		end
		if low == math.huge then return end
		local function flat(v) return Vector3.new(v.X, 0, v.Z) end
		while true do
			task.wait(0.5)
			for _, plr in Players:GetPlayers() do
				local hrp = hrpOf(plr)
				if hrp and plr:GetAttribute("InCave") and not riding[plr] and not escaping[plr] and hrp.Position.Y < low - 30 then
					local best, l2 = caveLanding, workspace.Caves:FindFirstChild("ClayLanding", true)
					if l2 and (flat(l2.Position) - flat(hrp.Position)).Magnitude < (flat(caveLanding.Position) - flat(hrp.Position)).Magnitude then best = l2 end
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = best.CFrame + Vector3.new(0, 3, 0)
				end
			end
		end
	end)
end
Players.PlayerRemoving:Connect(function(plr)
	crew.drop(plr)
	riding[plr], escaping[plr] = nil, nil
end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr) -- the secret ledge under the chasm bridge: gems, once ever
	if not prompt:GetAttribute("SecretLedge") then return end
	local s, hrp = data[plr], hrpOf(plr)
	if not s or not hrp or (hrp.Position - prompt.Parent.WorldPosition).Magnitude > 14 then return end
	if s.tips.secret1 then
		FxR:FireClient(plr, "secret", 0)
		return
	end
	s.tips.secret1 = true
	s.gems += C.SECRET_GEMS
	A.earn(s, "Gems", C.SECRET_GEMS, s.gems, "SecretLedge")
	A.event(s, "SecretLedge")
	FxR:FireClient(plr, "secret", C.SECRET_GEMS)
	sendState(s)
end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr) -- a hidden cave shrine: coins and gems, once an hour each
	if not prompt:GetAttribute("CaveShrine") then return end
	local s = data[plr]
	local chest = prompt.Parent
	if not s or not plr:GetAttribute("InCave") or not nearPrompt(plr, prompt) then return end
	local key = "shrine" .. tostring(prompt:GetAttribute("CoolId"))
	if coolLeft(s, key) > 0 then
		FxR:FireClient(plr, "shrineEmpty", math.ceil(coolLeft(s, key) / 60))
		return
	end
	local SH = C.DEPOSIT.shrines
	coolSet(s, key, SH.regrow)
	local L = chest:GetAttribute("Layer") or 1
	local gold = SH.gold * C.layerValueMult(L)
	s.gold += gold
	s.gems += SH.gems
	A.earn(s, "Coins", gold, s.gold, "CaveShrine")
	A.earn(s, "Gems", SH.gems, s.gems, "CaveShrine")
	FxR:FireClient(plr, "chest", chest, gold, C.LAYERS[L][1])
	FxR:FireClient(plr, "shrineGems", SH.gems)
	sendState(s)
end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr) -- a lost Lamplighter lantern at a cave shrine: each one once, ever
	local i = prompt:GetAttribute("CaveLantern")
	local s = data[plr]
	if type(i) ~= "number" or not s or not plr:GetAttribute("InCave") then return end
	local hrp = hrpOf(plr)
	if not hrp or (hrp.Position - prompt.Parent.Position).Magnitude > prompt.MaxActivationDistance + 6 then return end
	local key = tostring(i)
	if s.lanterns[key] then
		FxR:FireClient(plr, "lanternHave")
		return
	end
	s.lanterns[key] = true
	local n = 0
	for _ in s.lanterns do n += 1 end
	s.gems += C.LANTERN.gems
	A.earn(s, "Gems", C.LANTERN.gems, s.gems, "LostLantern")
	A.event(s, "LostLantern_" .. key)
	FxR:FireClient(plr, "lantern", i, n, C.LANTERN.gems)
	sendState(s)
end)
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, plr) -- Moss, Wick's lost apprentice (Cave v2): finding him pays once, ever
	if prompt:GetAttribute("FindMoss") ~= true then return end
	local s = data[plr]
	if not s or not plr:GetAttribute("InCave") or not nearPrompt(plr, prompt) then return end
	if s.found.moss then
		FxR:FireClient(plr, "toast", "MOSS: THE ROPE'S THERE. GO ON!")
		return
	end
	s.found.moss = true
	s.gems += C.LANTERN.gems
	A.earn(s, "Gems", C.LANTERN.gems, s.gems, "FoundMoss")
	A.event(s, "FoundMoss")
	FxR:FireClient(plr, "toast", "YOU FOUND MOSS!  +" .. C.LANTERN.gems .. " GEMS")
	sendState(s)
end)
local Gloom = require(game:GetService("ServerScriptService"):WaitForChild("Gloom")) -- gloomlings, HP, the catch, flares (phase 6)
Shop.init({ data = data, fx = FxR, sendState = sendState })
require(game:GetService("ServerScriptService"):WaitForChild("Boss")).init({ data = data, fx = FxR, sendState = sendState, hrpOf = hrpOf, analytics = A, strikes = C.DEPOSIT.strikes,
	hurt = function(plr, n) return Gloom.hurt(plr, n) end, heal = function(plr) Gloom.heal(plr) end,
	busy = function(plr) return riding[plr] ~= nil or escaping[plr] ~= nil end, coolLeft = coolLeft, coolSet = coolSet, nearPrompt = nearPrompt, quest = quest })
local CaveEvents = require(game:GetService("ServerScriptService"):WaitForChild("CaveEvents")) -- Roots Stirring and spore storms
CaveEvents.init({ data = data, fx = FxR, hrpOf = hrpOf, analytics = A, landing = function() return caveLanding end,
	busy = function(plr) return riding[plr] ~= nil or escaping[plr] ~= nil end,
	finish = function(s) if s.mg then s.mg.deadline = 0 end end }) -- the main loop pays an expired minigame on its next pass
require(game:GetService("ServerScriptService"):WaitForChild("ClayCaves")).init({ data = data, fx = FxR, hrpOf = hrpOf, analytics = A, sendState = sendState, remote = remote,
	busy = function(plr) return riding[plr] ~= nil or escaping[plr] ~= nil end, coolLeft = coolLeft, coolSet = coolSet, nearPrompt = nearPrompt, quest = quest,
	hold = function(plr, secs) -- the glass lift and the tunnel cart: the character waits anchored, as on the minecart ride
		local hrp = hrpOf(plr)
		if not hrp or riding[plr] then return end
		local trip = {}
		riding[plr] = trip
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.Anchored = true
		task.delay(secs, function() endRide(plr, trip) end)
	end })
require(game:GetService("ServerScriptService"):WaitForChild("BoonShrine")).init({ data = data, fx = FxR, remote = remote, nearPrompt = nearPrompt, analytics = A,
	busy = function(plr) return riding[plr] ~= nil or escaping[plr] ~= nil end, apply = function(plr, kind) return Gloom.boon(plr, kind) end })
require(game:GetService("ServerScriptService"):WaitForChild("PingRelay")).init({ fx = FxR, remote = remote, hrpOf = hrpOf, torch = function(plr, secs) Gloom.slow(plr, secs) end }) -- co-op callouts (Shared.Ping)
SoulTree.init({ data = data, fx = FxR, sendState = sendState, remote = remote, coolLeft = coolLeft, coolSet = coolSet, nearPrompt = nearPrompt, analytics = A })
Gloom.init({ data = data, hrpOf = hrpOf, fx = FxR, sendState = sendState, lose = loseShare, analytics = A, coolLeft = coolLeft, coolSet = coolSet, perks = function(s) return PetJobs.perks(crewOf(s)) end,
	soul = SoulTree.rank, soulEarn = SoulTree.earn,
	-- gloomlings leave you alone on a ride, in an ore minigame (hands and eyes are busy) and for 2.5 s after it (Gemini loop review, 2026-11-10)
	busy = function(plr) local s = data[plr] return riding[plr] ~= nil or escaping[plr] ~= nil or (s ~= nil and (s.mg ~= nil or os.clock() < (s.mgSafe or 0))) end })
require(game:GetService("ServerScriptService"):WaitForChild("Travel")).init({ data = data, fx = FxR, hrpOf = hrpOf, remote = remote, coolLeft = coolLeft, coolSet = coolSet, nearPrompt = nearPrompt, analytics = A,
	busy = function(plr) return riding[plr] ~= nil or escaping[plr] ~= nil end,
	landings = function() local c = workspace:FindFirstChild("Caves") local l2 = c and c:FindFirstChild("ClayLanding", true) return { caveLanding, l2 } end })
Retention.init({ data = data, fx = FxR, remote = remote, sendState = sendState, hrpOf = hrpOf, analytics = A, nearPrompt = nearPrompt,
	flares = function(plr, n) Gloom.addFlares(plr, n) end, slowTorch = function(plr, secs) Gloom.slow(plr, secs) end })

enterMine = function(s, camp2)
	local hrp = hrpOf(s.player)
	if not hrp or riding[s.player] or s.player:GetAttribute("InMine") or s.player:GetAttribute("InCave") then return end
	if caveLanding then -- the minecart ride (feedback batch phase 4): stand in the town cart, the client films the ride, and at the
		-- cut (2.15 s into the first ride, 1.25 s into the short repeat ride) the character moves to the Camp 1 landing
		local plr = s.player
		local full = not s.tips.ride or plr:GetAttribute("DevFullRide") == true -- test hook: always the full first ride
		s.tips.ride = true
		local trip = { down = os.clock() }
		riding[plr] = trip
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.Anchored = true
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if HUB_CART then hrp.CFrame = HUB_CART:GetPivot() * CFrame.new(0, 1.05 + hrp.Size.Y / 2 + (hum and hum.HipHeight or 2), 0.3) end
		FxR:FireClient(plr, "ride", full, camp2 and workspace.Caves:FindFirstChild("ClayLanding", true) ~= nil)
		A.step(s, "RodeDown")
		task.delay(full and 2.15 or 1.25, function()
			local h = hrpOf(plr)
			if not h or not data[plr] or riding[plr] ~= trip then
				if riding[plr] == trip then riding[plr] = nil end
				return
			end
			local land2 = camp2 and workspace.Caves:FindFirstChild("ClayLanding", true) -- the ride ends at the Kiln Camp
			h.CFrame = (land2 or caveLanding).CFrame + Vector3.new(0, 3, 0)
			plr:SetAttribute("InCave", true)
			sendState(s) -- the bag pill turns into the unbanked ore count in the caves
		end)
		task.delay(14, function() endRide(plr, trip) end) -- a client that never reports back still gets its legs back
		return
	end
	s.pr = -99 -- render the landing now
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = landingCFrame(s)
	s.player:SetAttribute("InMine", true)
	FxR:FireClient(s.player, "lift", true)
end

-- Cave ore deposits (stage 4, refs ORE-01/02, EXT-01/02, board artboard CaveUI). Deposits are shared, loot is per player:
-- each player extracts each deposit once. Its prompt starts a minigame; the server keeps the clock, the gold arc and the
-- crack sequence, grades the result and pays ore from the deposit's own attributes into the unbanked bag (no bag limit).
local ExtractR = remote("Extract")
local TIP_NAMES = { camp = true, torch = true, ore = true, fear = true, strike = true, rush = true, eggTip = true }
remote("Tip").OnServerEvent:Connect(function(plr, name) -- the client marks a tip as seen; only known names, saved with the profile
	local s = data[plr]
	if s and type(name) == "string" and TIP_NAMES[name] and not s.tips[name] then
		s.tips[name] = true
		save(s)
	end
end)
local D = C.DEPOSIT
local function finishMinigame(s)
	local mg = s.mg
	if not mg then return end
	s.mg = nil
	s.mgSafe = os.clock() + 2.5
	if mg.boss then return mg.boss(s, mg) end -- a Root Warden knot (ServerScriptService.Boss), not ore
	local count, grade
	if mg.kind == "strike" then
		count, grade = math.max(mg.swings, 1) * D.chunks + mg.perfects * D.bonus + math.min(mg.weak or 0, mg.swings) * D.chunks, mg.perfects -- swings made (a timed-out game is not a full one); weak points add a chunk each
	else
		for _, g in D.grades do
			if (mg.slips or math.huge) <= g[2] then
				count, grade = math.max(1, math.floor(D.rushChunks * g[3] + 0.5)), g[1]
				break
			end
		end
	end
	local L, idx = mg.dep:GetAttribute("Layer"), mg.dep:GetAttribute("Ore")
	local o = C.LAYERS[L][4][idx]
	if idx == 3 and mg.dep.PrimaryPart then pcall(function() require(game:GetService("ServerScriptService").PingRelay).auto(s.player, mg.dep.PrimaryPart.Position) end) end -- a rare vein calls itself out to the crew (directive v13)
	local v = math.floor(o[4] * C.layerValueMult(L) * C.pickValue(s.equip, s.lv[tostring(s.equip)]) * Retention.valueMult(s.player) * CaveEvents.riftMult(mg.dep:GetPivot().Position) + 0.5) -- worth more with a friend in the server (the Lantern Tether) and in the Clay Caves during a Crystal Rift
	local job = PetJobs.perks(crewOf(s)) -- Kobold +1 ore, Goldbristle +1 on rare, Ninering doubles every 9th deposit
	count += job.ore + (idx == 3 and job.rareOre or 0)
	local flawless = (mg.kind == "strike" and mg.perfects >= D.strikes) or (mg.kind ~= "strike" and grade == D.grades[1][1])
	count = math.floor(count * CaveEvents.sporeMult(flawless) + 0.5) -- a spore storm: flawless extractions pay half as much again
	if mg.coop then -- a friend is working this deposit too: x1.5 ore for you both
		count = math.floor(count * D.coop.mult + 0.5)
		FxR:FireClient(s.player, "coopBonus", D.coop.mult)
	end
	local gilded = mg.dep:GetAttribute("Gilded") == true
	if gilded then count = math.floor(count * D.gilded.mult) end -- a gilded vein pays double
	local nowC = os.clock()
	if (s.caveFrenzy or 0) > nowC then count = math.floor(count * D.frenzy.mult + 0.5) end
	s.recent = s.recent or {}
	table.insert(s.recent, nowC)
	while #s.recent > 0 and nowC - s.recent[1] > D.frenzy.window do table.remove(s.recent, 1) end
	if #s.recent >= D.frenzy.deposits and (s.caveFrenzy or 0) <= nowC then -- three deposits in a minute: FRENZY
		s.caveFrenzy, s.recent = nowC + D.frenzy.time, {}
		FxR:FireClient(s.player, "caveFrenzy", D.frenzy.time)
	end
	if L >= C.DEEP_RUN.minLayer then -- the deep-run streak: each deposit below layer 1 without banking counts; its step multiplies the ore
		if game:GetService("RunService"):IsStudio() and s.player:GetAttribute("DevDeepRun") then s.deepRun = s.player:GetAttribute("DevDeepRun") s.player:SetAttribute("DevDeepRun", nil) end -- spike/deep_test.py
		s.deepRun = (s.deepRun or 0) + 1
		local m = C.deepRunMult(s.deepRun)
		if m > 1 then count = math.floor(count * m + 0.5) end
		s.player:SetAttribute("DeepStreak", m > 1 and m or nil)
	end
	s.deposits = (s.deposits or 0) + 1
	if job.ninth and s.deposits % 9 == 0 then count *= 2 end
	s.bag += count
	s.bagV += count * v
	if (s.deepRun or 0) > 0 then s.player:SetAttribute("DeepRisk", (C.deepRunMult(s.deepRun) >= 1.25 and s.bag >= cap(s) * 0.8) or nil) end -- a rich deep run with a nearly full bag: Shared.DeepRun warns once
	local key = L .. "." .. idx
	s.bagOres[key] = (s.bagOres[key] or 0) + count
	if idx == 3 and not s.codex.ore[key] then -- the first ever find of a layer's rarest ore: the escalation reveal (Shared.OreReveal), once
		if not s.codex.seen[key] then
			s.codex.seen[key] = true -- saved with the Codex (Codex review: a session flag replayed it after a rejoin)
			local lay = C.LAYERS[L]
			FxR:FireClient(s.player, "oreReveal", lay[1], lay[4][3][1], lay[4][3][2], (L >= 7 and "SECRET") or (L >= 5 and "MYTHIC") or "RARE")
		end
	end
	if flawless and C.VEIN then -- a vein chain: same-ore deposits close by pop with it (vault Briefs/Cave Mining Loops)
		local here, popped = mg.dep:GetPivot().Position, {}
		for _, d in mg.dep.Parent:GetChildren() do
			if #popped >= C.VEIN.max then break end
			if d ~= mg.dep and d:GetAttribute("Layer") == L and d:GetAttribute("Ore") == idx and not (s.claimed[d] and os.clock() < s.claimed[d])
				and (d:GetPivot().Position - here).Magnitude <= C.VEIN.radius then
				s.claimed[d] = os.clock() + D.regrow
				table.insert(popped, d)
			end
		end
		if #popped > 0 then
			local more = #popped * C.VEIN.chunks
			s.bag += more
			s.bagV += more * v
			s.bagOres[key] = (s.bagOres[key] or 0) + more
			task.delay(1.1, function() FxR:FireClient(s.player, "veinChain", popped, more, o[2]) end) -- after the ore card lands
		end
	end
	if C.CHARMS_ON and s.charms.courier and s.bag >= cap(s) then -- the Ore Courier charm: a full bag goes to the bank for a fee
		task.delay(1.5, function() -- after the ore card
			if data[s.player] ~= s or s.bag < cap(s) then return end
			local lost = loseShare(s, C.COURIER_FEE)
			FxR:FireClient(s.player, "courier", lost)
			sell(s)
			sendState(s)
		end)
	end
	s.claimed[mg.dep] = os.clock() + D.regrow -- grows back for this player after D.regrow seconds
	quest(s, "extract")
	if grade == D.strikes or grade == D.grades[1][1] then quest(s, "perfect") end
	local gems = (idx == 3 and C.GEMS.rare or 0) + ((grade == D.strikes or grade == D.grades[1][1]) and C.GEMS.perfect or 0) + (gilded and D.gilded.gems or 0)
	s.gems += gems
	A.earn(s, "Gems", gems, s.gems, idx == 3 and "RareDeposit" or "PerfectGrade")
	A.event(s, "DepositGrade_" .. tostring(grade))
	A.step(s, "FirstDeposit")
	FxR:FireClient(s.player, "mgEnd", mg.dep, o[1], count, count * v, o[2], grade, gems)
	sendState(s)
end
local caveDeposits = caveLanding and workspace.Caves:FindFirstChild("Deposits")
if caveDeposits then -- directive v13 FTUE (ftue01): four sparkling Rootflint veins just inside Camp 1's warm ring, so a new player
	-- can forge the Stone Pickaxe (4 Rootflint) within the first minute without searching the dark. Copies of a real Rootflint
	-- deposit, so they mine, pay and come back like any other.
	local tmpl
	for _, d in caveDeposits:GetChildren() do
		if d:GetAttribute("Layer") == 1 and d:GetAttribute("Ore") == 1 and d.PrimaryPart then tmpl = d break end
	end
	if tmpl then
		local rp = RaycastParams.new()
		rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { caveDeposits }
		local cf0, size0 = tmpl:GetBoundingBox()
		local lift = tmpl:GetPivot().Position.Y - (cf0.Position.Y - size0.Y / 2) -- the pivot's height over the deposit's foot
		local made = 0
		for _, deg in { 25, 70, 295, 340, 115, 250 } do
			if made >= 4 then break end
			local a = math.rad(deg)
			local at = C.CAVE_ORIGIN + Vector3.new(math.cos(a), 0, math.sin(a)) * (C.CAMP_RING * 0.78)
			local hit = workspace:Raycast(at + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), rp)
			if hit and math.abs(hit.Position.Y - C.CAVE_ORIGIN.Y) < 6 then
				local d = tmpl:Clone()
				d:SetAttribute("Starter", true)
				d:PivotTo(CFrame.lookAt(hit.Position + Vector3.new(0, lift, 0), Vector3.new(C.CAVE_ORIGIN.X, hit.Position.Y + lift, C.CAVE_ORIGIN.Z)) * CFrame.Angles(0, math.pi, 0))
				local sp = Instance.new("ParticleEmitter") -- a sparkle so the eye finds it from the fire
				sp.Texture, sp.LightEmission, sp.Rate, sp.Lifetime, sp.Speed = "rbxasset://textures/particles/sparkles_main.dds", 1, 4, NumberRange.new(0.6, 1.1), NumberRange.new(0.5, 1.2)
				sp.Size, sp.Color = NumberSequence.new(0.35, 0), ColorSequence.new(Color3.fromRGB(255, 226, 160))
				sp.Parent = d.PrimaryPart
				d.Parent = caveDeposits
				made += 1
			end
		end
		caveDeposits:SetAttribute("Starters", made)
	end
end
if caveDeposits then -- Town and Mine Map Overhaul 2026-11-27: every deposit stands on rock, and nothing hangs in a zip line's path
	local GS = require(game:GetService("ServerScriptService"):WaitForChild("GroundSnap"))
	local lateT = os.clock()
	local lap, laps = os.clock(), {} -- per-pass seconds for the [Startup] line
	local function mark(name) table.insert(laps, string.format("%s %.2f", name, os.clock() - lap)) lap = os.clock() end
	local moved, pruned = GS.snap(workspace.Caves)
	local cleared = GS.clearZips(workspace.Caves, 11) -- tour 1127n 3:48: at 8 a purple crystal still filled the left edge of the ride
	print(string.format("[GroundSnap] deposits moved %d, pruned %d; zip path props cleared %d", moved, pruned, cleared))
	mark("snap+zips")
	local okW, errW = pcall(GS.wayfinding, workspace.Caves, C) -- lanterns on the main route, fork signposts
	if not okW then warn("[GroundSnap] wayfinding: " .. tostring(errW)) end
	local okK, errK = pcall(function() require(game:GetService("ServerScriptService"):WaitForChild("CaveKit")).dress(workspace.Caves, C) end) -- 2026-11-28: timber frames, talus, the Warden's ribs, the Camp 1 hearth
	if not okK then warn("[CaveKit] " .. tostring(errK)) end
	mark("wayfinding+kit")
	local okB, nB = pcall(GS.cullBuried, workspace.Caves) -- last: every builder has placed its pieces
	print("[GroundSnap] buried pieces cut " .. tostring(nB))
	mark("cull")
	pcall(function() -- the kit came after the first tidy and z-fix pass: seat, clear and un-flicker its pieces too (terrain doctor v2)
		local SSS = game:GetService("ServerScriptService")
		workspace.Caves:SetAttribute("Tidy2", game:GetService("HttpService"):JSONEncode(require(SSS:WaitForChild("WorldTidy")).caves(workspace.Caves)))
		mark("tidy")
		workspace.Caves:SetAttribute("ZFixedKit", require(SSS:WaitForChild("ZFix")).fix(workspace.Caves))
		mark("zfix")
		GS.settle(workspace.Caves) -- deposits the passes above left hanging drop back onto rock
		workspace.Caves:SetAttribute("Hung", GS.hang(workspace.Caves)) -- lantern chains reach their roof
		mark("settle+hang")
		local tree = workspace:FindFirstChild("Hub") and workspace.Hub:FindFirstChild("WorldTree")
		if tree then workspace.Hub:SetAttribute("Hung", GS.hang(tree, "Chain", { tree }, true)) end -- the World Tree's hanging lanterns reach the root above them
		local hubM = workspace:FindFirstChild("Hub") -- the town's later builders laid new pieces on its ground after HubBuilder's own pass
		if hubM then hubM:SetAttribute("Tidy2", game:GetService("HttpService"):JSONEncode(require(SSS:WaitForChild("WorldTidy")).hub(hubM))) hubM:SetAttribute("ZFixedLate", require(SSS:WaitForChild("ZFix")).fix(hubM)) end
	end)
	mark("tree+hub")
	print(string.format("[Startup] late passes %.2f s (%s), server up %.2f s", os.clock() - lateT, table.concat(laps, ", "), time()))
end
for _, dep in caveDeposits and caveDeposits:GetChildren() or {} do
	local core = dep.PrimaryPart
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.KeyboardKeyCode, pr.GamepadKeyCode = "Extract", dep:GetAttribute("OreName"), Enum.KeyCode.E, Enum.KeyCode.ButtonX
	pr.RequiresLineOfSight, pr.MaxActivationDistance, pr.HoldDuration = false, D.reach, 0
	pr.Style = Enum.ProximityPromptStyle.Custom -- drawn by PixelClient
	pr.Parent = core
	pr.Triggered:Connect(function(plr)
		local s, hrp = data[plr], hrpOf(plr)
		if not s or not hrp or s.mg or (s.claimed[dep] and os.clock() < s.claimed[dep]) or not plr:GetAttribute("InCave") then return end
		if (hrp.Position - core.Position).Magnitude > D.reach * (C.CHARMS_ON and s.charms.magnet and 2 or 1) + 4 then return end -- the Ore Magnet charm doubles the reach
		local need = C.minTier(dep:GetAttribute("Layer"), dep:GetAttribute("Ore")) -- the hardness gate (2026-11-27): the held pickaxe's tier
		if (s.equip or 1) < need then
			FxR:FireClient(plr, "needTier", need, C.PICKS[need] and C.PICKS[need].name or "", dep)
			return
		end
		local now = workspace:GetServerTimeNow()
		local starts = dep:GetAttribute("CoopStarts") or "" -- recent starts on this deposit, "userId:time;..." (co-op bonus)
		local coop, keep = false, {}
		for uid, t in string.gmatch(starts, "(%d+):([%d%.]+)") do
			if now - tonumber(t) < D.coop.window then
				table.insert(keep, uid .. ":" .. t)
				if tonumber(uid) ~= plr.UserId then coop = true end
			end
		end
		table.insert(keep, plr.UserId .. ":" .. string.format("%.1f", now))
		dep:SetAttribute("CoopStarts", table.concat(keep, ";"))
		if dep:GetAttribute("Ore") < 3 then
			local period = D.strikePeriod * PetJobs.perks(crewOf(s)).strike -- Kepri Scarab slows the needle
			local Ld = math.clamp(tonumber(dep:GetAttribute("Layer")) or 1, 1, 7) -- deeper layers: a faster needle and a narrower gold zone (2026-11-27, layer differences)
			period *= math.max(0.7, 1 - 0.06 * (Ld - 1))
			s.mg = { kind = "strike", dep = dep, t0 = now, arc = s.rng:NextNumber() * 360, zone = C.strikeArc(s.lv[tostring(s.equip)]) * CaveEvents.goldZone() * math.max(0.75, 1 - 0.05 * (Ld - 1)), period = period, swings = 0, perfects = 0, last = 0, deadline = now + D.strikes * 4 * period + 2, coop = coop }
			FxR:FireClient(plr, "mgStart", dep, "strike", now, s.mg.arc, s.mg.zone, period)
		else
			local seq = {} -- the side of the red crack on each beat: 1 left, 2 right; chiseling that side slips
			for i = 1, s.rng:NextInteger(D.rush[1], D.rush[2]) do seq[i] = s.rng:NextInteger(1, 2) end
			s.mg = { kind = "rush", dep = dep, t0 = now, seq = seq, deadline = now + #seq * D.rushBeat + 3, coop = coop }
			FxR:FireClient(plr, "mgStart", dep, "rush", now, seq)
		end
	end)
end
ExtractR.OnServerEvent:Connect(function(plr, what, arg, weak)
	local s = data[plr]
	local mg = s and s.mg
	if not mg then return end
	local now = workspace:GetServerTimeNow()
	if what == "strike" and mg.kind == "strike" then
		if now - mg.last < 0.25 then return end
		mg.last = now
		-- the moment the player pressed, trusted only within their network delay
		-- shortcut: a cheater can pick the best moment inside that 0.08-0.35 s window; send server-timed swing windows if it matters
		local window = math.clamp(plr:GetNetworkPing() * 2 + 0.08, 0.08, 0.35)
		local t = (type(arg) == "number" and arg == arg) and math.clamp(arg, now - window, now) or now
		local needle = ((t - mg.t0) / (mg.period or D.strikePeriod) % 1) * 360
		local perfect = math.abs((needle - mg.arc + 180) % 360 - 180) <= mg.zone / 2 + 2
		mg.swings += 1
		if perfect then mg.perfects += 1 end
		-- a weak point (directive v13, Shared.WeakPoint): on a rare vein, a strike inside the server's own shine window (its clock,
		-- now, not the client's t; 0.3 s of grace for the trip) whose aim ray from the miner's head passes within W.aim + 8 degrees
		-- of the facet where the server puts it counts one extra chunk, one per swing at most (Codex review 2026-11-20).
		-- shortcut: the aim ray is the client's camera, checked against server geometry; an aimbot still hits it, the bonus is one chunk
		local W = C.WEAK
		local head = plr.Character and plr.Character:FindFirstChild("Head")
		if typeof(weak) == "Vector3" and W and head and mg.dep and mg.dep.PrimaryPart and (mg.dep:GetAttribute("Ore") or 0) >= W.minOre
			and math.abs(weak.Magnitude - 1) < 0.05 and (now % W.period) < W.on + 0.3 then
			local to = require(game:GetService("ReplicatedStorage").Shared.WeakPoint).at(mg.dep.PrimaryPart.Position, now) - head.Position
			if to.Magnitude < 18 and weak.Unit:Dot(to.Unit) > math.cos(math.rad(W.aim + 8)) then mg.weak = (mg.weak or 0) + 1 end
		end
		mg.arc = (mg.arc + 90 + s.rng:NextNumber() * 180) % 360
		FxR:FireClient(plr, "mgStrike", mg.swings, perfect, mg.arc)
		if mg.swings >= D.strikes then finishMinigame(s) end
	elseif what == "rush" and mg.kind == "rush" and type(arg) == "table" then
		local slips = 0
		for i, crack in mg.seq do
			if (arg[i] ~= 1 and arg[i] ~= 2) or arg[i] == crack then slips += 1 end
		end
		local took = now - mg.t0
		-- shortcut: the client holds the whole sequence, so a script can answer it; send the cracks beat by beat if Vein Rush rewards grow
		if took > #mg.seq * D.rushBeat + 1.5 or took < #mg.seq * 0.12 then slips = math.huge end -- out of time, or faster than hands
		mg.slips = slips
		finishMinigame(s)
	end
end)

-- Held pickaxe: Wood and Stone are built from parts, the magical ones are ServerStorage.Pickaxes models (uploaded forge GLBs)
local function pickModel(i)
	local def = C.PICKS[i]
	local lib = SS:FindFirstChild("Pickaxes")
	local src = def.model and lib and lib:FindFirstChild(def.model)
	if src then
		local m = src:Clone()
		m:ScaleTo(C.PICK_SCALE)
		return m
	end
	local m = Instance.new("Model")
	local function part(name, size, y, color, mat)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material, p.CFrame = name, size, color, mat, CFrame.new(0, y, 0)
		p.Parent = m
		return p
	end
	local wood, woodDk = Color3.fromRGB(176, 120, 82), Color3.fromRGB(110, 70, 56)
	local head, headLt, headDk = i == 1 and Color3.fromRGB(214, 168, 112) or Color3.fromRGB(150, 146, 172), i == 1 and Color3.fromRGB(240, 204, 150) or Color3.fromRGB(196, 194, 214), i == 1 and Color3.fromRGB(150, 100, 70) or Color3.fromRGB(96, 92, 120)
	local function cube(name, size, pos, color)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material, p.CFrame = name, size, color, Enum.Material.SmoothPlastic, CFrame.new(pos)
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	m.PrimaryPart = cube("Handle", Vector3.new(0.34, 2.7, 0.34), Vector3.new(0, 1.35, 0), wood)
	cube("Grip", Vector3.new(0.4, 0.7, 0.4), Vector3.new(0, 0.45, 0), woodDk)
	cube("Bind", Vector3.new(0.5, 0.4, 0.5), Vector3.new(0, 2.55, 0), woodDk)
	cube("Head", Vector3.new(0.7, 0.6, 0.6), Vector3.new(0, 2.85, 0), head)
	for _, s in { -1, 1 } do -- each arm: three cubes curving down to a bright tip
		cube("Arm", Vector3.new(0.55, 0.5, 0.5), Vector3.new(s * 0.6, 2.88, 0), head)
		cube("Arm", Vector3.new(0.5, 0.45, 0.46), Vector3.new(s * 1.08, 2.74, 0), headDk)
		cube("Tip", Vector3.new(0.42, 0.42, 0.42), Vector3.new(s * 1.5, 2.5, 0), headLt)
	end
	return m
end

equipPick = function(s)
	local ch = s.player.Character
	local hand = ch and (ch:FindFirstChild("RightHand") or ch:FindFirstChild("Right Arm"))
	if not hand then return end
	local old = ch:FindFirstChild("HeldPickaxe")
	if old then old:Destroy() end
	local m = pickModel(s.equip)
	m.Name = "HeldPickaxe"
	m:SetAttribute("Tier", s.equip)
	local cf, size = m:GetBoundingBox()
	local root = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
			if p ~= root then -- explicit offsets: a WeldConstraint would capture them after the hand weld has moved the root
				local wp = Instance.new("Weld")
				wp.Part0, wp.Part1, wp.C0 = root, p, root.CFrame:ToObjectSpace(p.CFrame)
				wp.Parent = p
			end
		end
	end
	local grip = CFrame.new(cf.Position - Vector3.new(0, size.Y * 0.22, 0))
	local w = Instance.new("Weld")
	w.Name, w.Part0, w.Part1 = "PickGrip", hand, root
	w.C0 = CFrame.new(0, -hand.Size.Y * 0.35, 0) * CFrame.Angles(0, math.rad(90), 0)
	w.C1 = root.CFrame:ToObjectSpace(grip)
	w:SetAttribute("BaseC0", w.C0)
	w.Parent = root
	m.Parent = ch
end

-- The torch (the user, 2026-11-08: pickaxe in the right hand, torch in the left). Its flame carries the "Lantern" light the
-- client dims in the caves. Below ground both tools are in hand; in town the pickaxe rides on the back and the torch is put away.
local function buildTorch(ch)
	local hand = ch:FindFirstChild("LeftHand") or ch:FindFirstChild("Left Arm")
	if not hand then return end
	local old = ch:FindFirstChild("HeldTorch")
	if old then old:Destroy() end
	local m = Instance.new("Model")
	m.Name = "HeldTorch"
	local function tp(name, size, color, mat)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name, size, color, mat or Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local handle = tp("Handle", Vector3.new(0.32, 1.7, 0.32), Color3.fromRGB(122, 84, 58))
	local pieces = {
		{ tp("Wrap", Vector3.new(0.46, 0.36, 0.46), Color3.fromRGB(78, 56, 44)), 0.72 },
		{ tp("Grip", Vector3.new(0.38, 0.12, 0.38), Color3.fromRGB(58, 40, 34)), -0.3 }, { tp("Grip", Vector3.new(0.38, 0.12, 0.38), Color3.fromRGB(58, 40, 34)), -0.02 }, { tp("Grip", Vector3.new(0.38, 0.12, 0.38), Color3.fromRGB(58, 40, 34)), 0.26 }, -- leather grip strapping
		-- demo audit 09: the flame was one bare neon cube that bloomed into a square. A tapered flame in an iron cup with prongs.
		{ tp("Cup", Vector3.new(0.58, 0.16, 0.58), Color3.fromRGB(58, 52, 72), Enum.Material.Metal), 0.94 },
		{ tp("Flame", Vector3.new(0.4, 0.4, 0.4), Color3.fromRGB(255, 150, 60), Enum.Material.Neon), 1.16 },
		{ tp("FlameMid", Vector3.new(0.27, 0.34, 0.27), Color3.fromRGB(255, 186, 84), Enum.Material.Neon), 1.46, math.pi / 4 }, -- turned 45 degrees: the stack tapers like a teardrop
		{ tp("FlameMid2", Vector3.new(0.19, 0.26, 0.19), Color3.fromRGB(255, 206, 104), Enum.Material.Neon), 1.68 },
		{ tp("FlameTip", Vector3.new(0.11, 0.26, 0.11), Color3.fromRGB(255, 232, 150), Enum.Material.Neon), 1.9, math.pi / 4 },
		{ tp("FlameBase", Vector3.new(0.46, 0.16, 0.46), Color3.fromRGB(255, 126, 48), Enum.Material.Neon), 1.0, math.pi / 4 },
		{ tp("Core", Vector3.new(0.2, 0.3, 0.2), Color3.fromRGB(255, 236, 160), Enum.Material.Neon), 1.18 },
	}
	for _, o in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		local prong = tp("Prong", Vector3.new(0.07, 0.46, 0.07), Color3.fromRGB(58, 52, 72), Enum.Material.Metal)
		local wd = Instance.new("Weld")
		wd.Part0, wd.Part1, wd.C0 = handle, prong, CFrame.new(o[1] * 0.25, 1.2, o[2] * 0.25)
		wd.Parent = prong
	end
	m:FindFirstChild("Flame").Transparency = 0.25
	for _, piece in pieces do
		local wd = Instance.new("Weld")
		wd.Part0, wd.Part1, wd.C0 = handle, piece[1], CFrame.new(0, piece[2], 0) * CFrame.Angles(0, piece[3] or 0, 0)
		wd.Parent = piece[1]
	end
	local flame = m:FindFirstChild("Flame")
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Shadows = "Lantern", Color3.fromRGB(255, 220, 180), 28, 1.1, true
	light.Parent = flame
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name, sparks.Rate, sparks.Lifetime, sparks.Speed = "Sparks", 6, NumberRange.new(0.4, 0.8), NumberRange.new(1, 2.5)
	sparks.Size, sparks.LightEmission = NumberSequence.new(0.12, 0), 1
	sparks.Color, sparks.SpreadAngle, sparks.Acceleration = ColorSequence.new(Color3.fromRGB(255, 200, 110)), Vector2.new(25, 25), Vector3.new(0, 3, 0)
	sparks.Parent = flame
	m.PrimaryPart = handle
	local w = Instance.new("Weld")
	w.Name, w.Part0, w.Part1 = "TorchGrip", hand, handle
	w.C0 = CFrame.new(0, -hand.Size.Y * 0.4, 0) * CFrame.Angles(math.rad(-70), 0, 0) * CFrame.new(0, 0.45, 0) -- forward and a little up from the fist
	w.Parent = handle
	m.Parent = ch
end
local function mountGear(s)
	local ch = s.player.Character
	if not ch then return end
	local under = s.player:GetAttribute("InCave") == true or s.player:GetAttribute("InMine") == true
	local pick = ch:FindFirstChild("HeldPickaxe")
	local grip = pick and pick:FindFirstChild("PickGrip", true)
	local hand = ch:FindFirstChild("RightHand") or ch:FindFirstChild("Right Arm")
	local back = ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso")
	if grip and hand and back then
		if under then
			grip.Part0, grip.C0 = hand, grip:GetAttribute("BaseC0")
		else -- slung across the back, head up over the left shoulder
			grip.Part0, grip.C0 = back, CFrame.new(0, 0.1, back.Size.Z / 2 + 0.3) * CFrame.Angles(0, 0, math.rad(40)) * CFrame.Angles(0, math.rad(90), 0)
		end
	end
	local torch = ch:FindFirstChild("HeldTorch")
	if torch then
		for _, p in torch:GetDescendants() do
			if p:IsA("BasePart") then p.Transparency = under and 0 or 1 end
			if p:IsA("PointLight") or p:IsA("ParticleEmitter") then p.Enabled = under end
		end
	end
end

-- The wardrobe: put the worn cosmetics on the character and tint the torch flame (the lantern slot). Free and cosmetic.
function dress(s)
	local ch = s.player.Character
	if not ch or not s.wear then return end
	Wardrobe.apply(ch, s.wear)
	local lamp = Wardrobe.find("lantern", s.wear.lantern)
	local col = lamp and lamp.color or Color3.fromRGB(255, 196, 120)
	s.player:SetAttribute("TorchColor", col)
	local torch = ch:FindFirstChild("HeldTorch")
	local flame = torch and torch:FindFirstChild("Flame")
	if flame then
		flame.Color = col
		for _, n in { "FlameMid", "FlameMid2", "FlameTip" } do
			local f = torch:FindFirstChild(n)
			if f then f.Color = col:Lerp(Color3.new(1, 1, 1), 0.2) end
		end
		local sp = flame:FindFirstChild("Sparks")
		if sp then sp.Color = ColorSequence.new(col) end
	end
end
OptsR.OnServerEvent:Connect(function(plr, t)
	local s = data[plr]
	if not s or os.clock() < (s.optsCool or 0) then return end
	s.optsCool = os.clock() + 0.15
	if t == "get" then OptsR:FireClient(plr, s.opts or {}) return end -- the settings panel asks once it has started
	s.opts = cleanOpts(t)
	save(s)
end)
WearR.OnServerEvent:Connect(function(plr, what, a, b)
	local s = data[plr]
	if not s or not s.wear or os.clock() < (s.wearCool or 0) then return end
	s.wearCool = os.clock() + 0.12
	if what == "set" and type(a) == "string" and type(b) == "string" and Wardrobe.DEFAULT[a] and Wardrobe.find(a, b) then
		s.wear[a] = b
	elseif (what == "save" or what == "load") and type(a) == "number" and (a == 1 or a == 2 or a == 3) then
		local key = tostring(a)
		if what == "save" then
			s.wear.presets[key] = Wardrobe.clean(s.wear)
		elseif s.wear.presets[key] then
			for slot, id in Wardrobe.clean(s.wear.presets[key]) do s.wear[slot] = id end
		else
			return
		end
	else
		return
	end
	dress(s)
	sendState(s)
end)

BuyR.OnServerEvent:Connect(function(plr, what, arg)
	local s = data[plr]
	if s and what == "charm" then -- a charm from the forge: once, for gold, in town
		local def = C.CHARMS_ON and type(arg) == "number" and C.CHARMS[arg]
		if not def or s.charms[def.id] or plr:GetAttribute("InCave") or s.gold < def.cost then return end
		s.gold -= def.cost
		A.spend(s, "Coins", def.cost, s.gold, "Charm_" .. def.id)
		s.charms[def.id] = true
		plr:SetAttribute("Charm_" .. def.id, true)
		FxR:FireClient(plr, "bought", def.name, "charm")
		sendState(s)
		return
	end
	if s and (what == "upgrade" or what == "equip") then -- forge v2: level an owned pickaxe with gems, or hold another owned one
		if type(arg) ~= "number" or arg ~= arg or arg % 1 ~= 0 or arg < 1 or arg > s.pick then return end
		if what == "equip" then
			if arg == s.equip then return end
			s.equip = arg
			equipPick(s)
			mountGear(s)
			FxR:FireClient(plr, "equipped", arg)
		else
			local lv = s.temper or 1 -- Forge Temper (2026-11-27): one account-wide level, whichever pickaxe the button sits on
			local cost = C.upgradeCost(arg, lv)
			if not cost or s.gems < cost then return end
			s.gems -= cost
			A.spend(s, "Gems", cost, s.gems, "ForgeLevel")
			A.step(s, "FirstUpgrade")
			s.temper = lv + 1
			FxR:FireClient(plr, "upgraded", arg, lv + 1)
		end
		sendState(s)
		return
	end
	local list = (what == "pick" and C.PICKS) or (what == "pack" and C.PACKS)
	if not s or not list or plr:GetAttribute("InCave") then return end -- forging and packs are bought in town (Codex review: it worked from anywhere)
	local nxt = list[s[what] + 1]
	if not nxt or s.gold < nxt.cost then return end
	local need = what == "pick" and C.PICK_ORE[s.pick + 1] -- forging also spends ore from the bank
	if need then
		for k, n in need do
			if (s.ores[k] or 0) < n then
				FxR:FireClient(plr, "needOre", k, n - (s.ores[k] or 0))
				return
			end
		end
		for k, n in need do s.ores[k] -= n end
	end
	s.gold -= nxt.cost
	A.spend(s, "Coins", nxt.cost, s.gold, what == "pick" and ("Pickaxe_" .. (s.pick + 1)) or ("Pack_" .. (s.pack + 1)))
	if what == "pick" then A.step(s, "FirstPickaxe") end
	s[what] += 1
	if what == "pick" then
		s.equip = s.pick -- a new pickaxe goes straight into the hand
		equipPick(s)
		mountGear(s)
	end
	if s.step == 4 then s.step = #s.pets > 0 and 6 or 5 end
	if what == "pick" then quest(s, "buy") end
	local heatId -- v15: a one-use token for the HEAT & BLOW beat in the forging scene (HeatR below)
	if what == "pick" then
		heatId = game:GetService("HttpService"):GenerateGUID(false)
		s.heatTok = { id = heatId, tier = s.pick, at = workspace:GetServerTimeNow() }
	end
	FxR:FireClient(plr, "bought", nxt.name, what, heatId)
	sendState(s)
end)

-- v15 (Master Directive, @neochampy's anvil heat window): HEAT & BLOW. The forging scene of a new pickaxe asks "start" with the
-- purchase's token; the server notes its own clock and answers it, so the needle (C.heatAt) runs on the server's time. One
-- "press" is judged here over the last C.HEAT.late s: inside the gold band pays C.HEAT.rebate of that pickaxe's price back.
-- A token is single-use (any press uses it, a press before start too), only the newest one counts, and it dies after C.HEAT.life s.
local HeatR = remote("Heat")
HeatR.OnServerEvent:Connect(function(plr, kind, id)
	local s = data[plr]
	local tok = s and s.heatTok
	if not tok or type(id) ~= "string" or id ~= tok.id or tok.used then return end
	local H, now = C.HEAT, workspace:GetServerTimeNow()
	if now - tok.at > H.life then s.heatTok = nil return end
	if kind == "start" then
		if tok.start then return end
		tok.start = now
		HeatR:FireClient(plr, "start", id, now)
	elseif kind == "press" then
		tok.used = true
		if not tok.start or now - tok.start > H.secs + H.late then return HeatR:FireClient(plr, "miss", id) end
		local ok = false
		for k = 0, 6 do
			local t = now - tok.start - H.late + k * H.late / 6
			if t >= 0 and math.abs(C.heatAt(t) - 0.5) <= H.band then ok = true break end
		end
		local def = C.PICKS[tok.tier]
		local rebate = (ok and def) and math.floor(def.cost * H.rebate) or 0
		if rebate > 0 then
			s.gold += rebate
			A.earn(s, "Coins", rebate, s.gold, "PerfectForge")
			sendState(s)
		end
		HeatR:FireClient(plr, ok and "perfect" or "miss", id, rebate)
	end
end)

local function texture(p, face, tex, studs, tint)
	local t = Instance.new("Texture")
	t.Texture, t.Face, t.StudsPerTileU, t.StudsPerTileV = tex, face, studs, studs
	if tint then t.Color3 = tint end
	t.Parent = p
	return t
end

local function buildShrine(s, f, L, r0)
	-- hidden shrine room (rows r0..r0+2, columns and depths 3..7): pillars, altar with a glowing relic, a chest
	local a, b = cellPos(s, r0, 3, 3), cellPos(s, r0 + 2, 7, 7)
	local mid = (a + b) / 2
	local lc = C.LAYERS[L][4][3][2]
	local function part(name, size, cf, color, mat)
		local q = proto:Clone()
		q.Name, q.Size, q.CFrame, q.Color, q.Material, q.CanCollide = name, size, cf, color, mat or Enum.Material.SmoothPlastic, false
		q.Parent = f
		return q
	end
	local floorY = b.Y - B / 2
	part("ShrineFloor", Vector3.new(5 * B, 0.6, 5 * B), CFrame.new(mid.X, floorY + 0.3, mid.Z), Color3.fromRGB(200, 190, 230), Enum.Material.Marble).CanCollide = true
	for _, o in { { -2, -2 }, { 2, -2 }, { -2, 2 }, { 2, 2 } } do
		part("ShrinePillar", Vector3.new(1.4, 3 * B - 1, 1.4), CFrame.new(mid.X + o[1] * B, mid.Y, mid.Z + o[2] * B), Color3.fromRGB(230, 220, 245), Enum.Material.Marble)
	end
	part("Altar", Vector3.new(3, 2, 3), CFrame.new(mid.X, floorY + 1.6, mid.Z), Color3.fromRGB(190, 176, 228), Enum.Material.Marble)
	local relic = part("Relic", Vector3.new(1.6, 1.6, 1.6), CFrame.new(mid.X, floorY + 3.8, mid.Z), lc, Enum.Material.Neon)
	relic.Shape = Enum.PartType.Ball
	relic:SetAttribute("Bob", 0.35)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = lc, 18, 2, true
	l.Parent = relic
	local chest = part("Chest", Vector3.new(2.6, 1.8, 1.8), CFrame.new(mid.X + 1.4 * B, floorY + 1.5, mid.Z), Color3.fromRGB(160, 100, 60), Enum.Material.WoodPlanks)
	local lid = part("ChestLid" .. L, Vector3.new(2.8, 0.5, 2), chest.CFrame * CFrame.new(0, 1.1, 0), Color3.fromRGB(255, 206, 70), Enum.Material.Metal)
	chest:SetAttribute("Lid", lid.Name)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.KeyboardKeyCode, pr.RequiresLineOfSight, pr.MaxActivationDistance = "Open", "Shrine chest", Enum.KeyCode.F, false, 10
	pr.Style = Enum.ProximityPromptStyle.Custom -- drawn by PixelClient
	pr.Parent = chest
	pr.Triggered:Connect(function(plr)
		if plr ~= s.player or chest:GetAttribute("Opened") then return end
		chest:SetAttribute("Opened", true)
		pr.Enabled = false
		local gold = 60 * C.layerValueMult(L)
		s.gold += gold
		FxR:FireClient(plr, "chest", chest, gold, C.LAYERS[L][1])
		sendState(s)
	end)
	table.insert(s.shrines, { lo = a - Vector3.new(B / 2, -B / 2, B / 2), hi = b + Vector3.new(B / 2, -B / 2, B / 2), pos = relic.Position })
end

local function buildStatic(s)
	-- the crust over the mine (closed: you arrive by lift) and a lamp-lit lift cage at the landing; shrines below
	local f = Instance.new("Folder")
	f.Name = "Static"
	local T = C.CRUST * B
	local crust = proto:Clone()
	crust.Name, crust.Size, crust.Position, crust.Color = "Crust", Vector3.new(W * B + 8, T, W * B + 8), Vector3.new(s.ox, -T / 2, s.oz), Color3.fromRGB(46, 34, 54)
	crust.Parent = f
	texture(crust, Enum.NormalId.Bottom, C.TEX.rootholm_wall, B)
	local land = cellPos(s, 1, E1, E2) + Vector3.new(B / 2, 0, B / 2)
	for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local post = proto:Clone()
		post.Name, post.Size, post.Color, post.Material = "CagePost", Vector3.new(0.7, DROP * B, 0.7), Color3.fromRGB(176, 120, 82), Enum.Material.SmoothPlastic
		post.Position = land + Vector3.new(o[1] * (B - 0.4), -(DROP - 1) * B / 2, o[2] * (B - 0.4))
		post.CanCollide = false
		post.Parent = f
	end
	local lamp = proto:Clone()
	lamp.Name, lamp.Size, lamp.Position, lamp.Color, lamp.Material, lamp.CanCollide = "CageLamp", Vector3.new(1, 1.2, 1), land + Vector3.new(B - 1, 0, B - 1), Color3.fromRGB(255, 206, 120), Enum.Material.Neon, false
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 206, 150), 20, 0.9, true
	l.Parent = lamp
	lamp.Parent = f
	local up = proto:Clone() -- ride the lift back up to the camp
	up.Name, up.Size, up.Position, up.Color, up.Material, up.CanCollide = "LiftLever", Vector3.new(0.6, 2.4, 0.6), land + Vector3.new(-B + 1, -B, B - 1), Color3.fromRGB(255, 214, 92), Enum.Material.Metal, false
	up.Parent = f
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.KeyboardKeyCode, pr.RequiresLineOfSight, pr.MaxActivationDistance = "Ride up", "Lift", Enum.KeyCode.F, false, 12
	pr.Style = Enum.ProximityPromptStyle.Custom -- drawn by PixelClient
	pr.Parent = up
	pr.Triggered:Connect(function(plr)
		local hrp = hrpOf(plr)
		if plr ~= s.player or not hrp then return end
		hrp.CFrame = spawnCFrame()
		plr:SetAttribute("InMine", false)
		FxR:FireClient(plr, "lift", false)
	end)
	for L, r0 in C.SHRINE_ROWS do buildShrine(s, f, L, r0) end
	f.Parent = s.root
end

-- Hub stations: every prompt in the hub belongs to whoever triggers it
local function dailyChest(s)
	local day = math.floor(os.time() / 86400)
	local d = s.profile.Data
	if d.chestDay == day then
		FxR:FireClient(s.player, "chestWait", 86400 - os.time() % 86400)
		return
	end
	s.streak = d.chestDay == day - 1 and math.min((d.streak or 0) + 1, 7) or math.max(d.streak or 0, 1) -- a missed day only pauses the streak
	d.chestDay, d.streak = day, s.streak
	local gold = C.CHEST_GOLD * s.streak * C.layerValueMult(layerOf(math.max(s.deepest, 1)))
	local gems = C.GEMS.chest * s.streak
	s.gold += gold
	s.gems += gems
	A.earn(s, "Coins", gold, s.gold, "DailyChest")
	A.earn(s, "Gems", gems, s.gems, "DailyChest")
	quest(s, "chest")
	FxR:FireClient(s.player, "dailyChest", gold, s.streak, gems)
	sendState(s)
end

QuestR.OnServerEvent:Connect(function(plr, what, id) -- "get": send my quests; "claim", id: pay a finished quest (the server decides)
	local s = data[plr]
	if not s or not s.quests or os.clock() < (s.questCool or 0) then return end
	s.questCool = os.clock() + 0.2
	if s.quests.day ~= Quests.day() then s.quests = Quests.clean(s.quests, Quests.day()) end
	local st = Quests.STORY[s.quests.story]
	if st and st.ev == "buy" and s.pick >= #C.PICKS then s.quests.sp = st.n end -- nothing left to forge: the forge quest is done
	local paid = what == "claim" and type(id) == "string" and Quests.claim(s.quests, id) or nil
	if paid then
		if paid.coins then s.gold += paid.coins A.earn(s, "Coins", paid.coins, s.gold, "Quest") end
		if paid.gems then s.gems += paid.gems A.earn(s, "Gems", paid.gems, s.gems, "Quest") end
		sendState(s)
	end
	QuestR:FireClient(plr, s.quests, paid and { coins = paid.coins, gems = paid.gems } or nil)
end)

local STATION = {
	quests = function(s) FxR:FireClient(s.player, "openQuests") end,
	eggs = function(s) FxR:FireClient(s.player, "openHatchery") end, -- town overhaul 2026-11-27: the hatchery's one prompt opens BUY / ODDS / HATCH (Shared.HatcheryUI)
	sell = function(s) -- Bolt and the sell stall open the sell screen (InventoryUI): pick stacks from the ore bank
		if C.CAVES_ON then FxR:FireClient(s.player, "openSell") else sell(s) end
	end,
	forge = function(s) FxR:FireClient(s.player, "openForge") end,
	map = function(s) FxR:FireClient(s.player, "map", s.deepest) end,
	chest = dailyChest,
	enter = function(s) if s.tips.gate1 and s.tips.clay then FxR:FireClient(s.player, "campPick") else enterMine(s) end end, -- both camps open: the client asks which (Shared.CampChoice)
	buyEgg = function(s) -- Maribel sells starter eggs for coins (playtest 2: cheap eggs in town, rarer ones in cave nests)
		if os.clock() < (s.buyCool or 0) then return end
		s.buyCool = os.clock() + 0.6
		if s.gold < C.EGG_COINS then
			FxR:FireClient(s.player, "noCoins", C.EGG_COINS - s.gold)
			return
		end
		s.gold -= C.EGG_COINS
		s.eggs += 1
		A.spend(s, "Coins", C.EGG_COINS, s.gold, "StarterEgg")
		FxR:FireClient(s.player, "egg", s.eggs)
		FxR:FireClient(s.player, "boughtEgg", C.EGG_COINS)
		sendState(s)
	end,
	hatch = function(s)
		if os.clock() < (s.nextHatch or 0) then return end
		if s.eggs > 0 then
			s.eggs -= 1
		elseif s.gems >= C.EGG_GEMS and not Shop.gemRollsAllowed(s.player) then -- paid random items restricted here
			FxR:FireClient(s.player, "gemRollsOff")
			return
		elseif s.gems >= C.EGG_GEMS then
			s.gems -= C.EGG_GEMS
			A.spend(s, "Gems", C.EGG_GEMS, s.gems, "EggRoll")
			FxR:FireClient(s.player, "gemSpent", C.EGG_GEMS)
		else
			FxR:FireClient(s.player, "noEggs", C.EGG_GEMS - s.gems)
			return
		end
		s.nextHatch = os.clock() + C.HATCH_TIME + 1
		hatch(s)
		sendState(s)
	end,
}
for _, d in hub:GetDescendants() do
	if d:IsA("ProximityPrompt") and d.Parent:GetAttribute("Station") then
		local kind = d.Parent:GetAttribute("Station")
		d.Triggered:Connect(function(plr)
			local s = data[plr]
			if s and STATION[kind] and not plr:GetAttribute("InCave") and nearPrompt(plr, d) then STATION[kind](s) end
		end)
	end
end
do -- the Egg Hatchery panel's BUY and HATCH buttons: the same station code, only beside the hatchery and only in town
	local base = hub:FindFirstChild("Incubator") and hub.Incubator:FindFirstChild("Base")
	local pr = base and base:FindFirstChildOfClass("ProximityPrompt")
	remote("Hatchery").OnServerEvent:Connect(function(plr, what)
		local s = data[plr]
		if s and pr and (what == "buyEgg" or what == "hatch") and not plr:GetAttribute("InCave") and nearPrompt(plr, pr) then STATION[what](s) end
	end)
end
task.spawn(function() -- how long each caver's head has been under terrain water (the drown request needs it)
	local CaveSwim = require(RS.Shared:WaitForChild("CaveSwim"))
	while true do
		task.wait(0.5)
		for plr, s in data do
			local head = plr:GetAttribute("InCave") and plr.Character and plr.Character:FindFirstChild("Head")
			local top = head and CaveSwim.waterTop(head.Position)
			if top and head.Position.Y < top - 0.2 then s.underSince = s.underSince or os.clock() else s.underSince = nil end
		end
	end
end)
local pit = hub:FindFirstChild("PitFloor", true) -- jumping into the glowing pit also takes the lift down
pit.Touched:Connect(function(hitPart)
	local plr = Players:GetPlayerFromCharacter(hitPart.Parent)
	local s = plr and data[plr]
	if s then enterMine(s) end
end)

local function onJoin(plr)
	local profile = Store:StartSessionAsync(tostring(plr.UserId), { Cancel = function() return plr.Parent ~= Players end })
	if not profile then
		plr:Kick("Could not load your save. Please rejoin.")
		return
	end
	profile:AddUserId(plr.UserId)
	profile:Reconcile()
	if plr.Parent ~= Players then
		profile:EndSession()
		return
	end
	profile.OnSessionEnd:Connect(function()
		if plr.Parent == Players then plr:Kick("Your save was opened on another server.") end
	end)
	local d = profile.Data
	local slot = 0
	while slots[slot] do slot += 1 end
	slots[slot] = true
	local root = Instance.new("Folder")
	root.Name = "Shaft_" .. plr.UserId
	local folder = Instance.new("Folder")
	folder.Name = "Blocks"
	folder.Parent = root
	local decoFolder = Instance.new("Folder")
	decoFolder.Name = "Deco"
	decoFolder.Parent = root
	local seed = 1000 + slot * 77
	local s = {
		player = plr, slot = slot, ox = C.MINE_X0 + slot * C.PLOT_GAP, oz = 0, seed = seed, nx = (seed % 97) * 0.731 + 0.123, nz = (seed % 89) * 0.577 + 0.311,
		gen = {}, mods = {}, hp = {}, parts = {}, decos = {}, noDeco = {}, pr = 0, pc = E1, pd = E2,
		root = root, folder = folder, decoFolder = decoFolder, rng = Random.new(),
		gold = d.gold, bag = d.step == 1 and C.PREFILL or 0, bagV = d.step == 1 and C.PREFILL or 0,
		pick = math.clamp(d.pick, 1, #C.PICKS), pack = math.clamp(d.pack, 1, #C.PACKS), pets = {}, step = d.step,
		frenzyUntil = 0, combo = 0, bank = 0, best = d.best, nextDig = 0, hatched = d.hatched, pity = d.pity,
		profile = profile, critKey = 0, critT0 = 0, lastHit = 0, eggs = d.eggs, shrines = {}, deepest = d.deepest or 0, streak = d.streak or 0,
		claimed = {}, -- cave deposits this player has extracted (loot is per player)
		gems = d.gems or 0, lv = d.lv or {}, -- forge levels keyed by pickaxe tier as a string (DataStore-safe keys)
		tips = d.tips or {}, -- first-visit tips and how-to cards already shown
		ores = d.ores or {}, bagOres = {}, -- the ore bank per kind ("layer.ore" keys) and the unbanked cave ore per kind
	}
	s.equip = (d.equip or 0) >= 1 and math.min(d.equip, s.pick) or s.pick
	s.quests = Quests.clean(d.quests, Quests.day())
	s.found = type(d.found) == "table" and { moss = d.found.moss == true } or {} -- story finds that pay once ever (Moss the lost apprentice, Cave v2)
	s.lanterns = {} -- lost lanterns found: { ["1"] = true, ... }
	for k = 1, C.LANTERN.count do if type(d.lanterns) == "table" and d.lanterns[tostring(k)] == true then s.lanterns[tostring(k)] = true end end
	s.cool = {}
	for k, v in type(d.cool) == "table" and d.cool or {} do if type(k) == "string" and type(v) == "number" and v > os.time() then s.cool[k] = v end end
	s.geodes = type(d.geodes) == "number" and math.max(0, math.floor(d.geodes)) or 0
	s.soul = C.SOUL_TREE.on and SoulTree.clean(d.soul) or nil
	s.shards = type(d.shards) == "number" and d.shards or 0 -- Clay Caves: relic shards from jars, fossils brushed clean ({ ["1"] = true, ... })
	s.fossils = {}
	for k = 1, 3 do if type(d.fossils) == "table" and d.fossils[tostring(k)] == true then s.fossils[tostring(k)] = true end end
	s.opts = cleanOpts(d.opts)
	s.gift = Retention.cleanGift(d.gift)
	s.refine = Retention.cleanRefine(d.refine)
	s.refineStir = math.clamp(math.floor(tonumber(d.refineStir) or 0), 0, 1e6) -- v15; a save from before has 0
	s.refineN = math.clamp(math.floor(tonumber(d.refineN) or 0), 0, 1e6)
	if s.refine > 0 and s.refineN == 0 then s.refineN = 1 end -- a job running from a save before refineN was kept: it is job 1, not stirred (Codex) -- saved since 2026-11-22 (Codex: it reset every session); a save from before has 0, so its next job is short once
	s.charms = {}
	for _, ch in C.CHARMS do if type(d.charms) == "table" and d.charms[ch.id] == true then s.charms[ch.id] = true end end
	for _, ch in C.CHARMS do plr:SetAttribute("Charm_" .. ch.id, C.CHARMS_ON and s.charms[ch.id] == true or nil) end -- the client widens prompts from this
	s.codex = { ore = {}, pet = {}, seen = {} }
	local dc = type(d.codex) == "table" and d.codex or {}
	for k, v in type(dc.ore) == "table" and dc.ore or {} do
		local L, i = string.match(type(k) == "string" and k or "", "^(%d+)%.(%d+)$")
		if v == true and L and C.LAYERS[tonumber(L)] and C.LAYERS[tonumber(L)][4][tonumber(i)] then s.codex.ore[k] = true end
	end
	for name, v in type(dc.pet) == "table" and dc.pet or {} do
		if v == true and type(name) == "string" and C.PETS[name] then s.codex.pet[name] = true end
	end
	for k, v in type(dc.seen) == "table" and dc.seen or {} do -- first-find reveals already shown (Shared.OreReveal)
		local L, n = string.match(tostring(k), "^(%d+)%.(%d+)$")
		if v == true and L and C.LAYERS[tonumber(L)] and C.LAYERS[tonumber(L)][4][tonumber(n)] then s.codex.seen[k] = true end
	end
	s.rare = {}
	for name, v in type(d.rare) == "table" and d.rare or {} do
		local pet = type(name) == "string" and C.PETS[name]
		if v == true and pet and (pet[1] == "Mythic" or pet[1] == "Secret") then s.rare[name] = true end
	end
	s.crewDay = (type(d.crewDay) == "number" and d.crewDay == d.crewDay and d.crewDay > 0) and math.floor(d.crewDay) or 0
	s.escapes = (type(d.escapes) == "number" and d.escapes == d.escapes and d.escapes > 0) and math.floor(d.escapes) or 0
	if IS_STUDIO and workspace:GetAttribute("DevOpts") then -- Studio test hook: saved settings as JSON (Studio itself saves nothing), to test the load path
		local ok, t = pcall(function() return game:GetService("HttpService"):JSONDecode(workspace:GetAttribute("DevOpts")) end)
		if ok then s.opts = cleanOpts(t) end
	end
	s.wear = Wardrobe.clean(d.wear) -- the wardrobe: only known slots and items survive a load
	s.wear.presets = {}
	for k = 1, 3 do
		local p = type(d.wear) == "table" and type(d.wear.presets) == "table" and d.wear.presets[tostring(k)]
		if type(p) == "table" then s.wear.presets[tostring(k)] = Wardrobe.clean(p) end
	end
	for _, n in d.pets do
		if C.PETS[n] and #s.pets < C.MAX_PETS then table.insert(s.pets, { name = n, next = os.clock() + 2 }) end
	end
	-- Night Shaft: the crew dug while you were away (capped); the report shows once you spawn
	local away = d.lastSeen > 0 and math.min(os.time() - d.lastSeen, C.NIGHT_CAP) or 0
	if away >= C.NIGHT_MIN and #s.pets > 0 then
		local power = 0
		for _, p in s.pets do power += C.PETS[p.name][3] / C.PETS[p.name][4] end
		local gold = math.floor(away / 60 * power * C.NIGHT_RATE)
		if gold > 0 then
			s.gold += gold
			s.nightReport = { math.floor(away / 60), gold }
		end
	end
	do -- Forge Temper (2026-11-27): the highest level any pickaxe reached (or the saved temper) becomes the account-wide temper
		local t = tonumber(d.temper) or 1
		for _, v in s.lv do if type(v) == "number" then t = math.max(t, v) end end
		s.temper = math.clamp(math.floor(t), 1, C.FORGE.maxLv)
	end
	data[plr] = s
	-- Codex save audit 2026-11-20: ProfileStore's own shutdown save may run before any BindToClose of ours, so the live session is
	-- mirrored into the profile right before EVERY save it makes (OnSave fires first), the shutdown save included
	pcall(function() profile.OnSave:Connect(function() if data[plr] == s then pcall(save, s) end end) end)
	A.step(s, "Joined")
	local t0 = os.clock()
	buildStatic(s)
	refresh(s)
	root.Parent = plots
	root:SetAttribute("BuildMs", math.floor((os.clock() - t0) * 1000))
	local function spawned(ch)
		-- a reset or death in the caves wakes you at Camp 1 with a share of the unbanked ore lost, as the lake and the chasm do
		-- (playtest 2026-11-27: it sent you to town with the whole bag, a free trip home past the hearth cooldown and the ride up)
		local inCave = plr:GetAttribute("InCave") == true and caveLanding ~= nil and not riding[plr] and not escaping[plr]
		local hrp = ch:WaitForChild("HumanoidRootPart")
		ch:WaitForChild("RightHand", 5)
		task.wait()
		if inCave then
			hrp.CFrame = caveLanding.CFrame + Vector3.new(0, 3, 0)
			if s.mg and not s.mg.boss then s.mg, s.mgSafe = nil, os.clock() + 2.5 end -- an extraction left running could be finished from camp (Codex 2026-11-27): it ends with nothing paid; the client closes its panel on respawn
			coolSet(s, "home", C.HOME.cool) -- the reset was the trip home: the hearthstone cools down as if used
			local lost = loseShare(s, C.SWIM.loss)
			FxR:FireClient(plr, "drowned", lost, "fell")
			A.event(s, "CaveRespawn", lost)
		else
			hrp.CFrame = spawnCFrame()
			plr:SetAttribute("InCave", false)
		end
		plr:SetAttribute("InMine", false)
		ch:WaitForChild("LeftHand", 5)
		buildTorch(ch) -- the miner's light: the caves are dark, light comes from your torch and the glowing things
		dress(s)
		equipPick(s)
		mountGear(s)
		sendState(s)
		if s.nightReport then
			FxR:FireClient(plr, "night", s.nightReport[1], s.nightReport[2], #s.pets)
			s.nightReport = nil
		end
	end
	plr.CharacterAdded:Connect(spawned)
	plr:GetAttributeChangedSignal("InCave"):Connect(function() mountGear(s) end)
	plr:GetAttributeChangedSignal("InMine"):Connect(function() mountGear(s) end)
	if plr.Character then task.spawn(spawned, plr.Character) end
	task.defer(sendState, s)
end
Players.PlayerAdded:Connect(onJoin)
do -- the Crew Hearth (directive v13): the cabins' four oak pedestals show the players in this server: name, lead pet, pickaxe,
	-- escapes. Display only (attributes on HubBuilder's CrewPedestal parts; Shared.CrewHearth draws them). Empty: a traveller's bunk.
	local peds = {}
	for _, d in hub:GetDescendants() do
		if d.Name == "CrewPedestal" and d:GetAttribute("Crew") then peds[d:GetAttribute("Crew")] = d end
	end
	task.spawn(function()
		while true do
			local list = Players:GetPlayers()
			for i = 1, 4 do
				local ped, plr = peds[i], list[i]
				local s = plr and data[plr]
				if ped then
					local pick = s and C.PICKS[s.equip]
					local want = { Who = s and plr.DisplayName or nil, Pet = s and s.pets and s.pets[1] and s.pets[1].name or nil, Pick = pick and pick.name or nil, Escapes = s and (s.escapes or 0) or nil }
					for _, k in { "Who", "Pet", "Pick", "Escapes" } do -- by name: a nil value is no key in a table, and a left player must clear (Codex 2026-11-20)
						if ped:GetAttribute(k) ~= want[k] then ped:SetAttribute(k, want[k]) end
					end
				end
			end
			task.wait(2)
		end
	end)
end
if C.PULSE and C.PULSE.on and caveLanding then -- the Root Pulse: every C.PULSE.every seconds of server time the roots breathe (vault Briefs/Cave Mining Loops)
	task.spawn(function()
		local P = C.PULSE
		local function safe(hrp)
			for _, l in { caveLanding, workspace.Caves:FindFirstChild("ClayLanding", true) } do
				if l and (l.Position - hrp.Position).Magnitude <= P.safe then return true end
			end
			return false
		end
		local warned, since = -1, {} -- since[plr]: when this player last went into the caves
		local function settled(plr) return since[plr] and os.clock() - since[plr] >= 90 end -- the first 90 s of a dive are calm (Gemini full1120r: a new player froze at camp under the warning)
		while true do
			task.wait(0.5)
			for _, plr in Players:GetPlayers() do
				if plr:GetAttribute("InCave") then since[plr] = since[plr] or os.clock() else since[plr] = nil end
			end
			for plr in since do if not plr.Parent then since[plr] = nil end end
			local now = workspace:GetServerTimeNow()
			local n, left = math.floor(now / P.every), P.every - now % P.every
			if left <= P.warn and warned ~= n then
				warned = n
				local told = {} -- only players who heard the warning feel the breath
				for _, plr in Players:GetPlayers() do if plr:GetAttribute("InCave") and settled(plr) then told[plr] = true FxR:FireClient(plr, "pulseWarn", math.ceil(left)) end end
				task.delay(left, function()
					for plr in told do
						local s, hrp = data[plr], hrpOf(plr)
						if s and hrp and plr.Parent and plr:GetAttribute("InCave") and not riding[plr] and not escaping[plr] then
							local lost = (s.bag > 0 and not safe(hrp)) and loseShare(s, P.loss) or 0
							FxR:FireClient(plr, "pulse", lost, P.glow)
							if lost > 0 then
								A.event(s, "PulseLoss", lost)
								sendState(s)
							end
						end
					end
				end)
			end
		end
	end)
end
for _, plr in Players:GetPlayers() do task.spawn(onJoin, plr) end

-- directive v13 phase 7: a server shutdown mirrors every live session into its profile and ends it, so no coins, ore, shards
-- or charms changed since the last save are lost between PlayerRemoving and the end of the server (ProfileStore saves on
-- EndSession; ending an already-ended session does nothing)
game:BindToClose(function()
	for _, s in data do
		pcall(save, s)
		pcall(function() if s.profile and s.profile:IsActive() then s.profile:EndSession() end end)
	end
end)
Players.PlayerRemoving:Connect(function(plr)
	local s = data[plr]
	if not s then return end
	save(s)
	s.profile:EndSession()
	s.root:Destroy()
	slots[s.slot] = nil
	data[plr] = nil
end)

-- Tick: render box, frenzy end, shrines, crew digging
local PET_SCAN = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 }, { 1, 1, 0 }, { 1, -1, 0 }, { 1, 0, 1 }, { 1, 0, -1 }, { 2, 0, 0 } }
while true do
	task.wait(0.1)
	local now = os.clock()
	Gloom.step(0.1)
	for plr, s in data do -- mined deposits grow back per player
		for dep, at in s.claimed do
			if os.clock() >= at then
				s.claimed[dep] = nil
				FxR:FireClient(plr, "regrow", dep)
			end
		end
	end
	if caveDeposits and now >= (caveDeposits:GetAttribute("GildNext") or 0) then -- gilded veins: a couple of deposits sparkle gold for a while
		caveDeposits:SetAttribute("GildNext", now + D.gilded.every)
		local deps = caveDeposits:GetChildren()
		for _, d in deps do
			if d:GetAttribute("Gilded") then
				d:SetAttribute("Gilded", nil)
				local fx = d.PrimaryPart and d.PrimaryPart:FindFirstChild("GildFx")
				if fx then fx:Destroy() end
				local pr = d.PrimaryPart and d.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
				if pr then pr.ObjectText = d:GetAttribute("OreName") end
			end
		end
		for _ = 1, math.min(D.gilded.count, #deps) do
			local d = deps[math.random(1, #deps)]
			if d.PrimaryPart then
				d:SetAttribute("Gilded", true)
				local e = Instance.new("ParticleEmitter")
				e.Name, e.Rate, e.LightEmission, e.LightInfluence = "GildFx", 14, 1, 0
				e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 90), Color3.fromRGB(255, 244, 190))
				e.Size, e.Lifetime, e.Speed = NumberSequence.new(0.6, 0), NumberRange.new(0.6, 1.2), NumberRange.new(1, 3)
				e.SpreadAngle = Vector2.new(180, 180)
				e.Parent = d.PrimaryPart
				local pr = d.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
				if pr then pr.ObjectText = "Gilded " .. tostring(d:GetAttribute("OreName")) end
			end
		end
	end
	for plr, s in data do
		local hrp = hrpOf(plr)
		if IS_STUDIO then -- Studio-only test hooks: set these attributes on the server
			local dev = plr:GetAttribute("DevGold")
			if dev then
				plr:SetAttribute("DevGold", nil)
				s.gold += dev
				sendState(s)
			end
			local devBag = plr:GetAttribute("DevBag") -- this many Rootflint in the bag (to test the full and heavy bag)
			if devBag then
				plr:SetAttribute("DevBag", nil)
				s.bag, s.bagV, s.bagOres = devBag, devBag, { ["1.1"] = devBag }
				sendState(s)
			end
			local devEquip = plr:GetAttribute("DevEquip") -- own and hold this pickaxe tier (to test the Root Warden)
			if devEquip then
				plr:SetAttribute("DevEquip", nil)
				s.pick = math.max(s.pick, devEquip)
				s.equip = devEquip
				sendState(s)
			end
			if plr:GetAttribute("DevRegrow") then -- every deposit this player mined grows back now
				plr:SetAttribute("DevRegrow", nil)
				for dep in s.claimed do s.claimed[dep] = 0 end
			end
			local devQuest = plr:GetAttribute("DevQuest") -- jump to this story quest (its number in Quests.STORY), to test a chapter
			if devQuest then
				plr:SetAttribute("DevQuest", nil)
				if s.quests and Quests.STORY[devQuest] then
					s.quests.story, s.quests.sp, s.quests.np = devQuest, 0, 0
					QuestR:FireClient(plr, s.quests)
				end
			end
			local devCodex = plr:GetAttribute("DevCodex") -- a number: that many ores count as found (Shared.CodexUI)
			if type(devCodex) == "number" then
				plr:SetAttribute("DevCodex", nil)
				local left = devCodex
				for L, layer in C.LAYERS do
					for i in layer[4] do
						if left > 0 then
							left -= 1
							s.codex.ore[L .. "." .. i] = true
						end
					end
				end
				sendState(s)
			end
			local devTrophy = plr:GetAttribute("DevTrophy") -- "gate1" or "gate2": as if that boss were beaten (it also opens its gate)
			if devTrophy == "gate1" or devTrophy == "gate2" then
				plr:SetAttribute("DevTrophy", nil)
				s.tips[devTrophy] = true
				sendState(s)
			end
			local devMarquee = plr:GetAttribute("DevMarquee") -- a pet name: tell the server of it as if it had just hatched (Shared.Marquee)
			if devMarquee then
				plr:SetAttribute("DevMarquee", nil)
				herald(s, devMarquee)
				sendState(s)
			end
			local devPet = plr:GetAttribute("DevPet") -- a crew pet by name (C.PETS), to test cave jobs
			if devPet then
				plr:SetAttribute("DevPet", nil)
				if C.PETS[devPet] and #s.pets < C.MAX_PETS then table.insert(s.pets, { name = devPet, next = os.clock() + C.HATCH_TIME }) sendState(s) end
			end
			local devOres = plr:GetAttribute("DevOres") -- that many of every Camp 1 ore into the ore bank
			if devOres then
				plr:SetAttribute("DevOres", nil)
				for _, k in { "1.1", "1.2", "1.3", "2.1", "2.2", "2.3" } do s.ores[k] = (s.ores[k] or 0) + devOres end
				sendState(s)
			end
			local devGems = plr:GetAttribute("DevGems")
			if devGems then
				plr:SetAttribute("DevGems", nil)
				s.gems += devGems
				sendState(s)
			end
			local devRow = plr:GetAttribute("DevRow") -- dig a pocket at that row under the entrance and go there
			if devRow and hrp then
				plr:SetAttribute("DevRow", nil)
				for r = devRow - 2, devRow do
					for c = E1, E1 + 1 do for d = E2, E2 + 1 do
						s.mods[keyOf(r, c, d)] = "air"
						local p = s.parts[keyOf(r, c, d)]
						if p then p:Destroy(); s.parts[keyOf(r, c, d)] = nil end
					end end
				end
				hrp.CFrame = CFrame.new(cellPos(s, devRow, E1, E2) + Vector3.new(B / 2, 0, B / 2))
				s.pr = -99
			end
			local devCave = plr:GetAttribute("DevCave") -- go to the first open cave floor at or below that row
			if devCave and hrp then
				plr:SetAttribute("DevCave", nil)
				local best
				for r = devCave, math.min(devCave + 60, ROWS - 1) do
					for c = 2, W - 1 do
						for d = 2, W - 1 do
							if not best and genAt(s, keyOf(r, c, d), r, c, d) == "air" and genAt(s, keyOf(r - 1, c, d), r - 1, c, d) == "air" and not isOpen(kindAt(s, r + 1, c, d)) then
								best = { r, c, d }
							end
						end
					end
					if best then break end
				end
				if best then
					hrp.CFrame = CFrame.new(cellPos(s, best[1], best[2], best[3]) + Vector3.new(0, 1, 0))
					plr:SetAttribute("InMine", true)
					s.pr = -99
				end
			end
			local devEggs = plr:GetAttribute("DevEggs")
			if devEggs then
				plr:SetAttribute("DevEggs", nil)
				s.eggs += devEggs
				sendState(s)
			end
		end
		if s.mg and workspace:GetServerTimeNow() > s.mg.deadline then -- a minigame left unfinished pays what it earned (Vein Rush: Chipped)
			finishMinigame(s)
		end
		if hrp and plr:GetAttribute("InCave") then -- the camp rings (CMP-01) bank the unbanked ore
			local camp = C.campAt(hrp.Position)
			if plr:GetAttribute("Camp") ~= camp then plr:SetAttribute("Camp", camp) end -- 1 or 2 inside a ring, nil out in the caves
			if camp and s.bag > 0 then
				s.tips.banked = true -- the torch dims and gloomlings come only after the first bank (the Gloom)
				sell(s)
			end
		end
		local inCaveSpace = hrp and C.CAVES_ON and ((hrp.Position - C.CAVE_ORIGIN).Magnitude < 600 or (hrp.Position - C.CAVE2_ORIGIN).Magnitude < 600) -- terrain_doctor 2026-11-28: a test teleport into the caves without InCave grew old mine cubes in the canyon
		if hrp and not plr:GetAttribute("InCave") and not inCaveSpace then
			local r, c, d = cellOf(s, hrp.Position)
			if r ~= s.pr or c ~= s.pc or d ~= s.pd then
				s.pr, s.pc, s.pd = r, c, d
				refresh(s)
			end
			for i = #s.shrines, 1, -1 do
				local sh, q = s.shrines[i], hrp.Position
				if q.X > sh.lo.X and q.X < sh.hi.X and q.Z > sh.lo.Z and q.Z < sh.hi.Z and q.Y < sh.lo.Y and q.Y > sh.hi.Y then
					table.remove(s.shrines, i)
					FxR:FireClient(plr, "shrine", sh.pos)
				end
			end
			if s.frenzyUntil > 0 and now > s.frenzyUntil then
				s.frenzyUntil = 0
				local newBest = s.combo > s.best
				if newBest then s.best = s.combo end
				FxR:FireClient(plr, "frenzyEnd", s.bank, s.combo, newBest)
			end
			if r >= 1 then -- the crew digs next to you in the mine
				for i, pet in s.pets do
					local stats = C.PETS[pet.name]
					if now >= pet.next and s.bag < cap(s) then
						pet.next = now + stats[4]
						for _, o in PET_SCAN do
							local rr, cc, dd = r + o[1], c + o[2], d + o[3]
							local kind = kindAt(s, rr, cc, dd)
							local p = s.parts[keyOf(rr, cc, dd)]
							if p and not isOpen(kind) and not UNBREAKABLE[kind] then
								FxR:FireClient(plr, "petDig", i, p)
								hit(s, rr, cc, dd, stats[3], pet.name)
								break
							end
						end
					end
				end
			end
		end
	end
end
