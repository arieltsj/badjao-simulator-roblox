-- Stylized cartoon building kit: shells with real door/window openings, grilles, roofs, trims,
-- awnings, readable signs, interior props and parking lots. Used from Studio's command bar / MCP to
-- build the city; not used at runtime. Synced into ServerStorage.WorldKit by Rojo.
--
-- Conventions: a building's CFrame `cf` sits at ground level in the middle of its footprint and
-- faces the street (cf.LookVector points out of the front door). Width W runs along local X,
-- depth D along local Z (the front wall is at z = -D/2). Ground is at y = 0.
--
-- NPC markers (read by the NPCs service):
--   * a part tagged "NPCIndoorSpot" inside an enterable building: roaming NPCs may walk in through
--     the door, stand there for a while, then walk back out (no teleporting);
--   * chair seats tagged "Bench" (FaceFront) work indoors too.

local CS = game:GetService("CollectionService")
local K = require(script.Parent.DecorKit)

local B = {}
B.K = K

local T = 0.8 -- wall thickness
B.T = T

-- Palette: soft, saturated cartoon colours.
B.C = {
	Cream = Color3.fromRGB(250, 238, 212),
	Mint = Color3.fromRGB(160, 220, 190),
	Salmon = Color3.fromRGB(245, 165, 140),
	Sky = Color3.fromRGB(150, 200, 235),
	Butter = Color3.fromRGB(250, 220, 120),
	Lilac = Color3.fromRGB(200, 175, 230),
	White = Color3.fromRGB(245, 243, 238),
	Trim = Color3.fromRGB(95, 70, 60),
	TrimLight = Color3.fromRGB(235, 225, 205),
	Wood = Color3.fromRGB(150, 100, 60),
	DarkWood = Color3.fromRGB(105, 70, 45),
	-- Window and door panes use transparent SmoothPlastic, never the Glass material: Glass hides
	-- transparent parts behind it, and the mesh trees' leaves are transparent (Transparency 0.02).
	Glass = Color3.fromRGB(170, 215, 235),
	Grille = Color3.fromRGB(55, 55, 60),
	RoofRed = Color3.fromRGB(200, 80, 60),
	RoofTeal = Color3.fromRGB(70, 150, 150),
	RoofGrey = Color3.fromRGB(160, 165, 170),
	Concrete = Color3.fromRGB(190, 185, 175),
	Asphalt = Color3.fromRGB(70, 70, 75),
}

local VARIANTS = { Roof = "CorrugatedRoof", Wall = "PaintedWall", Tiles = "CheckerTiles" }

local function box(parent, cf, size, color, material, props)
	local p = props or {}
	p.CFrame = cf
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	return K.part(parent, p)
end
B.box = box

local function wallPart(parent, cf, size, color)
	return box(parent, cf, size, color, Enum.Material.SmoothPlastic, { Name = "Wall" }) -- flat cartoon colour
end

------------------------------------------------------------------ Openings

