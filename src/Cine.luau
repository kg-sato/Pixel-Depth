-- Cine (ReplicatedStorage.Shared.Cine): shared camera and motion helpers for the Director's Canvas pieces (vault Briefs/High-Craft
-- Animations, Transitions and Creative Bar (2026-11-29); CLAUDE.md "Creative craft bar"). Curves instead of a linear Lerp,
-- damped springs for trauma and settles, and a hero depth of field that keeps one subject crisp while the world melts behind it.
--   Cine.bezier(p0, p1, p2, p3, t)       cubic Bezier (Vector3 or number)
--   Cine.quintOut(t), backOut(t, s), smooth(t), inOut(t)
--   Cine.spring(k, damp) -> s            s.step(goal, dt) -> x, s.kick(v), s.x, s.v
--   Cine.shake(t, amp, seed) -> CFrame   smooth trauma (layered sines, no random jitter)
--   Cine.focus(subject, opt) -> h        a DepthOfFieldEffect on a subject (Vector3, BasePart, Model or function -> Vector3):
--                                        NearIntensity 0, FocusDistance and InFocusRadius follow the camera-to-subject distance
--                                        each frame; every other blur and depth of field is switched off meanwhile and given back
--                                        by h.stop(). opt: far (0.55), radius (from the distance), name. h.set(subject), h.far(x)
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local M = {}

function M.bezier(a, b, c, d, t)
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end
function M.quintOut(t) t = math.clamp(t, 0, 1) return 1 - (1 - t) ^ 5 end
function M.backOut(t, s)
	s = s or 1.70158
	t = math.clamp(t, 0, 1) - 1
	return t * t * ((s + 1) * t + s) + 1
end
function M.smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
function M.inOut(t) t = math.clamp(t, 0, 1) return t < 0.5 and 16 * t ^ 5 or 1 - (-2 * t + 2) ^ 5 / 2 end

function M.spring(k, damp)
	local s = { x = 0, v = 0 }
	k, damp = k or 180, damp or 14
	function s.step(goal, dt)
		dt = math.min(dt, 1 / 30)
		s.v += ((goal - s.x) * k - s.v * damp) * dt
		s.x += s.v * dt
		return s.x
	end
	function s.kick(v) s.v += v end
	return s
end

function M.shake(t, amp, seed)
	seed = seed or 0
	local a = amp or 0
	if a <= 0 then return CFrame.identity end
	local x = math.sin(t * 37 + seed) * 0.6 + math.sin(t * 61 + seed * 2) * 0.4
	local y = math.sin(t * 43 + seed * 3) * 0.6 + math.sin(t * 71 + seed) * 0.4
	local r = math.sin(t * 29 + seed * 5)
	return CFrame.new(x * a * 0.3, y * a * 0.3, 0) * CFrame.Angles(0, 0, math.rad(r * a * 2))
end

local function posOf(s)
	if typeof(s) == "Vector3" then return s end
	if typeof(s) == "function" then return s() end
	if typeof(s) == "Instance" then
		if s:IsA("BasePart") then return s.Position end
		if s:IsA("Model") then return s:GetPivot().Position end
	end
	return nil
end
M.posOf = posOf

local live = 0
local function showLive() -- spike/anim_doctor.luau reads a live focus as a cinematic (its hudleak and camcurve rules)
	local plr = game:GetService("Players").LocalPlayer
	if plr then plr:SetAttribute("CineLive", live) end
