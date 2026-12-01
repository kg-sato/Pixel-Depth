-- CaveKit (ServerScriptService.CaveKit, 2026-11-28; vault Briefs/Coherent Cave Architecture and Blueprint Protocol (2026-11-28).md):
-- snapped structural assemblies for Cave v2 (layer 1), the Camp 1 hearth, the Root Warden's arena and the Clay Caves hall, so
-- the caves read as built and lived-in instead of props on flat voxel floors.
--
-- BLUEPRINT (CLAUDE.md "Pre-build blueprint"):
-- 1 Floorplan: the kit follows the existing plans. Main tubes are 10-22 studs wide and 10-16 high: a timber frame every 20 studs
--   walked along the main route (Camp 1 to the Root Cathedral, the Old Tube, the Sump Gate); a neck under 14 studs wide gets a
--   frame at 12-stud spacing (the compression threshold before the cathedral's release). Chambers wider than 24 get no frames.
--   Camp 1: hearth r 7 inside a packed slate deck r 32.6, the rune channel r 32.6-35.6, retaining curb r 36.4. Warden arena:
--   four stone buttress ribs on its walls, 10-32 studs from the Warden. Clay hall (148 x 108, walls at x +-74, z +-54): piers
--   every 24 studs on the long walls and at z +-30 on the end walls, with terraced bays between them.
-- 2 Kit: TimberPortalFrame (1.6 posts sunk 0.3, 1.4 lintel 0.3 past the posts, WedgePart knee braces, iron collars, a cage
--   lantern 0.45 on every second frame); Buttress / StoneButtressArch (4.4 plinth sunk 0.3, 3 x 3.4 pier, two corbel steps each
--   0.5 further out, a keystone cap; no two faces in one plane); WallFootTalus (two stepped blocks and a WedgePart ramp, no
--   collision) in the floor-wall corners between frames; RimstoneCurb (1.2-stud lips round water cells, runs merged);
--   PlankBridge.
-- 3 Bands: 0-4 studs talus, plinths, curbs, the deck; 4-14 posts, piers, braces, lanterns; 14+ lintels of tall frames, corbels,
--   keystones, the cathedral skylight.
-- 4 Light: warm cage lanterns (0.45, range 16) on the main route only, warm sconces (0.35) on the Warden's ribs, one cool
--   skylight over the cathedral root (0.8); no Neon slab, nothing over 0.5 near eye level.
-- 5 Gameplay: frames keep 8+ studs between posts and 8.5+ under the lintel; only posts, piers and the deck collide; nothing
--   within 11 studs of a zip line's ride path, on a deposit, a route lantern, a signpost, a shrine or a nest.
-- 6 Cameras: spike/arch_shots.py: Camp 1 hearth, an L1 timber corridor, the cathedral threshold, the Warden arena, the Camp 2
--   bays and the Keeper, the Jar Gallery pedestals.
local M = {}
M.OAK, M.OAK_D, M.IRON, M.AMBER = Color3.fromRGB(96, 64, 44), Color3.fromRGB(66, 44, 34), Color3.fromRGB(60, 56, 70), Color3.fromRGB(255, 190, 110)
M.SLATE = { Color3.fromRGB(64, 54, 76), Color3.fromRGB(84, 72, 98), Color3.fromRGB(112, 98, 124) } -- base, mid, light (layer 1 plum slate)
M.CLAY = { Color3.fromRGB(122, 64, 48), Color3.fromRGB(160, 92, 64), Color3.fromRGB(196, 134, 92) } -- terracotta

local function part(parent, name, size, cf, color, mat, props, class)
	local p = Instance.new(class or "Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, mat or Enum.Material.Wood
	p.Anchored, p.TopSurface, p.BottomSurface = true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props or {} do p[k] = v end
	p.Parent = parent
	return p
end
local DECO = { CanCollide = false, CanTouch = false }
local function light(p, color, range, b)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, b, false
	l.Parent = p
	return l
end

-- cf: the floor at the frame's centre, LookVector along the tunnel; posts stand spanW apart (outer faces), clearH under the lintel.
-- opt.floorL / opt.floorR: each post's own floor height relative to cf (uneven floors), opt.lantern: hang a cage lantern
function M.TimberPortalFrame(parent, cf, spanW, clearH, opt)
	opt = opt or {}
	local m = Instance.new("Model")
	m.Name = "TimberPortalFrame"
	local half = spanW / 2
	for _, s in { -1, 1 } do
		local fy = (s < 0 and opt.floorL or opt.floorR) or 0
		local len = clearH - fy + 0.3
		part(m, "FramePost", Vector3.new(1.6, len, 1.6), cf * CFrame.new(s * (half - 0.8), fy - 0.3 + len / 2, 0), M.OAK)
		part(m, "FrameCollar", Vector3.new(1.76, 0.32, 1.76), cf * CFrame.new(s * (half - 0.8), fy + 2.2, 0), M.IRON, Enum.Material.Metal, DECO)
		part(m, "FrameFooting", Vector3.new(2.5, 0.75, 2.5), cf * CFrame.new(s * (half - 0.8), fy + 0.07, 0) * CFrame.Angles(0, 0.06, 0), M.SLATE[1], Enum.Material.Slate) -- a stone footing under each post (Gemini arch5: posts with no footings)
		-- a knee brace in the corner under the lintel: the wedge's right angle sits in the corner (local Z across, local Y down)
		part(m, "FrameBrace", Vector3.new(0.9, 2, 2), cf * CFrame.new(s * (half - 2.6), clearH - 1, 0) * CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, s), Vector3.new(0, -1, 0), Vector3.new(s, 0, 0)), M.OAK_D, Enum.Material.Wood, DECO, "WedgePart")
	end
	part(m, "FrameLintel", Vector3.new(spanW + 0.6, 1.4, 1.9), cf * CFrame.new(0, clearH + 0.7, 0), M.OAK_D, Enum.Material.Wood, DECO)
	if opt.lantern then
		local x = (opt.side or 1) * math.max(half - 3.4, 1.5) -- off the line of sight, beside a post
		part(m, "FrameChain", Vector3.new(0.16, 1.0, 0.16), cf * CFrame.new(x, clearH - 0.5, 0), M.IRON, Enum.Material.Metal, DECO)
		part(m, "FrameCage", Vector3.new(0.9, 1.1, 0.9), cf * CFrame.new(x, clearH - 1.55, 0), M.IRON, Enum.Material.Metal, { CanCollide = false, CanTouch = false, Transparency = 0.45 })
		local flame = part(m, "FrameFlame", Vector3.new(0.34, 0.5, 0.34), cf * CFrame.new(x, clearH - 1.55, 0), M.AMBER, Enum.Material.Neon, { CanCollide = false, CanTouch = false, CastShadow = false })
		light(flame, M.AMBER, 16, 0.45)
	end
	m.Parent = parent
	return m
