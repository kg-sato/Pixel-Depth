-- Terrain doctor fixtures (Server, Play). spike/terrain_doctor.py selftest builds this arena far from the game, scans it with
-- _G.DOC_ROOTS = { "DocFixture" } and checks the findings against the labels: every part (or the root, or a Terrain attachment
-- for water) that MUST be flagged carries DocExpect = "rule[,rule]"; everything else must stay clean. One sealed room per case
-- on a diagonal, 48 studs apart on x and z, rock built the way the cave generator builds it (Walls / Floor / Ramps folders, "Rock" and "Floor"
-- blocks). Room 0 holds designs that look odd but are correct (a sunk foundation, a hanging lamp, a lamp on a post, a flat rune,
-- a raised floor with ramps on its open sides, banded strata, a seated deposit); room 1 a filled basin of water. Rooms 12 to
-- 14 hold edge cases just under each threshold (piers breaking a long wall, a 1.0 fissure, a same-colour flush plate, a
-- half-buried boulder, a pale banner 6 studs from a lamp, a ramp on part of a riser, tiled horizontal strata), plus a
-- standing cube of water; the two leak rooms come last.
-- _G.DOC_FIX_CLEAN = true removes the arena, the intruder and the water.
local FX = Vector3.new(9000, 400, 9000)
for _, n in { "DocFixture", "DocIntruder" } do local o = workspace:FindFirstChild(n) if o then o:Destroy() end end
for _, a in workspace.Terrain:GetChildren() do if a:GetAttribute("DocFix") then a:Destroy() end end
workspace.Terrain:FillBlock(CFrame.new(FX + Vector3.new(400, 0, 400)), Vector3.new(880, 80, 880), Enum.Material.Air)
if _G.DOC_FIX_CLEAN then return "cleaned" end

local root = Instance.new("Folder")
root.Name = "DocFixture"
local folders = {}
local function F(n)
	if not folders[n] then
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = root
		folders[n] = f
	end
	return folders[n]
