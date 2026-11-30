-- CharRigs (ReplicatedStorage.Shared.CharRigs), started by Shared.BossClient (2026-11-28): the v17 voxel NPC characters
-- (design3d/chars/npcs_vox.py; uploads and rig data in Shared.CharRigData; ServerScriptService.CharRigLoader loads the meshes into
-- ReplicatedStorage.CharMeshes) stand in for the old part-built placeholders. A placeholder stays where it is, so its
-- ProximityPrompts, speech anchors (WickHead, SmudgeHead, MossHead, KeeperHead, Body) and boss hooks (WardenEye, Knot1..3,
-- Cracks, openDoor) keep working; it only hides for this player (LocalTransparencyModifier). The voxel rig stands on its feet,
-- scaled to its height, facing where its eyes looked, follows it when it moves (a boss's slam and slump), lives through
-- Shared.PetVoxels' rig motion (breathing, weight shifts, a look round), turns its head to a player close by, and plays acts on
-- the boss events (BossClient calls M.act). GloomClient builds the Gloomling and Clayling through M.make / M.animate / M.play.
local M = {}
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local PV = require(script.Parent:WaitForChild("PetVoxels"))
local CHAR = PV.CHAR or {}
local ROOT_Y = 0.92 -- PetVoxels: a rig's pivot sits this far above its feet at scale 1

local MODELS = { Bolt = "Bolt", Maribel = "Maribel", Pip = "Pip", Juniper = "Juniper", Tock = "Tock", Warden = "RootWarden", KilnGolem = "KilnGolem" }
local NAMED = { MossLegs = "Moss", MossBody = "Moss", MossScarf = "Moss", MossHead = "Moss", MossHelmet = "Moss", MossLamp = "Moss", MossEye = "Moss", MossSatchel = "Moss",
	Keeper = "KilnKeeper", KeeperApron = "KilnKeeper", KeeperEye = "KilnKeeper", KeeperHat = "KilnKeeper", KeeperHead = "KilnKeeper", KeeperPaw = "KilnKeeper", KeeperSnout = "KilnKeeper" }
local KEEP = { Quest = true, Knot1 = true, Knot2 = true, Knot3 = true, Cracks = true } -- parts of a placeholder model that stay visible
local BOSS = { RootWarden = true, KilnGolem = true }
local SIZE = { RootWarden = 1.15, KilnGolem = 0.95 } -- the Warden stands a little taller than its old block body; the Golem's raised arms span its corridor (Gemini, show1128c: they clipped the walls at 1.1)
M.BOSSNAME = { "RootWarden", "KilnGolem" } -- BossClient's boss numbers
-- the Warden's eyes as Neon slits riding its head bone: in the cave its baked eye colours read black (still wardeneyes 2026-11-28).
-- dx: half the gap between the eyes, dz: how far before the "eyes" anchor (studs at scale 1, the meshes' +Z front)
local EYES = { RootWarden = { dx = 0.7, dz = 0.3, size = Vector3.new(0.8, 0.34, 0.16), awake = Color3.fromRGB(120, 255, 240), asleep = Color3.fromRGB(24, 90, 96) } }

local groups = {} -- placeholder key (its Model, or the folder holding a camp NPC's loose parts) -> one mount
local vis

local function charOf(p) -- the character a placeholder part belongs to, and the key of its placeholder
	if not p:IsA("BasePart") then return nil end
	local caves = p:FindFirstAncestor("Caves")
	local a = p.Parent
	while a and a ~= workspace do
		if KEEP[a.Name] then return nil end
		if a:IsA("Model") and MODELS[a.Name] and (caves or a:FindFirstAncestor("Hub")) then return MODELS[a.Name], a end
		a = a.Parent
	end
	if not caves then return nil end
	local n = p.Name
	if NAMED[n] then return NAMED[n], p.Parent end
	if string.sub(n, 1, 4) == "Wick" then return "Wick", p.Parent end
	if string.sub(n, 1, 6) == "Smudge" then return "Smudge", p.Parent end
	return nil
end

local function add(p)
	local char, key = charOf(p)
	if not char or not CHAR[char] then return end
	local k = tostring(char) .. "|" .. key:GetFullName()
	local g = groups[k]
	if not g then
		g = { char = char, key = key, parts = {} }
		groups[k] = g
	end
	g.parts[p] = true
	g.t, g.dirty = os.clock(), true
end

local function hide(g, on)
	for p in g.parts do
		if p.Parent then
			p.LocalTransparencyModifier = on and 1 or 0
			for _, d in p:GetChildren() do
				if d:IsA("Decal") then d.LocalTransparencyModifier = on and 1 or 0 elseif d:IsA("SurfaceGui") then d.Enabled = not on end
			end
		end
	end
end

local function headSet(r) -- the bones that turn with the head (the head, its jaw, lid and ears)
	local set = {}
	for part in r.par do
		local a = part
		while a do
			if a == "Head" then set[part] = true break end
			a = r.par[a]
		end
	end
	return set
end

local function mount(g)
	g.dirty = false
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local eyes, ne, anchor, big = Vector3.zero, 0, nil, -1
	for p in g.parts do
		if p.Parent and p:IsDescendantOf(workspace) then
			local h = p.Size / 2
			lo, hi = lo:Min(p.Position - h), hi:Max(p.Position + h)
			if string.find(p.Name, "Eye") then eyes += p.Position ne += 1 end
			local v = p.Size.X * p.Size.Y * p.Size.Z
			if v > big then anchor, big = p, v end
		else
			g.parts[p] = nil
		end
	end
	if g.rig then g.rig:Destroy() g.rig = nil end
	if not anchor then return end
	local c = (lo + hi) / 2
	local front = ne > 0 and (eyes / ne - c) * Vector3.new(1, 0, 1) or Vector3.zero
	if front.Magnitude < 0.05 then front = anchor.CFrame.LookVector * Vector3.new(1, 0, 1) end
	local feet = Vector3.new(c.X, lo.Y, c.Z)
	local ground = CFrame.lookAt(feet, feet + front.Unit)
	local rig = PV.build(g.char)
	if not rig then g.dirty = true return end -- the meshes have not arrived yet: try again
	rig:SetAttribute("Voxel", nil) -- "Voxel" marks crew pets (pet tests and PetCompanion count them)
	rig:SetAttribute("Npc", true)
	local d = CHAR[g.char]
	local s = math.clamp((hi.Y - lo.Y) / d.height * (SIZE[g.char] or 1), 0.3, 3)
	local ey, ea = EYES[g.char], d.anchors and d.anchors.eyes
	g.eyes = nil
	if ey and ea then -- made in the rig's rest frame (feet at the origin, looking -Z), so ScaleTo scales them with it
		g.eyes = {}
		for _, sx in { -1, 1 } do
			local e = Instance.new("Part")
			e.Name, e.Size, e.Material, e.Color = "EyeSlit", ey.size, Enum.Material.Neon, ey.asleep
			e.Anchored, e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow = true, false, false, false, false
			e.CFrame = CFrame.new(-(ea[2].X + sx * ey.dx), ea[2].Y, -(ea[2].Z + ey.dz))
			e.Parent = rig
			table.insert(g.eyes, e)
		end
	end
	rig:ScaleTo(s)
	vis = vis or workspace:FindFirstChild("CharRigsVis") or Instance.new("Folder")
	vis.Name, vis.Parent = "CharRigsVis", workspace
	rig:PivotTo(ground * CFrame.new(0, ROOT_Y * s, 0)) -- on its spot at once: a far rig is not moved each frame, and the town sits at the origin
	do -- a soft fill light in front of the chest: the slate Warden read as a black shape in the dark cave (still 2026-11-28)
		local h = d.height * s
		local at = Instance.new("Attachment")
		at.Name, at.Position = "CharFill", Vector3.new(0, h * 0.8 - ROOT_Y * s, -math.max(2.2, h * 0.55)) -- at face height (Gemini show1128e: Bolt and Maribel faces read muddy with it at the chest)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 236, 214), BOSS[g.char] and math.max(8, h * 0.9) or math.max(8, h * 1.6), BOSS[g.char] and 1.1 or 0.8, false -- 0.8: Tock read pitch black at the night campfire (show1128c)
		l.Parent = at
		at.Parent = rig.PrimaryPart
	end
	local ea = BOSS[g.char] and d.anchors and d.anchors.eyes
	if ea then -- the boss's eyes light its face: dim while it sleeps, bright once the fight wakes it (the old WardenEye parts are hidden)
		local at = Instance.new("Attachment")
		at.Name, at.Position = "EyeGlow", Vector3.new(-ea[2].X, ea[2].Y - ROOT_Y, -ea[2].Z - 0.6) * s
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = g.char == "KilnGolem" and Color3.fromRGB(255, 170, 70) or Color3.fromRGB(120, 255, 240), 10 * s, 0.4, false
		l.Parent = at
		at.Parent = rig.PrimaryPart
		g.eyeLight = l
		local back = Instance.new("Attachment") -- a light behind its shoulders on the cave wall, so the dark body keeps an outline from afar (Gemini show1128e)
		back.Name, back.Position = "BackLight", Vector3.new(0, d.height * s * 0.45 - ROOT_Y * s, d.size.Y * s * 0.6) -- size is width, depth, height (CharRigData)
		local bl = Instance.new("PointLight")
		bl.Color, bl.Range, bl.Brightness, bl.Shadows = g.char == "KilnGolem" and Color3.fromRGB(255, 140, 80) or Color3.fromRGB(90, 200, 220), d.height * s * 1.5, 0.9, false -- lower and wider: the legs merged with the floor (Gemini warden_ingame)
		bl.Parent = back
		back.Parent = rig.PrimaryPart
	end
	rig.Parent = vis
	g.rig, g.s, g.anchor, g.rel, g.yaw = rig, s, anchor, anchor.CFrame:ToObjectSpace(ground), 0
	local r = PV.rigs[rig]
	g.head = r and r.par and headSet(r) or {}
	g.sets = { armR = {}, armL = {}, tail = {} } -- 2026-11-28 emotions: the arm on the rig's +X side is its right (rigs look -Z)
	if r and r.par then
		for part in r.par do
			local a = part
			while a do
				if a == "Tail1" then g.sets.tail[part] = true break end
				if a == "ArmL1" or a == "ArmR1" then
					local pv = r.piv[a]
					g.sets[(pv and pv.X > 0) and "armR" or "armL"][part] = true
					break
				end
				a = r.par[a]
			end
		end
	end
	local fa = rig.PrimaryPart and rig.PrimaryPart:FindFirstChild("CharFill")
	g.fill = fa and fa:FindFirstChildOfClass("PointLight")
	g.fillC = g.fill and g.fill.Color
	if g.eyes and r then
		for _, pc in r.pieces do if pc.part == "Head" then g.eyeHost = pc.p break end end
		g.eyeOff = {}
		for i, e in g.eyes do g.eyeOff[i] = g.eyeHost and g.eyeHost.CFrame:ToObjectSpace(e.CFrame) end
	end
	hide(g, true)
end

local function turnHead(g, r, dt) -- the head turns to a player close by (bosses: only in a fight), then back
	local hrp = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local root = g.rig.PrimaryPart.CFrame
	local want = 0
	local reach = (BOSS[g.char] and 46 or 20) * math.max(g.s, 0.6)
	if g.lookAt then
		local rel = root:PointToObjectSpace(g.lookAt)
		want = math.clamp(math.atan2(-rel.X, -rel.Z), -0.9, 0.9)
	elseif hrp and (not BOSS[g.char] or Players.LocalPlayer:GetAttribute("BossFight")) then
		local rel = root:PointToObjectSpace(hrp.Position)
		if rel.Magnitude < reach then want = math.clamp(math.atan2(-rel.X, -rel.Z), -0.9, 0.9) end
	end
	g.yaw += (want - g.yaw) * math.min(1, dt * 3)
	if math.abs(g.yaw) < 0.003 or not r.piv.Head then return end
	local P = M.jointP(r, "Head", g.s) or (root * CFrame.new(0, -ROOT_Y * g.s, 0) * CFrame.new(r.piv.Head * g.s)).Position
	local turn = CFrame.new(P) * CFrame.Angles(0, g.yaw, 0) * CFrame.new(-P)
	for _, pc in r.pieces do
		if g.head[pc.part] then pc.p.CFrame = turn * pc.p.CFrame end
	end
end

function M.start()
	if M.started then return end
	M.started = true
	workspace.DescendantAdded:Connect(add)
	task.spawn(function() -- the placeholders already there
		for _, d in workspace:GetDescendants() do add(d) end
	end)
	task.spawn(function() -- mount a placeholder once its parts stop arriving; hide it again in case a fade showed it
		while true do
			task.wait(0.5)
			local now = os.clock()
			for k, g in groups do
				if g.anchor and not g.anchor:IsDescendantOf(workspace) then -- its placeholder is gone (a cave rebuilt): mount again
					g.dirty, g.anchor = true, nil
				end
				if g.dirty and now - g.t > 0.8 then mount(g) end
				if g.rig then hide(g, true) end
				if not next(g.parts) then
					if g.rig then g.rig:Destroy() end
					groups[k] = nil
				end
			end
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		local cam = workspace.CurrentCamera.CFrame.Position
		local fight = Players.LocalPlayer:GetAttribute("BossFight")
		for _, g in groups do
			local rig = g.rig
			if rig and g.anchor and g.anchor.Parent then
				local ground = g.anchor.CFrame * g.rel
				if (ground.Position - cam).Magnitude < 170 then
					rig:PivotTo(ground * CFrame.new(0, ROOT_Y * g.s, 0))
					local r = PV.rigs[rig]
					if r and BOSS[g.char] and not fight and not r.act then r.nextAct = now + 4 end -- an asleep boss only breathes
					if g.eyeLight then g.eyeLight.Brightness += ((fight and 2.2 or 0.4) - g.eyeLight.Brightness) * math.min(1, dt * 3) end
					PV.animate(rig, now, dt, false)
					if r then turnHead(g, r, dt) end
					if r and g.emo then M.emote(g, r, now) end
					if r and r.piv.Lid then -- the Kiln Golem's chimney lid tips open when the fight wakes it
						g.lid = (g.lid or 0) + ((fight and 0.55 or 0) - (g.lid or 0)) * math.min(1, dt * 2)
						if g.lid > 0.003 then
							local root = rig.PrimaryPart.CFrame
							local P = M.jointP(r, "Lid", g.s) or (root * CFrame.new(0, -ROOT_Y * g.s, 0) * CFrame.new(r.piv.Lid * g.s)).Position
							local turn = CFrame.new(P) * CFrame.fromAxisAngle(root.RightVector, g.lid) * CFrame.new(-P)
							for _, pc in r.pieces do if pc.part == "Lid" then pc.p.CFrame = turn * pc.p.CFrame end end
						end
					end
					if g.eyes and g.eyeHost then
						for i, e in g.eyes do
							if g.eyeOff[i] then e.CFrame = g.eyeHost.CFrame * g.eyeOff[i] end
							e.Color = fight and EYES[g.char].awake or EYES[g.char].asleep
						end
					end
					if BOSS[g.char] then -- the boss's knots (Perfect Strike targets) sit in the rig's sockets
						local feet = rig.PrimaryPart.CFrame * CFrame.new(0, -ROOT_Y * g.s, 0)
						local an = CHAR[g.char].anchors or {}
						for k = 1, 3 do
							local kn, a = g.key:FindFirstChild("Knot" .. k), an["Knot" .. k]
							if kn and a and kn:IsA("Model") then
								local at = feet * Vector3.new(-a[2].X * g.s, a[2].Y * g.s, -a[2].Z * g.s) -- PetVoxels' FLIP: the meshes look +Z, the rigs -Z
								kn:PivotTo(CFrame.new(at) * kn:GetPivot().Rotation)
							end
						end
					end
				end
			end
		end
	end)
end

-- a boss event (BossClient): its rig plays one of the PetVoxels acts (roar, rear, armflex, stomp, shake, look)
function M.jointP(r, bone, s) -- a bone's joint in the world as Shared.PetVoxels posed it this frame (rig.last), or nil
	local L, pv = r and r.last, r and r.piv[bone]
	if not (L and pv and L.xf[bone]) then return nil end
	return (L.base * L.xf[bone] * CFrame.new(pv * s)).Position
end
function M.act(char, act)
	for _, g in groups do
		if g.char == char and g.rig then M.play(g.rig, act) end
	end
end
function M.play(m, act)
	local r = m and PV.rigs[m]
	if r and act then r.act, r.actT, r.burst, r.hit = act, os.clock(), false, false end
end

-- a free-standing rig (GloomClient's Gloomling and Clayling): height in studs; nil while the meshes are loading
function M.make(char, height)
	local d = CHAR[char]
	local rig = d and PV.build(char)
	if rig then rig:SetAttribute("Voxel", nil) rig:SetAttribute("Npc", true) end
	local a = rig and rig.PrimaryPart and d.anchors and d.anchors.eyes
	if a then -- a glow on the face: the old sprites had neon eyes and the voxel one vanished in the dark (Gemini, show1128c)
		local at = Instance.new("Attachment")
		at.Name, at.Position = "EyeGlow", Vector3.new(-a[2].X, a[2].Y - ROOT_Y, -a[2].Z - 0.35)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = char == "Clayling" and Color3.fromRGB(122, 232, 200) or Color3.fromRGB(255, 160, 60), 7, 1.6, false
		l.Parent = at
		at.Parent = rig.PrimaryPart
	end
	if a and char == "Gloomling" then -- two Neon amber eyes riding the head: the old sprite's amber rings read down a dark corridor, the voxel face did not (Gemini, show1128 stills)
		local head = rig:FindFirstChild("Head")
		for _, sx in { -1, 1 } do
			local e = Instance.new("Part")
			e.Name, e.Size, e.Material, e.Color, e.Shape = "EyeAmber", Vector3.new(0.12, 0.5, 0.5), Enum.Material.Neon, Color3.fromRGB(255, 176, 84), Enum.PartType.Cylinder
			e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow, e.Massless, e.Anchored = false, false, false, false, true, head == nil
			e.CFrame = rig.PrimaryPart.CFrame * CFrame.new(-(a[2].X + sx * 0.42), a[2].Y - ROOT_Y, -(a[2].Z + 0.06)) * CFrame.Angles(0, math.rad(90), 0) -- a disc facing -Z
			if head then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = head, e, e
			end
			e.Parent = rig
		end
	end
	if rig then rig:ScaleTo(math.clamp(height / d.height, 0.2, 3)) end
	return rig
end
function M.animate(m, now, dt, moving) PV.animate(m, now, dt, moving) end

-- EMOTIONS (2026-11-28, vault Briefs/3D Visual Novel Dialogue and Emotions): M.setEmotion(char, name, duration, back) poses a mounted
-- NPC's bones over its idle motion, tints its face fill light and pops voxel comic cues (sparkles, a gold starburst, speed lines,
-- "!", a sweat drop, a blush swirl, "..." then "?"). duration: seconds, then it goes back to `back` (or neutral). Each pose is
-- { pitch, yaw, roll, lift } in degrees and studs, in the rig's own axes (it looks -Z): pitch + leans back / tips up, an arm's
-- roll + raises it outward. GuiService.ReducedMotionEnabled keeps the poses and drops the hops and shivers.
M.CHAR = CHAR
local calm = false
pcall(function() calm = game:GetService("GuiService").ReducedMotionEnabled end)
local function hop(t, f, a) return calm and 0 or math.abs(math.sin(t * f)) * a end
-- 2026-11-29 (vault Briefs/High-Craft Animations, Redo A): 2.5-3x bolder poses (the old proud was a 2 degree pitch nobody saw),
-- each entered on the 4-beat envelope env(t): an anticipation dip the other way (0-0.12 s), a Quint impulse to a 1.15 overshoot
-- (0.3 s), a short hold, then a settle to 1, with tails and arms lagging on their own sines as follow-through.
local function env(t)
	if calm then return math.clamp(t / 0.2, 0, 1) end
	if t < 0.12 then return -0.25 * math.sin(t / 0.12 * math.pi / 2) end
	if t < 0.3 then local u = (t - 0.12) / 0.18 return -0.25 + 1.4 * (1 - (1 - u) ^ 3) end
	if t < 0.38 then return 1.15 end
	local u = math.clamp((t - 0.38) / 0.35, 0, 1)
	return 1.15 - 0.15 * (1 - (1 - u) ^ 2)
end
local function lag(t, f, a, d) return calm and 0 or math.sin(t * f) * a * math.exp(-t * (d or 1.2)) end -- a decaying whip
local POSE = {
	neutral = function() return {} end,
	happy = function(t) return { body = { 0, 0, 0, t < 1.4 and hop(t, 7, 0.4) or 0 }, head = { 4, 0, 24 }, armL = { 20, 0, 55 }, armR = { 20, 0, 55 }, tail = { 0, calm and 0 or math.sin(t * 14) * 45, 0 } } end,
	proud = function(t) return { body = { 14, 0, 0, t < 0.7 and hop(t, 4.5, 0.25) or 0 }, head = { 12, 0, 0 }, armR = { 115 + (calm and 0 or (t > 0.5 and math.max(0, math.sin((t - 0.5) * 9)) * 22 or 0)), 0, 22 }, armL = { -15, 0, 38 }, tail = { 0, 30 + lag(t, 9, 20), 0 } } end,
	excited = function(t) local s = calm and 0 or math.sin(t * 14) * 30 return { body = { 6, 0, 0, t < 0.9 and hop(t, 7, 0.65) or 0 }, head = { 14, 0, 0 }, armL = { 65 + s, 0, 30 }, armR = { 65 - s, 0, 30 }, tail = { 0, calm and 0 or math.sin(t * 24) * 50, 0 } } end,
	surprised = function(t) return { body = { 18, 0, 0, (not calm and t < 0.32) and math.sin(t / 0.32 * math.pi) * 0.35 or 0 }, head = { 16, 0, lag(t, 22, 8, 3) }, armL = { 35, 0, 98 }, armR = { 35, 0, 98 }, tail = { 0, lag(t, 30, 40, 2.5), 0 } } end,
	worried = function(t) return { body = { -18, 0, calm and 0 or math.sin(t * 37.7) * 3, 0 }, head = { -14, calm and 0 or math.sin(t * 9) * 12, 0 }, armL = { 45, 0, -24 }, armR = { 45, 0, -24 }, tail = { 0, -24, 0 } } end,
	shy = function(t) return { body = { -4, 32, 0, 0 }, head = { -12, -18 + lag(t, 5, 6, 0.8), 10 }, armL = { 40, 0, -28 }, armR = { 40, 0, -28 }, tail = { 0, -20 + lag(t, 8, 15), 0 } } end,
	thinking = function(t) return { body = { 0, 0, calm and 0 or math.sin(t * 1.5) * 6, 0 }, head = { 4, 0, 22 }, armR = { 78 + (calm and 0 or math.max(0, math.sin(t * 6)) * 10), 0, -36 }, armL = { 10, 0, -20 } } end, -- 78 not 98: a held lantern no longer crosses the face (Moss, p0m)
}
M.EMOTIONS = { "neutral", "happy", "proud", "excited", "surprised", "worried", "shy", "thinking" }
local TINT = { happy = Color3.fromRGB(255, 214, 150), proud = Color3.fromRGB(255, 220, 140), excited = Color3.fromRGB(255, 226, 170), worried = Color3.fromRGB(190, 170, 255), shy = Color3.fromRGB(255, 180, 205), thinking = Color3.fromRGB(255, 232, 196), surprised = Color3.fromRGB(255, 250, 236) }
local CUE = { happy = { Color3.fromRGB(255, 170, 210), Color3.fromRGB(255, 232, 140), Color3.fromRGB(150, 240, 200) }, gold = Color3.fromRGB(255, 206, 84), teal = Color3.fromRGB(110, 220, 230), pink = Color3.fromRGB(255, 140, 186), white = Color3.fromRGB(245, 240, 255), star = { Color3.fromRGB(255, 190, 230), Color3.fromRGB(190, 230, 255), Color3.fromRGB(255, 240, 160), Color3.fromRGB(190, 255, 210) } }
local QMARK = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 2, 1 }, { 1, 2 }, { 2, 2 }, { 1, 4 } } -- a pixel "?" (column, row from the top)