end

-- one stone pier against a wall: cf at the wall's foot, LookVector out of the wall into the room; h: the pier's height
function M.Buttress(parent, cf, h, pal, opt)
	opt = opt or {}
	pal = pal or M.SLATE
	local m = Instance.new("Model")
	m.Name = "StoneButtress"
	part(m, "ButtressPlinth", Vector3.new(4.4, 1.5, 3.6), cf * CFrame.new(0, 0.45, -1.4), pal[1], Enum.Material.Slate)
	part(m, "ButtressPier", Vector3.new(3, h - 1.2, 3.4), cf * CFrame.new(0, 1.2 + (h - 1.2) / 2, -0.7), pal[2], Enum.Material.Slate)
	part(m, "ButtressCorbel", Vector3.new(3.5, 1.0, 3.9), cf * CFrame.new(0, h + 0.5, -0.95), pal[2]:Lerp(pal[3], 0.4), Enum.Material.Slate, DECO)
	part(m, "ButtressCorbel", Vector3.new(4.0, 1.0, 4.4), cf * CFrame.new(0, h + 1.5, -1.2), pal[3], Enum.Material.Slate, DECO)
	part(m, "ButtressKey", Vector3.new(2.2, 1.6, 2.0), cf * CFrame.new(0, h + 2.8, -1.1), pal[1]:Lerp(pal[2], 0.5), Enum.Material.Slate, DECO)
	if opt.sconce then -- a warm sconce on the pier's face, at 7 studs
		part(m, "SconceBracket", Vector3.new(0.4, 0.4, 1.3), cf * CFrame.new(0, 7, -2.9), M.IRON, Enum.Material.Metal, DECO)
		part(m, "SconceCup", Vector3.new(0.9, 0.35, 0.9), cf * CFrame.new(0, 7.15, -3.4), M.IRON, Enum.Material.Metal, DECO) -- the flame sits in an iron cup on the bracket (Gemini arch5: floating light orbs)
		part(m, "SconcePlate", Vector3.new(1.2, 1.6, 0.25), cf * CFrame.new(0, 7.2, -2.3), M.IRON, Enum.Material.Metal, DECO)
		local f = part(m, "SconceFlame", Vector3.new(0.45, 0.6, 0.45), cf * CFrame.new(0, 7.5, -3.4), M.AMBER, Enum.Material.Neon, { CanCollide = false, CanTouch = false, CastShadow = false })
		light(f, M.AMBER, opt.range or 18, opt.sconce)
	end
	m.Parent = parent
	return m