end
local ROCK, ROCK2, FLOOR = Color3.fromRGB(70, 50, 90), Color3.fromRGB(140, 120, 170), Color3.fromRGB(120, 100, 120)
local function P(folder, name, size, cf, color, props)
	local p = Instance.new((props and props.Class) or "Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Anchored = name, size, cf, color or ROCK, true
	p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Slate, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props or {} do if k ~= "Class" and k ~= "Expect" then p[k] = v end end
	if props and props.Expect then p:SetAttribute("DocExpect", props.Expect) end
	p.Parent = typeof(folder) == "Instance" and folder or F(folder)
	return p
end
local function E(rule) return { Expect = rule } end
-- a sealed room: inside -W..W on x and z, floor top at 0 (4 thick), walls 2 thick from y -4 to H, a roof on top.
-- opts: W, H, hole (a hole in the +X wall: holeS square, default 4, from y holeY, default 4, centred at z holeZ, default 0),
-- floor = false (the case builds its own), back (builds the -Z wall)
local n = 0
local function room(opts)
	opts = opts or {}
	local W, H = opts.W or 8, opts.H or 12
	local o = FX + Vector3.new(n * 48, 0, n * 48) -- a diagonal: no room's outer wall looks straight at another room
	n += 1
	local floor
	if opts.floor ~= false then floor = P("Floor", "Floor", Vector3.new(W * 2, 4, W * 2), CFrame.new(o + Vector3.new(0, -2, 0)), FLOOR) end
	local wallH, cy = H + 4, (H - 4) / 2
	if opts.back then opts.back(o, W, H) else P("Walls", "Rock", Vector3.new(W * 2 + 4, wallH, 2), CFrame.new(o + Vector3.new(0, cy, -W - 1))) end
	P("Walls", "Rock", Vector3.new(W * 2 + 4, wallH, 2), CFrame.new(o + Vector3.new(0, cy, W + 1)))
	P("Walls", "Rock", Vector3.new(2, wallH, W * 2), CFrame.new(o + Vector3.new(-W - 1, cy, 0)))
	if opts.hole then
		local hz, hy, hs = opts.holeZ or 0, opts.holeY or 4, opts.holeS or 4
		local z0, z1 = hz - hs / 2, hz + hs / 2
		P("Walls", "Rock", Vector3.new(2, wallH, z0 + W), CFrame.new(o + Vector3.new(W + 1, cy, (z0 - W) / 2)))
		P("Walls", "Rock", Vector3.new(2, wallH, W - z1), CFrame.new(o + Vector3.new(W + 1, cy, (z1 + W) / 2)))
		P("Walls", "Rock", Vector3.new(2, hy + 4, hs), CFrame.new(o + Vector3.new(W + 1, (hy - 4) / 2, hz)))
		P("Walls", "Rock", Vector3.new(2, H - hy - hs, hs), CFrame.new(o + Vector3.new(W + 1, (hy + hs + H) / 2, hz)))
	else
		P("Walls", "Rock", Vector3.new(2, wallH, W * 2), CFrame.new(o + Vector3.new(W + 1, cy, 0)))
	end
	local roof = P("Walls", "Rock", Vector3.new(W * 2 + 4, 2, W * 2 + 4), CFrame.new(o + Vector3.new(0, H + 1, 0)))
	-- v2: a drip hangs in the far corner of every roof (a flat roof with nothing under it is the flatceiling rule's own case)
	if not opts.bareRoof then P("Decor", "Drip", Vector3.new(1, 1.5, 1), CFrame.new(o + Vector3.new(-W + 2, H - 0.75, -W + 2)), ROCK) end
	return o, floor, roof
end
local function expect(p, rule) local e = p:GetAttribute("DocExpect") p:SetAttribute("DocExpect", e and (e .. "," .. rule) or rule) end
local function waterCell(c, expect) -- one 4 x 4 x 4 terrain water cell at a grid-aligned centre
	workspace.Terrain:FillBlock(CFrame.new(c), Vector3.new(4, 4, 4), Enum.Material.Water)
	local a = Instance.new("Attachment")
	a.Name, a.WorldPosition = "DocWater", c
	if expect then a:SetAttribute("DocExpect", expect) end
	a:SetAttribute("DocFix", true)
	a.Parent = workspace.Terrain
end
local function pebbles(o, k, y)
	for i = 1, k do P("Decor", "Pebble", Vector3.new(1, 1, 1), CFrame.new(o + Vector3.new(-6 + (i % 7) * 2, (y or 0) + 0.5, -6 + math.floor(i / 7) * 3)), ROCK) end
end

-- 0: CORRECT DESIGNS (must stay clean)
do
	local o = room({ back = function(o, W, H) -- banded strata: four beds stacked, alternate tones (a stratum, not patchwork)
		for k = 0, 3 do P("Walls", "Rock", Vector3.new(W * 2 + 4, 4, 2), CFrame.new(o + Vector3.new(0, -2 + k * 4, -W - 1)), k % 2 == 0 and ROCK or ROCK2) end
	end })
	P("Decor", "SunkFoot", Vector3.new(4, 2, 4), CFrame.new(o + Vector3.new(4, -0.5, 4)), Color3.fromRGB(90, 80, 100))
	P("Decor", "LampPost", Vector3.new(0.5, 6, 0.5), CFrame.new(o + Vector3.new(4, 3, -3)), Color3.fromRGB(80, 60, 40))
	local core = P("Decor", "LampCore", Vector3.new(0.6, 0.8, 0.6), CFrame.new(o + Vector3.new(4, 6.4, -3)), Color3.fromRGB(255, 200, 120), { Material = Enum.Material.Neon })
	local l = Instance.new("PointLight") l.Brightness, l.Range = 0.4, 12 l.Parent = core
	P("Decor", "Chain", Vector3.new(0.2, 4, 0.2), CFrame.new(o + Vector3.new(0, 10, 3)), Color3.fromRGB(50, 50, 60))
	P("Decor", "HangLamp", Vector3.new(0.8, 1, 0.8), CFrame.new(o + Vector3.new(0, 7.5, 3)), Color3.fromRGB(255, 200, 120), { Material = Enum.Material.Neon })
	P("Decor", "Rune", Vector3.new(4.6, 0.2, 0.7), CFrame.new(o + Vector3.new(0, 0.1, 6)), Color3.fromRGB(150, 225, 170), { Material = Enum.Material.Neon, Transparency = 0.4 })
	local orb = P("Decor", "SporeGlow", Vector3.new(0.9, 0.9, 0.9), CFrame.new(o + Vector3.new(-3, 5, 4)), Color3.fromRGB(255, 186, 90), { Material = Enum.Material.Neon }) -- a hovering light orb
	local ol = Instance.new("PointLight") ol.Brightness, ol.Range = 0.7, 16 ol.Parent = orb
	P("Floor", "Floor", Vector3.new(2, 4, 14), CFrame.new(o + Vector3.new(-11, -2, 0)), FLOOR) -- a floor's lip in the 2-stud slit outside the -X wall, open to the sky: no one stands there, no leak
	P("Floor", "Floor", Vector3.new(6, 4, 6), CFrame.new(o + Vector3.new(-5, 2, -5)), FLOOR) -- raised floor in the -X/-Z corner
	P("Ramps", "Ramp", Vector3.new(6, 4, 3), CFrame.new(o + Vector3.new(-5, 2, -0.5)), FLOOR, { Class = "WedgePart" }) -- on its +Z side
	P("Ramps", "Ramp", Vector3.new(3, 4, 6), CFrame.new(o + Vector3.new(-0.5, 2, -5)), FLOOR, { Class = "WedgePart" }) -- on its +X side
	local dep = Instance.new("Model")
	dep.Name = "Deposit"
	dep.PrimaryPart = P(dep, "Core", Vector3.new(1.5, 2, 1.5), CFrame.new(o + Vector3.new(6, 0.9, 6)), Color3.fromRGB(120, 220, 255), { Material = Enum.Material.Neon })
	dep.Parent = F("Deposits")
end
-- 1: a filled basin (water held by rock on every side and below): clean
do
	local o = room({ floor = false })
	for _, r in { { -4, 0, 8, 16 }, { 6, 0, 4, 16 }, { 2, -4, 4, 8 }, { 2, 6, 4, 4 } } do P("Floor", "Floor", Vector3.new(r[3], 4, r[4]), CFrame.new(o + Vector3.new(r[1], -2, r[2])), FLOOR) end
	P("Floor", "Floor", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(2, -6, 2)), FLOOR)
	waterCell(o + Vector3.new(2, -2, 2), nil)
end
-- 2: gap: the -Z wall split by a 0.2 crack, a backing block behind it
room({ back = function(o, W, H)
	P("Walls", "Rock", Vector3.new(W + 2 - 0.1, H + 4, 2), CFrame.new(o + Vector3.new(-(W + 2) / 2 - 0.05, (H - 4) / 2, -W - 1)), ROCK, E("gap"))
	P("Walls", "Rock", Vector3.new(W + 2 - 0.1, H + 4, 2), CFrame.new(o + Vector3.new((W + 2) / 2 + 0.05, (H - 4) / 2, -W - 1)), ROCK, E("gap"))
	P("Walls", "Rock", Vector3.new(6, H + 4, 2), CFrame.new(o + Vector3.new(0, (H - 4) / 2, -W - 3)), ROCK)
end })
-- 3: zfight: a red plate set into the -Z wall, its face on the wall's face
do
	local o = room({ back = function(o, W, H) P("Walls", "Rock", Vector3.new(W * 2 + 4, H + 4, 2), CFrame.new(o + Vector3.new(0, (H - 4) / 2, -W - 1)), ROCK, E("zfight")) end })
	P("Decor", "Panel", Vector3.new(4, 4, 1), CFrame.new(o + Vector3.new(0, 4, -8.5)), Color3.fromRGB(200, 80, 80), E("zfight"))
end
-- 4: dup, unanchored, floating, buried, thin, slab
do
	local o = room()
	P("Decor", "Crate", Vector3.new(2, 2, 2), CFrame.new(o + Vector3.new(-4, 1, 0)), Color3.fromRGB(110, 80, 50))
	P("Decor", "Crate", Vector3.new(2, 2, 2), CFrame.new(o + Vector3.new(-4, 1, 0)), Color3.fromRGB(110, 80, 50), E("dup,zfight")) -- a copy flickers too
	P("Decor", "Loose", Vector3.new(1.5, 1.5, 1.5), CFrame.new(o + Vector3.new(4, 0.75, 4)), Color3.fromRGB(110, 80, 50), { Anchored = false, Expect = "unanchored" })
	P("Decor", "Stalagmite", Vector3.new(1.5, 2, 1.5), CFrame.new(o + Vector3.new(0, 5, 0)), ROCK, E("floating"))
	P("Decor", "Talus", Vector3.new(1.4, 1.4, 1.4), CFrame.new(o + Vector3.new(0, 4, -9)), ROCK, E("buried"))
	P("Decor", "Sheet", Vector3.new(4, 4, 0.1), CFrame.new(o + Vector3.new(4, 2, -4)), Color3.fromRGB(200, 200, 210), E("thin"))
	P("Decor", "StreamWater", Vector3.new(4, 0.2, 4), CFrame.new(o + Vector3.new(-4, 0.1, -4)), Color3.fromRGB(60, 170, 190), { Material = Enum.Material.Glass, Transparency = 0.3, Expect = "slab" })
end
-- 5: glare: opaque Neon, a pale panel 1.2 studs from a lamp, a bright light 1.5 studs from rock
do
	local o = room()
	P("Decor", "BigCrystal", Vector3.new(1, 3, 1), CFrame.new(o + Vector3.new(-4, 1.5, 4)), Color3.fromRGB(120, 255, 240), { Material = Enum.Material.Neon, Expect = "neon" })
	P("Decor", "PaleTent", Vector3.new(4, 3, 0.6), CFrame.new(o + Vector3.new(4, 1.5, 4)), Color3.fromRGB(250, 235, 230), E("glare"))
	local lamp = P("Decor", "TentLamp", Vector3.new(0.5, 0.5, 0.5), CFrame.new(o + Vector3.new(4, 0.25, 2.5)), Color3.fromRGB(120, 90, 60))
	local l = Instance.new("PointLight") l.Brightness, l.Range = 0.3, 12 l.Parent = lamp
	local hot = P("Decor", "HotLamp", Vector3.new(0.5, 0.5, 0.5), CFrame.new(o + Vector3.new(-6.5, 6, -4)), Color3.fromRGB(120, 90, 60), E("glare"))
	local l2 = Instance.new("PointLight") l2.Brightness, l2.Range = 1.2, 20 l2.Parent = hot
	P("Decor", "Post", Vector3.new(0.4, 6, 0.4), CFrame.new(o + Vector3.new(-6.5, 2.75, -4)), Color3.fromRGB(80, 60, 40))
	local warm = P("Decor", "WallLamp", Vector3.new(0.5, 0.5, 0.5), CFrame.new(o + Vector3.new(6.5, 6, -4)), Color3.fromRGB(120, 90, 60)) -- 0.9 by dark rock: fine
	local l3 = Instance.new("PointLight") l3.Brightness, l3.Range = 0.9, 20 l3.Parent = warm
	P("Decor", "Post", Vector3.new(0.4, 6, 0.4), CFrame.new(o + Vector3.new(6.5, 2.75, -4)), Color3.fromRGB(80, 60, 40))
end
-- 6: a riser with no ramp (the high floor is flagged) and a crawl under a low block
do
	local o = room({ floor = false })
	P("Floor", "Floor", Vector3.new(8, 4, 16), CFrame.new(o + Vector3.new(-4, -2, 0)), FLOOR)
	P("Floor", "Floor", Vector3.new(8, 8, 12), CFrame.new(o + Vector3.new(4, 0, -2)), FLOOR, E("step")) -- top at 4, filled to y -4
	P("Floor", "Floor", Vector3.new(8, 8, 4), CFrame.new(o + Vector3.new(4, 0, 6)), FLOOR, E("lowceiling"))
	P("Walls", "Rock", Vector3.new(8, 5, 4), CFrame.new(o + Vector3.new(4, 9.5, 6)))
	pebbles(o, 3)
end
-- 7: longwall: a 32-wide room (all four walls are flat planes over 24 wide); 18 pebbles keep its floor from being bare
do
	local o, fl7 = room({ W = 16, H = 10 })
	expect(fl7, "boxycorner") -- v2: 32 studs of bare wall foot
	for _, p in F("Walls"):GetChildren() do
		local d = p.Position - o
		if math.abs(d.Y - 3) < 0.5 and (math.abs(math.abs(d.X) - 17) < 0.5 or math.abs(math.abs(d.Z) - 17) < 0.5) then p:SetAttribute("DocExpect", "longwall") end
	end
	for i = 1, 18 do P("Decor", "Pebble", Vector3.new(1, 1, 1), CFrame.new(o + Vector3.new(-13 + (i % 9) * 3, 0.5, -6 + math.floor(i / 9) * 6)), ROCK) end
end
-- 8: flatfloor: a bare 24 x 24 floor in a room 7 tall (its 28-wide walls show only 7 studs)
do
	local _, fl = room({ W = 12, H = 7 })
	fl:SetAttribute("DocExpect", "flatfloor,boxycorner")
end
-- 9: contrast: a checkerboard of 4-stud tiles in two tones on the -Z wall (corner tiles touch only 2 others and pass)
room({ back = function(o, W, H)
	for cx = 0, 3 do for cy = 0, 2 do
		local p = P("Walls", "Rock", Vector3.new(4, 4, 2), CFrame.new(o + Vector3.new(-6 + cx * 4, 2 + cy * 4, -W - 1)), (cx + cy) % 2 == 0 and ROCK or ROCK2)
		if not ((cx == 0 or cx == 3) and (cy == 0 or cy == 2)) then p:SetAttribute("DocExpect", "contrast") end
	end end
	for _, sx in { -1, 1 } do P("Walls", "Rock", Vector3.new(2, H + 4, 2), CFrame.new(o + Vector3.new(sx * (W + 1), (H - 4) / 2, -W - 1)), ROCK) end
	P("Walls", "Rock", Vector3.new(W * 2, 4, 2), CFrame.new(o + Vector3.new(0, -2, -W - 1)), ROCK)
	P("Walls", "Rock", Vector3.new(W * 2 + 4, H + 4, 2), CFrame.new(o + Vector3.new(0, (H - 4) / 2, -W - 3)), ROCK)
end })
-- 10: zip: a crate in a zip line's ride path
do
	local o = room()
	local rope = P(F("Ziplines"), "ZipRope", Vector3.new(0.2, 0.2, 14), CFrame.new(o + Vector3.new(0, 10, 0)), Color3.fromRGB(150, 120, 90))
	rope:SetAttribute("ZipA", o + Vector3.new(0, 10, -7))
	rope:SetAttribute("ZipB", o + Vector3.new(0, 10, 7))
	P("Decor", "Crate", Vector3.new(2, 2, 2), CFrame.new(o + Vector3.new(1, 1, 0)), Color3.fromRGB(110, 80, 50)) -- 5 studs under the rider: fine
	P("Decor", "RootColumn", Vector3.new(1, 8, 1), CFrame.new(o + Vector3.new(1.2, 4, 1)), Color3.fromRGB(96, 62, 44), E("zip")) -- the rider brushes it
	P("Decor", "PlatformPost", Vector3.new(0.8, 9, 0.8), CFrame.new(o + Vector3.new(0.8, 4.5, -6.5)), Color3.fromRGB(96, 62, 44)) -- at the rope's end
end
-- 11: a floating deposit, hanging water, an intruder from outside the cave
do
	local o = room()
	local dep = Instance.new("Model")
	dep.Name = "Deposit"
	dep.PrimaryPart = P(dep, "Core", Vector3.new(1.5, 2, 1.5), CFrame.new(o + Vector3.new(5, 4, -5)), Color3.fromRGB(120, 220, 255), { Material = Enum.Material.Neon, Expect = "deposit" })
	dep.Parent = F("Deposits")
	waterCell(o + Vector3.new(-6, 6, 6), "water")
	local intr = Instance.new("Folder")
	intr.Name = "DocIntruder"
	intr.Parent = workspace
	P(intr, "MineCube", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(-4, 2, -4)), Color3.fromRGB(150, 60, 60), E("intruder"))
