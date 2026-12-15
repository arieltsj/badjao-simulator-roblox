-- Lv 10 Church & Event Plaza (map rework, 2026-12-14). Build-time only.
--   require(game.ServerStorage.WorldKit.TownPlaza).build()
-- Rebuilds workspace.Map.Zones.Plaza.Build. Directions follow Town: North = -Z, East = +X.
--
-- Plaza x -158..170, z -250..58 (main road sidewalk to the south, the river to the east, the highway
-- to the west). Layout, north to south:
--   church (NW, facing the fountain) · fiesta event stage · a row of fiesta stalls (N)
--   3v3 basketball court with bleachers (E) · gazebo
--   3-tier fountain under a canopy of banderitas, Rene's memorial (W)
--   food court tables · a row of food stalls and tents (S) · "PLAZA MALIGAYA" arch from the main road
-- Gameplay tags: BeggingZone (whole paved plaza), SafeZone (fountain core), Bench (benches, chairs,
-- bleachers, gazebo), VendorSpot (stalls, tents, carts), ShopCounter (Kwek-Kwek, Lugaw), Poso,
-- TrashCan, PayRespect (memorial). Markers for later: Hoop, CourtSpawn, EventStage.
-- No begging mats: players beg anywhere on the paving (the BeggingZone), seated on the floor.

local B = require(script.Parent.BuildKit)
local Town = require(script.Parent.Town)
local City = require(script.Parent.City)
local Shops = require(script.Parent.Shops)
local Restroom = require(script.Parent.DecorRestroom)

-- The Blender street kit (StreetKit.luau), when it's loaded into ServerStorage.
local function streetKit()
	if game:GetService("ServerStorage"):FindFirstChild("StreetKit") then
		return require(script.Parent.StreetKit)
	end
	return nil
end
local K, C = B.K, B.C
local box = B.box
local V = Vector3.new

local P = {}

local L = Town.L
local X0 = L.Hwy.X + L.Hwy.Road / 2 + L.Hwy.Walk -- -158
local X1 = L.EastRiver.X0 -- 170
local Z0 = L.Z0 -- -250
local Z1 = L.Main.Z - L.Main.Road / 2 - L.Main.Walk -- 58
local PAVE = { X0 = X0 + 10, X1 = X1 - 12, Z0 = Z0 + 12, Z1 = Z1 - 14 } -- -148..158, -238..44
local PY = 0.32 -- top of the paving
local C0 = V(-20, 0, -60) -- fountain centre
local ARCH_X = C0.X

local TERRACOTTA = Color3.fromRGB(196, 112, 82)
local TILE = Color3.fromRGB(214, 146, 112)
local STONE = Color3.fromRGB(215, 205, 185)
local BAMBOO = Color3.fromRGB(205, 175, 105)
local FIESTA = {
	Color3.fromRGB(225, 60, 55), Color3.fromRGB(250, 195, 45), Color3.fromRGB(45, 110, 215),
	Color3.fromRGB(60, 175, 95), Color3.fromRGB(240, 120, 175), Color3.fromRGB(245, 140, 50),
}

------------------------------------------------------------------ helpers

local function at(x, z, y)
	return V(x, y or PY, z)
end

local function cylY(parent, pos: Vector3, d: number, h: number, color, mat, props)
	props = props or {}
	props.Shape = Enum.PartType.Cylinder
	props.Size = V(h, d, d)
	props.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	props.Color = color
	props.Material = mat or Enum.Material.SmoothPlastic
	return K.part(parent, props)
end

local function marker(parent, cf: CFrame, name: string, tag: string?)
	local p = box(parent, cf, V(2, 1, 2), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = name,
	})
	if tag then
		p:AddTag(tag)
	end
	return p
end

local function vendorAt(parent, pos: Vector3, facing: Vector3)
	return marker(parent, CFrame.lookAt(pos + V(0, 0.5, 0), pos + V(0, 0.5, 0) + facing), "VendorSpot", "VendorSpot")
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

------------------------------------------------------------------ props

