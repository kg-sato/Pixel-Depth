-- SpatialPanels (ReplicatedStorage.Shared.SpatialPanels), started by PixelClient with the cut-glass kit.
-- The user, 2026-11-12: "For the GUI ... the minecraft ones are the main reference". Reference: the Minecraft mod Spatial GUI
-- (by tastytrash, shown in Instagram post Dd8V7dTJzF_; frames in the vault, Research/Reference Videos/Instagram 2026-11-12):
-- the game's ordinary menus are not flat on the glass of the screen. Each one is drawn on a panel that stands in the world
-- beside the player, turned a little away, with real perspective, while the world stays sharp and visible behind it.
-- How: while one of the game's menu frames (bag, wardrobe, quests, Soul Tree ...: the list the client keeps in hook.modals)
-- is open, the frame is moved from the HUD into a SurfaceGui on an unseen part that rides in front of the camera, yawed and
-- pitched; when it closes it goes back to the HUD. The canvas is exactly as large as the HUD, so every layout keeps its place
-- and every button still works. The panel swings in on a spring, lags a little behind the view and leans with the mouse.
-- The client drops its dark scrim when hook.noScrim() says so, and this module switches the blur off while a panel is up. Player attribute DevFlatUI turns this off.
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local M = {}

local DIST = 0.7 -- (1.1 still let a crate the player leaned on cover the wheel) studs from the eye to the panel's middle: close, so no post, wall or rock can stand in front of a menu (it was 4 and a lantern post covered the bag)
local YAW, PITCH, FILL = 2.2, 1.4, 0.88 -- tour 1127n: 2.2 (was 3.2) so the right side keeps its size -- audit 2026-11-26 (3D panel rule): 3.2 degrees (was 7) keeps the far edge at 85% or more of the near edge's size, so right-side text stops shrinking; degrees turned away, degrees leaned back, share of the view it fills (the user, 2026-11-12: 15 and 4 leaned too far; face the player 5 to 10 degrees more)
local SKIP = { ARSettings = true, CineVeil = true } -- menus that are already in the world; CineVeil: a boss cut's empty full-screen modal (on the panel its plates drew a dark screen-sized slab over the cut, finale 2026-11-30)
local READABLE = { Codex = true, Forge = true } -- menus whose small labels keep a floor size on the panel

