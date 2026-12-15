-- World decor helpers (trees, palms, bushes, lamps, monobloc chairs, tables, banderitas, labels)
-- plus overlap checks against the map. Used from Studio's command bar / MCP to build the map;
-- not used at runtime. Synced into ServerStorage.WorldKit by Rojo.
local CS = game:GetService("CollectionService")
local K = {}

-- The Blender street kit (StreetKit.luau), when it's loaded into ServerStorage.
local function streetKit()
	if game:GetService("ServerStorage"):FindFirstChild("StreetKit") then
		return require(script.Parent.StreetKit)
	end
	return nil
end

local map = workspace:FindFirstChild("Map") or Instance.new("Folder")
map.Name = "Map"
map.Parent = workspace
local decor = map:FindFirstChild("Decor") or Instance.new("Folder")
decor.Name = "Decor"
decor.Parent = map
K.Decor = decor

function K.folder(name)
	local f = decor:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = decor
	return f
end
K.Flat = K.folder("Flat") -- grass, paths, crosswalks: ignored by overlap checks

function K.part(parent, props)
	local p = Instance.new(props.ClassName or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k ~= "ClassName" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

function K.cyl(parent, a, b, diameter, props)
	local len = (b - a).Magnitude
	props = props or {}
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(len, diameter, diameter)
	props.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	return K.part(parent, props)
end

function K.disc(parent, center, diameter, thickness, props)
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(thickness, diameter, diameter)
	props.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	return K.part(parent, props)
end

local IGNORE = { Ground = true, Zone = true, BeggingZone = true, PlazaSafeZone = true, SafeZone = true }
function K.params()
	local list = { K.Flat, workspace.Terrain }
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and (IGNORE[d.Name] or d.Name:find("Zone")) then
			table.insert(list, d)
		end
	end
	local p = OverlapParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = list
	return p
end
local params = nil
function K.refresh()
	params = K.params()
end
function K.clear(cf, size)
	params = params or K.params()
	return #workspace:GetPartBoundsInBox(cf, size, params) == 0
end

local doors = nil
function K.nearDoor(pos, r)
	if not doors then
		doors = {}
		for _, tag in { "BukasPintoDoor", "ShopCounter", "Poso" } do
			for _, d in CS:GetTagged(tag) do
				if d:IsA("BasePart") then table.insert(doors, d.Position) end
			end
		end
	end
	for _, d in doors do
		if ((d - pos) * Vector3.new(1, 0, 1)).Magnitude < r then return true end
	end
	return false
end

-- NPC errand areas (Jobs.NPC.Areas) other than the Plaza: keep trees out of them.
K.NoTreeAreas = {
	{ -178, -178, 178, -172 }, { -170, -248, 170, -230 }, { -176, -545, -170, -320 }, { 170, -545, 176, -320 },
	{ 270, -80, 530, -70 }, { 270, 60, 530, 70 },
}
function K.inNoTreeArea(pos, pad)
	for _, a in K.NoTreeAreas do
		if pos.X > a[1] - pad and pos.X < a[3] + pad and pos.Z > a[2] - pad and pos.Z < a[4] + pad then return true end
	end
	return false
end

-- Free spot for a tree at ground position pos (no buildings, roads, water, other decor).
function K.treeSpot(pos, radius)
	radius = radius or 4
	if K.nearDoor(pos, 14) then return false end
	if not K.clear(CFrame.new(pos + Vector3.new(0, 0.1, 0)), Vector3.new(radius * 1.5, 0.6, radius * 1.5)) then return false end
	return K.clear(CFrame.new(pos + Vector3.new(0, 10, 0)), Vector3.new(radius * 2, 18, radius * 2))
end

local LEAF = { Color3.fromRGB(70, 130, 50), Color3.fromRGB(85, 145, 55), Color3.fromRGB(60, 115, 45), Color3.fromRGB(95, 150, 60) }
local FROND = { Color3.fromRGB(80, 150, 60), Color3.fromRGB(95, 160, 65), Color3.fromRGB(70, 135, 50) }

function K.roundTree(parent, pos, scale, rng)
	local m = Instance.new("Model")
	m.Name = "Tree"
	local h = 8 * scale
	K.cyl(m, pos - Vector3.new(0, 0.5, 0), pos + Vector3.new(0, h, 0), 1.5 * scale, { Material = Enum.Material.Wood, Color = Color3.fromRGB(100, 72, 48), Name = "Trunk" })
	local leafColor = LEAF[rng:NextInteger(1, #LEAF)]
	local function leaf(offset, size)
		K.part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * size, CFrame = CFrame.new(pos + offset), Material = Enum.Material.LeafyGrass, Color = leafColor:Lerp(LEAF[rng:NextInteger(1, #LEAF)], 0.5), CanCollide = false, Name = "Leaves" })
	end
	leaf(Vector3.new(0, h + 2.5 * scale, 0), 10 * scale)
	for i = 1, 3 do
		local a = math.rad(i * 120 + rng:NextNumber(-30, 30))
		local r = 3.6 * scale
		local branchEnd = pos + Vector3.new(math.cos(a) * r * 0.7, h * 0.8, math.sin(a) * r * 0.7)
		K.cyl(m, pos + Vector3.new(0, h * 0.55, 0), branchEnd, 0.7 * scale, { Material = Enum.Material.Wood, Color = Color3.fromRGB(100, 72, 48), CanCollide = false })
		leaf(Vector3.new(math.cos(a) * r, h + rng:NextNumber(0, 1.5) * scale, math.sin(a) * r), rng:NextNumber(7, 8.5) * scale)
	end
	m.Parent = parent
	return m
end

function K.palm(parent, pos, height, rng)
	local m = Instance.new("Model")
	m.Name = "Palm"
	local lean = rng:NextNumber(0, 2 * math.pi)
	local lx, lz = math.cos(lean), math.sin(lean)
	local n = 7
	local len = height / n
	local p = pos - Vector3.new(0, 0.5, 0)
	for i = 1, n do
		local t = math.rad(3 + i * 2.5)
		local d = Vector3.new(lx * math.sin(t), math.cos(t), lz * math.sin(t))
		local q = p + d * len
		K.cyl(m, p, q + d * 0.15, 1.7 - i * 0.08, { Material = Enum.Material.Wood, Color = if i % 2 == 0 then Color3.fromRGB(150, 120, 85) else Color3.fromRGB(135, 105, 75), Name = "Trunk", CanCollide = i <= 2 })
		p = q
	end
	local top = p
	for i = 1, 3 do
		local a = math.rad(i * 120)
		K.part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * 1.1, CFrame = CFrame.new(top + Vector3.new(math.cos(a) * 0.7, -0.6, math.sin(a) * 0.7)), Color = Color3.fromRGB(90, 110, 40), CanCollide = false })
	end
	local count = 9
	for i = 1, count do
		local yaw = math.rad(i * (360 / count) + rng:NextNumber(-12, 12))
		local dir = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
		local color = FROND[rng:NextInteger(1, #FROND)]
		local up = rng:NextNumber(0.25, 0.5)
		local a = top
		local b = a + (dir + Vector3.new(0, up, 0)).Unit * 4.5
		local c = b + (dir + Vector3.new(0, -0.9, 0)).Unit * 5.5
		for _, seg in { { a, b, 2 }, { b, c, 1.6 } } do
			local s, e, w = seg[1], seg[2], seg[3]
			K.part(m, { Size = Vector3.new(w, 0.15, (e - s).Magnitude + 0.3), CFrame = CFrame.lookAt((s + e) / 2, e), Material = Enum.Material.Grass, Color = color, CanCollide = false, Name = "Frond" })
		end
	end
	m.Parent = parent
	return m
end

function K.bush(parent, pos, rng)
	local m = Instance.new("Model")
	m.Name = "Bush"
	for i = 1, rng:NextInteger(2, 3) do
		local s = rng:NextNumber(2.5, 4)
		K.part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * s, CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-1.2, 1.2), s * 0.35, rng:NextNumber(-1.2, 1.2))), Material = Enum.Material.LeafyGrass, Color = LEAF[rng:NextInteger(1, #LEAF)], CanCollide = false })
	end
	m.Parent = parent
	local sk = streetKit()
	if sk then
		sk.convertBush(m)
	end
	return m
end

-- Grass square at the foot of a street tree, with a low curb.
function K.treePit(pos)
	K.part(K.Flat, { Size = Vector3.new(7, 0.2, 7), CFrame = CFrame.new(pos + Vector3.new(0, 0.1, 0)), Material = Enum.Material.Concrete, Color = Color3.fromRGB(175, 170, 160), Name = "TreePitCurb" })
	K.part(K.Flat, { Size = Vector3.new(6, 0.22, 6), CFrame = CFrame.new(pos + Vector3.new(0, 0.11, 0)), Material = Enum.Material.Grass, Color = Color3.fromRGB(90, 140, 60), Name = "Grass" })
end

local LAMP_DARK = Color3.fromRGB(40, 52, 48)
function K.lamp(parent, pos, facing, range)
	local m = Instance.new("Model")
	m.Name = "StreetLamp"
	facing = (facing * Vector3.new(1, 0, 1)).Unit
	K.cyl(m, pos, pos + Vector3.new(0, 0.8, 0), 1.3, { Color = LAMP_DARK, Material = Enum.Material.Metal })
	K.cyl(m, pos, pos + Vector3.new(0, 13, 0), 0.45, { Color = LAMP_DARK, Material = Enum.Material.Metal, Name = "Pole" })
	local armEnd = pos + Vector3.new(0, 13, 0) + facing * 2.6
	K.cyl(m, pos + Vector3.new(0, 12.6, 0), armEnd, 0.25, { Color = LAMP_DARK, Material = Enum.Material.Metal, CanCollide = false })
	local headCf = CFrame.lookAt(armEnd - Vector3.new(0, 0.2, 0), armEnd - Vector3.new(0, 0.2, 0) + facing)
	K.part(m, { Size = Vector3.new(1.4, 0.5, 1.8), CFrame = headCf, Color = LAMP_DARK, Material = Enum.Material.Metal, CanCollide = false })
	local bulb = K.part(m, { Size = Vector3.new(1, 0.2, 1.4), CFrame = headCf * CFrame.new(0, -0.32, 0), Color = Color3.fromRGB(255, 218, 160), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Name = "Bulb" })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 205, 150)
	light.Brightness = 0.5
	light.Range = range or 22
	light.Shadows = false
	light.Parent = bulb
	m.Parent = parent
	local sk = streetKit()
	if sk then
		sk.convertLamp(m)
	end
	return m
end

-- Monobloc plastic chair facing `facing`; the seat is tagged Bench (FaceFront) so NPCs can sit.
function K.chair(parent, pos, facing, color)
	local m = Instance.new("Model")
	m.Name = "Chair"
	local cf = CFrame.lookAt(pos, pos + (facing * Vector3.new(1, 0, 1)).Unit)
	local seat = K.part(m, { Size = Vector3.new(2, 0.25, 2), CFrame = cf * CFrame.new(0, 1.6, 0), Color = color, Material = Enum.Material.Plastic, Name = "ChairSeat" })
	seat:SetAttribute("FaceFront", true)
	seat:AddTag("Bench")
	for _, o in { { -0.85, -0.85 }, { 0.85, -0.85 }, { -0.85, 0.85 }, { 0.85, 0.85 } } do
		K.part(m, { Size = Vector3.new(0.25, 1.6, 0.25), CFrame = cf * CFrame.new(o[1], 0.8, o[2]), Color = color, Material = Enum.Material.Plastic, CanCollide = false })
	end
	K.part(m, { Size = Vector3.new(2, 2.1, 0.22), CFrame = cf * CFrame.new(0, 2.75, 0.95) * CFrame.Angles(math.rad(10), 0, 0), Color = color, Material = Enum.Material.Plastic, CanCollide = false })
	for _, x in { -1.05, 1.05 } do
		K.part(m, { Size = Vector3.new(0.22, 0.2, 1.8), CFrame = cf * CFrame.new(x, 2.4, 0.05), Color = color, Material = Enum.Material.Plastic, CanCollide = false })
	end
	m.Parent = parent
	local sk = streetKit()
	if sk then
		sk.convertChair(m)
	end
	return m
end

function K.roundTable(parent, pos, color, umbrellaColor)
	local m = Instance.new("Model")
	m.Name = "Table"
	K.disc(m, pos + Vector3.new(0, 2.7, 0), 4.2, 0.2, { Color = color, Material = Enum.Material.Plastic })
	K.cyl(m, pos, pos + Vector3.new(0, 2.7, 0), 0.4, { Color = color, Material = Enum.Material.Plastic })
	K.disc(m, pos + Vector3.new(0, 0.1, 0), 2, 0.2, { Color = color, Material = Enum.Material.Plastic })
	if umbrellaColor then
		K.cyl(m, pos + Vector3.new(0, 2.7, 0), pos + Vector3.new(0, 8, 0), 0.2, { Color = Color3.fromRGB(230, 230, 230), CanCollide = false })
		K.disc(m, pos + Vector3.new(0, 7.8, 0), 7, 0.3, { Color = umbrellaColor, Material = Enum.Material.Fabric, CanCollide = false })
		K.disc(m, pos + Vector3.new(0, 8.05, 0), 4, 0.3, { Color = umbrellaColor:Lerp(Color3.new(1, 1, 1), 0.3), Material = Enum.Material.Fabric, CanCollide = false })
	end
	m.Parent = parent
	local sk = streetKit()
	if sk then
		sk.convertTable(m)
	end
	return m
end

local FLAGS = { Color3.fromRGB(220, 50, 50), Color3.fromRGB(250, 200, 40), Color3.fromRGB(40, 90, 210), Color3.fromRGB(245, 245, 245), Color3.fromRGB(60, 170, 80), Color3.fromRGB(240, 120, 180) }
-- Banderitas: a string of small flags between a and b, sagging in the middle.
function K.bunting(parent, a, b, sag)
	local m = Instance.new("Model")
	m.Name = "Banderitas"
	local len = (b - a).Magnitude
	local n = math.floor(len / 1.5)
	local prev = a
	local flat = ((b - a) * Vector3.new(1, 0, 1)).Unit
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
		K.part(m, { Size = Vector3.new(0.06, 0.06, (p - prev).Magnitude), CFrame = CFrame.lookAt((p + prev) / 2, p), Color = Color3.fromRGB(40, 40, 40), CanCollide = false, CastShadow = false })
		if i < n then
			local cf = CFrame.lookAt(p, p + flat) * CFrame.new(0, -0.45, 0) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(45))
			K.part(m, { Size = Vector3.new(0.75, 0.75, 0.04), CFrame = cf, Color = FLAGS[(i % #FLAGS) + 1], Material = Enum.Material.Fabric, CanCollide = false, CastShadow = false })
		end
		prev = p
	end
	m.Parent = parent
	local sk = streetKit()
	if sk then
		sk.convertBunting(m)
	end
	return m
end

function K.label(part, face, text, color, font, bg)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = if bg then 0 else 1
	if bg then l.BackgroundColor3 = bg end
	l.Text = text
	l.TextScaled = true
	l.Font = font or Enum.Font.FredokaOne
	l.TextColor3 = color
	l.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0); pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.1, 0); pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = l
	gui.Parent = part
	return gui
end

return K
