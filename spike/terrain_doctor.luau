-- Terrain doctor, world scan (Server, Play; read only). spike/terrain_doctor.py runs it and maps every finding to the source line
-- that made the part. It measures the cave against the rules the briefs set (vault Briefs/Coherent Cave Architecture and Blueprint
-- Protocol (2026-11-28).md, CLAUDE.md "Pre-build blueprint") instead of judging by eye:
--   longwall   an exposed vertical wall face 24+ studs long and 8+ tall with nothing in front of it (a flat box wall)
--   flatfloor  a floor top of 256+ square studs with under one detail per 64 square studs on it (a featureless slab)
--   contrast   a wall part whose touching WALL neighbours of the same kind differ in lightness by 0.08+ on 3 or more sides
--              (checkerboard static; floors are lighter than walls on purpose and do not count)
--   step       two touching floors 1.5 to 6 studs apart in height with no ramp at the edge between them (a jarring box step)
--   floating   a dressing part (or its whole model) touching no other part at all
--   buried     a dressing part whose centre AND top sit inside cave rock: hidden for good, a wasted part or a wrong height
--              (feet and foundations sunk into the floor on purpose keep their top out and do not count)
--   glare      a Neon part 2.5+ studs under 0.3 transparency; a pale part (lightness 0.72+) 3+ studs within 5 studs of a light
--              of 0.25+; a light over 0.5 with rock within 4 studs (burns white under the Realistic style)
--   thin       a geometry part under 0.25 studs thick and over 3 long (paper slabs)
--   budget     parts per top folder
-- Touch and inside tests use the scanner's own box index of every cave part, not GetPartBoundsInBox / Raycast, which skip parts with
-- CanQuery off (most decor): with them a stalactite segment touching another read as floating. _G.DOC_MAX (default 12) caps each
-- list. Returns one JSON line.
local HS = game:GetService("HttpService")
local caves = workspace:FindFirstChild("Caves")
if not caves then return HS:JSONEncode({ error = "no caves (start Play)" }) end
local MAX = _G.DOC_MAX or 12
local ROCK = { Walls = true, Floor = true, Ramps = true }
local DRESS = { Decor = true, Props = true, Kit = true, Camp = true, Landmark = true, Wayfinding = true, Vignettes = true, Shrines = true, Nests = true }
local topOf = {}
local function top(p)
	local t = topOf[p]
	if t then return t end
	local a = p
	while a.Parent and a.Parent ~= caves do a = a.Parent end
	t = (a.Name:gsub("^L2_", ""))
	topOf[p] = t
	return t
end
local function lum(c) return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B end
local function v3(v) return { math.floor(v.X * 10 + 0.5) / 10, math.floor(v.Y * 10 + 0.5) / 10, math.floor(v.Z * 10 + 0.5) / 10 } end
local out, counts, lists, byName = { budget = {} }, {}, {}, {}
local function add(rule, p, why)
	counts[rule] = (counts[rule] or 0) + 1
	byName[rule] = byName[rule] or {}
	local key = top(p) .. "/" .. p.Name
	byName[rule][key] = (byName[rule][key] or 0) + 1
	lists[rule] = lists[rule] or {}
	if #lists[rule] < MAX then
		local m = p:FindFirstAncestorOfClass("Model")
		table.insert(lists[rule], { name = p.Name, folder = top(p), model = m and m ~= caves and m.Name or nil, pos = v3(p.Position), size = v3(p.Size), why = why })
	end
end