end

-- two piers spanW apart (outer faces) with a stepped stone lintel and keystone over them; cf on the floor at the centre,
-- LookVector along the passage
function M.StoneButtressArch(parent, cf, spanW, archH, pal)
	pal = pal or M.SLATE
	local m = Instance.new("Model")
	m.Name = "StoneButtressArch"
	local half = spanW / 2
	for _, s in { -1, 1 } do
		part(m, "ArchPlinth", Vector3.new(4.4, 1.5, 4.4), cf * CFrame.new(s * (half - 2.2), 0.45, 0), pal[1], Enum.Material.Slate)
		part(m, "ArchPier", Vector3.new(3, archH - 1.2, 3.4), cf * CFrame.new(s * (half - 1.9), 1.2 + (archH - 1.2) / 2, 0), pal[2], Enum.Material.Slate)
		part(m, "ArchShoulder", Vector3.new(4.2, 1.2, 3.8), cf * CFrame.new(s * (half - 2.9), archH + 0.6, 0), pal[2]:Lerp(pal[3], 0.4), Enum.Material.Slate, DECO)
	end
	part(m, "ArchLintel", Vector3.new(spanW - 4.6, 1.4, 3.2), cf * CFrame.new(0, archH + 1.3, 0), pal[3], Enum.Material.Slate, DECO)
	part(m, "ArchKey", Vector3.new(2.4, 2.2, 3.6), cf * CFrame.new(0, archH + 1.6, 0), pal[1]:Lerp(pal[2], 0.5), Enum.Material.Slate, DECO)
	m.Parent = parent
	return m
end

-- angular stepped rock in a floor-wall corner: floorCF at the floor where it meets the wall, wallNormal pointing out of the wall
function M.WallFootTalus(parent, floorCF, wallNormal, pal, seed)
	pal = pal or M.SLATE
	local r = Random.new(seed or 1)
	local at = floorCF.Position
	local n = (wallNormal * Vector3.new(1, 0, 1)).Unit
	local base = CFrame.lookAt(at, at + n) * CFrame.Angles(0, r:NextNumber(-0.25, 0.25), 0) -- LookVector out of the wall
	local m = Instance.new("Model")
	m.Name = "WallFootTalus"
	local w = r:NextNumber(2.8, 3.8)
	part(m, "Talus", Vector3.new(w, 1.7, 2.4), base * CFrame.new(0, 0.6, -0.9) * CFrame.Angles(0, r:NextNumber(-0.2, 0.2), 0), pal[1]:Lerp(pal[2], r:NextNumber(0, 0.5)), Enum.Material.Slate, DECO)
	part(m, "Talus", Vector3.new(w * 0.6, 1.1, 1.7), base * CFrame.new(r:NextNumber(-0.6, 0.6), 0.32, -2.5) * CFrame.Angles(0, r:NextNumber(-0.4, 0.4), 0), pal[2], Enum.Material.Slate, DECO)
	-- a ramp of scree off the blocks onto the floor (its tall side toward the wall, sloping down into the room)
	part(m, "TalusRamp", Vector3.new(w * 0.8, 0.9, 1.6), base * CFrame.new(r:NextNumber(-0.4, 0.4), 0.2, -3.9), pal[2]:Lerp(pal[3], 0.3), Enum.Material.Slate, DECO, "WedgePart")
	m.Parent = parent
	return m
end