-- Builds one straight wall along the X axis of `frame` (frame's -Z points outside) from x0..x1 and
-- y0..y1, leaving holes for `openings` = { {x = centre, w, y = bottom, h, kind = "door"|"window"|
-- "glass"|"stall"|"none"} }. Each opening gets its frame/glass/grille detail.
function B.wall(parent, frame, x0, x1, y0, y1, color, openings)
	openings = openings or {}
	table.sort(openings, function(a, b) return a.x < b.x end)
	local cursor = x0
	local function piece(a, b, c, d)
		if b - a > 0.05 and d - c > 0.05 then
			wallPart(parent, frame * CFrame.new((a + b) / 2, (c + d) / 2, 0), Vector3.new(b - a, d - c, T), color)
		end
	end
	for _, o in openings do
		local ox0, ox1 = o.x - o.w / 2, o.x + o.w / 2
		local oy0, oy1 = o.y, o.y + o.h
		piece(cursor, ox0, y0, y1)
		piece(ox0, ox1, y0, oy0)
		piece(ox0, ox1, oy1, y1)
		cursor = ox1
		B.openingDetail(parent, frame, o)
	end
	piece(cursor, x1, y0, y1)
end

-- Frame, sill, glass and grille for one opening.
function B.openingDetail(parent, frame, o)
	local kind = o.kind or "window"
	if kind == "none" then
		return
	end
	-- optional replacement (e.g. BarangayKit.opening, set by TownAreas while it builds Area A)
	if B.openingHook and B.openingHook(parent, frame, o) then
		return
	end
	local trim = o.trim or B.C.Trim
	local z = -T / 2 - 0.15
	local cx, cy = o.x, o.y + o.h / 2
	local function at(x, y, zz) return frame * CFrame.new(x, y, zz or z) end
	-- frame: sides and top (chunky cartoon trim)
	box(parent, at(cx - o.w / 2 - 0.25, cy), Vector3.new(0.5, o.h + 0.5, 0.5), trim, nil, { CanCollide = false })
	box(parent, at(cx + o.w / 2 + 0.25, cy), Vector3.new(0.5, o.h + 0.5, 0.5), trim, nil, { CanCollide = false })
	box(parent, at(cx, o.y + o.h + 0.3), Vector3.new(o.w + 1, 0.6, 0.6), trim, nil, { CanCollide = false })
	if kind == "window" or kind == "glass" then
		box(parent, at(cx, o.y - 0.2, z - 0.1), Vector3.new(o.w + 1.2, 0.4, 0.9), trim, nil, { CanCollide = false, Name = "Sill" })
		box(parent, at(cx, cy, 0), Vector3.new(o.w, o.h, 0.15), B.C.Glass, Enum.Material.SmoothPlastic, { Transparency = if kind == "glass" then 0.55 else 0.35, Name = "Glass" })
		if kind == "glass" then
			-- shop window mullions
			for i = 1, math.floor(o.w / 4) do
				local x = cx - o.w / 2 + i * (o.w / (math.floor(o.w / 4) + 1))
				box(parent, at(x, cy, -0.1), Vector3.new(0.25, o.h, 0.25), trim, nil, { CanCollide = false })
			end
		end
	end
	if o.grille then
		-- iron grille ("rehas") in front of the window: bars with a diamond row
		local n = math.max(2, math.floor(o.w / 0.9))
		for i = 1, n - 1 do
			local x = cx - o.w / 2 + i * o.w / n
			box(parent, at(x, cy, z - 0.25), Vector3.new(0.14, o.h, 0.14), B.C.Grille, Enum.Material.Metal, { CanCollide = false, CastShadow = false })
		end
		for _, fy in { 0.3, 0.7 } do
			box(parent, at(cx, o.y + o.h * fy, z - 0.25), Vector3.new(o.w, 0.14, 0.14), B.C.Grille, Enum.Material.Metal, { CanCollide = false, CastShadow = false })
		end
	end
	if kind == "door" and o.closed then
		-- closed front door with a small window and a knob
		box(parent, frame * CFrame.new(cx, cy, 0), Vector3.new(o.w, o.h, 0.4), o.closed, Enum.Material.Wood, { Name = "DoorPanel" })
		box(parent, frame * CFrame.new(cx, o.y + o.h * 0.72, -0.25), Vector3.new(o.w * 0.45, o.h * 0.22, 0.1), B.C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.3, CanCollide = false })
		box(parent, frame * CFrame.new(cx + o.w * 0.32, o.y + o.h * 0.45, -0.3), Vector3.new(0.3, 0.3, 0.3), Color3.fromRGB(220, 190, 90), Enum.Material.Metal, { CanCollide = false })
	elseif kind == "door" and o.panel then
		-- door left open, swung inward against the wall
		local hinge = frame * CFrame.new(cx - o.w / 2 + 0.1, o.y, 0)
		box(parent, hinge * CFrame.new(0.1, o.h / 2 - 0.1, o.w / 2) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(o.w - 0.2, o.h - 0.2, 0.2), o.panel, Enum.Material.Wood, { CanCollide = false, Name = "DoorPanel" })
	end
end

------------------------------------------------------------------ Shell

