-- DeepRun (ReplicatedStorage.Shared.DeepRun), started by PixelClient. Deep-run streak (overnight directive 2026-12-01, P2.3): the
-- server sets player attribute DeepStreak (Config.DEEP_RUN steps: 1.1, 1.25, 1.5) as deposits below layer 1 come out in a row
-- without banking, and clears it on a bank or a loss; this toasts each new step and keeps a brass chip over the talisman while it
-- runs. Display only: the server owns the multiplier.
local M = {}

function M.start(E)
	local plr, last = game:GetService("Players").LocalPlayer, nil
	-- while a streak runs, a small brass plate over the talisman (lantern, heart) keeps the multiplier in view
	local root = E.caveHud and E.caveHud:WaitForChild("Survival", 15)
	local chip, label
	if root then
		local rs = root.Size
		chip = E.new("Frame", E.caveHud, { Name = "DeepRunChip", Visible = false, AnchorPoint = Vector2.new(0.5, 1), ZIndex = 3,
			Size = UDim2.new(rs.X.Scale * 0.36, rs.X.Offset * 0.36, rs.Y.Scale * 0.26, rs.Y.Offset * 0.26),
			Position = root.Position + UDim2.new(rs.X.Scale * 0.5, rs.X.Offset * 0.5, -rs.Y.Scale * 1.05, -rs.Y.Offset * 1.05),
			BackgroundColor3 = Color3.fromRGB(23, 19, 30), BackgroundTransparency = 0.06, BorderSizePixel = 0 })
		E.new("UICorner", chip, { CornerRadius = UDim.new(0.5, 0) })
		E.new("UIStroke", chip, { Color = Color3.fromRGB(216, 162, 74), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		label = E.text(chip, "", UDim2.fromScale(0.84, 0.72), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Color3.fromRGB(255, 204, 96), 700, false)
		label.ZIndex = 4
	end
	local function show()
		local m = plr:GetAttribute("DeepStreak")
		if chip then
			chip.Visible = m ~= nil
			label.Text = m and ("DEEP RUN x" .. tostring(m)) or ""
		end
		if m and (not last or m > last) then E.toast("DEEP RUN  x" .. tostring(m) .. " ORE", Color3.fromRGB(255, 204, 96), m >= 1.5) end
		last = m
	end
	plr:GetAttributeChangedSignal("DeepStreak"):Connect(show)
	plr:GetAttributeChangedSignal("DeepRisk"):Connect(function() -- the server sets it on a x1.25+ run once the bag is 80% full: the haul is at stake
		if plr:GetAttribute("DeepRisk") then E.toast("BAG NEARLY FULL: BANK AT CAMP TO KEEP THE DEEP RUN", Color3.fromRGB(255, 170, 90), false) end
	end)
	show()
end

return M