end
-- 12: EDGE CASES, all clean: a 28-wide room whose walls are broken by piers (runs of 12 and 16, not longwall), a plate
-- flush in a wall in the wall's own colour (not zfight), a boulder half in a wall (not buried), a pale banner 6 studs from
-- a 0.3 lamp (not glare)
do
	local W, H = 14, 10
	local o, fl12 = room({ W = W, H = H })
	expect(fl12, "boxycorner")
	P("Walls", "Rock", Vector3.new(3, H, 2), CFrame.new(o + Vector3.new(-2, H / 2, -W + 1)))
	P("Walls", "Rock", Vector3.new(3, H, 2), CFrame.new(o + Vector3.new(-2, H / 2, W - 1)))
	P("Walls", "Rock", Vector3.new(2, H, 3), CFrame.new(o + Vector3.new(-W + 1, H / 2, 0)))
	P("Walls", "Rock", Vector3.new(2, H, 3), CFrame.new(o + Vector3.new(W - 1, H / 2, 0)))
	P("Decor", "FlushPlate", Vector3.new(4, 4, 1), CFrame.new(o + Vector3.new(6, 4, W + 0.5)), ROCK, E("zfight")) -- v2: same colour, but Slate's texture flickers
	for _, q in F("Walls"):GetChildren() do if (q.Position - (o + Vector3.new(0, (H - 4) / 2, W + 1))).Magnitude < 0.1 then expect(q, "zfight") end end
	P("Decor", "WallBoulder", Vector3.new(3, 3, 3), CFrame.new(o + Vector3.new(-W, 1.5, 6)), Color3.fromRGB(90, 70, 100))
	P("Decor", "PaleBanner", Vector3.new(4, 3, 0.6), CFrame.new(o + Vector3.new(6, 1.5, 6)), Color3.fromRGB(250, 235, 230))
	P("Decor", "LampPost", Vector3.new(0.5, 5, 0.5), CFrame.new(o + Vector3.new(-2, 2.5, 6)), Color3.fromRGB(80, 60, 40))
	local core = P("Decor", "LampCore", Vector3.new(0.6, 0.8, 0.6), CFrame.new(o + Vector3.new(-2, 5.4, 6)), Color3.fromRGB(255, 200, 120), { Material = Enum.Material.Neon })
	local l = Instance.new("PointLight") l.Brightness, l.Range = 0.3, 12 l.Parent = core
	pebbles(o, 14)