-- spec = {
--   W, D, H (per floor, default 11), floors (1..3), wall (Color3), trim, base (plinth colour),
--   front, back, left, right = openings per floor: { [1] = {...openings}, [2] = {...} },
--   roof = "shed" | "gable" | "flat", roofColor, floorTiles (bool), interiorWall (Color3),
--   noFloor (bool: open-front stalls with their own floor) }
-- Returns the Model.
function B.shell(parent, name, cf, spec)
	local m = Instance.new("Model")
	m.Name = name
	local W, D, H, floors = spec.W, spec.D, spec.H or 11, spec.floors or 1
	local wall, trim = spec.wall or B.C.Cream, spec.trim or B.C.Trim
	local Htot = H * floors

	local sides = {
		front = { cf * CFrame.new(0, 0, -D / 2), W + T },
		back = { cf * CFrame.new(0, 0, D / 2) * CFrame.Angles(0, math.pi, 0), W + T },
		left = { cf * CFrame.new(-W / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), D - T },
		right = { cf * CFrame.new(W / 2, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), D - T },
	}
	for sideName, s in sides do
		local frame, len = s[1], s[2]
		local perFloor = spec[sideName] or {}
		for f = 1, floors do
			local y0 = (f - 1) * H
			local ops = {}
			for _, o in perFloor[f] or {} do
				local copy = table.clone(o)
				copy.y = y0 + (o.y or 0)
				table.insert(ops, copy)
			end
			B.wall(m, frame, -len / 2, len / 2, y0, y0 + H, wall, ops)
		end
	end

	-- floor slabs
	if not spec.noFloor then
		box(m, cf * CFrame.new(0, 0.2, 0), Vector3.new(W - T, 0.4, D - T), B.C.White, Enum.Material.CeramicTiles, { MaterialVariant = VARIANTS.Tiles, Name = "Floor" })
	end
	for f = 1, floors - 1 do
		box(m, cf * CFrame.new(0, f * H, 0), Vector3.new(W + T, 0.6, D + T), wall:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.Concrete, { Name = "FloorSlab" })
		-- cartoon floor band around the outside: a ring on the walls (a solid box would show as the
		-- ceiling below and the floor above)
		for _, s in { { 0, -D / 2, W + T + 0.6, T + 0.6 }, { 0, D / 2, W + T + 0.6, T + 0.6 }, { -W / 2, 0, T + 0.6, D - T }, { W / 2, 0, T + 0.6, D - T } } do
			box(m, cf * CFrame.new(s[1], f * H, s[2]), Vector3.new(s[3], 0.8, s[4]), trim, nil, { CanCollide = false, Name = "Band" })
		end
	end
	-- corner pilasters
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		box(m, cf * CFrame.new(c[1] * W / 2, Htot / 2, c[2] * D / 2), Vector3.new(T + 0.7, Htot, T + 0.7), trim, nil, { Name = "Pilaster" })
	end
	-- plinth strip along the bottom of the outside walls (skips nothing: low enough to step over)
	box(m, cf * CFrame.new(0, 0.3, -D / 2 - T / 2 - 0.1), Vector3.new(W + T, 0.6, 0.3), trim:Lerp(Color3.new(0, 0, 0), 0.2), nil, { CanCollide = false, Name = "Plinth" })

	B.roof(m, cf, W, D, Htot, spec.roof or "shed", spec.roofColor or B.C.RoofRed, trim, wall)
	m.Parent = parent
	return m
end

-- Roofs sit on top of the walls at height Ht.
function B.roof(m, cf, W, D, Ht, kind, color, trim, wall)
	box(m, cf * CFrame.new(0, Ht + 0.3, 0), Vector3.new(W + T, 0.6, D + T), wall:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Concrete, { Name = "Ceiling" })
	local function sheet(c, size)
		return box(m, c, size, color, Enum.Material.Metal, { MaterialVariant = VARIANTS.Roof, Name = "Roof" })
	end
	if kind == "shed" then
		local rise, run = 3, D + 3
		local a = math.atan2(rise, run)
		sheet(cf * CFrame.new(0, Ht + 0.6 + rise / 2, 0) * CFrame.Angles(a, 0, 0), Vector3.new(W + 3, 0.35, math.sqrt(run * run + rise * rise)))
		for _, x in { -W / 2, W / 2 } do
			box(m, cf * CFrame.new(x, Ht + 0.6 + rise / 2, 0) * CFrame.Angles(0, math.pi, 0), Vector3.new(T, rise, D + T), wall, Enum.Material.SmoothPlastic, { ClassName = "WedgePart" })
		end
		-- fascia board along the front edge
		box(m, cf * CFrame.new(0, Ht + 0.6 + rise + 0.1, -run / 2), Vector3.new(W + 3.2, 0.8, 0.3), trim, nil, { CanCollide = false })
	elseif kind == "gable" then
		local rise, run = 4.5, D / 2 + 1.5
		local a = math.atan2(rise, run)
		local len = math.sqrt(run * run + rise * rise)
		sheet(cf * CFrame.new(0, Ht + 0.6 + rise / 2, -run / 2) * CFrame.Angles(-a, 0, 0), Vector3.new(W + 3, 0.35, len))
		sheet(cf * CFrame.new(0, Ht + 0.6 + rise / 2, run / 2) * CFrame.Angles(a, 0, 0), Vector3.new(W + 3, 0.35, len))
		K.cyl(m, (cf * CFrame.new(-W / 2 - 1.6, Ht + 0.75 + rise, 0)).Position, (cf * CFrame.new(W / 2 + 1.6, Ht + 0.75 + rise, 0)).Position, 0.7, { Color = trim, Name = "Ridge" })
		for _, x in { -W / 2, W / 2 } do
			box(m, cf * CFrame.new(x, Ht + 0.6 + rise / 2, -D / 4), Vector3.new(T, rise, D / 2), wall, Enum.Material.SmoothPlastic, { ClassName = "WedgePart" })
			box(m, cf * CFrame.new(x, Ht + 0.6 + rise / 2, D / 4) * CFrame.Angles(0, math.pi, 0), Vector3.new(T, rise, D / 2), wall, Enum.Material.SmoothPlastic, { ClassName = "WedgePart" })
		end
	else -- flat with parapet
		for _, s in { { 0, -D / 2, W + T + 0.6, 0.6 }, { 0, D / 2, W + T + 0.6, 0.6 }, { -W / 2, 0, 0.6, D + T }, { W / 2, 0, 0.6, D + T } } do
			box(m, cf * CFrame.new(s[1], Ht + 1.4, s[2]), Vector3.new(s[3], 1.6, s[4]), trim, nil, { Name = "Parapet" })
		end
	end
