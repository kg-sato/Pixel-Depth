-- Animation doctor (Client, Play), 2026-11-28 (the user: "do the exact same [as the terrain doctor] for ... animations").
-- Watches everything that moves for a few seconds, frame by frame (every moving part in the world, every widget of the
-- player's screen guis, every rig), and judges the motion curves against fixed rules. Returns JSON for spike/anim_doctor.py.
-- Rules, by severity (H broken: the eye sees a fault; M wrong feel; L style):
--   pop       H  a jump in the middle of a motion: one frame moves 6x the usual step, 4x the frames on either side and at
--                least 1 stud (24 px), while it was moving the frame before and the frame after (a thing standing still that is
--                put somewhere new is a reset; a fast eased move drawn in few frames rises and falls through its neighbours)
--   jitter    H  shaking in place: the motion turns back on itself in 40%+ of its frames (10+ frames) inside a small box
--                (under 1.5 studs or 12 px); an idle bob turns back twice a cycle and passes
--   stutter   M  a motion that stops dead for 1 to 3 frames and goes on at speed, twice or more in the window (a hitch; a slow
--                widget stepping 1, 0, 1 px is whole-pixel layout, not a hitch)
--   slide     M  a rig (Humanoid or AnimationController) whose root travels 1.5+ studs a second with its limbs frozen to it and
--                no animation track playing: it glides
--   linear    M  a widget's move (rest to rest, 20+ px, 5+ frames) that starts AND ends at 60%+ of its top speed: no easing
--   slow      M  a widget's move from rest to rest that takes longer than 0.8 s
--   hardstop  L  a widget's move that eases in but slams into its stop (ends at 60%+ of its top speed): an In easing
-- v2 (2026-11-29, vault Briefs/Doctor Tools v2 Overhaul): articulated voxel rigs (models with the attribute Voxel or Npc:
-- pets, camp NPCs, bosses, gloomlings, the hatch stage's pet; fixtures: DocRig) are read bone by bone from our own build of
-- the same rig (Shared.PetVoxels: each piece's rest frame, each bone's parent and joint), and
--   detached   H  a bone whose pieces separate 0.12+ studs from the nearest parent bone with pieces (box to box, any frame)
--   pivotdrift H  a bone's joint, carried by the bone and by its parent, 0.15+ studs apart: it orbits off its socket
--   rotpop     H  a part (or rig piece) turning 35+ degrees in one frame, 3x the frames on either side, mid-motion
--   meshclip   M  a limb (leg, arm, tail, wing, fin) sinking 45%+ of its thickness deeper into a body or head it does not
--                 join than it sits at rest
--   camcurve   M  during a cinematic (Shared.Cine.focus live, or a Cine.mark in the last 2.5 s): the camera frozen 1.2+ s,
--                 a rest-to-rest move at one speed (no easing), or the lens inside a visible part
--   hudleak    H  during a cinematic: gameplay HUD chrome (PixelHUD's top-level widgets that are not a modal panel), an
--                 enabled ProximityPrompt in reach, or an NPC speech bubble still on screen
-- New parts, widgets and rigs that appear during the window (a cutscene's own props) are watched from the frame they appear.
-- _G.ANIM_RIGS = { names } instead builds each rig far away and drives it through rest, idle, walk and every act of
-- Shared.PetVoxels (spike/anim_doctor.py rigs).
-- Parts and rigs are sampled on Heartbeat, widgets on RenderStepped (their layout changes only when a frame is drawn); a part
-- that only moves when a frame is drawn (driven on RenderStepped) is judged on the drawn frames.
-- Speeds are measured per frame and scaled to the median frame time, so a dropped frame is not a pop. Continuous motion that
-- never rests in the window (a marquee, a spinner) has no start or end and is judged only for pop, jitter and stutter.
-- _G.ANIM_ROOTS = { workspace folder or gui names } watches only those (the selftest); _G.ANIM_WINDOW = seconds (default 3).
-- Results stay in _G.ANDResult = { findings, expected }; each finding carries its speed curve for the driver's graphs.
local HS = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local GS = game:GetService("GuiService")
local plr = game.Players.LocalPlayer
local pg = plr:WaitForChild("PlayerGui")
local WINDOW = _G.ANIM_WINDOW or 3
local ROOTS
if _G.ANIM_ROOTS then ROOTS = {} for _, n in _G.ANIM_ROOTS do ROOTS[n] = true end end
local NOTOURS = { Freecam = true, Chat = true, BubbleChat = true, TouchGui = true }
local inset = GS:GetGuiInset()
local t0 = os.clock()

local findings, counts, flagged, expected = {}, {}, {}, {}
local POSE = nil -- the pose being judged (the rig sweep), named in a rig finding
local function rel(o) return (o:GetFullName():gsub("^Players%.[^%.]+%.PlayerGui%.", "")) end
local function add(rule, tg, why, curve, at)
	local key = rule .. "|" .. tg.id
	if flagged[key] then return end
	flagged[key] = true
	counts[rule] = (counts[rule] or 0) + 1
	table.insert(findings, { rule = rule, path = tg.id, name = tg.o.Name, parent = tg.o.Parent and tg.o.Parent.Name or "", kind = tg.kind,
		why = why, curve = curve, at = at, src = tg.src, pos = tg.kind == "part" and { math.floor(tg.o.Position.X), math.floor(tg.o.Position.Y), math.floor(tg.o.Position.Z) } or nil })
end

-- v2: VOXEL RIGS -----------------------------------------------------------------------------------------------------------
local RS = game:GetService("ReplicatedStorage")
local cam = workspace.CurrentCamera
local PV
do
	local sh = RS:FindFirstChild("Shared")
	local mod = sh and sh:FindFirstChild("PetVoxels")
	if mod then local ok, m = pcall(require, mod) if ok then PV = m end end
end
local INFO = {}
local function infoFrom(name, rig)
	local info = { piv = rig.piv, par = rig.par, grp = rig.grp, rest = {}, bone = {}, pet = PV.RIG ~= nil and PV.RIG[name] ~= nil }
	for _, pc in rig.pieces do info.rest[pc.p.Name] = pc.rest info.bone[pc.p.Name] = pc.part end
	return info
end
local function buildRig(name)
	for _ = 1, 30 do
		local ok, m = pcall(PV.build, name)
		if ok and m then return m end
		task.wait(0.1)
	end
	return nil
end
local function rigInfo(name) -- our own build of the rig: each piece's rest frame and bone, each bone's parent, joint and group
	if INFO[name] ~= nil then return INFO[name] or nil end
	INFO[name] = false
	if not PV or not ((PV.RIG and PV.RIG[name]) or (PV.CHAR and PV.CHAR[name])) then return nil end
	local m = buildRig(name)
	local rig = m and PV.rigs[m]
	if rig and rig.kind == "plate" then INFO[name] = infoFrom(name, rig) end
	if m then m:Destroy() end
	return INFO[name] or nil
end
local function boxPts(p) -- 15 points of a part's box: corners, face middles, centre
	local cf, h = p.CFrame, p.Size / 2
	local t = {}
	for _, x in { -1, 1 } do for _, y in { -1, 1 } do for _, z in { -1, 1 } do table.insert(t, (cf * CFrame.new(h.X * x, h.Y * y, h.Z * z)).Position) end end end
	for _, v in { Vector3.new(h.X, 0, 0), Vector3.new(-h.X, 0, 0), Vector3.new(0, h.Y, 0), Vector3.new(0, -h.Y, 0), Vector3.new(0, 0, h.Z), Vector3.new(0, 0, -h.Z), Vector3.zero } do
		table.insert(t, (cf * CFrame.new(v)).Position)
	end
	return t
end
local function dBox(pt, p)
	local l = p.CFrame:PointToObjectSpace(pt)
	local s = p.Size / 2
	return Vector3.new(math.max(math.abs(l.X) - s.X, 0), math.max(math.abs(l.Y) - s.Y, 0), math.max(math.abs(l.Z) - s.Z, 0)).Magnitude
end
local function depthIn(pt, p)
	local l = p.CFrame:PointToObjectSpace(pt)
	local s = p.Size / 2
	return math.max(0, math.min(s.X - math.abs(l.X), s.Y - math.abs(l.Y), s.Z - math.abs(l.Z)))
end
local function obbHit(a, b, pad) -- two oriented boxes (a grown by pad) overlap: the 15 separating axes all fail to split them
	local A, B = a.CFrame, b.CFrame
	local ea, eb = a.Size / 2 + Vector3.new(pad, pad, pad), b.Size / 2
	local Ax, Bx = { A.XVector, A.YVector, A.ZVector }, { B.XVector, B.YVector, B.ZVector }
	local EA, EB = { ea.X, ea.Y, ea.Z }, { eb.X, eb.Y, eb.Z }
	local T = B.Position - A.Position
	local axes = { Ax[1], Ax[2], Ax[3], Bx[1], Bx[2], Bx[3] }
	for i = 1, 3 do for j = 1, 3 do local c = Ax[i]:Cross(Bx[j]) if c.Magnitude > 1e-6 then table.insert(axes, c.Unit) end end end
	for _, L in axes do
		local ra = EA[1] * math.abs(Ax[1]:Dot(L)) + EA[2] * math.abs(Ax[2]:Dot(L)) + EA[3] * math.abs(Ax[3]:Dot(L))
		local rb = EB[1] * math.abs(Bx[1]:Dot(L)) + EB[2] * math.abs(Bx[2]:Dot(L)) + EB[3] * math.abs(Bx[3]:Dot(L))
		if math.abs(T:Dot(L)) > ra + rb then return false end
	end
	return true
end
local function gapOf(A, B) -- the smallest box-to-box distance between two bones' pieces (sampled: a report, not the test)
	local best = math.huge
	for _, a in A do for _, b in B do
		for _, q in boxPts(a) do local d = dBox(q, b) if d < best then best = d end if best <= 0 then return 0 end end
		for _, q in boxPts(b) do local d = dBox(q, a) if d < best then best = d end if best <= 0 then return 0 end end
	end end
	return best
end
local function axisPts(p) -- 7 points down a piece's long axis, and its thickness
	local s = p.Size
	local ax = (s.X >= s.Y and s.X >= s.Z) and Vector3.xAxis or ((s.Y >= s.Z) and Vector3.yAxis or Vector3.zAxis)
	local L = (ax * s).Magnitude
	local t = {}
	for i = 0, 6 do table.insert(t, (p.CFrame * CFrame.new(ax * (L * (i / 6 - 0.5)))).Position) end
	return t, math.min(s.X, s.Y, s.Z)
end
local LIMB = { leg = true, arm = true, tail = true, wing = true, fin = true, limb = true }
local function limbOf(b, grp)
	if grp and LIMB[grp] then return true end
	local n = b:lower()
	return n:find("leg") or n:find("arm") or n:find("tail") or n:find("wing") or n:find("fin") or false
end
local function coreOf(b, grp) return b == "Body" or b == "Head" or grp == "body" or grp == "head" or grp == "core" end
local vrigs, nVR = {}, 0
local function addVRig(m)
	if vrigs[m] or nVR >= 40 then return end
	local doc = m:GetAttribute("DocRig")
	local info, name = nil, m:GetAttribute("Pet") or m.Name
	if not doc then info = rigInfo(name) if not info then return end end
	local bones = {}
	for _, p in (doc and m:GetDescendants() or m:GetChildren()) do
		local b = p:IsA("BasePart") and (doc and p:GetAttribute("DocBone") or (info and info.bone[p.Name]))
		if b then
			local par, grp
			if doc then par, grp = p:GetAttribute("DocParent"), p:GetAttribute("DocGroup") else par, grp = info.par[b], info.grp[b] end
			bones[b] = bones[b] or { pieces = {}, parent = par, grp = grp }
			table.insert(bones[b].pieces, p)
			if doc and p:GetAttribute("DocPivot") then bones[b].J0 = p:GetAttribute("DocPivot") end
		end
	end
	if next(bones) == nil then return end
	nVR += 1
	local rg = { m = m, name = name, info = info, s = m:GetScale(), bones = bones, cf0 = {}, gap = {}, drift = {}, clip = {}, clip0 = {}, id = m:GetFullName(),
		src = doc and "spike/anim_doctor_fixtures.luau" or (info.pet and "design3d/pets/pet_vox.py -> Shared.PetRigData (PetVoxels rigAnimate)" or "design3d/chars/npcs_vox.py -> Shared.CharRigData (CharRigs emote/turnHead)") }
	for b, bd in bones do
		for _, p in bd.pieces do rg.cf0[p] = p.CFrame end
		local e = bd.pieces[1]:GetAttribute("DocExpectRig")
		if e then expected[rg.id .. "." .. b] = e end
	end
	vrigs[m] = rg
end
local function jointBy(rg, piece, bone) -- the joint of `bone` as carried by `piece` (of the bone itself or of its parent)
	if rg.info then
		local rest, pv = rg.info.rest[piece.Name], rg.info.piv[bone]
		if not rest or not pv then return nil end
		return (piece.CFrame * (rest.Rotation + rest.Position * rg.s):Inverse() * CFrame.new(pv * rg.s)).Position
	end
	local cf0, J0 = rg.cf0[piece], rg.bones[bone].J0
	if not cf0 or not J0 then return nil end
	return (piece.CFrame * cf0:Inverse() * CFrame.new(J0)).Position
end
local function measure(rg, now)
	for b, bd in rg.bones do
		local p1 = bd.pieces[1]
		if p1 and p1.Parent then
			local anc = bd.parent
			while anc and not rg.bones[anc] do anc = rg.info and rg.info.par[anc] or nil end
			if anc then -- exact: do the bone's boxes, grown by 0.12 studs, still meet the parent's (separating axes)? Only then a gap
				local hit = false
				for _, x in bd.pieces do
					for _, q in rg.bones[anc].pieces do if obbHit(x, q, 0.12) then hit = true break end end
					if hit then break end
				end
				local g = hit and 0 or gapOf(bd.pieces, rg.bones[anc].pieces)
				if g > (rg.gap[b] and rg.gap[b][1] or -1) then rg.gap[b] = { g, now, anc, POSE } end
			end
			local par = bd.parent and rg.bones[bd.parent]
			if par then
				local jc, jp = jointBy(rg, p1, b), jointBy(rg, par.pieces[1], b)
				if jc and jp then
					local d = (jc - jp).Magnitude
					if d > (rg.drift[b] and rg.drift[b][1] or -1) then rg.drift[b] = { d, now, bd.parent, POSE } end
				end
			end
			if limbOf(b, bd.grp) then
				local depth = 0
				for cb, cd in rg.bones do
					if cb ~= b and coreOf(cb, cd.grp) and cb ~= bd.parent and cd.parent ~= b then
						for _, p in bd.pieces do
							local pts, th = axisPts(p)
							for _, q in pts do for _, c in cd.pieces do local d = depthIn(q, c) / math.max(th, 0.05) if d > depth then depth = d end end end
						end
					end
				end
				if rg.clip0[b] == nil or depth < rg.clip0[b] then rg.clip0[b] = depth end -- its shallowest (a rest pose)
				if depth > (rg.clip[b] and rg.clip[b][1] or -1) then rg.clip[b] = { depth, now, POSE } end
			end
		end
	end
end
local function rigTarget(rg, b) return { id = rg.id .. "." .. b, o = rg.bones[b].pieces[1], kind = "rig", src = rg.src } end
local function posed(v) return v and (" in pose " .. v) or "" end
local function judgeRig(rg)
	for b, v in rg.gap do
		local n = b:lower()
		local floats = n:find("halo") or n:find("orbit") or n:find("aura") -- ornaments that hover by design
		if v[1] > 0.12 and v[1] < math.huge and not floats then add("detached", rigTarget(rg, b), string.format("%s: %s separates %.2f studs from %s%s at %.2f s", rg.name, b, v[1], v[3], posed(v[4]), v[2])) end
	end
	for b, v in rg.drift do
		if v[1] > 0.15 then add("pivotdrift", rigTarget(rg, b), string.format("%s: %s's joint drifts %.2f studs off its socket on %s%s at %.2f s", rg.name, b, v[1], v[3], posed(v[4]), v[2])) end
	end
	for b, v in rg.clip do
		local inc = v[1] - (rg.clip0[b] or 0)
		if inc > 0.45 then add("meshclip", rigTarget(rg, b), string.format("%s: %s sinks %.0f%% of its thickness deeper into the body or head than at rest%s at %.2f s", rg.name, b, inc * 100, posed(v[3]), v[2])) end
	end
end
local function angOf(a, b) local _, ang = (a:Inverse() * b):ToAxisAngle() return math.deg(math.abs(ang)) end
local function rotpopOf(tg, q, tt) -- one frame turning 35+ degrees, 3x its neighbours, while it turned before and after
	if #q < 5 then return end
	local a = {}
	for i = 2, #q do a[i] = angOf(q[i - 1], q[i]) end
	for i = 3, #q - 1 do
		if a[i] > 35 and a[i] > 3 * math.max(a[i - 1], a[i + 1]) and a[i - 1] > 0.2 and a[i + 1] > 0.2 then
			add("rotpop", tg, string.format("turns %.0f degrees in one frame at %.2f s (%.1f and %.1f on either side)", a[i], tt and tt[i] or 0, a[i - 1], a[i + 1]), nil, tt and tt[i])
			return
		end
	end
end

-- v2: THE RIG SWEEP (spike/anim_doctor.py rigs): each rig built far away and driven through its poses frame by frame
if _G.ANIM_RIGS then
	local folder = Instance.new("Folder")
	folder.Name = "DocRigs"
	folder.Parent = workspace
	local ACTS = { "look", "shake", "stomp", "roar", "flap", "rear", "armflex", "tailfan", "hop", "sway", "spin", "sniff", "stretch", "preen", "hero" }
	local unbuilt, frames = {}, 0
	for k, name in _G.ANIM_RIGS do
		local m = PV and buildRig(name)
		local rig = m and PV.rigs[m]
		if not rig or rig.kind ~= "plate" then table.insert(unbuilt, name) if m then m:Destroy() end else
			INFO[name] = infoFrom(name, rig)
			m:PivotTo(CFrame.new(14000 + k * 40, 900, 14000))
			m.Parent = folder
			local T = 1000
			PV.animate(m, T, 1 / 30, false)
			addVRig(m)
			local rg = vrigs[m]
			local poses = { { "rest", false, nil, 0 }, { "idle", false, nil, 2 }, { "walk", true, nil, 2 } }
			for _, a in ACTS do table.insert(poses, { a, false, a, 1.6 }) end
			for _, ps in poses do
				POSE = ps[1]
				if ps[3] then rig.act, rig.actT, rig.burst, rig.hit = ps[3], T, false, false end
				local rots = {}
				for f = 0, math.max(0, math.floor(ps[4] * 60)) do -- a 60 fps frame clock, like the game's
					PV.animate(m, T + f / 60, 1 / 60, ps[2])
					frames += 1
					if f % 6 == 0 and rg then measure(rg, f / 60) end
					for _, pc in rig.pieces do rots[pc.p] = rots[pc.p] or {} table.insert(rots[pc.p], pc.p.CFrame.Rotation) end
				end
				local tt = {}
				for i = 1, math.floor(ps[4] * 60) + 1 do tt[i] = (i - 1) / 60 end
				for piece, q in rots do rotpopOf({ id = rg.id .. "." .. (INFO[name].bone[piece.Name] or piece.Name) .. "#" .. POSE, o = piece, kind = "rig", src = rg.src .. " (" .. name .. " " .. POSE .. ")" }, q, tt) end
				rig.act = nil
				T += ps[4] + 1
			end
			if rg then judgeRig(rg) end
			vrigs[m] = nil
			m:Destroy()
		end
	end
	folder:Destroy()
	_G.ANDResult = { findings = findings, expected = expected }
	return HS:JSONEncode({ counts = counts, n = #_G.ANIM_RIGS, rigs = #_G.ANIM_RIGS - #unbuilt, unbuilt = unbuilt, frames = frames, seconds = os.clock() - t0 })
end

-- TARGETS: parts that move (two snapshots 0.25 s apart), widgets on screen, rigs
local targets, rigs = {}, {}
local function partRoots()
	if ROOTS then
		local t = {}
		for n in ROOTS do local f = workspace:FindFirstChild(n) if f then table.insert(t, f) end end
		return t
	end
	return { workspace }
end
local snap = {}
local skipChar = plr.Character
for _, r in partRoots() do
	for _, p in r:GetDescendants() do
		if not _G.ANIM_ONLY_RIGS and p:IsA("BasePart") and p.Transparency < 0.95 and not (skipChar and p:IsDescendantOf(skipChar)) and not p:IsA("Terrain") then snap[p] = p.CFrame end
		if p:IsA("Model") and (p:GetAttribute("Voxel") or p:GetAttribute("Npc") or p:GetAttribute("DocRig")) then addVRig(p) end
		if (p:IsA("Humanoid") or p:IsA("AnimationController")) and p.Parent and p.Parent:IsA("Model") and not (skipChar and p:IsDescendantOf(skipChar)) then
			local m = p.Parent
			local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
			if root then table.insert(rigs, { m = m, root = root, ctl = p }) end
		end
	end
end
local moved = {} -- three looks 0.25 s apart: a part that rests between steps is still caught
for _ = 1, 2 do
	task.wait(0.25)
	for p, cf in snap do if p.Parent and ((p.Position - cf.Position).Magnitude > 0.001 or angOf(cf, p.CFrame) > 0.1) then moved[p] = true end end
end
local nParts = 0
for p, cf in snap do
	local pos = cf.Position
	if moved[p] and nParts < 600 then
		nParts += 1
		table.insert(targets, { o = p, kind = "part", id = p:GetFullName() .. string.format("@%.0f,%.0f,%.0f", pos.X, pos.Y, pos.Z), s = {}, t = {}, r = {}, q = {} })
		if p:GetAttribute("DocExpect") then expected[targets[#targets].id] = p:GetAttribute("DocExpect") end
	end
end
snap = nil
local nUI = 0
local function walk(o)
	for _, c in o:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			if nUI < 900 then
				nUI += 1
				local id = rel(c) .. string.format("@%.0f,%.0f", c.AbsolutePosition.X, c.AbsolutePosition.Y)
				table.insert(targets, { o = c, kind = "ui", id = id, s = {}, z = {}, t = {} })
				if c:GetAttribute("DocExpect") then expected[id] = c:GetAttribute("DocExpect") end
			end
			if not ((c:IsA("TextLabel") or c:IsA("TextButton")) and (c:FindFirstChild("Gum") or c:FindFirstChild("Jelly"))) then walk(c) end
		end
	end
end
for _, g in pg:GetChildren() do
	if not _G.ANIM_ONLY_RIGS and g:IsA("ScreenGui") and g.Enabled and not NOTOURS[g.Name] and (not ROOTS or ROOTS[g.Name]) then
		walk(g)
		for _, c in g:GetChildren() do -- hidden panels too (one may open in the window: its own move is what to judge)
			if c:IsA("GuiObject") and not c.Visible and nUI < 900 then
				nUI += 1
				table.insert(targets, { o = c, kind = "ui", id = rel(c) .. string.format("@%.0f,%.0f", c.AbsolutePosition.X, c.AbsolutePosition.Y), s = {}, z = {}, t = {} })
			end
		end
	end
end
for _, rg in rigs do
	rg.id = rg.m:GetFullName()
	rg.parts = {}
	for _, p in rg.m:GetDescendants() do if p:IsA("BasePart") and p ~= rg.root then table.insert(rg.parts, p) end end
	rg.rel0, rg.maxRel, rg.path = {}, 0, {}
	for _, p in rg.parts do rg.rel0[p] = rg.root.CFrame:ToObjectSpace(p.CFrame) end
	if rg.m:GetAttribute("DocExpect") then expected[rg.id] = rg.m:GetAttribute("DocExpect") end
end

-- SAMPLE every frame
-- parts and rigs on Heartbeat (the game logic's frame), widgets on RenderStepped (a widget's layout only changes when the frame
-- is drawn): in a player's game both run at the same rate, but Studio slows its drawing when its window is not in front
local frames, rframes = 0, 0
local start = os.clock()
local uiTargets, partTargets = {}, {}
for _, tg in targets do table.insert(tg.kind == "ui" and uiTargets or partTargets, tg) end
-- v2: things that appear during the window (a cutscene's props, a hatch stage, a menu built on open) are watched too
local conns = {}
local function inRoots(o)
	if not ROOTS then return true end
	for n in ROOTS do local f = workspace:FindFirstChild(n) or pg:FindFirstChild(n) if f and o:IsDescendantOf(f) then return true end end
	return false
end
table.insert(conns, workspace.DescendantAdded:Connect(function(o)
	if not inRoots(o) then return end
	if o:IsA("Model") then task.defer(function() if o.Parent and (o:GetAttribute("Voxel") or o:GetAttribute("Npc") or o:GetAttribute("DocRig")) then addVRig(o) end end) return end
	if _G.ANIM_ONLY_RIGS or not o:IsA("BasePart") or o.Transparency >= 0.95 or nParts >= 900 or (plr.Character and o:IsDescendantOf(plr.Character)) then return end
	nParts += 1
	local tg = { o = o, kind = "part", id = o:GetFullName() .. string.format("@%.0f,%.0f,%.0f", o.Position.X, o.Position.Y, o.Position.Z), s = {}, t = {}, r = {}, q = {} }
	if o:GetAttribute("DocExpect") then expected[tg.id] = o:GetAttribute("DocExpect") end
	table.insert(targets, tg) table.insert(partTargets, tg)
end))
table.insert(conns, pg.DescendantAdded:Connect(function(o)
	if _G.ANIM_ONLY_RIGS or not o:IsA("GuiObject") or nUI >= 1200 or not inRoots(o) then return end
	local g = o:FindFirstAncestorWhichIsA("LayerCollector")
	if not g or not g:IsA("ScreenGui") or NOTOURS[g.Name] then return end
	nUI += 1
	local tg = { o = o, kind = "ui", id = rel(o) .. string.format("@%.0f,%.0f", o.AbsolutePosition.X, o.AbsolutePosition.Y), s = {}, z = {}, t = {} }
	if o:GetAttribute("DocExpect") then expected[tg.id] = o:GetAttribute("DocExpect") end
	table.insert(targets, tg) table.insert(uiTargets, tg)
end))
-- v2: the camera and the HUD during a cinematic
local camId = "Camera" .. (_G.ANIM_CAM_TAG or "")
if _G.ANIM_CAM_EXPECT then expected[camId] = _G.ANIM_CAM_EXPECT end
local camS, camQ, camT, camOn, camLens = {}, {}, {}, {}, nil
local PPS = game:GetService("ProximityPromptService")
local function cineOn()
	local live = plr:GetAttribute("CineLive")
	local at = plr:GetAttribute("CineMarkAt")
	if live ~= nil then return live > 0 end -- the game reports its cinematic focus (Shared.Cine): trust it
	return at ~= nil and workspace:GetServerTimeNow() - at < 1.2 -- else a beat that just began
end
local leakDone = {}
for _, r in partRoots() do -- labelled leaks (selftest): a gui widget or a prompt that must be caught
	for _, o in r:GetDescendants() do if o:GetAttribute("DocExpectLeak") then expected[o:GetFullName() .. "@leak"] = o:GetAttribute("DocExpectLeak") end end
end
for _, g in pg:GetChildren() do
	if not ROOTS or ROOTS[g.Name] then for _, o in g:GetDescendants() do if o:GetAttribute("DocExpectLeak") then expected[rel(o) .. "@leak"] = o:GetAttribute("DocExpectLeak") end end end
end
local leakSeen = {}
local function leak(o, why, id) -- seen in two checks running (0.2 s): a widget the cut hides a frame late is not a leak
	if leakDone[o] then return end
	leakSeen[o] = (leakSeen[o] or 0) + 1
	if leakSeen[o] < 2 then return end
	leakDone[o] = true
	add("hudleak", { id = id or (rel(o) .. "@leak"), o = o, kind = "ui" }, why)
end
local lensRP = OverlapParams.new()
lensRP.FilterType = Enum.RaycastFilterType.Exclude
local function hudCheck()
	-- the HUD's chrome: the top-level widgets of PixelHUD (and of any gui marked HudChrome) that are not a modal panel
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and (g.Name == "PixelHUD" or g:GetAttribute("HudChrome")) and (not ROOTS or ROOTS[g.Name]) then
			for _, c in g:GetChildren() do
				if c:IsA("GuiObject") and c.Visible and not c:GetAttribute("Modal") and not c:GetAttribute("CineOK") then
					local function shows(d)
						if not (d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.X > 2 and d.AbsoluteSize.Y > 2) then return false end
						if not (d.BackgroundTransparency < 0.9 or ((d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.TextTransparency < 0.9) or ((d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" and d.ImageTransparency < 0.9)) then return false end
						local p, s = d.AbsolutePosition, d.AbsoluteSize
						return p.X + s.X > 0 and p.Y + s.Y > 0 and p.X < cam.ViewportSize.X and p.Y < cam.ViewportSize.Y
					end
					local drawnAny = shows(c)
					if not drawnAny then
						for _, d in c:GetDescendants() do
							if shows(d) then -- and every ancestor up to c is shown
								local a, ok = d.Parent, true
								while a and a ~= c do if a:IsA("GuiObject") and not a.Visible then ok = false break end a = a.Parent end
								if ok then drawnAny = true break end
							end
						end
					end
					if drawnAny then leak(c, "HUD chrome " .. c.Name .. " is on screen during a cinematic") end
				end
			end
		end
	end
	local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if PPS.Enabled and hrp then
		for _, r in partRoots() do
			for _, pp in r:GetDescendants() do
				if pp:IsA("ProximityPrompt") and pp.Enabled then
					local a = pp.Parent
					local at = a and ((a:IsA("Attachment") and a.WorldPosition) or (a:IsA("BasePart") and a.Position) or (a:IsA("Model") and a:GetPivot().Position))
					if at and (at - hrp.Position).Magnitude <= pp.MaxActivationDistance then
						local _, on = cam:WorldToViewportPoint(at)
						if on then leak(pp, "the prompt \"" .. pp.ActionText .. "\" is live during a cinematic", pp:GetFullName() .. "@leak") end
					end
				end
			end
		end
	end
	for _, r in partRoots() do
		for _, b in r:GetDescendants() do
			if b:IsA("BillboardGui") and b.Enabled and (b.Name:lower():find("bubble") or b.Name:lower():find("speech") or b.Name:lower():find("say")) then
				local t = b:FindFirstChildWhichIsA("TextLabel", true)
				local a = b.Adornee or b.Parent
				local at = a and ((a:IsA("BasePart") and a.Position) or (a:IsA("Attachment") and a.WorldPosition))
				if t and t.Visible and t.Text ~= "" and at then
					local _, on = cam:WorldToViewportPoint(at)
					if on then leak(b, "a speech bubble (\"" .. t.Text:sub(1, 30) .. "\") is on screen during a cinematic", b:GetFullName() .. "@leak") end
				end
			end
		end
	end
end
local rconn = RunService.RenderStepped:Connect(function()
	local now = os.clock() - start
	rframes += 1
	local on = cineOn()
	table.insert(camS, cam.CFrame.Position) table.insert(camQ, cam.CFrame.Rotation) table.insert(camT, now) table.insert(camOn, on)
	if on and rframes % 3 == 0 and not camLens then
		lensRP.FilterDescendantsInstances = { plr.Character }
		for _, q in workspace:GetPartBoundsInRadius(cam.CFrame.Position, 0.2, lensRP) do
			if q.Transparency < 0.5 and q.LocalTransparencyModifier < 0.5 and q.CanQuery then
				local l = q.CFrame:PointToObjectSpace(cam.CFrame.Position)
				local s = q.Size / 2
				if math.abs(l.X) < s.X - 0.05 and math.abs(l.Y) < s.Y - 0.05 and math.abs(l.Z) < s.Z - 0.05 then camLens = string.format("the lens sits inside %s at %.2f s", q:GetFullName(), now) break end
			end
		end
	end
	if on and rframes % 6 == 0 then hudCheck() end
	local cj = #camS >= 2 and (camS[#camS] - camS[#camS - 1]).Magnitude > 3 -- the camera itself jumped this frame (a teleport or a cut)
	for _, tg in uiTargets do
		local o = tg.o
		if o.Parent then
			local c = o.AbsolutePosition + o.AbsoluteSize / 2
			table.insert(tg.s, Vector3.new(c.X, c.Y, 0))
			table.insert(tg.z, o.AbsoluteSize.Magnitude)
			table.insert(tg.t, now)
			tg.g = tg.g or o:FindFirstAncestorWhichIsA("ScreenGui") or false
			tg.vis = tg.vis or {}
			table.insert(tg.vis, o.Visible and (not tg.g or tg.g.Enabled)) -- 2026-11-30: a hidden HUD's markers swing with a cut camera; nobody sees that jump
			tg.cj = tg.cj or {}
			table.insert(tg.cj, cj) -- a marker pinned to the world jumps with a teleported camera like the world does (hearth recall glints)
		end
	end
end)
while os.clock() - start < WINDOW do
	RunService.Heartbeat:Wait()
	local now = os.clock() - start
	frames += 1
		for _, tg in partTargets do
		local o = tg.o
		if o.Parent then
			if tg.incam == nil then tg.incam = o:IsDescendantOf(cam) end
			-- a camera-locked viewmodel moves with every cut; judge it where the viewer sees it, in camera space
			table.insert(tg.s, tg.incam and cam.CFrame:PointToObjectSpace(o.Position) or o.Position)
			table.insert(tg.q, tg.incam and cam.CFrame.Rotation:ToObjectSpace(o.CFrame.Rotation) or o.CFrame.Rotation)
			table.insert(tg.t, now)
			tg.vis = tg.vis or {}
			table.insert(tg.vis, o.Transparency < 0.95 and o.LocalTransparencyModifier < 0.95) -- (a viewmodel hidden for a cut rides the camera unseen)
			table.insert(tg.r, rframes) -- how many frames were drawn so far: tells a part moved on RenderStepped from one on Heartbeat
		end
	end
		if frames % 2 == 0 then for _, vr in vrigs do if vr.m.Parent then measure(vr, now) end end end
	for _, rg in rigs do
		if rg.root.Parent then
			table.insert(rg.path, { now, rg.root.Position })
			for _, p in rg.parts do
				local r = rg.root.CFrame:ToObjectSpace(p.CFrame)
				local d = (r.Position - rg.rel0[p].Position).Magnitude + (r.LookVector - rg.rel0[p].LookVector).Magnitude
				if d > rg.maxRel then rg.maxRel = d end
			end
		end
	end
end

-- JUDGE
local function median(t)
	if #t == 0 then return 0 end
	local c = table.clone(t)
	table.sort(c)
	return c[math.ceil(#c / 2)]
end
local function judge(tg, s, ui, channel, tt)
	tt = tt or tg.t
	local n = #s
	if n < 12 then return end
	local dts = {}
	for i = 2, n do dts[i - 1] = tt[i] - tt[i - 1] end
	local dtm = math.max(median(dts), 1 / 240)
	local d, dv = {}, {}
	for i = 2, n do
		local raw = (s[i] - s[i - 1]).Magnitude
		d[i] = raw * dtm / math.max(tt[i] - tt[i - 1], dtm * 0.25) -- one median frame's worth
		dv[i] = s[i] - s[i - 1]
	end
	d[1] = 0
	local EPS = ui and 0.25 or 0.002
	local moves = {}
	for i = 2, n do if d[i] > EPS then table.insert(moves, d[i]) end end
	if #moves < 3 then return end
	local med = median(moves)
	local curve = {}
	for i = 1, n, math.max(1, math.ceil(n / 180)) do table.insert(curve, math.floor(d[i] / dtm * 10 + 0.5) / 10) end
	local unit = ui and "px" or "studs"
	local tag = channel and (" (" .. channel .. ")") or ""
	-- pop
	local POP = ui and 24 or 1
	local vis = (tg.vis and #tg.vis == n and not channel) and tg.vis or nil
	for i = 3, n - 1 do
		if d[i] > math.max(POP, 6 * med, 4 * math.max(d[i - 1], d[i + 1])) and d[i - 1] > EPS and d[i + 1] > EPS and (not vis or (vis[i] and vis[i - 1])) and not (ui and tg.cj and #tg.cj == n and tg.cj[i]) then
			add("pop", tg, string.format("a %.1f %s jump at %.2f s, its usual step %.2f%s", d[i], unit, tt[i], med, tag), curve, tt[i])
			break
		end
	end
	-- jitter
	local lo, hi = s[1], s[1]
	for i = 2, n do lo, hi = lo:Min(s[i]), hi:Max(s[i]) end
	local pairs_, back = 0, 0
	for i = 3, n do
		if d[i] > EPS and d[i - 1] > EPS then
			pairs_ += 1
			if dv[i]:Dot(dv[i - 1]) < 0 then back += 1 end
		end
	end
	if pairs_ >= 10 and back / pairs_ >= 0.4 and (hi - lo).Magnitude < (ui and 12 or 1.5) then
		add("jitter", tg, string.format("turns back in %d of %d moving frames inside %.2f %s%s", back, pairs_, (hi - lo).Magnitude, unit, tag), curve)
	end
	-- stutter: a dead stop of 1 to 3 frames between frames at speed
	local holds, i = 0, 2
	while i <= n do
		if d[i] <= EPS * 0.5 then
			local j = i
			while j + 1 <= n and d[j + 1] <= EPS * 0.5 do j += 1 end
			local len = j - i + 1
			-- the frames around the stop run at speed (2+ px for a widget: whole-pixel layout makes a slow widget step 1, 0, 1)
			local fast = math.max(med * 0.3, ui and 2 or 0)
			if len <= 3 and i > 2 and j < n and d[i - 1] > fast and d[j + 1] > fast then holds += 1 end
			i = j + 1
		else
			i += 1
		end
	end
	if holds >= 2 then add("stutter", tg, string.format("stops dead %d times mid-motion%s", holds, tag), curve) end
	-- moves from rest to rest (widgets only): linear, slow, hardstop
	if ui and not channel then
		local k = 2
		while k <= n do
			if d[k] > EPS then
				local a = k
				local rest = 0
				local b = k
				while b + 1 <= n do
					if d[b + 1] > EPS then b += 1 rest = 0
					else
						rest += 1
						if rest >= 4 then break end
						b += 1
					end
				end
				while b > a and d[b] <= EPS do b -= 1 end
				local restedBefore = a >= 4 and d[a - 1] <= EPS and d[a - 2] <= EPS
				local restedAfter = b + 4 <= n
				for q = b + 1, math.min(n, b + 4) do if d[q] > EPS then restedAfter = false end end
				local travel = (s[b] - s[a - 1]).Magnitude
				if restedBefore and restedAfter and b - a + 1 >= 5 and travel >= 20 then
					local peak = 0
					for q = a, b do peak = math.max(peak, d[q]) end
					local vs, ve = math.max(d[a], d[a + 1]), math.max(d[b], d[b - 1])
					local dur = tt[b] - tt[a - 1]
					if vs >= 0.6 * peak and ve >= 0.6 * peak then add("linear", tg, string.format("a %.0f px move at one speed from start to stop (%.2f s)", travel, dur), curve, tt[a])
					elseif ve >= 0.6 * peak then add("hardstop", tg, string.format("a %.0f px move that ends at %.0f%% of its top speed", travel, ve / peak * 100), curve, tt[b]) end
					if dur > 0.8 then add("slow", tg, string.format("a %.0f px move that takes %.2f s", travel, dur), curve, tt[a]) end
				end
				k = b + 1
			else
				k += 1
			end
		end
	end
end
for _, tg in targets do
	local s, tt = tg.s, tg.t
	if tg.kind == "part" and #s > 12 then
		-- a part that only ever moves between Heartbeats that had a frame drawn is driven on RenderStepped: judge it on the drawn
		-- frames only (Studio draws fewer frames than it steps when its window is not in front; in a player's game they are equal)
		local onDrawn, offDrawn = 0, 0
		for i = 2, #s do
			if (s[i] - s[i - 1]).Magnitude > 0.002 then
				if tg.r[i] > tg.r[i - 1] then onDrawn += 1 else offDrawn += 1 end
			end
		end
			local q = tg.q
			if onDrawn >= 3 and offDrawn <= onDrawn * 0.05 and tg.r[#s] - tg.r[1] < #s * 0.9 then
				local s2, t2, q2, v2 = { s[1] }, { tt[1] }, { q[1] }, tg.vis and { tg.vis[1] }
				for i = 2, #s do if tg.r[i] > tg.r[i - 1] then table.insert(s2, s[i]) table.insert(t2, tt[i]) table.insert(q2, q[i]) if v2 then table.insert(v2, tg.vis[i]) end end end
				s, tt, q = s2, t2, q2
				if v2 then tg.vis = v2 end -- the visibility track follows the resample (dropped, a viewmodel hidden for a cut was judged)
			end
			rotpopOf(tg, q, tt)
		end
	judge(tg, s, tg.kind == "ui", nil, tt)
	if tg.kind == "ui" and #tg.z > 0 then -- a widget's size, as a second curve (pulses and pops of scale)
		local zs = {}
		for i, v in tg.z do zs[i] = Vector3.new(v, 0, 0) end
		judge(tg, zs, true, "size")
	end
end
for _, rg in rigs do
	local p = rg.path
	if #p >= 12 then
		local dist = (p[#p][2] - p[1][2]).Magnitude
		local secs = p[#p][1] - p[1][1]
		local speed = dist / math.max(secs, 0.01)
		local animator = rg.ctl:FindFirstChildOfClass("Animator")
		local playing = animator and #animator:GetPlayingAnimationTracks() or 0
		if speed >= 1.5 and rg.maxRel < 0.02 and playing == 0 then
			add("slide", { id = rg.id, o = rg.m, kind = "rig" }, string.format("its root travels %.1f studs a second with every limb frozen to it and no animation playing", speed), nil)
		end
	end
end
rconn:Disconnect()
for _, c in conns do c:Disconnect() end
for _, vr in vrigs do judgeRig(vr) end
do -- camcurve: the camera while a cinematic plays
	local why = camLens
	local n = #camS
	if not why then -- frozen: 1.2+ s of cinematic frames without a move
		local runStart
		for i = 2, n do
			local still = camOn[i] and (camS[i] - camS[i - 1]).Magnitude < 0.0005 and angOf(camQ[i - 1], camQ[i]) < 0.01 -- truly still: a slow breath is alive
			if still then runStart = runStart or camT[i - 1] if camT[i] - runStart >= 1.2 then why = string.format("frozen for %.1f s during a cinematic (from %.2f s)", camT[i] - runStart, runStart) break end else runStart = nil end
		end
	end
	if not why then -- linear: a rest-to-rest move at one speed
		local d = { 0 }
		for i = 2, n do d[i] = camOn[i] and (camS[i] - camS[i - 1]).Magnitude or 0 end
		local k = 2
		while k <= n and not why do
			if d[k] > 0.02 then
				local a, b = k, k
				while b + 1 <= n and d[b + 1] > 0.02 do b += 1 end
				local peak, travel = 0, (camS[b] - camS[a - 1]).Magnitude
				for q = a, b do peak = math.max(peak, d[q]) end
				local restedBefore = a >= 3 and d[a - 1] <= 0.02 and camOn[a - 1]
				local restedAfter = b + 2 <= n and d[b + 1] <= 0.02 and camOn[b + 1]
				if restedBefore and restedAfter and b - a + 1 >= 6 and travel >= 2 and math.max(d[a], d[a + 1]) >= 0.6 * peak and math.max(d[b], d[b - 1]) >= 0.6 * peak then
					why = string.format("a %.1f-stud camera move at one speed from start to stop (%.2f s): no easing", travel, camT[b] - camT[a - 1])
				end
				k = b + 1
			else
				k += 1
			end
		end
	end
	if why then add("camcurve", { id = camId, o = cam, kind = "camera" }, why) end
end
_G.ANDResult = { findings = findings, expected = expected }
return HS:JSONEncode({ counts = counts, n = #targets + #rigs + nVR, parts = nParts, widgets = nUI, rigs = #rigs, voxelRigs = nVR, frames = frames, drawn = rframes, seconds = os.clock() - t0 })
