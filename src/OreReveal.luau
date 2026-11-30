-- OreReveal (ReplicatedStorage.Shared.OreReveal), started by PixelClient. Master Directive v16 4.3 (the DgCswwMoMLG reference):
-- the first time a player ever cracks a layer's rarest ore (the server checks the Codex and sends Fx "oreReveal" once), a short
-- escalation stinger plays (2.5 s, skipped by any click, tap or key): the biome tag slides in, then a 3D crystal rises in a shaft
-- of its light in front of the eyes (Director's Canvas pass 4: beats in the play function) and its name lands in its own colour
-- with its tier (RARE, MYTHIC from the fifth layer, SECRET for the Worldheart). Every later find stays instant. Display only.
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local M = {}
local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(20, 12, 32)

local function tw(o, t, props, style, dir)
	local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play()
	return x
end

function M.start(E)
	local pg = E.plr:WaitForChild("PlayerGui")
	local busy, waiting = false, {}
	local play
	local function nextUp()
		busy = false
		local w = table.remove(waiting, 1)
		if w then play(table.unpack(w)) end
	end
	function play(layerName, oreName, color, tier)
		if busy then table.insert(waiting, { layerName, oreName, color, tier }) return end
		busy = true
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "OreReveal", 60, true, false
		gui.Parent = pg
		local done = false
		local function finish()
			if done then return end
			done = true
			for _, o in gui:GetDescendants() do
				if o:IsA("TextLabel") then tw(o, 0.2, { TextTransparency = 1, TextStrokeTransparency = 1 })
				elseif o:IsA("Frame") then tw(o, 0.2, { BackgroundTransparency = 1 }) end
			end
			task.delay(0.25, function() gui:Destroy() nextUp() end)
		end
		local skip = UIS.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.Keyboard then finish() end
		end)
		gui.Destroying:Connect(function() skip:Disconnect() end)
		local function label(txt, size, pos, col, z)
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency, l.Font, l.TextScaled, l.Text, l.TextColor3, l.ZIndex = 1, FONT, true, txt, col, z or 3
			l.Size, l.Position, l.AnchorPoint = size, pos, Vector2.new(0.5, 0.5)
			l.TextStrokeColor3, l.TextStrokeTransparency = INK, 0
			l.Parent = gui
			return l
		end
		-- 1. the biome tag slides in from the left
		local tag = label(string.upper(layerName), UDim2.fromScale(0.34, 0.05), UDim2.fromScale(-0.2, 0.3), Color3.fromRGB(236, 224, 255))
		tw(tag, 0.3, { Position = UDim2.fromScale(0.5, 0.3) }, Enum.EasingStyle.Back)
		task.wait(0.3)
		if done then return end
		-- 2-4 (Director's Canvas pass 4, 2026-11-29: the flat ring and black dot were banned stubs). Beats: "Light from below"
		-- (oreShaft: a shaft of the ore's light rises in front of the eyes, the view narrows 70 -> 58 and focuses on it) ->
		-- "Crystal rises" (oreCrystal: a faceted crystal, a glowing core in a glass shell with two side shards, dips then lifts
		-- and spins up on a Back overshoot, biome motes orbit it) -> "Its name lands" (oreName: the name pops in its own colour,
		-- the crystal holds and slowly turns) -> settle (it all fades, the view springs back). Skipped by any click, tap or key.
		local cam = workspace.CurrentCamera
		local okC, Cine = pcall(function() return require(script.Parent:WaitForChild("Cine", 3)) end)
		if not okC then Cine = nil end
		local base = cam.CFrame * CFrame.new(0, -0.6, -7)
		base = CFrame.new(base.Position) * CFrame.Angles(0, math.atan2(-cam.CFrame.LookVector.X, -cam.CFrame.LookVector.Z), 0)
		local set = Instance.new("Folder")
		set.Name = "OreRevealSet"
		set.Parent = workspace:FindFirstChild("ClientFX") or workspace
		local function part(sz, cf, col, mat, tr, shape)
			local q = Instance.new("Part")
			q.Size, q.CFrame, q.Color, q.Material, q.Transparency = sz, cf, col, mat or Enum.Material.Neon, tr or 0
			if shape then q.Shape = shape end
			q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
			q.Parent = set
			return q
		end
		local shaft = part(Vector3.new(16, 2.4, 2.4), base * CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon, 1, Enum.PartType.Cylinder)
		local core = part(Vector3.new(0.7, 1.5, 0.7), base, color:Lerp(Color3.new(1, 1, 1), 0.35))
		local shell = part(Vector3.new(1.15, 2.2, 1.15), base, color, Enum.Material.Glass, 0.3)
		local shardA = part(Vector3.new(0.4, 1.0, 0.4), base, color, Enum.Material.Glass, 0.25)
		local shardB = part(Vector3.new(0.35, 0.8, 0.35), base, color, Enum.Material.Glass, 0.25)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = color, 12, 0, false
		light.Parent = core
		local motes = {}
		for i = 1, 10 do motes[i] = part(Vector3.one * (0.12 + (i % 3) * 0.05), base, i % 3 == 0 and Color3.fromRGB(236, 224, 255) or color, Enum.Material.Neon, 1) end
		local focus = Cine and Cine.focus(function() return core.Position end, { far = 0.6 })
		local fov0, t0, beat = cam.FieldOfView, os.clock(), 0
		local RS = game:GetService("RunService")
		local bind = "OreReveal" .. tostring(t0)
		local function cleanup()
			pcall(function() RS:UnbindFromRenderStep(bind) end)
			if focus then focus.stop() focus = nil end
			cam.FieldOfView = fov0
			if set.Parent then set:Destroy() end
		end
		gui.Destroying:Connect(cleanup)
		RS:BindToRenderStep(bind, Enum.RenderPriority.Camera.Value + 60, function()
			local t = os.clock() - t0
			local b = (t < 0.45 and 1) or (t < 1.15 and 2) or 3
			if b ~= beat then beat = b if Cine then Cine.mark(({ "oreShaft", "oreCrystal", "oreName" })[b]) end end
			local k = math.clamp(t / 0.45, 0, 1)
			shaft.Transparency = 1 - 0.6 * (Cine and Cine.smooth(k) or k) + (t > 2.0 and math.clamp((t - 2.0) / 0.3, 0, 1) * 0.4 or 0)
			light.Brightness = 4 * math.min(1, t / 0.45)
			local rise -- anticipation: a dip, then the lift with an overshoot, then a slow float
			if t < 0.45 then rise = -0.6 - 0.2 * math.sin(k * math.pi)
			elseif t < 1.15 then rise = -0.6 + 1.8 * (Cine and Cine.backOut((t - 0.45) / 0.7, 1.7) or (t - 0.45) / 0.7)
			else rise = 1.2 + math.sin((t - 1.15) * 2.2) * 0.08 end
			local spin = t < 1.15 and (t * 6) or (1.15 * 6 + (t - 1.15) * 0.8)
			local c = base * CFrame.new(0, rise, 0) * CFrame.Angles(0, spin, 0)
			core.CFrame = c * CFrame.Angles(0, math.rad(45), 0)
			shell.CFrame = c
			shardA.CFrame = c * CFrame.new(0.75, -0.45, 0.1) * CFrame.Angles(0, 0, math.rad(-28))
			shardB.CFrame = c * CFrame.new(-0.7, -0.55, -0.15) * CFrame.Angles(0, 0, math.rad(32))
			for i, m in motes do
				local a = i * (math.pi * 2 / 10) + t * 1.6
				m.CFrame = base * CFrame.new(math.cos(a) * 1.8, rise - 0.6 + math.sin(t * 2 + i) * 0.35, math.sin(a) * 1.8)
				m.Transparency = t < 0.45 and 1 or math.max(0.1, 1 - (t - 0.45) * 3)
			end
			local u = math.clamp((t - 0.2) / 0.6, 0, 1)
			cam.FieldOfView = fov0 - 12 * (Cine and Cine.smooth(u) or u) * (1 - math.clamp((t - 2.0) / 0.35, 0, 1))
		end)
		task.wait(1.15)
		if done then return end
		E.sfx("pop", 0.7)
		local name = label(string.upper(oreName), UDim2.fromScale(0.5, 0.09), UDim2.fromScale(0.5, 0.7), color, 5)
		local pill = label("FIRST " .. tier .. " FIND", UDim2.fromScale(0.26, 0.04), UDim2.fromScale(0.5, 0.78), tier == "SECRET" and Color3.new(1, 1, 1) or Color3.fromRGB(255, 212, 92), 5)
		local sc = Instance.new("UIScale") sc.Scale = 0.6 sc.Parent = name
		tw(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		pill.TextTransparency = 1
		tw(pill, 0.25, { TextTransparency = 0 })
		task.delay(1.3, finish)
	end
	M.play = play
	E.R.Fx.OnClientEvent:Connect(function(kind, layerName, oreName, color, tier)
		if kind ~= "oreReveal" then return end
		task.delay(1.2, play, layerName, oreName, color, tier) -- after the ore card lands
	end)
	E.plr:GetAttributeChangedSignal("DevOreReveal"):Connect(function() -- Studio test hook: plays the Worldheart reveal
		if E.plr:GetAttribute("DevOreReveal") then play("The Great Gap", "Worldheart", Color3.fromRGB(255, 222, 124), "SECRET") end
	end)
end

return M
