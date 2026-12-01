-- DeepRun (ReplicatedStorage.Shared.DeepRun), started by PixelClient. Deep-run streak (overnight directive 2026-12-01, P2.3): the
-- server sets player attribute DeepStreak (Config.DEEP_RUN steps: 1.1, 1.25, 1.5) as deposits below layer 1 come out in a row
-- without banking, and clears it on a bank or a loss; this toasts each new step. Display only: the server owns the multiplier.
local M = {}

function M.start(E)
	local plr, last = game:GetService("Players").LocalPlayer, nil
	plr:GetAttributeChangedSignal("DeepStreak"):Connect(function()
		local m = plr:GetAttribute("DeepStreak")
		if m and (not last or m > last) then E.toast("DEEP RUN  x" .. tostring(m) .. " ORE", Color3.fromRGB(255, 204, 96), m >= 1.5) end
		last = m
	end)
end

return M
