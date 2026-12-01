-- Sonar (ReplicatedStorage.Shared.Sonar), started by PixelClient. Cave utility: press T in the caves and the pickaxe
-- taps the rock. A luminous wave runs out over the floor from the player; every ore deposit within 50 studs lights up through the rock
-- for 5 seconds (Highlight, AlwaysOnTop). Client only: it reveals what the player can already see on the server, so it
-- pays nothing and needs no remote. Cooldown 12 s. Q is the minecart lift key in the mine, so the sonar uses T.
local M = {}

local RANGE, SHOW, COOLDOWN = 50, 5, 12

function M.start(E)
	local UIS, RunService = game:GetService("UserInputService"), game:GetService("RunService")
	local plr = E.plr
	local MINT = Color3.fromRGB(127, 220, 180)
	local readyAt = 0

	local function deposits()
		local out = {}
		local caves = workspace:FindFirstChild("Caves")
		local folder = caves and caves:FindFirstChild("Deposits")
		if folder then
			for _, d in folder:GetChildren() do
				if d:IsA("Model") and d.PrimaryPart then table.insert(out, d) end
			end
		end
		return out
	end

	local function pulse(origin)
		local folder = workspace:FindFirstChild("Sonar") or Instance.new("Folder")
		folder.Name, folder.Parent = "Sonar", workspace
		local shell = Instance.new("Part")
		-- a flat disc at foot height: a ball (also with inward faces) did not draw for a player standing inside it
		shell.Name, shell.Shape, shell.Material = "Shell", Enum.PartType.Cylinder, Enum.Material.Neon
		shell.Color = MINT
		shell.Anchored, shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.CastShadow = true, false, false, false, false
		shell.Transparency = 0.86
		local at = CFrame.new(origin - Vector3.new(0, 2.7, 0)) * CFrame.Angles(0, 0, math.rad(90))
		shell.Size, shell.CFrame = Vector3.new(0.15, 2, 2), at
		local light = Instance.new("PointLight")
		light.Color, light.Shadows, light.Brightness, light.Range = MINT, false, 2, 8
		light.Parent = shell
		shell.Parent = folder
		local t0, dur = os.clock(), plr:GetAttribute("DevSonarSlow") or 1.4 -- Studio hook: a slow pulse for captures
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local k = (os.clock() - t0) / dur
			if k >= 1 then
				conn:Disconnect()
				shell:Destroy()
				return
			end
			local r = 2 + (RANGE * 2 + 6) * (1 - (1 - k) ^ 2)
			shell.Size, shell.CFrame = Vector3.new(0.15, r, r), at
			shell.Transparency = 0.86 + 0.14 * k
			light.Range, light.Brightness = math.min(60, 8 + r / 2), 2 * (1 - k)
		end)
	end

	-- the wave lights each vein as it reaches it (overnight 2026-12-01, feature 1 "X-ray sonar"): nearer veins first, rare ore in
	-- gold, and the nearest unlit brazier (ServerScriptService.Braziers) answers with an amber outline so you know where light is
	local GOLD, AMBER = Color3.fromRGB(255, 206, 96), Color3.fromRGB(255, 150, 60)
	local function glowOn(target, fill, edge, at)
		task.delay(at, function()
			if not target.Parent then return end
			local h = Instance.new("Highlight")
			h.Name, h.Adornee, h.DepthMode = "SonarGlow", target, Enum.HighlightDepthMode.AlwaysOnTop
			h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency = fill, edge, 0.75, 0.2
			h.Parent = target
			task.delay(SHOW, function() if h.Parent then h:Destroy() end end)
		end)
	end
	local function reveal(list, origin, dur)
		table.sort(list, function(a, b) return (a.PrimaryPart.Position - origin).Magnitude < (b.PrimaryPart.Position - origin).Magnitude end)
		for i, d in list do
			if i > 24 then break end -- Roblox draws about 31 Highlights at once; leave room for the game's own
			local k = (d.PrimaryPart.Position - origin).Magnitude / RANGE
			local rare = (d:GetAttribute("Ore") or 1) >= 3
			glowOn(d, rare and GOLD or MINT, rare and Color3.fromRGB(255, 245, 210) or Color3.fromRGB(230, 255, 245), dur * (1 - (1 - math.min(k, 1)) ^ 0.5))
		end
		local best, bd
		for _, m in game:GetService("CollectionService"):GetTagged("Brazier") do
			if m:IsA("Model") and not m:GetAttribute("Lit") and m.PrimaryPart then
				local dd = (m.PrimaryPart.Position - origin).Magnitude
				if dd < 90 and (not bd or dd < bd) then best, bd = m, dd end
			end
		end
		if best then glowOn(best, AMBER, Color3.fromRGB(255, 220, 160), dur * 0.6) end
		return best
	end

	local function ping()
		local h = E.hrp()
		if not h or not plr:GetAttribute("InCave") then return end
		local now = os.clock()
		if now < readyAt then return end
		readyAt = now + COOLDOWN
		pulse(h.Position)
		local near = {}
		for _, d in deposits() do
			if (d.PrimaryPart.Position - h.Position).Magnitude <= RANGE then table.insert(near, d) end
		end
		local brazier = reveal(near, h.Position, plr:GetAttribute("DevSonarSlow") or 1.4)
		pcall(E.sfx, "sparkle", 1.25)
		if #near == 0 then
			E.toast("Sonar: nothing within 50 studs", nil, false, 2)
		else
			E.toast("Sonar: " .. #near .. " deposit" .. (#near == 1 and "" or "s"), nil, false, 3)
		end
		if brazier then
			task.delay(1.2, function() E.toast("A cold brazier answers nearby", nil, false, 2) end)
		end
	end

	local IG = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("InputGate")) -- the Input Action System (directive v13): a key behind an open panel does nothing
	if not (IG.init(game:GetService("Players").LocalPlayer) and IG.on("Sonar", ping)) then
		UIS.InputBegan:Connect(function(io, gp)
			if gp or io.KeyCode ~= Enum.KeyCode.T then return end
			ping()
		end)
	end
	E.vmHook.sonar = ping -- the utility wheel
	E.vmHook.sonarLeft = function() return math.max(0, readyAt - os.clock()) end
end

return M
