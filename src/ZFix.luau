-- ServerScriptService.ZFix: removes z-fighting from a built model (the user, 2026-11-08: "parts clip instead of merging ... check
-- for this automatically"). Two visible block parts whose faces lie on the same plane, face the same way and overlap flicker;
-- ZFix pushes the smaller part's face 0.04 studs outward so one face always wins. HubBuilder and CaveBuilder call it last.
-- Covers blocks that are axis-aligned or turned in 90-degree steps (what the builders make). The check that it worked is
-- Games/Pixel Depth/spike/zfight_scan.luau (same face test, read only).
local ZFix = {}

local EPS, PUSH = 0.02, 0.04
local FLAT = { [Enum.Material.SmoothPlastic] = true, [Enum.Material.Plastic] = true, [Enum.Material.Neon] = true, [Enum.Material.Glass] = true, [Enum.Material.ForceField] = true } -- untextured: a same-colour twin looks like one surface

local function axisOf(v)
	if math.abs(v.X) > 0.999 then return 1 elseif math.abs(v.Y) > 0.999 then return 2 elseif math.abs(v.Z) > 0.999 then return 3 end
end

local function facesOf(p)
	local cf, sz = p.CFrame, p.Size
	local local3 = { cf.RightVector, cf.UpVector, cf.LookVector }
	local ext, map = { 0, 0, 0 }, {}
	for i = 1, 3 do
		local a = axisOf(local3[i])
		if not a then return nil end
		ext[a] = ({ sz.X, sz.Y, sz.Z })[i] / 2
		map[a] = i -- world axis -> local size index
	end
	local c = { cf.Position.X, cf.Position.Y, cf.Position.Z }
	local out = {}
	for a = 1, 3 do
		local b, d = a % 3 + 1, (a + 1) % 3 + 1
		for _, s in { -1, 1 } do
			table.insert(out, { p = p, a = a, s = s, li = map[a], k = c[a] + s * ext[a], b0 = c[b] - ext[b], b1 = c[b] + ext[b], d0 = c[d] - ext[d], d1 = c[d] + ext[d], vol = sz.X * sz.Y * sz.Z })
		end
	end
	return out
end

local vox = {} -- isVoxel per part for one fix() call (asked for every face pair: a gsub, an attribute and two ancestor walks each time)
local function isVoxelRaw(p) -- a block of a Cave v2 rock or floor (CaveV2 builds them into folders Walls and Floor; directive v13: or into a streaming chunk model inside them)
	local f = p.Parent
	if f and f:IsA("Model") and f:GetAttribute("CaveChunk") then f = f.Parent end
	-- (not "under Caves": CaveV2 runs its own pass on its model before the model joins workspace.Caves, so its blocks were taken for
	-- props and pushed, 0.04 a pass up to 4.2 studs, and their overlap flickered: terrain doctor aud9 seed 1, 2026-11-30)
	-- and layer 2's folders join Caves as L2_Walls / L2_Floor
	local fn = f and (f.Name:gsub("^L2_", ""))
	return f ~= nil and ((p.Name == "Rock" and fn == "Walls") or (p.Name == "Floor" and fn == "Floor")) and (p:FindFirstAncestor("Caves") ~= nil or p:FindFirstAncestor("CavesV2") ~= nil)
end
local function isVoxel(p)
	local v = vox[p]
	if v == nil then v = isVoxelRaw(p) vox[p] = v end
	return v
end

-- one pass; returns the number of faces pushed
local function pass(root, PUSH)
	local buckets = {}
	for _, p in root:GetDescendants() do
		if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Transparency < 0.95 then
			for _, f in facesOf(p) or {} do
				local key = f.a .. ":" .. f.s .. ":" .. math.floor(f.k / EPS + 0.5)
				buckets[key] = buckets[key] or {}
				table.insert(buckets[key], f)
			end
		end
	end
	local pushed = {} -- [part] = { [face key] = true }: each face moves once
	local n = 0
	for _, list in buckets do
		if #list > 1 then
			table.sort(list, function(x, y) return x.b0 < y.b0 end)
			for i = 1, #list do
				local f = list[i]
				for j = i + 1, #list do
					local g = list[j]
					if g.b0 >= f.b1 - EPS then break end
					if f.p ~= g.p and math.min(f.d1, g.d1) - math.max(f.d0, g.d0) > EPS and math.min(f.b1, g.b1) - math.max(f.b0, g.b0) > EPS
						and (f.p.Color ~= g.p.Color or f.p.Material ~= g.p.Material or f.p.MaterialVariant ~= g.p.MaterialVariant or not FLAT[f.p.Material]
							or f.p:FindFirstChildWhichIsA("Texture") or g.p:FindFirstChildWhichIsA("Texture")) then -- same colour, different skins still flicker; so does one textured material (terrain doctor v2)
						local m = f.vol <= g.vol and f or g -- the smaller part steps forward
						-- cave voxel blocks never move: Cave v2's greedy blocks only touch, never overlap, and pushing them made new
						-- overlaps with their neighbours pass after pass (11-20 pairs west of the Clay hall, 2026-11-20). The prop moves instead.
						local fv, gv = isVoxel(f.p), isVoxel(g.p)
						local shrink = fv and gv -- two voxel blocks: the smaller one's face steps IN (a push made new overlaps; a shrink cannot)
						if fv and not gv then m = g elseif gv and not fv then m = f end
						if shrink then -- only a face the other face covers whole: a partly covered one opened see-through cracks (aud5: 21 gaps)
							local o = m == f and g or f
							local covered = m.b0 >= o.b0 - EPS and m.b1 <= o.b1 + EPS and m.d0 >= o.d0 - EPS and m.d1 <= o.d1 + EPS
							if not covered or ({ m.p.Size.X, m.p.Size.Y, m.p.Size.Z })[m.li] < 0.6 then m = nil end
						end
						local tag = m and (m.a .. ":" .. m.s)
						if m then pushed[m.p] = pushed[m.p] or {} end
						if m and not pushed[m.p][tag] then
							pushed[m.p][tag] = true
							local p = m.p
							local sz = { p.Size.X, p.Size.Y, p.Size.Z }
							local d = shrink and -PUSH or PUSH
							sz[m.li] += d
							local shift = Vector3.new(m.a == 1 and 1 or 0, m.a == 2 and 1 or 0, m.a == 3 and 1 or 0) * (m.s * d / 2)
							p.Size = Vector3.new(sz[1], sz[2], sz[3])
							p.CFrame = p.CFrame + shift
							n += 1
						end
					end
				end
			end
		end
	end
	return n
end

-- v2 (2026-11-29, terrain doctor v2 caught what the axis pass misses): blocks at ANY turn and wedges. Each flat face that runs
-- along one of the part's own axes (all of a block's, a wedge's bottom, back and sides; never the slope) is keyed by its outward
-- normal and plane; two coplanar faces facing the same way whose outlines overlap (2D separating axes) flicker, and the smaller
-- part grows 0.04 studs along that local axis and shifts half of it outward so its face always wins. Voxel blocks never move.
local function anyFaces(p)
	local cf, s = p.CFrame, p.Size / 2
	local ax = { { cf.XVector, s.X, 1, cf.YVector, s.Y, cf.ZVector, s.Z }, { cf.YVector, s.Y, 2, cf.XVector, s.X, cf.ZVector, s.Z }, { cf.ZVector, s.Z, 3, cf.XVector, s.X, cf.YVector, s.Y } }
	local out = {}
	for _, a in ax do
		for _, sg in { -1, 1 } do
			local wedgeSkip = p:IsA("WedgePart") and ((a[3] == 2 and sg == 1) or (a[3] == 3 and sg == -1)) -- a wedge has no top and no front: its slope
			if not wedgeSkip then
				local n = a[1] * sg
				local c = cf.Position + n * a[2]
				local u, v = a[4] * a[5], a[6] * a[7]
				local pts = { c - u - v, c + u - v, c + u + v, c - u + v }
				if p:IsA("WedgePart") and a[3] == 1 then pts = { c - u - v, c - u + v, c + u + v } end -- a triangle side: the low front, the low back and the high back corners
				table.insert(out, { p = p, n = n, li = a[3], pts = pts, c = c, vol = p.Size.X * p.Size.Y * p.Size.Z })
			end
		end
	end
	return out
end
local function sep2(A, B) -- the smallest overlap of two convex outlines along all their edge normals
	local best = math.huge
	for _, poly in { A, B } do
		for i = 1, #poly do
			local e = poly[i % #poly + 1] - poly[i]
			if e.Magnitude > 1e-6 then
				local ax = Vector2.new(-e.Y, e.X).Unit
				local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
				for _, q in A do local d = q:Dot(ax) a0, a1 = math.min(a0, d), math.max(a1, d) end
				for _, q in B do local d = q:Dot(ax) b0, b1 = math.min(b0, d), math.max(b1, d) end
				best = math.min(best, math.min(a1, b1) - math.max(a0, b0))
			end
		end
	end
	return best
end
local FLAT2 = { [Enum.Material.SmoothPlastic] = true, [Enum.Material.Plastic] = true, [Enum.Material.Neon] = true, [Enum.Material.Glass] = true, [Enum.Material.ForceField] = true }
local function passAny(root, PUSH)
	local buckets = {}
	for _, p in root:GetDescendants() do
		if ((p:IsA("Part") and p.Shape == Enum.PartType.Block) or p:IsA("WedgePart")) and p.Transparency < 0.95 and not p:FindFirstChildOfClass("SpecialMesh") then
			for _, f in anyFaces(p) do
				-- the same rounding as a string key, as one exact integer (no string.format per face, ~140k at startup)
				-- shortcut: exact while a plane lies within 20,000 studs of the origin (the worlds sit inside 4,000)
				local key = ((math.floor(f.n.X * 500 + 0.5) + 500) * 1001 + math.floor(f.n.Y * 500 + 0.5) + 500) * 1001 * 2e6 + (math.floor(f.n.Z * 500 + 0.5) + 500) * 2e6 + math.floor(f.n:Dot(f.c) / EPS + 0.5) + 1e6
				local l = buckets[key]
				if not l then l = {} buckets[key] = l end
				table.insert(l, f)
			end
		end
	end
	local pushed, n = {}, 0
	for _, list in buckets do
		if #list > 1 and #list < 40000 then -- the town's ground tops share one plane: 4000 skipped all of it (Hub EdgeStone / Lane)
			local nn = list[1].n
			local u = (math.abs(nn.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis):Cross(nn).Unit
			local v = nn:Cross(u)
			for _, f in list do
				f.P = {}
				f.lo, f.hi = math.huge, -math.huge
				f.vlo, f.vhi = math.huge, -math.huge
				for i, q in f.pts do f.P[i] = Vector2.new(q:Dot(u), q:Dot(v)) f.lo, f.hi = math.min(f.lo, f.P[i].X), math.max(f.hi, f.P[i].X) f.vlo, f.vhi = math.min(f.vlo, f.P[i].Y), math.max(f.vhi, f.P[i].Y) end
			end
			table.sort(list, function(x, y) return x.lo < y.lo end)
			for i = 1, #list do
				local f = list[i]
				for j = i + 1, #list do
					local g = list[j]
					if g.lo >= f.hi - EPS then break end
					-- the second axis first (cheap): an overlap along any axis is at least the SAT overlap, so a pair it rejects sep2 rejects too;
					-- it spares the property reads and the SAT for most pairs (0.46 of the caves' 0.66 s clean pass, 2026-11-30)
					if f.p ~= g.p and math.min(f.vhi, g.vhi) - math.max(f.vlo, g.vlo) > EPS
						and (f.p.Color ~= g.p.Color or f.p.Material ~= g.p.Material or not FLAT2[f.p.Material]) and sep2(f.P, g.P) > EPS then
						local m = f.vol <= g.vol and f or g
						local fv, gv = isVoxel(f.p), isVoxel(g.p)
						local shrink = false -- two voxel blocks at a turn: left alone (the axis pass shrinks covered ones)
						if fv and gv then m = nil elseif fv then m = g elseif gv then m = f end
						local tag = m and (m.li .. ":" .. tostring(m.n))
						if m then pushed[m.p] = pushed[m.p] or {} end
						if m and not pushed[m.p][tag] then
							pushed[m.p][tag] = true
							local p = m.p
							local sz = { p.Size.X, p.Size.Y, p.Size.Z }
							local d = shrink and -PUSH or PUSH
							sz[m.li] += d
							p.Size = Vector3.new(sz[1], sz[2], sz[3])
							p.CFrame = p.CFrame + m.n * (d / 2)
							n += 1
						end
					end
				end
			end
		end
	end
	return n
end

-- passes until clean (a face pushed in one pass can land on another pushed face; the next pass separates them)
function ZFix.fix(root)
	table.clear(vox)
	local total = 0
	for i = 1, 8 do
		local n = pass(root, PUSH + (i - 1) * 0.012) -- a different step each pass: two faces pushed by the same step stayed coplanar (11 hub lane pairs, 2026-11-10)
		total += n
		if n == 0 then break end
	end
	for i = 1, 6 do -- then the turned blocks and the wedges
		local n = passAny(root, PUSH + (i - 1) * 0.012)
		total += n
		if n == 0 then break end
	end
	table.clear(vox) -- no part kept alive by the cache
	return total
end

return ZFix
