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
local function rel(o) return (o:GetFullName():gsub("^Players%.[^%.]+%.PlayerGui%.", "")) end
local function add(rule, tg, why, curve, at)
	local key = rule .. "|" .. tg.id
	if flagged[key] then return end
	flagged[key] = true
	counts[rule] = (counts[rule] or 0) + 1
	table.insert(findings, { rule = rule, path = tg.id, name = tg.o.Name, parent = tg.o.Parent and tg.o.Parent.Name or "", kind = tg.kind,
		why = why, curve = curve, at = at, pos = tg.kind == "part" and { math.floor(tg.o.Position.X), math.floor(tg.o.Position.Y), math.floor(tg.o.Position.Z) } or nil })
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
		if p:IsA("BasePart") and p.Transparency < 0.95 and not (skipChar and p:IsDescendantOf(skipChar)) and not p:IsA("Terrain") then snap[p] = p.Position end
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
	for p, pos in snap do if p.Parent and (p.Position - pos).Magnitude > 0.001 then moved[p] = true end end
end
local nParts = 0
for p, pos in snap do
	if moved[p] and nParts < 600 then
		nParts += 1
		table.insert(targets, { o = p, kind = "part", id = p:GetFullName() .. string.format("@%.0f,%.0f,%.0f", pos.X, pos.Y, pos.Z), s = {}, t = {}, r = {} })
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
	if g:IsA("ScreenGui") and g.Enabled and not NOTOURS[g.Name] and (not ROOTS or ROOTS[g.Name]) then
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
local rconn = RunService.RenderStepped:Connect(function()
	local now = os.clock() - start
	rframes += 1
	for _, tg in uiTargets do
		local o = tg.o
		if o.Parent then
			local c = o.AbsolutePosition + o.AbsoluteSize / 2
			table.insert(tg.s, Vector3.new(c.X, c.Y, 0))
			table.insert(tg.z, o.AbsoluteSize.Magnitude)
			table.insert(tg.t, now)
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
			table.insert(tg.s, o.Position)
			table.insert(tg.t, now)
			table.insert(tg.r, rframes) -- how many frames were drawn so far: tells a part moved on RenderStepped from one on Heartbeat
		end
	end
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
	for i = 3, n - 1 do
		if d[i] > math.max(POP, 6 * med, 4 * math.max(d[i - 1], d[i + 1])) and d[i - 1] > EPS and d[i + 1] > EPS then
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
		if onDrawn >= 3 and offDrawn <= onDrawn * 0.05 and tg.r[#s] - tg.r[1] < #s * 0.9 then
			local s2, t2 = { s[1] }, { tt[1] }
			for i = 2, #s do if tg.r[i] > tg.r[i - 1] then table.insert(s2, s[i]) table.insert(t2, tt[i]) end end
			s, tt = s2, t2
		end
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
_G.ANDResult = { findings = findings, expected = expected }
return HS:JSONEncode({ counts = counts, n = #targets + #rigs, parts = nParts, widgets = nUI, rigs = #rigs, frames = frames, drawn = rframes, seconds = os.clock() - t0 })
