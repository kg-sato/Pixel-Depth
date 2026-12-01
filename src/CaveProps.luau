-- CaveProps (ServerScriptService.CaveProps): set dressing for the mine caves (night of 2026-11-16, the owner: "add props and
-- fine tune small details using the reference -> demo -> final product workflow while matching our new coloring, detail and
-- themes"; Gemini: "the caves look bare"). Reference: art/refs_props/props_flux_s12.png (local FLUX): cyan crystal clusters,
-- magenta glow mushrooms, timber supports with lanterns, hanging roots with glowing bulbs, rubble with gems, glow pebbles,
-- an old cart on a rail stub, all on obsidian-plum rock.
-- Props stand against the walls (a free floor spot with a wall within a few studs), never in the middle of a passage, and
-- keep away from the camps, deposits, shrines, nests, gates and the Clay hall. Display only: nothing collides except the
-- support posts, nothing can be clicked, raycasts pass through (CanQuery off). Bases sink into the floor (no coplanar faces).
--   CaveProps.build(caves)   -> the folder Caves.Props
local M = {}

local OBSIDIAN, PLUM, VIOLET = Color3.fromRGB(22, 8, 30), Color3.fromRGB(36, 17, 56), Color3.fromRGB(155, 31, 232)
local MAGENTA, CYAN, LAV = Color3.fromRGB(255, 0, 127), Color3.fromRGB(0, 240, 255), Color3.fromRGB(196, 170, 255)
local WOOD, CREAM, AMBER = Color3.fromRGB(92, 58, 44), Color3.fromRGB(240, 222, 214), Color3.fromRGB(255, 176, 72)

-- which props each cave theme gets, as weights
local MIX = {
	grotto = { crystal = 2, pebbles = 3, rubble = 3, roots = 1 }, -- directive v14 (Gemini: crystal spam on the walking floor): fewer crystals
	mush = { mushrooms = 6, pebbles = 2, roots = 2 },
	tunnel = { support = 4, rubble = 3, cart = 1, crystal = 1 },
	squeeze = { rubble = 3, roots = 3, crystal = 2, pebbles = 1 },
	chasm = { crystal = 2, roots = 2, rubble = 2 },
}
M.MIX = MIX
M.CHANCE = 0.6 -- of a floor slab getting a prop (when it has a wall near one edge); 0.85 cluttered the floor (Gemini v14p2_r5)
M.KEEP_OUT = 11 -- studs from deposits, shrines, nests, gates and the camp
M.MAX_LIGHTS = 24
-- low-poly meshes (design3d/cave_props.py, ids in design3d/out/props/ids.txt; Gemini n17_r1: the block-built props read as
-- crude voxel steps). Loaded once from the owner's uploads; if a load fails, that prop falls back to the part-built version.
M.MESH = { crystal = { 104563237686070, 101580352907109, 80182315006407 }, mushrooms = { 74992751047015, 139797019027904 }, rubble = { 118720837194462, 115340167637774 } }
M.HEIGHT = { crystal = 8.5, mushrooms = 6.2, rubble = 2.8 } -- studs tall once placed (the cave's 4-stud cells)
M.SCALE = { crystal = 1.55, mushrooms = 1.8, rubble = 1.7, pebbles = 1.4 } -- roots, supports and carts are built to the room's own size

function M.pick(mix, r) -- weighted pick, r in [0, 1)
	local total = 0
	for _, w in mix do total += w end
	local names = {}
	for n in mix do table.insert(names, n) end
	table.sort(names) -- pairs order is not fixed: sort so a seed always gives the same pick
	local x = r * total
	for _, n in names do
		x -= mix[n]
		if x < 0 then return n end
	end
	return names[#names]
end

function M.build(caves)
	local folder = Instance.new("Folder")
	folder.Name = "Props"
	local rng = Random.new(20261116)
	local lights = 0
	local function part(parent, size, cf, color, mat, props)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat or Enum.Material.SmoothPlastic
		for k, v in props or {} do p[k] = v end
		p.Parent = parent
		return p
	end
	local function light(p, color, range, b)
		if lights >= M.MAX_LIGHTS then return end
		lights += 1
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = color, range, b, false
		l.Parent = p
	end

	-- the builders: each takes a model, the base CFrame (on the floor, facing out of the wall) and the rng
	local B = {}
	function B.crystal(m, base)
		local col = rng:NextNumber() < 0.75 and CYAN or LAV
		local n = rng:NextInteger(3, 5)
		for i = 1, n do
			local h = (i == 1 and 4.5 or 1.6 + rng:NextNumber() * 2.4) * (0.8 + rng:NextNumber() * 0.4)
			local w = h * 0.26
			local off = i == 1 and Vector3.zero or Vector3.new(rng:NextNumber(-1.4, 1.4), 0, rng:NextNumber(-1.2, 0.6))
			local tilt = i == 1 and CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, math.rad(rng:NextNumber(-10, 10))) or CFrame.Angles(math.rad(rng:NextNumber(-30, 30)), rng:NextNumber(0, 6), math.rad(rng:NextNumber(-34, 34)))
			local cf = base * CFrame.new(off) * tilt * CFrame.new(0, h / 2 - 0.3, 0)
			part(m, Vector3.new(w, h, w), cf * CFrame.Angles(0, math.rad(45), 0), col:Lerp(OBSIDIAN, 0.35), Enum.Material.Glass, { Transparency = 0.2, Reflectance = 0.15 }) -- a deep tinted shell: pale glass read as milky ice under the Realistic light
			part(m, Vector3.new(w * 0.62, h * 0.86, w * 0.62), cf * CFrame.new(0, -h * 0.04, 0), col, Enum.Material.Neon) -- the light inside
			part(m, Vector3.new(w * 0.72, w * 0.72, w * 0.72), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), col:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Glass, { Transparency = 0.3 }) -- the pointed tip
		end
		part(m, Vector3.new(2.6, 0.5, 2.2), base * CFrame.new(0, 0.05, -0.2) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), PLUM, Enum.Material.Slate) -- the rock it grows from
		light(m:GetChildren()[2], col, 14, 0.9)
	end
	function B.mushrooms(m, base)
		for i = 1, rng:NextInteger(2, 4) do
			local s = i == 1 and 1.6 or 0.6 + rng:NextNumber() * 0.7
			local at = base * CFrame.new(i == 1 and 0 or rng:NextNumber(-1.8, 1.8), 0, i == 1 and 0 or rng:NextNumber(-1.2, 1)) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(rng:NextNumber(-8, 8)))
			local stem = 2.2 * s
			part(m, Vector3.new(0.5 * s, stem, 0.5 * s), at * CFrame.new(0, stem / 2 - 0.2, 0), CREAM, Enum.Material.SmoothPlastic)
			local capCol = rng:NextNumber() < 0.8 and MAGENTA or VIOLET
			local cap = part(m, Vector3.new(2.2 * s, 0.7 * s, 2.2 * s), at * CFrame.new(0, stem - 0.1, 0), capCol, Enum.Material.SmoothPlastic)
			part(m, Vector3.new(1.4 * s, 0.6 * s, 1.4 * s), at * CFrame.new(0, stem + 0.35 * s, 0) * CFrame.Angles(0, math.rad(45), 0), capCol:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.SmoothPlastic)
			part(m, Vector3.new(1.9 * s, 0.12, 1.9 * s), at * CFrame.new(0, stem - 0.5 * s, 0), capCol, Enum.Material.Neon, { Transparency = 0.25 }) -- the glowing gills under the cap
			for _ = 1, 3 do -- pale spots on the cap
				local a = rng:NextNumber(0, 6.28)
				part(m, Vector3.new(0.3, 0.3, 0.3) * s, at * CFrame.new(math.cos(a) * 0.7 * s, stem + 0.25 * s, math.sin(a) * 0.7 * s), CREAM, Enum.Material.Neon)
			end
			if i == 1 then light(cap, MAGENTA, 12, 0.8) end
		end
	end
	function B.support(m, base) -- two posts and a beam against the wall, a lantern hanging from the beam
		local w = rng:NextNumber(5, 7)
		for _, x in { -w / 2, w / 2 } do
			part(m, Vector3.new(0.9, 9, 0.9), base * CFrame.new(x, 4.3, 0.2), WOOD, Enum.Material.WoodPlanks, { CanCollide = true })
		end
		part(m, Vector3.new(w + 1.4, 0.9, 1.1), base * CFrame.new(0, 8.6, 0.2) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-3, 3))), WOOD:Lerp(OBSIDIAN, 0.15), Enum.Material.WoodPlanks)
		local hang = base * CFrame.new(rng:NextNumber(-1, 1), 6.6, -0.6)
		part(m, Vector3.new(0.08, 1.6, 0.08), hang * CFrame.new(0, 1.1, 0), Color3.fromRGB(60, 50, 70), Enum.Material.Metal)
		part(m, Vector3.new(0.75, 0.15, 0.75), hang * CFrame.new(0, 0.42, 0), Color3.fromRGB(70, 50, 40), Enum.Material.Metal)
		part(m, Vector3.new(0.75, 0.15, 0.75), hang * CFrame.new(0, -0.42, 0), Color3.fromRGB(70, 50, 40), Enum.Material.Metal)
		local core = part(m, Vector3.new(0.5, 0.7, 0.5), hang, AMBER, Enum.Material.Neon)
		light(core, AMBER, 13, 0.5)
	end
	function B.rubble(m, base)
		for _ = 1, rng:NextInteger(5, 8) do
			local s = rng:NextNumber(0.6, 1.5)
			part(m, Vector3.new(s, s * 0.8, s), base * CFrame.new(rng:NextNumber(-1.6, 1.6), s * 0.25, rng:NextNumber(-1.2, 0.8)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), rng:NextNumber(0, 1)), PLUM:Lerp(VIOLET, rng:NextNumber(0, 0.25)), Enum.Material.Slate)
		end
		for _ = 1, rng:NextInteger(1, 3) do -- a few gems caught in it
			local g = rng:NextNumber() < 0.5 and CYAN or MAGENTA
			part(m, Vector3.new(0.35, 0.35, 0.35), base * CFrame.new(rng:NextNumber(-1.4, 1.4), 0.55, rng:NextNumber(-1, 0.6)) * CFrame.Angles(math.rad(45), rng:NextNumber(0, 6), math.rad(45)), g, Enum.Material.Neon)
		end
	end
	function B.pebbles(m, base) -- glowing pebbles scattered on the floor, the reference's little cyan and amber dots
		for _ = 1, rng:NextInteger(5, 9) do
			local g = rng:NextNumber() < 0.7 and CYAN or AMBER
			local s = rng:NextNumber(0.22, 0.45)
			part(m, Vector3.new(s, s, s), base * CFrame.new(rng:NextNumber(-3, 3), 0.02, rng:NextNumber(-3, 1.5)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), 0), g, Enum.Material.Neon, { Transparency = 0.1 })
		end
	end
	function B.cart(m, base) -- an old cart on a short rail stub, tipped a little
		local r = base * CFrame.Angles(0, math.rad(90 + rng:NextNumber(-12, 12)), 0)
		for _, x in { -1.1, 1.1 } do part(m, Vector3.new(0.25, 0.25, 8), r * CFrame.new(x, 0.05, 0), Color3.fromRGB(80, 70, 90), Enum.Material.Metal) end
		for z = -3.5, 3.5, 1.4 do part(m, Vector3.new(3.2, 0.25, 0.5), r * CFrame.new(0, -0.08, z), WOOD, Enum.Material.WoodPlanks) end
		local body = r * CFrame.new(0, 1.35, rng:NextNumber(-1.5, 1.5)) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-5, 5)))
		part(m, Vector3.new(2.8, 1.6, 3.6), body, WOOD:Lerp(PLUM, 0.2), Enum.Material.WoodPlanks)
		part(m, Vector3.new(2.4, 0.4, 3.2), body * CFrame.new(0, 0.7, 0), Color3.fromRGB(60, 40, 80), Enum.Material.Slate) -- rock heaped inside
		part(m, Vector3.new(0.5, 0.5, 0.5), body * CFrame.new(0.5, 1.0, 0.4) * CFrame.Angles(math.rad(45), 0, math.rad(45)), CYAN, Enum.Material.Neon)
		for _, x in { -1.3, 1.3 } do
			for _, z in { -1.2, 1.2 } do
				part(m, Vector3.new(0.3, 0.9, 0.9), body * CFrame.new(x, -0.8, z), Color3.fromRGB(70, 60, 80), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
			end
		end
	end
	function B.roots(m, base, ceilY) -- roots of the World Tree hang from the ceiling, each with a glowing bulb
		if not ceilY then return B.rubble(m, base) end
		local top = ceilY + 1.4 -- 1.4 (was 0.5) into the rock: a strand off the ray's spot under a stepped ceiling hung free (seed audit p3m, 2026-12-01)
		local caves, rock = workspace:FindFirstChild("Caves"), {}
		for _, n in { "Walls", "Floor", "Ceiling" } do local f = caves and caves:FindFirstChild(n) if f then table.insert(rock, f) end end
		local rpR = RaycastParams.new()
		rpR.FilterType, rpR.FilterDescendantsInstances = Enum.RaycastFilterType.Include, rock
		local placed = 0
		for i = 1, rng:NextInteger(2, 4) do
			local x, z = rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.6, 0.6)
			local len = math.min(top - base.Position.Y - 3, rng:NextNumber(4, 9))
			if len < 2 then break end
			local p0 = base * CFrame.new(x, 0, z)
			-- each strand needs the roof right over it and open air down its length: one that ran into a rock ledge lost its lower
			-- pieces to the tidy pass and left the top piece loose (seed audit p3o, 2026-12-01)
			local at = (p0 * CFrame.new(0, ceilY - base.Position.Y - 0.3, 0)).Position
			if not workspace:Raycast(at, Vector3.new(0, 1.6, 0), rpR) or workspace:Raycast(at, Vector3.new(0, -(len + 0.6), 0), rpR) then continue end
			placed += 1
			local y0 = top - base.Position.Y
			local segs = 3
			for k = 1, segs do -- a root in three kinked pieces
				local a, b = y0 - len * (k - 1) / segs, y0 - len * k / segs
				local dx = math.sin(k * 1.7 + i) * 0.1 -- 0.1 (was 0.25): a bigger kink moved a segment off the next one by more than their half widths, so the top piece hung loose (seed audit p3n)
				part(m, Vector3.new(0.35 - k * 0.06, (a - b) + 0.2, 0.35 - k * 0.06), p0 * CFrame.new(dx, (a + b) / 2, 0) * CFrame.Angles(0, 0, math.rad(dx * 30)), Color3.fromRGB(70, 46, 60), Enum.Material.Wood)
			end
			local bulb = part(m, Vector3.new(0.55, 0.7, 0.55), p0 * CFrame.new(math.sin(segs * 1.7 + i) * 0.25, y0 - len - 0.3, 0), CYAN, Enum.Material.Neon)
			if placed == 1 then light(bulb, CYAN, 10, 0.5) end
		end
		if placed == 0 then return B.rubble(m, base) end
	end
	M.B = B

	-- the mesh templates, loaded once
	local templates = {}
	for kind, ids in M.MESH do
		for _, id in ids do
			local ok, raw = pcall(function() return game:GetService("InsertService"):LoadAsset(id) end)
			if ok and raw then
				local m = Instance.new("Model")
				for _, d in raw:GetDescendants() do
					if d:IsA("MeshPart") then
						d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
						local sa = d:FindFirstChildOfClass("SurfaceAppearance") if sa then sa:Destroy() end
						d.TextureID = ""
						d.Parent = m
					end
				end
				raw:Destroy()
				if #m:GetChildren() > 0 then
					templates[kind] = templates[kind] or {}
					table.insert(templates[kind], m)
				end
			end
		end
	end
	local LOOK = { -- each mesh part's look by its name (the roles in design3d/cave_props.py)
		Shell = function(p, c) p.Material, p.Color, p.Transparency, p.Reflectance = Enum.Material.Glass, c:Lerp(OBSIDIAN, 0.12), 0.3, 0.15 end,
		Core = function(p, c) p.Material, p.Color = Enum.Material.Neon, c:Lerp(Color3.new(0, 0, 0), 0.3) end, -- full neon (at 0.25 see-through the crystals went dull teal); 30% darker since directive v14 (Gemini: blinding crystal bloom)
		Rock = function(p) p.Material, p.Color = Enum.Material.Slate, PLUM:Lerp(VIOLET, 0.12) end,
		Cap = function(p, c) p.Material, p.Color = Enum.Material.SmoothPlastic, c end,
		Gill = function(p, c) p.Material, p.Color = Enum.Material.Neon, c:Lerp(Color3.new(1, 1, 1), 0.2) end,
		Stem = function(p) p.Material, p.Color = Enum.Material.SmoothPlastic, CREAM end,
		Spot = function(p) p.Material, p.Color = Enum.Material.Neon, CREAM end,
		Gem = function(p, c) p.Material, p.Color = Enum.Material.Neon, c end,
	}
	local function fromMesh(kind, m, base)
		local list = templates[kind]
		if not list then return false end
		local t = list[rng:NextInteger(1, #list)]:Clone()
		local col = kind == "crystal" and (rng:NextNumber() < 0.75 and CYAN or LAV) or kind == "mushrooms" and (rng:NextNumber() < 0.8 and MAGENTA or VIOLET) or (rng:NextNumber() < 0.5 and CYAN or MAGENTA)
		for _, p in t:GetChildren() do
			local f = LOOK[p.Name]
			if f then f(p, col) end
			p.Parent = m
		end
		t:Destroy()
		local cf, size = m:GetBoundingBox()
		m.WorldPivot = cf * CFrame.new(0, -size.Y / 2, 0) -- the foot
		local k = M.HEIGHT[kind] * (0.8 + rng:NextNumber() * 0.4) / size.Y
		m:ScaleTo(k)
		m:PivotTo(base * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.new(0, -0.25, 0)) -- sunk a little into the floor
		if kind ~= "rubble" then -- a soft pool of its light on the floor round its foot (the reference's glowing ground)
			local r = M.HEIGHT[kind] * 0.9
			part(m, Vector3.new(0.12, r, r), base * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.pi / 2), col, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.82 })
		end
		local lit = m:FindFirstChild("Core") or m:FindFirstChild("Gill") or m:FindFirstChild("Gem")
		if lit then light(lit, col, kind == "rubble" and 8 or 14, kind == "rubble" and 0.35 or 0.55) end
		return true
	end

	-- where props may not go
	local keep = {}
	for _, name in { "Deposits", "Shrines", "Nests", "Gate", "Camp", "Altar", "Ziplines", "Clay" } do
		local f = caves:FindFirstChild(name)
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("BasePart") and (d.Parent == f or d.Parent.Parent == f) then table.insert(keep, d.Position) end
			end
		end
	end
	local landing = caves:FindFirstChild("LiftLanding", true)
	if landing then table.insert(keep, landing.Position) end
	local lanes = {} -- Cave v2: the narrow passages' middle lines (Spot markers in order), a prop never stands within 3.5 studs of them
	for _, v in caves:GetChildren() do
		if v:IsA("ObjectValue") and string.sub(v.Name, 1, 5) == "Spot_" and v.Value then table.insert(lanes, v.Value.WorldPosition) end
	end
	local function clear(pos)
		for _, k in keep do
			if (k - pos).Magnitude < M.KEEP_OUT then return false end
		end
		return true
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { caves:FindFirstChild("Walls"), caves:FindFirstChild("Floor"), caves:FindFirstChild("Ceiling") }
	local floor = caves:FindFirstChild("Floor")
	local bosses = {} -- 2026-11-28 (show1128f): crystals by the Root Warden glared white across the boss stance; near a boss they are petrified
	local gate = caves:FindFirstChild("Gate")
	for _, d in gate and gate:GetChildren() or {} do if d:IsA("Model") then table.insert(bosses, d:GetPivot().Position) end end
	local function nearBoss(p) for _, b in bosses do if (b - p).Magnitude < 40 then return true end end return false end
	local function petrify(m) -- dark stone, a faint fissure glow (light 0.3 at most), no glow pool on the floor
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon and d.Transparency > 0.5 then d:Destroy()
			elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then d.Material, d.Color, d.Transparency = Enum.Material.Slate, d.Color:Lerp(Color3.new(0, 0, 0), 0.72), 0
			elseif d:IsA("BasePart") and d.Material == Enum.Material.Glass then d.Material, d.Color, d.Transparency, d.Reflectance = Enum.Material.Slate, Color3.fromRGB(62, 50, 50), 0, 0
			elseif d:IsA("PointLight") then d.Brightness, d.Range = math.min(d.Brightness, 0.3), math.min(d.Range, 10) end
		end
	end
	local placed = {}
	local count = 0
	for _, f in floor and floor:GetChildren() or {} do
		local mix = MIX[f:GetAttribute("Theme") or ""]
		local layer = caves:GetAttribute("Layer") or 1
		if mix and layer >= 3 then -- deeper layers have no World Tree roots and no timber: crystals, rubble and pebbles only (Cave v2, 2026-11-19)
			mix = { crystal = 2, rubble = 4, pebbles = 2 }
		end
		if mix and f:IsA("BasePart") and rng:NextNumber() < M.CHANCE then
			local topY = f.Position.Y + f.Size.Y / 2
			local spot = Vector3.new(f.Position.X + rng:NextNumber(-0.35, 0.35) * f.Size.X, topY, f.Position.Z + rng:NextNumber(-0.35, 0.35) * f.Size.Z)
			local down = workspace:Raycast(spot + Vector3.new(0, 6, 0), Vector3.new(0, -9, 0), rp)
			if down and down.Instance.Parent == floor and down.Normal.Y > 0.9 then
				spot = down.Position
				local wallDir, wallDist
				for a = 0, 315, 45 do -- the nearest wall at knee height
					local d = Vector3.new(math.cos(math.rad(a)), 0, math.sin(math.rad(a)))
					local hit = workspace:Raycast(spot + Vector3.new(0, 2, 0), d * 7, rp)
					if hit and (not wallDist or hit.Distance < wallDist) then wallDir, wallDist = d, hit.Distance end
				end
				local near = false
				for _, q in placed do if (q - spot).Magnitude < 7 then near = true break end end -- 7 studs apart (Gemini n17_r4: the floor round each prop still bare)
				local roomy = wallDist and wallDist > 1.2 -- a prop needs space between the wall and the walking lane, or it lands in the lane
				for _, q in lanes do if (q - spot).Magnitude < 6 then roomy = false break end end -- the place markers stand where players arrive and look round: no prop in the face
				if wallDir and not near and roomy and clear(spot) then
					local kind = M.pick(mix, rng:NextNumber())
					local at = spot + wallDir * math.max(wallDist - 1.6, 0) -- against the wall, not in the passage (Gemini: 3.5-stud lane clearance)
					local base = CFrame.lookAt(at, at - wallDir) * CFrame.new(0, -0.15, 0) -- facing out of the wall; sunk into the floor
					local ceil = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, 40, 0), rp)
					local m = Instance.new("Model")
					m.Name = "Prop_" .. kind
					m.Parent = folder
					local meshed = fromMesh(kind, m, base)
					if meshed and (kind == "rubble" or kind == "crystal") then B.pebbles(m, base) end -- loose glowing grit round the foot (Gemini n17_r3: lone props on bare floor)
					if meshed and kind == "mushrooms" and templates.mushrooms then -- two little ones beside the big one
						for _ = 1, 2 do
							local side = base * CFrame.new((rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(3.2, 4.6), 0, rng:NextNumber(-1.5, 1.5)) -- clear of the big one's stem
							local sm = Instance.new("Model")
							sm.Parent = m
							if fromMesh("mushrooms", sm, side) then sm:ScaleTo(sm:GetScale() * 0.45) end
						end
					end
					if not meshed then B[kind](m, base, ceil and ceil.Position.Y or nil) end
					if not meshed and M.SCALE[kind] then -- built at person size, then grown to the cave's chunky scale (4-stud cells): at 1x they read as crumbs
						m.WorldPivot = base
						m:ScaleTo(M.SCALE[kind])
					end
					if kind == "crystal" and nearBoss(at) then petrify(m) end
					table.insert(placed, spot)
					count += 1
				end
			end
		end
	end
	folder.Parent = caves
	folder:SetAttribute("Count", count)
	return folder
end

-- Micro-vignettes (directive v13 phase 4, vault Research/3D and Art/Environmental Storytelling and Cave Craft (2026-11-20),
-- story01): one small scene per main route in Camp 1's caves, showing who mined here before, never in the way:
--   * by the Deep Gate: a cracked miner's helmet on its side, its lamp dead
--   * in the Old Tube: a knocked-over survey tripod and a lantern lying in the dust
--   * in the Canyon: chalk tally marks scratched on the wall (|||| / and |||)
--   * at the branch mouths (B1..B5): a boulder with a PeekSpot behind it, where Shared.MuckPeeks lets a light-shy Muck-Pup
--     peek over and duck when the torch sweeps across it
-- Display only: nothing collides or can be clicked; bases sink into the floor (no coplanar faces).
function M.vignettes(caves, C)
	local folder = Instance.new("Folder")
	folder.Name = "Vignettes"
	folder.Parent = caves
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { folder }
	local function spotAt(name)
		for _, a in workspace.Terrain:GetChildren() do
			if a.Name == "Spot_" .. name and a:IsA("Attachment") and (a.WorldPosition - C.CAVE_ORIGIN).Magnitude < 420 then return a.WorldPosition end
		end
	end
	local function floorAt(p)
		local r = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -30, 0), rp)
		return r and r.Position
	end
	local rpWall = RaycastParams.new() -- walls only: a chalk tally drawn on a boulder or a prop hung in the air once the tidy pass cleared it (aud4)
	rpWall.FilterType = Enum.RaycastFilterType.Include
	rpWall.FilterDescendantsInstances = { caves:FindFirstChild("Walls"), caves:FindFirstChild("Ramps") }
	local function wallNear(p)
		local best
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			local r = workspace:Raycast(p, Vector3.new(math.cos(a), 0, math.sin(a)) * 26, rpWall)
			if r and (not best or r.Distance < best.Distance) then best = r end
		end
		return best
	end
	local function prop(name, size, cf, color, extra)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Anchored = name, size, cf, color, true
		p.CanCollide, p.CanQuery, p.CanTouch, p.TopSurface, p.BottomSurface = false, false, false, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		for k, v in extra or {} do p[k] = v end
		p.Parent = folder
		return p
	end
	local made = 0
	-- the cracked helmet by the Deep Gate
	local gate = caves:FindFirstChild("Gate", true)
	local gp = gate and (gate:IsA("Model") and gate:GetBoundingBox().Position or (gate:IsA("BasePart") and gate.Position)) or spotAt("SumpGate")
	if gate and gate:IsA("Folder") then
		local sum, n = Vector3.zero, 0
		for _, d in gate:GetDescendants() do if d:IsA("BasePart") then sum += d.Position n += 1 end end
		gp = n > 0 and sum / n or gp
	end
	local f = gp and floorAt(gp + Vector3.new(5.5, 2, 3))
	if f then
		-- a voxel miner's helmet tipped on its side: a stepped dome (three discs), a wide brim, a dead lamp, a dark crack
		local base = CFrame.new(f + Vector3.new(0, 0.62, 0)) * CFrame.Angles(0, 0.7, math.rad(72))
		local UP = CFrame.Angles(0, 0, math.pi / 2)
		local OCHRE, OCHRE_D = Color3.fromRGB(214, 168, 64), Color3.fromRGB(170, 128, 44)
		prop("HelmetBrim", Vector3.new(0.14, 1.9, 1.9), base * CFrame.new(0, -0.05, 0) * UP, OCHRE_D, { Shape = Enum.PartType.Cylinder })
		prop("Helmet", Vector3.new(0.5, 1.4, 1.4), base * CFrame.new(0, 0.26, 0) * UP, OCHRE, { Shape = Enum.PartType.Cylinder })
		prop("HelmetDome", Vector3.new(0.32, 1.05, 1.05), base * CFrame.new(0, 0.66, 0) * UP, OCHRE, { Shape = Enum.PartType.Cylinder })
		prop("HelmetCap", Vector3.new(0.18, 0.6, 0.6), base * CFrame.new(0, 0.88, 0) * UP, OCHRE_D, { Shape = Enum.PartType.Cylinder })
		prop("HelmetLamp", Vector3.new(0.3, 0.42, 0.42), base * CFrame.new(0, 0.34, -0.72) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(96, 92, 84), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Glass, Transparency = 0.2 })
		prop("HelmetCrack", Vector3.new(0.07, 0.75, 0.1), base * CFrame.new(0.2, 0.5, 0.66) * CFrame.Angles(0, 0, 0.5), Color3.fromRGB(40, 26, 18))
		prop("HelmetCrack", Vector3.new(0.07, 0.4, 0.1), base * CFrame.new(-0.05, 0.62, 0.6) * CFrame.Angles(0, 0, -0.6), Color3.fromRGB(40, 26, 18))
		-- its owner's pickaxe dropped beside it, the head chipped (Gemini v13 round 1: tell the rest of the story)
		local pick = CFrame.new(f + Vector3.new(1.6, 0.11, -0.9)) * CFrame.Angles(0, 2.2, 0)
		prop("PickHandle", Vector3.new(0.2, 0.2, 2.3), pick, Color3.fromRGB(128, 84, 50), { Material = Enum.Material.Wood })
		prop("PickHead", Vector3.new(1.5, 0.26, 0.3), pick * CFrame.new(0, 0.03, -1.1), Color3.fromRGB(112, 110, 122), { Material = Enum.Material.Metal })
		prop("PickTip", Vector3.new(0.4, 0.2, 0.22), pick * CFrame.new(-0.88, 0.0, -1.1) * CFrame.Angles(0, 0, 0.35), Color3.fromRGB(92, 90, 102), { Material = Enum.Material.Metal })
		made += 1
	end
	-- the fallen tripod and lantern in the Old Tube
	local ot = spotAt("OldTube")
	f = ot and floorAt(ot + Vector3.new(-3, 0, 2))
	if f then
		local c = CFrame.new(f) * CFrame.Angles(0, 1.1, 0)
		for k = 0, 2 do -- three legs fallen in a loose sheaf
			prop("TripodLeg", Vector3.new(0.18, 0.18, 3.4), c * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, k * 0.22 - 0.22, 0) * CFrame.new(0, 0, 1.4), Color3.fromRGB(120, 86, 58))
		end
		prop("TripodHead", Vector3.new(0.5, 0.35, 0.5), c * CFrame.new(0, 0.2, -0.3), Color3.fromRGB(176, 140, 70), { Material = Enum.Material.Metal })
		local lc = c * CFrame.new(1.4, 0.32, 0.8) * CFrame.Angles(0, 0, math.pi / 2) -- the lantern on its side
		prop("LostLantern", Vector3.new(0.6, 0.8, 0.6), lc, Color3.fromRGB(255, 196, 120), { Material = Enum.Material.Glass, Transparency = 0.35 })
		prop("LostLanternCap", Vector3.new(0.7, 0.16, 0.7), lc * CFrame.new(0, 0.46, 0), Color3.fromRGB(60, 52, 60), { Material = Enum.Material.Metal })
		local ember = prop("LostLanternWick", Vector3.new(0.16, 0.16, 0.16), lc, Color3.fromRGB(255, 140, 60), { Material = Enum.Material.Neon })
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 160, 80), 7, 0.35, false -- nearly out
		l.Parent = ember
		made += 1
	end
	-- chalk tallies on the Canyon wall
	local cy = spotAt("Canyon")
	local w = cy and wallNear(cy + Vector3.new(0, 1.5, 0))
	if w then
		local n = w.Normal
		local right = n:Cross(Vector3.yAxis).Magnitude > 0.1 and n:Cross(Vector3.yAxis).Unit or Vector3.xAxis
		local at = w.Position + n * 0.06
		local chalk = Color3.fromRGB(236, 232, 220)
		local function mark(off, len, tilt)
			local p = at + right * off
			prop("Chalk", Vector3.new(0.08, len, 0.02), CFrame.lookAt(p, p + n) * CFrame.Angles(0, 0, tilt or 0), chalk, { Material = Enum.Material.SmoothPlastic, Transparency = 0.1 })
		end
		for k = 0, 3 do mark(-1.2 + k * 0.22, 0.9) end
		mark(-0.87, 1.15, math.rad(62)) -- the fifth stroke across
		for k = 0, 2 do mark(0.3 + k * 0.22, 0.9) end
		made += 1
	end
	-- Muck-Pup peek spots at the branch mouths: a boulder to hide behind, the spot behind it (wall side)
	for _, b in { "B1", "B2", "B3", "B4", "B5" } do
		local sp = spotAt(b)
		local fl = sp and floorAt(sp)
		local wl = sp and wallNear(sp)
		if fl and wl then
			local toWall = (wl.Position - sp) * Vector3.new(1, 0, 1)
			if toWall.Magnitude > 3 then
				local dir = toWall.Unit
				local rockAt = fl + dir * math.min(toWall.Magnitude - 2.5, 8)
				local rockFloor = floorAt(rockAt) or rockAt
				prop("PeekRock", Vector3.new(2.6, 1.9, 1.8), CFrame.lookAt(rockFloor + Vector3.new(0, 0.75, 0), rockFloor + Vector3.new(0, 0.75, 0) + dir), Color3.fromRGB(46, 30, 60), { Material = Enum.Material.Slate, CanCollide = true })
				local a = Instance.new("Attachment")
				a.Name = "PeekSpot"
				a.WorldPosition = rockFloor + dir * 1.5 + Vector3.new(0, 0.6, 0) -- behind the rock, low
				a:SetAttribute("Top", rockFloor.Y + 1.7) -- the rock's top: the pup peeks just over it
				a:SetAttribute("Face", -dir) -- it looks out, away from the wall
				a.Parent = workspace.Terrain
				made += 1
			end
		end
	end
	folder:SetAttribute("Made", made)
	return folder
end

do -- self-check: the weighted pick is stable and covers every name
	assert(M.pick({ a = 1, b = 1 }, 0.1) == "a" and M.pick({ a = 1, b = 1 }, 0.9) == "b", "CaveProps: pick")
	for theme, mix in M.MIX do assert(M.pick(mix, 0.999), theme) end
end
return M
