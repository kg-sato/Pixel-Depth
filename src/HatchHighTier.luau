-- HatchHighTier (ReplicatedStorage.Shared.HatchHighTier): the Legendary, Mythic and Secret set pieces grown into acts (vault
-- Briefs/Pet Hatch Cutscenes (2026-11-26): Legendary +4.8 s in three cuts, Mythic +6.2 s in four, Secret +8.0 s in five). It
-- wraps Shared.HatchSignature's own hoard, storm, coil and void (their props and timing stay theirs) with longer omens and new
-- camera cuts. Fast cutscenes keep 1.6 s of each. Everything dies with ctx.world. Display only.
-- 2026-11-29 (vault Briefs/High-Craft Animations, Redo C; Director's Canvas), no flat UI frames any more:
--   OURO     Stalk (time halts, the coil winds) -> Foreshadow (an obsidian voxel serpent skull rises out of the amethyst dark behind
--            the egg, two segmented crystal rings coil faster) -> Reveal (dead silence and black, the skull's 3D magenta eye-slits
--            snap open on a Back overshoot, crash zoom) -> Settle (the rings shatter, the skull sinks back as the pet is born)
--   NINERING Stalk (a humble Rare tremble) -> Foreshadow ("WAIT...": the egg's image splits into red, green and blue rings and
--            voxel glitch shards snap round it, "???") -> the grotto dissolves into stars, nine golden astrolabe rings drop one by
--            one on rising chimes and lock into gimbals round a growing core -> Impact (the singularity: every ring implodes into a
--            white-hot point, crash zoom) -> Settle (the core detonates, the rings fold into the cathedral arch)
--   RARE/EPIC M.vignettes: an orbital camera arc on every vignette, an impact frame on the burst (a shock ring at the lens and a
--            light pulse), and set pieces: Pixiu's jade gate, Selkie's surf column, Zharbird's phoenix wings.
local M = {}
local Lighting = game:GetService("Lighting")
local Cine = require(script.Parent:WaitForChild("Cine"))
local WHITE = Color3.new(1, 1, 1)
local function cut(u, a, b) return u >= a and u < b, (u - a) / math.max(b - a, 1e-3) end

-- OURO's skull: an obsidian voxel serpent skull that faces the camera (-Z): domed cranium, heavy brow, deep sockets with
-- magenta eye-slits, a long snout with nostrils, an open jaw with glowing fangs and back-swept horns
local function skull(ctx)
	local OBS, OBS2, MAG, FANG = Color3.fromRGB(22, 12, 32), Color3.fromRGB(48, 24, 66), Color3.fromRGB(255, 50, 190), Color3.fromRGB(255, 190, 235)
	local m = Instance.new("Model")
	m.Name = "OuroSkull"
	local root = ctx.part(m, Vector3.one * 0.2, CFrame.new(), WHITE, { Transparency = 1, Name = "Root" })
	m.PrimaryPart = root
	local function b(size, off, col, props)
		local p = ctx.part(m, size, off, col, props)
		return p
	end
	b(Vector3.new(5, 3.4, 4.2), CFrame.new(0, 1.2, 1.2), OBS)
	b(Vector3.new(4.2, 1, 3.4), CFrame.new(0, 3.1, 1.6), OBS2)
	b(Vector3.new(5.4, 0.7, 1.0), CFrame.new(0, 1.75, -1.1) * CFrame.Angles(math.rad(-8), 0, 0), OBS2)
	b(Vector3.new(3.2, 1.6, 3.4), CFrame.new(0, 0, -2.5), OBS)
	b(Vector3.new(2.4, 0.5, 2.6), CFrame.new(0, 0.9, -2.7), OBS2)
	for s = -1, 1, 2 do
		b(Vector3.new(0.35, 0.3, 0.2), CFrame.new(s * 0.7, 0.45, -4.2), Color3.fromRGB(120, 30, 90), { Material = Enum.Material.Neon })
		b(Vector3.new(1.0, 0.8, 0.4), CFrame.new(s * 1.3, 1.0, -1.62), Color3.new(0, 0, 0))
		b(Vector3.new(0.5, 0.5, 3.4), CFrame.new(s * 2.2, 2.7, 2.6) * CFrame.Angles(math.rad(28), s * math.rad(-18), 0), OBS2)
		b(Vector3.new(0.35, 0.35, 1.6), CFrame.new(s * 2.5, 3.5, 4.4) * CFrame.Angles(math.rad(48), s * math.rad(-22), 0), OBS)
		for k = 0, 1 do b(Vector3.new(0.26, 0.85, 0.26), CFrame.new(s * (0.75 + k * 0.55), -0.75, -3.7 + k * 0.9), FANG, { Material = Enum.Material.Neon }) end
	end
	b(Vector3.new(3.0, 0.7, 3.2), CFrame.new(0, -1.45, -2.0) * CFrame.Angles(math.rad(12), 0, 0), OBS) -- the open jaw
	local eyes = {}
	for s = -1, 1, 2 do
		local e = b(Vector3.new(0.8, 0.05, 0.15), CFrame.new(s * 1.3, 1.0, -1.86) * CFrame.Angles(0, 0, s * math.rad(-10)), MAG, { Material = Enum.Material.Neon })
		table.insert(eyes, { p = e, off = e.CFrame, l = ctx.light(e, MAG, 7, 0) })
	end
	local offs = {}
	for _, p in m:GetChildren() do if p:IsA("BasePart") then offs[p] = p.CFrame end end
	m.Parent = ctx.world
	local h = { model = m }
	local k = 0
	function h.place(pos, u)
		local base = CFrame.new(pos) * CFrame.Angles(math.rad(-6 + math.sin(u * 9) * 1.5), 0, 0) -- it breathes
		for p, o in offs do p.CFrame = base * o end
		for _, e in eyes do e.p.Size = Vector3.new(0.8, 0.05 + 0.4 * k, 0.15) end
	end
	function h.eyeP() -- the live eye line (the model's own pivot never moves: place() sets each part)
		local c = Vector3.zero
		for _, e in eyes do c += e.p.Position end
		return c / #eyes
	end
	function h.eyes(x)
		k = math.max(0, x)
		for _, e in eyes do
			e.p.Size = Vector3.new(0.8, 0.05 + 0.4 * k, 0.15)
			e.l.Brightness = 3 * math.min(k, 1.2)
		end
	end
	return h
end

-- segmented crystal rings that coil round the pedestal (Ouro)
local function crystalRing(ctx, R, n, tilt)
	local LIL = Color3.fromRGB(200, 160, 255)
	local bits = {}
	for i = 1, n do table.insert(bits, { p = ctx.part(ctx.world, Vector3.new(0.3, 0.8, 0.3), CFrame.new(ctx.NEST), LIL, { Material = Enum.Material.Glass, Transparency = 0.25 }), a = i / n * math.pi * 2 }) end
	local h, flying = { bits = bits }, {}
	function h.place(c, spin, u)
		local T = CFrame.Angles(tilt, 0, tilt * 0.6)
		for _, b in bits do
			local a = b.a + spin
			b.p.CFrame = CFrame.new(c) * T * CFrame.new(math.cos(a) * R, math.sin(a * 3 + u * 8) * 0.12, math.sin(a) * R) * CFrame.Angles(0, -a, 0.5)
		end
	end
	function h.shatter()
		for _, b in bits do
			local out = (b.p.Position - ctx.NEST) * Vector3.new(1, 0, 1)
			out = out.Magnitude > 0.01 and out.Unit or Vector3.xAxis
			table.insert(flying, { p = b.p, v = out * ctx.rnd:NextNumber(9, 15) + Vector3.new(0, ctx.rnd:NextNumber(3, 7), 0), life = 1 })
		end
		table.clear(bits)
	end
	function h.fly(dt)
		for i = #flying, 1, -1 do
			local f = flying[i]
			f.life -= dt
			if f.life <= 0 then f.p:Destroy() table.remove(flying, i)
			else
				f.v += Vector3.new(0, -14, 0) * dt
				f.p.CFrame = (f.p.CFrame + f.v * dt) * CFrame.Angles(dt * 6, dt * 4, 0)
				f.p.Transparency = 1 - f.life * 0.75
			end
		end
	end
	return h
end

-- Ninering's glitch: the egg's image splits into red, green and blue rings that jitter apart, and voxel shards snap round it
local function prism(ctx)
	local parts, rings, shards = {}, {}, {}
	local C0 = ctx.NEST + Vector3.new(0, 1.4, 0)
	for i, col in { Color3.fromRGB(255, 60, 90), Color3.fromRGB(70, 255, 150), Color3.fromRGB(90, 140, 255) } do
		local r = {}
		for k = 1, 16 do
			local p = ctx.part(ctx.world, Vector3.new(0.12, 0.7, 0.12), CFrame.new(C0), col, { Material = Enum.Material.Neon, Transparency = 0.2 })
			table.insert(r, { p = p, a = k / 16 * math.pi * 2 })
			table.insert(parts, p)
		end
		rings[i] = r
	end
	for k = 1, 14 do
		local p = ctx.part(ctx.world, Vector3.one * 0.3, CFrame.new(C0), ({ Color3.fromRGB(80, 240, 255), Color3.fromRGB(255, 80, 220), Color3.fromRGB(255, 230, 80) })[k % 3 + 1], { Material = Enum.Material.Neon })
		table.insert(shards, p)
		table.insert(parts, p)
	end
	local h, last = {}, 0
	function h.step(now)
		if now - last < 0.05 then return end
		last = now
		for i, r in rings do
			local j = Vector3.new((i - 2) * 0.22 + (math.random() - 0.5) * 0.25, (math.random() - 0.5) * 0.1, 0)
			local face = CFrame.Angles(0, math.rad((i - 2) * 6), 0)
			for _, b in r do
				b.p.CFrame = CFrame.new(C0 + j) * face * CFrame.Angles(0, 0, b.a) * CFrame.new(1.7, 0, 0)
				b.p.Transparency = math.random() < 0.15 and 1 or 0.2
			end
		end
		for _, p in shards do
			local d = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			p.Size = Vector3.new(math.random() * 0.5 + 0.1, math.random() * 0.2 + 0.05, math.random() * 0.4 + 0.1)
			p.CFrame = CFrame.new(C0 + d * (1.4 + math.random() * 1.2))
		end
	end
	function h.destroy() for _, p in parts do p:Destroy() end end
	return h
end

-- one golden astrolabe ring for Ninering: long gold segments with a heavier tick every third one; bits are { p, a } so the base
-- reveal (HatchSignature void.reveal) can still fold them into the arch behind the pet
local function astroRing(ctx, R, n)
	local GOLD2 = Color3.fromRGB(255, 200, 70)
	local bits = {}
	local len = 2 * math.pi * R / n * 0.86
	for k = 1, n do
		local tick = k % 3 == 0
		table.insert(bits, { p = ctx.part(ctx.world, Vector3.new(tick and 0.34 or 0.2, len, tick and 0.34 or 0.2), CFrame.new(ctx.NEST), GOLD2, { Material = Enum.Material.Neon }), a = k / n * math.pi * 2, tick = tick })
	end
	local h = { bits = bits }
	function h.place(c, tilt, s)
		for _, b in bits do
			b.p.Size = Vector3.new(b.tick and 0.34 or 0.2, math.max(0.05, len * s), b.tick and 0.34 or 0.2)
			b.p.CFrame = CFrame.new(c) * tilt * CFrame.Angles(0, 0, b.a) * CFrame.new(R * s, 0, 0)
		end
	end
	return h
end

-- Director's Canvas pass 3 (2026-11-29): Fafnir's and Kirin's own set pieces, played inside their omen steps (marks per beat).
function M.fafnirSet(ctx, u) -- "Gold vault wakes" (an arch of stacked gold bars), "Wings unfurl" (two bone fans), "Furnace breath" (a fire cone)
	local st = ctx.state
	local GOLD, BONE, FIRE = Color3.fromRGB(255, 200, 80), Color3.fromRGB(232, 214, 176), Color3.fromRGB(255, 120, 40) -- ivory bone: dark bone vanished into the brown hoard (p3b sheet)
	if not st.f_arch then
		st.f_arch, st.f_wings, st.f_breath, st.f_m = {}, {}, {}, {}
		for i = 1, 11 do st.f_arch[i] = ctx.part(ctx.world, Vector3.new(1.6, 0.7, 0.9), CFrame.new(), GOLD, { Material = Enum.Material.Metal, Reflectance = 0.3 }) end
		for i = 1, 14 do st.f_wings[i] = ctx.part(ctx.world, Vector3.new(0.4, 4.5, 0.3), CFrame.new(), BONE) end
		for i = 1, 24 do st.f_breath[i] = ctx.part(ctx.world, Vector3.one * 0.5, CFrame.new(), i % 3 == 0 and GOLD or FIRE, { Material = Enum.Material.Neon, Transparency = 1 }) end
		st.f_light = ctx.light(st.f_breath[1], FIRE, 14, 0)
	end
	local function mark(k, n) if not st.f_m[k] then st.f_m[k] = true Cine.mark(n) end end
	mark("a", "fafnirVault")
	local rise = 1 - (1 - math.clamp(u / 0.3, 0, 1)) ^ 3
	for i, b in st.f_arch do -- the vault's arch, bar by bar, behind the skull
		local a = (i - 6) / 5 * math.rad(80)
		b.CFrame = CFrame.new(ctx.NEST + Vector3.new(math.sin(a) * 7, -4 + rise * 4 + math.cos(a) * 6.5, 10)) * CFrame.Angles(0, 0, -a)
	end
	if u >= 0.31 then mark("b", "fafnirWings") end
	local open = math.clamp((u - 0.31) / 0.3, 0, 1)
	for i, w in st.f_wings do
		local side = i <= 7 and -1 or 1
		local k = (i - 1) % 7
		local a = side * (0.25 + k * 0.17) * (0.2 + 0.8 * (1 - (1 - open) ^ 3))
		w.CFrame = CFrame.new(ctx.NEST + Vector3.new(side * 2.4, 6.0, 7.6)) * CFrame.Angles(0, 0, a) * CFrame.new(0, 2.25, 0)
	end
	local br = math.clamp((u - 0.7) / 0.2, 0, 1)
	if br > 0 then mark("c", "fafnirBreath") end
	local muzzle, egg = ctx.NEST + Vector3.new(0, 3.4, 7.9), ctx.NEST + Vector3.new(0, 1.2, 0)
	for i, f in st.f_breath do
		local k = ((i / 24) + br * 1.6) % 1
		local spread = k * 1.4
		local off = Vector3.new(math.cos(i * 2.39) * spread, math.sin(i * 2.39) * spread * 0.6, 0)
		f.CFrame = CFrame.new(muzzle:Lerp(egg, k) + off) * CFrame.Angles(i, k * 4, 0)
		f.Transparency = (br > 0 and br < 1) and (0.35 + 0.6 * k) or 1 -- 0.1 at the muzzle and a light of 4 burned head and egg into one white blob (Gemini p3g)
	end
	st.f_light.Brightness = (br > 0 and br < 1) and 1.6 or 0
end
function M.kirinSet(ctx, u) -- "Storm gathers" (three spinning cloud discs), "Thunder forks" (a thick forked bolt), "Petals ripple" (a jade-pink ring)
	local st = ctx.state
	if not st.k_disc then
		st.k_disc, st.k_bolt, st.k_pet, st.k_m = {}, {}, {}, {}
		for i = 1, 3 do st.k_disc[i] = ctx.part(ctx.world, Vector3.new(0.6, 6 + i * 3, 6 + i * 3), CFrame.new(), Color3.fromRGB(110, 150, 230), { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Transparency = 0.62 }) end -- grey discs vanished on the dark roof (p3c sheet)
		for i = 1, 9 do st.k_bolt[i] = ctx.part(ctx.world, Vector3.new(0.45, 1.6, 0.45), CFrame.new(), Color3.fromRGB(200, 235, 255), { Material = Enum.Material.Neon, Transparency = 1 }) end
		st.k_light = ctx.light(st.k_bolt[5], Color3.fromRGB(170, 220, 255), 30, 0)
		for i = 1, 18 do st.k_pet[i] = ctx.part(ctx.world, Vector3.new(0.5, 0.12, 0.35), CFrame.new(), i % 2 == 0 and Color3.fromRGB(120, 220, 170) or Color3.fromRGB(255, 170, 200), { Material = Enum.Material.Neon, Transparency = 1 }) end
	end
	local function mark(k, n) if not st.k_m[k] then st.k_m[k] = true Cine.mark(n) end end
	mark("a", "kirinVortex")
	for i, d in st.k_disc do
		d.CFrame = CFrame.new(ctx.NEST + Vector3.new(0, 7 + i * 1.2, 2)) * CFrame.Angles(0, u * (4 + i * 2) * (i % 2 == 0 and -1 or 1), math.pi / 2)
		d.Transparency = 0.62 + 0.38 * math.clamp((u - 0.85) / 0.15, 0, 1)
	end
	local strike = math.clamp((u - 0.48) / 0.12, 0, 1)
	if strike > 0 then mark("b", "kirinBolt") end
	local x = 0
	local live = strike > 0 and strike < 1
	local flick = live and (math.random() < 0.75) -- the discharge flickers: a static zig-zag read as a sticker (Gemini p3h)
	local jit = live and (math.random() - 0.5) * 0.5 or 0
	for i, b in st.k_bolt do -- a zig-zag down from the vortex, with two forks off it, re-jagged every frame
		local y = 10.5 - i * 1.15
		x = x + ((i % 2 == 0) and 0.55 or -0.45) + (live and (math.random() - 0.5) * 0.35 or 0)
		local fork = (i == 4 or i == 7) and (i == 4 and 1.6 or -1.4) or 0
		b.CFrame = CFrame.new(ctx.NEST + Vector3.new(x + fork + jit, y, 2)) * CFrame.Angles(0, 0, ((i % 2 == 0) and 0.4 or -0.35) + (live and (math.random() - 0.5) * 0.3 or 0))
		b.Size = Vector3.new(live and (0.3 + math.random() * 0.3) or 0.45, 1.6, 0.45)
		b.Transparency = (live and flick) and 0 or 1
	end
	if st.k_light then st.k_light.Brightness = (live and flick) and 6 or 0 end
	local wave = math.clamp((u - 0.86) / 0.14, 0, 1)
	if wave > 0 then mark("c", "kirinPetals") end
	for i, pt in st.k_pet do
		local a = i * (math.pi * 2 / 18)
		pt.CFrame = CFrame.new(ctx.NEST + Vector3.new(math.cos(a) * (1.5 + wave * 8), 0.4 + math.sin(wave * math.pi) * 1.2, math.sin(a) * (1.5 + wave * 8))) * CFrame.Angles(0, -a, wave * 3)
		pt.Transparency = (wave > 0 and wave < 1) and wave * 0.8 or 1
	end
end
function M.apply(SIG)
	local hoard, storm, coil, void = SIG.hoard, SIG.storm, SIG.coil, SIG.void
	if hoard then -- FAFNIR: the hoard piles (wide, low), the wyrm wakes (tight on the skull's eyes), roar and fracture (low hero)
		local step = hoard.step
		hoard.omen, hoard.fastOmen = 4.8, 1.6
		hoard.step = function(ctx, u, dt)
			local p, l, f = step(ctx, u, dt)
			M.fafnirSet(ctx, u)
			if u < 0.31 then return ctx.NEST + Vector3.new(-5, 1.0, -10), ctx.NEST + Vector3.new(0, 2.5, 2), 60 end
			local on, v = cut(u, 0.31, 0.69)
			if on then return ctx.NEST + Vector3.new(0.6, 5.6 + v * 0.6, -3.5), ctx.NEST + Vector3.new(0, 7.2, 7.5), 42 end
			return p, l, f
		end
		local start = hoard.start
		hoard.start = function(ctx) start(ctx) if ctx.caption then ctx.caption.Text = "THE VAULT BREATHES BENEATH ITS GOLD." end end
	end
	if storm then -- KIRIN: thunderheads gather (low, tilting skyward), twin bolts strike (side cut), the cleansing ripple
		local step = storm.step
		storm.omen, storm.fastOmen = 4.8, 1.6
		storm.step = function(ctx, u, dt)
			local p, l, f = step(ctx, u, dt)
			M.kirinSet(ctx, u)
			if u < 0.33 then local v = u / 0.33 return ctx.NEST + Vector3.new(1, 0.6, -8), ctx.NEST + Vector3.new(0, 3 + v * 9, 2), 62 end
			local on = cut(u, 0.33, 0.71)
			if on then return ctx.NEST + Vector3.new(-8, 2.4, 0.5), ctx.NEST + Vector3.new(0, 2.2, 0), 48 end
			return p, l, f
		end
		local start = storm.start
		storm.start = function(ctx) start(ctx) if ctx.caption then ctx.caption.Text = "LIGHTNING KNEELS WHERE CLEAR WATER FLOWS." end end
	end
	if coil then -- OURO: time halts, the serpent coils, and an obsidian voxel skull rises out of the dark behind the egg; its eyes open
		local step, burst, start = coil.step, coil.burst, coil.start
		coil.omen, coil.fastOmen = 6.2, 1.6
		coil.start = function(ctx)
			start(ctx)
			local st = ctx.state
			if ctx.caption then ctx.caption.Text = "NO END. ONLY THE COIL CLOSING." end
			-- the base coil's head was a near-white neon block that blew out the right of the push shot (show1129 sheet 3 #8)
			local head = st.segs and st.segs[#st.segs]
			if head then head.Material, head.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(70, 26, 92) end
			st.skull = skull(ctx)
			st.rings = { crystalRing(ctx, 3.0, 12, 0.35), crystalRing(ctx, 3.9, 14, -0.5) }
			st.rim = ctx.part(ctx.world, Vector3.one * 0.2, CFrame.lookAt(ctx.NEST + Vector3.new(0, 9, 15), ctx.NEST + Vector3.new(0, 4, 6)), WHITE, { Transparency = 1 })
			local sl = Instance.new("SpotLight")
			sl.Face, sl.Color, sl.Brightness, sl.Range, sl.Angle, sl.Shadows = Enum.NormalId.Front, Color3.fromRGB(170, 90, 255), 0, 30, 70, false
			sl.Parent = st.rim
			st.rimL = sl
		end
		coil.step = function(ctx, u, dt)
			local p, l, f = step(ctx, u, dt)
			local st = ctx.state
			st.rspin = (st.rspin or 0) + dt * (1 + u * 9) -- the crystal rings coil faster and faster
			for i, r in st.rings or {} do r.place(ctx.NEST + Vector3.new(0, 1.6 + i * 0.5, 0), st.rspin * (i == 1 and 1 or -1.3), u) end
			local sk = st.skull
			if sk and u >= 0.15 and not st.markSkull then st.markSkull = true Cine.mark("ouroSkull") end
			if sk then -- the skull rises from the floor in deep amethyst shadow (0.15 -> 0.7), its jaw a little open
				local r = 1 - (1 - math.clamp((u - 0.15) / 0.55, 0, 1)) ^ 3
				sk.place(ctx.NEST + Vector3.new(0, -7 + r * 11.5, 7.4), u) -- 7.4: at 9.5 it stood inside the nest chamber's back wall (motion_verify mv4)
				st.rimL.Brightness = r * 2.6
			end
			if u < 0.24 then return ctx.NEST + Vector3.new(0, 3, -12), ctx.NEST + Vector3.new(0, 2.6, 2), 56 end
			local on, v = cut(u, 0.24, 0.55)
			if on then local a = math.rad(-75 + v * 150) return ctx.NEST + Vector3.new(math.sin(a) * 9, 3.2, -math.cos(a) * 9), ctx.NEST + Vector3.new(0, 2.4 + v * 1.2, 2), 50 end
			on, v = cut(u, 0.55, 0.928) -- the eyes' dark beat holds about 0.45 s (0.96 left 0.25 s: too short to read, motion_verify ouro)
			if on then -- a low dolly from the egg up to the skull: the hero low angle
				local e = Cine.smooth(v)
				return ctx.NEST + Vector3.new(0.6, 1.2, -8.5 + e * 2.2), ctx.NEST + Vector3.new(0, 2.4 + e * 2.4, 4 + e * 2), 50 - e * 8
			end
			-- the last 0.45 s: dead silent and dark, only the skull's eyes snap open (no flat UI strips: real 3D sockets)
			if not st.dark then
				st.dark = {}
				for _, d in ctx.world:GetDescendants() do -- everything but the skull goes black: lights out, the cave and the coil hidden
					if not d:IsDescendantOf(sk.model) then
						if d:IsA("Light") and d.Enabled then st.dark[d] = d.Brightness d.Brightness *= 0.04
						elseif d:IsA("BasePart") and d.LocalTransparencyModifier < 1 then st.dark[d] = -1 - d.LocalTransparencyModifier d.LocalTransparencyModifier = 1 end
					end
				end
				Lighting.Ambient, Lighting.OutdoorAmbient = Color3.new(0, 0, 0), Color3.new(0, 0, 0)
				local sg = game:GetService("SoundService")
				st.vol = sg:FindFirstChild("PixelMaster") and sg.PixelMaster.Volume
				if st.vol then sg.PixelMaster.Volume = 0 end
				st.eyeT = os.clock()
				Cine.mark("ouroEyes")
			end
			Lighting.Ambient, Lighting.OutdoorAmbient = Color3.new(0, 0, 0), Color3.new(0, 0, 0) -- every frame: the base coil step tints it each frame
			local w = os.clock() - st.eyeT
			sk.eyes(Cine.backOut(w / 0.14, 2.6)) -- snap open with an overshoot
			local eyeP = sk.eyeP() -- the real eye line: GetPivot() was the build spot, so the skull drifted to the frame's top edge
			local aim = eyeP - Vector3.new(0, 0.45, 0) -- the eyes sit just over the frame's middle (about 45% down), the skull's mass under them
			return aim + Vector3.new(0, 0.1, -7.5 + math.min(w, 0.25) * 8), aim, 34 -- a crash zoom onto the eyes
		end
		coil.burst = function(ctx)
			Cine.mark("ouroBurst")
			local st = ctx.state
			for d, b in st.dark or {} do if d.Parent then if d:IsA("Light") then d.Brightness = b else d.LocalTransparencyModifier = -1 - b end end end
			st.dark = {}
			local sg = game:GetService("SoundService")
			if st.vol and sg:FindFirstChild("PixelMaster") then sg.PixelMaster.Volume = st.vol end
			for _, r in st.rings or {} do r.shatter(ctx) end
			burst(ctx)
		end
		local reveal = coil.reveal
		coil.reveal = function(ctx, s, dt)
			reveal(ctx, s, dt)
			local st = ctx.state
			for _, r in st.rings or {} do r.fly(dt) end
			if st.skull then -- it sinks back into the dark behind the pet, eyes dimming
				local k = math.clamp(s / 1.4, 0, 1)
				st.skull.place(ctx.NEST + Vector3.new(0, 4.5 - k * 9, 7.4 + k * 2), 1)
				st.skull.eyes(1 - k)
			end
			if st.rimL then st.rimL.Brightness = math.max(0, 2.6 - s * 2) end
		end
	end
	if void then -- NINERING: the humble fake-out with a real 3D glitch, the grotto unmakes itself, nine astrolabe rings, the singularity
		local start, burst = void.start, void.burst
		void.omen, void.fastOmen = 8.0, 1.6
		local FAKE = 0.2
		void.start = function(ctx)
			ctx.state.fake = true
			if ctx.caption then ctx.caption.Text = "A FAINT GLOW..." end
		end
		void.step = function(ctx, u, dt)
			local st = ctx.state
			if u < FAKE and not ctx.fast then -- an ordinary Rare tremble... then the egg's own image splits into red, green and blue
				local v = u / FAKE
				if v > 0.6 and not st.glitched then
					st.glitched = true
					if ctx.caption then ctx.caption.Text = "WAIT..." end
					ctx.sfx("breakRock", 2.6)
					st.prism = prism(ctx)
					Cine.mark("nineGlitch")
				end
				if st.prism then st.prism.step(os.clock()) end
				if v > 0.85 and ctx.caption then ctx.caption.Text = "???" end
				local j = st.glitched and (math.random() - 0.5) * 0.3 or 0
				return ctx.NEST + Vector3.new(j, 2, -6.5), ctx.NEST + Vector3.new(0, 1.6, 0), 48
			end
			if not st.voidStarted then
				st.voidStarted = true
				if st.prism then st.prism.destroy() st.prism = nil end
				start(ctx)
				st.rings = {}
				st.astro = {}
				st.core = ctx.part(ctx.world, Vector3.one * 0.05, CFrame.new(ctx.NEST + Vector3.new(0, 5.4, 0)), Color3.fromRGB(255, 246, 214), { Material = Enum.Material.Neon, Shape = Enum.PartType.Ball })
				st.coreL = ctx.light(st.core, Color3.fromRGB(255, 226, 160), 14, 0)
				if ctx.caption then ctx.caption.Text = "NINE ORBITS BENT BEFORE THE CORE." end
				Cine.mark("nineRings")
			end
			local w = (u - FAKE) / (1 - FAKE)
			if ctx.fast then w = u end
			if u > 0.55 and SIG.edgeCracks then SIG.edgeCracks(ctx, (u - 0.55) / 0.45, Color3.fromRGB(230, 220, 255)) end
			local C0 = ctx.NEST + Vector3.new(0, 5.4, 0) -- the orrery hangs over the egg (mv5: round the egg the core hid inside it)
			for i = 1, 9 do -- each ring drops from above on a rising chime and locks into its own gimbal round the core
				local at = (i - 1) / 12
				if w >= at and not st.astro[i] then
					st.astro[i] = astroRing(ctx, 1.5 + i * 0.55, 16 + i * 2)
					table.insert(st.rings, st.astro[i].bits)
					ctx.sfx("sparkle", 0.7 + i * 0.09)
				end
				local r = st.astro[i]
				if r then
					local e = Cine.backOut(math.clamp((w - at) / 0.1, 0, 1), 1.3)
					local spin = w * (2 + i * 0.6) * (i % 2 == 0 and 1 or -1)
					local tilt = CFrame.Angles(i * 0.7, i * 1.3, 0) * CFrame.Angles(0, 0, spin)
					local implode = (u > 0.925) and math.clamp(1 - (u - 0.925) / 0.035, 0, 1) or 1 -- the singularity pulls every ring in
					r.place(C0 + Vector3.new(0, (1 - e) * 14, 0), tilt, implode)
				end
			end
			local lock = math.clamp((w - 0.75) / 0.15, 0, 1)
			local sing = u > 0.925 and u < 0.97
			st.core.Size = Vector3.one * (sing and 0.18 or 0.05 + lock * 1.6 * (1 + math.sin(os.clock() * 18) * 0.06))
			st.core.CFrame = CFrame.new(C0)
			st.coreL.Brightness, st.coreL.Range = sing and 6 or lock * 3, sing and 6 or 6 + lock * 10
			for i, sp in ctx.state.stars or {} do sp.Transparency = sing and 0.95 or 0.1 + (math.sin(u * 20 + i) + 1) * 0.3 end
			Lighting.Ambient, Lighting.OutdoorAmbient = Color3.new(0, 0, 0), Color3.new(0, 0, 0)
			if sing and not st.markSing then st.markSing = true Cine.mark("nineSingularity") end
			if sing then -- 0.35 s of black round one white-hot point: a crash zoom onto the collapsing core
				return C0 + Vector3.new(0, -0.6, -10), C0, 30
			end
			local a = (w - 0.5) * 1.2 -- an orbital sweep while the rings come down, then a dolly in to the core
			local d = 17 - Cine.smooth(math.clamp((w - 0.6) / 0.35, 0, 1)) * 4
			local mid = ctx.NEST + Vector3.new(0, 3.4, 0) -- the egg below, the orrery above
			return mid + Vector3.new(math.sin(a) * d, -0.5 + w * 2.5, -math.cos(a) * d), mid + Vector3.new(0, w * 1.4, 0), 50 - lock * 6
		end
		void.burst = function(ctx)
			Cine.mark("nineBurst")
			local st = ctx.state
			if not st.voidStarted then st.voidStarted = true start(ctx) st.rings = st.rings or {} end
			if st.prism then st.prism.destroy() st.prism = nil end
			if st.core then st.core.Size = Vector3.one * 3 st.core.Transparency = 0.45 end -- (0.2 and a 9-stud flare whited out two frames: finale strip fz)
			for _, m in st.rings or {} do for _, b in m do b.p.Size = Vector3.new(0.1, 0.1, 0.36) end end -- small again: the base reveal folds them into the arch
			if st.coreL then st.coreL.Brightness, st.coreL.Range = 3.5, 22 end
			burst(ctx)
		end
		local reveal = void.reveal
		void.reveal = function(ctx, s, dt)
			reveal(ctx, s, dt)
			local st = ctx.state
			if st.core then -- the detonation: the core flares and fades
				local k = math.clamp(s / 0.4, 0, 1)
				st.core.Size = Vector3.one * (3 + k * 4)
				st.core.Transparency = 0.45 + k * 0.55
				if st.coreL then st.coreL.Brightness = math.max(0, 3.5 - s * 8) end
			end
		end
	end
end

-- Rare and Epic (Redo C): every vignette's camera curves on an orbital arc instead of sliding straight, the burst lands as an
-- impact frame (a white shock ring rolling at the lens and a light pulse), and three get a bespoke set piece: Pixiu a rising
-- jade gate, Selkie a surf column, Zharbird a blazing phoenix wing silhouette behind the egg.
local SET = {}
function SET.Pixiu(ctx, u) -- a jade gate rises behind the egg: two pillars and a red lintel
	local st = ctx.state
	if not st.v_gate then
		local JADE, RED = Color3.fromRGB(70, 200, 140), Color3.fromRGB(200, 40, 50)
		st.v_gate = {
			ctx.part(ctx.world, Vector3.new(0.9, 7, 0.9), CFrame.new(), JADE, { Material = Enum.Material.Glass, Transparency = 0.1 }),
			ctx.part(ctx.world, Vector3.new(0.9, 7, 0.9), CFrame.new(), JADE, { Material = Enum.Material.Glass, Transparency = 0.1 }),
			ctx.part(ctx.world, Vector3.new(8, 0.8, 1.2), CFrame.new(), RED, { Material = Enum.Material.Neon }),
		}
	end
	local r = 1 - (1 - math.clamp(u / 0.7, 0, 1)) ^ 3
	local y = -7 + r * 10.5
	st.v_gate[1].CFrame = CFrame.new(ctx.NEST + Vector3.new(-3.5, y, 6))
	st.v_gate[2].CFrame = CFrame.new(ctx.NEST + Vector3.new(3.5, y, 6))
	st.v_gate[3].CFrame = CFrame.new(ctx.NEST + Vector3.new(0, y + 3.6, 6))
end
function SET.Selkie(ctx, u) -- a surf column climbs behind the egg and spits droplets
	local st = ctx.state
	if not st.v_surf then
		st.v_surf = ctx.part(ctx.world, Vector3.new(1, 3, 3), CFrame.new(), Color3.fromRGB(110, 220, 240), { Material = Enum.Material.Glass, Transparency = 0.35, Shape = Enum.PartType.Cylinder })
		st.v_drops = {}
	end
	local h = 1 + math.clamp(u / 0.8, 0, 1) * 9
	st.v_surf.Size = Vector3.new(h, 2.4 + math.sin(u * 30) * 0.2, 2.4 + math.sin(u * 30) * 0.2)
	st.v_surf.CFrame = CFrame.new(ctx.NEST + Vector3.new(0, h / 2 - 1, 6)) * CFrame.Angles(0, 0, math.pi / 2)
end
function SET.Zharbird(ctx, u) -- two fans of ember feathers open behind the egg like a phoenix's wings
	local st = ctx.state
	if not st.v_wings then
		st.v_wings = {}
		for side = -1, 1, 2 do
			for k = 1, 7 do table.insert(st.v_wings, { side = side, k = k, p = ctx.part(ctx.world, Vector3.new(0.5, 4.6 - k * 0.3, 0.2), CFrame.new(), Color3.fromRGB(255, 110 + k * 14, 40), { Material = Enum.Material.Neon, Transparency = 0.15 }) }) end
		end
	end
	local o = 1 - (1 - math.clamp((u - 0.2) / 0.6, 0, 1)) ^ 3
	for _, f in st.v_wings do
		local ang = math.rad(f.side * (8 + f.k * 11 * o))
		f.p.CFrame = CFrame.new(ctx.NEST + Vector3.new(f.side * 0.6, 1.6, 5)) * CFrame.Angles(0, 0, -ang) * CFrame.new(0, 2.6, 0)
		f.p.Transparency = 1 - o * 0.85
	end
end
-- Director's Canvas pass 3 (2026-11-29): the three Rare/Epic pets that had only the orbit and impact get set pieces too.
function SET.Shinemane(ctx, u) -- "Stars align": seven azure pillars rise into a constellation behind the egg, joined by beams; a meteor streaks across
	local st = ctx.state
	local AZ, PALE = Color3.fromRGB(120, 190, 255), Color3.fromRGB(230, 244, 255)
	if not st.v_stars then
		st.v_stars, st.v_beams = {}, {}
		for i = 1, 7 do st.v_stars[i] = ctx.part(ctx.world, Vector3.new(0.5, 0.5, 0.5), CFrame.new(), PALE, { Material = Enum.Material.Neon }) end
		for i = 1, 6 do st.v_beams[i] = ctx.part(ctx.world, Vector3.new(0.12, 0.12, 1), CFrame.new(), AZ, { Material = Enum.Material.Neon, Transparency = 1 }) end
		st.v_meteor = ctx.part(ctx.world, Vector3.new(0.35, 0.35, 3.2), CFrame.new(), PALE, { Material = Enum.Material.Neon, Transparency = 1 })
		pcall(function() require(script.Parent.Cine).mark("shinemaneStars") end)
	end
	local pts = {}
	for i, s in st.v_stars do
		local a = (i - 4) * 0.42
		local rise = 1 - (1 - math.clamp((u - i * 0.04) / 0.5, 0, 1)) ^ 3
		local p = ctx.NEST + Vector3.new(math.sin(a) * 5.2, 2 + math.cos(a * 1.7) * 1.6 + 2.5 * rise, 6.5 + math.cos(a) * 0.8)
		pts[i] = p
		s.CFrame = CFrame.new(p) * CFrame.Angles(u * 3 + i, u * 2, 0)
		s.Size = Vector3.one * (0.3 + 0.35 * rise)
	end
	for i, b in st.v_beams do -- the constellation lines draw themselves in, one after another
		local k = math.clamp((u - 0.45 - i * 0.04) / 0.15, 0, 1)
		local a0, a1 = pts[i], pts[i + 1]
		local e = a0:Lerp(a1, k)
		b.Size = Vector3.new(0.12, 0.12, math.max(0.05, (e - a0).Magnitude))
		b.CFrame = CFrame.lookAt((a0 + e) / 2, e)
		b.Transparency = k > 0 and 0.1 or 1
	end
	local m = math.clamp((u - 0.7) / 0.25, 0, 1) -- the meteor
	local from, to = ctx.NEST + Vector3.new(-9, 9, 9), ctx.NEST + Vector3.new(6, 2.5, 6)
	st.v_meteor.CFrame = CFrame.lookAt(from:Lerp(to, m), to)
	st.v_meteor.Transparency = (m > 0 and m < 1) and 0 or 1
end
function SET.Goldbristle(ctx, u) -- "Quills flare": nine amber quills fan out behind the egg and snap wide on a Back overshoot
	local st = ctx.state
	if not st.v_quills then
		st.v_quills = {}
		for i = 1, 9 do st.v_quills[i] = ctx.part(ctx.world, Vector3.new(0.35, 5.5, 0.35), CFrame.new(), i % 2 == 0 and Color3.fromRGB(255, 196, 80) or Color3.fromRGB(255, 150, 50), { Material = Enum.Material.Neon }) end
		pcall(function() require(script.Parent.Cine).mark("goldbristleFan") end)
	end
	local open = math.clamp(u / 0.55, 0, 1)
	local snap = u < 0.6 and 0 or (1 + 2.2 * (math.clamp((u - 0.6) / 0.25, 0, 1) - 1) ^ 3 + 1.2 * (math.clamp((u - 0.6) / 0.25, 0, 1) - 1) ^ 2) -- Back out
	for i, q in st.v_quills do
		local a = (i - 5) * (0.12 + 0.1 * open + 0.06 * snap)
		q.CFrame = CFrame.new(ctx.NEST + Vector3.new(0, 1.2, 5.5)) * CFrame.Angles(0, 0, a) * CFrame.new(0, 2.75 * (0.4 + 0.6 * open), 0)
	end
end
function SET.Glimwisp(ctx, u) -- "Lanterns gather": eight seafoam lanterns rise on spirals round the egg, then drift in to it
	local st = ctx.state
	if not st.v_lanterns then
		st.v_lanterns = {}
		for i = 1, 8 do
			local l = ctx.part(ctx.world, Vector3.new(0.9, 1.2, 0.9), CFrame.new(), Color3.fromRGB(140, 255, 220), { Material = Enum.Material.Neon, Transparency = 0.1 }) -- glass read as nothing on the dark set (p3a sheet)
			ctx.light(l, Color3.fromRGB(140, 255, 220), 8, 1.2)
			st.v_lanterns[i] = l
		end
		pcall(function() require(script.Parent.Cine).mark("glimwispLanterns") end)
	end
	local gather = math.clamp((u - 0.65) / 0.3, 0, 1)
	for i, l in st.v_lanterns do
		local a = i * (math.pi * 2 / 8) + u * 2.6
		local r = (3.6 + math.sin(u * 6 + i) * 0.3) * (1 - 0.75 * gather)
		local y = 0.5 + math.clamp(u / 0.6, 0, 1) * (3 + (i % 3) * 0.6) * (1 - 0.4 * gather)
		l.CFrame = CFrame.new(ctx.NEST + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)) * CFrame.Angles(0, a, math.sin(u * 8 + i) * 0.2)
	end
end
function M.vignettes(byName, names)
	for _, name in names do
		local sig = byName[name]
		if sig and not sig.cine then
			sig.cine = true
			local step, burst = sig.step, sig.burst
			sig.step = function(ctx, u, dt)
				local p, l, f = step(ctx, u, dt)
				if SET[name] then SET[name](ctx, u) end
				if p and l then -- an orbital arc round the look point (+-14 degrees) with a small crane rise
					local arm = p - l
					local a = (u - 0.5) * 0.5
					p = l + CFrame.Angles(0, a, 0):VectorToWorldSpace(arm) + Vector3.new(0, math.sin(u * math.pi) * 0.8, 0)
				end
				return p, l, f
			end
			sig.burst = function(ctx)
				Cine.mark("vignetteBurst:" .. name)
				if burst then burst(ctx) end
				local st = ctx.state
				st.v_impact = ctx.part(ctx.world, Vector3.new(0.12, 1, 1), CFrame.new(ctx.NEST + Vector3.new(0, 2, -1)) * CFrame.Angles(0, math.pi / 2, 0), WHITE, { Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder, Transparency = 0.6 }) -- 0.35 and 15 studs whited out pale pets (Shinemane, Gemini p5)
				st.v_impactL = ctx.light(st.v_impact, WHITE, 18, 1.8) -- 0.1 and 5 whited out the whole frame for two beats (Gemini p3a); the impact still reads
				st.v_impactT = os.clock()
			end
			local reveal = sig.reveal
			sig.reveal = function(ctx, s, dt)
				if reveal then reveal(ctx, s, dt) end
				local st = ctx.state
				if st.v_impact then
					local k = math.clamp(s / 0.35, 0, 1)
					st.v_impact.Size = Vector3.new(0.12, 1 + k * 9, 1 + k * 9)
					st.v_impact.Transparency = 0.6 + k * 0.4
					st.v_impactL.Brightness = math.max(0, 1.8 - s * 12)
					if k >= 1 then st.v_impact:Destroy() st.v_impact = nil end
				end
				if SET[name] then SET[name](ctx, 1) end
				if name == "Zharbird" and st.v_wings then for _, f in st.v_wings do f.p.Transparency = math.min(1, 0.15 + s * 0.5) end end
			end
		end
	end
end

return M
