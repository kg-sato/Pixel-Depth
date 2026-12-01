-- ServerScriptService.WorldTidy (2026-11-29 overnight; the terrain doctor v2's systemic root causes, vault Briefs/Overnight
-- Directive - Rig Fix, Zero-H Terrain and Director's Canvas). One pass after a world is built, before ZFix:
--   1 SEAT: a prop (or a chain of props that only touch each other) with no chain of touching parts back to grounded rock or the
--     town's own ground is moved, whole, the shortest way (down first, then sideways, then up) onto the nearest held surface
--     within 0.6 studs, so it rests on it (the doctor's floating rule: touching = within 0.12 studs). Further than 0.6 it stays.
--   2 CLEAR: two systems' geometry jammed into each other (15%+ of the smaller one's volume, on a 6 x 6 x 6 grid) loses its
--     clutter piece (a talus chip, a pebble, a tuft, a CaveProps part), never a kit, camp, deposit, light or landmark part; a
--     rock box of one cave generator buried 85%+ inside another's rock (Cave v2 rock inside the Clay hall's floor) goes too.
-- Works on its own box index (decor often has CanQuery off), so the model need not be in the workspace yet.
local M = {}
local CELL, PAD, REACH = 8, 0.12, 0.6

local function worldBox(cf, size)
	local s = size / 2
	local ext = Vector3.new(math.abs(cf.XVector.X) * s.X + math.abs(cf.YVector.X) * s.Y + math.abs(cf.ZVector.X) * s.Z,
		math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z,
		math.abs(cf.XVector.Z) * s.X + math.abs(cf.YVector.Z) * s.Y + math.abs(cf.ZVector.Z) * s.Z)
	return cf.Position - ext, cf.Position + ext
end
local GRID6 = { -5 / 6, -1 / 2, -1 / 6, 1 / 6, 1 / 2, 5 / 6 }
local function inside(q, pt)
	local l = q.CFrame:PointToObjectSpace(pt)
	local s = q.Size / 2 - Vector3.new(0.01, 0.01, 0.01)
	return math.abs(l.X) <= s.X and math.abs(l.Y) <= s.Y and math.abs(l.Z) <= s.Z
end
local function shareOf(a, b) -- the fraction of a's grid points inside b
	local s, n = a.Size / 2, 0
	for _, x in GRID6 do for _, y in GRID6 do for _, z in GRID6 do
		if inside(b, (a.CFrame * CFrame.new(s.X * x, s.Y * y, s.Z * z)).Position) then n += 1 end
	end end end
	return n / 216
end