-- Fiesta canopy tent (cf = front-centre at ground, LookVector toward customers): 4 poles, a pitched
-- coloured canopy with a scalloped valance, a cloth-covered table of goods, a name board, a vendor.
local function tent(parent, cf: CFrame, color: Color3, title: string, rng, shopId: string?)
	local m = model(parent, "FiestaTent")
	local W, D, H = 10, 9, 8
	local c = cf * CFrame.new(0, 0, D / 2) -- footprint centre
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			box(m, c * CFrame.new(sx * (W / 2 - 0.3), H / 2, sz * (D / 2 - 0.3)), V(0.3, H, 0.3), C.White, Enum.Material.Metal, { Name = "Pole" })
		end
	end
	-- pitched canopy: two panels meeting over the middle, plus a white valance with coloured scallops
	for _, s in { -1, 1 } do
		box(m, c * CFrame.new(0, H + 0.9, s * D / 4) * CFrame.Angles(s * math.rad(22), 0, 0), V(W + 0.8, 0.25, D / 2 + 1.2), color, Enum.Material.Fabric, { CanCollide = false, Name = "Canopy" })
	end
	for _, s in { -1, 1 } do
		box(m, c * CFrame.new(0, H - 0.2, s * (D / 2 + 0.2)), V(W + 0.8, 0.9, 0.1), C.White, Enum.Material.Fabric, { CanCollide = false, CastShadow = false })
		box(m, c * CFrame.new(s * (W / 2 + 0.2), H - 0.2, 0), V(0.1, 0.9, D + 0.8), C.White, Enum.Material.Fabric, { CanCollide = false, CastShadow = false })
	end
	for i = 0, 4 do
		box(m, c * CFrame.new(-W / 2 + 1 + i * (W - 2) / 4, H - 0.85, -D / 2 - 0.25), V(1.2, 0.5, 0.1), color, Enum.Material.Fabric, { CanCollide = false, CastShadow = false })
	end
	-- table with a cloth and goods
	local _, counter = B.counter(m, cf * CFrame.new(0, 0, 1.6), W - 2, color:Lerp(C.White, 0.55), C.White)
	if shopId then
		counter:SetAttribute("ShopId", shopId)
		counter:AddTag("ShopCounter")
	end
	local goods = { Color3.fromRGB(240, 170, 60), Color3.fromRGB(200, 90, 50), Color3.fromRGB(250, 230, 160), Color3.fromRGB(130, 190, 90), Color3.fromRGB(230, 90, 120) }
	for i = 0, 4 do
		box(m, cf * CFrame.new(-3.2 + i * 1.6, 3.85, 1.6), V(1.1, 0.45, 1.1), goods[rng:NextInteger(1, #goods)], nil, { CanCollide = false })
	end
	B.sign(m, cf * CFrame.new(0, H + 2.6, 0.2), W - 2, 1.8, title, color, C.White, { stroke = true })
	vendorAt(m, (cf * CFrame.new(0, 0, 3.8)).Position, cf.LookVector)
	if game:GetService("ServerStorage"):FindFirstChild("FiestaKit") then
		require(script.Parent.FiestaKit).convertTent(m) -- Blender tent in place of the parts
	end
	return m
end

-- Push cart with an umbrella (cf = cart centre at ground, LookVector toward customers).
local CART = {
	Sorbetes = { Color3.fromRGB(240, 90, 130), "SORBETES", Color3.fromRGB(250, 210, 60) },
	Taho = { Color3.fromRGB(150, 110, 70), "TAHO", Color3.fromRGB(240, 240, 235) },
	Mais = { Color3.fromRGB(250, 200, 50), "MAIS", Color3.fromRGB(80, 160, 80) },
	Lobo = { Color3.fromRGB(70, 150, 230), "LOBO", Color3.fromRGB(240, 90, 90) },
	["Cotton Candy"] = { Color3.fromRGB(200, 150, 230), "COTTON CANDY", Color3.fromRGB(250, 170, 210) },
}
local function cart(parent, cf: CFrame, kind: string, rng)
	local spec = CART[kind]
	local m = model(parent, kind .. "Cart")
	box(m, cf * CFrame.new(0, 2.6, 0), V(5, 2.6, 2.6), spec[1], nil, { Name = "Body" })
	box(m, cf * CFrame.new(0, 3.95, 0), V(5.2, 0.15, 2.8), C.White, nil, { CanCollide = false })
	for _, sx in { -1.4, 0, 1.4 } do
		cylY(m, (cf * CFrame.new(sx, 4.2, 0)).Position, 1.1, 0.4, C.White, Enum.Material.Metal, { CanCollide = false })
	end
	for _, sx in { -1.6, 1.6 } do
		for _, sz in { -1.45, 1.45 } do
			K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.4, 1.8, 1.8), CFrame = cf * CFrame.new(sx, 0.9, sz) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(35, 35, 38), CanCollide = false })
		end
	end
	box(m, cf * CFrame.new(0, 2.8, -1.35), V(4.4, 1.2, 0.1), C.White, nil, { CanCollide = false, Name = "Label" })
	B.sign(m, cf * CFrame.new(0, 2.8, -1.42), 4.2, 1.1, spec[2], spec[1], C.White, { stroke = true })
	-- umbrella
	local top = (cf * CFrame.new(2.2, 0, 0.9)).Position
	K.cyl(m, top + V(0, 1, 0), top + V(0, 9, 0), 0.2, { Color = C.White, CanCollide = false })
	K.disc(m, top + V(0, 8.8, 0), 7, 0.3, { Color = spec[3], Material = Enum.Material.Fabric, CanCollide = false })
	K.disc(m, top + V(0, 9.05, 0), 3.5, 0.3, { Color = spec[1], Material = Enum.Material.Fabric, CanCollide = false })
	if kind == "Lobo" then
		-- a bunch of balloons on strings
		local base = (cf * CFrame.new(-1.6, 4, 0)).Position
		for i = 1, 9 do
			local tip = base + V(rng:NextNumber(-2.5, 2.5), rng:NextNumber(5, 9), rng:NextNumber(-2, 2))
			K.cyl(m, base, tip, 0.05, { Color = C.White, CanCollide = false, CastShadow = false })
			K.part(m, { Shape = Enum.PartType.Ball, Size = V(1.6, 1.6, 1.6), CFrame = CFrame.new(tip + V(0, 0.7, 0)), Color = FIESTA[(i % #FIESTA) + 1], Material = Enum.Material.SmoothPlastic, CanCollide = false })
		end
	end
	vendorAt(m, (cf * CFrame.new(0, 0, 3)).Position, cf.LookVector)
	if game:GetService("ServerStorage"):FindFirstChild("FiestaKit") then
		require(script.Parent.FiestaKit).convertCart(m) -- Blender cart in place of the parts
	end
	return m
end

-- Classic hand-pump poso on a little concrete pad (the part tagged Poso is the pump body).
local function poso(parent, pos: Vector3, facing: Vector3)
	local m = model(parent, "Poso")
	local cf = CFrame.lookAt(pos, pos + facing)
	box(m, cf * CFrame.new(0, 0.25, 0), V(6, 0.5, 6), C.Concrete, Enum.Material.Concrete)
	box(m, cf * CFrame.new(0, 0.55, -0.6), V(3.4, 0.3, 2.6), Color3.fromRGB(120, 125, 130), Enum.Material.Concrete, { Name = "Basin" })
	local pump = box(m, cf * CFrame.new(0, 3, 1), V(1.4, 5, 1.4), Color3.fromRGB(60, 110, 90), Enum.Material.Metal, { Name = "Poso" })
	pump:SetAttribute("MaxHygiene", 60)
	pump:AddTag("Poso")
	K.cyl(m, (cf * CFrame.new(0, 4.6, 0.3)).Position, (cf * CFrame.new(0, 4.2, -1.2)).Position, 0.5, { Color = Color3.fromRGB(60, 110, 90), Material = Enum.Material.Metal, CanCollide = false })
	K.cyl(m, (cf * CFrame.new(0, 5.6, 1)).Position, (cf * CFrame.new(0, 6.4, 3.6)).Position, 0.3, { Color = Color3.fromRGB(45, 45, 50), Material = Enum.Material.Metal, CanCollide = false })
	local sk = streetKit()
	if sk then
		sk.convertPoso(m)
	end
	return m
end

-- Green trash can; the can body is the TrashCan part (Scavenging adds the Dig prompt). With the
-- street kit loaded it becomes a StreetBin mesh, unless keepParts (Area A dresses its own bins).
local function trashCan(parent, pos: Vector3, district: string?, keepParts: boolean?)
	local can = box(parent, CFrame.new(pos + V(0, 2.5, 0)), V(3.6, 5, 3.6), Color3.fromRGB(60, 140, 80), Enum.Material.Plastic, { Name = "TrashCan" })
	can:SetAttribute("District", district or "Plaza")
	can:SetAttribute("CooldownSeconds", 180)
	can:AddTag("TrashCan")
	local lid = box(parent, CFrame.new(pos + V(0, 5.15, 0)), V(4, 0.35, 4), Color3.fromRGB(45, 110, 60), Enum.Material.Plastic, { CanCollide = false, Name = "Lid" })
	local label = box(parent, CFrame.new(pos + V(0, 3, -1.85)), V(2.6, 1.2, 0.05), C.White, nil, { CanCollide = false, Name = "Label" })
	local sk = not keepParts and streetKit()
	if sk then
		sk.convertTrashCan(can)
	end
	return can, lid, label
end

local function bambooPole(parent, pos: Vector3, h: number)
	K.cyl(parent, pos, pos + V(0, h, 0), 0.5, { Color = BAMBOO, Material = Enum.Material.Wood, Name = "BambooPole" })
	K.cyl(parent, pos + V(0, h, 0), pos + V(0, h + 0.6, 0), 0.7, { Color = FIESTA[1], CanCollide = false })
	return pos + V(0, h, 0)
end

-- Raised garden bed (w along X, d along Z) with trees, bushes and benches facing out on the long sides.
local function garden(parent, c: Vector3, w: number, d: number, rng)
	local m = model(parent, "GardenBed")
	box(m, CFrame.new(c + V(0, 0.8, 0)), V(w, 1.6, d), STONE, Enum.Material.Concrete, { Name = "Kerb" })
	box(m, CFrame.new(c + V(0, 1.62, 0)), V(w - 1.2, 0.1, d - 1.2), Color3.fromRGB(95, 150, 70), Enum.Material.Grass, { Name = "Grass" })
	local n = math.max(1, math.floor(w / 12))
	for i = 1, n do
		local x = -w / 2 + i * w / (n + 1)
		K.roundTree(m, c + V(x, 1.6, 0), rng:NextNumber(0.8, 1), rng)
		K.bush(m, c + V(x + 3.5, 1.7, rng:NextNumber(-1.5, 1.5)), rng)
	end
	for _, s in { -1, 1 } do
		for i = 1, n do
			local x = -w / 2 + (i - 0.5) * w / n
			City.parkBench(m, c + V(x, PY, s * (d / 2 + 2)), V(0, 0, s))
		end
	end
	return m
end

-- Round tree planter that doubles as a seat ledge.
local function planter(parent, c: Vector3, rng)
	local m = model(parent, "TreePlanter")
	cylY(m, c + V(0, 0.9, 0), 9, 1.8, STONE, Enum.Material.Concrete, { Name = "Ledge" })
	cylY(m, c + V(0, 1.82, 0), 7.6, 0.1, Color3.fromRGB(95, 150, 70), Enum.Material.Grass)
	K.roundTree(m, c + V(0, 1.8, 0), rng:NextNumber(0.9, 1.1), rng)
	local sk = streetKit()
	if sk then
		sk.convertPlanter(m)
	end
	return m
end

------------------------------------------------------------------ features

-- Fiesta event stage (cf = front edge centre at ground, LookVector toward the audience).
local function eventStage(parent, cf: CFrame)
	local m = model(parent, "EventStage")
	local W, D, Hp = 34, 16, 3.2
	local back = cf * CFrame.new(0, 0, D)
	box(m, cf * CFrame.new(0, Hp / 2, D / 2), V(W, Hp, D), Color3.fromRGB(120, 75, 50), Enum.Material.WoodPlanks, { Name = "Platform" })
	box(m, cf * CFrame.new(0, Hp / 2, -0.1), V(W, Hp, 0.2), Color3.fromRGB(180, 40, 45), Enum.Material.Fabric, { CanCollide = false, Name = "Skirt" })
	-- steps up at both front corners
	for _, s in { -1, 1 } do
		for i = 1, 4 do
			local h = i * Hp / 4
			box(m, cf * CFrame.new(s * (W / 2 + 1.5), h / 2, 2 + (4 - i) * 1.2 + 0.6), V(3, h, 1.2), C.Concrete, Enum.Material.Concrete, { Name = "Step" })
		end
	end
	-- back wall with the banner, columns, roof
	box(m, back * CFrame.new(0, 9, -0.5), V(W, 18, 1), Color3.fromRGB(40, 60, 120), Enum.Material.Fabric, { Name = "Backdrop" })
	B.sign(m, back * CFrame.new(0, 12, -1.15) * CFrame.Angles(0, 0, 0), W - 6, 5, "PISTA SA MALIGAYA", Color3.fromRGB(40, 60, 120), Color3.fromRGB(255, 210, 70), { sub = "Plaza Events Stage", light = true })
	for _, s in { -1, 1 } do
		for _, z in { 0.6, D - 0.6 } do
			box(m, cf * CFrame.new(s * (W / 2 - 0.6), 10, z), V(1.2, 20, 1.2), C.White, Enum.Material.Metal, { Name = "Column" })
		end
	end
	box(m, cf * CFrame.new(0, 20.4, D / 2), V(W + 2, 0.8, D + 2), Color3.fromRGB(70, 75, 85), Enum.Material.Metal, { Name = "Roof" })
	box(m, cf * CFrame.new(0, 19.4, -0.3), V(W + 2, 1.4, 0.4), Color3.fromRGB(180, 40, 45), nil, { Name = "Fascia" })
	-- string lights under the front of the roof, spotlights, speaker stacks
	for i = 0, 16 do
		local p = cf * CFrame.new(-W / 2 + 1 + i * (W - 2) / 16, 18.4 - math.sin(i / 16 * math.pi) * 1.5, 0.2)
		box(m, p, V(0.5, 0.5, 0.5), FIESTA[(i % #FIESTA) + 1], Enum.Material.Neon, { CanCollide = false, CastShadow = false, Name = "Bulb" })
	end
	for _, s in { -1, 1 } do
		local lamp = box(m, cf * CFrame.new(s * 10, 19, 1) * CFrame.Angles(math.rad(-35), 0, 0), V(1.4, 1.4, 1.8), Color3.fromRGB(30, 30, 35), Enum.Material.Metal, { CanCollide = false, Name = "Spot" })
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Angle = 50
		l.Range = 28
		l.Brightness = 1.2
		l.Color = Color3.fromRGB(255, 230, 190)
		l.Parent = lamp
		for k = 0, 1 do
			box(m, cf * CFrame.new(s * (W / 2 - 2), 2 + k * 4, -2), V(3.4, 4, 3), Color3.fromRGB(25, 25, 28), nil, { Name = "Speaker" })
			K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.1, 2.2, 2.2), Color = Color3.fromRGB(70, 70, 75), CanCollide = false, CFrame = cf * CFrame.new(s * (W / 2 - 2), 2 + k * 4, -3.55) * CFrame.Angles(0, math.rad(90), 0) })
		end
	end
	marker(m, cf * CFrame.new(0, Hp + 0.5, D / 2), "EventStage", "EventStage")
	return m
end

-- Full basketball court for 3v3 (cf = centre at ground, LookVector toward the north hoop).
local function court(parent, cf: CFrame, rng)
	local m = model(parent, "Court3v3")
	local W, Lc = 44, 80
	local WHITE = Color3.fromRGB(245, 245, 245)
	local y0 = 0.12
	box(m, cf * CFrame.new(0, y0, 0), V(W + 12, 0.24, Lc + 12), Color3.fromRGB(70, 140, 95), Enum.Material.Concrete, { Name = "RunOff" })
	local floor = box(m, cf * CFrame.new(0, y0 + 0.02, 0), V(W, 0.26, Lc), Color3.fromRGB(55, 110, 175), Enum.Material.Concrete, { Name = "CourtFloor" })
	floor:AddTag("BasketballCourt")
	local top = y0 + 0.16
	local function line(x, z, sx, sz)
		box(m, cf * CFrame.new(x, top, z), V(sx, 0.04, sz), WHITE, nil, { CanCollide = false, CastShadow = false, Name = "Line" })
	end
	line(-W / 2 + 0.2, 0, 0.4, Lc)
	line(W / 2 - 0.2, 0, 0.4, Lc)
	line(0, -Lc / 2 + 0.2, W, 0.4)
	line(0, Lc / 2 - 0.2, W, 0.4)
	line(0, 0, W, 0.4)
	cylY(m, (cf * CFrame.new(0, top - 0.01, 0)).Position, 12.4, 0.05, WHITE, nil, { CanCollide = false, CastShadow = false })
	cylY(m, (cf * CFrame.new(0, top, 0)).Position, 11.6, 0.05, Color3.fromRGB(220, 100, 60), nil, { CanCollide = false, CastShadow = false })
	for _, e in { -1, 1 } do
		-- the key, free-throw circle, a three-point arc, and the hoop
		local base = e * (Lc / 2)
		box(m, cf * CFrame.new(0, top - 0.01, base - e * 9.5), V(12, 0.05, 19), Color3.fromRGB(220, 100, 60), nil, { CanCollide = false, CastShadow = false, Name = "Key" })
		line(-6, base - e * 9.5, 0.4, 19)
		line(6, base - e * 9.5, 0.4, 19)
		line(0, base - e * 19, 12, 0.4)
		local hoopZ = base - e * 4
		local seg = 14
		for i = 0, seg do
			local a = math.rad(-80 + 160 * i / seg)
			local x = math.sin(a) * 20
			local z = hoopZ - e * math.cos(a) * 20
			if math.abs(z) < Lc / 2 then
				line(x, z, 1.2, 1.2)
			end
		end
		local pole = cf * CFrame.new(0, 0, base + e * 2.5)
		K.cyl(m, pole.Position, (pole * CFrame.new(0, 13, 0)).Position, 0.8, { Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal })
		box(m, cf * CFrame.new(0, 12.6, base + e * 2.5 - e * 1.6), V(0.5, 0.5, 3.2), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		local board = cf * CFrame.new(0, 12.5, base - e * 0.2)
		box(m, board, V(7, 4.2, 0.3), WHITE, nil, { Name = "Backboard" })
		box(m, board * CFrame.new(0, -0.6, -e * 0.17), V(2.4, 1.6, 0.05), Color3.fromRGB(220, 60, 50), nil, { CanCollide = false })
		local ring = K.part(m, {
			Shape = Enum.PartType.Cylinder, Size = V(0.2, 2.8, 2.8), Color = Color3.fromRGB(240, 110, 40), Material = Enum.Material.Metal, CanCollide = false, Name = "Hoop",
			CFrame = cf * CFrame.new(0, 11, base - e * 1.9) * CFrame.Angles(0, 0, math.rad(90)),
		})
		ring:SetAttribute("Side", if e < 0 then "North" else "South")
		ring:AddTag("Hoop")
		-- team spawn markers for the 3v3 mechanic (later): 3 per side, in their own half
		for i = -1, 1 do
			local sp = marker(m, cf * CFrame.new(i * 8, 0.6, e * 12), "CourtSpawn", "CourtSpawn")
			sp:SetAttribute("Team", if e < 0 then "Home" else "Away")
		end
	end
	-- bleachers along the west side (3 tiers of seats tagged Bench)
	local right = cf.RightVector
	for tier = 0, 2 do
		local x = -W / 2 - 4 - tier * 2.2
		local h = 1.6 + tier * 1.4
		box(m, cf * CFrame.new(x, h / 2, 0), V(2.2, h, Lc - 30), Color3.fromRGB(150, 155, 160), Enum.Material.Concrete, { Name = "BleacherStep" })
		for z = -Lc / 2 + 17, Lc / 2 - 17, 3 do
			local seat = box(m, cf * CFrame.new(x, h + 0.15, z), V(1.8, 0.3, 2.6), FIESTA[(tier + math.floor(z / 3)) % #FIESTA + 1], Enum.Material.Plastic, { Name = "BleacherSeat" })
			seat:SetAttribute("FaceFront", true)
			seat.CFrame = CFrame.lookAt(seat.Position, seat.Position + right)
			seat:AddTag("Bench")
		end
	end
	-- light towers at the corners, a scoreboard on the east side
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = cf * CFrame.new(sx * (W / 2 + 4), 0, sz * (Lc / 2 + 3))
			K.cyl(m, p.Position, (p * CFrame.new(0, 24, 0)).Position, 0.9, { Color = Color3.fromRGB(90, 95, 100), Material = Enum.Material.Metal })
			local head = box(m, p * CFrame.new(0, 24.5, 0), V(4, 1.6, 1), Color3.fromRGB(40, 40, 45), Enum.Material.Metal, { CanCollide = false })
			head.CFrame = CFrame.lookAt(head.Position, (cf * CFrame.new(0, 0, 0)).Position)
			local l = Instance.new("SpotLight")
			l.Face = Enum.NormalId.Front
			l.Angle = 70
			l.Range = 50
			l.Brightness = 1
			l.Parent = head
		end
	end
	local sb = cf * CFrame.new(W / 2 + 6, 0, 0)
	for _, dz in { -6, 6 } do
		K.cyl(m, (sb * CFrame.new(0, 0, dz)).Position, (sb * CFrame.new(0, 10, dz)).Position, 0.5, { Color = C.Grille, Material = Enum.Material.Metal })
	end
	B.sign(m, CFrame.lookAt((sb * CFrame.new(0, 12, 0)).Position, (cf * CFrame.new(0, 12, 0)).Position), 16, 4, "LIGA NG MALIGAYA", Color3.fromRGB(25, 25, 30), Color3.fromRGB(255, 200, 60), { sub = "3 v 3   •   HOME 21 - 18 AWAY" })
	return m
end

-- shared with the other zone builders
P.tent, P.cart, P.trashCan, P.planter, P.cylY, P.FIESTA, P.poso = tent, cart, trashCan, planter, cylY, FIESTA, poso

------------------------------------------------------------------ build

function P.build()
	local rng = Random.new(1010)
	local zone = workspace.Map.Zones.Plaza
	local old = zone:FindFirstChild("Build")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Build"
	root.Parent = zone
	local ground = model(root, "Paving")
	local bld = model(root, "Features")
	local food = model(root, "FoodRow")
	local deco = model(root, "Decor")
	local fiesta = model(root, "Banderitas")
	local game_ = model(root, "Gameplay")

	-- Paving: terracotta base with lighter checker tiles (skipping under big features)
	local px0, px1, pz0, pz1 = PAVE.X0, PAVE.X1, PAVE.Z0, PAVE.Z1
	box(ground, CFrame.new((px0 + px1) / 2, 0.15, (pz0 + pz1) / 2), V(px1 - px0, 0.3, pz1 - pz0), TERRACOTTA, Enum.Material.Pavement, { Name = "PlazaPaving" })
	local holes = {
		{ -120, -54, -238, -160 }, -- church
		{ -50, -10, -236, -208 }, -- stage
		{ 82, 150, -200, -100 }, -- court
	}
	local T = 16
	for i = 0, math.floor((px1 - px0) / T) - 1 do
		for j = 0, math.floor((pz1 - pz0) / T) - 1 do
			if (i + j) % 2 == 0 then
				local x, z = px0 + (i + 0.5) * T, pz0 + (j + 0.5) * T
				local skip = ((V(x, 0, z) - C0).Magnitude < 46)
				for _, h in holes do
					if x > h[1] and x < h[2] and z > h[3] and z < h[4] then
						skip = true
					end
				end
				if not skip then
					box(ground, CFrame.new(x, 0.16, z), V(T - 0.6, 0.32, T - 0.6), TILE, Enum.Material.Pavement, { Name = "Tile" })
				end
			end
		end
	end
	-- entrances: the arch from the main road, two side gates, the footbridge stairs, the river walk
	local function pad(x0, x1, z0, z1)
		box(ground, CFrame.new((x0 + x1) / 2, 0.15, (z0 + z1) / 2), V(x1 - x0, 0.3, z1 - z0), TERRACOTTA, Enum.Material.Pavement, { Name = "PlazaPaving" })
	end
	pad(ARCH_X - 12, ARCH_X + 12, pz1, Z1)
	pad(-101, -89, pz1, Z1)
	pad(64, 76, pz1, Z1)
	pad(X0, px0, 12, 26)
	pad(px1, X1, -126, -114)
	-- stone promenades: arch -> fountain, fountain -> stage
	box(ground, CFrame.new(ARCH_X, 0.17, 15), V(16, 0.36, 58), STONE, Enum.Material.Pavement, { Name = "Promenade" })
	box(ground, CFrame.new(-30, 0.17, -159), V(12, 0.36, 106), STONE, Enum.Material.Pavement, { Name = "Promenade" })

	-- Fountain plaza: stone rings, the 3-tier fountain, benches, planters, lamps
	cylY(ground, C0 + V(0, 0.31, 0), 92, 0.1, TERRACOTTA, Enum.Material.Pavement)
	cylY(ground, C0 + V(0, 0.33, 0), 70, 0.12, STONE, Enum.Material.Pavement)
	cylY(ground, C0 + V(0, 0.35, 0), 64, 0.14, TERRACOTTA, Enum.Material.Pavement)
	City.grandFountain(bld, C0 + V(0, 0.42, 0))
	for i = 0, 7 do
		local a = math.rad(22.5 + i * 45)
		local dir = V(math.cos(a), 0, math.sin(a))
		City.parkBench(deco, C0 + dir * 21 + V(0, 0.42, 0), -dir)
		local planter = C0 + dir * 28
		cylY(deco, planter + V(0, 1, 0), 5, 1.2, STONE, Enum.Material.Concrete)
		K.bush(deco, planter + V(0, 1.6, 0), rng)
		K.lamp(deco, C0 + dir * 38 + V(0, 0.42, 0), -dir, 24)
	end

	-- Banderitas canopy: 10 bamboo poles around the fountain, strung to each other and to a
	-- crown above the fountain
	local crown = C0 + V(0, 24, 0)
	local poles = {}
	for i = 0, 9 do
		local a = math.rad(i * 36)
		local p = C0 + V(math.cos(a), 0, math.sin(a)) * 54 + V(0, PY, 0)
		table.insert(poles, bambooPole(fiesta, p, 15))
	end
	for i, p in poles do
		K.bunting(fiesta, p, poles[i % #poles + 1], 2.2)
		K.bunting(fiesta, p, crown, 3)
	end

	-- Church (NW), facing the fountain, with a patio and palms
	local churchAt = V(-88, PY, -168)
	City.parishChurch(bld, CFrame.lookAt(churchAt, V(-88, PY, 0)), rng)
	box(ground, CFrame.new(-88, 0.36, -158), V(36, 0.1, 20), STONE, Enum.Material.Pavement, { Name = "ChurchPatio" })
	for _, x in { -110, -66 } do
		K.palm(deco, at(x, -152), 18, rng)
	end
	for _, x in { -100, -76 } do
		K.lamp(deco, at(x, -146), V(0, 0, 1), 24)
	end

	-- Event stage north of the fountain, facing it
	eventStage(bld, CFrame.lookAt(at(-30, -212), at(-30, 0)))

	-- 3v3 court (E) with its long axis north-south
	court(bld, CFrame.lookAt(at(116, -150), at(116, -400)), rng)

	-- Gazebo between the fountain and the court
	City.gazebo(bld, at(62, -62), (C0 - at(62, -62)) * V(1, 0, 1))

	-- Playground, garden beds and tree planters fill the open paving
	City.playground(bld, at(30, -166, 0.3), rng)
	garden(deco, at(-110, -40, 0), 26, 12, rng)
	garden(deco, at(110, -40, 0), 26, 12, rng)
	garden(deco, at(-85, -135, 0), 22, 12, rng)
	for _, p in { at(-135, -150, 0), at(60, -125, 0), at(-80, -80, 0), at(45, -35, 0), at(-2, -150, 0) } do
		planter(deco, p, rng)
	end

	-- Rene's memorial (W), facing the fountain (keeps its PayRespect prompt)
	City.monument(bld, at(-122, -112), (C0 - at(-122, -112)) * V(1, 0, 1), rng)

	-- Restroom (E, by the river walk) and a poso (W)
	Restroom.build(bld, CFrame.lookAt(at(150, -60), at(0, -60)))
	poso(game_, at(-136, -24), V(1, 0, 0))

	-- North row of fiesta stalls (facing south, behind the court's north end)
	local north = {
		{ "tent", "PALAMIG" }, { "stall", "BBQ", "ihaw" }, { "tent", "PUTO BUMBONG" }, { "tent", "BIBINGKA" },
		{ "stall", "INIHAW NA MAIS", "fruit" }, { "tent", "LECHE FLAN" }, { "tent", "SUMAN" }, { "stall", "ISAW", "ihaw" },
		{ "tent", "PANCIT" }, { "tent", "KAKANIN" },
	}
	for i, it in north do
		local x = 20 + (i - 1) * 14
		local cf = CFrame.lookAt(at(x, -228), at(x, 0))
		if it[1] == "tent" then
			tent(food, cf, FIESTA[(i % #FIESTA) + 1], it[2], rng)
		else
			Shops.stall(food, it[2], cf * CFrame.new(0, 0, 4), { W = 11, D = 8, title = it[2], kind = it[3], wall = FIESTA[(i % #FIESTA) + 1]:Lerp(C.White, 0.5), roofColor = C.RoofRed }, rng)
		end
	end

	-- South food row (facing north into the plaza), with the arch and two side gates between
	local south = {
		{ -140, "stall", "KWEK-KWEK", "fishball", "KwekKwekStall" }, { -126, "tent", "PALAMIG" }, { -112, "tent", "BALUT" },
		{ -78, "stall", "LUGAW", "ihaw", "LugawStall" }, { -64, "tent", "TURON" }, { -50, "tent", "HALO-HALO" },
		{ 10, "tent", "FISHBALL", nil, "KwekKwekStall" }, { 24, "stall", "INIHAW", "ihaw" }, { 38, "tent", "SAGO'T GULAMAN" }, { 52, "tent", "CHICHARON" },
		{ 88, "stall", "LUGAWAN", "ihaw", "LugawStall" }, { 102, "tent", "BANANA CUE" }, { 116, "tent", "TAHO" }, { 130, "tent", "MAIS" }, { 144, "stall", "BARBECUE", "ihaw" },
	}
	for i, it in south do
		local x = it[1]
		local cf = CFrame.lookAt(at(x, 34), at(x, -100))
		if it[2] == "tent" then
			tent(food, cf, FIESTA[(i % #FIESTA) + 1], it[3], rng, it[5])
		else
			Shops.stall(food, it[3], cf * CFrame.new(0, 0, 4), { W = 11, D = 8, title = it[3], kind = it[4], shopId = it[5], wall = FIESTA[(i % #FIESTA) + 1]:Lerp(C.White, 0.5), roofColor = C.RoofTeal }, rng)
		end
	end
	City.arch(bld, CFrame.lookAt(at(ARCH_X, 51, 0.6), at(ARCH_X, 100, 0.6)), 20, "PLAZA MALIGAYA", "Simbahan • Pista • Liga", Color3.fromRGB(200, 60, 50))

	-- Food court in front of the south row: round tables with umbrellas and monobloc chairs
	local umb = { C.RoofRed, C.Sky, C.Butter, C.Mint, C.Salmon }
	for _, p in { at(-128, 4), at(-108, 16), at(-88, 4), at(-66, 16), at(18, 16), at(40, 4), at(62, 16), at(84, 4), at(106, 16), at(128, 4), at(146, 18) } do
		K.roundTable(deco, p, Color3.fromRGB(245, 245, 240), umb[rng:NextInteger(1, #umb)])
		for k = 0, 2 do
			local a = math.rad(k * 120 + rng:NextNumber(-10, 10))
			local d = V(math.cos(a), 0, math.sin(a))
			K.chair(deco, p + d * 3, -d, FIESTA[rng:NextInteger(1, #FIESTA)])
		end
	end
	-- string lights over the food row
	-- (two runs of poles, west and east of the arch)
	for _, run in { { -146, -102, -58, -36 }, { -4, 38, 80, 122, 150 } } do
		local prev
		for _, x in run do
			local top = bambooPole(fiesta, at(x, 26), 12)
			if prev then
				K.bunting(fiesta, prev, top, 1.6)
			end
			prev = top
		end
	end

	-- Vendor carts around the plaza
	cart(food, CFrame.lookAt(at(36, -112), at(36, 0)), "Sorbetes", rng)
	cart(food, CFrame.lookAt(at(-60, -106), C0), "Lobo", rng)
	cart(food, CFrame.lookAt(at(-136, -62), at(0, -62)), "Taho", rng)
	cart(food, CFrame.lookAt(at(86, -26), C0), "Cotton Candy", rng)
	cart(food, CFrame.lookAt(at(4, -132), C0), "Mais", rng)

	-- Trash cans
	for _, p in { at(-56, -8), at(26, -24), at(-140, 20), at(80, 28), at(74, -150), at(-50, -130), at(140, -100) } do
		trashCan(game_, p)
	end

	-- Lamps along the north stalls and the court side
	for x = 26, 146, 30 do
		K.lamp(deco, at(x, -220), V(0, 0, 1), 24)
	end

	-- Trees: the lawn strips around the paving (leaving the entrances, the jeepney-bay sidewalk and the
	-- footbridge stairs clear), plus a few palms in the plaza
	local function clearOf(x, z)
		if z > -136 and z < -44 and x < PAVE.X0 then
			return false -- jeepney bay sidewalk
		end
		if z > -22 and z < 30 and x < PAVE.X0 then
			return false -- footbridge stairs and landing
		end
		if z > -130 and z < -110 and x > PAVE.X1 then
			return false -- river walk
		end
		if z > PAVE.Z1 then
			for _, ex in { ARCH_X, -95, 70 } do
				if math.abs(x - ex) < 12 then
					return false
				end
			end
		end
		return true
	end
	local n = 0
	for x = X0 + 6, X1 - 6, 15 do
		for _, z in { Z0 + 6, Z1 - 7 } do
			if clearOf(x, z) then
				n += 1
				if n % 3 == 0 then
					K.palm(deco, V(x, 0, z), rng:NextNumber(15, 19), rng)
				else
					K.roundTree(deco, V(x, 0, z), rng:NextNumber(0.9, 1.2), rng)
				end
			end
		end
	end
	for z = Z0 + 20, Z1 - 20, 15 do
		for _, x in { X0 + 5, X1 - 6 } do
			if clearOf(x, z) then
				n += 1
				if n % 3 == 0 then
					K.palm(deco, V(x, 0, z), rng:NextNumber(15, 19), rng)
				else
					K.roundTree(deco, V(x, 0, z), rng:NextNumber(0.9, 1.2), rng)
				end
			end
		end
	end
	for _, p in { at(-40, 30), at(0, 30), at(150, -200), at(150, -20), at(-140, -200) } do
		K.palm(deco, p, rng:NextNumber(16, 19), rng)
	end

	-- Gameplay zones: the whole paved plaza is a begging zone; the fountain core is a safe zone
	local bz = box(game_, CFrame.new((px0 + px1) / 2, 7, (pz0 + pz1) / 2), V(px1 - px0, 14, pz1 - pz0), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "BeggingZone",
	})
	bz:AddTag("BeggingZone")
	local sz = box(game_, CFrame.new(C0.X, 30, C0.Z), V(110, 60, 110), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "PlazaSafeZone",
	})
	sz:AddTag("SafeZone")
	-- Swap the part-built landmarks for the Blender meshes (PlazaKit.luau), when the kit is loaded.
	if game:GetService("ServerStorage"):FindFirstChild("PlazaKit") then
		require(script.Parent.PlazaKit).convertPlaza()
	end
	return root
end

return P
