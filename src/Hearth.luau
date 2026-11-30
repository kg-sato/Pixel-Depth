-- Hearth (ReplicatedStorage.Shared.Hearth), started by PixelClient. The hearthstone (Next Systems Plan, phase B, 2026-11-13):
-- the wheel's HOME slot (it replaces WARDROBE in the caves) asks the server for a hold; a mint ring fills for C.HOME.hold
-- seconds under a jelly HOME while you stand still, then the server moves you to the nearest camp landing with nothing lost.
-- Walking away or a busy moment cancels it. The server (ServerScriptService.Travel) keeps the clock of the hold and the
-- cooldown and refuses on a ride, in a minigame, in a boss fight and while a Gloomling holds you. This module only draws.
-- The recall ritual (Director's Canvas pass 1, 2026-11-29; marks hearthGather, hearthVortex, hearthStomp):
--   1 Gather (0-1 s, "Lantern gathers"): eighteen embers wake round the feet, a gold light grows under them, the view pulls in.
--   2 Vortex (1 s to the end of the hold, "Embers swirl up"): the embers spiral up, faster and tighter; the light breathes.
--   3 Snap (the server's done, "Snap home"): at the new camp a gold ring rolls out, the embers burst, the view kicks out 10
--     degrees on a Back ease and settles (anticipation = the pull-in, action = the snap, hold = the ring's first 0.12 s,
--     follow-through = the ember burst falling away). Camera: field of view only (first person keeps its own aim), bound
--     after the camera step. Studio test hook: player attribute DevHearth = true plays the ritual alone (no travel).
local RunService = game:GetService("RunService")
local M = {}

local function stack4(col) pcall(function() local ch = game.Players.LocalPlayer.Character local h = ch and ch:FindFirstChild("HumanoidRootPart") if h then require(script.Parent:WaitForChild("Stack4FX")).play(h.Position - Vector3.new(0, 2.9, 0), col) end end) end -- the 4-layer VFX at the feet (v16 3.2)
function M.start(E)
	local C, plr, hook, new = E.C, E.plr, E.vmHook, E.new
	local R = E.R:WaitForChild("Travel", 10)
	if not R or not C.HOME then return end
	local Radial = require(script.Parent:WaitForChild("Radial"))
	local MINT = Color3.fromRGB(120, 255, 200)
	local box = new("Frame", E.gui, { Name = "Hearth", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.11, 0.11), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Visible = false, ZIndex = 40 })
	local scale = new("UIScale", box, { Scale = 1 })
	local ring = Radial.arc(box, { name = "HoldRing", thick = 0.13, color = MINT, track = Color3.fromRGB(30, 21, 58), trackTransparency = 0.25, z = 41, value = 0 })
	local label = E.text(box, "HOME", UDim2.fromScale(2.4, 0.42), UDim2.fromScale(0.5, 1.25), Vector2.new(0.5, 0.5), MINT) -- round the crosshair; the label ends over the toast lane (0.655)
	label.Name, label.Font, label.ZIndex = "Label", E.HEAD or label.Font, 41
	local flash = new("CanvasGroup", E.gui, { Name = "HearthFlash", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = -1 }) -- directive v14: an edge wash under the HUD (it bleached the top bar at z 90), the middle stays clear
	for k = 0, 1 do
		local f = new("Frame", flash, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(200, 255, 232), BackgroundTransparency = 0, BorderSizePixel = 0 })
		new("UIGradient", f, { Rotation = k * 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.22, 1), NumberSequenceKeypoint.new(0.78, 1), NumberSequenceKeypoint.new(1, 0) }) })
	end
	local coolUntil, hold = 0, nil -- hold = { t0, secs, p }
	local Cine = require(script.Parent:WaitForChild("Cine"))
	local cam = workspace.CurrentCamera
	local GOLD, PALE = Color3.fromRGB(255, 176, 80), Color3.fromRGB(255, 236, 196)
	local fx
	local function fxStop()
		if not fx then return end
		RunService:UnbindFromRenderStep("HearthPull")
		cam.FieldOfView = fx.base
		fx.anchor:Destroy() -- the embers, the ring and the light hang under it
		fx = nil
	end
	local function fxBegin(secs)
		fxStop()
		local h = E.hrp()
		if not h then return end
		local anchor = new("Folder", workspace:FindFirstChild("ClientFX") or workspace, { Name = "HearthRitual" })
		local core = new("Part", anchor, { Name = "Core", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = CFrame.new(h.Position - Vector3.new(0, 2.6, 0)) })
		local light = new("PointLight", core, { Color = GOLD, Range = 14, Brightness = 0, Shadows = false })
		local embers = {}
		for i = 1, 18 do
			table.insert(embers, new("Part", anchor, { Name = "Ember", Size = Vector3.one * (0.28 + (i % 3) * 0.1), Material = Enum.Material.Neon, Color = i % 4 == 0 and PALE or GOLD,
				Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, CFrame = core.CFrame }))
		end
		fx = { anchor = anchor, core = core, light = light, embers = embers, t0 = os.clock(), secs = secs, base = cam.FieldOfView, vortex = false }
		Cine.mark("hearthGather")
		RunService:BindToRenderStep("HearthPull", Enum.RenderPriority.Camera.Value + 60, function()
			if not fx then return end
			local hh = E.hrp()
			local c = hh and (hh.Position - Vector3.new(0, 2.6, 0)) or fx.core.Position
			fx.core.CFrame = CFrame.new(c)
			if fx.snapT then -- 3 Snap: hold the ring a beat, then the kick out and the burst
				local u = os.clock() - fx.snapT
				local kick = u < 0.12 and u / 0.12 or 1 - Cine.backOut(math.clamp((u - 0.12) / 0.35, 0, 1), 1.6)
				cam.FieldOfView = fx.base + 10 * kick
				fx.light.Brightness = 9 * math.max(0, 1 - u / 0.6)
				if fx.ring then
					local k = math.clamp(u / 0.6, 0, 1)
					fx.ring.Size = Vector3.new(0.25, 2 + Cine.quintOut(k) * 18, 2 + Cine.quintOut(k) * 18)
					fx.ring.CFrame = CFrame.new(c + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2)
					fx.ring.Transparency = 0.05 + 0.95 * k
				end
				for i, e in fx.embers do
					local a = i * (math.pi * 2 / 18)
					local out = Vector3.new(0, 3.2, 0) + Vector3.new(math.cos(a), 0.6 + (i % 3) * 0.25, math.sin(a)) * (2.8 + Cine.quintOut(math.clamp(u / 0.5, 0, 1)) * 7) -- bursting from eye height, starting clear of the lens (1.2 put big cubes in the camera, p1c)
					e.CFrame = CFrame.new(c + out - Vector3.new(0, u * u * 6, 0)) * CFrame.Angles(u * 9, u * 6, 0)
					e.Transparency = math.clamp(u / 0.65, 0, 1)
				end
				if u >= 0.75 then fxStop() end
				return
			end
			local t = os.clock() - fx.t0
			local k = math.clamp(t / fx.secs, 0, 1)
			if t >= 1 and not fx.vortex then fx.vortex = true Cine.mark("hearthVortex") end
			fx.light.Brightness = 6 * Cine.smooth(math.min(t, 1)) * (0.85 + 0.15 * math.sin(t * 9))
			local ahead = hh and (hh.CFrame.LookVector * Vector3.new(1, 0, 1)) or Vector3.zero -- the spiral stands in front of the eyes (first person looks ahead, not down)
			ahead = ahead.Magnitude > 0.1 and ahead.Unit * 2.8 or Vector3.zero
			for i, e in fx.embers do -- 1 Gather, 2 Vortex: a spiral that rises, quickens and tightens
				local a = t * (2.5 + 4 * k) + i * (math.pi * 2 / 18)
				local r = 2.2 - 1.5 * Cine.smooth(k)
				local y = 1.2 + ((i / 18 + t * 0.35) % 1) * (1.2 + 4 * k)
				e.CFrame = CFrame.new(c + ahead + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)) * CFrame.Angles(a, a * 0.7, 0)
				e.Transparency = math.max(0.05, 1 - t * 2.5)
			end
			cam.FieldOfView = fx.base - 8 * Cine.smooth(k)
		end)
	end
	local function fxSnap()
		if not fx or fx.snapT then return end
		Cine.mark("hearthStomp")
		fx.snapT = os.clock()
		for _, e in fx.embers do e.Size = e.Size * 0.6 end -- small sparks for the burst
		fx.ring = new("Part", fx.anchor, { Name = "SnapRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = GOLD, Size = Vector3.new(0.25, 2, 2),
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, CFrame = fx.core.CFrame })
	end
	if game:GetService("RunService"):IsStudio() then -- test hook (spike/motion_verify.py hearth): the ritual alone, no travel
		plr:GetAttributeChangedSignal("DevHearth"):Connect(function()
			if not plr:GetAttribute("DevHearth") then return end
			plr:SetAttribute("DevHearth", nil)
			fxBegin(3)
			task.delay(3, fxSnap)
		end)
	end

	local function stop(tell)
		if fx and not fx.snapT then fxStop() end -- a cancelled hold drops the ritual (a finished one plays its snap out)
		hook.homeHolding = false -- always: after a full ring hold is already nil, and an early return left every world prompt off for good (2026-11-23: the tour could not open a deposit after HOME)
		if not hold then return end
		hold = nil
		box.Visible = false
		if tell then R:FireServer("homeStop") end
	end
	hook.home = function()
		if hold then return end
		R:FireServer("home")
	end
	hook.homeWhy = function()
		local left = coolUntil - os.clock()
		return left > 0 and string.format("%d:%02d", left // 60, left % 60) or nil
	end

	E.R.Fx.OnClientEvent:Connect(function(kind, what, a)
		if kind ~= "home" or plr:GetAttribute("DevRawHearth") then return end -- test hook: spike/travel_test.py sends every message itself
		if what == "go" then
			local h = E.hrp()
			hold = { t0 = os.clock(), secs = a, p = h and h.Position }
			hook.homeHolding = true -- the world prompts step back while the ring fills
			ring.set(0)
			scale.Scale = 0.6
			box.Visible = true
			E.tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			E.sfx("open", 1.4)
			fxBegin(a)
		elseif what == "done" then
			fxSnap()
			stack4(GOLD)
			stop(false)
			coolUntil = os.clock() + a
			flash.GroupTransparency, flash.Visible = 0.62, true -- directive v14: a soft mint wash at the edges (it was a 0.1 full-screen whiteout)
			E.tween(flash, 0.45, { GroupTransparency = 1 })
			task.delay(0.5, function() flash.Visible = false end)
			E.sfx("land", 0.8)
			E.toast("BACK AT CAMP  ·  ORE IS SAFE HERE", MINT, true) -- says where: HOME SAFE left players unsure if it meant town (Gemini full1120s)
		elseif what == "no" then
			stop(false)
			if type(a) == "number" then
				coolUntil = os.clock() + a
				E.toast(string.format("HOME READY IN %d:%02d", a // 60, a % 60), MINT)
			else
				E.toast(string.upper(tostring(a)), MINT)
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not hold then return end
		local h = E.hrp()
		local k = (os.clock() - hold.t0) / hold.secs
		if not h or not hold.p or (h.Position - hold.p).Magnitude > C.HOME.still - 2 or not plr:GetAttribute("InCave") or plr:GetAttribute("GrabbedUntil") or E.cave.mgBusy then
			stop(true)
			E.toast("HOME CANCELLED", MINT)
			return
		end
		ring.set(math.min(k, 1))
		if k >= 1 then
			hold = nil -- the ring stays full until the server answers
			R:FireServer("homeEnd")
			task.delay(1.5, function() if not hold then box.Visible = false hook.homeHolding = false end end) -- and the prompts come back even if no answer arrives
		end
	end)
end

return M