-- opt.rock(p, top) -> grounded rock; opt.ground(top) -> the root's own ground; opt.clutter(p, top) -> may be removed
function M.tidy(root, opt)
	local parts, box, hash, topOf = {}, {}, {}, {}
	local function top(p)
		local t = topOf[p]
		if t then return t end
		local a = p
		while a.Parent and a.Parent ~= root and a.Parent ~= workspace do a = a.Parent end
		t = (a.Name:gsub("^L2_", ""))
		topOf[p] = t
		return t
	end
	local function hk(x, y, z) return (x + 50000) * 1e10 + (y + 50000) * 1e5 + (z + 50000) end -- a number, not a string built per cell lookup (exact below 2^53 for any cell within 400,000 studs)
	local modelOf = {} -- each part's model, looked up once (asked for every candidate pair, it was the pass's main cost at startup)
	local function model(p)
		local m = modelOf[p]
		if m == nil then m = p:FindFirstAncestorOfClass("Model") or false modelOf[p] = m end
		return m or nil
	end
	local function index(p)
		local lo, hi = worldBox(p.CFrame, p.Size)
		box[p] = { lo, hi }
		for x = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do for y = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do for z = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
			local k = hk(x, y, z)
			hash[k] = hash[k] or {}
			table.insert(hash[k], p)
		end end end
	end
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.95 then table.insert(parts, p) index(p) end
	end
	local function near(lo, hi, fn)
		local seen = {}
		for x = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do for y = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do for z = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
			for _, q in hash[hk(x, y, z)] or {} do
				if not seen[q] then
					seen[q] = true
					local b = box[q]
					if b[1].X <= hi.X and b[2].X >= lo.X and b[1].Y <= hi.Y and b[2].Y >= lo.Y and b[1].Z <= hi.Z and b[2].Z >= lo.Z then
						if fn(q) then return true end
					end
				end
			end
		end end end
		return false
	end
	local pad = Vector3.new(PAD, PAD, PAD)
	local function touches(p, fn) local b = box[p] return near(b[1] - pad, b[2] + pad, fn) end
	local rock = {}
	for _, p in parts do if opt.rock(p, top(p)) then rock[p] = true end end

	-- 2 CLEAR first (a jammed piece removed is one less to seat)
	local removed, gone, lifted = 0, {}, {}
	local done = {}
	for i, p in parts do done[p] = i end
	for _, p in parts do
		if not gone[p] and math.min(p.Size.X, p.Size.Y, p.Size.Z) >= 0.15 then -- 0.15 (was 0.3): a 0.2 lichen fleck grew to 0.3 in the z-fix pass after this and then counted as jammed (cave18)
			local b = box[p]
			near(b[1], b[2], function(q)
				if q == p or gone[q] or gone[p] or done[q] < done[p] or math.min(q.Size.X, q.Size.Y, q.Size.Z) < 0.15 then return false end
				if top(p) == top(q) then return false end -- one system's own stacked pieces
				local mp, mq = model(p), model(q)
				if mp and mp == mq and mp ~= root and #mp:GetChildren() < 200 then return false end
				local va, vb = p.Size.X * p.Size.Y * p.Size.Z, q.Size.X * q.Size.Y * q.Size.Z
				local small, big = (va <= vb) and p or q, (va <= vb) and q or p
				if rock[small] and rock[big] then
					if opt.ground(top(small)) and opt.ground(top(big)) then return false end
					local smallGives = opt.removableRock and opt.removableRock(small, top(small))
					if smallGives or (opt.removableRock and opt.removableRock(big, top(big))) then -- either rock may be the generator's: the smaller one is trimmed
						local f = shareOf(small, big)
						if f >= 0.85 then if smallGives then gone[small] = true end
						elseif f > 0.15 and small.CFrame.Rotation:FuzzyEq(CFrame.identity, 1e-3) and big.CFrame.Rotation:FuzzyEq(CFrame.identity, 1e-3) then
							-- trim the generator's box back to the other rock's face along the shallowest axis (no hole: the other rock fills it)
							local a, b2 = box[small], box[big]
							local ov = { X = math.min(a[2].X, b2[2].X) - math.max(a[1].X, b2[1].X), Y = math.min(a[2].Y, b2[2].Y) - math.max(a[1].Y, b2[1].Y), Z = math.min(a[2].Z, b2[2].Z) - math.max(a[1].Z, b2[1].Z) }
							local ax = (ov.X <= ov.Y and ov.X <= ov.Z) and "X" or (ov.Y <= ov.Z and "Y" or "Z")
							local sz = { X = small.Size.X, Y = small.Size.Y, Z = small.Size.Z }
							if sz[ax] - ov[ax] < 0.3 then if smallGives then gone[small] = true end else
								local dir = small.Position[ax] < big.Position[ax] and -1 or 1
								sz[ax] -= ov[ax]
								small.Size = Vector3.new(sz.X, sz.Y, sz.Z)
								small.CFrame = small.CFrame + Vector3.new(ax == "X" and 1 or 0, ax == "Y" and 1 or 0, ax == "Z" and 1 or 0) * (dir * ov[ax] / 2)
								index(small)
							end
						end
					end
				elseif not rock[small] and not rock[big] then
					local cs, cb = opt.clutter(small, top(small)), opt.clutter(big, top(big))
					local victim = (cs and small) or (cb and big) or nil
					if not victim and opt.yields then -- an older system's piece gives way to the newer one built over it
						if opt.yields(small, top(small), top(big)) then victim = small elseif opt.yields(big, top(big), top(small)) then victim = big end
					end
					if not victim and opt.lift then -- a gameplay piece (a deposit) jammed into a deck: lifted onto it, whole
						for _, pair in { { small, big }, { big, small } } do
							local m = opt.lift(pair[1], top(pair[1]))
							if m and not lifted[m] then
								local _, msz = m:GetBoundingBox()
								local bottom = m:GetBoundingBox().Position.Y - msz.Y / 2
								local up = box[pair[2]][2].Y - bottom
								if up > 0 and up <= 2.5 and shareOf(small, big) > 0.15 then
									lifted[m] = { up + 0.02, pair[2] } -- undone below if this support is cleared later in the pass
									m:PivotTo(m:GetPivot() + Vector3.new(0, up + 0.02, 0))
									for _, d in m:GetDescendants() do if d:IsA("BasePart") and box[d] then index(d) end end
								end
								break
							end
						end
					end
					if victim and shareOf(small, big) > 0.15 then
						gone[victim] = true
						if opt.with then for _, q2 in opt.with(victim) do gone[q2] = true end end -- its own pieces go with it (a mushroom's stem, cap and top)
					end
				end
				return false
			end)
		end
	end
	for m, l in lifted do -- a deposit lifted onto a stone that this same pass then cleared: back down where it stood (cave8: 4 camp deposits hung 0.22 up)
		if type(l) == "table" and gone[l[2]] and m.Parent then
			m:PivotTo(m:GetPivot() - Vector3.new(0, l[1], 0))
			for _, d in m:GetDescendants() do if d:IsA("BasePart") and box[d] then index(d) end end
		end
	end
	local propGone = {} -- a prop that lost any piece goes whole: a trimmed root cluster left its top strand hanging (seed audit p3l, 2026-12-01)
	for p in gone do
		local pm = p.Parent and p:FindFirstAncestorOfClass("Model")
		while pm and pm.Parent and pm.Parent:IsA("Model") and pm.Parent.Parent and pm.Parent.Parent.Name == "Props" do pm = pm.Parent end
		if pm and pm.Parent and pm.Parent.Name == "Props" then propGone[pm] = true end
		p:Destroy() removed += 1
	end
	for pm in propGone do if pm.Parent then pm:Destroy() end end
	local live = {}
	for _, p in parts do if not gone[p] then table.insert(live, p) end end
	parts = live

	-- 1 SEAT: the support graph, then each unheld cluster moved onto the nearest held surface
	local grp, gVol, gN = {}, {}, {}
	local id = 0
	for _, p in parts do
		if rock[p] and not grp[p] then
			id += 1
			local stack, vol, n = { p }, 0, 0
			grp[p] = id
			while #stack > 0 do
				local q = table.remove(stack)
				vol += q.Size.X * q.Size.Y * q.Size.Z
				n += 1
				touches(q, function(r) if rock[r] and not gone[r] and not grp[r] then grp[r] = id table.insert(stack, r) end return false end)
			end
			gVol[id], gN[id] = vol, n
		end
	end
	local maxVol = 0
	for _, v in gVol do maxVol = math.max(maxVol, v) end
	local held, queue = {}, {}
	for _, p in parts do
		if (grp[p] and (gVol[grp[p]] >= maxVol * 0.15 or gN[grp[p]] > 30)) or opt.ground(top(p)) then held[p] = true table.insert(queue, p) end
	end
	local function spread()
		while #queue > 0 do
			local q = table.remove(queue)
			touches(q, function(r) if not gone[r] and not held[r] then held[r] = true table.insert(queue, r) end return false end)
		end
	end
	spread()
	local seated, left = 0, 0
	local inCluster = {}
	local DIRS = { Vector3.new(0, -1, 0), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1), Vector3.new(0, 1, 0) }
	for _, p in parts do
		if not held[p] and not inCluster[p] and not rock[p] then
			local cl, stack = {}, { p }
			inCluster[p] = true
			while #stack > 0 do
				local q = table.remove(stack)
				table.insert(cl, q)
				touches(q, function(r) if not held[r] and not inCluster[r] and not gone[r] and not rock[r] then inCluster[r] = true table.insert(stack, r) end return false end)
			end
			-- the shortest move along an axis that brings any cluster box within touch of a held box
			local best, bestDir = math.huge, nil
			for di, dir in DIRS do
				for _, q in cl do
					local b = box[q]
					local lo, hi = b[1] - Vector3.new(REACH, REACH, REACH), b[2] + Vector3.new(REACH, REACH, REACH)
					near(lo, hi, function(r)
						if held[r] and not inCluster[r] then
							local c = box[r]
							local ax = dir.X ~= 0 and "X" or (dir.Y ~= 0 and "Y" or "Z")
							local o1, o2 = ax == "X" and "Y" or "X", ax == "Z" and "Y" or "Z"
							if ax == "Y" then o1, o2 = "X", "Z" end
							if math.min(b[2][o1], c[2][o1]) - math.max(b[1][o1], c[1][o1]) > 0.05 and math.min(b[2][o2], c[2][o2]) - math.max(b[1][o2], c[1][o2]) > 0.05 then
								local s = dir[ax]
								local gap = s > 0 and (c[1][ax] - b[2][ax]) or (b[1][ax] - c[2][ax])
								local w = gap + (di - 1) * 0.001 -- ties go down first
								if gap > PAD and gap <= REACH and w < best then best, bestDir = w, dir end
							end
						end
						return false
					end)
				end
			end
			if bestDir then
				local move = bestDir * (best - 0.03)
				for _, q in cl do q.CFrame = q.CFrame + move index(q) held[q] = true table.insert(queue, q) end -- re-indexed: later seats see where it went
				seated += 1
				spread()
			else
				-- out of reach: a cluster of small clutter (pebbles, chips: under 3 cubic studs, every piece clutter) is cut rather
				-- than left hanging in the air; anything else stays for its builder to fix (the doctor names the line)
				local vol, allClutter = 0, true
				for _, q in cl do vol += q.Size.X * q.Size.Y * q.Size.Z if not opt.clutter(q, top(q)) then allClutter = false end end
				if allClutter and vol < 4.5 then
					for _, q in cl do
						gone[q] = true
						local pm = q.Parent and q:FindFirstAncestorOfClass("Model")
						q:Destroy() removed += 1
						if pm and pm.Parent and pm.Parent.Name == "Props" then pm:Destroy() end -- the rest of a trimmed prop goes with it
					end
				else
					left += 1
				end
			end
		end
	end
	return { seated = seated, floating = left, removed = removed }