end
-- 13: EDGE CASES, all clean: a 1.0 fissure in the -Z wall with rock behind it (not gap: wider than 0.6), and a ledge along
-- the +Z wall whose one open side has a ramp on its far end only (the player walks along to it: not step)
do
	local o = room({ back = function(o, W, H)
		P("Walls", "Rock", Vector3.new(W + 1.5, H + 4, 2), CFrame.new(o + Vector3.new(-(W + 2) / 2 - 0.25, (H - 4) / 2, -W - 1)))
		P("Walls", "Rock", Vector3.new(W + 1.5, H + 4, 2), CFrame.new(o + Vector3.new((W + 2) / 2 + 0.25, (H - 4) / 2, -W - 1)))
		P("Walls", "Rock", Vector3.new(6, H + 4, 2), CFrame.new(o + Vector3.new(0, (H - 4) / 2, -W - 3)))
	end })
	P("Floor", "Floor", Vector3.new(16, 4, 6), CFrame.new(o + Vector3.new(0, 2, 5)), FLOOR)
	P("Ramps", "Ramp", Vector3.new(4, 4, 3), CFrame.new(o + Vector3.new(6, 2, 0.5)) * CFrame.Angles(0, math.pi, 0), FLOOR, { Class = "WedgePart" })
	pebbles(o, 3)
	-- stepped stairs on an invisible collision ramp (how CaveV2 builds them): a stalagmite inside the see-through ramp but
	-- above the visible steps is seen (not buried), and it stands on a step (not floating)
	P("Ramps", "Ramp", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(4, 2, -4)), FLOOR, { Class = "WedgePart", Transparency = 1 })
	for k = 0, 1 do P("Ramps", "RampStep", Vector3.new(4, 2, 2), CFrame.new(o + Vector3.new(4, 1 + k * 1, -5 + k * 2)), FLOOR) end
	P("Decor", "Stalagmite", Vector3.new(1.2, 1.2, 1.2), CFrame.new(o + Vector3.new(4, 2.6, -5)), ROCK)
