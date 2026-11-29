-- Terrain doctor, world scan (Server, Play; read only). Driven by spike/terrain_doctor.py (scan, selftest, gate), which maps
-- every finding to the source line that built the part. It measures cave geometry against fixed rules instead of judging stills.
-- Roots: _G.DOC_ROOTS (default { "Caves" }; the selftest uses { "DocFixture" }). Full findings stay in _G.DocResult (paged out by
-- the .py); this returns one JSON line with counts, the per-rule worst examples, the expected labels (fixtures) and timings.
--
-- RULES (severity: H = broken, M = gameplay or waste, L = looks generic). "rock" = the cave shell (Walls, Floor, Ramps folders,
-- the Clay hall's CaveRock / Floor / GalleryWall / GalleryFloor). "dressing" = everything placed on the shell.
--   leak        H  a ray from the air over a floor escapes the cave (800 studs, 162 directions, a sample every 12 studs on big
--                  floors): a hole in the shell
--   gap         H  two rock boxes 0.02 to 0.6 studs apart, face to face over 1+ stud: a visible crack
--   zfight      H  two faces on one plane, facing the same way, overlapping, with a different colour or material, the patch
--                  not covered by another part (a flicker someone can see)
--   intruder    H  a part from outside the roots (old mine cubes, a stray build) inside the cave's space
--   unanchored  H  a cave part that is not anchored (it falls or drifts)
--   water       H  terrain water with neither water nor rock under it, or a side open to the air at its own level (no water,
--                  rock or curb across the face): Roblox water never flows, so that side stands as a wall of water
--   slab        H  a Glass "StreamWater" plate (the retired fake water)
--   deposit     H  an ore deposit whose foot has no rock within 0.65 studs under it
--   unreachable H  a Cave v2 place its own reach flood never got to (V2_Reach_<place> = false)
--   floating    H  dressing (or its whole model) touching nothing (a hovering light orb, a Neon part of 1.5 studs or less
--                  holding a light, floats on purpose)
--   budget      H  the cave's counted folders over 12,000 parts
--   step        M  a riser 1.5 to 6 studs tall on a floor's side, both floors walkable (5+ studs of headroom, not under water),
--                  with no ramp (a WedgePart or a Ramps part) at that side: a ledge you must jump
--   lowceiling  M  a floor with 0.5 to 4.9 studs of headroom beside a walkable floor: a crawl a player walks into and sticks
--   zip         M  dressing the rider would touch: its box within 2.5 studs of a zip line's ride path (the rope 3 studs
--                  down), away from the first and last 4 studs (the platforms at the ends)
--   glare       M  a pale opaque part (lightness 0.72+, 3+ studs, not Neon or Glass, not the lamp's own model) within 4 studs of
--                  a light of 0.25+ (2 studs for 0.12+), or
--                  any light of 1.0+ within 3 studs of rock: the Realistic style burns these into white slabs (the Warden's "beams")
--   neon        L  an opaque Neon surface 2.5+ studs (glow folders like ore excepted): a bloom source, a style warning
--   buried      M  dressing with all 8 corners inside rock: never seen, a wasted part
--   dup         M  two parts with the same size, place and turn: a hidden copy
--   longwall    L  a flat wall plane: coplanar wall faces open to cave air, sampled in 4-stud columns (every 2 studs up each);
--                  a run of neighbouring columns, each 8+ studs of visible height, 24+ studs wide (a pier or a niche in front
--                  of the plane breaks the run; the part of a wall box behind a floor does not count)
--   flatfloor   L  a flat floor plane of 400+ square studs with under one detail per 64 square studs on it
--   contrast    L  an island: a wall face whose touching faces on its plane differ by 0.08+ lightness on both sides, or on 3+
--                  sides, and those neighbours share one tone (a patch in a background). Strata step through 3+ tones, so a
--                  bed's neighbours above and below differ from each other: a tilted or banded stratum is never flagged
--                  (patchwork; a band edge above or below alone is a stratum and does not count)
--   thin        L  a standing sheet: under 0.25 studs thick, over 3 long and 1+ wide (rods and chains are fine), not lying flat
--                  on a surface (decals and runes are fine)
--   rock means VISIBLE rock (Transparency under 0.95) for every look check (buried, floating, exposure, leak, glare, water);
--   invisible collision rock (the see-through Ramps under stepped ramps) counts only for walking (step, lowceiling headroom).
--   buried counts a corner as inside rock only 0.05+ studs deep, so a plate flush with a wall face (seen, and z-fighting) is
--   not called hidden
local HS = game:GetService("HttpService")
local T0 = os.clock()
local ROOTS = {}
for _, n in _G.DOC_ROOTS or { "Caves" } do
	local r = workspace:FindFirstChild(n)
	if r then table.insert(ROOTS, r) end
end
if #ROOTS == 0 then return HS:JSONEncode({ error = "no roots (start Play)" }) end
local MAX = _G.DOC_MAX or 12
local ROCKF = { Walls = true, Floor = true, Ramps = true }
local CLAYROCK = { CaveRock = true, Floor = true, GalleryWall = true, GalleryFloor = true }
local GEO = { Walls = true, Floor = true, Ramps = true, Decor = true, Deposits = true, Clay = true, Landmark = true, Lights = true, Moss = true, RimGuides = true, V2Water = true, Kit = true }
local GLOW_OK = { Deposits = true } -- ore glows by design
local SKIP_WS = { Terrain = true, Camera = true, CharRigsVis = true, GloomVis = true, NpcStageLights = true, TitleAir = true, TitleEmbers = true }

local rootOf, topOf = {}, {}
for _, r in ROOTS do rootOf[r] = true end
local function top(p)
	local t = topOf[p]
	if t then return t end
	local a = p
	while a.Parent and not rootOf[a.Parent] and a.Parent ~= workspace do a = a.Parent end
	t = (a.Name:gsub("^L2_", ""))
	topOf[p] = t
	return t
end
local function lum(c) return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B end
local function r1(x) return math.floor(x * 10 + 0.5) / 10 end
local function v3(v) return { r1(v.X), r1(v.Y), r1(v.Z) } end

local function pid(p) -- a unique id: many parts share a full name (thousands of Walls.Rock), so the place is part of it
	return p:GetFullName() .. (p:IsA("BasePart") and string.format("@%.1f,%.1f,%.1f", p.Position.X, p.Position.Y, p.Position.Z) or "")
end
local findings, counts, lists, byName, flagged = {}, {}, {}, {}, {}
local function add(rule, p, why, pos)
	local isInst = typeof(p) == "Instance"
	local key = rule .. "|" .. (isInst and pid(p) or tostring(p))
	if flagged[key] then return end
	flagged[key] = true
	counts[rule] = (counts[rule] or 0) + 1
	local name = isInst and p.Name or tostring(p)
	local folder = isInst and p:IsA("BasePart") and top(p) or (isInst and p.Name or "Terrain")
	local f = { rule = rule, path = isInst and pid(p) or name, name = name, folder = folder, why = why,
		pos = pos and v3(pos) or (isInst and p:IsA("BasePart") and v3(p.Position) or nil), size = isInst and p:IsA("BasePart") and v3(p.Size) or nil,
		expect = isInst and p:GetAttribute("DocExpect") or nil }
	local m = isInst and p:FindFirstAncestorOfClass("Model")
	if m and not rootOf[m] then f.model = m.Name end
	table.insert(findings, f)
	byName[rule] = byName[rule] or {}
	local k = folder .. "/" .. (isInst and name or "water")
	byName[rule][k] = (byName[rule][k] or 0) + 1
	lists[rule] = lists[rule] or {}
	if #lists[rule] < MAX then table.insert(lists[rule], f) end
end

-- the index: every part under the roots, its world box, a hash of 8-stud cells (spatial queries skip CanQuery-off parts)
local parts, shell, box, budget = {}, {}, {}, {}
local CELL = 8
local hash = {}
local function hk(x, y, z) return x .. ":" .. y .. ":" .. z end
local function worldBox(cf, size)
	local s = size / 2
	local ext = Vector3.new(math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
		math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
		math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z)
	return cf.Position - ext, cf.Position + ext
end
local function index(p)
	local lo, hi = worldBox(p.CFrame, p.Size)
	box[p] = { lo, hi }
	for x = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
		for y = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do
			for z = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
				local k = hk(x, y, z)
				local c = hash[k]
				if not c then c = {} hash[k] = c end
				table.insert(c, p)
			end
		end
	end
end
local regionLo, regionHi
local expected = {}
for _, root in ROOTS do
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			local f = top(p)
			budget[f] = (budget[f] or 0) + 1
			if ROCKF[f] or (f == "Clay" and CLAYROCK[p.Name]) then shell[p] = true end
			index(p)
			regionLo = regionLo and regionLo:Min(box[p][1]) or box[p][1]
			regionHi = regionHi and regionHi:Max(box[p][2]) or box[p][2]
		end
		if p:GetAttribute("DocExpect") then expected[pid(p)] = p:GetAttribute("DocExpect") end
	end
	for k, v in root:GetAttributes() do if k == "DocExpect" then expected[pid(root)] = v end end
end
for _, n in _G.DOC_EXTRA or {} do
	local x = workspace:FindFirstChild(n)
	for _, p in x and x:GetDescendants() or {} do if p:GetAttribute("DocExpect") then expected[pid(p)] = p:GetAttribute("DocExpect") end end
end
for _, a in workspace.Terrain:GetChildren() do -- labelled terrain spots (selftest water cases)
	if a:IsA("Attachment") and a:GetAttribute("DocExpect") then expected["Terrain water @" .. math.floor(a.WorldPosition.X) .. "," .. math.floor(a.WorldPosition.Y) .. "," .. math.floor(a.WorldPosition.Z)] = a:GetAttribute("DocExpect") end
end
local function near(lo, hi, fn)
	local seen = {}
	for x = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
		for y = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do
			for z = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
				for _, q in hash[hk(x, y, z)] or {} do
					if not seen[q] then
						seen[q] = true
						local b = box[q]
						if b[1].X <= hi.X and b[2].X >= lo.X and b[1].Y <= hi.Y and b[2].Y >= lo.Y and b[1].Z <= hi.Z and b[2].Z >= lo.Z then
							if fn(q) then return true end
						end
					end
				end
			end
		end
	end
	return false
end
local function insidePart(q, pt, pad)
	local l = q.CFrame:PointToObjectSpace(pt)
	local s = q.Size / 2 + Vector3.new(pad or 0, pad or 0, pad or 0)
	return math.abs(l.X) <= s.X and math.abs(l.Y) <= s.Y and math.abs(l.Z) <= s.Z
end
local function inRock(pt, pad, phys) -- inside VISIBLE rock; phys = true counts invisible collision rock too (walking checks)
	return near(pt, pt, function(q) return shell[q] and (phys or q.Transparency < 0.95) and insidePart(q, pt, pad) end)
end
local function cramped(pt, r) -- visible rock within r studs: a sample in a slit no player can stand in (the 2-stud gap behind a wall)
	local v = Vector3.new(r, r, r)
	return near(pt - v, pt + v, function(q) return shell[q] and q.Transparency < 0.95 and insidePart(q, pt, r) end)
end
local rockList = {}
for _, root in ROOTS do
	for _, c in root:GetChildren() do
		local n = c.Name:gsub("^L2_", "")
		if ROCKF[n] or n == "Clay" then table.insert(rockList, c) end
	end
end
local rockRP = RaycastParams.new() -- physical rock (collision included: walking, headroom, ledges)
rockRP.FilterType = Enum.RaycastFilterType.Include
rockRP.FilterDescendantsInstances = rockList
local function visCast(o, v) -- visible rock only (what the eye sees: exposure, glare, the water's bed): a rock ray that
	-- passes through invisible collision rock
	local len, d = v.Magnitude, v.Unit
	for _ = 1, 8 do
		local h = workspace:Raycast(o, d * len, rockRP)
		if not h or h.Instance.Transparency < 0.95 then return h end
		local step = (h.Position - o).Magnitude + 0.05
		o, len = o + d * step, len - step
		if len <= 0 then return nil end
	end
	return nil
end
local function isDressing(p) local f = top(p) return not shell[p] and f ~= "Deposits" and f ~= "Lights" and f ~= "Ziplines" and f ~= "Moss" end
local timing = {}
local function lap(n) timing[n] = r1((os.clock() - T0) * 100) / 100 end
lap("index")

local waterMats, waterBase, waterSize
if regionLo then
	local r = Region3.new(regionLo - Vector3.new(4, 4, 4), regionHi + Vector3.new(4, 4, 4)):ExpandToGrid(4)
	local ok, mats = pcall(function() return (workspace.Terrain:ReadVoxels(r, 4)) end)
	if ok then waterMats, waterBase, waterSize = mats, r.CFrame.Position - r.Size / 2, mats.Size end
end
local function waterAt(pt)
	if not waterMats then return false end
	local x, y, z = math.floor((pt.X - waterBase.X) / 4) + 1, math.floor((pt.Y - waterBase.Y) / 4) + 1, math.floor((pt.Z - waterBase.Z) / 4) + 1
	if x < 1 or y < 1 or z < 1 or x > waterSize.X or y > waterSize.Y or z > waterSize.Z then return false end
	return waterMats[x][y][z] == Enum.Material.Water
end
local function headroom(pt)
	local h = workspace:Raycast(pt + Vector3.new(0, 0.05, 0), Vector3.new(0, 12, 0), rockRP)
	return h and h.Distance or 12
end

-- PER PART RULES ------------------------------------------------------------------------------------------------------------
local seenModel = {}
local PAD = Vector3.new(0.3, 0.3, 0.3)
local dupKey = {}
local floors = {}
local function inRoots(m) for _, r in ROOTS do if m:IsDescendantOf(r) then return true end end return false end
for _, p in parts do
	local f = top(p)
	local b = box[p]
	if not p.Anchored then add("unanchored", p, "not anchored") end
	do -- dup: the same class, size, place and turn
		local cf = p.CFrame
		local k = string.format("%s|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f", p.ClassName, cf.X, cf.Y, cf.Z, p.Size.X, p.Size.Y, p.Size.Z, cf.LookVector.X, cf.LookVector.Y, cf.LookVector.Z, cf.UpVector.X, cf.UpVector.Z)
		if dupKey[k] then add("dup", p, "a copy of " .. dupKey[k]:GetFullName()) else dupKey[k] = p end
	end
	if p.Name == "StreamWater" and p.Material == Enum.Material.Glass then add("slab", p, "a Glass water plate") end
	if shell[p] and (f == "Floor" or p.Name == "Floor" or p.Name == "GalleryFloor") then table.insert(floors, p) end
	if isDressing(p) and p.Transparency < 0.95 then
		local m = p:FindFirstAncestorOfClass("Model")
		if m and not rootOf[m] and inRoots(m) then
			if not seenModel[m] then
				seenModel[m] = true
				local touching = false
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and box[d] then
						touching = near(box[d][1] - PAD, box[d][2] + PAD, function(q) return q.Transparency < 0.95 and not q:IsDescendantOf(m) end)
						if touching then break end
					end
				end
				if not touching then add("floating", p, "its model " .. m.Name .. " touches nothing") end
			end
		elseif p.Size.Magnitude > 0.6 and not (p.Material == Enum.Material.Neon and math.max(p.Size.X, p.Size.Y, p.Size.Z) <= 1.5 and p:FindFirstChildWhichIsA("Light"))
			and not near(b[1] - PAD, b[2] + PAD, function(q) return q ~= p and q.Transparency < 0.95 end) then
			add("floating", p, "touches nothing")
		end
		if p.Size.Magnitude > 1 then -- buried: all 8 corners inside rock
			local all = true
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				if all and not inRock((p.CFrame * CFrame.new(p.Size.X / 2 * sx, p.Size.Y / 2 * sy, p.Size.Z / 2 * sz)).Position, -0.05) then all = false end
			end end end
			if all then add("buried", p, "all 8 corners inside rock") end
		end
		local mn = math.min(p.Size.X, p.Size.Y, p.Size.Z) -- thin: a standing sheet
		local dims = { p.Size.X, p.Size.Y, p.Size.Z }
		table.sort(dims)
		if mn < 0.25 and dims[3] > 3 and dims[2] >= 1 and p.Transparency < 0.5 then
			local axis = (mn == p.Size.X and p.CFrame.XVector) or (mn == p.Size.Y and p.CFrame.YVector) or p.CFrame.ZVector
			local lying = math.abs(axis.Y) > 0.9 and near(Vector3.new(b[1].X, b[1].Y - 0.3, b[1].Z), Vector3.new(b[2].X, b[1].Y + 0.05, b[2].Z), function(q) return q ~= p and box[q][2].Y <= b[1].Y + 0.3 end)
			if not lying then add("thin", p, "a standing sheet " .. r1(mn) .. " studs thick") end
		end
	end
	if p.Material == Enum.Material.Neon and p.Transparency < 0.3 and math.max(p.Size.X, p.Size.Y, p.Size.Z) >= 2.5 and not GLOW_OK[f] then
		add("neon", p, "opaque Neon, " .. r1(math.max(p.Size.X, p.Size.Y, p.Size.Z)) .. " studs")
	end
end
lap("parts")

local function distToBox(pt, q)
	local l = q.CFrame:PointToObjectSpace(pt)
	local s = q.Size / 2
	return Vector3.new(math.max(math.abs(l.X) - s.X, 0), math.max(math.abs(l.Y) - s.Y, 0), math.max(math.abs(l.Z) - s.Z, 0)).Magnitude
end
for _, root in ROOTS do
	for _, l in root:GetDescendants() do
		if l:IsA("Light") and l.Enabled and l.Parent:IsA("BasePart") and l.Brightness >= 0.12 then
			local at = l.Parent.Position
			near(at - Vector3.new(4, 4, 4), at + Vector3.new(4, 4, 4), function(q)
				local fixture = l.Parent:FindFirstAncestorOfClass("Model")
				if q ~= l.Parent and not shell[q] and q.Material ~= Enum.Material.Neon and q.Material ~= Enum.Material.Glass and q.Material ~= Enum.Material.ForceField
					and q.Transparency < 0.3 and lum(q.Color) >= 0.72 and math.max(q.Size.X, q.Size.Y, q.Size.Z) >= 3
					and not (fixture and not rootOf[fixture] and q:IsDescendantOf(fixture)) then -- a lamp's own body and glass glow on purpose
					local d = distToBox(at, q)
					if (l.Brightness >= 0.25 and d < 4) or d < 2 then add("glare", q, string.format("pale (%.2f), %.1f studs from a %.2f light", lum(q.Color), d, l.Brightness)) end
				end
				return false
			end)
			if l.Brightness >= 1 and not GLOW_OK[top(l.Parent)] then
				for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis } do
					local h = visCast(at, dir * 3)
					if h then add("glare", l.Parent, string.format("a %.2f light %.1f studs from rock", l.Brightness, h.Distance)) break end
				end
			end
		end
	end
end
lap("lights")

-- FACES of axis-aligned blocks: z-fighting and the plane rules
local function axisOf(v)
	local ax, ay, az = math.abs(v.X), math.abs(v.Y), math.abs(v.Z)
	if ax > 0.99999 then return 1 elseif ay > 0.99999 then return 2 elseif az > 0.99999 then return 3 end
end
local faces = {}
for _, p in parts do
	if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Transparency < 0.95 and not p:FindFirstChildOfClass("SpecialMesh") then
		local cf, sz = p.CFrame, p.Size
		local ax = { axisOf(cf.RightVector), axisOf(cf.UpVector), axisOf(cf.LookVector) }
		if ax[1] and ax[2] and ax[3] then
			local ext = { 0, 0, 0 }
			ext[ax[1]], ext[ax[2]], ext[ax[3]] = sz.X / 2, sz.Y / 2, sz.Z / 2
			local c = { cf.X, cf.Y, cf.Z }
			for a = 1, 3 do
				for _, s in { -1, 1 } do
					local b, d = a % 3 + 1, (a + 1) % 3 + 1
					table.insert(faces, { p = p, a = a, s = s, k = c[a] + s * ext[a], b0 = c[b] - ext[b], b1 = c[b] + ext[b], d0 = c[d] - ext[d], d1 = c[d] + ext[d], bAxis = b, dAxis = d })
				end
			end
		end
	end
end
local EPS = 0.02
local buckets = {}
for _, f in faces do
	local key = f.a .. ":" .. f.s .. ":" .. math.floor(f.k / EPS + 0.5)
	buckets[key] = buckets[key] or {}
	table.insert(buckets[key], f)
end
for _, list in buckets do -- zfight
	if #list > 1 and #list < 6000 then
		table.sort(list, function(x, y) return x.b0 < y.b0 end)
		for i = 1, #list do
			local f = list[i]
			for j = i + 1, #list do
				local g = list[j]
				if g.b0 >= f.b1 - EPS then break end
				if f.p ~= g.p and math.min(f.d1, g.d1) - math.max(f.d0, g.d0) > EPS and math.min(f.b1, g.b1) - math.max(f.b0, g.b0) > EPS
					and (f.p.Color ~= g.p.Color or f.p.Material ~= g.p.Material) then
					-- only a flicker someone can see: the air just in front of the shared patch is not inside another part
					local cc = { 0, 0, 0 }
					cc[f.a], cc[f.bAxis], cc[f.dAxis] = f.k + f.s * 0.05, (math.max(f.b0, g.b0) + math.min(f.b1, g.b1)) / 2, (math.max(f.d0, g.d0) + math.min(f.d1, g.d1)) / 2
					local front = Vector3.new(cc[1], cc[2], cc[3])
					local hidden = near(front, front, function(q) return q ~= f.p and q ~= g.p and q.Transparency < 0.5 and insidePart(q, front) end)
					if not hidden then
						add("zfight", f.p, "flickers with " .. g.p:GetFullName(), front)
						add("zfight", g.p, "flickers with " .. f.p:GetFullName(), front)
					end
				end
			end
		end
	end
end
lap("zfight")

local AXV = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local function faceCentre(f)
	local cc = { 0, 0, 0 }
	cc[f.a], cc[f.bAxis], cc[f.dAxis] = f.k, (f.b0 + f.b1) / 2, (f.d0 + f.d1) / 2
	return Vector3.new(cc[1], cc[2], cc[3])
end
local function exposedAt(f, c) -- open CAVE air in front of this point: free for 1.5 studs, and rock somewhere across from it (a
	-- face that looks out into the endless void is the outside of the shell, never seen from inside)
	local n = AXV[f.a] * f.s
	if visCast(c + n * 0.05, n * 1.5) then return false end
	if inRock(c + n * 0.6) then return false end
	return visCast(c + n * 0.6, n * 400) ~= nil
end
local function wallSpan(f) -- 4-stud columns across the face: each column's exposed height range, sampled every 2 studs
	local yAx = f.bAxis == 2 and "b" or "d"
	local hAx = yAx == "b" and "d" or "b"
	local y0, y1 = f[yAx .. "0"], f[yAx .. "1"]
	local h0, h1 = f[hAx .. "0"], f[hAx .. "1"]
	local cols, any = {}, false
	local hs = {}
	if h1 - h0 <= 4 then hs = { (h0 + h1) / 2 } else local h = h0 + 2 while h <= h1 - 1.9 do table.insert(hs, h) h += 4 end end
	for _, hx in hs do
		local lo, hi
		local y = y0 + 1
		while y <= y1 - 0.5 do
			local cc = { 0, 0, 0 }
			cc[f.a] = f.k
			if yAx == "b" then cc[f.bAxis], cc[f.dAxis] = y, hx else cc[f.bAxis], cc[f.dAxis] = hx, y end
			if exposedAt(f, Vector3.new(cc[1], cc[2], cc[3])) then lo = lo or y hi = y end
			y += 2
		end
		if lo then table.insert(cols, { h = hx, lo = lo - 1, hi = hi + 1 }) any = true end
	end
	return any and cols or nil
end
local function exposed(f) -- open cave air in front of the face's centre
	return exposedAt(f, faceCentre(f))
end
local planes = {}
for _, list in buckets do
	local wallish, floorish = {}, {}
	for _, f in list do
		if shell[f.p] then
			local fo = top(f.p)
			local isWall = f.a ~= 2 and (fo == "Walls" or f.p.Name == "CaveRock" or f.p.Name == "GalleryWall")
			local isFloor = f.a == 2 and f.s == 1 and (fo == "Floor" or f.p.Name == "Floor" or f.p.Name == "GalleryFloor")
			if isWall then
				local cols = wallSpan(f)
				if cols then f.cols = cols table.insert(wallish, f) end
			elseif isFloor and exposed(f) then
				table.insert(floorish, f)
			end
		end
	end
	for si, set in { wallish, floorish } do
		if #set > 0 then
			local parent = {}
			local function find(i) while parent[i] ~= i do parent[i] = parent[parent[i]] i = parent[i] end return i end
			table.sort(set, function(x, y) return x.b0 < y.b0 end)
			for i = 1, #set do parent[i] = i set[i].sides = {} end
			for i = 1, #set do
				local f = set[i]
				for j = i + 1, #set do
					local g = set[j]
					if g.b0 > f.b1 + EPS then break end
					local ob = math.min(f.b1, g.b1) - math.max(f.b0, g.b0)
					local od = math.min(f.d1, g.d1) - math.max(f.d0, g.d0)
					if ob >= -EPS and od >= -EPS and (ob > 0.5 or od > 0.5) then
						parent[find(i)] = find(j)
						if si == 1 and f.p.Name == g.p.Name and math.abs(lum(f.p.Color) - lum(g.p.Color)) >= 0.08 then
							local alongB = math.abs(ob) <= EPS * 2 and od > 0.5 -- they meet across the b axis (side by side along b)
							local gLow = alongB and (g.b1 <= f.b0 + EPS * 2) or ((not alongB) and (g.d1 <= f.d0 + EPS * 2))
							local acrossY = (alongB and f.bAxis == 2) or ((not alongB) and f.dAxis == 2) -- g is above or below f
							if acrossY then f.sides[gLow and "D" or "U"] = g.p g.sides[gLow and "U" or "D"] = f.p
							else f.sides[gLow and "L" or "R"] = g.p g.sides[gLow and "R" or "L"] = f.p end
						end
					end
				end
			end
			local groups = {}
			for i, f in set do
				local r = find(i)
				local g = groups[r]
				if not g then g = { b0 = f.b0, b1 = f.b1, d0 = f.d0, d1 = f.d1, area = 0, big = f, n = 0, cols = {} } groups[r] = g end
				for _, c in f.cols or {} do table.insert(g.cols, { h = c.h, lo = c.lo, hi = c.hi, f = f }) end
				g.b0, g.b1, g.d0, g.d1 = math.min(g.b0, f.b0), math.max(g.b1, f.b1), math.min(g.d0, f.d0), math.max(g.d1, f.d1)
				local ar = (f.b1 - f.b0) * (f.d1 - f.d0)
				g.area += ar
				g.n += 1
				if ar > (g.big.b1 - g.big.b0) * (g.big.d1 - g.big.d0) then g.big = f end
			end
			for _, g in groups do table.insert(planes, { wall = si == 1, g = g, a = set[1].a, k = set[1].k, bAxis = set[1].bAxis, dAxis = set[1].dAxis }) end
			if si == 1 then
				for _, f in set do
					local s = f.sides
					local n = (s.L and 1 or 0) + (s.R and 1 or 0) + (s.U and 1 or 0) + (s.D and 1 or 0)
					local lo, hi = 9, -9
					for _, k in { "L", "R", "U", "D" } do if s[k] then local v = lum(s[k].Color) lo, hi = math.min(lo, v), math.max(hi, v) end end
					if ((s.L and s.R) or n >= 3) and hi - lo < 0.08 then
						local which = {}
						for _, k in { "L", "R", "U", "D" } do if s[k] then table.insert(which, k .. "=" .. string.format("%.0f,%.0f,%.0f", s[k].Position.X, s[k].Position.Y, s[k].Position.Z)) end end
						add("contrast", f.p, "patchwork: lighter or darker neighbours on " .. n .. " sides (" .. table.concat(which, " ") .. ")", faceCentre(f) + AXV[f.a] * f.s * 0.05)
					end
				end
			end
		end
	end
end
for _, pl in planes do
	local g = pl.g
	if pl.wall then
		-- merge columns that stand at the same horizontal place (stacked faces), keep the tall ones, find the widest run
		local byH = {}
		for _, c in g.cols do
			local k = math.floor(c.h / 2 + 0.5)
			local m = byH[k]
			if not m then byH[k] = { h = c.h, lo = c.lo, hi = c.hi, f = c.f } else m.lo, m.hi = math.min(m.lo, c.lo), math.max(m.hi, c.hi) end
		end
		local list = {}
		for _, m in byH do if m.hi - m.lo >= 8 then table.insert(list, m) end end
		table.sort(list, function(x, y) return x.h < y.h end)
		local best, bestF, bestH, runStart, runH, runF = 0, nil, 0, nil, 0, nil
		for i, m in list do
			if i == 1 or m.h - list[i - 1].h > 4.5 then runStart, runH, runF = m.h, 0, m.f end
			runH = math.max(runH, m.hi - m.lo)
			local w = m.h - runStart + 4
			if w > best then best, bestF, bestH = w, runF, runH end
		end
		if best >= 24 then
			local f = bestF
			add("longwall", f.p, string.format("a flat wall run %.0f wide and %.0f tall (%d faces in its plane)", best, bestH, g.n), faceCentre(f) + AXV[pl.a] * f.s * 0.05)
		end
	elseif g.area >= 400 then
		local cc = { 0, 0, 0 }
		cc[pl.a], cc[pl.bAxis], cc[pl.dAxis] = pl.k, g.b0, g.d0
		local lo = Vector3.new(cc[1], cc[2], cc[3])
		cc[pl.a], cc[pl.bAxis], cc[pl.dAxis] = pl.k + 3, g.b1, g.d1
		local hi = Vector3.new(cc[1], cc[2], cc[3])
		local n = 0
		near(lo, hi, function(q) if not shell[q] then n += 1 end return false end)
		if n < g.area / 64 then add("flatfloor", g.big.p, string.format("a flat floor of %.0f square studs with %d details", g.area, n), faceCentre(g.big) + Vector3.new(0, 0.05, 0)) end
	end
end
lap("planes")

for _, p in parts do -- gap: cracks between rock boxes
	if shell[p] then
		local b = box[p]
		near(b[1] - Vector3.new(0.6, 0.6, 0.6), b[2] + Vector3.new(0.6, 0.6, 0.6), function(q)
			if q == p or not shell[q] then return false end
			local c = box[q]
			local sep = { math.max(c[1].X - b[2].X, b[1].X - c[2].X), math.max(c[1].Y - b[2].Y, b[1].Y - c[2].Y), math.max(c[1].Z - b[2].Z, b[1].Z - c[2].Z) }
			for a = 1, 3 do
				if sep[a] > 0.02 and sep[a] < 0.6 and sep[a % 3 + 1] < -1 and sep[(a + 1) % 3 + 1] < -1 then
					add("gap", p, string.format("a %.2f-stud crack to %s", sep[a], q:GetFullName()))
					return true
				end
			end
			return false
		end)
	end
end
lap("gap")

local DIRS = {}
do
	local n, ga = 162, math.pi * (3 - math.sqrt(5))
	for i = 0, n - 1 do
		local y = 1 - (i / (n - 1)) * 2
		local r = math.sqrt(1 - y * y)
		table.insert(DIRS, Vector3.new(math.cos(ga * i) * r, y, math.sin(ga * i) * r))
	end
end
local anyRP = RaycastParams.new()
anyRP.FilterType = Enum.RaycastFilterType.Exclude
anyRP.IgnoreWater = true
local chars = {}
for _, pl in game:GetService("Players"):GetPlayers() do if pl.Character then table.insert(chars, pl.Character) end end
anyRP.FilterDescendantsInstances = chars
local function seenThrough(o, d, len) -- the leak rays pass players, water and anything invisible (a see-through collider over a
	-- hole still shows the sky): returns true when nothing visible stops the ray
	for _ = 1, 12 do
		local h = workspace:Raycast(o, d * len, anyRP)
		if not h then return true end
		if h.Instance:IsA("BasePart") and h.Instance.Transparency >= 0.95 then
			local step = (h.Position - o).Magnitude + 0.05
			o, len = o + d * step, len - step
			if len <= 0 then return true end
		else
			return false
		end
	end
	return false
end
local head = {}
for _, p in floors do head[p] = headroom(Vector3.new(p.Position.X, box[p][2].Y, p.Position.Z)) end
local HORIZ = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
for _, p in floors do
	local b = box[p]
	local topY = b[2].Y
	local wet = waterAt(Vector3.new(p.Position.X, topY + 1, p.Position.Z))
	if head[p] >= 3 then -- leak: the centre, and a sample every 12 studs on a big floor
		local pts = { Vector3.new(p.Position.X, topY + 2.5, p.Position.Z) }
		if p.Size.X > 12 or p.Size.Z > 12 then
			local x = b[1].X + 4
			while x < b[2].X - 2 do
				local z = b[1].Z + 4
				while z < b[2].Z - 2 do table.insert(pts, Vector3.new(x, topY + 2.5, z)) z += 12 end
				x += 12
			end
		end
		for _, pt in pts do
			if not inRock(pt) and not cramped(pt, 1.2) then -- the eye must fit: a leak seen only from inside a slit behind a wall is not one (s865c, the Clay hall's moat)
				local esc
				for _, d in DIRS do
					if seenThrough(pt, d, 800) then
						local u = d:Cross(math.abs(d.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis).Unit
						local w = d:Cross(u)
						if seenThrough(pt + u * 0.2, d, 800) and seenThrough(pt - u * 0.2, d, 800) and seenThrough(pt + w * 0.2, d, 800) and seenThrough(pt - w * 0.2, d, 800) then esc = d break end
					end
				end
				if esc then add("leak", p, string.format("a ray escapes toward (%.2f, %.2f, %.2f)", esc.X, esc.Y, esc.Z), pt) break end
			end
		end
	end
	if head[p] >= 5 and not wet then -- step: each side of the floor, sampled every 4 studs
		for _, n in HORIZ do
			local along = n.X ~= 0 and "Z" or "X"
			local lo, hi = b[1][along], b[2][along]
			local plane = n.X ~= 0 and (n.X > 0 and b[2].X or b[1].X) or (n.Z > 0 and b[2].Z or b[1].Z)
			local samples = { (lo + hi) / 2 }
			local s = lo + 2
			while s < hi - 1 do table.insert(samples, s) s += 4 end
			local bad, badAt = nil, nil
			local slo = n.X ~= 0 and Vector3.new(math.min(plane, plane + n.X * 2.5), topY - 6.5, lo) or Vector3.new(lo, topY - 6.5, math.min(plane, plane + n.Z * 2.5))
			local shi = n.X ~= 0 and Vector3.new(math.max(plane, plane + n.X * 2.5), topY + 0.5, hi) or Vector3.new(hi, topY + 0.5, math.max(plane, plane + n.Z * 2.5))
			local served = near(slo, shi, function(r) return top(r) == "Ramps" or r:IsA("WedgePart") end) -- a ramp anywhere on this side: walk to it
			for _, sv in served and {} or samples do
				local o = n.X ~= 0 and Vector3.new(plane + n.X, topY + 1, sv) or Vector3.new(sv, topY + 1, plane + n.Z)
				-- and nothing stands between the floor's edge and that point: a drop behind a wall is not a ledge (Cave v2's thin seals
				-- round the Clay hall: the hall's floor edge sat behind one, 4 studs over a layer-2 passage)
				if not inRock(o, nil, true) and not waterAt(o) and not workspace:Raycast(o - n * 1.2, n * 1.2, rockRP) then
					local hit = workspace:Raycast(o, Vector3.new(0, -7, 0), rockRP)
					if hit then
						local d = topY - hit.Position.Y
						if d >= 1.5 and d <= 6 and headroom(hit.Position) >= 5 and not waterAt(hit.Position + Vector3.new(0, 1, 0)) then
							if not bad then badAt = Vector3.new(o.X - n.X * 1.05, topY - d / 2, o.Z - n.Z * 1.05) end
							bad = bad or string.format("a %.1f-stud riser on its %s side with no ramp", d, (n.X > 0 and "+X") or (n.X < 0 and "-X") or (n.Z > 0 and "+Z") or "-Z")
						end
					end
				end
			end
			if bad then add("step", p, bad, badAt) end
		end
	end
	near(b[1] - Vector3.new(0.1, 0, 0.1), b[2] + Vector3.new(0.1, 0, 0.1), function(q)
		if q == p or not head[q] then return false end
		local d = math.abs(box[q][2].Y - topY)
		if d <= 1.5 and head[p] >= 0.5 and head[p] < 4.9 and head[q] >= 5 and not wet then
			add("lowceiling", p, string.format("%.1f studs of headroom beside a walkable floor", head[p]), Vector3.new(p.Position.X, topY + 0.05, p.Position.Z))
		end
		return false
	end)
end
lap("floors")

if regionLo then -- intruder
	local lo, hi = regionLo - Vector3.new(2, 2, 2), regionHi + Vector3.new(2, 2, 2)
	local Players = game:GetService("Players")
	for _, c in workspace:GetChildren() do
		if not rootOf[c] and not SKIP_WS[c.Name] and not Players:GetPlayerFromCharacter(c) then
			for _, p in (c:IsA("BasePart") and { c } or c:GetDescendants()) do
				if p:IsA("BasePart") and p.Transparency < 0.95 then
					local pp = p.Position
					if pp.X > lo.X and pp.X < hi.X and pp.Y > lo.Y and pp.Y < hi.Y and pp.Z > lo.Z and pp.Z < hi.Z then
						local plo, phi = worldBox(p.CFrame, p.Size)
						if near(plo - Vector3.new(4, 4, 4), phi + Vector3.new(4, 4, 4), function() return true end) then add("intruder", p, "from " .. c.Name .. ", inside the cave's space") end
					end
				end
			end
		end
	end
end
lap("intruder")

if waterMats then -- water
	local mats, base, sz = waterMats, waterBase, waterSize
	local function isW(x, y, z) return x >= 1 and y >= 1 and z >= 1 and x <= sz.X and y <= sz.Y and z <= sz.Z and mats[x][y][z] == Enum.Material.Water end
	local function cellC(x, y, z) return base + Vector3.new((x - 0.5) * 4, (y - 0.5) * 4, (z - 0.5) * 4) end
	local function solidAt(pt) return inRock(pt) or visCast(pt + Vector3.new(0, 0.1, 0), Vector3.new(0, -0.2, 0)) ~= nil end
	local n = 0
	for x = 1, sz.X do for y = 1, sz.Y do for z = 1, sz.Z do
		if n < 400 and isW(x, y, z) then
			local c = cellC(x, y, z)
			local label = "Terrain water @" .. math.floor(c.X) .. "," .. math.floor(c.Y) .. "," .. math.floor(c.Z)
			if not isW(x, y - 1, z) and not solidAt(c - Vector3.new(0, 2.5, 0)) then -- the bottom layer needs a bed
				n += 1
				add("water", label, "water with nothing under it", c)
			else
				for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					if not isW(x + d[1], y, z + d[2]) then
						-- a strip just across the face, in the lower half of the cell (CaveV2 fills a single layer 2 deep):
						-- rock, a curb or any opaque part there holds the water
						local f = c + Vector3.new(d[1] * 2, 0, d[2] * 2)
						local lo = Vector3.new(math.min(f.X - 0.1 * d[1], f.X + d[1]) - (d[1] == 0 and 1 or 0), c.Y - 1.7, math.min(f.Z - 0.1 * d[2], f.Z + d[2]) - (d[2] == 0 and 1 or 0))
						local hi = Vector3.new(math.max(f.X - 0.1 * d[1], f.X + d[1]) + (d[1] == 0 and 1 or 0), c.Y - 0.3, math.max(f.Z - 0.1 * d[2], f.Z + d[2]) + (d[2] == 0 and 1 or 0))
						if not near(lo, hi, function(q) return q.Transparency < 0.95 end) then
							n += 1
							add("water", label, string.format("an open %s side: a standing wall of water", (d[1] > 0 and "+X") or (d[1] < 0 and "-X") or (d[2] > 0 and "+Z") or "-Z"), f)
							break
						end
					end
				end
			end
		end
	end end end
end
lap("water")

local GS = game:GetService("ServerScriptService"):FindFirstChild("GroundSnap") and require(game:GetService("ServerScriptService").GroundSnap)
for _, root in ROOTS do
	local dep = root:FindFirstChild("Deposits")
	if dep and GS then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = GS.solids(root)
		for _, d in dep:GetChildren() do
			if d:IsA("Model") and #d:GetChildren() > 0 then
				local cf, size = d:GetBoundingBox()
				local bottom = cf.Position.Y - size.Y / 2
				local core = d.PrimaryPart and d.PrimaryPart.Position or cf.Position
				if not workspace:Raycast(Vector3.new(core.X, bottom + 0.5, core.Z), Vector3.new(0, -0.65, 0), rp) then add("deposit", d.PrimaryPart or d, "its foot has no rock under it") end
			end
		end
	end
	if GS then
		for _, seg in GS.ropes(root) do
			local a, c = seg[1], seg[2]
			local len = (c - a).Magnitude
			if len > 8 then
				local dir = (c - a).Unit
				local pts = {}
				for k = 0, math.floor((len - 8) / 1.5) do table.insert(pts, a + dir * (4 + k * 1.5)) end
				local lo, hi = pts[1], pts[1]
				for _, q in pts do lo, hi = lo:Min(q), hi:Max(q) end
				near(lo - Vector3.new(3, 3, 3), hi + Vector3.new(3, 3, 3), function(p)
					if isDressing(p) and p.Transparency < 0.95 and p:IsDescendantOf(root) then
						for _, q in pts do
							if distToBox(q, p) < 2.5 then add("zip", p, string.format("the rider passes %.1f studs from it", distToBox(q, p))) break end
						end
					end
					return false
				end)
			end
		end
	end
	for k, v in root:GetAttributes() do
		if string.match(k, "Reach_") and v == false then add("unreachable", root, "the place " .. (k:gsub("^.-Reach_", "")) .. " cannot be walked to from the camp") end
	end
	local n = 0
	for f, c in budget do if GEO[f] then n += c end end
	if n > (_G.DOC_BUDGET or 12000) then add("budget", root, n .. " counted parts (budget " .. (_G.DOC_BUDGET or 12000) .. ")") end
end
lap("rest")

_G.DocResult = { findings = findings, expected = expected }
local ne = 0
for _ in expected do ne += 1 end
return HS:JSONEncode({ counts = counts, lists = lists, byName = byName, parts = #parts, budget = budget, nFindings = #findings, nExpected = ne, timing = timing })