end

-- the caves: rock is the shell folders and the Clay hall's own rock; nothing is a "ground"; clutter is dressing chips
local CLAYROCK = { CaveRock = true, Floor = true, GalleryWall = true, GalleryFloor = true }
local ROCKF = { Walls = true, Floor = true, Ramps = true }
local CAVE_CLUTTER_NAMES = { Talus = true, Pebble = true, Pebbles = true, Rubble = true, Chip = true, Stalagmite = true, Stalactite = true, RimLip = true,
	Boulder = true, SedimentSlab = true, RimBasin = true, Curtain = true, Lichen = true } -- floor dressing buried in a landmark (the World Root, the Titan's face, the drapery; cave5/8 scans)
local function signOf(p) -- the rest of a fork signpost (post, foot, boards, tips): it goes whole when it lands inside a landmark
	local out = {}
	local pm = p:FindFirstAncestorOfClass("Model")
	if pm and pm.Parent and pm.Parent.Name == "Props" then -- a small prop (a rubble pile with its gem) goes whole: a gem was left hanging (cave13 "loose from its model")
		local bits = pm:GetDescendants()
		if #bits <= 48 then for _, q in bits do if q:IsA("BasePart") and q ~= p then table.insert(out, q) end end end -- 48 (was 16): a hanging root cluster has about 20 strands, and trimming one left the rest floating (seed audit p3j, 2026-12-01)
		return out
	end
	if p.Parent and p.Parent.Name == "Camp" then -- a camp piece that gave way: what stood on it goes too (the small crate on the big one)
		local top = p.Position.Y + p.Size.Y / 2
		for _, q in p.Parent:GetChildren() do
			if q ~= p and q:IsA("BasePart") then
				local qb = q.Position.Y - q.Size.Y / 2
				local l = p.CFrame:PointToObjectSpace(q.Position)
				if math.abs(qb - top) < 0.15 and math.abs(l.X) <= p.Size.X / 2 and math.abs(l.Z) <= p.Size.Z / 2 then table.insert(out, q) end
			end
		end
		return out
	end
	-- a fixture of several named pieces goes whole: a signpost (Sign*, 5 studs), a route lantern (RouteLantern*, 1.5), a shrine lantern (Lantern*, 1.2)
	local pre, r = nil, 0
	for _, g in { { "Sign", 5 }, { "RouteLantern", 1.5 }, { "Lantern", 1.2 } } do if string.sub(p.Name, 1, #g[1]) == g[1] then pre, r = g[1], g[2] break end end
	if not pre or not p.Parent then return out end
	for _, q in p.Parent:GetChildren() do
		if q ~= p and q:IsA("BasePart") and string.sub(q.Name, 1, #pre) == pre and ((q.Position - p.Position) * Vector3.new(1, 0, 1)).Magnitude < r then table.insert(out, q) end
	end
	return out
end
-- a prop piece that touches no other piece of its own prop (0.12 studs, world boxes, the terrain doctor's rule) takes its whole prop
-- with it: the seat pass moves each clutter cluster on its own, and a hanging root's top piece was seated into the roof apart from
-- its strand (seed audit p3p, 2026-12-01); small neon bits (bulbs, sparks) may float
function M.looseProps(root)
	local props, n = root:FindFirstChild("Props"), 0
	for _, m in props and props:GetChildren() or {} do
		local ps = {}
		for _, d in m:GetDescendants() do if d:IsA("BasePart") and d.Transparency < 0.95 then table.insert(ps, d) end end
		if #ps < 2 or #ps > 120 then continue end
		local box = {}
		for _, q in ps do local lo, hi = worldBox(q.CFrame, q.Size) box[q] = { lo - Vector3.one * 0.12, hi + Vector3.one * 0.12 } end
		for _, q in ps do
			if q.Size.Magnitude <= 0.6 or (q.Material == Enum.Material.Neon and math.max(q.Size.X, q.Size.Y, q.Size.Z) <= 1.5) then continue end
			local a, touch = box[q], false
			for _, r in ps do
				local c = box[r]
				if r ~= q and a[1].X <= c[2].X and c[1].X <= a[2].X and a[1].Y <= c[2].Y and c[1].Y <= a[2].Y and a[1].Z <= c[2].Z and c[1].Z <= a[2].Z then touch = true break end
			end
			if not touch then m:Destroy() n += 1 break end
		end
	end
	return n
end
function M.caves(root)
	local res = M.tidy(root, {
		rock = function(p, t) return ROCKF[t] or (t == "Clay" and CLAYROCK[p.Name]) end,
		ground = function() return false end,
		clutter = function(p, t) return t == "Props" or (t == "Decor" and CAVE_CLUTTER_NAMES[p.Name]) or (t == "Landmark" and (p.Name == "GlowPebble" or p.Name == "DigLamp")) or false end,
		removableRock = function(p, t) return ROCKF[t] == true end, -- Cave v2's boxes give way to the Clay hall's hand-built rock
		yields = function(_, t, other) return (t == "Camp" and other == "Kit") or (t == "Wayfinding" and (other == "Landmark" or other == "Deposits" or other == "Kit" or other == "Nests"))
			or (t == "Shrines" and other == "Vignettes") end, -- a lost lantern set down inside a peek rock (aud7) -- the old camp's stones under the kit's new hearth; a signpost planted inside a landmark
		with = signOf,
		lift = function(p, t) if t ~= "Deposits" then return nil end local m = p:FindFirstAncestorOfClass("Model") return m and m.Parent and m.Parent.Name == "Deposits" and m or nil end,
	})
	if type(res) == "table" then res.looseProps = M.looseProps(root) else M.looseProps(root) end
	return res
end
-- the town: its ground, terraces, cliff and hollow mountain hold everything; clutter is ground dressing
local HUB_GROUND = { Ground = true, HollowWall = true, RearCliff = true, Terraces = true }
local HUB_CLUTTER = { Tuft = true, EdgeTuft = true, Bloom = true, Petal = true, MossFlower = true, Pebble = true, Pebbles = true, Moss = true,
	Bank = true, BankBed = true, BankJoint = true, MushStem = true, MushCap = true, MushCapTop = true } -- stream banks and prop mushrooms buried in the World Tree's roots or a bush (hub6 scan)
local function mushOf(p) -- the other pieces of a prop mushroom (stem, cap, top share one x, z in one folder)
	local out = {}
	if string.sub(p.Name, 1, 4) ~= "Mush" or not p.Parent then return out end
	for _, q in p.Parent:GetChildren() do
		if q ~= p and q:IsA("BasePart") and string.sub(q.Name, 1, 4) == "Mush" and ((q.Position - p.Position) * Vector3.new(1, 0, 1)).Magnitude < 0.3 then table.insert(out, q) end
	end
	return out
end
function M.hub(root)
	return M.tidy(root, {
		rock = function(_, t) return HUB_GROUND[t] == true end,
		ground = function(t) return HUB_GROUND[t] == true end,
		clutter = function(p) return HUB_CLUTTER[p.Name] == true end,
		with = mushOf,
	})
end

return M