end

------------------------------------------------------------------ Facade details

-- Big readable sign: a framed board with chunky outlined text. `cf` = centre of the board, facing
-- the street. Keep text short (it is scaled to fit) and make the board at least 1.6 studs tall.
function B.sign(parent, cf, w, h, text, bg, fg, opts)
	opts = opts or {}
	local m = Instance.new("Model")
	m.Name = "Sign"
	box(m, cf * CFrame.new(0, 0, 0.12), Vector3.new(w + 0.6, h + 0.6, 0.3), opts.frame or B.C.Trim, nil, { CanCollide = false })
	local board = box(m, cf, Vector3.new(w, h, 0.3), bg, Enum.Material.SmoothPlastic, { CanCollide = false, Name = "Board" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	-- TextScaled tops out at 100 px, so tall boards (rooftop names) need fewer pixels per stud to fill
	gui.PixelsPerStud = if h > 3 then math.floor(110 / h) else 50
	gui.LightInfluence = 0.4
	gui.MaxDistance = 400
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = opts.font or Enum.Font.LuckiestGuy
	label.TextColor3 = fg
	label.TextStrokeTransparency = if opts.stroke == false then 1 else 0.2
	label.TextStrokeColor3 = opts.strokeColor or Color3.fromRGB(40, 30, 35)
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = label
	if opts.sub then
		-- a smaller second line under the name
		label.Size = UDim2.fromScale(1, 0.68)
		local sub = label:Clone()
		sub.Text = opts.sub
		sub.Size = UDim2.fromScale(1, 0.32)
		sub.Position = UDim2.fromScale(0, 0.68)
		sub.Font = Enum.Font.FredokaOne
		sub.TextStrokeTransparency = 1
		sub.TextColor3 = opts.subColor or fg
		sub.Parent = gui
	end
	gui.Parent = board
	if opts.light then
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Angle = 70
		l.Range = 10
		l.Brightness = 0.6
		l.Color = Color3.fromRGB(255, 230, 190)
		l.Parent = board
	end
	m.Parent = parent
	return m
end

-- "OPEN - Come in!" sign next to the door of a building players can enter.
function B.openSign(parent, cf)
	local m = Instance.new("Model")
	m.Name = "OpenSign"
	box(m, cf * CFrame.new(0, 0, 0.08), Vector3.new(3.6, 1.9, 0.15), Color3.fromRGB(40, 40, 45), nil, { CanCollide = false })
	local board = box(m, cf, Vector3.new(3.3, 1.6, 0.15), Color3.fromRGB(30, 30, 35), nil, { CanCollide = false, Name = "Board" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	local open = Instance.new("TextLabel")
	open.Size = UDim2.fromScale(1, 0.62)
	open.BackgroundTransparency = 1
	open.Text = "OPEN"
	open.TextScaled = true
	open.Font = Enum.Font.LuckiestGuy
	open.TextColor3 = Color3.fromRGB(110, 255, 140)
	open.Parent = gui
	local come = open:Clone()
	come.Text = "Come in!"
	come.Font = Enum.Font.FredokaOne
	come.TextColor3 = Color3.fromRGB(255, 220, 120)
	come.Size = UDim2.fromScale(1, 0.34)
	come.Position = UDim2.fromScale(0, 0.64)
	come.Parent = gui
	gui.Parent = board
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(120, 255, 150)
	glow.Range = 5
	glow.Brightness = 0.5
	glow.Parent = board
	m.Parent = parent
	return m
end

-- Striped fabric awning over a shopfront: `cf` = centre of its top edge on the wall, facing out.
function B.awning(parent, cf, w, depth, colorA, colorB)
	local m = Instance.new("Model")
	m.Name = "Awning"
	local drop = 1.6
	local a = math.atan2(drop, depth)
	local len = math.sqrt(depth * depth + drop * drop)
	local n = math.max(2, math.floor(w / 1.6))
	local sw = w / n
	for i = 0, n - 1 do
		local x = -w / 2 + sw * (i + 0.5)
		local col = if i % 2 == 0 then colorA else colorB
		box(m, cf * CFrame.new(x, -drop / 2, -depth / 2) * CFrame.Angles(a, 0, 0), Vector3.new(sw, 0.2, len), col, Enum.Material.Fabric, { CanCollide = false, Name = "Stripe" })
		-- scalloped valance
		box(m, cf * CFrame.new(x, -drop - 0.45, -depth), Vector3.new(sw, 0.9, 0.12), col, Enum.Material.Fabric, { CanCollide = false })
	end
	m.Parent = parent
	return m
end

-- Corrugated metal canopy on two posts (for stalls and sari-sari fronts).
function B.canopy(parent, cf, w, depth, height, color)
	local m = Instance.new("Model")
	m.Name = "Canopy"
	local drop = 1
	local a = math.atan2(drop, depth)
	box(m, cf * CFrame.new(0, height - drop / 2, -depth / 2) * CFrame.Angles(a, 0, 0), Vector3.new(w, 0.3, math.sqrt(depth * depth + drop * drop)), color, Enum.Material.Metal, { MaterialVariant = VARIANTS.Roof, Name = "Roof", CanCollide = false })
	for _, x in { -w / 2 + 0.4, w / 2 - 0.4 } do
		box(m, cf * CFrame.new(x, (height - drop) / 2, -depth + 0.4), Vector3.new(0.4, height - drop, 0.4), B.C.DarkWood, Enum.Material.Wood)
	end
	m.Parent = parent
	return m
end

function B.acUnit(parent, cf)
	local m = Instance.new("Model")
	m.Name = "AirCon"
	box(m, cf, Vector3.new(2.4, 1.6, 1.4), Color3.fromRGB(235, 235, 230), nil, { CanCollide = false })
	K.disc(m, (cf * CFrame.new(0.4, 0, -0.72)).Position, 1.1, 0.1, { Color = Color3.fromRGB(90, 90, 95), CanCollide = false }).CFrame = cf * CFrame.new(0.4, 0, -0.72) * CFrame.Angles(0, math.rad(90), 0)
	box(m, cf * CFrame.new(0, -0.95, -0.3), Vector3.new(2.6, 0.15, 1.6), B.C.Grille, Enum.Material.Metal, { CanCollide = false })
	m.Parent = parent
	return m
end

function B.waterTank(parent, pos, color)
	local m = Instance.new("Model")
	m.Name = "WaterTank"
	for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		box(m, CFrame.new(pos + Vector3.new(o[1] * 1.3, 1, o[2] * 1.3)), Vector3.new(0.3, 2, 0.3), B.C.Grille, Enum.Material.Metal)
	end
	K.cyl(m, pos + Vector3.new(0, 2, 0), pos + Vector3.new(0, 6, 0), 3.6, { Color = color or Color3.fromRGB(60, 90, 160), Material = Enum.Material.Plastic, Name = "Tank" })
	K.disc(m, pos + Vector3.new(0, 6.15, 0), 2.6, 0.3, { Color = (color or Color3.fromRGB(60, 90, 160)):Lerp(Color3.new(1, 1, 1), 0.2), Material = Enum.Material.Plastic })
	m.Parent = parent
	if game:GetService("ServerStorage"):FindFirstChild("StreetKit") then
		require(script.Parent.StreetKit).convertWaterTank(m)
	end
	return m
end

function B.plant(parent, pos, rng)
	local m = Instance.new("Model")
	m.Name = "PottedPlant"
	K.cyl(m, pos, pos + Vector3.new(0, 1.4, 0), 1.6, { Color = Color3.fromRGB(190, 100, 60), Material = Enum.Material.Plastic, CanCollide = false })
	for i = 1, 3 do
		local a = math.rad(i * 120 + rng:NextNumber(-20, 20))
		K.part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * rng:NextNumber(1.2, 1.8), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 0.4, 2, math.sin(a) * 0.4)), Material = Enum.Material.LeafyGrass, Color = Color3.fromRGB(80, 150, 60), CanCollide = false })
	end
	m.Parent = parent
	return m