-- a lip round water: cells = the water surface's 4-stud cell centres (world), waterY = the surface height. A lip runs along every
-- cell edge with no water beyond it; collinear edges merge into one stone.
function M.RimstoneCurb(parent, cells, waterY, pal, V, solid)
	pal = pal or M.SLATE
	V = V or 4
	local has = {}
	local function key(x, z) return math.floor(x / V + 0.5) .. ":" .. math.floor(z / V + 0.5) end
	for _, c in cells do has[key(c.X, c.Z)] = true end
	local runs = {}
	for _, c in cells do
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			if not has[key(c.X + d[1] * V, c.Z + d[2] * V)] then
				local lineKey = d[1] .. "," .. d[2] .. "@" .. (d[1] ~= 0 and math.floor(c.X / V + 0.5) or math.floor(c.Z / V + 0.5))
				runs[lineKey] = runs[lineKey] or {}
				table.insert(runs[lineKey], c)
			end
		end
	end
	local n = 0
	for lk, list in runs do
		local dx, dz = string.match(lk, "^(%-?%d+),(%-?%d+)")
		dx, dz = tonumber(dx), tonumber(dz)
		table.sort(list, function(a, b) return (dx ~= 0 and a.Z or a.X) < (dx ~= 0 and b.Z or b.X) end)
		local i = 1
		while i <= #list do
			local j = i
			while j < #list and math.abs((dx ~= 0 and list[j + 1].Z or list[j + 1].X) - (dx ~= 0 and list[j].Z or list[j].X) - V) < 0.1 do j += 1 end
			local a, b = list[i], list[j]
			local mid = (a + b) / 2 + Vector3.new(dx * (V / 2 + 0.35), 0, dz * (V / 2 + 0.35))
			local len = ((b - a) * Vector3.new(1, 0, 1)).Magnitude + V + 0.7
			local size = dx ~= 0 and Vector3.new(1.3, 1.5, len) or Vector3.new(len, 1.5, 1.3)
			local cf = CFrame.new(mid.X, waterY + 1.2 - 0.75, mid.Z)
			if not solid or #workspace:GetPartBoundsInBox(cf, size * Vector3.new(0.6, 0.4, 0.6), solid) == 0 then -- not inside rock (terrain_doctor 2026-11-28: 49 curbs were buried)
				part(parent, "RimstoneCurb", size, cf, pal[3], Enum.Material.Slate, DECO)
				n += 1
			end
			i = j + 1
		end
	end
	return n
end

function M.PlankBridge(parent, a, b, width)
	width = width or 4
	local m = Instance.new("Model")
	m.Name = "PlankBridge"
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	part(m, "BridgeDeck", Vector3.new(width, 0.4, len), cf, M.OAK, Enum.Material.Wood)
	for _, s in { -1, 1 } do part(m, "BridgeStringer", Vector3.new(0.4, 0.7, len + 0.4), cf * CFrame.new(s * (width / 2 + 0.2), -0.15, 0), M.OAK_D, Enum.Material.Wood, DECO) end
	m.Parent = parent
	return m
end

