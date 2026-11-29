-- Terrain doctor, view scan (Client, Play; read only). spike/terrain_doctor.py view runs it: rays through a 48 x 27 grid of the
-- current camera say which part fills each cell, so a defect seen in a still ("the white beams on the left") names its part, its
-- folder and (in the .py) the source line that built it. Flags per part: Neon, pale (lightness 0.72+), lit hard (a light of
-- 0.25+ within 5 studs), near (a big part under 3 studs from the lens: a foreground blocker). Also says if the camera sits inside
-- geometry. Hidden parts (LocalTransparencyModifier) and the player's own character and view model are skipped. Parts with
-- CanQuery off (most decor and props) are switched on for this client during the scan and back after: Raycast skips them.
-- Returns one JSON line: { cols, rows, cam, inside, cells = "<one index per cell>", parts = { {path, name, folder, ...} } }.
local HS = game:GetService("HttpService")
local cam = workspace.CurrentCamera
local plr = game.Players.LocalPlayer
local COLS, ROWS = 48, 27
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
local skip = { plr.Character, cam }
rp.FilterDescendantsInstances = skip
local function lum(c) return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B end
local lights = {}
for _, l in workspace:GetDescendants() do
	if l:IsA("Light") and l.Enabled and l.Parent:IsA("BasePart") and l.Brightness >= 0.25 then table.insert(lights, l) end
end
-- decor and props are mostly CanQuery = false, and Raycast skips those: switch them on for this client while it scans, then back
local flipped = {}
for _, root in { workspace:FindFirstChild("Caves"), workspace:FindFirstChild("Hub"), workspace:FindFirstChild("CharRigsVis") } do
	for _, p in root and root:GetDescendants() or {} do
		if p:IsA("BasePart") and not p.CanQuery and p.Transparency < 0.95 and (p.Position - cam.CFrame.Position).Magnitude < 260 then
			p.CanQuery = true
			table.insert(flipped, p)
		end
	end
end
local idx, parts, cells = {}, {}, {}
local vp = cam.ViewportSize
local inside = 0
for r = 0, ROWS - 1 do
	for c = 0, COLS - 1 do
		local ray = cam:ViewportPointToRay((c + 0.5) / COLS * vp.X, (r + 0.5) / ROWS * vp.Y)
		local origin, dir = ray.Origin, ray.Direction * 600
		local hit
		for _ = 1, 8 do -- step past see-through and locally hidden parts
			hit = workspace:Raycast(origin, dir, rp)
			if not hit then break end
			local p = hit.Instance
			if p:IsA("BasePart") and (p.Transparency >= 0.95 or p.LocalTransparencyModifier >= 0.95) then
				table.insert(skip, p)
				rp.FilterDescendantsInstances = skip
			else
				break
			end
		end
		if hit and hit.Distance < 0.3 then inside += 1 end
		local k = 0
		if hit and hit.Instance:IsA("BasePart") then
			local p = hit.Instance
			k = idx[p]
			if not k then
				k = #parts + 1
				idx[p] = k
				local t, f = p, nil
				while t.Parent and t.Parent ~= workspace do t = t.Parent end
				local caves = workspace:FindFirstChild("Caves")
				if caves and p:IsDescendantOf(caves) then
					local a = p
					while a.Parent ~= caves do a = a.Parent end
					f = a.Name
				else
					f = t.Name
				end
				local m = p:FindFirstAncestorOfClass("Model")
				local lit = 0
				for _, l in lights do
					local d = (l.Parent.Position - hit.Position).Magnitude
					if d < 5 then lit = math.max(lit, l.Brightness) end
				end
				parts[k] = { path = p:GetFullName() .. string.format("@%.1f,%.1f,%.1f", p.Position.X, p.Position.Y, p.Position.Z), name = p.Name, folder = f, model = m and m.Name or nil, cls = p.ClassName, mat = p.Material.Name,
					color = { math.floor(p.Color.R * 255), math.floor(p.Color.G * 255), math.floor(p.Color.B * 255) }, size = { p.Size.X, p.Size.Y, p.Size.Z },
					neon = p.Material == Enum.Material.Neon, pale = lum(p.Color) >= 0.72, lit = lit, n = 0, near = math.huge, sx = 0, sy = 0 }
			end
			local e = parts[k]
			e.n += 1
			e.sx += c
			e.sy += r
			e.near = math.min(e.near, hit.Distance)
		end
		cells[#cells + 1] = string.format("%03d", k)
	end
end
for _, p in flipped do p.CanQuery = false end
for _, e in parts do e.cx, e.cy, e.sx, e.sy = e.sx / e.n, e.sy / e.n, nil, nil end
local target
if _G.DOC_TARGET then
	local sp, on = cam:WorldToViewportPoint(_G.DOC_TARGET)
	if on then target = { sp.X / vp.X, sp.Y / vp.Y } end
end
return HS:JSONEncode({ target = target, cols = COLS, rows = ROWS, cam = { cam.CFrame.Position.X, cam.CFrame.Position.Y, cam.CFrame.Position.Z }, fov = cam.FieldOfView, inside = inside, cells = table.concat(cells), parts = parts })