end
-- 14: tilted strata on the -Z wall in 4-stud tiles, three tones stepping up one bed every 8 studs (a staircase of beds,
-- not patchwork: clean), and a cube of water standing on the floor with nothing holding its sides (water)
do
	local TONES = { [0] = ROCK, Color3.fromRGB(105, 85, 130), ROCK2 }
	local o = room({ back = function(o, W, H)
		for cx = 0, 4 do for cy = 0, 2 do
			local x, y = -8 + cx * 4, 2 + cy * 4
			P("Walls", "Rock", Vector3.new(4, 4, 2), CFrame.new(o + Vector3.new(x, y, -W - 1)), TONES[math.floor((y - 0.5 * x) / 4) % 3])
		end end
		P("Walls", "Rock", Vector3.new(W * 2 + 4, 4, 2), CFrame.new(o + Vector3.new(0, -2, -W - 1)), ROCK2)
	end })
	waterCell(o + Vector3.new(2, 2, 2), "water")
end
-- 14b: a raised floor with a thin wall on its open edge and the room's floor 4 studs down beyond it: no step (the wall is in
-- the way; Cave v2 seals the Clay hall's box with 0.25-stud plates like it)
do
	local o = room()
	P("Floor", "Floor", Vector3.new(8, 4, 16), CFrame.new(o + Vector3.new(-4, 2, 0)), FLOOR)
	P("Walls", "Rock", Vector3.new(0.5, 12, 16), CFrame.new(o + Vector3.new(0.25, 6, 0)))