end
function M.focus(subject, opt)
	opt = opt or {}
	local off = {}
	local function quiet(root)
		for _, e in root:GetChildren() do
			if (e:IsA("BlurEffect") or e:IsA("DepthOfFieldEffect")) and e.Enabled and e.Name ~= "CineFocus" then e.Enabled = false off[e] = true end
		end
	end
	quiet(Lighting)
	quiet(workspace.CurrentCamera)
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name, dof.NearIntensity, dof.FarIntensity, dof.InFocusRadius, dof.FocusDistance = "CineFocus", 0, opt.far or 0.55, 8, 20
	dof.Parent = Lighting
	live += 1
	showLive()
	local h = { subject = subject, effect = dof }
	local conn = RunService.RenderStepped:Connect(function()
		quiet(Lighting) -- a modal blur made after the focus began steps aside too
		local p = posOf(h.subject)
		if not p then return end
		local d = (workspace.CurrentCamera.CFrame.Position - p).Magnitude
		dof.FocusDistance = math.clamp(d, 0, 200)
		dof.InFocusRadius = opt.radius or math.clamp(d * 0.35, 3, 14)
	end)
	function h.set(s) h.subject = s end
	function h.far(x) dof.FarIntensity = x end
	function h.stop()
		if not conn then return end
		conn:Disconnect()
		conn = nil
		dof:Destroy()
		live -= 1
		showLive()
		for e in off do if e.Parent then e.Enabled = true end end
	end
	return h
end
function M.active() return live > 0 end
-- a beat starts: spike/motion_verify.py times its 5 fps bursts from this (a player attribute; cheap, display only)
local seq = 0
function M.mark(name)
	seq += 1
	local plr = game:GetService("Players").LocalPlayer
	if plr then plr:SetAttribute("CineMark", seq .. ":" .. name) plr:SetAttribute("CineMarkAt", workspace:GetServerTimeNow()) end
end

-- a short dolly onto a town set piece (sell, refine: Gemini read them as specks from the 46-stud town camera). The scripted town
-- camera keeps running under it (it rebuilds its view every frame); this bends that view toward `at` for `dur` seconds: in over
-- 0.35 s, out over the last 0.55 s, `dist` studs from the target along the old sight line and `rise` studs higher. Town only.
function M.push(at, dur, dist, rise)
	local RS = game:GetService("RunService")
	local cam = workspace.CurrentCamera
	if cam.CameraType ~= Enum.CameraType.Scriptable then return end
	seq += 1
	local name, t0 = "CinePush" .. seq, os.clock()
	local hid = {} -- world labels and prompts round the set piece step aside while the lens is on it (Gemini ev4: the REFINERY sign sat on the pour)
	local chars = {}
	for _, pl in game:GetService("Players"):GetPlayers() do if pl.Character then chars[pl.Character] = true end end
	for _, d in workspace:GetDescendants() do
		if (d:IsA("BillboardGui") or d:IsA("ProximityPrompt")) and d.Enabled and not chars[d:FindFirstAncestorOfClass("Model")] then
			local a = d:IsA("BillboardGui") and (d.Adornee or d.Parent) or d.Parent
			local pos = a and (a:IsA("BasePart") and a.Position or a:IsA("Attachment") and a.WorldPosition)
			if pos and (pos - at).Magnitude < 16 then d.Enabled = false table.insert(hid, d) end
		end
	end
	local function restore() for _, d in hid do if d.Parent then d.Enabled = true end end table.clear(hid) end
	task.delay(dur + 0.3, function() pcall(function() RS:UnbindFromRenderStep(name) end) restore() end) -- even if the step below errors
	RS:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 55, function()
		local t = os.clock() - t0
		if t >= dur or cam.CameraType ~= Enum.CameraType.Scriptable then
			RS:UnbindFromRenderStep(name)
			restore()
			return
		end
		local k = math.min(M.quintOut(t / 0.35), M.smooth((dur - t) / 0.55))
		local back = cam.CFrame.Position - at
		if back.Magnitude < dist then return end
		cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(at + back.Unit * dist + Vector3.new(0, rise, 0), at), k)
	end)
end

-- self-check
assert(M.bezier(0, 0, 1, 1, 0.5) == 0.5 and math.abs(M.backOut(1) - 1) < 1e-6 and M.quintOut(1) == 1, "Cine: curves")
return M