local function cube(g, size, color, shape)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = "EmoCue", typeof(size) == "Vector3" and size or Vector3.new(size, size, size), color, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	if shape then p.Shape = shape end
	p.Parent = g.rig
	table.insert(g.cues, p)
	return p
end
local function clearCues(g)
	for _, p in g.cues or {} do p:Destroy() end
	g.cues = {}
end

local function find(char)
	local best, bd
	local cam = workspace.CurrentCamera.CFrame.Position
	for _, g in groups do
		if g.char == char and g.rig and g.rig.PrimaryPart then
			local d = (g.rig.PrimaryPart.Position - cam).Magnitude
			if not bd or d < bd then best, bd = g, d end
		end
	end
	return best
end
M.find = find
function M.list()
	local out = {}
	for _, g in groups do if g.rig and not BOSS[g.char] then table.insert(out, g) end end
	return out
end
function M.setLook(char, pos)
	local g = find(char)
	if g then g.lookAt = pos end
end
function M.setEmotion(char, name, dur, back)
	local g = type(char) == "table" and char or find(char)
	if not g or not g.rig then return end
	clearCues(g)
	if not name or name == "neutral" or not POSE[name] then
		g.emo = nil
		if g.fill and g.fillC then g.fill.Color = g.fillC end
		return
	end
	g.emo = { name = name, t0 = os.clock(), dur = dur, back = back }
	if g.fill then g.fill.Color = TINT[name] or g.fillC end