end
-- v2 (2026-11-29) rooms: floating rock, the support graph, overlap and sunk, a bare roof, water corners/halves/seams/steps
do -- floatrock: a rock block hanging in the air; a stub hanging from the roof (held, but a pimple with 5 open faces); a
	-- stub in the roof's corner (3 open faces: clean); a lamp whose shade floats 0.7 over its post; two props touching only each other
	local o = room()
	P("Walls", "Rock", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(-4, 6, -4)), ROCK, E("floatrock"))
	P("Walls", "Rock", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(2, 10, 2)), ROCK, E("rockpimple"))
	P("Walls", "Rock", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(6, 10, -6)), ROCK)
	local lamp = Instance.new("Model")
	lamp.Name = "Lamp2"
	P(lamp, "Post", Vector3.new(0.6, 4, 0.6), CFrame.new(o + Vector3.new(4, 2, 5)), Color3.fromRGB(96, 62, 44), E("floating")) -- touches no other part of its model
	P(lamp, "Shade", Vector3.new(1, 0.6, 1), CFrame.new(o + Vector3.new(4, 5, 5)), Color3.fromRGB(96, 62, 44), E("floating"))
	lamp.Parent = F("Decor")
	P("Decor", "PropA", Vector3.new(1, 1, 1), CFrame.new(o + Vector3.new(-4, 6, 4)), ROCK, E("floating"))
	P("Decor", "PropB", Vector3.new(1, 1, 1), CFrame.new(o + Vector3.new(-4, 7, 4)), ROCK, E("floating"))
