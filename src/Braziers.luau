-- Braziers (ServerScriptService.Braziers). Overnight directive 2026-12-01, feature 2 "Ignitable wayfinder braziers": CaveV2
-- sets a dormant carved stone brazier beside each branch fork; [E] lights it for everyone until the caves are rebuilt.
-- A lit brazier is a small warm safe pocket: within M.RADIUS studs the torch is relit and gloomlings flee (Gloom asks M.near),
-- but HP and flares are only refilled at a camp. Server-owned: the lit state, the pocket and the distance check live here.
-- Display: a stone pedestal with a carved rim, an iron bowl of dark coals; lit, the coals glow, Shared.PixelFire flames rise
-- and a warm light carves a pool out of the dark. The model carries attribute Brazier = true and Lit when lit (the client may
-- show it on the radar).
local RS = game:GetService("ReplicatedStorage")
local M = { RADIUS = 14, models = {} }

local WARM = Color3.fromRGB(255, 170, 80)
local function part(parent, name, size, cf, color, props)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame, p.Color = name, true, size, cf, color
	p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Slate, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanTouch, p.CastShadow = false, true
	for k, v in props or {} do p[k] = v end
	p.Parent = parent
	return p
end

function M.light(m, by)
	if not m.Parent or m:GetAttribute("Lit") then return end
	m:SetAttribute("Lit", true)
	local coals = m:FindFirstChild("Coals")
	if coals then
		coals.Color, coals.Material = Color3.fromRGB(255, 130, 50), Enum.Material.Neon
		local ok, PF = pcall(require, RS:WaitForChild("Shared"):FindFirstChild("PixelFire"))
		if ok and PF then PF.attach(coals, Color3.fromRGB(255, 210, 110), Color3.fromRGB(240, 90, 40), 2.2) end
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = WARM, M.RADIUS + 10, 0.9, true
		l.Parent = coals
	end
	local pr = m:FindFirstChildWhichIsA("ProximityPrompt", true)
	if pr then pr.Enabled = false end
	if by then m:SetAttribute("LitBy", by.UserId) end
end

function M.place(parent, at, faceTo)
	local m = Instance.new("Model")
	m.Name = "Brazier"
	m:SetAttribute("Brazier", true)
	game:GetService("CollectionService"):AddTag(m, "Brazier") -- the client sonar finds them by tag
	local look = (faceTo - at) * Vector3.new(1, 0, 1)
	local base = CFrame.lookAt(at, at + (look.Magnitude > 0.1 and look.Unit or Vector3.zAxis))
	part(m, "Plinth", Vector3.new(3.2, 0.6, 3.2), base * CFrame.new(0, 0.3, 0), Color3.fromRGB(86, 74, 70))
	part(m, "Pedestal", Vector3.new(1.6, 2.2, 1.6), base * CFrame.new(0, 1.7, 0), Color3.fromRGB(104, 90, 84))
	part(m, "Rim", Vector3.new(2.2, 0.4, 2.2), base * CFrame.new(0, 2.9, 0), Color3.fromRGB(124, 108, 98))
	part(m, "Bowl", Vector3.new(2.8, 0.7, 2.8), base * CFrame.new(0, 3.4, 0), Color3.fromRGB(46, 40, 42), { Material = Enum.Material.Metal })
	local coals = part(m, "Coals", Vector3.new(2.2, 0.3, 2.2), base * CFrame.new(0, 3.82, 0), Color3.fromRGB(40, 34, 34), { Material = Enum.Material.Basalt, CanCollide = false })
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText, pr.KeyboardKeyCode = "Light", "Brazier", Enum.KeyCode.E
	pr.MaxActivationDistance, pr.RequiresLineOfSight, pr.HoldDuration = 9, false, 0.4
	pr.Style = Enum.ProximityPromptStyle.Custom
	pr:SetAttribute("Brazier", true)
	pr:SetAttribute("BubbleLift", 1.6) -- the bubble floats just over the coals
	pr.Parent = coals
	pr.Triggered:Connect(function(plr)
		local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if not hrp or (hrp.Position - coals.Position).Magnitude > 12 then return end -- the server checks the reach, not the client
		M.light(m, plr)
	end)
	m.PrimaryPart = coals
	m.Parent = parent
	table.insert(M.models, m)
	return m
end

function M.near(pos) -- inside a lit brazier's pocket?
	for i = #M.models, 1, -1 do
		local m = M.models[i]
		if not m.Parent then table.remove(M.models, i)
		elseif m:GetAttribute("Lit") and m.PrimaryPart and (m.PrimaryPart.Position - pos).Magnitude < M.RADIUS then return true end
	end
	return false
end

return M