end

-- Wooden power pole with a crossarm; B.wires strings sagging cables between poles.
function B.powerPole(parent, pos, facing)
	local m = Instance.new("Model")
	m.Name = "PowerPole"
	K.cyl(m, pos - Vector3.new(0, 0.5, 0), pos + Vector3.new(0, 22, 0), 0.9, { Color = Color3.fromRGB(110, 85, 60), Material = Enum.Material.Wood, Name = "Pole" })
	local right = Vector3.new(-facing.Z, 0, facing.X)
	local top = pos + Vector3.new(0, 20.5, 0)
	K.cyl(m, top - right * 3, top + right * 3, 0.4, { Color = Color3.fromRGB(110, 85, 60), Material = Enum.Material.Wood, CanCollide = false })
	-- transformer can on some poles
	K.cyl(m, pos + Vector3.new(0, 16, 0) + facing * 0.9, pos + Vector3.new(0, 18.5, 0) + facing * 0.9, 1.3, { Color = Color3.fromRGB(130, 135, 140), Material = Enum.Material.Metal, CanCollide = false })
	m.Parent = parent
	m:SetAttribute("Top", top)
	m:SetAttribute("Right", right)
	return m
end

function B.wires(parent, poleA, poleB)
	local ta, ra = poleA:GetAttribute("Top"), poleA:GetAttribute("Right")
	local tb, rb = poleB:GetAttribute("Top"), poleB:GetAttribute("Right")
	for _, o in { -2.6, -0.9, 0.9, 2.6 } do
		local a, b = ta + ra * o + Vector3.new(0, 0.3, 0), tb + rb * o + Vector3.new(0, 0.3, 0)
		local prev = a
		local n = 10
		for i = 1, n do
			local t = i / n
			local p = a:Lerp(b, t) - Vector3.new(0, 1.6 * 4 * t * (1 - t), 0)
			box(parent, CFrame.lookAt((prev + p) / 2, p), Vector3.new(0.08, 0.08, (p - prev).Magnitude + 0.05), Color3.fromRGB(30, 30, 30), nil, { CanCollide = false, CastShadow = false, Name = "Wire" })
			prev = p
		end
	end
