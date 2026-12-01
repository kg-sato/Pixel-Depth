-- VignetteKit (ServerScriptService.VignetteKit). Master Design Overhaul v2, Phase 3 (2026-12-01): composed story scenes instead
-- of props scattered by clearance rules. CaveKit.dress calls M.place at the end of its pass; each branch end of the layer gets
-- one scene backed against its nearest wall (front away from the rock), its footprint checked with CaveKit's blocked() and
-- sunk 0.15 studs into the floor. Surfaces use the town's pixel textures (Roblox Build Conventions 2026-12-01: planks, iron,
-- stone are Textures on a few parts, not part-built patterns). Lights: one warm (0.35, range 14) or cool accent per scene.
--   camp    the Abandoned Delver's Camp: a pick leaning on the rock, a spilled ore crate, a bedroll, a sputtering lantern
--   grotto  the Crystal Grotto Shrine: a hero spire, three angled shard clusters, a talus skirt, a dark lichen collar
--   wreck   the Collapsed Minecart Wreck: a tipped cart, two bent rails, glowing ore spilled out
--   bay     the Timber Shoring Bay: two props and a cap beam, stacked sleepers, a coiled rope, a hanging chain lantern
local M = {}
local TEX = { planks = 136733596332196, beam = 113295401166112, iron = 134383025955872, stonebrick = 98964967285250, logs = 95402050034854 }
local OAK, OAK_D, IRON, STONE = Color3.fromRGB(110, 74, 50), Color3.fromRGB(72, 48, 36), Color3.fromRGB(66, 62, 74), Color3.fromRGB(92, 82, 96)
local SIDES = { Enum.NormalId.Top, Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

local function part(parent, name, size, cf, color, props, class)
	local p = Instance.new(class or "Part")
	p.Name, p.Anchored, p.Size, p.CFrame, p.Color = name, true, size, cf, color
	p.Material, p.TopSurface, p.BottomSurface = Enum.Material.SmoothPlastic, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanTouch, p.CanQuery = false, false
	for k, v in props or {} do p[k] = v end
	p.Parent = parent
	return p
end
local function skin(p, tex, studs)
	for _, f in SIDES do
		local t = Instance.new("Texture")
		t.Texture, t.Face, t.StudsPerTileU, t.StudsPerTileV = "rbxassetid://" .. TEX[tex], f, studs or 4, studs or 4
		t.Parent = p
	end
	return p
end
local function light(p, color, range, b)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, b, false
	l.Parent = p
end
local DECO = { CanCollide = false, CastShadow = false }

-- every builder: cf = the scene's floor centre, -Z toward the wall it backs onto; returns its footprint (x, z) for the check
M.SIZE = { camp = Vector3.new(7, 4, 4.5), grotto = Vector3.new(6, 7, 4.5), wreck = Vector3.new(8, 3.5, 5), bay = Vector3.new(8, 8, 3.5) }

function M.camp(g, cf)
	local back = cf * CFrame.new(0, 0, -1.6)
	-- the pick leaning on the rock: a long haft and an iron head
	local haft = skin(part(g, "PickHaft", Vector3.new(0.35, 4.2, 0.35), back * CFrame.new(-1.9, 1.9, 0.6) * CFrame.Angles(0.32, 0, 0.1), OAK, DECO), "beam", 2)
	part(haft, "PickHead", Vector3.new(2.4, 0.5, 0.5), haft.CFrame * CFrame.new(0, 1.8, 0), IRON, { Material = Enum.Material.Metal, CanCollide = false })
	-- the spilled crate: tipped on its side, ore tumbling out toward the path
	local crate = skin(part(g, "Crate", Vector3.new(2.2, 1.8, 1.8), cf * CFrame.new(0.4, 0.75, -0.6) * CFrame.Angles(0, 0.35, math.rad(78)), OAK), "planks", 2)
	for i, d in { { 0.2, 0.5, Color3.fromRGB(127, 232, 255) }, { 0.65, 0.95, Color3.fromRGB(255, 196, 80) }, { 1.05, 1.35, Color3.fromRGB(176, 124, 255) } } do -- a chain from the crate's mouth, each piece touching the last
		part(g, "OreSpill", Vector3.new(0.7, 0.55, 0.65), crate.CFrame * CFrame.new(d[1], -0.95 - i * 0.05, d[2]) * CFrame.Angles(0.3 * i, i, 0.2), d[3], { Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false })
	end
	-- the bedroll and a sputtering brass lantern on the floor
	part(g, "Bedroll", Vector3.new(1.2, 0.5, 3.2), cf * CFrame.new(-1.0, 0.1, 0.4) * CFrame.Angles(0, -0.2, 0), Color3.fromRGB(120, 70, 88), { Material = Enum.Material.Fabric, CanCollide = false })
	local lamp = part(g, "Lantern", Vector3.new(0.6, 0.9, 0.6), cf * CFrame.new(2.4, 0.3, 0.6), Color3.fromRGB(200, 150, 70), { Material = Enum.Material.Metal, CanCollide = false })
	part(g, "LanternGlow", Vector3.new(0.36, 0.5, 0.36), lamp.CFrame, Color3.fromRGB(255, 180, 90), { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	light(lamp, Color3.fromRGB(255, 170, 90), 16, 0.8) -- 0.8 (was 0.35): the camp read as a black hole in the stills (v1201b)
	crate:SetAttribute("Vignette", "camp")
end

function M.grotto(g, cf)
	local base = cf * CFrame.new(0, 0, -0.8)
	skin(part(g, "Talus", Vector3.new(5.2, 0.8, 3.2), base * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0.1, 0), STONE), "stonebrick", 3)
	part(g, "Lichen", Vector3.new(4.2, 0.2, 2.6), base * CFrame.new(0, 0.72, 0), Color3.fromRGB(58, 40, 72), { Material = Enum.Material.Grass, CanCollide = false })
	local CY = Color3.fromRGB(110, 220, 240)
	local spire = part(g, "Spire", Vector3.new(1.2, 5.6, 1.2), base * CFrame.new(0, 3.4, -0.2) * CFrame.Angles(0, math.rad(45), math.rad(4)), CY, { Material = Enum.Material.Glass, Transparency = 0.1 })
	part(g, "SpireCore", Vector3.new(0.5, 4.6, 0.5), spire.CFrame, Color3.fromRGB(200, 250, 255), { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	for i, d in { { -1.6, 0.3, -0.5 }, { 1.5, -0.35, 0.3 }, { -0.4, 0.55, 0.9 } } do
		local h = 2.4 - i * 0.3
		part(g, "Shard", Vector3.new(0.7, h, 0.7), base * CFrame.new(d[1], 0.7 + h / 2 - 0.3, d[3]) * CFrame.Angles(d[2] * 0.6, i, d[2]), CY:Lerp(Color3.fromRGB(176, 124, 255), i / 4), { Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false })
	end
	light(spire, Color3.fromRGB(120, 220, 255), 16, 0.5)
	spire:SetAttribute("Vignette", "grotto")
end

function M.wreck(g, cf)
	local hull = skin(part(g, "CartHull", Vector3.new(3.2, 1.8, 2.2), cf * CFrame.new(-0.6, 0.9, -0.4) * CFrame.Angles(0.15, 0.4, math.rad(-24)), OAK), "planks", 2)
	part(g, "CartRim", Vector3.new(3.4, 0.25, 2.4), hull.CFrame * CFrame.new(0, 0.95, 0), IRON, { Material = Enum.Material.Metal, CanCollide = false })
	for _, s in { -1, 1 } do
		part(g, "Wheel", Vector3.new(0.3, 1.1, 1.1), hull.CFrame * CFrame.new(s * 1.0, -1.0, 1.15) * CFrame.Angles(0, math.rad(90), 0), IRON, { Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, CanCollide = false })
	end
	for i, s in { -1, 1 } do -- two bent rails: a straight run, then kinked up where the cart jumped them
		local r0 = cf * CFrame.new(s * 0.7 + 1.6, 0.08, 0.2) * CFrame.Angles(0, math.rad(90), 0)
		part(g, "Rail", Vector3.new(0.25, 0.2, 3.6), r0, IRON, { Material = Enum.Material.Metal, CanCollide = false })
		part(g, "RailKink", Vector3.new(0.25, 0.2, 2.0), r0 * CFrame.new(0, 0.35, -2.6) * CFrame.Angles(math.rad(16 + i * 6), 0, 0), IRON, { Material = Enum.Material.Metal, CanCollide = false })
	end
	for i, d in { { 0.6, Color3.fromRGB(255, 196, 80) }, { -0.2, Color3.fromRGB(127, 232, 255) }, { -0.9, Color3.fromRGB(255, 140, 60) } } do -- ore heaped in the tipped hull's mouth, sitting in it
		local o = part(g, "OreSpill", Vector3.new(0.7, 0.6, 0.7), hull.CFrame * CFrame.new(d[1], 0.75, 0.2 * i - 0.3) * CFrame.Angles(i, i * 0.7, 0), d[2], { Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false })
		if i == 1 then light(o, Color3.fromRGB(255, 190, 100), 10, 0.35) end
	end
	hull:SetAttribute("Vignette", "wreck")
end

function M.bay(g, cf)
	local back = cf * CFrame.new(0, 0, -1.1)
	for _, s in { -1, 1 } do skin(part(g, "Prop", Vector3.new(0.9, 7, 0.9), back * CFrame.new(s * 3.2, 3.35, 0), OAK), "logs", 3) end
	local cap = skin(part(g, "CapBeam", Vector3.new(8, 0.9, 1.1), back * CFrame.new(0, 7.1, 0), OAK_D), "beam", 3)
	for k = 0, 2 do -- stacked rail sleepers
		skin(part(g, "Sleeper", Vector3.new(3.2, 0.5, 0.8), cf * CFrame.new(-1.2, 0.2 + k * 0.5, 0.3 + (k % 2) * 0.2) * CFrame.Angles(0, (k - 1) * 0.12, 0), OAK_D), "beam", 2)
	end
	part(g, "Rope", Vector3.new(0.5, 1.6, 1.6), cf * CFrame.new(1.8, 0.2, 0.4) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(176, 140, 96), { Material = Enum.Material.Fabric, Shape = Enum.PartType.Cylinder, CanCollide = false })
	local chain = part(g, "Chain", Vector3.new(0.15, 1.6, 0.15), cap.CFrame * CFrame.new(1.2, -1.25, 0.6), IRON, { Material = Enum.Material.Metal, CanCollide = false })
	local lamp = part(g, "HangLantern", Vector3.new(0.6, 0.9, 0.6), chain.CFrame * CFrame.new(0, -1.2, 0), Color3.fromRGB(200, 150, 70), { Material = Enum.Material.Metal, CanCollide = false })
	part(g, "LanternGlow", Vector3.new(0.36, 0.5, 0.36), lamp.CFrame, Color3.fromRGB(255, 180, 90), { Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	light(lamp, Color3.fromRGB(255, 170, 90), 14, 0.35)
	cap:SetAttribute("Vignette", "bay")
end

-- loose floor pieces (ore, rope, bedroll, crate, the floor lantern, shards, talus) are snapped down onto the rock under each of
-- them, 0.12 studs deep: the scene's floor was sampled at its centre only, and the terrain doctor flags a piece that touches
-- nothing (seed audit p2g)
local SNAP = { PickHaft = true, Rope = true, Bedroll = true, Crate = true, Lantern = true, Shard = true, Talus = true, Sleeper = true }
local function bottomOf(p)
	local cf, sz = p.CFrame, p.Size
	return p.Position.Y - (math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z) / 2
end
local function snap(g, rp)
	for _, q in g:GetDescendants() do
		if q:IsA("BasePart") and SNAP[q.Name] then
			local hit = workspace:Raycast(q.Position + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), rp)
			if hit then
				local dy = hit.Position.Y - 0.12 - bottomOf(q)
				for _, w in q:GetDescendants() do if w:IsA("BasePart") then w.CFrame += Vector3.new(0, dy, 0) end end
				q.CFrame += Vector3.new(0, dy, 0)
				for _, o in g:GetDescendants() do -- the glow inside the floor lantern rides with it
					if o:IsA("BasePart") and o.Name == "LanternGlow" and q.Name == "Lantern" and (o.Position - (q.Position - Vector3.new(0, dy, 0))).Magnitude < 0.05 then o.CFrame += Vector3.new(0, dy, 0) end
				end
			end
		end
	end
end

-- before the server's first WorldTidy pass (PixelServer, right after CaveProps): a macro rock wedge that reaches a prop goes,
-- and a prop standing on a fork brazier goes whole, so the tidy pass never trims a prop into a floating piece (seed audit p3g)
function M.yield(caves)
	local props = caves:FindFirstChild("Props")
	local pparts = {}
	for _, q in props and props:GetDescendants() or {} do if q:IsA("BasePart") then table.insert(pparts, q) end end
	for _, w in caves:GetDescendants() do
		if w.Name == "MacroWedge" and w:IsA("BasePart") then
			for _, q in pparts do
				if q.Parent and (q.Position - w.Position).Magnitude < (q.Size.Magnitude + w.Size.Magnitude) / 2 + 0.3 then w:Destroy() break end
			end
		end
	end
	for _, m in game:GetService("CollectionService"):GetTagged("Brazier") do
		local at = m.PrimaryPart and m.PrimaryPart.Position
		for _, pm in at and props and props:GetChildren() or {} do
			local okB, pcf, psz = pcall(function() return pm:GetBoundingBox() end)
			if okB and pcf and ((pcf.Position - at) * Vector3.new(1, 0, 1)).Magnitude < 2.4 + psz.Magnitude / 2 then pm:Destroy() end
		end
	end
end

-- h = CaveKit's helpers: spot(name), floorAt(p), blocked(cf, size), rp (solid rock RaycastParams), nearRope(p)
function M.place(kit, h)
	local caves = kit.Parent
	local function nearSite(p, r) -- nests, shrines and the camp: their light shafts and props are not seen by blocked() (CanQuery off)
		for _, n in { "Nests", "Shrines", "Camp" } do
			local f = caves and caves:FindFirstChild(n)
			for _, q in f and f:GetDescendants() or {} do
				if q:IsA("BasePart") and q.Transparency < 1 and q.Size.Magnitude < 30 and ((q.Position - p) * Vector3.new(1, 0, 1)).Magnitude < r + q.Size.Magnitude / 2 then return true end
			end
		end
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = "Vignettes"
	folder.Parent = kit
	do -- the fork braziers (ServerScriptService.Braziers) are placed while the caves are carved, before the props: props that
		-- landed on one give way whole, so WorldTidy never trims one into a floating piece (seed audit p2g)
		local props = caves and caves:FindFirstChild("Props")
		for _, m in game:GetService("CollectionService"):GetTagged("Brazier") do
			local at = m.PrimaryPart and m.PrimaryPart.Position
			for _, pm in at and props and props:GetChildren() or {} do
				local okB, pcf, psz = pcall(function() return pm:GetBoundingBox() end)
				if okB and pcf and ((pcf.Position - at) * Vector3.new(1, 0, 1)).Magnitude < 2.4 + psz.Magnitude / 2 then pm:Destroy() end
			end
		end
	end
	do -- the cave's macro rock wedges (CaveV2, Phase 4) were laid before the nests, shrines and camp props: any wedge that reaches
		-- one of them goes (its light shaft or prop would sit inside the rock slab)
		local sites = {}
		for _, n in { "Nests", "Shrines", "Camp" } do
			local f = caves and caves:FindFirstChild(n)
			for _, q in f and f:GetDescendants() or {} do if q:IsA("BasePart") and q.Transparency < 1 and q.Size.Magnitude < 30 then table.insert(sites, q) end end -- not the invisible safe-zone cylinder or ring plate
		end
		local decor = caves and caves:FindFirstChild("Decor")
		for _, w in decor and decor:GetChildren() or {} do
			if w.Name == "MacroWedge" then
				for _, q in sites do
					if (q.Position - w.Position).Magnitude < (q.Size.Magnitude + w.Size.Magnitude) / 2 + 0.5 then w:Destroy() break end
				end
			end
		end
	end
	-- one scene of each kind at the first named place that takes it (CaveProps' micro-vignettes already hold the branch mouths)
	local SPOTS = { "SwallowHole", "SumpGate", "OldTube", "Canyon", "Cathedral", "B1", "B2", "B3", "B4", "B5" }
	local KINDS = { "camp", "wreck", "bay", "grotto" }
	local used = {}
	local made = 0
	local function try(name, kind)
		local why = "ok"
		local p = h.spot(name)
		local f = p and h.floorAt(p, 4)
		if not f then why = "nofloor" else
			local best, bd
			for k = 0, 7 do -- the nearest rock face round the spot
				local a = k * math.pi / 4
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				local hit = workspace:Raycast(f + Vector3.new(0, 2.5, 0), dir * 14, h.rp)
				if hit and hit.Distance > 3.5 and (not bd or hit.Distance < bd) then best, bd = dir, hit.Distance end
			end
			local size = M.SIZE[kind]
			if not best then why = "nowall" else
				local c = f + best * (bd - size.Z / 2 - 0.6)
				local cf = CFrame.lookAt(c, c - best) -- -Z (the back) toward the wall
				local g0 = h.floorAt(c, 4)
				if not g0 or math.abs(g0.Y - f.Y) >= 2.5 then why = "slope" else
					cf = CFrame.new(g0 - Vector3.new(0, 0.15, 0)) * cf.Rotation -- sunk 0.15 studs: no floating edges on bumpy floors
					if h.blocked(cf * CFrame.new(0, size.Y / 2 + 0.3, 0), size) then why = "blocked"
					elseif h.nearRope(c + Vector3.new(0, 3, 0)) then why = "rope"
					elseif nearSite(c, size.Magnitude / 2 + 2) then why = "site"
					else
						local props = caves and caves:FindFirstChild("Props") -- scattered props in the scene's footprint give way whole (a part
						-- trimmed later by WorldTidy left the rest of its model floating: seed audit p2g)
						for _, pm in props and props:GetChildren() or {} do
							local okB, pcf, psz = pcall(function() return pm:GetBoundingBox() end)
							if okB and pcf and ((pcf.Position - c) * Vector3.new(1, 0, 1)).Magnitude < size.Magnitude / 2 + psz.Magnitude / 2 + 1 then pm:Destroy() end
						end
						local g = Instance.new("Model")
						g.Name = "Vignette_" .. kind
						g.Parent = folder
						M[kind](g, cf)
						g.WorldPivot = cf -- floor centre, -Z toward its wall: the open side is +Z
						snap(g, h.rp)
						made += 1
					end
				end
			end
		end
		folder:SetAttribute("Why_" .. kind .. "_" .. name, why)
		return why == "ok"
	end
	for _, kind in KINDS do
		for _, name in SPOTS do
			if not used[name] and try(name, kind) then used[name] = true break end
		end
	end
	return made
end

return M