-- every cave part, its world box, and a hash of 8-stud cells
local parts, shell, box = {}, {}, {}
local CELL = 8
local hash = {}
local function key(x, y, z) return x .. ":" .. y .. ":" .. z end
for _, p in caves:GetDescendants() do
	if p:IsA("BasePart") then
		table.insert(parts, p)
		local f = top(p)
		out.budget[f] = (out.budget[f] or 0) + 1
		if ROCK[f] or (f == "Clay" and (p.Name == "CaveRock" or p.Name == "Floor" or p.Name == "GalleryWall" or p.Name == "GalleryFloor")) then shell[p] = true end
		local cf, s = p.CFrame, p.Size / 2
		local ext = Vector3.new(math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
			math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
			math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z)
		local lo, hi = cf.Position - ext, cf.Position + ext
		box[p] = { lo, hi }
		for x = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
			for y = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do
				for z = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
					local k = key(x, y, z)
					local c = hash[k]
					if not c then c = {} hash[k] = c end
					table.insert(c, p)
				end
			end
		end
	end
end
local function near(lo, hi, fn) -- calls fn(q) once for every part whose box overlaps [lo, hi]
	local seen = {}
	for x = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
		for y = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do
			for z = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
				for _, q in hash[key(x, y, z)] or {} do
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
local function inRock(pt) -- the exact (oriented) test against cave rock
	return near(pt, pt, function(q)
		if not shell[q] then return false end
		local l = q.CFrame:PointToObjectSpace(pt)
		local s = q.Size / 2
		return math.abs(l.X) <= s.X and math.abs(l.Y) <= s.Y and math.abs(l.Z) <= s.Z
	end)
end
local rockList = {}
for _, c in caves:GetChildren() do
	local n = c.Name:gsub("^L2_", "")
	if ROCK[n] or n == "Clay" then table.insert(rockList, c) end
end
local rockParams = RaycastParams.new()
rockParams.FilterType = Enum.RaycastFilterType.Include
rockParams.FilterDescendantsInstances = rockList
local lights = {}
for _, l in caves:GetDescendants() do
	if l:IsA("PointLight") and l.Enabled and l.Parent:IsA("BasePart") then table.insert(lights, l) end
end

