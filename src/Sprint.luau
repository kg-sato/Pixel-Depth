-- Sprint (ReplicatedStorage.Shared.Sprint), started by PixelClient. Our own sprint (2026-11-29: the user uninstalled the Studio
-- plugin "Sprint", which hid a remote-script loader, and asked for the feature built here instead). Client only, no remotes.
--   PC: hold Left Shift while moving. Touch: keep the stick pushed for 0.8 s and the run starts by itself.
--   Speed: 1.5x walk while the stamina lasts (4 s of running, back to full in about 3 s after a 0.6 s rest); a heavy bag runs at
--   1.25x; no sprint while swimming, grabbed, seated, in a minigame or with a panel open. Shared.InventoryUI owns WalkSpeed and
--   multiplies by M.mult(); PixelClient's camera already widens the FOV with speed.
--   Feel: a 0.12 s anticipation dip before the burst of speed (the multiplier eases in on Quint Out), dust puffs at the feet
--   every 0.22 s, and a slim stamina bar above the hotbar that only shows while it is not full.
-- Studio test hook: player attribute DevSprint = true runs as if Shift were held; the player attribute Sprinting reports it.
local M = {}
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
M.RUN, M.HEAVY_RUN, M.DRAIN, M.REGEN, M.REST = 1.5, 1.25, 0.25, 0.35, 0.6
local stamina, ease, restUntil, running = 1, 0, 0, false

function M.mult(heavyBag) -- the factor Shared.InventoryUI applies to the walk speed
	return 1 + ((heavyBag and M.HEAVY_RUN or M.RUN) - 1) * ease
end
function M.stamina() return stamina end

function M.start(E)
	local plr = E.plr or Players.LocalPlayer
	local hook = E.vmHook or {}
	local touch = UIS.TouchEnabled and not UIS.KeyboardEnabled
	local gui = E.gui
	local bar, fill
	if gui then
		bar = Instance.new("Frame")
		bar.Name, bar.AnchorPoint, bar.Position, bar.Size = "StaminaBar", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.775), UDim2.fromScale(0.12, 0.012)
		bar.BackgroundColor3, bar.BackgroundTransparency, bar.BorderSizePixel, bar.Visible, bar.ZIndex = Color3.fromRGB(30, 22, 50), 0.25, 0, false, 6
		local c = Instance.new("UICorner") c.CornerRadius = UDim.new(1, 0) c.Parent = bar
		local s = Instance.new("UIStroke") s.Color, s.Thickness, s.Transparency = Color3.fromRGB(150, 232, 255), 1, 0.4 s.Parent = bar
		fill = Instance.new("Frame")
		fill.Name, fill.Size, fill.BackgroundColor3, fill.BorderSizePixel, fill.ZIndex = "Fill", UDim2.fromScale(1, 1), Color3.fromRGB(120, 235, 180), 0, 7
		local c2 = Instance.new("UICorner") c2.CornerRadius = UDim.new(1, 0) c2.Parent = fill
		fill.Parent = bar
		bar.Parent = gui
	end
	local pushed, lastPuff, t0 = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local moving = hum ~= nil and hum.MoveDirection.Magnitude > 0.5
		pushed = (moving and touch) and pushed + dt or 0
		local want = (UIS:IsKeyDown(Enum.KeyCode.LeftShift) or plr:GetAttribute("DevSprint") == true or pushed > 0.8) and moving
		local blocked = not hum or hum.WalkSpeed <= 0 or hum:GetState() == Enum.HumanoidStateType.Swimming or plr:GetAttribute("Seated") == true
			or plr:GetAttribute("GrabbedUntil") ~= nil or plr:GetAttribute("Swimming") == true or hook.modalOpen == true or (E.cave and E.cave.mgBusy)
			or (E.isBusy and E.isBusy())
		local go = want and not blocked and stamina > 0.02
		if go and not running then t0 = os.clock() end
		running = go
		if running then
			stamina = math.max(0, stamina - M.DRAIN * dt)
			restUntil = os.clock() + M.REST
			local t = os.clock() - t0
			local goal = t < 0.12 and -0.15 * math.sin(t / 0.12 * math.pi) or 1 -- the anticipation dip, then the burst
			ease += (goal - ease) * math.min(1, dt * (goal > ease and 9 or 20))
			if root and os.clock() - lastPuff > 0.22 and E.burst and hum.FloorMaterial ~= Enum.Material.Air then -- dust at the heels
				lastPuff = os.clock()
				pcall(E.burst, root.Position - Vector3.new(0, 2.8, 0) - root.CFrame.LookVector * 0.8, Vector3.yAxis, Color3.fromRGB(190, 176, 160), 3)
			end
		else
			ease += (0 - ease) * math.min(1, dt * 8)
			if math.abs(ease) < 0.001 then ease = 0 end
			if os.clock() >= restUntil then stamina = math.min(1, stamina + M.REGEN * dt) end
		end
		if plr:GetAttribute("Sprinting") ~= running then plr:SetAttribute("Sprinting", running) end
		if bar then
			bar.Visible = stamina < 0.999 and not blocked
			fill.Size = UDim2.fromScale(stamina, 1)
			fill.BackgroundColor3 = stamina < 0.25 and Color3.fromRGB(255, 120, 150) or Color3.fromRGB(120, 235, 180)
		end
	end)
end

return M
