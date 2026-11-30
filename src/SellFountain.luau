-- SellFountain (ReplicatedStorage.Shared.SellFountain), started by PixelClient. Directive v9 (2026-11-13), cutscene 5: selling
-- is seen in the world. When the server says ore was sold (Fx "sold"), glowing ore cubes arc from the player into the
-- nearest sell station and a fountain of coins bursts up out of it. Display only: the server has already paid. Left out with
-- the Fast cutscenes setting (attribute FastCine).
-- Director's Canvas pass 4 (2026-11-29), marks sellStream and sellGeyser: the fountain became a geyser. A gold ring rushes out
-- over the stall, a column of coins shoots 9 to 13 studs straight up for half a second and rains back down round it, then the
-- spray of the old fountain; more coins for a bigger sale (14 to 30, on a log scale of the gold).
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local M = {}

function M.start(E)
	local plr = E.plr
	local folder = Instance.new("Folder")
	folder.Name = "SellFX"
	folder.Parent = workspace
	local function bit(size, pos, color, mat)
		local p = Instance.new("Part")
		p.Size, p.Position, p.Color, p.Material, p.Anchored = size, pos, color, mat, true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = folder
		return p
	end
	local Cine
	do local ok, m = pcall(function() return require(script.Parent:WaitForChild("Cine", 3)) end) if ok then Cine = m end end
	local function arc(p, from, to, height, secs, spin, done)
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local k = (os.clock() - t0) / secs
			if k >= 1 or not p.Parent then
				conn:Disconnect()
				if done then done() else p:Destroy() end
				return
			end
			p.CFrame = CFrame.new(from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * height, 0)) * CFrame.Angles(k * spin, k * spin * 0.7, 0)
		end)
	end
	E.R.Fx.OnClientEvent:Connect(function(kind, gold, _, moved)
		if kind ~= "sold" or plr:GetAttribute("FastCine") or type(gold) ~= "number" or gold <= 0 then return end
		local h = E.hrp()
		if not h then return end
		local stall, best = nil, 60
		for _, d in workspace:FindFirstChild("Hub") and workspace.Hub:GetDescendants() or {} do
			if d:IsA("BasePart") and d:GetAttribute("Station") == "sell" then
				local m = (d.Position - h.Position).Magnitude
				if m < best then stall, best = d, m end
			end
		end
		if not stall then return end
		local fwd = (h.Position - stall.Position) * Vector3.new(1, 0, 1)
		fwd = fwd.Magnitude > 0.1 and fwd.Unit or Vector3.zAxis
		local top = stall.Position + fwd * 4.5 + Vector3.new(0, stall.Size.Y / 2 + 0.6, 0) -- out in front of the counter: from the stall's middle (p4v) and 2.5 studs out (p4z) the column rose through its roof
		local cols = {}
		for key in moved or {} do
			local L, idx = string.match(tostring(key), "^(%d+)%.(%d+)$")
			local ore = L and E.C.LAYERS[tonumber(L)] and E.C.LAYERS[tonumber(L)][4][tonumber(idx)]
			if ore then table.insert(cols, ore[2]) end
		end
		if #cols == 0 then cols = { Color3.fromRGB(150, 110, 255), Color3.fromRGB(120, 232, 255) } end
		if Cine then Cine.mark("sellStream") end
		for i = 1, 9 do -- the ore leaves the pack in a stream
			task.delay(i * 0.05, function()
				local cube = bit(Vector3.new(0.7, 0.7, 0.7), h.Position, cols[(i - 1) % #cols + 1], Enum.Material.Neon)
				arc(cube, h.Position + Vector3.new(0, 1.5, 0), top, 4 + (i % 3), 0.42, 9)
			end)
		end
		task.delay(0.62, function() -- the fountain
			E.sfx("coin", 1.2)
			if E.shake then E.shake(0.25) end
			if E.burst then E.burst(top, Vector3.yAxis, Color3.fromRGB(255, 214, 107), 26) end
			if Cine then Cine.mark("sellGeyser") end
			local gush = bit(Vector3.new(2, 2.6, 2.6), top, Color3.fromRGB(255, 226, 130), Enum.Material.Neon) -- a short gold gush that shoots up and thins (a 14-stud pillar read as a laser: Gemini p5)
			gush.Shape, gush.Transparency, gush.CFrame = Enum.PartType.Cylinder, 0.25, CFrame.new(top + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			TweenService:Create(gush, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(8, 0.4, 0.4), CFrame = CFrame.new(top + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Transparency = 1 }):Play()
			task.delay(0.47, function() gush:Destroy() end)
			do -- the amount rises over the stall in the world, where the coins are
				local bb = Instance.new("BillboardGui")
				bb.Size, bb.StudsOffsetWorldSpace, bb.AlwaysOnTop, bb.LightInfluence, bb.Adornee = UDim2.fromOffset(220, 60), Vector3.new(0, 3, 0), true, 0, gush
				local tl = Instance.new("TextLabel")
				tl.Size, tl.BackgroundTransparency, tl.Font, tl.TextScaled = UDim2.fromScale(1, 1), 1, Enum.Font.FredokaOne, true
				tl.Text, tl.TextColor3, tl.TextStrokeTransparency, tl.TextStrokeColor3 = "+" .. (E.commas and E.commas(gold) or tostring(gold)), Color3.fromRGB(255, 220, 110), 0, Color3.fromRGB(60, 30, 10)
				tl.Parent = bb
				local anchor = bit(Vector3.new(0.1, 0.1, 0.1), top, Color3.new(), Enum.Material.SmoothPlastic)
				anchor.Transparency = 1
				bb.Adornee, bb.Parent = anchor, anchor
				TweenService:Create(anchor, TweenInfo.new(1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = top + Vector3.new(0, 4, 0) }):Play()
				TweenService:Create(tl, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				task.delay(1.25, function() anchor:Destroy() end)
			end
			local cam = workspace.CurrentCamera
			if cam.CameraType == Enum.CameraType.Scriptable then -- the town camera punches in on the burst, then eases back
				local fov0, t0 = cam.FieldOfView, os.clock()
				task.spawn(function()
					while os.clock() - t0 < 0.8 do
						local t = os.clock() - t0
						cam.FieldOfView = fov0 - 7 * math.min(t / 0.08, 1) * (1 - math.clamp((t - 0.08) / 0.7, 0, 1)) ^ 2
						task.wait()
					end
					cam.FieldOfView = fov0
				end)
			end
			local ring = bit(Vector3.new(0.2, 2, 2), top, Color3.fromRGB(255, 214, 107), Enum.Material.Neon)
			ring.Shape, ring.CFrame = Enum.PartType.Cylinder, CFrame.new(top) * CFrame.Angles(0, 0, math.pi / 2)
			TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, 12, 12), Transparency = 1 }):Play()
			task.delay(0.52, function() ring:Destroy() end)
			local n = math.clamp(math.floor(14 + 4 * math.log10(gold)), 14, 30)
			for i = 1, 12 do -- the column: straight up, then a rain round the stall
				task.delay(i * 0.04, function()
					local coin = bit(Vector3.new(0.25, 1.5, 1.5), top, Color3.fromRGB(255, 220, 110), Enum.Material.Neon) -- big enough to read from the town's high camera (1.1 was a speck in p4v)
					coin.Shape = Enum.PartType.Cylinder
					local a = i * 2.39
					local land = top + Vector3.new(math.cos(a) * (1.5 + i % 4 * 0.6), -0.4, math.sin(a) * (1.5 + i % 4 * 0.6))
					arc(coin, top + Vector3.new(0, 0.3, 0), land, 9 + (i % 5), 0.9 + (i % 3) * 0.1, 18, function()
						TweenService:Create(coin, TweenInfo.new(0.2), { Transparency = 1 }):Play()
						task.delay(0.22, function() coin:Destroy() end)
					end)
				end)
			end
			for i = 1, n do
				local a = i / n * math.pi * 2
				local coin = bit(Vector3.new(0.14, 0.8, 0.8), top, Color3.fromRGB(255, 205, 80), Enum.Material.Neon)
				coin.Shape = Enum.PartType.Cylinder
				local out = top + Vector3.new(math.cos(a) * (2.2 + i % 3), 0.2, math.sin(a) * (2.2 + i % 3))
				arc(coin, top, out, 5.5 + (i % 4) * 0.8, 0.75 + (i % 3) * 0.08, 14, function()
					TweenService:Create(coin, TweenInfo.new(0.25), { Transparency = 1, Size = Vector3.new(0.05, 0.3, 0.3) }):Play()
					task.delay(0.27, function() coin:Destroy() end)
				end)
			end
		end)
	end)
end

return M