-- THE LAYER 1 PASS (PixelServer, after GroundSnap's wayfinding): frames and talus along the main route, the cathedral threshold
-- and skylight, the Warden's ribs and the Camp 1 hearth. Everything goes into workspace.Caves.Kit (counted in the cave budget).
function M.dress(caves, C)
	local GS = require(script.Parent:WaitForChild("GroundSnap"))
	local kit = Instance.new("Folder")
	kit.Name = "Kit"
	kit.Parent = caves
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = GS.solids(caves)
	local qp = OverlapParams.new()
	qp.FilterType = Enum.RaycastFilterType.Exclude
	qp.FilterDescendantsInstances = { kit, caves:FindFirstChild("Walls"), caves:FindFirstChild("Floor"), caves:FindFirstChild("Ramps") }
	local ropes = GS.ropes(caves)
	local function nearRope(p) for _, s in ropes do if GS.distToSeg(p, s[1], s[2]) < 11 then return true end end return false end
	local function spot(n)
		local o = caves:FindFirstChild("Spot_" .. n)
		local a = o and o.Value
		return a and (a:IsA("Attachment") and a.WorldPosition or (a:IsA("BasePart") and a.Position)) or nil
	end
	local function floorAt(p, up)
		local h = workspace:Raycast(p + Vector3.new(0, up or 3, 0), Vector3.new(0, -14, 0), rp)
		return h and h.Position
	end
	local function blocked(cf, size) -- anything that must keep its space (props give way: they are dressing too)
		for _, q in workspace:GetPartBoundsInBox(cf, size, qp) do
			local top = q
			while top.Parent and top.Parent ~= caves do top = top.Parent end
			if top.Name == "Props" or top.Name == "Decor" then
				local mdl = q:FindFirstAncestorOfClass("Model")
				if top.Name == "Props" and mdl and mdl.Parent and mdl:IsDescendantOf(top) and mdl ~= top then mdl:Destroy() end
			elseif q.Transparency < 1 and q.CanCollide or top.Name == "Deposits" or top.Name == "Wayfinding" or top.Name == "Shrines" or top.Name == "Nests" or top.Name == "Camp" or top.Name == "Gate" then
				return true
			end
		end
		return false
	end
	local camp = spot("Camp") or C.CAVE_ORIGIN
	local nFrame, nTalus, nRib = 0, 0, 0
	local framesAt = {}

	-- the main route: frames every 20 studs walked (12 in a neck), talus in the corners between them
	local function walk(goal, maxF)
		if not goal then return end
		local path = game:GetService("PathfindingService"):CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 3 })
		local ok = pcall(function() path:ComputeAsync(camp + Vector3.new(0, 3, 0), goal) end)
		if not ok or path.Status ~= Enum.PathStatus.Success then return end
		local wps = path:GetWaypoints()
		local sinceF, sinceT, made = 0, 0, 0
		for i = 2, #wps - 1 do
			local p, prev = wps[i].Position, wps[i - 1].Position
			local step = (p - prev).Magnitude
			sinceF += step
			sinceT += step
			local dir = (wps[math.min(#wps, i + 2)].Position - wps[i - 1].Position) * Vector3.new(1, 0, 1)
			if dir.Magnitude < 0.5 or (p - camp).Magnitude < 46 or (p - goal).Magnitude < 8 then continue end
			dir = dir.Unit
			local side = Vector3.new(-dir.Z, 0, dir.X)
			local f = floorAt(p)
			if not f then continue end
			local o = f + Vector3.new(0, 3.5, 0)
			local hr, hl = workspace:Raycast(o, side * 15, rp), workspace:Raycast(o, -side * 15, rp)
			local up = workspace:Raycast(f + Vector3.new(0, 0.5, 0), Vector3.new(0, 34, 0), rp)
			local width = hr and hl and hr.Distance + hl.Distance
			local neck = width and width <= 14
			if width and width >= 8.5 and width <= 24 and up and sinceF >= (neck and 12 or 20) and made < maxF then
				local c = f + side * (hr.Distance - hl.Distance) / 2
				local clearH = math.min(up.Distance + 0.5 - 1.8, 13)
				local fl, fr = floorAt(c - side * (width / 2 - 0.8)), floorAt(c + side * (width / 2 - 0.8))
				local ok2 = clearH >= 8.5 and fl and fr and math.abs(fl.Y - c.Y) < 2.5 and math.abs(fr.Y - c.Y) < 2.5
				local cf = CFrame.lookAt(c, c + dir)
				if ok2 then
					for _, q in framesAt do if (q - c).Magnitude < 10 then ok2 = false end end
				end
				if ok2 and not nearRope(c + Vector3.new(0, clearH / 2, 0)) and not nearRope(c + Vector3.new(0, clearH, 0))
					and not blocked(cf * CFrame.new(0, clearH / 2, 0), Vector3.new(width - 0.4, clearH, 1.6)) then
					local lamp = nFrame % 2 == 0
					for _, q in workspace:GetPartBoundsInRadius(c, 10) do if q.Name == "RouteLantern" then lamp = false break end end
					M.TimberPortalFrame(kit, cf, width - 0.2, clearH, { floorL = fl.Y - c.Y, floorR = fr.Y - c.Y, lantern = lamp, side = nFrame % 4 < 2 and 1 or -1 })
					table.insert(framesAt, c)
					nFrame += 1
					made += 1
					sinceF, sinceT = 0, 0
				end
			elseif sinceT >= 14 and sinceF >= 8 and nTalus < 44 then
				for _, s in { 1, -1 } do
					local h = s > 0 and hr or hl
					if h and h.Distance > 2.5 and h.Distance < 13 then
						local foot = floorAt(f + side * s * (h.Distance - 0.6), 2)
						if foot and math.abs(foot.Y - f.Y) < 3 and not nearRope(foot) and not blocked(CFrame.new(foot + Vector3.new(0, 1, 0) - side * s * 2), Vector3.new(3, 1.6, 3)) then
							M.WallFootTalus(kit, CFrame.new(foot), -side * s, M.SLATE, nTalus + 7)
							nTalus += 1
							sinceT = 0
						end
					end
				end
			end
		end
	end
	local cath = spot("Cathedral")
	walk(cath, 14)
	walk(spot("OldTube"), 8)
	walk(spot("SumpGate"), 6)

	-- the cathedral: a cool skylight fissure in the roof over the root column
	if cath then
		local up = workspace:Raycast(cath + Vector3.new(0, 4, 0), Vector3.new(0, 60, 0), rp)
		if up then
			local crack = part(kit, "SkylightFissure", Vector3.new(5, 0.4, 1.1), CFrame.new(up.Position - Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0.6, 0), Color3.fromRGB(150, 210, 230), Enum.Material.Neon, { CanCollide = false, CanTouch = false, CastShadow = false, Transparency = 0.3 })
			local sl = Instance.new("SpotLight")
			sl.Face, sl.Angle, sl.Range, sl.Brightness, sl.Color, sl.Shadows = Enum.NormalId.Bottom, 40, 60, 0.8, Color3.fromRGB(150, 210, 230), false
			sl.Parent = crack
		end
	end

	-- the Root Warden's arena: four stone ribs on its walls with warm sconces that light it from the sides
	local gate = caves:FindFirstChild("Gate")
	local warden = gate and gate:FindFirstChild("Warden")
	if warden and warden:IsA("Model") then
		local o = warden:GetPivot().Position
		local fo = floorAt(o, 2) or o
		local taken = {}
		for k = 0, 23 do
			if #taken >= 4 then break end
			local a = k * math.pi * 2 / 24 + 0.13
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			local far = true
			for _, b in taken do if d:Dot(b) > 0.5 then far = false end end
			local hit = far and workspace:Raycast(fo + Vector3.new(0, 4, 0), d * 32, rp)
			if hit and hit.Distance > 10 and math.abs(hit.Normal.Y) < 0.4 then
				local foot = floorAt(hit.Position - d * 1.2, 2)
				local roof = foot and workspace:Raycast(foot + Vector3.new(0, 1, 0), Vector3.new(0, 30, 0), rp)
				local h = roof and math.clamp(roof.Distance - 4, 8, 13) or 10
				if foot and math.abs(foot.Y - fo.Y) < 4 then
					local cf = CFrame.lookAt(foot + d * 0.6, foot + d * 0.6 - d) -- at the wall foot, looking back into the arena
					if not blocked(cf * CFrame.new(0, h / 2, -1.4), Vector3.new(4, h, 3)) then
						M.Buttress(kit, cf, h, M.SLATE, { sconce = 0.35 })
						table.insert(taken, d)
						nRib += 1
					end
				end
			end
		end
	end

	-- rimstone lips round the terrain-water pools (the long canyon stream keeps its own banks): flood-fill the surface cells into
	-- pools, wrap each pool of 40 cells or fewer
	local nCurb = 0
	do
		local O = C.CAVE_ORIGIN
		local r = Region3.new(O - Vector3.new(256, 96, 256), O + Vector3.new(256, 64, 256)):ExpandToGrid(4)
		local ok, mats = pcall(function() return (workspace.Terrain:ReadVoxels(r, 4)) end)
		if ok then
			local sz, base = mats.Size, r.CFrame.Position - r.Size / 2
			local surf = {}
			for x = 1, sz.X do for y = 1, sz.Y - 1 do for z = 1, sz.Z do
				if mats[x][y][z] == Enum.Material.Water and mats[x][y + 1][z] ~= Enum.Material.Water then surf[x .. ":" .. y .. ":" .. z] = { x, y, z } end
			end end end
			local seen = {}
			for k, c in surf do
				if not seen[k] then
					local pool, q, i = {}, { c }, 1
					seen[k] = true
					while q[i] do
						local u = q[i]
						i += 1
						table.insert(pool, u)
						for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do -- a voxel up or down too: the canyon stream steps down with the dip and is one body, not 30 pools
							for dy = -1, 1 do
								local nk = (u[1] + d[1]) .. ":" .. (u[2] + dy) .. ":" .. (u[3] + d[2])
								if surf[nk] and not seen[nk] then seen[nk] = true table.insert(q, surf[nk]) end
							end
						end
					end
					local flat = true
					for _, u in pool do if u[2] ~= pool[1][2] then flat = false break end end
					if #pool <= 40 and flat then -- a still pool on one level only
						local cells = {}
						for _, u in pool do table.insert(cells, base + Vector3.new((u[1] - 0.5) * 4, 0, (u[3] - 0.5) * 4)) end
						local solid = OverlapParams.new()
						solid.FilterType = Enum.RaycastFilterType.Include
						solid.FilterDescendantsInstances = GS.solids(caves)
						nCurb += M.RimstoneCurb(kit, cells, base.Y + pool[1][2] * 4, M.SLATE, 4, solid)
					end
				end
			end
		end
	end
	kit:SetAttribute("Rimstone", nCurb)

	-- Camp 1: the hearth plaza (show1128f: a flat brown pancake floor)
	local campF = caves:FindFirstChild("Camp")
	local hearth = campF and campF:FindFirstChild("Hearthstone")
	if hearth then
		local O = C.CAVE_ORIGIN
		local R = C.CAMP_RING
		local DECK, BASALT = Color3.fromRGB(118, 100, 116), Color3.fromRGB(46, 40, 50)
		local deck = part(kit, "HearthDeck", Vector3.new(0.6, (R - 1.8) * 2, (R - 1.8) * 2), CFrame.new(O + Vector3.new(0, -0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2), DECK, Enum.Material.Slate, { Shape = Enum.PartType.Cylinder })
		local tx = Instance.new("Texture") -- flagstone joints over the deck (the clay-crack plates, no parts; Gemini arch5: a featureless disc)
		tx.Name, tx.Texture, tx.Face, tx.StudsPerTileU, tx.StudsPerTileV, tx.Transparency, tx.Color3 = "Flagstones", "rbxassetid://126454815185079", Enum.NormalId.Right, 12, 12, 0.3, Color3.fromRGB(60, 48, 66)
		tx.Parent = deck
		for k = 0, 5 do -- flagstone joints from the hearth out to the deck's edge
			local a = k / 6 * math.pi * 2 + 0.26
			local mid = O + Vector3.new(math.cos(a), 0, math.sin(a)) * ((R - 1.8 + 8) / 2)
			part(kit, "DeckJoint", Vector3.new(0.3, 0.1, R - 1.8 - 8.6), CFrame.new(mid + Vector3.new(0, 0.23, 0)) * CFrame.Angles(0, -a + math.pi / 2, 0), DECK:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Slate, DECO)
		end
		local fc = Vector3.new(hearth.Position.X, O.Y, hearth.Position.Z)
		part(kit, "HearthBasalt", Vector3.new(0.5, 14, 14), CFrame.new(fc + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.pi / 2), BASALT, Enum.Material.Slate, { Shape = Enum.PartType.Cylinder })
		for k = 0, 11 do -- the hearth's lip: basalt kerb stones round r 7
			local a = k / 12 * math.pi * 2
			part(kit, "HearthKerb", Vector3.new(3.3, 0.55, 1.0), CFrame.new(fc + Vector3.new(math.cos(a) * 7.3, 0.3, math.sin(a) * 7.3)) * CFrame.Angles(0, -a + math.pi / 2, 0), BASALT:Lerp(DECK, 0.25), Enum.Material.Slate)
		end
		local free = OverlapParams.new()
		free.FilterType = Enum.RaycastFilterType.Exclude
		free.FilterDescendantsInstances = { kit, caves:FindFirstChild("Walls"), caves:FindFirstChild("Floor"), caves:FindFirstChild("Ramps") }
		local nCurb = 0
		for k = 0, 31 do -- the retaining curb outside the rune channel, left open wherever something of the camp stands
			local a = k / 32 * math.pi * 2
			local cf = CFrame.new(O + Vector3.new(math.cos(a) * (R + 2), 0.15, math.sin(a) * (R + 2))) * CFrame.Angles(0, -a + math.pi / 2, 0)
			local clear = true
			for _, q in workspace:GetPartBoundsInBox(cf, Vector3.new(7.4, 0.9, 1.6), free) do
				if q.Name ~= "Rune" and q.Name ~= "SafeZone" and q.Transparency < 1 then clear = false break end
			end
			if clear then
				part(kit, "CampCurb", Vector3.new(7.2, 0.9, 1.4), cf, M.SLATE[2]:Lerp(DECK, 0.4), Enum.Material.Slate)
				nCurb += 1
			end
		end
		kit:SetAttribute("CampCurb", nCurb)
	end
	-- composed story scenes at the branch ends (Master Design Overhaul v2, Phase 3, 2026-12-01: ServerScriptService.VignetteKit)
	local okV, VK = pcall(require, script.Parent:WaitForChild("VignetteKit", 5))
	if okV and VK then
		local okP, made = pcall(VK.place, kit, { spot = spot, floorAt = floorAt, blocked = blocked, rp = rp, nearRope = nearRope })
		kit:SetAttribute("Vignettes", okP and made or -1)
		if not okP then warn("[VignetteKit] " .. tostring(made)) end
	end
	kit:SetAttribute("Frames", nFrame)
	kit:SetAttribute("Talus", nTalus)
	kit:SetAttribute("Ribs", nRib)
	return nFrame, nTalus, nRib
end

-- THE CLAY HALL (ClayCaves.build, before its wall-foot mounds): stone piers on the hall's walls every 24 studs with terraced
-- terracotta bays between them, wherever the wall is free. O: the hall's origin CFrame; walls at x +-74, z +-54 (floor y 0).
function M.clayBays(folder, O, deps)
	local qp = OverlapParams.new()
	qp.FilterType = Enum.RaycastFilterType.Include
	qp.FilterDescendantsInstances = { folder, deps }
	local function free(cf, size)
		for _, p in workspace:GetPartBoundsInBox(cf, size, qp) do
			if p.Name ~= "Floor" and p.Name ~= "CaveRock" then return false end
		end
		return true
	end
	local nPier, nBay = 0, 0
	local spots = {}
	for _, x in { -60, -36, -12, 12, 36, 60 } do table.insert(spots, { x, -54, 0 }) table.insert(spots, { x, 54, math.pi }) end
	for _, z in { -30, 30 } do table.insert(spots, { -74, z, math.pi / 2 }) table.insert(spots, { 74, z, -math.pi / 2 }) end
	local function door(x, z) return z < 0 and math.abs(z) > 50 and ((x > -1 and x < 23) or (x > 38 and x < 68)) end -- the Jar Gallery door and the Fossil Dig breach stay open
	local piers = {}
	for _, sp in spots do
		-- cf at the wall foot looking into the hall: the wall's inward normal is +z for the north wall (z -54)
		local cf = O * CFrame.new(sp[1], 0, sp[2]) * CFrame.Angles(0, sp[3], 0) * CFrame.Angles(0, math.pi, 0)
		if not door(sp[1], sp[2]) and free(cf * CFrame.new(0, 10, -1.6), Vector3.new(5, 18, 3.6)) then
			M.Buttress(folder, cf, 18, M.CLAY)
			table.insert(piers, sp)
			nPier += 1
		end
	end
	-- terraced bays: two terracotta steps along the wall between neighbouring piers on the long walls
	for _, z in { -54, 54 } do
		for _, x in { -48, -24, 0, 24, 48 } do
			local cf = O * CFrame.new(x, 0, z) * CFrame.Angles(0, z < 0 and 0 or math.pi, 0) * CFrame.Angles(0, math.pi, 0)
			if not door(x - 9, z) and not door(x + 9, z) and not door(x, z) and free(cf * CFrame.new(0, 1.4, -2.4), Vector3.new(18, 2.6, 4.6)) then
				part(folder, "BayTerrace", Vector3.new(18, 1.5, 4.6), cf * CFrame.new(0, 0.45, -2.3), M.CLAY[1], Enum.Material.Sandstone)
				part(folder, "BayTerrace", Vector3.new(16.6, 1.3, 2.4), cf * CFrame.new(0, 1.65, -1.2), M.CLAY[2], Enum.Material.Sandstone)
				nBay += 1
			end
		end
	end
	folder:SetAttribute("BayPiers", nPier)
	folder:SetAttribute("Bays", nBay)
	return nPier, nBay
end

-- THE JAR GALLERY (x -6..28, z -104..-60, 22 high; play1128c: a flat box): a stone arch framing the threshold inside the door,
-- stepped cornices where the walls meet the roof, and talus in the free wall-foot corners
function M.gallery(folder, O)
	local qp = OverlapParams.new()
	qp.FilterType = Enum.RaycastFilterType.Include
	qp.FilterDescendantsInstances = { folder }
	local function free(cf, size)
		for _, p in workspace:GetPartBoundsInBox(cf, size, qp) do
			if p.Name ~= "GalleryFloor" and p.Name ~= "GalleryWall" and p.Name ~= "GalleryRoof" and p.Name ~= "CaveRock" and p.Name ~= "PathTile" and p.Name ~= "PathTileTop" then return false end
		end
		return true
	end
	M.StoneButtressArch(folder, O * CFrame.new(11, 0, -60.5), 34, 15, M.CLAY)
	for i, c in { { 0.9, 18.5 }, { 1.7, 19.6 } } do -- the cornice steps out twice under the roof
		part(folder, "GalleryCornice", Vector3.new(c[1], 1.0, 44), O * CFrame.new(-6.05 + c[1] / 2, c[2] + 0.5, -82), i == 1 and M.CLAY[1] or M.CLAY[2], Enum.Material.Sandstone, DECO)
		part(folder, "GalleryCornice", Vector3.new(34, 1.0, c[1]), O * CFrame.new(11, c[2] + 0.5 + 0.07, -104.05 + c[1] / 2), i == 1 and M.CLAY[1] or M.CLAY[2], Enum.Material.Sandstone, DECO)
	end
	local n = 0
	for i, sp in { { -6, -66, 1, 0 }, { -6, -100, 1, 0 }, { 4, -104, 0, 1 }, { 14, -104, 0, 1 } } do
		local at = O * CFrame.new(sp[1], 0, sp[2])
		local nrm = (O:VectorToWorldSpace(Vector3.new(sp[3], 0, sp[4])))
		if free(CFrame.new(at.Position + nrm * 2.4 + Vector3.new(0, 1, 0)), Vector3.new(4, 1.8, 4)) then
			M.WallFootTalus(folder, at, nrm, M.CLAY, 40 + i)
			n += 1
		end
	end
	folder:SetAttribute("GalleryTalus", n)
end

return M