end

------------------------------------------------------------------ Interior props

function B.counter(parent, cf, w, color, top)
	local m = Instance.new("Model")
	m.Name = "Counter"
	local body = box(m, cf * CFrame.new(0, 1.7, 0), Vector3.new(w, 3.4, 2.2), color or B.C.Wood, Enum.Material.WoodPlanks, { Name = "Counter" })
	box(m, cf * CFrame.new(0, 3.5, 0), Vector3.new(w + 0.3, 0.25, 2.5), top or B.C.White, Enum.Material.Marble)
	m.Parent = parent
	return m, body
end

local GOODS = { Color3.fromRGB(230, 70, 60), Color3.fromRGB(250, 200, 50), Color3.fromRGB(60, 130, 220), Color3.fromRGB(90, 190, 100), Color3.fromRGB(240, 140, 60), Color3.fromRGB(240, 240, 240), Color3.fromRGB(200, 120, 200) }
-- Shelf unit stocked with colourful boxes, cans and bottles. `cf` = floor centre, facing the aisle.
function B.shelf(parent, cf, w, rng, twoSided)
	local m = Instance.new("Model")
	m.Name = "Shelf"
	local depth = if twoSided then 2.4 else 1.4
	box(m, cf * CFrame.new(0, 3, 0), Vector3.new(w, 6, 0.3), Color3.fromRGB(220, 220, 225), Enum.Material.Metal)
	for level = 0, 3 do
		local y = 0.4 + level * 1.5
		box(m, cf * CFrame.new(0, y, 0), Vector3.new(w, 0.15, depth), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		for _, side in (if twoSided then { -1, 1 } else { -1 }) do
			local x = -w / 2 + 0.4
			while x < w / 2 - 0.4 do
				local s = Vector3.new(rng:NextNumber(0.5, 0.8), rng:NextNumber(0.6, 1.1), 0.6)
				local col = GOODS[rng:NextInteger(1, #GOODS)]
				if rng:NextNumber() < 0.4 then
					K.cyl(m, (cf * CFrame.new(x, y + 0.08, side * 0.5)).Position, (cf * CFrame.new(x, y + 0.08 + s.Y, side * 0.5)).Position, 0.5, { Color = col, CanCollide = false, CastShadow = false })
				else
					box(m, cf * CFrame.new(x, y + 0.08 + s.Y / 2, side * 0.5), s, col, nil, { CanCollide = false, CastShadow = false })
				end
				x += s.X + 0.12
			end
		end
	end
	m.Parent = parent
	return m
end

-- Glass-door drinks fridge against a wall.
function B.fridge(parent, cf, rng)
	local m = Instance.new("Model")
	m.Name = "Fridge"
	box(m, cf * CFrame.new(0, 3.3, 0), Vector3.new(3.4, 6.6, 2.2), Color3.fromRGB(235, 240, 245), Enum.Material.Metal)
	box(m, cf * CFrame.new(0, 5.9, -1.12), Vector3.new(3.4, 1, 0.1), Color3.fromRGB(220, 50, 50), Enum.Material.Neon, { CanCollide = false })
	for level = 0, 3 do
		for i = 0, 4 do
			K.cyl(m, (cf * CFrame.new(-1.2 + i * 0.6, 0.8 + level * 1.2, -0.7)).Position, (cf * CFrame.new(-1.2 + i * 0.6, 1.6 + level * 1.2, -0.7)).Position, 0.4, { Color = GOODS[rng:NextInteger(1, #GOODS)], CanCollide = false, CastShadow = false })
		end
	end
	box(m, cf * CFrame.new(0, 3, -1.15), Vector3.new(3.2, 5.6, 0.1), B.C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.6, CanCollide = false })
	m.Parent = parent
	return m
end

function B.ceilingFan(parent, pos)
	local m = Instance.new("Model")
	m.Name = "CeilingFan"
	K.cyl(m, pos, pos - Vector3.new(0, 1.2, 0), 0.2, { Color = Color3.fromRGB(240, 240, 240), CanCollide = false })
	K.disc(m, pos - Vector3.new(0, 1.3, 0), 0.9, 0.4, { Color = Color3.fromRGB(240, 240, 240), CanCollide = false })
	for i = 0, 2 do
		local a = math.rad(i * 120)
		box(m, CFrame.new(pos - Vector3.new(0, 1.35, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(1.6, 0, 0), Vector3.new(2.8, 0.1, 0.7), Color3.fromRGB(150, 110, 70), Enum.Material.Wood, { CanCollide = false })
	end
	m.Parent = parent
	return m
end

function B.ceilingLight(parent, pos, range)
	local p = box(parent, CFrame.new(pos), Vector3.new(3, 0.25, 0.6), Color3.fromRGB(255, 250, 235), Enum.Material.Neon, { CanCollide = false, CastShadow = false, Name = "CeilingLight" })
	-- A downward spot, not a PointLight: lights without shadows pass through floors, and a point light
	-- just under a ceiling floods the storey above (the Barangay Hall's 2nd floor was far too bright).
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Angle = 150
	l.Range = range or 18
	l.Brightness = 0.8
	l.Color = Color3.fromRGB(255, 245, 225)
	l.Shadows = false
	l.Parent = p
	return p
end

-- Menu board for eateries (big readable list).
function B.menuBoard(parent, cf, w, h, title, lines)
	local m = Instance.new("Model")
	m.Name = "MenuBoard"
	box(m, cf * CFrame.new(0, 0, 0.1), Vector3.new(w + 0.4, h + 0.4, 0.2), B.C.DarkWood, Enum.Material.Wood, { CanCollide = false })
	local board = box(m, cf, Vector3.new(w, h, 0.2), Color3.fromRGB(35, 55, 45), nil, { CanCollide = false, Name = "Board" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.3
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = gui
	local function line(text, scale, color, font)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(0.92, scale)
		l.BackgroundTransparency = 1
		l.Text = text
		l.TextScaled = true
		l.Font = font
		l.TextColor3 = color
		l.Parent = gui
	end
	line(title, 0.22, Color3.fromRGB(255, 215, 110), Enum.Font.LuckiestGuy)
	for _, t in lines do
		line(t, 0.7 / #lines, Color3.fromRGB(245, 245, 235), Enum.Font.FredokaOne)
	end
	gui.Parent = board
	m.Parent = parent
	return m
end

-- Invisible marker NPCs walk to inside a building (see the header comment).
function B.indoorSpot(parent, pos, facing)
	local p = box(parent, CFrame.lookAt(pos + Vector3.new(0, 0.1, 0), pos + Vector3.new(0, 0.1, 0) + facing), Vector3.new(2, 0.2, 2), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "NPCIndoorSpot",
	})
	p:AddTag("NPCIndoorSpot")
	return p
end

------------------------------------------------------------------ Lots

-- Parking lot: asphalt with painted stalls, wheel stops, a sign and an attendant booth. `cf` =
-- centre, facing the street (row 0 noses in toward +Z, away from the street; row 1 faces it).
-- cols stalls side by side, rows 1 or 2. Stalls are sized for roomy cartoon cars (~8x18 studs).
-- Each stall gets an invisible marker tagged "ParkingStall" (attributes Lot, Row, Col; LookVector =
-- the direction a parked car faces) and the booth a "ParkingBooth" tag, for the future parking
-- attendant job (guide NPC cars in and out of stalls).
function B.parking(parent, cf, cols, rows)
	local m = Instance.new("Model")
	m.Name = "ParkingLot"
	local sw, sd, aisle = 12, 21, 26
	local W = cols * sw + 4
	local D = rows * sd + aisle
	box(m, cf * CFrame.new(0, 0.08, 0), Vector3.new(W, 0.16, D), B.C.Asphalt, Enum.Material.Asphalt, { Name = "Lot" })
	for r = 0, rows - 1 do
		local zStart = D / 2 - sd - r * (sd + aisle)
		if r == 1 then zStart = -D / 2 end
		for c = 0, cols do
			local x = -cols * sw / 2 + c * sw
			box(m, cf * CFrame.new(x, 0.17, zStart + sd / 2), Vector3.new(0.35, 0.03, sd), Color3.fromRGB(245, 245, 245), nil, { CanCollide = false, CastShadow = false, Name = "Line" })
		end
		for c = 0, cols - 1 do
			local x = -cols * sw / 2 + (c + 0.5) * sw
			local stopZ = if r == 0 then D / 2 - 1.2 else -D / 2 + 1.2
			box(m, cf * CFrame.new(x, 0.35, stopZ), Vector3.new(6, 0.4, 0.7), Color3.fromRGB(230, 200, 60), Enum.Material.Concrete, { Name = "WheelStop" })
			-- marker for the parking attendant job
			local faceIn = if r == 0 then CFrame.Angles(0, math.pi, 0) else CFrame.new()
			local stall = box(m, cf * CFrame.new(x, 0.2, zStart + sd / 2) * faceIn, Vector3.new(sw - 1, 0.2, sd - 1), Color3.new(1, 1, 1), nil, {
				Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "ParkingStall",
			})
			stall:SetAttribute("Row", r)
			stall:SetAttribute("Col", c)
			stall:AddTag("ParkingStall")
		end
	end
	B.sign(m, cf * CFrame.new(-W / 2 + 2, 9, -D / 2 + 1), 4.5, 4.5, "P", Color3.fromRGB(40, 90, 190), Color3.new(1, 1, 1), { stroke = false })
	K.cyl(m, (cf * CFrame.new(-W / 2 + 2, 0, -D / 2 + 1.4)).Position, (cf * CFrame.new(-W / 2 + 2, 6.8, -D / 2 + 1.4)).Position, 0.35, { Color = B.C.Grille, Material = Enum.Material.Metal })
	-- attendant booth at the entrance corner (the future job's start point)
	local booth = cf * CFrame.new(W / 2 - 3, 0, -D / 2 + 3)
	local bm = Instance.new("Model")
	bm.Name = "AttendantBooth"
	box(bm, booth * CFrame.new(0, 0.2, 0), Vector3.new(4.4, 0.4, 4.4), B.C.Concrete, Enum.Material.Concrete)
	box(bm, booth * CFrame.new(0, 2, 1.8), Vector3.new(4, 3.6, 0.4), B.C.Butter)
	box(bm, booth * CFrame.new(1.8, 2, 0), Vector3.new(0.4, 3.6, 4), B.C.Butter) -- other side open (doorway)
	box(bm, booth * CFrame.new(0, 1.2, -1.8), Vector3.new(4, 2, 0.4), B.C.Butter)
	box(bm, booth * CFrame.new(0, 3.6, -1.8), Vector3.new(4, 2, 0.15), B.C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.5 })
	box(bm, booth * CFrame.new(0, 4.9, 0) * CFrame.Angles(math.rad(8), 0, 0), Vector3.new(5.4, 0.3, 5.6), B.C.RoofRed, Enum.Material.Metal, { MaterialVariant = VARIANTS.Roof })
	local booth0 = box(bm, booth * CFrame.new(0, 0.5, 0), Vector3.new(2, 0.2, 2), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "BoothSpot",
	})
	booth0:AddTag("ParkingBooth")
	bm.Parent = m
	m.Parent = parent
	return m
end

-- Sidewalk strip with a curb along a street edge: `cf` = centre, X along the street.
function B.sidewalk(parent, cf, length, width)
	box(parent, cf * CFrame.new(0, 0.3, 0), Vector3.new(length, 0.6, width), B.C.Concrete, Enum.Material.Pavement, { Name = "Sidewalk" })
	box(parent, cf * CFrame.new(0, 0.32, -width / 2 + 0.3), Vector3.new(length, 0.64, 0.6), Color3.fromRGB(220, 215, 205), Enum.Material.Concrete, { Name = "Curb" })
end

-- Road segment with centre dashes: `cf` = centre, X along the road.
function B.road(parent, cf, length, width)
	box(parent, cf * CFrame.new(0, -0.4, 0), Vector3.new(length, 1, width), B.C.Asphalt, Enum.Material.Asphalt, { Name = "Road" })
	local x = -length / 2 + 4
	while x < length / 2 - 4 do
		box(parent, cf * CFrame.new(x, 0.12, 0), Vector3.new(6, 0.05, 0.5), Color3.fromRGB(240, 200, 60), nil, { CanCollide = false, CastShadow = false, Name = "LaneDash" })
		x += 14
	end
end

return B