function M.start(E)
	if not E.GLASS or E.plr:GetAttribute("DevFlatUI") then return end
	local hook, gui, plr = E.vmHook, E.gui, E.plr
	local JellyText = require(script.Parent:WaitForChild("JellyText"))
	local pg = plr:WaitForChild("PlayerGui")
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Transparency = "SpatialPanel", true, false, false, false, false, 1 -- CanQuery is switched on only while a panel is up: a SurfaceGui gets no clicks through a part that cannot be queried (found 2026-11-12: buttons on world panels did nothing)
	part.Size = Vector3.new(4, 2, 0.02)
	part.Parent = workspace.CurrentCamera
	local sg = Instance.new("SurfaceGui")
	sg.Name, sg.Adornee, sg.Face, sg.ResetOnSpawn, sg.Enabled = "SpatialPanels", part, Enum.NormalId.Front, false, false
	sg.SizingMode, sg.LightInfluence, sg.AlwaysOnTop, sg.MaxDistance, sg.ZIndexBehavior = Enum.SurfaceGuiSizingMode.FixedSize, 0, false, 1000, Enum.ZIndexBehavior.Sibling
	sg.Parent = pg

	-- directive v13 (@uxui_howard.le, Df7IzotS9aH): two more layers give the panel real depth as the head turns: a soft shadow
	-- plate 0.12 studs behind the menu and a thin glass rim 0.06 studs in front of it, both drawn round the open menu's rectangle
	local layers = {}
	for _, d in { { "Back", 0.12 }, { "Frost", 0.04 }, { "Front", -0.06 } } do -- Frost (directive v14): a dark plate right behind the menu, so nothing in the world shows through its gaps
		local lp = part:Clone()
		lp.Name = "SpatialPanel" .. d[1]
		lp.CanQuery = false
		lp.Parent = workspace.CurrentCamera
		local lg = Instance.new("SurfaceGui")
		lg.Name, lg.Adornee, lg.Face, lg.ResetOnSpawn, lg.Enabled = "SpatialPanels" .. d[1], lp, Enum.NormalId.Front, false, false
		lg.SizingMode, lg.LightInfluence, lg.AlwaysOnTop, lg.MaxDistance, lg.ZIndexBehavior = Enum.SurfaceGuiSizingMode.FixedSize, 0, false, 1000, Enum.ZIndexBehavior.Sibling
		lg.Parent = pg
		local rect = Instance.new("Frame")
		rect.Name, rect.BorderSizePixel = "Rect", 0
		if d[1] == "Back" then -- a dark violet plate a little down and right of the menu, like a card lifted off the page
			rect.BackgroundColor3, rect.BackgroundTransparency = Color3.fromRGB(14, 6, 30), 0.42
			local st = Instance.new("UIStroke")
			st.Color, st.Thickness, st.Transparency = Color3.fromRGB(155, 31, 232), 6, 0.86 -- fainter: read as a bounding box round the menu (Gemini views full1122f 04)
			st.Parent = rect
		elseif d[1] == "Frost" then
			rect.BackgroundColor3, rect.BackgroundTransparency = Color3.fromRGB(16, 8, 32), 0.12
		else -- the front layer: only a fine cyan glass edge, so nothing covers the menu's buttons
			rect.BackgroundTransparency = 1
			local st = Instance.new("UIStroke")
			st.Color, st.Thickness, st.Transparency = Color3.fromRGB(150, 232, 255), 2, 0.72
			st.Parent = rect
		end
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.035, 0)
		rc.Parent = rect
		rect.Parent = lg
		layers[d[1]] = { part = lp, sg = lg, rect = rect, z = d[2] }
	end
	local function layersOn(on)
		for _, l in layers do if l.sg.Enabled ~= on then l.sg.Enabled = on end end
	end

	local held = {} -- frame -> the parent it came from
	local count, openedAt, swing, swingV, lean = 0, 0, 0, 0, Vector2.zero
	local veiledTex = {} -- the Textures and Decals of veiled parts: their own Transparency to restore
	local veiled, veilOP = {}, OverlapParams.new() -- parts faded while they stand between the eye and an open panel: their own LocalTransparencyModifier to restore
	veilOP.FilterType = Enum.RaycastFilterType.Exclude
	local wasAny = false
	local last -- the panel's CFrame last frame, for the lag behind the view

	local function release(f)
		local home = held[f]
		held[f] = nil
		count -= 1
		if f.Parent == sg then f.Parent = home end
	end

	-- where a point of the canvas (pixels) is on the screen right now: for code that must match a tap to something on the panel
	hook.spatialPoint = function(p)
		local c = sg.CanvasSize
		local w = part.CFrame * Vector3.new(-(p.X / c.X - 0.5) * part.Size.X, (0.5 - p.Y / c.Y) * part.Size.Y, -part.Size.Z / 2)
		local v = workspace.CurrentCamera:WorldToViewportPoint(w)
		return Vector2.new(v.X, v.Y)
	end
	local live = true
	hook.noScrim = function() -- asked by the client in the frame a menu opens, before this module's own step has run
		if not live then return false end
		for _, f in hook.modals or {} do
			if not SKIP[f.Name] and f:IsA("GuiObject") and f.Visible then return true end
		end
		for _, e in hook.spatialExtra or {} do
			if e.menu and e.on() then return true end
		end
		return false
	end

	local function readable(f) -- tour 1127n 1:31 / 2:01: the Codex tags and the Forge legend shrank to 6-7 px on the panel; scaled text keeps 12 px (11 for the small tags)
		for _, d in f:GetDescendants() do
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.TextScaled then
				local min = d.AbsoluteSize.Y < 18 and 12 or 13 -- the panel draws the canvas at FILL (88%): 13 / 12 land near 12 / 11 on screen
				local c = d:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
				if c.MinTextSize < min then c.MinTextSize = min end
				if c.MaxTextSize < c.MinTextSize then c.MaxTextSize = c.MinTextSize end
				c.Parent = d
			end
		end
	end
	RunService:BindToRenderStep("PixelSpatialPanels", Enum.RenderPriority.Camera.Value + 3, function(dt)
		for _, f in hook.modals or {} do
			if not SKIP[f.Name] and f:IsA("GuiObject") then
				if f.Visible and not held[f] and f.Parent == gui then
					held[f] = gui
					count += 1
					f.Parent = sg
					if READABLE[f.Name] then readable(f) end
					task.delay(0.12, function() if f.Parent == sg then JellyText.popUnder(f) end end) -- the title lands letter by letter as the panel swings in
					if count == 1 then openedAt, swing, swingV, last = os.clock(), 1, 0, nil end
				elseif held[f] and not f.Visible then
					release(f)
				end
			end
		end
		for _, e in hook.spatialExtra or {} do -- pieces that are not whole menus (the tool wheel's holder): { frame, home, on(), quick }
			local f = e.frame
			if e.on() and not held[f] and f.Parent == e.home then
				held[f] = e.home
				count += 1
				f.Parent = sg
				if count == 1 then openedAt, swing, swingV, last = os.clock(), e.quick and 0.35 or 1, 0, nil end
			elseif held[f] and not e.on() then
				release(f)
			end
		end
		for f in held do if not f.Parent then held[f] = nil count -= 1 end end -- destroyed while open
		local cine = pg:FindFirstChild("ForgeStoryGui") or pg:FindFirstChild("ForgeCutsceneGui")
		local any = count > 0 and not cine -- a forge cutscene owns the whole view: the panel stood 0.7 studs in front of its camera and covered it (the owner, 2026-11-15)
		hook.spatialOpen = any
		if sg.Enabled ~= any then sg.Enabled = any end
		if part.CanQuery ~= any then part.CanQuery = any end
		-- the first-person tools (the torch and pickaxe copies that live under the camera) stood in front of the panel:
		-- they are hidden from their owner while a panel is up
		local function tools(hide)
			for _, m in workspace.CurrentCamera:GetChildren() do
				if m ~= part and m.Name ~= "ARSettings" and m.Name ~= "SpatialCard" then
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then d.LocalTransparencyModifier = hide and 1 or 0 end
					end
					if m:IsA("BasePart") then m.LocalTransparencyModifier = hide and 1 or 0 end
				end
			end
		end
		local fb = workspace.CurrentCamera:FindFirstChild("ForgeBlur") -- the forge's own blur would blur the forge itself now that it stands in the world
		if fb then fb.Enabled = not any and not cine end
		if cine then -- and neither blur may come back on over the story (the owner, 2026-11-15: "there is a blur as well?")
			if hook.blur then hook.blur.Enabled = false end
			return
		end
		if not any then
			layersOn(false)
			for q, v in veiled do if q.Parent then q.LocalTransparencyModifier = v end end
			table.clear(veiled)
			for t, v in veiledTex do if t.Parent then t.Transparency = v end end
			table.clear(veiledTex)
			if wasAny then
				if hook.blur then hook.blur.Enabled = true end
				tools(false)
			end
			wasAny = false
			return
		end
		wasAny = true
		tools(true)
		if hook.blur then hook.blur.Enabled = false end -- the world stays sharp behind the panel

		local cam = workspace.CurrentCamera
		local vp, canvas = cam.ViewportSize, gui.AbsoluteSize
		if canvas.X < 10 or canvas.Y < 10 then return end
		sg.CanvasSize = canvas
		local viewH = 2 * DIST * math.tan(math.rad(cam.FieldOfView / 2)) -- the view's height in studs at the panel's distance
		local h = viewH * (canvas.Y / vp.Y) * FILL
		part.Size = Vector3.new(h * canvas.X / canvas.Y, h, 0.02)
		-- the swing in: it turns from edge-on to its resting angle on a spring (about 3.5 swings a second, lightly damped)
		local w = 2 * math.pi * 3.5
		swingV += (-(w * w) * swing - 2 * 0.42 * w * swingV) * math.min(dt, 1 / 30)
		swing += swingV * math.min(dt, 1 / 30)
		-- it leans toward the mouse a little, so moving the cursor shows its depth
		local m = UIS:GetMouseLocation()
		local goal = Vector2.new((m.X / vp.X - 0.5) * 2, (m.Y / vp.Y - 0.5) * 2)
		lean = lean:Lerp(goal, math.min(1, dt * 6))
		local inset = GuiService:GetGuiInset().Y
		local want = cam.CFrame
			* CFrame.new(viewH * 0.012, -viewH * (inset / 2) / vp.Y * FILL, -DIST)
			* CFrame.Angles(0, math.pi, 0) -- the front face looks back at the eye
			* CFrame.Angles(math.rad(PITCH - lean.Y * 0.5), math.rad(-YAW - swing * 62 - lean.X * 0.5), 0)
		-- a short lag behind the view: when the camera turns, the panel trails and catches up
		-- only the turn trails; the place follows the eye at once (the owner, 2026-11-15: a walking player left the menu behind and had to stop to use it)
		last = last and last:Lerp(want.Rotation, math.min(1, dt * 14)) or want.Rotation
		part.CFrame = CFrame.new(want.Position) * last
		-- world parts between the eye and the panel step aside (p4y: a camp counter's plank covered the soul tree's card)
		veilOP.FilterDescendantsInstances = { cam, plr.Character }
		local seen = {}
		local deep = DIST + math.max(part.Size.X, part.Size.Y) * 0.6 -- the panel is yawed and pitched, so its far corner stands deeper than DIST (lk1201: a camp crate covered the quests card's lower left)
		for _, q in workspace:GetPartBoundsInBox(cam.CFrame * CFrame.new(0, 0, -deep / 2), Vector3.new(part.Size.X + 0.6, part.Size.Y + 0.6, deep), veilOP) do
			if q.Transparency < 1 then
				if veiled[q] == nil then veiled[q] = q.LocalTransparencyModifier end
				q.LocalTransparencyModifier = math.max(veiled[q], 0.85)
				seen[q] = true
				for _, t in q:GetChildren() do -- LocalTransparencyModifier skips a part's Textures and Decals: a textured camp arm stayed opaque over the quests card (lk1201b)
					if t:IsA("Decal") then
						if veiledTex[t] == nil then veiledTex[t] = t.Transparency end
						t.Transparency = math.max(veiledTex[t], 0.85)
						seen[t] = true
					end
				end
			end
		end
		for q, v in veiled do if not seen[q] then if q.Parent then q.LocalTransparencyModifier = v end veiled[q] = nil end end
		for t, v in veiledTex do if not seen[t] then if t.Parent then t.Transparency = v end veiledTex[t] = nil end end
		local top, area = nil, 0 -- the open menu: the biggest frame on the panel
		for f in held do
			if f.Parent == sg and f.Visible then
				local a = f.AbsoluteSize.X * f.AbsoluteSize.Y
				if a > area then top, area = f, a end
			end
		end
		layersOn(top ~= nil and area > 400)
		if top then
			for name, l in layers do
				l.sg.CanvasSize = canvas
				l.part.Size = part.Size
				l.part.CFrame = part.CFrame * CFrame.new(0, 0, l.z) -- +z: away from the eye (the front face looks back at it)
				local off = name == "Back" and Vector2.new(canvas.Y * 0.012, canvas.Y * 0.016) or Vector2.zero
				local pad = name == "Frost" and canvas.Y * 0.006 or 0
				-- a layer nearer or farther than the menu looks bigger or smaller from 0.7 studs: scale its rectangle about the canvas
				-- middle so it lines up with the menu (Orchestrator round 3: the front rim floated ~30 px outside the forge); the Back
				-- plate keeps its look of a card lifted off the page
				local k = name == "Back" and 1 or (DIST + l.z) / DIST
				local mid = canvas / 2
				local p0 = mid + (Vector2.new(top.AbsolutePosition.X + off.X - pad, top.AbsolutePosition.Y + off.Y - pad) - mid) * k
				l.rect.Position = UDim2.fromOffset(p0.X, p0.Y)
				l.rect.Size = UDim2.fromOffset((top.AbsoluteSize.X + pad * 2) * k, (top.AbsoluteSize.Y + pad * 2) * k)
			end
		end
	end)

	plr:GetAttributeChangedSignal("DevFlatUI"):Connect(function() -- a test can put every menu back on the flat HUD
		if plr:GetAttribute("DevFlatUI") then
			for f in held do release(f) end
			RunService:UnbindFromRenderStep("PixelSpatialPanels")
			sg.Enabled, hook.spatialOpen, live, part.CanQuery = false, false, false, false
			layersOn(false)
		end
	end)
end

return M
