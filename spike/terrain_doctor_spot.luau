-- Terrain doctor, inspection spot (Server, Play): finds an open-air point that really SEES a finding's part, for
-- spike/terrain_doctor.py inspect. _G.DOC_SPOT = { pos = Vector3, name = string } (the part's centre and name; for terrain water
-- the name is "") . Parts with CanQuery off (most decor) are switched on near the place while it searches, then back, so the
-- camera never stands inside a root or a prop and the line of sight counts them. The line must reach the part itself (or, for
-- water, the place). Returns "x,y,z" of the eye and stands the player 3 studs behind it, or "none".
local s = _G.DOC_SPOT
local t, name = s.pos, s.name
local flipped = {}
for _, root in { workspace:FindFirstChild("Caves"), workspace:FindFirstChild("DocFixture") } do
	for _, p in root and root:GetDescendants() or {} do
		if p:IsA("BasePart") and not p.CanQuery and (p.Position - t).Magnitude < 60 then p.CanQuery = true table.insert(flipped, p) end
	end
end
local target
if name ~= "" then
	local bd
	for _, p in workspace:GetPartBoundsInRadius(t, 2) do
		if p.Name == name then
			local d = (p.Position - t).Magnitude
			if not bd or d < bd then target, bd = p, d end
		end
	end
end
local size = target and math.max(target.Size.X, target.Size.Y, target.Size.Z) or 4
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local ch = {}
for _, pl in game:GetService("Players"):GetPlayers() do if pl.Character then table.insert(ch, pl.Character) end end
rp.FilterDescendantsInstances = ch
local best
for _, dist in { math.max(6, size * 1.6), math.max(9, size * 2.4), math.max(13, size * 3.2) } do
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		for _, el in { 0.35, 0.1, 0.7, -0.2 } do
			local d = Vector3.new(math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el))
			local e = t + d * dist
			local inside = 0 -- the eye must stand in enclosed cave air (rock in most directions), never outside the shell
			if #workspace:GetPartBoundsInBox(CFrame.new(e), Vector3.new(1.5, 1.5, 1.5)) == 0 then
				for _, dd in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.new(1, 1, 0).Unit, Vector3.new(-1, 1, 0).Unit, Vector3.new(0, 1, 1).Unit, Vector3.new(0, 1, -1).Unit, Vector3.new(1, -1, 0).Unit, Vector3.new(0, -1, 1).Unit } do
					if workspace:Raycast(e, dd * 300, rp) then inside += 1 end
				end
			end
			if inside >= 11 then
				local h = workspace:Raycast(e, (t - e) * 1.05, rp)
				local sees = target and h and h.Instance == target or (not target and (not h or (h.Position - t).Magnitude < 2.5))
				if sees then best = e break end
			end
		end
		if best then break end
	end
	if best then break end
end
for _, p in flipped do p.CanQuery = false end
if not best then return "none" end
local plr = game:GetService("Players"):GetPlayers()[1]
if plr and plr.Character then plr.Character.HumanoidRootPart.CFrame = CFrame.new(best + (best - t).Unit * 3) end
return string.format("%.2f,%.2f,%.2f", best.X, best.Y, best.Z)