end
do -- overlap: a rock bar resting a third inside another (flagged) and one sharing under 1% (clean); sunk: a crate 83% in the
	-- +X wall (flagged)
	local o = room()
	P("Walls", "Rock", Vector3.new(9, 3, 3), CFrame.new(o + Vector3.new(-2, 1.5, -6.5)), ROCK)
	P("Ramps", "Rock", Vector3.new(8.8, 3, 2.8), CFrame.new(o + Vector3.new(-2, 3.6, -6.6)), ROCK2, E("overlap")) -- a second system's rock (Ramps) doubled into the Walls rock -- its front face set back: no shared face
	P("Walls", "Rock", Vector3.new(3, 3, 9), CFrame.new(o + Vector3.new(-6.5, 1.5, 2)), ROCK)
	P("Walls", "Rock", Vector3.new(2.8, 3, 8.8), CFrame.new(o + Vector3.new(-6.6, 4.35, 2)), ROCK2)
	P("Decor", "JammedCrate", Vector3.new(2, 2, 2), CFrame.new(o + Vector3.new(8.8, 1, 4)), Color3.fromRGB(110, 80, 50), E("sunk"))
end
do -- flatceiling: a room whose roof has nothing under it
	local _, _, roof = room({ bareRoof = true })
	roof:SetAttribute("DocExpect", "flatceiling")