end

function M.emote(g, r, now)
	local e = g.emo
	local t = now - e.t0
	if e.dur and t > e.dur then M.setEmotion(g, e.back) return end
	local w = env(t) -- anticipation, overshoot, hold, settle
	if e.dur then w *= math.clamp((e.dur - t) / 0.3, 0, 1) end
	local q = POSE[e.name](t)
	local root = g.rig.PrimaryPart.CFrame
	local rot = root - root.Position
	local s = g.s
	local feet = root * CFrame.new(0, -ROOT_Y * s, 0)
	local function about(bone, a)
		local pv = r.piv[bone]
		if not pv or not a then return CFrame.identity end
		local P = M.jointP(r, bone, s) or (feet * CFrame.new(pv * s)).Position -- the joint where this frame's pose put it (a rest joint swung the head off its neck)
		return CFrame.new(P) * rot * CFrame.Angles(math.rad(a[1] or 0) * w, math.rad(a[2] or 0) * w, math.rad(a[3] or 0) * w) * rot:Inverse() * CFrame.new(-P)
	end
	local B = q.body or {}
	local Tb = CFrame.new(root.UpVector * (B[4] or 0) * s * w) * about("Body", B)
	local Th = about("Head", q.head)
	local function arm(a, side) return a and { a[1], a[2], (a[3] or 0) * side } end
	local armR, armL = "ArmR1", "ArmL1"
	if r.piv.ArmR1 and r.piv.ArmR1.X < 0 then armR, armL = "ArmL1", "ArmR1" end
	local Tr, Tl, Tt = about(armR, arm(q.armR, 1)), about(armL, arm(q.armL, -1)), about("Tail1", q.tail)
	for _, pc in r.pieces do
		local T = Tb
		if g.head[pc.part] then T = Tb * Th
		elseif g.sets.armR[pc.part] then T = Tb * Tr
		elseif g.sets.armL[pc.part] then T = Tb * Tl
		elseif g.sets.tail[pc.part] then T = Tb * Tt end
		pc.p.CFrame = T * pc.p.CFrame
	end
	-- the comic cues (2026-11-29: sculpted 3D props, 1.2 s or more beside the brow, clear of the HUD's top lane): built on the first
	-- frame and moved every frame in the rig's axes
	local k = math.clamp(s, 0.7, 1.4)
	local R, U = root.RightVector, root.UpVector
	local top = feet.Position + U * (CHAR[g.char].height * s + 0.15 * k) - R * (0.9 * k) -- beside the head on its left: the stage camera keeps that side of the frame open
	g.cues = g.cues or {}
	local n = e.name
	local c = g.cues
	if #c == 0 then
		if n == "happy" then for i = 1, 3 do cube(g, 0.24 * k, CUE.happy[i]) end
		elseif n == "proud" then
			for _ = 1, 8 do cube(g, 0.16 * k, CUE.gold) end -- a gold starburst
			for i = 1, 6 do cube(g, 0.1 * k, i % 2 == 0 and Color3.fromRGB(255, 150, 60) or CUE.gold) end -- embers off the raised tool
		elseif n == "excited" then for i = 1, 8 do cube(g, Vector3.new(0.22, 0.22, 0.06) * k, CUE.star[(i - 1) % 4 + 1]) end -- pastel stars
		elseif n == "surprised" then
			cube(g, Vector3.new(0.3, 0.95, 0.3) * k, CUE.gold) -- the "!" bar
			cube(g, Vector3.new(0.3, 0.3, 0.3) * k, CUE.gold) -- its dot
			cube(g, Vector3.new(0.08, 1, 1) * k, CUE.gold, Enum.PartType.Cylinder) -- the shock ring (gold: a white Neon disc blew out the portrait's top, motion_verify p0m)
		elseif n == "worried" then
			cube(g, Vector3.new(0.36, 0.36, 0.36) * k, CUE.teal, Enum.PartType.Ball) -- the sweat drop's round end
			cube(g, Vector3.new(0.26, 0.26, 0.26) * k, CUE.teal) -- its point, turned 45 degrees
		elseif n == "shy" then
			for _ = 1, 2 do -- two hearts: two balls and a turned cube each
				cube(g, 0.22 * k, CUE.pink, Enum.PartType.Ball) cube(g, 0.22 * k, CUE.pink, Enum.PartType.Ball) cube(g, 0.24 * k, CUE.pink)
			end
		elseif n == "thinking" then for _ = 1, #QMARK do cube(g, 0.2 * k, CUE.gold) end end
	end
	local look = root.LookVector
	if n == "happy" then -- three pastel sparkles rise off the shoulders, again and again
		for i, p in c do
			local u = ((t + i * 0.4) % 1.2) / 1.2
			p.CFrame = CFrame.new(top + R * ((i - 2) * 0.9 * k) - U * (0.8 * k) + U * (u * 1.4 * k)) * CFrame.Angles(0.8, t * 3 + i, 0.8)
			p.Transparency = u
		end
	elseif n == "proud" then -- a gold starburst over the head, then embers rising off the raised hand
		local u = math.clamp((t - 0.25) / 0.55, 0, 1)
		for i = 1, 8 do
			local p, a = c[i], i / 8 * math.pi * 2
			p.Size = Vector3.new(0.12 * k, 0.12 * k, (0.3 + u * 0.8) * k)
			p.CFrame = CFrame.lookAt(top + U * 0.3 * k, top + U * 0.3 * k + R * math.cos(a) + U * math.sin(a)) * CFrame.new(0, 0, -(0.4 + u * 1.0) * k)
			p.Transparency = t < 0.25 and 1 or u
		end
		local hand = feet.Position + U * (CHAR[g.char].height * s * 1.05) + R * (0.7 * k) - look * 0.3
		for i = 9, #c do
			local v = ((t * 1.3 + i * 0.17) % 1)
			c[i].CFrame = CFrame.new(hand + U * (v * 1.6 * k) + R * (math.sin(i * 2.3 + t * 4) * 0.4 * k)) * CFrame.Angles(t * 5, i, t * 3)
			c[i].Transparency = t < 0.5 and 1 or v
		end
	elseif n == "excited" then -- a burst of pastel stars that rises and tumbles round the head
		for i, p in c do
			local u = ((t * 0.9 + i / 8) % 1)
			local a = i / 8 * math.pi * 2 + t
			p.CFrame = CFrame.new(top + R * (0.9 * k) + R * math.cos(a) * (0.6 + u) * k + U * ((u * 1.8 - 0.6) * k) + look * math.sin(a) * 0.4 * k) * rot * CFrame.Angles(0, 0, t * 6 + i)
			p.Transparency = u * 0.9
		end
	elseif n == "surprised" then -- the "!" slams in on Back Out with a shock ring, holds 1.4 s, then fades
		local pop = math.clamp(t / 0.18, 0, 1)
		local sc = (1 + 1.6 * (pop - 1) ^ 3 + 0.6 * (pop - 1) ^ 2) -- Back Out
		local fade = math.clamp((t - 1.4) / 0.3, 0, 1)
		local at = top + U * (0.4 * k) - R * (0.35 * k) -- beside the brow, not above it: the frame's top edge cut it (motion_verify mv2)
		c[1].Size, c[2].Size = Vector3.new(0.3, 0.95, 0.3) * k * sc, Vector3.new(0.3, 0.3, 0.3) * k * sc
		c[1].CFrame = CFrame.new(at + U * 0.35 * k * sc) * rot * CFrame.Angles(0, 0, math.rad(-12))
		c[2].CFrame = CFrame.new(at - U * 0.45 * k * sc + R * 0.1 * k) * rot
		c[1].Transparency, c[2].Transparency = fade, fade
		local ring = math.clamp(t / 0.45, 0, 1)
		c[3].Size = Vector3.new(0.08, 0.6 + ring * 2.0, 0.6 + ring * 2.0) * k
		c[3].CFrame = CFrame.new(at) * rot * CFrame.Angles(0, math.pi / 2, 0)
		c[3].Transparency = 0.55 + ring * 0.45
	elseif n == "worried" then -- a sculpted sweat drop slides down past the temple, again and again
		local u = (t % 1.1) / 1.1
		local at = top - U * ((0.5 + u * 0.9) * k) + R * (0.75 * k)
		c[1].CFrame = CFrame.new(at) * rot
		c[2].CFrame = CFrame.new(at + U * 0.2 * k) * rot * CFrame.Angles(0, 0, math.pi / 4)
		c[1].Transparency, c[2].Transparency = u * 0.7, u * 0.7
	elseif n == "shy" then -- two pink hearts float up beside the turned-away face
		for h = 0, 1 do
			local u = ((t * 0.6 + h * 0.5) % 1)
			local at = top - U * (0.6 * k) + R * ((0.4 + h * 0.6) * k) + U * (u * 1.4 * k)
			local f = CFrame.new(at) * rot * CFrame.Angles(0, 0, math.sin(t * 3 + h) * 0.3)
			local b1, b2, b3 = c[h * 3 + 1], c[h * 3 + 2], c[h * 3 + 3]
			b1.CFrame, b2.CFrame = f * CFrame.new(-0.09 * k, 0.06 * k, 0), f * CFrame.new(0.09 * k, 0.06 * k, 0)
			b3.CFrame = f * CFrame.new(0, -0.06 * k, 0) * CFrame.Angles(0, 0, math.pi / 4)
			for _, p in { b1, b2, b3 } do p.Transparency = u end
		end
	elseif n == "thinking" then -- "..." pulsing, then a gold "?" that turns slowly beside the brow
		local q2 = t > 0.8
		local spin = CFrame.Angles(0, math.sin(t * 1.6) * 0.6, 0)
		local base = top + R * (0.8 * k) + U * (0.6 * k)
		for i, p in c do
			if q2 then
				local px = QMARK[i]
				p.CFrame = CFrame.new(base) * rot * spin * CFrame.new((px[1] - 1) * 0.22 * k, (1 - px[2] * 0.22) * k, 0)
				p.Transparency = 0
			elseif i <= 3 then
				p.CFrame = CFrame.new(top + R * ((0.5 + (i - 1) * 0.32) * k) + U * (0.2 + (math.floor(t * 4) % 3 == i - 1 and 0.14 or 0)) * k) * rot
				p.Transparency = 0
			else
				p.Transparency = 1
			end
		end
	end
end
M.ROOT_Y = ROOT_Y

return M
