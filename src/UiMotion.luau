-- UiMotion (ReplicatedStorage.Shared.UiMotion): how every modal panel opens and closes (vault Briefs/High-Craft Animations,
-- Transitions and Creative Bar (2026-11-29), Redo D). PixelClient's openPanel / closePanel call it, so the Forge, Codex,
-- Journey, Boon, Clay and every E.openPanel window share one snappy beat instead of a flat pop:
--   open:  anticipation at 0.88 -> overshoot 1.03 (0.15 s, Quint Out) -> settle 1.0 (0.09 s, Sine); its first eight buttons
--          cascade in 35 ms apart (0.6 -> 1, Back Out) so the eye reads the panel's order
--   close: a 0.05 s lift to 1.03 (the follow-through) then 0.12 s down to 0.86 (Quad In), then hidden
-- Reduced Motion: no scale, the panel just shows and hides.
local TweenService = game:GetService("TweenService")
local M = {}
local calm = false
pcall(function() calm = game:GetService("GuiService").ReducedMotionEnabled end)
local function tw(o, t, p, s, d)
	local x = TweenService:Create(o, TweenInfo.new(t, s or Enum.EasingStyle.Quint, d or Enum.EasingDirection.Out), p)
	x:Play()
	return x
end
local gens = setmetatable({}, { __mode = "k" })
local function gen(o) gens[o] = (gens[o] or 0) + 1 return gens[o] end

local Cine = require(script.Parent:WaitForChild("Cine"))
function M.open(o, sc)
	local g = gen(o)
	Cine.mark("open:" .. o.Name)
	if calm then sc.Scale = 1 return end
	sc.Scale = 0.88
	tw(sc, 0.15, { Scale = 1.03 }).Completed:Connect(function() if gens[o] == g then tw(sc, 0.09, { Scale = 1 }, Enum.EasingStyle.Sine) end end)
	local n = 0
	for _, d in o:GetDescendants() do
		if n >= 8 then break end
		if d:IsA("GuiButton") and d.Visible and d.AbsoluteSize.X > 0 then
			n += 1
			local s2 = d:FindFirstChildOfClass("UIScale")
			if not s2 then s2 = Instance.new("UIScale") s2.Name = "Pop" s2.Parent = d end
			s2.Scale = 0.6
			local k = n
			task.delay(0.05 + k * 0.035, function() if d.Parent and gens[o] == g then tw(s2, 0.22, { Scale = 1 }, Enum.EasingStyle.Back) end end)
		end
	end
end

function M.close(o, sc, done)
	local g = gen(o)
	if calm then done() return end
	tw(sc, 0.05, { Scale = 1.03 }, Enum.EasingStyle.Sine).Completed:Connect(function()
		if gens[o] ~= g then return end
		tw(sc, 0.12, { Scale = 0.86 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Connect(function()
			if gens[o] == g then done() end
		end)
	end)
end

return M