end
do -- water: a pool sealed only in its lower half on one side (water), a pool whose curb stands a stud off its face (waterstep),
	-- a pool stepping down onto a lower pool with no waterfall (waterstep) and one with a waterfall (clean)
	local o = room()
	local CURB = Color3.fromRGB(120, 110, 100)
	local function curb(size, at) P("Kit", "RimstoneCurb", size, CFrame.new(o + at), CURB) end
	waterCell(o + Vector3.new(-6, 2, -6), "water") -- half-sealed on its +Z side
	curb(Vector3.new(1, 4, 4), Vector3.new(-3.5, 2, -6))
	curb(Vector3.new(4, 2, 1), Vector3.new(-6, 1, -3.5))
	waterCell(o + Vector3.new(6, 2, -6), "waterstep") -- its +Z curb stands a stud off
	curb(Vector3.new(1, 4, 4), Vector3.new(3.5, 2, -6))
	curb(Vector3.new(4, 4, 1), Vector3.new(6, 2, -2.5))
	P("Ramps", "Rock", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(-6, 2, 6)), ROCK) -- pedestals under the upper pools
	P("Ramps", "Rock", Vector3.new(4, 4, 4), CFrame.new(o + Vector3.new(6, 2, 6)), ROCK)
	waterCell(o + Vector3.new(-6, 6, 6), "waterstep") -- steps down onto the lower pool with no waterfall
	waterCell(o + Vector3.new(6, 6, 6), nil) -- steps down beside a waterfall
	waterCell(o + Vector3.new(-2, 2, 6), nil)
	waterCell(o + Vector3.new(2, 2, 6), nil)
	curb(Vector3.new(8, 4, 1), Vector3.new(0, 2, 3.5))
	curb(Vector3.new(4, 4, 1), Vector3.new(-6, 6, 3.5))
	curb(Vector3.new(4, 4, 1), Vector3.new(6, 6, 3.5))
	P("Decor", "Waterfall", Vector3.new(0.5, 8, 4), CFrame.new(o + Vector3.new(3.75, 4, 6)), Color3.fromRGB(120, 200, 230), { Transparency = 0.4 })
end
-- 15 and 16 (last, their holes look out of the end of the row): leak. 16 is a 32-wide room 7 tall (its walls show only
-- 7 studs) with a 2 x 2 hole in the far corner, too small to see from the floor's centre
do
	local _, fl = room({ hole = true })
	fl:SetAttribute("DocExpect", "leak")
end
do
	local o, fl = room({ W = 16, H = 7, hole = true, holeZ = 12, holeY = 1, holeS = 2 })
	fl:SetAttribute("DocExpect", "leak,boxycorner")
	pebbles(o, 18)
end
root:SetAttribute("V2_Reach_Test", false)
root:SetAttribute("DocExpect", "unreachable,budget")
root.Parent = workspace
return "rooms " .. n
