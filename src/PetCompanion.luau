-- PetCompanion (ReplicatedStorage.Shared.PetCompanion), started by PixelClient. The crew pets as living company.
-- First built for the overnight directive of 2026-11-10 (the lead pet at the edge of the first-person view, a living radar);
-- grown in plan phase A, 2026-11-13 (vault: Briefs/Next Systems Plan (2026-11-13).md):
--   * FACES. Every pet, in town and in the caves, wears one of eight jelly faces on the front of its head (Config.PET_FACE):
--     calm, a blink now and then, sleepy after you stand still 8 s, greedy when it scents a rare deposit, scared near a
--     Gloomling, proud after a PERFECT strike, happy after an extraction, a hatch or the daily chest, hurt when you are hit or
--     grabbed, curious while it answers the whistle.
--   * THE CREW IN VIEW. In a cave, in first person, up to three crew pets trot at the left of the view (the lead in front and
--     largest), each with a small lantern on its collar. More than three stay behind you as before.
--   * THE WHISTLE (key X, or the wheel's CHEER slot, which reads WHISTLE in the caves). The lead pet runs to the nearest
--     deposit within Config.WHISTLE.reach studs and stands on it under a gold jelly mark for .show seconds; then .cool
--     seconds until the next. It only shows a place the player could find anyway: nothing is given, so it is client only.
--   * as before: it hops and chirps at a rare deposit within 30 studs (once each), its lantern flickers red near a Gloomling.
-- PixelClient's crew loop asks E.vmHook.petPose(i, pet, hrp, now, dt) for every pet; nil keeps the follow-behind place.
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local M = {}

function M.start(E)
	local plr, hook, sfx, C = E.plr, E.vmHook, E.sfx, E.C
	local WARM, RED = Color3.fromRGB(255, 196, 120), Color3.fromRGB(255, 84, 104)
	local GOLD, PINKJ, MINTJ = Color3.fromRGB(255, 205, 80), Color3.fromRGB(255, 120, 190), Color3.fromRGB(120, 235, 180)
	local JellyText = E.GLASS and require(script.Parent:WaitForChild("JellyText"))
	local FACE, W = C.PET_FACE, C.WHISTLE or { reach = 40, show = 8, cool = 30 }
	local recs = setmetatable({}, { __mode = "k" }) -- pet model -> its record (face, collar, mood mark)
	local chirped = setmetatable({}, { __mode = "k" }) -- deposits the pet has already pointed out
	local nextScan, rare, gloomNear, hopAt = 0, nil, false, -10
	local gleamAt, greetAt, greetKey, greetScan, stations, stationsN, stationsAt = -10, -10, nil, 0, nil, 0, 0 -- P2.4 pet traits: Pixiu's gleam, the greeting at Camp 1 and the town stations
	local function job() return E.cave and E.cave.job end
	plr:GetAttributeChangedSignal("PetHop"):Connect(function() if plr:GetAttribute("PetHop") then hopAt = os.clock() end end) -- the title's PLAY: the pets hop with the miner
	-- where each of the first three pets keeps to in the first-person view (camera space), and its size
	local SLOT = {
		{ off = Vector3.new(-9.0, -1.0, -13.8), scale = 1.6, maxExt = 3.8 }, -- further out and lower: at -7.4/-10 it filled a third of the left view (Gemini full1119p)
		{ off = Vector3.new(-10.6, -1.0, -14.5), scale = 1.25, maxExt = 3.0 },
		{ off = Vector3.new(-5.0, -1.1, -15.5), scale = 1.25, maxExt = 3.0 }, -- maxExt: the largest side in studs at view size (directive v14: tall pets walled off the left view)
	}

	-- moments the whole crew feels for a few seconds
	local moment, momentUntil = nil, 0
	local function feel(name, secs)
		moment, momentUntil = name, os.clock() + secs
	end
	local lastHp = plr:GetAttribute("HP")
	plr:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = plr:GetAttribute("HP")
		if lastHp and hp and hp < lastHp then feel("hurt", 2.5) end
		lastHp = hp
	end)
	if E.R and E.R:FindFirstChild("Fx") then
		E.R.Fx.OnClientEvent:Connect(function(kind, _, b, n)
			if kind == "mgEnd" and (tonumber(n) or 0) > 0 and job() and job().gleam then gleamAt = os.clock() plr:SetAttribute("PetTrait", "gleam") end
			if kind == "mgStrike" and b == true then feel("proud", 2.2)
			elseif kind == "mgEnd" or kind == "hatch" or kind == "dailyChest" or kind == "sold" then feel("happy", 3)
			elseif kind == "grabbed" or kind == "caught" then feel("hurt", 2.5) end
		end)
	end
	local stillSince, lastPos = os.clock(), nil

	local function rec(model)
		local d = recs[model]
		if d then return d end
		d = { face = "", seed = math.random() * 4 }
		recs[model] = d
		local head = FACE and not model:GetAttribute("Voxel") and model:FindFirstChild("Head") -- voxel pets have their own eyes and blink (Shared.PetVoxels)
		if head then
			for _, p in model:GetChildren() do -- the two block eyes make way for the face
				if p.Name == "Eye" then p.Transparency = 1 end
			end
			local sg = Instance.new("SurfaceGui")
			sg.Name, sg.Face, sg.LightInfluence, sg.Brightness = "Face", Enum.NormalId.Front, 0.25, 1.3
			sg.SizingMode, sg.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(230, 200)
			sg.Parent = head
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency, img.ScaleType = 1, Enum.ScaleType.Fit
			img.Size, img.Position, img.AnchorPoint = UDim2.fromScale(1.22, 1.22), UDim2.fromScale(0.5, 0.52), Vector2.new(0.5, 0.5)
			img.Image = FACE.calm
			img.Parent = sg
			local sc = Instance.new("UIScale")
			sc.Parent = img
			d.img, d.sc, d.face = img, sc, "calm"
		end
		return d
	end
	local function show(d, name, snap)
		if not d.img or d.face == name then return end
		d.face = name
		d.img.Image = FACE[name] or FACE.calm
		if not snap then -- a new feeling lands with a small pop; a blink does not
			d.sc.Scale = 1.3
			TweenService:Create(d.sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end

	local function setFade(pet, d, v) -- pet.fade is PixelClient's own copy: kept in step so its town fade starts from the truth
		d.fade, pet.fade = v, v
		for _, q in pet.model:GetDescendants() do if q:IsA("BasePart") then q.LocalTransparencyModifier = v end end
	end
	local function dress(model, d, lead) -- the collar lantern: a dark band under the head and a small glowing bead
		local root = model.PrimaryPart
		local function cube(size, off, color, neon)
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Size, p.Color, p.Material = size, color, neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
			p.CFrame = root.CFrame * CFrame.new(off)
			p.Name = "Collar"
			p.Parent = model
			return p
		end
		cube(Vector3.new(1.56, 0.16, 1.36), Vector3.new(0, 0.5, -0.05), Color3.fromRGB(58, 46, 70))
		cube(Vector3.new(0.3, 0.36, 0.3), Vector3.new(0, 0.3, -0.8), Color3.fromRGB(70, 60, 66))
		local bead = cube(Vector3.new(0.3, 0.34, 0.3), Vector3.new(0, 0.3, -1.03), WARM, true)
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color, light.Shadows = lead and 12 or 6, 0.3, WARM, false
		light.Parent = bead
		for _, p in model:GetDescendants() do -- the pet's own back glow is 1.2: this close to the camera it burned out
			if p:IsA("PointLight") and p ~= light then p.Enabled = false end -- off (was 0.25): with the collar light a white pet burned to a white blob at the edge of the view (Orchestrator rounds 2-3, zipline)
			if p:IsA("BasePart") and p.Material == Enum.Material.Neon and p ~= bead then p.Color = p.Color:Lerp(Color3.new(0, 0, 0), 0.6) end -- so did its neon back (0.45 still burned white in first person, directive v14)
		end
		d.bead, d.light = bead, light
		if lead then -- a faint trail of sparkles at its feet: its power shows in the dark (Gemini full1119p)
			local foot = Instance.new("Attachment")
			foot.Name, foot.Position = "PowerFeet", Vector3.new(0, -0.2, 0)
			foot.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Name, e.Rate, e.Lifetime, e.Speed = "PowerSparkle", 3, NumberRange.new(0.6, 1), NumberRange.new(0.3, 0.8)
			e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(WARM, Color3.fromRGB(255, 240, 200)), 0.8, 0
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) })
			e.SpreadAngle, e.Acceleration, e.EmissionDirection = Vector2.new(60, 60), Vector3.new(0, 0.8, 0), Enum.NormalId.Top
			e.Parent = foot
		end
		if lead and JellyText then -- a mood mark over the lead's head
			local bb = Instance.new("BillboardGui")
			bb.Name, bb.Size, bb.StudsOffsetWorldSpace, bb.LightInfluence, bb.AlwaysOnTop, bb.MaxDistance = "Mood", UDim2.fromScale(2.4, 1.5), Vector3.new(0, 2.5, 0), 0, false, 80
			bb.Adornee, bb.Enabled = root, false
			bb.Parent = model
			local holder = Instance.new("Frame")
			holder.Size, holder.BackgroundTransparency = UDim2.fromScale(1, 1), 1
			holder.Parent = bb
			d.mood = { bb = bb, text = JellyText.new(holder, "!", { color = GOLD, glow = true }), state = "" }
		end
	end

	-- the whistle
	local whistle = { at = -1000, untilT = 0, dep = nil, mark = nil }
	local hasPet = false
	local function whistleWhy()
		if plr:GetAttribute("InCave") ~= true then return "Caves only" end
		if not hasPet then return "No pet yet" end
		local left = W.cool - (os.clock() - whistle.at)
		if left > 0 then return "Ready in " .. math.ceil(left) .. " s" end
		return nil
	end
	hook.whistleWhy = whistleWhy
	hook.whistle = function()
		if whistleWhy() or (E.isBusy and E.isBusy()) then
			pcall(sfx, "error", 1)
			return false
		end
		local h = E.hrp()
		local deps = workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild("Deposits")
		local best, bd
		for _, dep in h and deps and deps:GetChildren() or {} do
			local c = dep.PrimaryPart
			if c and c.Transparency < 1 then -- an extracted deposit hides until it grows back
				local m = (c.Position - h.Position).Magnitude
				if m <= W.reach and (not bd or m < bd) then best, bd = dep, m end
			end
		end
		whistle.at = os.clock()
		pcall(sfx, "sparkle", 2.2)
		task.delay(0.1, function() pcall(sfx, "sparkle", 2.6) end)
		if not best then -- it looked and found nothing: a short cooldown only
			whistle.at = os.clock() - W.cool + 5
			feel("sleepy", 2)
			if E.toast then E.toast("NO ORE NEAR", MINTJ) end
			return false
		end
		if whistle.mark then whistle.mark:Destroy() end
		whistle.dep, whistle.untilT = best, os.clock() + W.show
		feel("curious", W.show)
		local core = best.PrimaryPart
		local bb = Instance.new("BillboardGui")
		bb.Name, bb.Size, bb.StudsOffsetWorldSpace, bb.LightInfluence, bb.AlwaysOnTop, bb.MaxDistance = "WhistleMark", UDim2.fromScale(5, 1.8), Vector3.new(0, 5.2, 0), 0, false, 120
		bb.Adornee = core
		bb.Parent = plr:WaitForChild("PlayerGui")
		local holder = Instance.new("Frame")
		holder.Size, holder.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		holder.Parent = bb
		if JellyText then JellyText.new(holder, "HERE!", { color = GOLD, glow = true, pop = true }) end
		local glow = Instance.new("PointLight")
		glow.Name, glow.Color, glow.Range, glow.Brightness, glow.Shadows = "WhistleGlow", GOLD, 14, 1.4, false
		glow.Parent = core
		whistle.mark = bb
		task.delay(W.show, function()
			bb:Destroy()
			glow:Destroy()
			if whistle.mark == bb then whistle.mark, whistle.dep = nil, nil end
		end)
		return true
	end
	UIS.InputBegan:Connect(function(io, gp)
		if not gp and io.KeyCode == Enum.KeyCode.X then hook.whistle() end
	end)

	local petRp = RaycastParams.new()
	petRp.FilterType = Enum.RaycastFilterType.Exclude
	local clrOp = OverlapParams.new()
	clrOp.FilterType = Enum.RaycastFilterType.Exclude
	local function clearAt(p, r) -- a flat box the pet's width and half its height: the floor under it never counts as rock
		for _, q in workspace:GetPartBoundsInBox(CFrame.new(p), Vector3.new(r * 2, r * 1.1, r * 2), clrOp) do
			if q.CanCollide and q.Transparency < 1 then return false end
		end
		return true
	end
	local chimes, chimeAt, nearChime, chimesAt = nil, 0, false, 0 -- the Clay Caves' chime crystals: pets keep back while you play them (Orchestrator 2026-11-23: a pet stood on the puzzle)
	local function chimeNear(h, now)
		if now - chimeAt < 0.5 then return nearChime end
		chimeAt = now
		if not chimes or (#chimes < 3 and now - (chimesAt or 0) > 5) then -- rebuilt until all three have replicated (Codex)
			chimesAt = now
			local clay = workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild("Clay")
			if not clay then return false end
			chimes = {}
			for _, p in clay:GetDescendants() do if p:IsA("BasePart") and p:GetAttribute("ChimeCrystal") then table.insert(chimes, p) end end
		end
		nearChime = false
		for _, p in chimes do if p.Parent and (p.Position - h.Position).Magnitude < 14 then nearChime = true break end end
		return nearChime
	end
	hook.petPose = function(i, pet, h, now, dt)
		local d = rec(pet.model)
		if i == 1 and now >= greetScan then -- P2.4: the lead greets you once at Camp 1 and at each town station
			greetScan = now + 0.5
			local key = nil
			if plr:GetAttribute("InCave") == true then key = C.campAt and C.campAt(h.Position) and "camp" or nil
			else
				local hub = workspace:FindFirstChild("Hub")
				if hub and (stationsN or 0) < 6 and now >= (stationsAt or 0) then -- the town builds after Play starts: look again every 3 s until the stations are up
					stations, stationsN, stationsAt = {}, 0, now + 3
					for _, s in { "SellStall", "Forge", "Refinery", "Incubator", "TrophyHouse", "NoticeBoard", "Campfire" } do
						local m = hub:FindFirstChild(s)
						if m and m:IsA("Model") then stations[s], stationsN = m:GetBoundingBox().Position, stationsN + 1 end
					end
				end
				for s, at in stations or {} do
					local m = (Vector3.new(at.X, h.Position.Y, at.Z) - h.Position).Magnitude
					if m < 16 or (s == greetKey and m < 26) then key = s break end
				end
			end
			if key and key ~= greetKey and now - greetAt > 6 and not (E.isBusy and E.isBusy()) then
				greetAt = now
				feel("happy", 2.4)
				pcall(sfx, "sparkle", 2.2)
				plr:SetAttribute("PetTrait", "greet:" .. key)
				greetKey = key
			elseif not key and now - greetAt > 6 then greetKey = nil end -- a greeting held back by a busy screen (a hatch show, a ride) still comes once it ends
		end
		if i == 1 then
			hasPet = true
			if lastPos and (h.Position - lastPos).Magnitude > 0.05 then stillSince = now end
			lastPos = h.Position
		end
		local inCave = plr:GetAttribute("InCave") == true
		local cam = workspace.CurrentCamera
		local view = inCave and i <= #SLOT and plr.CameraMode == Enum.CameraMode.LockFirstPerson and cam.CameraType ~= Enum.CameraType.Scriptable
		-- the face
		local want = "calm"
		if now < momentUntil then want = moment
		elseif inCave and gloomNear then want = "scared"
		elseif inCave and rare and now - hopAt < 3 then want = "greedy"
		elseif now - stillSince > 8 then want = "sleepy" end
		local blink = want == "calm" and (now + d.seed) % 4.2 < 0.13
		show(d, blink and "sleepy" or want, blink or d.face == "sleepy" and want == "calm")
		if not view then
			if d.mood and d.mood.state ~= "" then d.mood.state, d.mood.bb.Enabled = "", false end -- v16.1 (audit 10:10): a cave mood mark left on followed the pet up into town
			if (d.fade or 0) > 0 then setFade(pet, d, 0) end
			if d.big then -- back in town, or a ride owns the view: its own size again
				d.big = false
				pet.model:ScaleTo(d.scale0)
			end
			local g = now - greetAt - (i - 1) * 0.12
			if not inCave and g > 0 and g < 1.1 and pet.pos and now >= (plr:GetAttribute("HidePetsUntil") or 0) then -- town greeting: it turns to you and hops twice
				local b = math.abs(math.sin(g / 1.1 * math.pi * 2)) * 1.2 * (1 - g / 1.1)
				local to = Vector3.new(h.Position.X, pet.pos.Y, h.Position.Z)
				if (to - pet.pos).Magnitude > 0.5 then return CFrame.lookAt(pet.pos + Vector3.new(0, b, 0), to + Vector3.new(0, b, 0)) end
			end
			return nil
		end
		local slot = SLOT[i]
		if not d.bead then dress(pet.model, d, i == 1) end
		if not d.big then -- big enough to read at the edge of the view
			d.big, d.scale0 = true, d.scale0 or pet.model:GetScale()
			local ext = pet.model:GetExtentsSize() / pet.model:GetScale() -- the pet's own size at scale 1
			pet.model:ScaleTo(math.min(slot.scale, 1.25, slot.maxExt / math.max(ext.X, ext.Y, ext.Z, 0.1))) -- the slot size is absolute: the town crew is scaled up (C.PET_SCALE) and that must not carry into the view; tall pets shrink to the same budget
		end
		if i == 1 and now >= nextScan then -- twice a second: the nearest rare deposit and any Gloomling close by
			nextScan = now + 0.5
			rare, gloomNear = nil, false
			local best = job() and job().sniff or 30 -- Ouro scents rare veins from further off (P2.4)
			local deps = workspace:FindFirstChild("Caves") and workspace.Caves:FindFirstChild("Deposits")
			for _, dep in deps and deps:GetChildren() or {} do
				local c = dep.PrimaryPart
				if c and dep:GetAttribute("Ore") == 3 and c.Transparency < 1 then
					local m = (c.Position - h.Position).Magnitude
					if m < best then best, rare = m, dep end
				end
			end
			local gl = workspace:FindFirstChild("Gloom")
			for _, g in gl and gl:GetChildren() or {} do
				if g:IsA("BasePart") and (g.Position - h.Position).Magnitude < 25 then gloomNear = true end
			end
			if rare and not gloomNear and not chirped[rare] then
				chirped[rare] = true
				hopAt = now
				sfx("sparkle", 1.6)
				task.delay(0.12, function() sfx("sparkle", 1.9) end)
				if best > 30 and rare.PrimaryPart then -- the sniff: a gold outline breathes once round the vein it found
					local hl = Instance.new("Highlight")
					hl.Name, hl.FillTransparency, hl.OutlineColor, hl.OutlineTransparency, hl.DepthMode = "PetSniff", 1, GOLD, 0.15, Enum.HighlightDepthMode.AlwaysOnTop
					hl.Adornee, hl.Parent = rare, rare
					TweenService:Create(hl, TweenInfo.new(2.4, Enum.EasingStyle.Sine), { OutlineTransparency = 1 }):Play()
					task.delay(2.5, function() hl:Destroy() end)
					plr:SetAttribute("PetTrait", "sniff")
				end
			end
		end
		local hop = math.clamp((now - math.max(hopAt, greetAt, gleamAt) - (i - 1) * 0.12) / 0.9, 0, 1) -- the others hop a beat after the lead; a greeting or a gleam hops too
		if i == 1 and gleamAt > (d.gleamed or -10) and now - gleamAt < 1 then -- Pixiu's gleam: gold glints burst off the lead as the haul lands
			d.gleamed = gleamAt
			if not d.gleam then
				local e = Instance.new("ParticleEmitter")
				e.Name, e.Rate, e.Lifetime, e.Speed, e.Texture = "Gleam", 0, NumberRange.new(0.5, 0.8), NumberRange.new(4, 7), (C.UI_BRASS and C.UI_BRASS.glint) or ""
				e.Color, e.LightEmission, e.LightInfluence, e.SpreadAngle = ColorSequence.new(GOLD, Color3.fromRGB(255, 244, 200)), 1, 0, Vector2.new(180, 180)
				e.Size, e.Acceleration = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) }), Vector3.new(0, -8, 0)
				e.Parent = d.bead
				d.gleam = e
			end
			d.gleam:Emit(16)
			pcall(sfx, "sparkle", 2.4)
		end
		local bounce = (hop > 0 and hop < 1) and math.abs(math.sin(hop * math.pi * 3)) * 0.9 * (1 - hop) or 0
		local moving = h.AssemblyLinearVelocity.Magnitude > 2
		local bob = moving and math.abs(math.sin(now * 9 + i * 1.7)) * 0.35 or math.sin(now * 2.2 + i) * 0.12 -- it bounds when you walk, floats when you stand
		local goal = cam.CFrame:PointToWorldSpace(gloomNear and slot.off + Vector3.new(0, -1, 0) or slot.off + Vector3.new(0, bob + bounce, 0))
		local quiet = (E.cave and E.cave.mgBusy) or chimeNear(h, now)
		if quiet then -- directive v13 (Gemini full1121a: a glowing pet crowded the strike dial): while you mine, the pets
			-- wait a few steps behind you, out of the view, and trot back when the minigame ends
			local back = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
			back = back.Magnitude > 0.1 and back.Unit or Vector3.zAxis
			goal = h.Position - back * (6 + i * 1.5) + cam.CFrame.RightVector * ((i - 2) * 2.5) + Vector3.new(0, 0.5, 0)
		end
		local spk = i == 1 and pet.model:FindFirstChild("PowerSparkle", true)
		if spk then spk.Enabled = not (E.cave and E.cave.mgBusy) end -- directive v14 (tour grade: sparkles drifted over the strike zone)
		local called = i == 1 and whistle.dep and now < whistle.untilT and whistle.dep.PrimaryPart
		if called then goal = called.Position + Vector3.new(0, 2.6 + math.abs(math.sin(now * 7)) * 0.5, 0) end -- answering the whistle: it stands on the deposit and hops
		if not called and not quiet then -- keep it out of the rock: a wall between the eye and its place pulls it in front of the wall (Gemini full1119p: it walked through a clay pillar)
			petRp.FilterDescendantsInstances = { plr.Character, pet.model, workspace.CurrentCamera }
			local from = cam.CFrame.Position
			local hit = workspace:Raycast(from, goal - from, petRp)
			if hit and hit.Distance > 7 then goal = hit.Position - (goal - from).Unit * math.max(1.6, slot.maxExt * 0.9) end -- half its size off the wall: 1.6 left a big pet half inside a clay pillar -- a wall close to the eye (a stall beside you) would pull it onto the lens: then it keeps its place
			if now >= (d.clearAt or 0) then -- v15: a body-sized flat box round its spot, 4x a second; if rock is in it, the nearest open spot on a ring round it that the eye can see (Orchestrator final grade: a pet half inside a Clay pillar, view 10)
				d.clearAt = now + 0.25
				clrOp.FilterDescendantsInstances = { plr.Character, pet.model, cam }
				local r = slot.maxExt * 0.55
				d.shift = nil
				if not clearAt(goal, r) then
					local best, bestD
					for ring = 1, 3 do
						for a = 0, 7 do
							local c = goal + Vector3.new(math.cos(a * math.pi / 4), 0, math.sin(a * math.pi / 4)) * (r * 0.9 * ring)
							local m = (c - goal).Magnitude
							if (not bestD or m < bestD) and clearAt(c, r) and not workspace:Raycast(from, c - from, petRp) then best, bestD = c, m end
						end
						if best then break end
					end
					d.shift = best and best - goal or false
				end
			end
			if d.shift then goal += d.shift end
			if d.shift == false then -- no open spot near its slot, so it trots a step behind you instead (Orchestrator round 2: a pet half inside a Clay column)
				local back = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
				back = back.Magnitude > 0.1 and back.Unit or Vector3.zAxis
				goal = h.Position - back * (4 + i * 1.5) + Vector3.new(0, 0.5, 0)
				local behind = workspace:Raycast(h.Position, goal - h.Position, petRp)
				if behind then goal = behind.Position - (goal - h.Position).Unit * math.max(1.6, slot.maxExt * 0.65) end -- rock behind too: the open side of that wall (Codex)
			end
		end
		pet.pos = pet.pos:Lerp(goal, 1 - math.exp(-dt * (called and 4 or (gloomNear and 12 or 7))))
		local face = called and cam.CFrame.Position or (rare and not gloomNear and rare.PrimaryPart.Position) or pet.pos + cam.CFrame.LookVector * (moving and 3 or -4) + cam.CFrame.RightVector * 8 -- walking: it trots ahead, half turned; standing: it turns its face to you
		local flat = Vector3.new(face.X, pet.pos.Y, face.Z)
		local shiver = gloomNear and Vector3.new(math.noise(now * 22, i) * 0.08, 0, math.noise(now * 22, i + 4) * 0.08) or Vector3.zero
		local aim = CFrame.lookAt(pet.pos + shiver, flat + shiver) * CFrame.Angles(gloomNear and 0.35 or -bounce * 0.3, 0, 0)
		d.rot = d.rot and d.rot:Lerp(aim.Rotation, 1 - math.exp(-dt * 6)) or aim.Rotation -- it turns its body, it does not snap
		local cf = CFrame.new(aim.Position) * d.rot
		local c = gloomNear and RED:Lerp(WARM, math.noise(now * 14, 5 + i) * 0.5 + 0.5) or WARM
		d.bead.Color, d.light.Color = c, c
		local glow = i == 1 and job() and job().glow -- Glimwisp: the lead's collar lantern reaches 20 studs, not 12 (P2.4)
		d.light.Range = glow and 20 or (i == 1 and 12 or 6)
		d.light.Brightness = gloomNear and 0.2 + math.abs(math.noise(now * 18, 9 + i)) * 0.5 or (glow and 0.3 or (i == 1 and 0.22 or 0.16)) -- 0.22 (was 0.4): a white pet burned out; the lead still lights the tunnel round it (Gemini full1119p: "an inert block in the dark")
		if d.mood then
			local wantM = gloomNear and "scared" or ((rare and now - hopAt < 2.2) and "found" or (now - greetAt < 2 and "hi" or ""))
			if wantM ~= d.mood.state then
				d.mood.state = wantM
				d.mood.bb.Enabled = wantM ~= ""
				if wantM ~= "" then
					d.mood.text.tint(wantM == "scared" and PINKJ or GOLD)
					d.mood.text.set(wantM == "scared" and "!!" or (wantM == "hi" and "HI!" or "!"))
					d.mood.text.pop(0.05)
				end
			end
		end
		local fade = math.clamp((7.5 - (cam.CFrame.Position - pet.pos).Magnitude) / 3.5, 0, 0.85) -- a pet pulled close by a wall ghosts out from 7.5 studs (tour 3: the lead pet filled the left of most cave frames; round 2: a white blob on the zipline)
		if math.abs(fade - (d.fade or 0)) > 0.02 then setFade(pet, d, fade) end
		return cf
	end
end

return M