local seenModel = {}
local budget = os.clock() + 25 -- stay inside one MCP call
local PAD = Vector3.new(0.3, 0.3, 0.3)
for i, p in parts do
	if os.clock() > budget then out.truncated = i break end
	local f = top(p)
	local isShell = shell[p]
	local wallish = isShell and (f == "Walls" or p.Name == "CaveRock" or p.Name == "GalleryWall")
	local floorish = isShell and (f == "Floor" or p.Name == "Floor" or p.Name == "GalleryFloor")
	local b = box[p]
	if wallish and p.Size.Y >= 8 then -- longwall
		for _, ax in { { Vector3.xAxis, p.Size.Z, p.Size.X }, { Vector3.zAxis, p.Size.X, p.Size.Z } } do
			if ax[2] >= 24 then
				local hitAny = false
				for _, s in { 1, -1 } do
					local n = p.CFrame:VectorToWorldSpace(ax[1] * s)
					local o = p.Position + n * (ax[3] / 2 + 0.05)
					if not workspace:Raycast(o, n * 3, rockParams) and not near(o + n * 0.6 - PAD * 3, o + n * 2.4 + PAD * 3, function(q) return q ~= p end) then
						add("longwall", p, string.format("face %.0f x %.0f studs open to the air", ax[2], p.Size.Y))
						hitAny = true
						break
					end
				end
				if hitAny then break end
			end
		end
	end
	if floorish then -- flatfloor
		local area = p.Size.X * p.Size.Z
		if area >= 256 then
			local topY = b[2].Y
			local n = 0
			near(Vector3.new(b[1].X, topY, b[1].Z), Vector3.new(b[2].X, topY + 3, b[2].Z), function(q) if not shell[q] then n += 1 end return false end)
			if n < area / 64 then add("flatfloor", p, string.format("%.0f sq studs, %d details on it", area, n)) end
		end
	end
	if wallish then -- contrast
		local hard, L = 0, lum(p.Color)
		near(b[1] - Vector3.new(0.1, 0.1, 0.1), b[2] + Vector3.new(0.1, 0.1, 0.1), function(q)
			if q ~= p and shell[q] and q.Name == p.Name and top(q) == f and math.abs(lum(q.Color) - L) >= 0.08 then hard += 1 end
			return false
		end)
		if hard >= 3 then add("contrast", p, hard .. " neighbours differ by 0.08+ in lightness") end
	end
	if floorish and f == "Floor" then -- step
		local topY = b[2].Y
		near(b[1] - Vector3.new(0.1, 0, 0.1), b[2] + Vector3.new(0.1, 0, 0.1), function(q)
			if q == p or not shell[q] or top(q) ~= "Floor" then return false end
			local d = math.abs(box[q][2].Y - topY)
			if d < 1.5 or d > 6 then return false end
			local edge = Vector3.new(math.clamp(q.Position.X, b[1].X, b[2].X), (topY + box[q][2].Y) / 2, math.clamp(q.Position.Z, b[1].Z, b[2].Z))
			local ramp = near(edge - Vector3.new(2.5, 5, 2.5), edge + Vector3.new(2.5, 5, 2.5), function(r) return top(r) == "Ramps" end)
			if not ramp then add("step", p, string.format("a %.1f-stud step to %s with no ramp", d, q.Name)) return true end
			return false
		end)
	end
	if (DRESS[f] or (f == "Clay" and not isShell)) and p.Transparency < 0.95 and p.Size.Magnitude > 0.6 then -- floating / buried
		local m = p:FindFirstAncestorOfClass("Model")
		if m and m ~= caves and m:IsDescendantOf(caves) then
			if not seenModel[m] then
				seenModel[m] = true
				local touching = false
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and box[d] then
						touching = near(box[d][1] - PAD, box[d][2] + PAD, function(q) return not q:IsDescendantOf(m) end)
						if touching then break end
					end
				end
				if not touching then add("floating", p, "its model " .. m.Name .. " touches nothing") end
			end
		elseif not near(b[1] - PAD, b[2] + PAD, function(q) return q ~= p end) then
			add("floating", p, "touches nothing")
		end
		if p.Size.Magnitude > 2 and inRock(p.Position) and inRock(p.Position + p.CFrame.UpVector * (p.Size.Y / 2 + 0.05)) then add("buried", p, "centre and top inside cave rock") end
	end
	if p.Material == Enum.Material.Neon and p.Transparency < 0.3 and math.max(p.Size.X, p.Size.Y, p.Size.Z) >= 2.5 then -- glare
		add("glare", p, "opaque Neon, " .. math.floor(math.max(p.Size.X, p.Size.Y, p.Size.Z) * 10) / 10 .. " studs")
	elseif not isShell and p.Material ~= Enum.Material.Neon and p.Transparency < 0.5 and lum(p.Color) >= 0.72 and math.max(p.Size.X, p.Size.Y, p.Size.Z) >= 3 then
		for _, l in lights do
			if l.Brightness >= 0.25 and (l.Parent.Position - p.Position).Magnitude < 5 + math.max(p.Size.X, p.Size.Z) / 2 then
				add("glare", p, string.format("pale (%.2f) beside a %.2f light at %.1f studs", lum(p.Color), l.Brightness, (l.Parent.Position - p.Position).Magnitude))
				break
			end
		end
	end
	if (isShell or DRESS[f] or f == "Clay") and math.min(p.Size.X, p.Size.Y, p.Size.Z) < 0.25 and math.max(p.Size.X, p.Size.Y, p.Size.Z) > 3 and p.Transparency < 0.5 then
		add("thin", p, "a paper slab")
	end
end
for _, l in lights do
	if l.Brightness > 0.5 then
		local nearest = math.huge
		for _, d in { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis } do
			local h = workspace:Raycast(l.Parent.Position, d * 4, rockParams)
			if h then nearest = math.min(nearest, h.Distance) end
		end
		if nearest < 4 then add("glare", l.Parent, string.format("a %.2f light %.1f studs from rock (burns white)", l.Brightness, nearest)) end
	end
end
out.counts, out.lists, out.parts, out.byName = counts, lists, #parts, byName
return HS:JSONEncode(out)
