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
		if Cine then Cine.mark("sellStream") Cine.push(top, 2.1, 20, 3) end -- the town camera leans in on the stall for the stream and the geyser (Gemini 5/10: a speck from overhead)
		-- Pip's brass balance (overhaul v2 Phase 5, 2026-12-01: "selling pours glowing chunks onto a brass scale before the gold
		-- fountain"): the ore lands in the near pan, the beam tips, then the geyser bursts from the far pan
		local BRASS, side = Color3.fromRGB(216, 162, 74), Vector3.new(-fwd.Z, 0, fwd.X)
		local pivot = top + Vector3.new(0, 1.6, 0)
		local post = bit(Vector3.new(0.35, 2.4, 0.35), top + Vector3.new(0, 0.4, 0), BRASS, Enum.Material.Metal)
		local beam = bit(Vector3.new(4, 0.22, 0.22), pivot, BRASS, Enum.Material.Metal)
		beam.CFrame = CFrame.lookAt(pivot, pivot + fwd) * CFrame.Angles(0, math.pi / 2, 0)
		local pans = {}
		for k, s in { -1, 1 } do
			local pan = bit(Vector3.new(0.18, 1.6, 1.6), pivot + side * s * 1.8 - Vector3.new(0, 0.9, 0), BRASS, Enum.Material.Metal)
			pan.Shape, pan.CFrame = Enum.PartType.Cylinder, CFrame.new(pan.Position) * CFrame.Angles(0, 0, math.pi / 2)
			pans[k] = pan
		end
		local function tip(a) -- the beam turns about the pivot; the pans hang level under its ends
			beam.CFrame = CFrame.lookAt(pivot, pivot + fwd) * CFrame.Angles(0, 0, a) * CFrame.Angles(0, math.pi / 2, 0)
			for k, s in { -1, 1 } do
				local e = pivot + (CFrame.fromAxisAngle(fwd, a) * (side * s * 1.8))
				pans[k].CFrame = CFrame.new(e - Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			end
		end
		tip(0)
		local tipT0 = os.clock() + 0.45
		local tipConn = RunService.RenderStepped:Connect(function()
			local u = math.clamp((os.clock() - tipT0) / 0.25, 0, 1)
			tip(-0.22 * (1 - (1 - u) ^ 3) + 0.04 * math.sin(math.min(u, 1) * math.pi * 3) * (1 - u))
		end)
		task.delay(3.2, function()
			tipConn:Disconnect()
			for _, q in { post, beam, pans[1], pans[2] } do TweenService:Create(q, TweenInfo.new(0.4), { Transparency = 1 }):Play() end
			task.delay(0.45, function() post:Destroy() beam:Destroy() pans[1]:Destroy() pans[2]:Destroy() end)
		end)
		local into = pans[1].Position + Vector3.new(0, 0.4, 0)
		for i = 1, 9 do -- the ore leaves the pack in a stream and pours into the near pan
			task.delay(i * 0.05, function()
				local cube = bit(Vector3.new(0.5, 0.5, 0.5), h.Position, cols[(i - 1) % #cols + 1], Enum.Material.Neon)
				arc(cube, h.Position + Vector3.new(0, 1.5, 0), into, 4 + (i % 3), 0.42, 9)
			end)
		end
		task.delay(0.62, function() -- the fountain
			E.sfx("coin", 1.2)
			if E.shake then E.shake(0.25) end
			if E.burst then E.burst(top, Vector3.yAxis, Color3.fromRGB(255, 214, 107), 26) end
			if Cine then Cine.mark("sellGeyser") end
			local gush = bit(Vector3.new(3, 3.4, 3.4), top, Color3.fromRGB(255, 226, 130), Enum.Material.Neon) -- a fat gold gush that shoots up and thins (a 14-stud pillar read as a laser: Gemini p5)
			gush.Shape, gush.Transparency, gush.CFrame = Enum.PartType.Cylinder, 0.35, CFrame.new(top + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			TweenService:Create(gush, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(9, 1.3, 1.3), CFrame = CFrame.new(top + Vector3.new(0, 5.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Transparency = 1 }):Play()
			local mass = bit(Vector3.new(1.2, 5, 5), top, Color3.fromRGB(255, 196, 90), Enum.Material.Neon) -- the spray's body round the jet's foot
			mass.Shape, mass.Transparency, mass.CFrame = Enum.PartType.Cylinder, 0.78, CFrame.new(top + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2) -- 0.5 swallowed the stall in a solid yellow ball (Gemini ev2)
			TweenService:Create(mass, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.new(3.4, 10, 10), CFrame = CFrame.new(top + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Transparency = 1 }):Play()
			local glow = Instance.new("PointLight") -- gold light on the stall and the street
			glow.Color, glow.Range, glow.Brightness, glow.Shadows = Color3.fromRGB(255, 200, 90), 20, 3, false -- 7 over 26 studs washed the stall roof white (ev1 sheet)
			glow.Parent = mass
			TweenService:Create(glow, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 }):Play()
			task.delay(0.62, function() gush:Destroy() mass:Destroy() end)
			do -- the amount rises over the stall in the world, where the coins are
				local bb = Instance.new("BillboardGui")
				bb.Size, bb.StudsOffsetWorldSpace, bb.AlwaysOnTop, bb.LightInfluence, bb.Adornee = UDim2.fromOffset(220, 60), Vector3.new(0, 7, 0), true, 0, gush -- up in the open sky over the geyser (Gemini ev4: it stacked on the stall's sign)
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
			local pile = Instance.new("Model") -- one dark rim round every coin: gold on the warm cobbles read as nothing (Gemini ev4)
			pile.Name, pile.Parent = "SellCoins", workspace:FindFirstChild("ClientFX") or workspace
			local ph = Instance.new("Highlight")
			ph.FillTransparency, ph.OutlineColor, ph.OutlineTransparency, ph.DepthMode, ph.Parent = 1, Color3.fromRGB(70, 34, 8), 0.1, Enum.HighlightDepthMode.Occluded, pile
			task.delay(3.4, function() pile:Destroy() end) -- after the last coin has faded
			for i = 1, 20 do -- the column: straight up, then a rain that piles round the stall's foot
				task.delay(i * 0.03, function()
					local coin = bit(Vector3.new(0.3, 1.8, 1.8), top, Color3.fromRGB(255, 220, 110), Enum.Material.Neon) -- big enough to read from the town's high camera (1.1 was a speck in p4v)
					coin.Shape, coin.Parent = Enum.PartType.Cylinder, pile
					local a = i * 2.39
					local land = top + Vector3.new(math.cos(a) * (1.2 + i % 3 * 0.5), -0.4 + (i % 3) * 0.22, math.sin(a) * (1.2 + i % 3 * 0.5))
					arc(coin, top + Vector3.new(0, 0.3, 0), land, 12 + (i % 5) * 2, 0.9 + (i % 3) * 0.1, 18, function()
						if i == 1 and Cine then Cine.mark("sellPile") end
						coin.CFrame = CFrame.new(land) * CFrame.Angles(0, a, math.pi / 2 + (i % 2) * 0.2) -- lies flat in the pile, then fades
						TweenService:Create(coin, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.9), { Transparency = 1 }):Play()
						task.delay(1.25, function() coin:Destroy() end)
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
