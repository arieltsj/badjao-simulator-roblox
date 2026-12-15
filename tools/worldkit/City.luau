-- City layout: rebuilds districts with BuildKit / Shops. Build-time only.
--   require(game.ServerStorage.WorldKit.City).commercial()
-- Each district builder moves the old district buildings (and decor inside the rebuilt area) to
-- ServerStorage.OldMap first, so nothing is lost until the new layout is approved. Keeps the district
-- Ground, Zone (DistrictZone), DistrictSign and SignPost.

local ServerStorage = game:GetService("ServerStorage")

local B = require(script.Parent.BuildKit)
local Shops = require(script.Parent.Shops)

-- The Blender street kit (StreetKit.luau), when it's loaded into ServerStorage.
local function streetKit()
	if game:GetService("ServerStorage"):FindFirstChild("StreetKit") then
		return require(script.Parent.StreetKit)
	end
	return nil
end
local K, C = B.K, B.C
local box = B.box

local City = {}

local N, S, E, W = Vector3.new(0, 0, 1), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)
City.N, City.S, City.E, City.W = N, S, E, W

local WALLS = { C.Cream, C.Mint, C.Salmon, C.Sky, C.Butter, C.Lilac, C.White }
local ROOFS = { C.RoofRed, C.RoofTeal, C.RoofGrey }

------------------------------------------------------------------ helpers

local function oldMapFolder(name)
	local root = ServerStorage:FindFirstChild("OldMap") or Instance.new("Folder")
	root.Name = "OldMap"
	root.Parent = ServerStorage
	local f = root:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end

-- Gameplay systems find parts by tag anywhere in the game (ServerStorage too), so anything parked in
-- OldMap has its tags removed. They are kept in the "OldTags" attribute (comma-separated) to restore.
function City.untag(container)
	for _, d in container:GetDescendants() do
		local tags = d:GetTags()
		if #tags > 0 then
			d:SetAttribute("OldTags", table.concat(tags, ","))
			for _, t in tags do
				d:RemoveTag(t)
			end
		end
	end
end

function City.restoreTags(container)
	for _, d in container:GetDescendants() do
		local tags = d:GetAttribute("OldTags")
		if tags then
			for _, t in string.split(tags, ",") do
				d:AddTag(t)
			end
			d:SetAttribute("OldTags", nil)
		end
	end
end

-- Moves decor (Map.Decor and Decor.Flat) whose position is inside the XZ rectangle to OldMap.
function City.clearDecor(min: Vector2, max: Vector2, into)
	local decor = workspace.Map:FindFirstChild("Decor")
	if not decor then
		return 0
	end
	local n = 0
	local function inside(p)
		return p.X >= min.X and p.X <= max.X and p.Z >= min.Y and p.Z <= max.Y
	end
	for _, folder in { decor, decor:FindFirstChild("Flat") } do
		if folder then
			for _, c in folder:GetChildren() do
				local pos = if c:IsA("BasePart") then c.Position elseif c:IsA("Model") then c:GetPivot().Position else nil
				if pos and inside(pos) then
					c.Parent = into
					n += 1
				end
			end
		end
	end
	return n
end

-- Builds a row of lots along a street. `origin` = where the row's front line starts, `along` = row
-- direction, `look` = the way the fronts face (towards the street). Items: { W, D, gap?, make(cf, W, D) }.
function City.row(origin: Vector3, along: Vector3, look: Vector3, items)
	local cursor = 0
	for _, it in items do
		cursor += it.gap or 2
		local front = origin + along * (cursor + it.W / 2)
		local centre = front - look * ((it.D or 20) / 2)
		if it.make then
			it.make(CFrame.lookAt(centre, centre + look), it.W, it.D or 20)
		end
		cursor += it.W
	end
	return cursor
end

------------------------------------------------------------------ lot builders

-- Shops get 8 extra studs of depth over their spec so the inside isn't cramped (queue, tables, aisles).
City.SHOP_EXTRA_DEPTH = 8
function City.shop(parent, rng, name, spec)
	spec = table.clone(spec)
	spec.D = (spec.D or 22) + City.SHOP_EXTRA_DEPTH
	return { W = spec.W or 24, D = spec.D, gap = spec.gap, make = function(cf)
		Shops.build(parent, name, cf, spec, rng)
	end }
end

function City.stall(parent, rng, name, spec)
	return { W = spec.W or 11, D = spec.D or 8, gap = spec.gap, make = function(cf)
		-- stalls sit at the front of the lot, flush with the sidewalk
		Shops.stall(parent, name, cf, spec, rng)
	end }
end

function City.house(parent, rng, spec)
	spec = spec or {}
	local w = spec.W or rng:NextInteger(16, 22)
	local d = spec.D or 16
	return { W = w, D = d, gap = spec.gap, make = function(cf)
		Shops.residence(parent, "House", cf, {
			W = w, D = d, floors = spec.floors or rng:NextInteger(2, 3),
			wall = spec.wall or WALLS[rng:NextInteger(1, #WALLS)],
			roof = spec.roof or (if rng:NextNumber() < 0.6 then "gable" else "flat"),
			roofColor = ROOFS[rng:NextInteger(1, #ROOFS)],
		}, rng)
	end }
end

function City.lot(parent, cols, spec)
	spec = spec or {}
	return { W = cols * 12 + 4, D = 21 + 26, gap = spec.gap, make = function(cf)
		B.parking(parent, cf, cols, 1)
	end }
end

function City.gap(w)
	return { W = w, gap = 0 }
end

-- Half basketball court with a hoop, lines and benches (cf = centre, LookVector toward the hoop).
function City.court(parent, cf, rng)
	local m = Instance.new("Model")
	m.Name = "BasketballCourt"
	box(m, cf * CFrame.new(0, 0.15, 0), Vector3.new(30, 0.3, 36), Color3.fromRGB(70, 130, 170), Enum.Material.Concrete)
	box(m, cf * CFrame.new(0, 0.16, -4), Vector3.new(26, 0.3, 26), Color3.fromRGB(200, 90, 60), Enum.Material.Concrete)
	local white = Color3.fromRGB(240, 240, 240)
	for _, l in { { 0, -17, 26, 0.3 }, { 0, 9, 26, 0.3 }, { -13, -4, 0.3, 26 }, { 13, -4, 0.3, 26 }, { 0, -11, 8, 0.3 } } do
		box(m, cf * CFrame.new(l[1], 0.33, l[2]), Vector3.new(l[3], 0.05, l[4]), white, nil, { CanCollide = false })
	end
	for _, x in { -4, 4 } do
		box(m, cf * CFrame.new(x, 0.33, -14), Vector3.new(0.3, 0.05, 6), white, nil, { CanCollide = false })
	end
	-- hoop
	K.cyl(m, (cf * CFrame.new(0, 0, -19)).Position, (cf * CFrame.new(0, 12, -19)).Position, 0.6, { Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal })
	box(m, cf * CFrame.new(0, 12, -18.2), Vector3.new(6, 4, 0.3), white)
	box(m, cf * CFrame.new(0, 11.4, -18.0), Vector3.new(2, 1.4, 0.05), Color3.fromRGB(220, 60, 50), nil, { CanCollide = false })
	local ring = K.part(m, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2.6, 2.6), CFrame = cf * CFrame.new(0, 10.6, -16.6) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(240, 110, 40), CanCollide = false })
	ring.Material = Enum.Material.Metal
	-- benches along one side
	for _, z in { -10, 2 } do
		K.chair(m, (cf * CFrame.new(17, 0, z)).Position, cf.RightVector * -1, C.Sky)
		K.chair(m, (cf * CFrame.new(17, 0, z + 2.4)).Position, cf.RightVector * -1, C.Butter)
	end
	m.Parent = parent
	return m
end

-- Gas station: canopy on pillars over two pump islands, a little shop and a sign (cf = centre of the
-- forecourt edge on the street, LookVector toward the street).
function City.gasStation(parent, cf, rng)
	local m = Instance.new("Model")
	m.Name = "GasStation"
	box(m, cf * CFrame.new(0, 0.1, 18), Vector3.new(44, 0.2, 36), Color3.fromRGB(150, 150, 150), Enum.Material.Concrete)
	local red = Color3.fromRGB(210, 50, 45)
	for _, x in { -10, 10 } do
		for _, z in { 12, 24 } do
			box(m, cf * CFrame.new(x, 6, z), Vector3.new(1.2, 12, 1.2), C.White)
		end
		-- pump island + pumps
		box(m, cf * CFrame.new(x, 0.45, 18), Vector3.new(3, 0.7, 10), C.Concrete, Enum.Material.Concrete)
		for _, z in { 15.5, 20.5 } do
			box(m, cf * CFrame.new(x, 2.6, z), Vector3.new(1.6, 3.8, 1.2), red)
			box(m, cf * CFrame.new(x, 3.4, z), Vector3.new(1.7, 1, 1.3), Color3.fromRGB(30, 30, 35), nil, { CanCollide = false })
		end
	end
	box(m, cf * CFrame.new(0, 12.8, 18), Vector3.new(34, 1.6, 22), C.White)
	box(m, cf * CFrame.new(0, 12.8, 18), Vector3.new(34.4, 0.8, 22.4), red, nil, { CanCollide = false })
	for _, z in { 12, 24 } do
		for _, x in { -6, 6 } do
			local l = box(m, cf * CFrame.new(x, 11.95, z - 3), Vector3.new(4, 0.1, 1), Color3.fromRGB(255, 250, 235), Enum.Material.Neon, { CanCollide = false })
			local pl = Instance.new("PointLight")
			pl.Range = 16
			pl.Brightness = 0.6
			pl.Parent = l
		end
	end
	B.sign(m, cf * CFrame.new(0, 14.6, 6.8), 20, 2.4, "GASOLINAHAN", red, C.White, { sub = "Diesel • Unleaded • Premium" })
	-- price board on a pole
	K.cyl(m, (cf * CFrame.new(-20, 0, 2)).Position, (cf * CFrame.new(-20, 10, 2)).Position, 0.6, { Color = C.Grille, Material = Enum.Material.Metal })
	B.menuBoard(m, cf * CFrame.new(-20, 12, 2), 5, 5, "PRICES", { "Diesel ₱58", "Unleaded ₱62", "Premium ₱67" })
	-- small convenience shop at the back
	Shops.residence(m, "GasShop", cf * CFrame.new(0, 0, 44), { W = 20, D = 12, floors = 1, H = 11, wall = C.White, roof = "flat" }, rng)
	m.Parent = parent
	return m
end

-- Barangay hall: civic landmark with a flagpole (not enterable).
function City.barangayHall(parent, cf, rng)
	local m = B.shell(parent, "BarangayHall", cf, {
		W = 34, D = 20, H = 12, floors = 2, wall = C.White, trim = Color3.fromRGB(40, 70, 140), roof = "gable", roofColor = C.RoofRed,
		front = {
			[1] = { { x = 0, w = 6, y = 0, h = 9, kind = "door", closed = C.DarkWood }, { x = -11, w = 6, y = 3, h = 5, kind = "window" }, { x = 11, w = 6, y = 3, h = 5, kind = "window" } },
			[2] = { { x = -11, w = 6, y = 3.5, h = 5, kind = "window" }, { x = 0, w = 6, y = 3.5, h = 5, kind = "window" }, { x = 11, w = 6, y = 3.5, h = 5, kind = "window" } },
		},
	})
	B.sign(m, cf * CFrame.new(0, 14, -10.8), 24, 2.6, "BARANGAY HALL", Color3.fromRGB(40, 70, 140), C.White, { sub = "Brgy. Maligaya", light = true })
	-- steps and flagpole with a simple flag
	box(m, cf * CFrame.new(0, 0.3, -12.5), Vector3.new(10, 0.6, 3), C.Concrete, Enum.Material.Concrete)
	local pole = (cf * CFrame.new(-20, 0, -14)).Position
	K.cyl(m, pole, pole + Vector3.new(0, 26, 0), 0.4, { Color = Color3.fromRGB(220, 220, 225), Material = Enum.Material.Metal })
	local fl = cf * CFrame.new(-20, 23.5, -14) * CFrame.new(-2.6, 0, 0)
	box(m, fl * CFrame.new(0, 0.9, 0), Vector3.new(5, 1.8, 0.1), Color3.fromRGB(40, 70, 170), Enum.Material.Fabric, { CanCollide = false })
	box(m, fl * CFrame.new(0, -0.9, 0), Vector3.new(5, 1.8, 0.1), Color3.fromRGB(200, 40, 50), Enum.Material.Fabric, { CanCollide = false })
	box(m, fl * CFrame.new(2.1, 0, 0), Vector3.new(1.2, 3.6, 0.12), C.White, Enum.Material.Fabric, { CanCollide = false })
	return m
end

-- Parish church (landmark, not enterable): nave with the gable end on the street, bell tower beside the
-- facade, churchyard pad in front. cf = facade centre at ground level, LookVector toward the street.
function City.church(parent, cf, rng)
	local L, Wd, H = 40, 24, 18 -- nave length (away from the street), facade width, wall height
	local centre = cf * CFrame.new(0, 0, L / 2)
	-- the shell's "left" wall is the facade, so the gable end faces the street
	local shellCF = centre * CFrame.Angles(0, math.rad(-90), 0)
	local tall = function(x) return { x = x, w = 3, y = 5, h = 9, kind = "window" } end
	local m = B.shell(parent, "Simbahan", shellCF, {
		W = L, D = Wd, H = H, floors = 1, wall = C.Cream, trim = C.White, roof = "gable", roofColor = C.RoofRed,
		front = { [1] = { tall(-12), tall(0), tall(12) } },
		back = { [1] = { tall(-12), tall(0), tall(12) } },
		left = { [1] = { { x = 0, w = 7, y = 0, h = 10, kind = "door", closed = C.DarkWood }, tall(-7.5), tall(7.5) } },
	})
	B.sign(m, cf * CFrame.new(0, 11.8, -B.T / 2 - 0.35), 14, 2, "SAN ISIDRO PARISH", Color3.fromRGB(120, 80, 50), C.White, { sub = "Simbahan", light = true })
	-- rose window
	local rose = K.part(m, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 4, 4), CFrame = cf * CFrame.new(0, 16, -B.T / 2 - 0.2) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(120, 180, 230), CanCollide = false })
	rose.Material = Enum.Material.SmoothPlastic
	-- bell tower on the left of the facade
	local tw = cf * CFrame.new(-Wd / 2 - 4.5, 0, 4.5)
	box(m, tw * CFrame.new(0, 14, 0), Vector3.new(9, 28, 9), C.Cream)
	for _, f in { 0, 90, 180, 270 } do
		local fc = tw * CFrame.Angles(0, math.rad(f), 0)
		box(m, fc * CFrame.new(0, 24, -4.55), Vector3.new(4, 5, 0.2), Color3.fromRGB(40, 35, 30), nil, { CanCollide = false })
		box(m, fc * CFrame.new(0, 14, -4.55), Vector3.new(9.4, 0.8, 0.3), C.White, nil, { CanCollide = false })
	end
	box(m, tw * CFrame.new(0, 28.4, 0), Vector3.new(10, 0.8, 10), C.White)
	box(m, tw * CFrame.new(0, 30.3, 0), Vector3.new(7, 3, 7), C.RoofRed, Enum.Material.Metal)
	box(m, tw * CFrame.new(0, 32.4, 0), Vector3.new(4, 1.2, 4), C.RoofRed, Enum.Material.Metal)
	box(m, tw * CFrame.new(0, 35.5, 0), Vector3.new(0.5, 5, 0.5), Color3.fromRGB(230, 200, 90), Enum.Material.Metal)
	box(m, tw * CFrame.new(0, 36.4, 0), Vector3.new(2.6, 0.5, 0.5), Color3.fromRGB(230, 200, 90), Enum.Material.Metal)
	-- churchyard and steps
	box(m, cf * CFrame.new(0, 0.15, -5), Vector3.new(Wd + 6, 0.3, 10), C.Concrete, Enum.Material.Concrete, { Name = "Churchyard" })
	box(m, cf * CFrame.new(0, 0.5, -1.4), Vector3.new(10, 0.4, 2.4), C.Concrete, Enum.Material.Concrete)
	for _, x in { -Wd / 2 - 1, Wd / 2 + 1 } do
		K.roundTree(m, (cf * CFrame.new(x, 0.3, -6)).Position, 0.8, rng)
	end
	return m
end

-- Office tower (not enterable): solid core with a glass band per floor on every face, vertical fins, a
-- glass lobby with a canopy and name sign, a rooftop crown with the name and an antenna.
-- cf = ground centre, LookVector = the entrance side.
function City.tower(parent, name, cf, spec)
	local W, D = spec.W or 44, spec.D or 44
	local floors, fh, lobbyH = spec.floors or 12, spec.floorH or 8, 10
	local H = lobbyH + floors * fh
	local wall = spec.wall or Color3.fromRGB(225, 225, 230)
	local glass = spec.glass or Color3.fromRGB(110, 165, 205)
	local m = Instance.new("Model")
	m.Name = name
	box(m, cf * CFrame.new(0, H / 2, 0), Vector3.new(W, H, D), wall, nil, { Name = "Core" })
	local faces = {
		{ cf, W, D }, -- front
		{ cf * CFrame.Angles(0, math.pi, 0), W, D },
		{ cf * CFrame.Angles(0, math.rad(90), 0), D, W },
		{ cf * CFrame.Angles(0, math.rad(-90), 0), D, W },
	}
	local glassProps = { Reflectance = 0.15, CanCollide = false, CastShadow = false }
	for _, f in faces do
		local fc, len, depth = f[1], f[2], f[3]
		local out = -depth / 2 - 0.15
		-- lobby glass and the floor bands
		box(m, fc * CFrame.new(0, 4.6, out), Vector3.new(len - 4, 8.4, 0.3), glass:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.SmoothPlastic, glassProps)
		for i = 0, floors - 1 do
			box(m, fc * CFrame.new(0, lobbyH + i * fh + fh * 0.55, out), Vector3.new(len - 2, fh * 0.62, 0.3), glass, Enum.Material.SmoothPlastic, glassProps)
		end
		-- vertical fins
		local n = math.max(1, math.floor(len / 11))
		for i = 1, n do
			local x = -len / 2 + i * len / (n + 1)
			box(m, fc * CFrame.new(x, lobbyH + floors * fh / 2, out - 0.35), Vector3.new(0.8, floors * fh, 0.8), wall:Lerp(Color3.new(0, 0, 0), 0.08), nil, { CanCollide = false })
		end
		-- band over the lobby
		box(m, fc * CFrame.new(0, lobbyH - 0.5, out - 0.2), Vector3.new(len + 0.6, 1, 0.6), spec.trim or wall:Lerp(Color3.new(0, 0, 0), 0.25), nil, { CanCollide = false })
	end
	-- entrance: dark glass doors, canopy on posts, name sign on the canopy
	local zf = -D / 2
	box(m, cf * CFrame.new(0, 4, zf - 0.35), Vector3.new(8, 8, 0.3), Color3.fromRGB(40, 50, 60), Enum.Material.SmoothPlastic, { Transparency = 0.2, CanCollide = false })
	box(m, cf * CFrame.new(0, 9.4, zf - 4), Vector3.new(18, 0.8, 8), spec.trim or Color3.fromRGB(60, 60, 70))
	for _, x in { -8, 8 } do
		box(m, cf * CFrame.new(x, 4.5, zf - 7.4), Vector3.new(0.7, 9, 0.7), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	end
	B.sign(m, cf * CFrame.new(0, 11.2, zf - 8.2), 17, 2, spec.title or name, spec.signBg or Color3.fromRGB(30, 40, 60), spec.signFg or C.White, { sub = spec.lobbySub, light = true })
	box(m, cf * CFrame.new(0, 0.2, zf - 5), Vector3.new(20, 0.4, 10), C.Concrete, Enum.Material.Concrete)
	-- roof: parapet, crown with the name, antenna
	box(m, cf * CFrame.new(0, H + 0.8, 0), Vector3.new(W + 1, 1.6, D + 1), spec.trim or wall:Lerp(Color3.new(0, 0, 0), 0.25))
	local cw, cd = W * 0.6, D * 0.6
	box(m, cf * CFrame.new(0, H + 4, 0), Vector3.new(cw, 6, cd), wall)
	B.sign(m, cf * CFrame.new(0, H + 4.4, -cd / 2 - 0.4), cw - 2, 4, spec.title or name, spec.signBg or Color3.fromRGB(30, 40, 60), spec.signFg or C.White, { light = true })
	K.cyl(m, (cf * CFrame.new(cw / 4, H + 7, 0)).Position, (cf * CFrame.new(cw / 4, H + 22, 0)).Position, 0.6, { Color = Color3.fromRGB(200, 200, 205), Material = Enum.Material.Metal })
	local tip = box(m, cf * CFrame.new(cw / 4, H + 22.4, 0), Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(255, 60, 50), Enum.Material.Neon, { CanCollide = false })
	tip.Shape = Enum.PartType.Ball
	B.acUnit(m, cf * CFrame.new(-W / 2 + 4, H + 2.4, D / 2 - 4))
	B.acUnit(m, cf * CFrame.new(-W / 2 + 8, H + 2.4, D / 2 - 4))
	m.Parent = parent
	return m
end

-- Plaza fountain: round basin, water, centre column.
function City.fountain(parent, pos: Vector3, d)
	d = d or 16
	K.disc(parent, pos + Vector3.new(0, 0.9, 0), d, 1.8, { Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete })
	K.disc(parent, pos + Vector3.new(0, 1.7, 0), d - 1.6, 0.3, { Color = Color3.fromRGB(80, 160, 210), Material = Enum.Material.SmoothPlastic, Transparency = 0.2, CanCollide = false })
	K.cyl(parent, pos, pos + Vector3.new(0, 5, 0), 1.6, { Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete })
	K.disc(parent, pos + Vector3.new(0, 5, 0), 5, 0.6, { Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Concrete })
	local spray = K.disc(parent, pos + Vector3.new(0, 5.6, 0), 3, 0.4, { Color = Color3.fromRGB(150, 210, 240), Material = Enum.Material.SmoothPlastic, Transparency = 0.3, CanCollide = false })
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
	pe.Size = NumberSequence.new(0.4, 0.1)
	pe.Lifetime = NumberRange.new(0.8, 1.2)
	pe.Rate = 25
	pe.Speed = NumberRange.new(6, 8)
	pe.SpreadAngle = Vector2.new(15, 15)
	pe.Acceleration = Vector3.new(0, -20, 0)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Parent = spray
end

-- Park bench (seatable, tagged Bench) at p facing `facing`.
function City.bench(parent, p: Vector3, facing: Vector3)
	local seatCF = CFrame.lookAt(p + Vector3.new(0, 1.6, 0), p + Vector3.new(0, 1.6, 0) + facing)
	local bench = box(parent, seatCF, Vector3.new(6, 0.4, 1.6), C.Wood, Enum.Material.WoodPlanks, { Name = "Bench" })
	bench:SetAttribute("FaceFront", true)
	bench:AddTag("Bench")
	box(parent, seatCF * CFrame.new(0, -0.9, 0), Vector3.new(5, 1.4, 1), C.DarkWood, Enum.Material.Wood)
	local sk = streetKit()
	if sk then
		sk.convertBench(bench)
	end
	return bench
end

-- Pocket park: a few trees, benches facing the centre, a grass patch.
function City.pocketPark(parent, centre: Vector3, size: Vector2, rng)
	box(parent, CFrame.new(centre + Vector3.new(0, 0.1, 0)), Vector3.new(size.X, 0.2, size.Y), Color3.fromRGB(95, 150, 70), Enum.Material.Grass, { Name = "ParkGrass" })
	for _ = 1, math.floor(size.X * size.Y / 500) do
		K.roundTree(parent, centre + Vector3.new(rng:NextNumber(-size.X / 2 + 4, size.X / 2 - 4), 0.2, rng:NextNumber(-size.Y / 2 + 4, size.Y / 2 - 4)), rng:NextNumber(0.85, 1.15), rng)
	end
	for _, d in { Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0) } do
		City.bench(parent, centre + d * (size.X / 2 - 4) + Vector3.new(0, 0.2, 0), -d)
	end
end

-- Trees (models named Tree / Palm anywhere under workspace.Map) whose trunk, leaves or fronds clip into a
-- building, sign, awning or wall get nudged up to 12 studs onto open ground (grass, sidewalk, paving) where
-- they're clear; if there's no such place they're parked in OldMap.ClippingTrees. Thin rods (lamp posts,
-- wires), flat ground parts and invisible markers don't count as obstacles.
local GROUND_OK = { Ground = true, Grass = true, Sidewalk = true, ParkGrass = true, PlazaPaving = true, Curb = true, Churchyard = true }

local function treeOf(inst: Instance): Model?
	local m = inst:FindFirstAncestorWhichIsA("Model")
	while m do
		if m.Name == "Tree" or m.Name == "Palm" then
			return m
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

local function isObstacle(p: BasePart): boolean
	if p.Transparency >= 1 or treeOf(p) then
		return false
	end
	local s = p.Size
	local thin = (if s.X < 1.2 then 1 else 0) + (if s.Y < 1.2 then 1 else 0) + (if s.Z < 1.2 then 1 else 0)
	if thin >= 2 then
		return false -- poles, wires, rails
	end
	-- ground, sidewalks, roads, lot paint, floors and curbs are all below this
	return p.Position.Y + s.Y / 2 >= 1.6
end

local function treeClips(tree: Model, params: OverlapParams): boolean
	for _, part in tree:GetDescendants() do
		if part:IsA("BasePart") then
			-- the box of a leaf ball is bigger than the ball, so test a slightly smaller box
			for _, hit in workspace:GetPartBoundsInBox(part.CFrame, part.Size * 0.8, params) do
				if isObstacle(hit) then
					return true
				end
			end
		end
	end
	return false
end

function City.fixTrees()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Map }
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { workspace.Map }
	local parked = oldMapFolder("ClippingTrees")
	local trees = {}
	for _, d in workspace.Map:GetDescendants() do
		if d:IsA("Model") and (d.Name == "Tree" or d.Name == "Palm") and not treeOf(d) then
			table.insert(trees, d)
		end
	end
	local moved, removed, checked = 0, 0, 0
	for i, tree in trees do
		if i % 40 == 0 then
			task.wait()
		end
		checked += 1
		if treeClips(tree, params) then
			local home = tree:GetPivot()
			local base = home.Position
			local placed = false
			for _, r in { 4, 7, 10, 12 } do
				for k = 0, 7 do
					local a = k * math.pi / 4
					local offset = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
					local hit = workspace:Raycast(Vector3.new(base.X + offset.X, 60, base.Z + offset.Z), Vector3.new(0, -100, 0), ray)
					if hit and GROUND_OK[hit.Instance.Name] and hit.Position.Y < 1.3 and not treeOf(hit.Instance) then
						tree:PivotTo(home + offset)
						if not treeClips(tree, params) then
							placed = true
							break
						end
					end
				end
				if placed then
					break
				end
			end
			if placed then
				moved += 1
			else
				tree:PivotTo(home)
				tree.Parent = parked
				removed += 1
			end
		end
	end
	return ("trees checked %d, moved %d, removed %d"):format(checked, moved, removed)
end

-- Street trees and lamps along a sidewalk line from a to b, `toStreet` = direction to the curb.
function City.streetDecor(parent, a: Vector3, b: Vector3, toStreet: Vector3, rng, spacing)
	spacing = spacing or 28
	local dir = (b - a).Unit
	local len = (b - a).Magnitude
	local i = 0
	local t = spacing / 2
	while t < len do
		local p = a + dir * t + toStreet * 1.6 + Vector3.new(0, 0.6, 0)
		if i % 2 == 0 then
			K.roundTree(parent, p, rng:NextNumber(0.85, 1.05), rng)
		else
			K.lamp(parent, p, toStreet, 22)
		end
		i += 1
		t += spacing
	end
end

------------------------------------------------------------------ Commercial district
-- x -180..180, z -580..-220 (Plaza is north, +Z). Side streets: NS at x = 0, EW at z = -400.

function City.commercial()
	local rng = Random.new(2026)
	local district = workspace.Map.Districts.Commercial
	local old = oldMapFolder("Commercial")
	local prev = district:FindFirstChild("New")
	if prev then
		prev:Destroy() -- rebuilding: replace the previous new layout
	end
	for _, c in district:GetChildren() do
		if not (c.Name == "Ground" or c.Name == "Zone" or c.Name == "DistrictSign" or c.Name == "SignPost") then
			c.Parent = old
		end
	end
	City.clearDecor(Vector2.new(-171, -579), Vector2.new(171, -229), old)
	City.untag(old)

	local root = Instance.new("Model")
	root.Name = "New"
	root.Parent = district
	local streets = Instance.new("Model")
	streets.Name = "Streets"
	streets.Parent = root

	-- side streets + sidewalks, cutting the avenue sidewalks where they meet
	B.road(streets, CFrame.new(0, 0, -400) * CFrame.Angles(0, math.rad(90), 0), 360, 20)
	B.road(streets, CFrame.new(-95, 0, -400), 170, 20)
	B.road(streets, CFrame.new(95, 0, -400), 170, 20)
	for _, sx in { -1, 1 } do
		-- along the NS street (north and south halves)
		B.sidewalk(streets, CFrame.new(sx * 13, 0, -309) * CFrame.Angles(0, math.rad(sx * 90), 0), 162, 6)
		B.sidewalk(streets, CFrame.new(sx * 13, 0, -495) * CFrame.Angles(0, math.rad(sx * 90), 0), 170, 6)
		-- along the EW street (north and south sides)
		B.sidewalk(streets, CFrame.new(sx * 94, 0, -387), 156, 6)
		B.sidewalk(streets, CFrame.new(sx * 94, 0, -413) * CFrame.Angles(0, math.pi, 0), 156, 6)
	end
	local sidewalks = workspace.Map.Sidewalks
	for _, p in sidewalks:GetChildren() do
		if p:IsA("BasePart") then
			local pos = p.Position
			if math.abs(pos.X) < 1 and math.abs(pos.Z + 224) < 1 and p.Size.X > 300 then
				-- avenue sidewalk north of the district: open a gap for the NS street
				local east = p:Clone()
				p.Size = Vector3.new(170, p.Size.Y, p.Size.Z)
				p.Position = Vector3.new(-95, pos.Y, pos.Z)
				east.Size = p.Size
				east.Position = Vector3.new(95, pos.Y, pos.Z)
				east.Parent = sidewalks
			elseif math.abs(math.abs(pos.X) - 176) < 1 and math.abs(pos.Z + 410) < 1 and p.Size.Z > 300 then
				-- avenue sidewalks east and west: open a gap for the EW street
				local south = p:Clone()
				p.Size = Vector3.new(p.Size.X, p.Size.Y, 170)
				p.Position = Vector3.new(pos.X, pos.Y, -305)
				south.Size = Vector3.new(p.Size.X, p.Size.Y, 190)
				south.Position = Vector3.new(pos.X, pos.Y, -505)
				south.Parent = sidewalks
			end
		end
	end
	-- zebra crossings at the side-street mouths
	for _, zc in { { 0, -225, 0 }, { -176, -400, 90 }, { 176, -400, 90 } } do
		for i = -3, 3 do
			box(streets, CFrame.new(zc[1], 0.12, zc[2]) * CFrame.Angles(0, math.rad(zc[3]), 0) * CFrame.new(i * 2.6, 0, 0), Vector3.new(1.4, 0.05, 9), Color3.fromRGB(240, 240, 240), nil, { CanCollide = false, Name = "Zebra" })
		end
	end

	local shops = Instance.new("Model")
	shops.Name = "Buildings"
	shops.Parent = root
	local sh = function(name, spec) return City.shop(shops, rng, name, spec) end
	local house = function(spec) return City.house(shops, rng, spec) end
	local green = Color3.fromRGB(40, 140, 90)

	-- NW block: north row on the avenue (faces the Plaza)
	City.row(Vector3.new(-172, 0, -228), E, N, {
		sh("Bangko", { W = 28, D = 24, floors = 2, wall = C.Sky, title = "BANGKO PERA", sub = "BANK • REMITTANCE", signBg = Color3.fromRGB(30, 70, 140), signFg = Color3.fromRGB(255, 220, 90), interior = "bank", bukasPinto = true, shopId = "Bangko", guard = true, awning = false, gap = 0 }),
		sh("Litrato", { W = 18, D = 20, wall = C.Butter, title = "LITRATO", sub = "ID Pictures • Xerox • Print", signBg = Color3.fromRGB(200, 40, 50), interior = "service", bukasPinto = true, awning = { C.RoofRed, C.Butter } }),
		house({ W = 16 }),
		sh("Hardware", { W = 26, D = 24, wall = C.Cream, title = "TIBAY HARDWARE", sub = "Construction Supply", signBg = Color3.fromRGB(230, 120, 30), interior = "hardware", bukasPinto = true, awning = { Color3.fromRGB(230, 120, 30), C.White } }),
		City.lot(shops, 2),
		City.stall(shops, rng, "FishballStall", { title = "FISHBALL", sub = "Kikiam • Kwek-kwek", kind = "fishball", W = 11, gap = 3 }),
	})
	-- NW block: east row on the NS street
	City.row(Vector3.new(-16, 0, -280), S, E, {
		sh("Computer", { W = 22, D = 20, wall = C.Mint, title = "NET KANTO", sub = "Internet • Printing", signBg = Color3.fromRGB(40, 120, 140), interior = "computer", bukasPinto = true, awning = { Color3.fromRGB(40, 120, 140), C.White }, gap = 0 }),
		sh("Bakery", { W = 22, D = 20, wall = C.Butter, title = "PANADERIA", sub = "Pandesal • Ensaymada", signBg = Color3.fromRGB(150, 90, 50), signFg = Color3.fromRGB(255, 230, 150), interior = "bakery", bukasPinto = true, awning = { Color3.fromRGB(150, 90, 50), C.Butter }, gap = 3 }),
		house({ W = 18, D = 16 }),
		house({ W = 16, D = 16 }),
	})
	-- NW block: south row on the EW street
	City.row(Vector3.new(-172, 0, -384), E, S, {
		house({ W = 18 }),
		sh("Laundry", { W = 20, D = 20, wall = C.Lilac, title = "LABADA EXPRESS", sub = "Laundry Shop", signBg = Color3.fromRGB(90, 60, 150), interior = "laundry", bukasPinto = true, awning = { C.Sky, C.White } }),
		sh("Pawnshop", { W = 20, D = 20, wall = C.Cream, title = "SANGLA", sub = "Pawnshop • Padala", signBg = Color3.fromRGB(190, 150, 40), signFg = C.White, interior = "pawnshop", bukasPinto = true, guard = true, awning = false, gap = 3 }),
		City.stall(shops, rng, "TuronStall", { title = "TURON", sub = "Banana Cue • Camote Cue", kind = "turon", W = 10, wall = C.Butter, gap = 3 }),
		house({ W = 16, gap = 4 }),
	})
	-- NW block: west row on the avenue
	City.row(Vector3.new(-172, 0, -266), S, W, { house({ W = 20, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 20, D = 16 }), house({ W = 18, D = 16 }) })
	City.court(shops, CFrame.lookAt(Vector3.new(-92, 0, -320), Vector3.new(-92, 0, -340)), rng)

	-- NE block: north row on the avenue, with the mart set back behind its parking
	City.row(Vector3.new(16, 0, -228), E, N, {
		City.lot(shops, 3, { gap = 0 }),
		sh("BidaBurger", { W = 24, D = 22, wall = C.Salmon, trim = Color3.fromRGB(150, 40, 40), title = "BIDA BURGER", sub = "Burgers • Fries • Shakes", signBg = Color3.fromRGB(220, 50, 40), signFg = Color3.fromRGB(255, 220, 90), interior = "eatery", bukasPinto = true, shopId = "BidaBurger", food = "burger", menu = { title = "BIDA MENU", lines = { "Bida Burger ₱45", "Cheesy Fries ₱35", "Burger Meal ₱99" } }, awning = { Color3.fromRGB(220, 50, 40), Color3.fromRGB(255, 220, 90) }, gap = 3 }),
		City.stall(shops, rng, "IhawStall", { title = "IHAW-IHAW", sub = "BBQ • Isaw • Hotdog", kind = "ihaw", W = 11 }),
		sh("Botika", { W = 22, D = 22, wall = C.White, trim = green, title = "BOTIKA NG BAYAN", sub = "Pharmacy", signBg = green, interior = "pharmacy", bukasPinto = true, shopId = "Botika", guard = true, awning = { green, C.White } }),
		house({ W = 18 }),
		house({ W = 20, gap = 2 }),
	})
	-- the mart behind the parking lot (front faces the avenue across the lot)
	Shops.build(shops, "SukiMart", CFrame.lookAt(Vector3.new(38, 0, -292), Vector3.new(38, 0, -200)), {
		W = 30, D = 32, wall = C.White, trim = green, title = "SUKI MART", sub = "BUKAS 24/7", signBg = green, subColor = Color3.fromRGB(255, 220, 90),
		interior = "store", bukasPinto = true, shopId = "SukiMart", guard = true, awning = { green, C.White },
	}, rng)
	-- NE block: west row on the NS street
	City.row(Vector3.new(16, 0, -312), S, W, {
		sh("Eatery", { W = 22, D = 22, floors = 2, wall = C.Butter, roof = "gable", roofColor = C.RoofRed, title = "KAINAN SA KANTO", sub = "Lutong Bahay", interior = "eatery", bukasPinto = true, menu = { title = "MENU", lines = { "Adobo ₱60  Sinigang ₱70", "Pancit ₱50  Kanin ₱15" } }, awning = { C.RoofRed, C.White }, gap = 0 }),
		City.stall(shops, rng, "LugawCart", { title = "TAHO", sub = "Taho • Sago • Arnibal", kind = "turon", W = 10, wall = C.Sky, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
	})
	-- NE block: south row on the EW street
	City.row(Vector3.new(172, 0, -384), W, S, { house({ gap = 0 }), house({}), house({}), house({}), house({}) })
	-- NE block: east row on the avenue
	City.row(Vector3.new(172, 0, -290), S, E, { house({ W = 20, gap = 0 }), house({ W = 20 }), house({ W = 18 }) })
	-- small park in the NE block
	for i = 1, 7 do
		K.roundTree(shops, Vector3.new(rng:NextNumber(70, 140), 0, rng:NextNumber(-350, -305)), rng:NextNumber(0.9, 1.2), rng)
	end
	for _, p in { Vector3.new(90, 0, -330), Vector3.new(120, 0, -330) } do
		local bench = box(shops, CFrame.lookAt(p + Vector3.new(0, 1.6, 0), p + Vector3.new(0, 1.6, 10)), Vector3.new(6, 0.4, 1.6), C.Wood, Enum.Material.WoodPlanks, { Name = "Bench" })
		bench:SetAttribute("FaceFront", true)
		bench:AddTag("Bench")
		box(shops, CFrame.new(p + Vector3.new(0, 0.7, 0)), Vector3.new(5, 1.4, 1), C.DarkWood, Enum.Material.Wood)
	end

	-- South half: homes, barangay hall, gas station
	City.row(Vector3.new(-172, 0, -416), E, N, { house({ gap = 0 }), house({}), house({}), house({}), house({}), house({ W = 18 }) })
	City.barangayHall(shops, CFrame.lookAt(Vector3.new(-80, 0, -472), Vector3.new(-80, 0, -400)), rng)
	City.row(Vector3.new(-16, 0, -500), S, E, { house({ gap = 0 }), house({}), house({ W = 18 }) })
	City.gasStation(shops, CFrame.lookAt(Vector3.new(60, 0, -416), Vector3.new(60, 0, -380)), rng)
	City.row(Vector3.new(100, 0, -416), E, N, { house({ gap = 0 }), house({}), house({ W = 18 }) })
	City.row(Vector3.new(16, 0, -480), S, W, { house({ gap = 0 }), house({}), house({}), house({}) })

	-- street trees, lamps, power lines
	local deco = Instance.new("Model")
	deco.Name = "StreetDecor"
	deco.Parent = root
	City.streetDecor(deco, Vector3.new(-14, 0, -232), Vector3.new(-14, 0, -386), E, rng)
	City.streetDecor(deco, Vector3.new(14, 0, -246), Vector3.new(14, 0, -386), W, rng)
	City.streetDecor(deco, Vector3.new(-170, 0, -386), Vector3.new(-18, 0, -386), S, rng)
	City.streetDecor(deco, Vector3.new(18, 0, -386), Vector3.new(170, 0, -386), S, rng)
	City.streetDecor(deco, Vector3.new(-170, 0, -414), Vector3.new(-18, 0, -414), N, rng)
	City.streetDecor(deco, Vector3.new(18, 0, -414), Vector3.new(170, 0, -414), N, rng)
	local poles = {}
	for i, z in { -236, -280, -324, -368, -432, -476, -520, -564 } do
		poles[i] = B.powerPole(deco, Vector3.new(14.5, 0.6, z), N)
		if i > 1 and z ~= -432 then
			B.wires(deco, poles[i - 1], poles[i])
		end
	end
	return root
end

------------------------------------------------------------------ Main Avenue district
-- x -180..180, z 220..580, the 50-stud avenue at z = 375..425 with tree verges at z 362..370 / 430..438.
-- Plaza is south (-Z). Side street NS at x = 0 on both sides of the avenue (crossing at Stoplight2).
-- Keeps the avenue, stoplights, CarStop points, verges and the tree pits along the outer avenues (x = ±164).

local function moveDecorIn(min: Vector2, max: Vector2, into, folders)
	local n = 0
	for _, folder in folders do
		for _, c in folder:GetChildren() do
			local pos = if c:IsA("BasePart") then c.Position elseif c:IsA("Model") then c:GetPivot().Position else nil
			if pos and pos.X >= min.X and pos.X <= max.X and pos.Z >= min.Y and pos.Z <= max.Y then
				c.Parent = into
				n += 1
			end
		end
	end
	return n
end

-- Splits a long part lying along X into two pieces with a gap between x0 and x1.
local function splitAlongX(p, x0, x1)
	local pos, size = p.Position, p.Size
	local a, b = pos.X - size.X / 2, pos.X + size.X / 2
	local east = p:Clone()
	p.Size = Vector3.new(x0 - a, size.Y, size.Z)
	p.Position = Vector3.new((a + x0) / 2, pos.Y, pos.Z)
	east.Size = Vector3.new(b - x1, size.Y, size.Z)
	east.Position = Vector3.new((x1 + b) / 2, pos.Y, pos.Z)
	east.Parent = p.Parent
end

function City.mainAvenue()
	local rng = Random.new(1898)
	local district = workspace.Map.Districts.MainAvenue
	local old = oldMapFolder("MainAvenue")
	local prev = district:FindFirstChild("New")
	if prev then
		prev:Destroy()
	end
	local decor = workspace.Map.Decor
	local flat = decor:FindFirstChild("Flat")
	local trees = decor:FindFirstChild("DistrictTrees")
	if not district:GetAttribute("MainAvenueCut") then
		-- first build only: clear the block interiors (keep the outer-avenue tree pits at x = ±164)
		local folders = { trees, flat }
		moveDecorIn(Vector2.new(-160, 228), Vector2.new(160, 357), old, folders)
		moveDecorIn(Vector2.new(-160, 443), Vector2.new(160, 572), old, folders)
		-- verge trees where the side street and its sidewalks cross
		moveDecorIn(Vector2.new(-18, 357), Vector2.new(18, 443), old, { trees })
		for _, g in flat:GetChildren() do
			if g:IsA("BasePart") and g.Name == "Grass" and g.Size.X > 300 and (math.abs(g.Position.Z - 366) < 1 or math.abs(g.Position.Z - 434) < 1) then
				splitAlongX(g, -16, 16)
			end
		end
		for _, p in workspace.Map.Sidewalks:GetChildren() do
			if p:IsA("BasePart") and math.abs(p.Position.X) < 1 and math.abs(p.Position.Z - 224) < 1 and p.Size.X > 300 then
				splitAlongX(p, -10, 10)
			end
		end
		-- stoplight in the middle of the side-street mouth: move it to the corner
		local sl = district:FindFirstChild("Stoplight2")
		if sl and math.abs(sl.Position.X) < 1 then
			local offset = Vector3.new(-17, 0, 0)
			sl.Position += offset
			for _, d in sl:GetDescendants() do
				if d:IsA("BasePart") then
					d.Position += offset
				end
			end
		end
		City.untag(old)
		district:SetAttribute("MainAvenueCut", true)
	end

	local root = Instance.new("Model")
	root.Name = "New"
	root.Parent = district
	local streets = Instance.new("Model")
	streets.Name = "Streets"
	streets.Parent = root

	-- side streets (south to the Plaza avenue, north to the edge of town)
	B.road(streets, CFrame.new(0, 0, 297.5) * CFrame.Angles(0, math.rad(90), 0), 155, 20)
	B.road(streets, CFrame.new(0, 0, 502.5) * CFrame.Angles(0, math.rad(90), 0), 155, 20)
	for _, sx in { -1, 1 } do
		B.sidewalk(streets, CFrame.new(sx * 13, 0, 301.5) * CFrame.Angles(0, math.rad(sx * 90), 0), 147, 6)
		B.sidewalk(streets, CFrame.new(sx * 13, 0, 502.5) * CFrame.Angles(0, math.rad(sx * 90), 0), 155, 6)
		-- avenue sidewalks in front of the shops (curb toward the verge) and the strip between verge and road
		B.sidewalk(streets, CFrame.new(sx * 94, 0, 358) * CFrame.Angles(0, math.pi, 0), 156, 8)
		B.sidewalk(streets, CFrame.new(sx * 94, 0, 442), 156, 8)
		B.sidewalk(streets, CFrame.new(sx * 94, 0, 372.5) * CFrame.Angles(0, math.pi, 0), 156, 5)
		B.sidewalk(streets, CFrame.new(sx * 94, 0, 427.5), 156, 5)
	end
	-- zebra crossings: side-street mouth at the Plaza avenue, and across the avenue on both sides
	for i = -3, 3 do
		box(streets, CFrame.new(i * 2.6, 0.12, 224), Vector3.new(1.4, 0.05, 7), Color3.fromRGB(240, 240, 240), nil, { CanCollide = false, Name = "Zebra" })
	end
	for _, x in { -16, 16 } do
		for i = -8, 8 do
			box(streets, CFrame.new(x, 0.12, 400 + i * 2.7), Vector3.new(7, 0.05, 1.4), Color3.fromRGB(240, 240, 240), nil, { CanCollide = false, Name = "Zebra" })
		end
	end

	local shops = Instance.new("Model")
	shops.Name = "Buildings"
	shops.Parent = root
	local sh = function(name, spec) return City.shop(shops, rng, name, spec) end
	local st = function(name, spec) return City.stall(shops, rng, name, spec) end
	local house = function(spec) return City.house(shops, rng, spec) end
	local brown = Color3.fromRGB(150, 90, 50)

	-- SW block: avenue row (faces north onto the avenue)
	City.row(Vector3.new(-158, 0, 354), E, N, {
		sh("Barbershop", { W = 20, D = 22, wall = C.Sky, title = "GUPIT POGI", sub = "Barbershop • ₱80", signBg = Color3.fromRGB(30, 60, 130), interior = "barber", bukasPinto = true, awning = { Color3.fromRGB(200, 40, 50), C.White }, gap = 0 }),
		sh("Salon", { W = 22, D = 22, floors = 2, wall = C.Lilac, title = "BEAUTY GANDA SALON", sub = "Hair • Nails • Rebond", signBg = Color3.fromRGB(200, 70, 150), interior = "salon", bukasPinto = true, awning = { Color3.fromRGB(200, 70, 150), C.White } }),
		sh("Carinderia", { W = 26, D = 22, floors = 2, wall = C.Butter, roof = "gable", roofColor = C.RoofRed, title = "CARINDERIA NI ALING BEBANG", sub = "Lutong Bahay • Ulam + Kanin", signBg = brown, signFg = Color3.fromRGB(255, 230, 150), interior = "eatery", bukasPinto = true, shopId = "Carinderia", menu = { title = "ULAM NGAYON", lines = { "Ulam + Kanin ₱50", "Silog ₱60", "Lugaw ₱30" } }, awning = { C.RoofRed, C.Butter }, gap = 3 }),
		st("KwekKwekCart", { title = "KWEK-KWEK", sub = "Fishball • Kikiam", kind = "fishball", W = 11, wall = C.Salmon, gap = 2 }),
		City.lot(shops, 2, { gap = 3 }),
		sh("MilkTea", { W = 18, D = 20, wall = C.Mint, title = "TSAAN TAYO", sub = "Milk Tea • Fruit Shake", signBg = Color3.fromRGB(110, 70, 50), signFg = Color3.fromRGB(255, 240, 210), interior = "eatery", food = "coffee", bukasPinto = true, menu = { title = "DRINKS", lines = { "Milk Tea ₱39", "Mango Shake ₱45" } }, awning = { Color3.fromRGB(110, 70, 50), C.Mint }, gap = 3 }),
	})
	-- SW block: row on the side street (faces east)
	City.row(Vector3.new(-16, 0, 320), S, E, {
		house({ W = 18, D = 16, gap = 0 }),
		sh("Eload", { W = 14, D = 16, wall = C.Butter, title = "E-LOAD", sub = "GCash • Bills", signBg = Color3.fromRGB(30, 110, 200), interior = "service", bukasPinto = true, awning = false }),
		house({ W = 16, D = 16 }),
	})
	-- SW block: row facing the Plaza (south)
	City.row(Vector3.new(-158, 0, 228), E, S, {
		sh("Kapehan", { W = 22, D = 20, wall = C.Cream, trim = Color3.fromRGB(90, 60, 40), title = "KAPEHAN", sub = "Kape • Pandesal • Kakanin", signBg = Color3.fromRGB(90, 60, 40), signFg = Color3.fromRGB(255, 230, 180), interior = "eatery", food = "coffee", bukasPinto = true, menu = { title = "KAPE", lines = { "Barako ₱35", "Kapeng Gatas ₱45" } }, awning = { Color3.fromRGB(90, 60, 40), C.Cream }, gap = 0 }),
		st("HaloHaloStall", { title = "HALO-HALO", sub = "Mais con Yelo • Saging", kind = "fruit", W = 11, wall = C.Sky, gap = 3 }),
		sh("Siomai", { W = 20, D = 20, wall = C.Salmon, title = "SIOMAI HOUSE", sub = "Siomai • Siopao • Rice", signBg = Color3.fromRGB(200, 50, 40), signFg = Color3.fromRGB(255, 220, 90), interior = "eatery", bukasPinto = true, menu = { title = "SIOMAI", lines = { "4 pcs ₱40", "Siomai Rice ₱55" } }, awning = { Color3.fromRGB(200, 50, 40), C.White }, gap = 3 }),
		house({ W = 18 }),
		house({ W = 18 }),
	})
	-- SW block: houses on the outer avenue (faces west), set back behind the tree pits
	City.row(Vector3.new(-158, 0, 318), S, W, { house({ W = 18, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }) })
	City.pocketPark(shops, Vector3.new(-100, 0, 280), Vector2.new(56, 36), rng)
	-- corner gardens on the Plaza side of the side street
	City.pocketPark(shops, Vector3.new(-38, 0, 250), Vector2.new(36, 36), rng)
	City.pocketPark(shops, Vector3.new(39, 0, 246), Vector2.new(36, 28), rng)

	-- SE block: avenue row (faces north)
	City.row(Vector3.new(16, 0, 354), E, N, {
		sh("Ukay", { W = 24, D = 22, wall = C.Mint, title = "UKAY-UKAY", sub = "Branded • Bagsak Presyo", signBg = Color3.fromRGB(40, 140, 110), interior = "ukay", bukasPinto = true, awning = { Color3.fromRGB(40, 140, 110), C.White }, gap = 0 }),
		st("PrutasStall", { title = "PRUTAS", sub = "Mangga • Saging • Buko", kind = "fruit", W = 11, wall = C.Butter, gap = 2 }),
		sh("CellRepair", { W = 18, D = 20, wall = C.White, title = "CP REPAIR", sub = "Cellphone • Gadgets", signBg = Color3.fromRGB(40, 40, 50), signFg = Color3.fromRGB(90, 220, 255), interior = "repair", bukasPinto = true, awning = false, gap = 2 }),
		sh("Padala", { W = 18, D = 20, wall = C.Butter, title = "PADALA CENTER", sub = "Remittance • Bills", signBg = Color3.fromRGB(230, 170, 30), signFg = Color3.fromRGB(40, 30, 20), interior = "pawnshop", bukasPinto = true, guard = true, awning = false, gap = 2 }),
		City.lot(shops, 2, { gap = 3 }),
		sh("Panciteria", { W = 24, D = 22, floors = 2, wall = C.Salmon, roof = "gable", roofColor = C.RoofTeal, title = "PANCITERIA", sub = "Pancit • Lumpia • Mami", signBg = Color3.fromRGB(200, 120, 30), interior = "eatery", food = "noodles", bukasPinto = true, menu = { title = "PANCIT", lines = { "Canton ₱60", "Bihon ₱55", "Mami ₱50" } }, awning = { Color3.fromRGB(200, 120, 30), C.White }, gap = 3 }),
	})
	-- SE block: row on the side street (faces west)
	City.row(Vector3.new(16, 0, 318), S, W, { house({ W = 18, D = 16, gap = 0 }), house({ W = 16, D = 16 }), house({ W = 18, D = 16 }) })
	-- SE block: row facing the Plaza (south), from the east end
	City.row(Vector3.new(158, 0, 228), W, S, {
		sh("AguaRefill", { W = 18, D = 20, wall = C.Sky, title = "AGUA REFILL", sub = "Purified Water ₱25", signBg = Color3.fromRGB(30, 120, 200), interior = "store", bukasPinto = true, awning = { Color3.fromRGB(30, 120, 200), C.White }, gap = 0 }),
		sh("Tapsilogan", { W = 22, D = 20, wall = C.Butter, title = "TAPSILOGAN", sub = "Tapsilog • Longsilog • Tocilog", signBg = Color3.fromRGB(200, 60, 40), interior = "eatery", bukasPinto = true, menu = { title = "SILOG", lines = { "Tapsilog ₱75", "Longsilog ₱70" } }, awning = { Color3.fromRGB(200, 60, 40), C.Butter }, gap = 3 }),
		st("KakaninStall", { title = "KAKANIN", sub = "Puto • Kutsinta • Bibingka", kind = "turon", W = 11, wall = C.Lilac, gap = 3 }),
		house({ W = 18 }),
		house({ W = 18 }),
	})
	-- SE block: houses on the outer avenue (faces east)
	City.row(Vector3.new(158, 0, 318), S, E, { house({ W = 18, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }) })
	City.court(shops, CFrame.lookAt(Vector3.new(92, 0, 276), Vector3.new(112, 0, 276)), rng)

	-- NW block: avenue row (faces south onto the avenue)
	City.row(Vector3.new(-158, 0, 446), E, S, {
		sh("Sapatos", { W = 22, D = 22, wall = C.Cream, title = "SAPATOS AT IBA PA", sub = "Shoes • Tsinelas • Bags", signBg = Color3.fromRGB(60, 60, 70), signFg = Color3.fromRGB(255, 200, 80), interior = "ukay", bukasPinto = true, awning = { Color3.fromRGB(60, 60, 70), C.White }, gap = 0 }),
		sh("MamiHouse", { W = 22, D = 22, floors = 2, wall = C.Mint, title = "MAMI AT SIOPAO", sub = "Since 1985", signBg = Color3.fromRGB(180, 40, 40), signFg = Color3.fromRGB(255, 230, 150), interior = "eatery", food = "noodles", bukasPinto = true, menu = { title = "MAMI", lines = { "Beef Mami ₱70", "Siopao ₱35" } }, awning = { Color3.fromRGB(180, 40, 40), C.White }, gap = 2 }),
		st("FishballStall2", { title = "FISHBALL", sub = "Squidball • Kikiam", kind = "fishball", W = 11, wall = C.Sky, gap = 2 }),
		City.lot(shops, 2, { gap = 3 }),
		sh("Dental", { W = 20, D = 20, floors = 2, wall = C.White, trim = Color3.fromRGB(40, 150, 170), title = "NGITI DENTAL CLINIC", sub = "Bunot • Linis • Pasta", signBg = Color3.fromRGB(40, 150, 170), interior = "pharmacy", bukasPinto = true, awning = false, gap = 3 }),
	})
	-- NW block: the church on the side street, houses beside it
	City.church(shops, CFrame.lookAt(Vector3.new(-26, 0, 522), Vector3.new(0, 0, 522)), rng)
	City.row(Vector3.new(-16, 0, 474), N, E, { house({ W = 18, D = 16, gap = 0 }) })
	City.row(Vector3.new(-16, 0, 546), N, E, { house({ W = 18, D = 16, gap = 0 }) })
	City.row(Vector3.new(-158, 0, 482), N, W, { house({ W = 18, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }) })
	City.pocketPark(shops, Vector3.new(-100, 0, 525), Vector2.new(50, 40), rng)

	-- NE block: avenue row (faces south), from the east end
	City.row(Vector3.new(158, 0, 446), W, S, {
		house({ W = 18, D = 18, gap = 0 }),
		sh("Pension", { W = 26, D = 22, floors = 3, wall = C.Sky, trim = C.White, title = "MALIGAYA PENSION HOUSE", sub = "Aircon Rooms • ₱500/night", signBg = Color3.fromRGB(30, 60, 120), interior = "bank", bukasPinto = true, awning = false, gap = 2 }),
		City.lot(shops, 3, { gap = 3 }),
		st("LechonStall", { title = "LECHON MANOK", sub = "Liempo • Inasal", kind = "ihaw", W = 11, wall = C.Butter, gap = 3 }),
		sh("SchoolSupplies", { W = 22, D = 20, wall = C.Butter, title = "SCHOOL SUPPLIES", sub = "Notebook • Lapis • Xerox", signBg = Color3.fromRGB(230, 120, 30), interior = "store", bukasPinto = true, awning = { Color3.fromRGB(230, 120, 30), C.White }, gap = 2 }),
	})
	City.row(Vector3.new(16, 0, 482), N, W, { house({ W = 18, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }) })
	City.row(Vector3.new(158, 0, 482), N, E, { house({ W = 18, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }) })
	City.pocketPark(shops, Vector3.new(95, 0, 525), Vector2.new(56, 40), rng)

	-- street trees/lamps on the side streets, lamps on the avenue sidewalks, trees along the Plaza side
	local deco = Instance.new("Model")
	deco.Name = "StreetDecor"
	deco.Parent = root
	City.streetDecor(deco, Vector3.new(-14, 0, 232), Vector3.new(-14, 0, 352), E, rng)
	City.streetDecor(deco, Vector3.new(14, 0, 232), Vector3.new(14, 0, 352), W, rng)
	City.streetDecor(deco, Vector3.new(-14, 0, 448), Vector3.new(-14, 0, 576), E, rng)
	City.streetDecor(deco, Vector3.new(14, 0, 448), Vector3.new(14, 0, 576), W, rng)
	for _, x in { -150, -110, -70, -30, 30, 70, 110, 150 } do
		K.lamp(deco, Vector3.new(x, 0.6, 360.5), N, 22)
		K.lamp(deco, Vector3.new(x + 20, 0.6, 439.5), S, 22)
	end
	local poles = {}
	for i, z in { 236, 280, 324, 468, 512, 556 } do
		poles[i] = B.powerPole(deco, Vector3.new(14.5, 0.6, z), N)
		if i > 1 and i ~= 4 then
			B.wires(deco, poles[i - 1], poles[i])
		end
	end
	return root
end

------------------------------------------------------------------ Business district
-- x 220..580, z -580..-220 (Palengke is north, Commercial west). Side streets NS at x = 400 and EW at
-- z = -400 make four blocks: office tower + frontage shops (NW), glass tower with a fountain plaza (NE),
-- BPO tower with a carinderia and stalls (SW), mall behind its parking lot (SE).

local function splitAlongZ(p, z0, z1)
	local pos, size = p.Position, p.Size
	local a, b = pos.Z - size.Z / 2, pos.Z + size.Z / 2
	local south = p:Clone()
	p.Size = Vector3.new(size.X, size.Y, z0 - a)
	p.Position = Vector3.new(pos.X, pos.Y, (a + z0) / 2)
	south.Size = Vector3.new(size.X, size.Y, b - z1)
	south.Position = Vector3.new(pos.X, pos.Y, (z1 + b) / 2)
	south.Parent = p.Parent
end

function City.business()
	local rng = Random.new(1571)
	local district = workspace.Map.Districts.Business
	local old = oldMapFolder("Business")
	local prev = district:FindFirstChild("New")
	if prev then
		prev:Destroy()
	end
	if not district:GetAttribute("BusinessCut") then
		for _, c in district:GetChildren() do
			if c.Name == "Tower" then
				c.Parent = old
			end
		end
		local decor = workspace.Map.Decor
		moveDecorIn(Vector2.new(228, -572), Vector2.new(572, -228), old, { decor.DistrictTrees, decor.Flat })
		for _, p in workspace.Map.Sidewalks:GetChildren() do
			if p:IsA("BasePart") then
				if math.abs(p.Position.X - 410) < 1 and math.abs(p.Position.Z + 224) < 1 and p.Size.X > 300 then
					splitAlongX(p, 390, 410)
				elseif math.abs(p.Position.X - 224) < 1 and math.abs(p.Position.Z + 410) < 1 and p.Size.Z > 300 then
					splitAlongZ(p, -410, -390)
				end
			end
		end
		City.untag(old)
		district:SetAttribute("BusinessCut", true)
	end

	local root = Instance.new("Model")
	root.Name = "New"
	root.Parent = district
	local streets = Instance.new("Model")
	streets.Name = "Streets"
	streets.Parent = root
	B.road(streets, CFrame.new(400, 0, -400) * CFrame.Angles(0, math.rad(90), 0), 360, 20)
	B.road(streets, CFrame.new(305, 0, -400), 170, 20)
	B.road(streets, CFrame.new(495, 0, -400), 170, 20)
	for _, sx in { -1, 1 } do
		B.sidewalk(streets, CFrame.new(400 + sx * 13, 0, -306) * CFrame.Angles(0, math.rad(sx * 90), 0), 156, 6)
		B.sidewalk(streets, CFrame.new(400 + sx * 13, 0, -498) * CFrame.Angles(0, math.rad(sx * 90), 0), 164, 6)
	end
	B.sidewalk(streets, CFrame.new(306, 0, -387), 156, 6)
	B.sidewalk(streets, CFrame.new(498, 0, -387), 164, 6)
	B.sidewalk(streets, CFrame.new(306, 0, -413) * CFrame.Angles(0, math.pi, 0), 156, 6)
	B.sidewalk(streets, CFrame.new(498, 0, -413) * CFrame.Angles(0, math.pi, 0), 164, 6)
	for i = -3, 3 do
		box(streets, CFrame.new(400 + i * 2.6, 0.12, -224), Vector3.new(1.4, 0.05, 7), Color3.fromRGB(240, 240, 240), nil, { CanCollide = false, Name = "Zebra" })
		box(streets, CFrame.new(224, 0.12, -400 + i * 2.6), Vector3.new(7, 0.05, 1.4), Color3.fromRGB(240, 240, 240), nil, { CanCollide = false, Name = "Zebra" })
	end

	local bld = Instance.new("Model")
	bld.Name = "Buildings"
	bld.Parent = root
	local sh = function(name, spec) return City.shop(bld, rng, name, spec) end
	local st = function(name, spec) return City.stall(bld, rng, name, spec) end
	local paving = Color3.fromRGB(200, 195, 185)
	local function plaza(centre, size)
		box(bld, CFrame.new(centre + Vector3.new(0, 0.15, 0)), Vector3.new(size.X, 0.3, size.Y), paving, Enum.Material.Pavement, { Name = "PlazaPaving" })
	end
	local function trees(minX, maxX, minZ, maxZ, n)
		for _ = 1, n do
			K.roundTree(bld, Vector3.new(rng:NextNumber(minX, maxX), 0.3, rng:NextNumber(minZ, maxZ)), rng:NextNumber(0.85, 1.1), rng)
		end
	end

	-- NW block (x 228..384, z -384..-228): frontage shops on the avenue, tower behind
	City.row(Vector3.new(232, 0, -228), E, N, {
		sh("Cafe", { W = 24, D = 22, wall = C.Cream, trim = Color3.fromRGB(70, 50, 40), title = "BARAKO BREW", sub = "Coffee • Pastries • WiFi", signBg = Color3.fromRGB(70, 50, 40), signFg = Color3.fromRGB(255, 225, 170), interior = "eatery", food = "coffee", bukasPinto = true, menu = { title = "COFFEE", lines = { "Barako ₱60", "Iced Latte ₱95", "Ensaymada ₱45" } }, awning = { Color3.fromRGB(70, 50, 40), C.Cream }, gap = 0 }),
		sh("GadgetFix", { W = 20, D = 20, wall = C.Sky, title = "GADGET FIX", sub = "Phone • Laptop Repair", signBg = Color3.fromRGB(30, 50, 90), signFg = Color3.fromRGB(110, 230, 255), interior = "repair", bukasPinto = true, awning = false, gap = 2 }),
		City.lot(bld, 3, { gap = 3 }),
		sh("PrintHub", { W = 20, D = 20, wall = C.White, title = "PRINT HUB", sub = "Xerox • ID • Tarpaulin", signBg = Color3.fromRGB(200, 40, 120), interior = "computer", bukasPinto = true, awning = { Color3.fromRGB(200, 40, 120), C.White }, gap = 3 }),
		st("TusokStall", { title = "TUSOK-TUSOK", sub = "Fishball • Kikiam • Isaw", kind = "fishball", W = 11, wall = C.Butter, gap = 3 }),
	})
	City.tower(bld, "CorporateCenter", CFrame.lookAt(Vector3.new(300, 0, -330), Vector3.new(300, 0, -230)), {
		W = 46, D = 40, floors = 12, title = "MALIGAYA CORPORATE CENTER", wall = Color3.fromRGB(230, 225, 215), glass = Color3.fromRGB(100, 160, 200), trim = Color3.fromRGB(70, 80, 100),
	})
	-- 24/7 store on the side street
	City.row(Vector3.new(384, 0, -296), S, E, {
		sh("KwikMart", { W = 22, D = 20, wall = C.White, trim = Color3.fromRGB(220, 60, 40), title = "KWIK MART", sub = "Open 24 Hours", signBg = Color3.fromRGB(220, 60, 40), interior = "store", bukasPinto = true, guard = true, awning = { Color3.fromRGB(220, 60, 40), C.White }, gap = 0 }),
	})
	City.pocketPark(bld, Vector3.new(262, 0, -330), Vector2.new(30, 56), rng)

	-- NE block (x 416..572, z -384..-228): glass tower behind a fountain plaza, food park on the side street
	City.tower(bld, "SkylineTower", CFrame.lookAt(Vector3.new(500, 0, -330), Vector3.new(500, 0, -230)), {
		W = 48, D = 44, floors = 17, title = "SKYLINE TOWER", wall = Color3.fromRGB(70, 90, 110), glass = Color3.fromRGB(90, 190, 220), trim = Color3.fromRGB(40, 50, 60), signBg = Color3.fromRGB(20, 120, 160),
	})
	plaza(Vector3.new(500, 0, -268), Vector2.new(76, 72))
	City.fountain(bld, Vector3.new(500, 0.3, -262), 18)
	for _, x in { 480, 520 } do
		City.bench(bld, Vector3.new(x, 0.3, -246), S)
		City.bench(bld, Vector3.new(x, 0.3, -280), N)
	end
	trees(546, 566, -370, -240, 5)
	City.row(Vector3.new(416, 0, -232), S, W, {
		st("FoodPark1", { title = "IHAW-IHAW", sub = "Isaw • Liempo • BBQ", kind = "ihaw", W = 11, gap = 4 }),
		st("FoodPark2", { title = "SHAWARMA", sub = "Rice • Wrap", kind = "turon", W = 11, wall = C.Salmon, gap = 2 }),
		st("FoodPark3", { title = "BUKO JUICE", sub = "Buko • Calamansi", kind = "fruit", W = 11, wall = C.Mint, gap = 2 }),
	})
	for i = 0, 2 do
		K.roundTable(bld, Vector3.new(437, 0.3, -240 - i * 14), C.White, ({ C.RoofRed, C.Sky, C.Butter })[i + 1])
	end

	-- SW block (x 228..384, z -572..-416): BPO tower, carinderia and stalls for the night shift
	City.row(Vector3.new(232, 0, -416), E, N, {
		City.lot(bld, 3, { gap = 0 }),
		sh("Carinderia247", { W = 24, D = 22, wall = C.Butter, title = "KAINAN 24/7", sub = "Ulam • Silog • Lugaw", signBg = Color3.fromRGB(190, 60, 40), interior = "eatery", bukasPinto = true, menu = { title = "ULAM", lines = { "Adobo ₱65", "Silog ₱60", "Lugaw ₱30" } }, awning = { Color3.fromRGB(190, 60, 40), C.White }, gap = 3 }),
		st("LugawExpress", { title = "LUGAW EXPRESS", sub = "Goto • Arroz Caldo", kind = "turon", W = 12, wall = C.Butter, gap = 3 }),
		st("SiomaiStall", { title = "SIOMAI", sub = "4 for ₱40", kind = "fishball", W = 11, wall = C.Sky, gap = 2 }),
	})
	City.tower(bld, "BPOHub", CFrame.lookAt(Vector3.new(320, 0, -512), Vector3.new(400, 0, -512)), {
		W = 46, D = 42, floors = 10, title = "MALIGAYA BPO HUB", lobbySub = "Now Hiring!", wall = Color3.fromRGB(240, 240, 245), glass = Color3.fromRGB(60, 120, 170), trim = Color3.fromRGB(230, 120, 30), signBg = Color3.fromRGB(230, 120, 30),
	})
	plaza(Vector3.new(370, 0, -512), Vector2.new(24, 60))
	for _, z in { -496, -528 } do
		City.bench(bld, Vector3.new(378, 0.3, z), W)
	end
	City.pocketPark(bld, Vector3.new(256, 0, -520), Vector2.new(36, 80), rng)
	trees(290, 350, -570, -545, 4)
	trees(290, 350, -484, -470, 3)
	for _, x in { 305, 335 } do
		City.bench(bld, Vector3.new(x, 0.3, -476), S)
	end

	-- SE block (x 416..572, z -572..-416): mall behind its parking lot
	City.row(Vector3.new(462, 0, -416), E, N, { City.lot(bld, 5, { gap = 0 }) })
	local mallCF = CFrame.lookAt(Vector3.new(496, 0, -490), Vector3.new(496, 0, -400))
	local mall = Shops.build(bld, "Mall", mallCF, {
		W = 66, D = 40, floors = 3, wall = C.White, trim = Color3.fromRGB(40, 120, 200), title = "MALIGAYA MALL", sub = "Department Store • Supermarket • Food Court",
		signBg = Color3.fromRGB(40, 120, 200), signFg = C.White, interior = "store", bukasPinto = true, guard = true, awning = { Color3.fromRGB(40, 120, 200), C.White },
	}, rng)
	-- big rooftop sign so the mall reads from down the street
	box(mall, mallCF * CFrame.new(0, 36 + 4.5, -18), Vector3.new(40, 7, 0.8), C.White)
	B.sign(mall, mallCF * CFrame.new(0, 36 + 4.5, -18.6), 38, 6, "MALIGAYA MALL", Color3.fromRGB(40, 120, 200), C.White, { light = true })
	City.row(Vector3.new(416, 0, -420), S, W, {
		st("TahoStall", { title = "TAHO", sub = "Taho • Sago", kind = "turon", W = 10, wall = C.Sky, gap = 2 }),
	})
	trees(424, 452, -566, -450, 4)
	trees(546, 568, -566, -430, 4)

	-- street trees, lamps
	local deco = Instance.new("Model")
	deco.Name = "StreetDecor"
	deco.Parent = root
	City.streetDecor(deco, Vector3.new(386, 0, -246), Vector3.new(386, 0, -384), E, rng)
	City.streetDecor(deco, Vector3.new(414, 0, -290), Vector3.new(414, 0, -384), W, rng)
	City.streetDecor(deco, Vector3.new(386, 0, -416), Vector3.new(386, 0, -578), E, rng)
	City.streetDecor(deco, Vector3.new(414, 0, -436), Vector3.new(414, 0, -578), W, rng)
	City.streetDecor(deco, Vector3.new(232, 0, -386), Vector3.new(384, 0, -386), S, rng)
	City.streetDecor(deco, Vector3.new(416, 0, -386), Vector3.new(578, 0, -386), S, rng)
	City.streetDecor(deco, Vector3.new(232, 0, -414), Vector3.new(384, 0, -414), N, rng)
	City.streetDecor(deco, Vector3.new(526, 0, -414), Vector3.new(578, 0, -414), N, rng)
	return root
end

------------------------------------------------------------------ Palengke (wet market)

local SECTIONS = {
	{ title = "ISDA", sub = "Bangus • Tilapia • Hipon", color = Color3.fromRGB(40, 110, 190), kind = "fish" },
	{ title = "KARNE", sub = "Baboy • Manok • Baka", color = Color3.fromRGB(190, 50, 50), kind = "meat" },
	{ title = "GULAY", sub = "Kangkong • Talong • Kamatis", color = Color3.fromRGB(60, 150, 60), kind = "veg" },
	{ title = "PRUTAS", sub = "Mangga • Saging • Pakwan", color = Color3.fromRGB(230, 140, 30), kind = "fruit" },
	{ title = "BIGAS", sub = "Dinorado • Sinandomeng", color = Color3.fromRGB(150, 110, 60), kind = "rice" },
	{ title = "TUYO AT ITLOG", sub = "Daing • Tuyo • Itlog", color = Color3.fromRGB(120, 80, 50), kind = "dried" },
}
local MARKET_GOODS = {
	fish = { Color3.fromRGB(170, 180, 190), Color3.fromRGB(120, 140, 160), Color3.fromRGB(230, 130, 110) },
	meat = { Color3.fromRGB(225, 125, 125), Color3.fromRGB(200, 80, 80), Color3.fromRGB(240, 205, 175) },
	veg = { Color3.fromRGB(70, 160, 60), Color3.fromRGB(120, 60, 140), Color3.fromRGB(220, 60, 40), Color3.fromRGB(240, 150, 40) },
	fruit = { Color3.fromRGB(250, 210, 60), Color3.fromRGB(240, 170, 40), Color3.fromRGB(80, 160, 60), Color3.fromRGB(220, 50, 50) },
	dried = { Color3.fromRGB(170, 120, 70), Color3.fromRGB(140, 95, 60), Color3.fromRGB(245, 240, 225) },
}

local function nonSolid(color, material)
	return { Color = color, Material = material or Enum.Material.SmoothPlastic, CanCollide = false }
end

-- Goods on a flat top: `cf` = point on the top surface, goods spread over len x depth (local X/Z).
local function goods(m, cf, len, depth, kind, rng)
	local colors = MARKET_GOODS[kind] or MARKET_GOODS.veg
	local x = -len / 2 + 0.8
	while x < len / 2 - 0.6 do
		for row = 0, math.max(0, math.floor(depth / 1.2) - 1) do
			local c = colors[rng:NextInteger(1, #colors)]
			local p = cf * CFrame.new(x + (row % 2) * 0.4, 0.3, -depth / 2 + 0.6 + row * 1.2)
			if kind == "fish" or kind == "dried" then
				box(m, p * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), Vector3.new(1.5, 0.3, 0.5), c, nil, { CanCollide = false })
			elseif kind == "meat" then
				box(m, p * CFrame.new(0, 0.1, 0), Vector3.new(1.1, 0.5, 0.9), c, nil, { CanCollide = false })
			else
				local p1 = nonSolid(c)
				p1.Shape = Enum.PartType.Ball
				p1.Size = Vector3.one * rng:NextNumber(0.6, 0.9)
				p1.CFrame = p * CFrame.new(0, 0.1, 0)
				K.part(m, p1)
				local p2 = nonSolid(colors[rng:NextInteger(1, #colors)])
				p2.Shape = Enum.PartType.Ball
				p2.Size = Vector3.one * rng:NextNumber(0.5, 0.8)
				p2.CFrame = p * CFrame.new(0.45, 0.25, 0.2)
				K.part(m, p2)
			end
		end
		x += 1.3
	end
end

-- One market stall counter: `cf` = floor point at the middle of the counter's front, LookVector toward
-- the aisle. The counter runs back 2.6 studs from there.
local function marketCounter(m, cf, len, section, rng)
	box(m, cf * CFrame.new(0, 1.5, 1.3), Vector3.new(len, 3, 2.6), Color3.fromRGB(225, 225, 220), Enum.Material.Concrete, { Name = "Counter" })
	box(m, cf * CFrame.new(0, 1.2, -0.04), Vector3.new(len - 0.4, 2.2, 0.08), section.color:Lerp(Color3.new(0, 0, 0), 0.2), nil, { CanCollide = false })
	box(m, cf * CFrame.new(0, 3.1, 1.3), Vector3.new(len + 0.2, 0.2, 2.8), Color3.fromRGB(245, 245, 240), Enum.Material.Marble)
	local top = cf * CFrame.new(0, 3.2, 1.3)
	if section.kind == "rice" then
		local labels = { Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 90, 190), Color3.fromRGB(40, 150, 70) }
		for i = 0, math.floor(len / 2.2) - 1 do
			local x = -len / 2 + 1.2 + i * 2.2
			box(m, top * CFrame.new(x, 0.8, 0), Vector3.new(1.8, 1.6, 1.6), Color3.fromRGB(235, 225, 200), Enum.Material.Fabric, { CanCollide = false })
			box(m, top * CFrame.new(x, 1.7, 0), Vector3.new(1.4, 0.3, 1.4), Color3.fromRGB(250, 250, 245), nil, { CanCollide = false })
			box(m, top * CFrame.new(x, 0.8, -0.83), Vector3.new(1.2, 0.6, 0.05), labels[i % 3 + 1], nil, { CanCollide = false })
		end
		return
	end
	if section.kind == "fish" then
		box(m, top * CFrame.new(0, 0.1, 0), Vector3.new(len - 0.4, 0.2, 2.4), Color3.fromRGB(230, 245, 250), Enum.Material.Ice, { CanCollide = false, Transparency = 0.2 })
	end
	goods(m, top, len, 2.4, section.kind, rng)
	if section.kind == "meat" then
		-- hanging cuts on a rail above the counter
		local steel = Color3.fromRGB(150, 150, 155)
		box(m, cf * CFrame.new(0, 7, 1.8), Vector3.new(len, 0.15, 0.15), steel, Enum.Material.Metal, { CanCollide = false })
		for i = 0, math.floor(len / 2.4) - 1 do
			local hx = -len / 2 + 1.2 + i * 2.4
			box(m, cf * CFrame.new(hx, 6.4, 1.8), Vector3.new(0.08, 1.2, 0.08), steel, Enum.Material.Metal, { CanCollide = false })
			box(m, cf * CFrame.new(hx, 5.3, 1.8), Vector3.new(0.9, 1.4, 0.5), Color3.fromRGB(215, 110, 110), nil, { CanCollide = false })
		end
	end
end

-- A stall island: a divider wall with the section sign, counters on both sides facing the aisles.
-- `icf` = island centre on the floor, long axis along local Z. A vendor and a shopper spot at every
-- other stall.
local function marketIsland(m, icf, len, section, rng)
	local tint = section.color:Lerp(Color3.new(1, 1, 1), 0.55)
	box(m, icf * CFrame.new(0, 3.5, 0), Vector3.new(0.6, 7, len), tint, nil, { Name = "Divider" })
	box(m, icf * CFrame.new(0, 8.6, 0), Vector3.new(0.6, 3.4, 14), tint)
	local n = math.max(1, math.floor((len + 1) / 11))
	local stallLen = (len - (n - 1)) / n
	for _, s in { -1, 1 } do
		local face = icf.RightVector * s
		local sp = (icf * CFrame.new(s * 0.32, 8.6, 0)).Position
		B.sign(m, CFrame.lookAt(sp, sp + face), 12.4, 2.8, section.title, section.color, Color3.new(1, 1, 1), { sub = section.sub })
		for i = 0, n - 1 do
			local z = -len / 2 + stallLen / 2 + i * (stallLen + 1)
			local front = (icf * CFrame.new(s * 5.9, 0, z)).Position
			local cf = CFrame.lookAt(front, front + face)
			marketCounter(m, cf, stallLen, section, rng)
			if i % 2 == 0 then
				local v = (icf * CFrame.new(s * 1.8, 0.1, z)).Position
				Shops.marker(m, CFrame.lookAt(v, v + face), "VendorSpot", "VendorSpot")
				Shops.browse(m, cf, Vector3.new(0, 0, -2.2), Vector3.new(0, 0, 1))
			end
		end
	end
	B.ceilingLight(m, (icf * CFrame.new(0, 13.5, 0)).Position, 22)
end

-- Covered market hall: open sides, steel pillars, corrugated gable roof with a ridge vent, stall
-- islands by section, a food corner with dine-in tables at the back. `cf` = floor centre on the ground,
-- LookVector out of the main entrance. spec = { W, D, H, title, sub, roofColor }.
function City.marketHall(parent, cf, spec, rng)
	local W, D, H = spec.W, spec.D, spec.H or 16
	local m = Instance.new("Model")
	m.Name = spec.name or "MarketHall"
	local floorY = 0.4
	box(m, cf * CFrame.new(0, floorY / 2, 0), Vector3.new(W, floorY, D), Color3.fromRGB(205, 205, 198), Enum.Material.Concrete, { Name = "Floor" })
	local steel = Color3.fromRGB(60, 125, 105)
	local roofColor = spec.roofColor or C.RoofTeal
	local nx, nz = math.max(1, math.floor(W / 15)), math.max(1, math.floor(D / 15))
	for i = 0, nx do
		for j = 0, nz do
			if i == 0 or i == nx or j == 0 or j == nz then
				local x = -W / 2 + 0.8 + i * (W - 1.6) / nx
				local z = -D / 2 + 0.8 + j * (D - 1.6) / nz
				box(m, cf * CFrame.new(x, H / 2, z), Vector3.new(1.2, H, 1.2), steel, Enum.Material.Metal, { Name = "Pillar" })
			end
		end
	end
	for j = 0, nz do
		local z = -D / 2 + 0.8 + j * (D - 1.6) / nz
		box(m, cf * CFrame.new(0, H - 0.3, z), Vector3.new(W, 0.6, 0.6), steel, Enum.Material.Metal, { Name = "Beam" })
	end
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(s * (W / 2 - 0.8), H - 0.3, 0), Vector3.new(0.6, 0.6, D), steel, Enum.Material.Metal, { Name = "Beam" })
	end
	-- gable roof, ridge along local Z, with a raised vent along the ridge
	local a = math.rad(10)
	local half = W / 2 + 3
	local rise = math.tan(a) * half
	for _, s in { -1, 1 } do
		local c = cf * CFrame.new(s * half / 2, H + 0.5 + rise / 2, 0) * CFrame.Angles(0, 0, -s * a)
		box(m, c, Vector3.new(half / math.cos(a) + 0.4, 0.4, D + 6), roofColor, Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof", Name = "Roof" })
	end
	box(m, cf * CFrame.new(0, H + 0.5 + rise + 2, 0), Vector3.new(12, 0.4, D + 6), roofColor:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof", Name = "Roof" })
	for z = -D / 2, D / 2, 15 do
		for _, s in { -1, 1 } do
			box(m, cf * CFrame.new(s * 5, H + 0.5 + rise + 0.6, z), Vector3.new(0.4, 2.4, 0.4), steel, Enum.Material.Metal)
		end
	end
	-- name boards: over the main entrance and on both long sides under the eaves
	box(m, cf * CFrame.new(0, H + 4, -D / 2 - 0.6), Vector3.new(48, 7, 0.6), C.White)
	B.sign(m, cf * CFrame.new(0, H + 4, -D / 2 - 1.1), 46, 5.6, spec.title, spec.signBg or Color3.fromRGB(30, 110, 90), spec.signFg or C.Butter, { sub = spec.sub, light = true })
	for _, s in { -1, 1 } do
		local p = (cf * CFrame.new(s * (W / 2 + 0.2), H - 2.6, 0)).Position
		B.sign(m, CFrame.lookAt(p, p + cf.RightVector * s), 30, 3.6, spec.title, spec.signBg or Color3.fromRGB(30, 110, 90), spec.signFg or C.Butter)
	end

	-- stall islands: 3 across, 2 deep, a cross aisle between; the food corner at the back
	local inside = cf * CFrame.new(0, floorY, 0)
	local zRows = { -D / 2 + 15 + 22, -D / 2 + 15 + 44 + 14 + 22 }
	local k = 0
	for _, zc in zRows do
		for _, x in { -W * 0.3, 0, W * 0.3 } do
			k += 1
			marketIsland(m, inside * CFrame.new(x, 0, zc), 44, SECTIONS[(k - 1) % #SECTIONS + 1], rng)
		end
	end
	-- banderitas across the aisles
	for _, z in { -D / 2 + 8, zRows[1] + 29, zRows[2] + 29 } do
		K.bunting(m, (cf * CFrame.new(-W / 2 + 1, H - 2, z)).Position, (cf * CFrame.new(W / 2 - 1, H - 2, z)).Position, 1.6)
	end
	-- food corner: three stalls on the back wall, dine-in tables in front of them
	local foodStalls = {
		{ "PalabokStall", "PANCIT PALABOK", "Palabok • Pancit Luglug", "turon", C.Butter },
		{ "KakaninStall", "KAKANIN", "Puto • Kutsinta • Suman", "turon", C.Lilac },
		{ "HaloHaloStall", "HALO-HALO", "Halo-Halo • Saba con Yelo", "fruit", C.Sky },
	}
	for i, f in foodStalls do
		local x = (i - 2) * 22
		Shops.stall(m, f[1], inside * CFrame.new(x, 0, D / 2 - 5), { title = f[2], sub = f[3], kind = f[4], W = 14, wall = f[5] }, rng)
	end
	local food = { "noodles", "bread", "meal" }
	for i, x in { -30, -10, 10, 30 } do
		for _, z in { D / 2 - 18, D / 2 - 26 } do
			Shops.chairsAround(m, inside, Vector3.new(x, 0, z), ({ C.RoofRed, C.Sky, C.Butter, C.Mint })[i], food[(i + math.floor(z)) % 3 + 1])
		end
	end
	B.ceilingLight(m, (inside * CFrame.new(-20, 13.5, D / 2 - 22)).Position, 22)
	B.ceilingLight(m, (inside * CFrame.new(20, 13.5, D / 2 - 22)).Position, 22)
	m.Parent = parent
	return m
end

-- Entrance arch over a walkway: two pillars and a sign beam readable from both sides.
function City.arch(parent, cf, w, title, sub, color)
	local m = Instance.new("Model")
	m.Name = "Arch"
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(s * (w / 2 + 1.2), 7, 0), Vector3.new(2.4, 14, 2.4), C.White, Enum.Material.Concrete, { Name = "Pillar" })
		box(m, cf * CFrame.new(s * (w / 2 + 1.2), 14.4, 0), Vector3.new(3, 0.8, 3), color)
	end
	box(m, cf * CFrame.new(0, 16.6, 0), Vector3.new(w + 6, 4.4, 1.6), color)
	B.sign(m, cf * CFrame.new(0, 16.6, -0.95), w + 2, 3.6, title, color, C.Butter, { sub = sub })
	B.sign(m, cf * CFrame.new(0, 16.6, 0.95) * CFrame.Angles(0, math.pi, 0), w + 2, 3.6, title, color, C.Butter, { sub = sub })
	box(m, cf * CFrame.new(0, 19, 0), Vector3.new(w + 7, 0.4, 2.6), C.RoofRed, Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof" })
	m.Parent = parent
	local sk = streetKit()
	if sk then
		sk.convertArch(m)
	end
	return m
end

-- Wooden crate with produce (`cf` = ground point).
local function crate(m, cf, kind, rng)
	box(m, cf * CFrame.new(0, 0.8, 0), Vector3.new(2.4, 1.6, 1.8), C.Wood, Enum.Material.WoodPlanks, { Name = "Crate" })
	if kind then
		goods(m, cf * CFrame.new(0, 1.55, 0), 2.4, 1.8, kind, rng)
	end
end

-- Delivery truck with an open bed of produce crates (`cf` = ground centre, LookVector = front).
function City.truck(parent, cf, color, rng)
	local m = Instance.new("Model")
	m.Name = "DeliveryTruck"
	local dark = Color3.fromRGB(45, 45, 50)
	box(m, cf * CFrame.new(0, 1.9, 0), Vector3.new(6.4, 0.8, 21), dark, Enum.Material.Metal)
	box(m, cf * CFrame.new(0, 4.6, -7.4), Vector3.new(6.8, 5, 5.4), color)
	box(m, cf * CFrame.new(0, 5.4, -10.12), Vector3.new(6, 2.2, 0.1), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.25 })
	box(m, cf * CFrame.new(0, 2.6, -10.25), Vector3.new(6.8, 1.2, 0.4), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(s * 2.6, 3, -10.3), Vector3.new(1, 0.6, 0.1), Color3.fromRGB(255, 250, 220), Enum.Material.Neon, { CanCollide = false })
	end
	-- bed: floor and low rails
	box(m, cf * CFrame.new(0, 2.5, 3), Vector3.new(7, 0.4, 14.6), C.DarkWood, Enum.Material.WoodPlanks)
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(s * 3.35, 3.6, 3), Vector3.new(0.3, 1.8, 14.6), color:Lerp(Color3.new(1, 1, 1), 0.3))
	end
	box(m, cf * CFrame.new(0, 3.6, 10.2), Vector3.new(7, 1.8, 0.3), color:Lerp(Color3.new(1, 1, 1), 0.3))
	local kinds = { "veg", "fruit", "veg", "fruit" }
	for i = 0, 3 do
		for _, s in { -1, 1 } do
			crate(m, cf * CFrame.new(s * 1.5, 2.7, -2.2 + i * 3.4), kinds[(i + (if s > 0 then 1 else 0)) % 4 + 1], rng)
		end
	end
	for _, z in { -6.6, 5.6, 8.4 } do
		for _, s in { -1, 1 } do
			local w = nonSolid(dark)
			w.Shape = Enum.PartType.Cylinder
			w.Size = Vector3.new(1.2, 3, 3)
			w.CFrame = cf * CFrame.new(s * 3.1, 1.5, z)
			w.CanCollide = true
			K.part(m, w)
		end
	end
	m.Parent = parent
	return m
end

-- x 220..600 (the map wall is at x = 600), z -180..180. Plaza is west, Terminal north, Business south.
-- Covered market hall in the middle (entered from the avenue through an arch), an EW side street at
-- z = -90 ending in a loading yard and parking at the east end, shop rows on the avenues and the side
-- street. Keeps the district Ground/Zone/DistrictSign/SignPost and the public restroom at (400, 140).
function City.palengke()
	local rng = Random.new(1945)
	local district = workspace.Map.Districts.Palengke
	local old = oldMapFolder("Palengke")
	local prev = district:FindFirstChild("New")
	if prev then
		prev:Destroy()
	end
	if not district:GetAttribute("PalengkeCut") then
		for _, c in district:GetChildren() do
			if not (c.Name == "Ground" or c.Name == "Zone" or c.Name == "DistrictSign" or c.Name == "SignPost" or c.Name == "New") then
				c.Parent = old
			end
		end
		local decor = workspace.Map.Decor
		moveDecorIn(Vector2.new(229, -173), Vector2.new(597, 173), old, { decor.DistrictTrees, decor.Flat, decor.Chairs })
		for _, p in workspace.Map.Sidewalks:GetChildren() do
			if p:IsA("BasePart") and math.abs(p.Position.X - 224) < 1 and math.abs(p.Position.Z) < 1 and p.Size.Z > 300 then
				splitAlongZ(p, -100, -80)
			end
		end
		City.untag(old)
		district:SetAttribute("PalengkeCut", true)
	end

	local root = Instance.new("Model")
	root.Name = "New"
	root.Parent = district
	local streets = Instance.new("Model")
	streets.Name = "Streets"
	streets.Parent = root
	B.road(streets, CFrame.new(408, 0, -90), 376, 20)
	B.sidewalk(streets, CFrame.new(412, 0, -77), 368, 6)
	B.sidewalk(streets, CFrame.new(412, 0, -103) * CFrame.Angles(0, math.pi, 0), 368, 6)
	for i = -3, 3 do
		box(streets, CFrame.new(224, 0.12, -90 + i * 2.6), Vector3.new(7, 0.05, 1.4), Color3.fromRGB(240, 240, 240), nil, { CanCollide = false, Name = "Zebra" })
	end
	-- market grounds: paving around the hall, asphalt in the loading yard
	box(streets, CFrame.new(369.5, 0.1, 28.5), Vector3.new(221, 0.2, 205), Color3.fromRGB(200, 192, 180), Enum.Material.Pavement, { Name = "PlazaPaving" })
	box(streets, CFrame.new(538, 0.05, 28.5), Vector3.new(116, 0.1, 205), B.C.Asphalt, Enum.Material.Asphalt, { Name = "Yard" })
	box(streets, CFrame.new(244, 0.1, 9), Vector3.new(30, 0.2, 30), Color3.fromRGB(200, 192, 180), Enum.Material.Pavement, { Name = "PlazaPaving" })

	local bld = Instance.new("Model")
	bld.Name = "Buildings"
	bld.Parent = root
	local sh = function(name, spec) return City.shop(bld, rng, name, spec) end
	local st = function(name, spec) return City.stall(bld, rng, name, spec) end
	local house = function(spec) return City.house(bld, rng, spec) end

	City.marketHall(bld, CFrame.lookAt(Vector3.new(400, 0, 30), Vector3.new(300, 0, 30)), {
		W = 120, D = 150, H = 16, roofColor = Color3.fromRGB(110, 190, 175), title = "PAMILIHANG BAYAN", sub = "Palengke ng Maligaya • Since 1962",
	}, rng)
	City.arch(bld, CFrame.lookAt(Vector3.new(231, 0, 9), Vector3.new(200, 0, 9)), 28, "PALENGKE", "Pamilihang Bayan →", Color3.fromRGB(30, 110, 90))

	-- west row on the avenue (faces west), the arch gap in the middle
	City.row(Vector3.new(228, 0, -70), N, W, {
		sh("Ukay", { W = 26, D = 22, floors = 2, wall = C.Salmon, title = "UKAY-UKAY", sub = "Bagsak Presyo • ₱20 Pataas", signBg = Color3.fromRGB(190, 60, 90), interior = "ukay", bukasPinto = true, awning = { Color3.fromRGB(190, 60, 90), C.White }, gap = 0 }),
		st("TuronStall", { title = "TURON", sub = "Banana-Q • Camote-Q", kind = "turon", W = 12, wall = C.Butter, gap = 2 }),
		sh("Bigasan", { W = 20, D = 20, wall = C.Cream, title = "BIGASAN", sub = "Dinorado • Sinandomeng", signBg = Color3.fromRGB(150, 110, 60), signFg = Color3.fromRGB(255, 240, 200), interior = "store", bukasPinto = true, awning = { Color3.fromRGB(150, 110, 60), C.Cream }, gap = 2 }),
		City.gap(34),
		sh("KainanPalengke", { W = 24, D = 22, wall = C.Butter, roof = "gable", roofColor = C.RoofRed, title = "KAINAN SA PALENGKE", sub = "Ulam • Silog • Lugaw", signBg = Color3.fromRGB(200, 60, 40), interior = "eatery", bukasPinto = true, shopId = "Carinderia", menu = { title = "ULAM NGAYON", lines = { "Ulam + Kanin ₱50", "Silog ₱60", "Lugaw ₱30" } }, awning = { Color3.fromRGB(200, 60, 40), C.Butter }, gap = 0 }),
		st("BukoStall", { title = "BUKO JUICE", sub = "Buko • Gulaman", kind = "fruit", W = 11, wall = C.Mint, gap = 2 }),
		sh("GamitBahay", { W = 22, D = 20, wall = C.Sky, title = "GAMIT PAMBAHAY", sub = "Plastic • Kaldero • Walis", signBg = Color3.fromRGB(40, 120, 190), interior = "hardware", bukasPinto = true, awning = { Color3.fromRGB(40, 120, 190), C.White }, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
	})

	-- north frontage (faces the Terminal), split by the restroom and the district sign
	City.row(Vector3.new(232, 0, 172), E, N, {
		sh("Patahian", { W = 18, D = 18, wall = C.Lilac, title = "PATAHIAN", sub = "Tahi • Alter • Uniform", signBg = Color3.fromRGB(150, 80, 160), interior = "repair", bukasPinto = true, awning = { Color3.fromRGB(150, 80, 160), C.White }, gap = 0 }),
		house({ W = 18, D = 16 }),
		sh("Tindahan", { W = 16, D = 16, wall = C.Butter, title = "TINDAHAN", sub = "Load • Yelo • Softdrinks", signBg = Color3.fromRGB(30, 120, 200), interior = "store", bukasPinto = true, awning = { Color3.fromRGB(30, 120, 200), C.White } }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
		st("FishballStall", { title = "FISHBALL", sub = "Kikiam • Squidball", kind = "fishball", W = 11, wall = C.Sky, gap = 3 }),
	})
	City.row(Vector3.new(596, 0, 172), W, N, {
		house({ W = 18, D = 16, gap = 0 }),
		house({ W = 18, D = 16 }),
		sh("Lechonan", { W = 22, D = 20, wall = C.Salmon, title = "LECHON BELLY", sub = "Lechon • Liempo • Dinuguan", signBg = Color3.fromRGB(190, 70, 30), interior = "eatery", bukasPinto = true, menu = { title = "LECHON", lines = { "Lechon ¼ kg ₱180", "Liempo ₱120" } }, awning = { Color3.fromRGB(190, 70, 30), C.White }, gap = 3 }),
		st("KakaninCart", { title = "KAKANIN", sub = "Suman • Biko • Puto", kind = "turon", W = 11, wall = C.Lilac, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
	})
	City.pocketPark(bld, Vector3.new(368, 0, 156), Vector2.new(38, 26), rng)
	City.pocketPark(bld, Vector3.new(458, 0, 156), Vector2.new(48, 26), rng)

	-- south of the side street: a row facing the Business avenue, a row facing the side street
	City.row(Vector3.new(232, 0, -172), E, S, {
		sh("UkayBodega", { W = 24, D = 20, wall = C.Mint, title = "UKAY BODEGA", sub = "Bales • Jackets • Sapatos", signBg = Color3.fromRGB(40, 140, 110), interior = "ukay", bukasPinto = true, awning = { Color3.fromRGB(40, 140, 110), C.White }, gap = 0 }),
		st("IhawStall", { title = "IHAW-IHAW", sub = "Isaw • Betamax • BBQ", kind = "ihaw", W = 11, gap = 2 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
		sh("PakoHardware", { W = 22, D = 20, wall = C.Butter, title = "PAKO HARDWARE", sub = "Semento • Yero • Pako", signBg = Color3.fromRGB(220, 120, 30), interior = "hardware", bukasPinto = true, awning = false, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		sh("RTW", { W = 22, D = 20, wall = C.White, title = "RTW FASHION", sub = "Damit • Uniform • Bags", signBg = Color3.fromRGB(200, 70, 150), interior = "ukay", bukasPinto = true, awning = { Color3.fromRGB(200, 70, 150), C.White }, gap = 3 }),
		st("PalamigStall", { title = "PALAMIG", sub = "Sago't Gulaman • Buko", kind = "fruit", W = 11, wall = C.Sky, gap = 2 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
		sh("BotikaBayan", { W = 20, D = 20, wall = C.White, trim = Color3.fromRGB(40, 150, 90), title = "BOTIKA NG BAYAN", sub = "Gamot • Vitamins", signBg = Color3.fromRGB(40, 150, 90), interior = "pharmacy", bukasPinto = true, awning = false, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
	})
	City.row(Vector3.new(232, 0, -106), E, N, {
		house({ W = 18, D = 16, gap = 0 }),
		sh("Lugawan", { W = 20, D = 20, wall = C.Cream, title = "LUGAWAN", sub = "Lugaw • Goto • Tokwa't Baboy", signBg = Color3.fromRGB(200, 150, 40), signFg = Color3.fromRGB(60, 40, 20), interior = "eatery", food = "noodles", bukasPinto = true, menu = { title = "LUGAW", lines = { "Lugaw ₱30", "Goto ₱45", "Tokwa't Baboy ₱50" } }, awning = { Color3.fromRGB(200, 150, 40), C.White } }),
		st("ShakeStall", { title = "FRUIT SHAKE", sub = "Mango • Avocado • Buko", kind = "fruit", W = 11, wall = C.Butter, gap = 2 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		sh("Junkshop", { W = 24, D = 20, wall = C.Concrete, title = "JUNKSHOP", sub = "Bumibili: Bote • Bakal • Diyaryo", signBg = Color3.fromRGB(60, 60, 65), signFg = Color3.fromRGB(255, 210, 60), interior = "hardware", bukasPinto = true, awning = false, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		sh("CPAccessories", { W = 18, D = 18, wall = C.Sky, title = "CP ACCESSORIES", sub = "Case • Charger • Load", signBg = Color3.fromRGB(40, 40, 50), signFg = Color3.fromRGB(90, 220, 255), interior = "repair", bukasPinto = true, awning = false, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
	})

	-- west plaza: tables under umbrellas, trees; south and north plazas: benches and trees
	for i, p in { Vector3.new(282, 0.2, 48), Vector3.new(302, 0.2, 76), Vector3.new(282, 0.2, 104), Vector3.new(282, 0.2, -36), Vector3.new(302, 0.2, -58) } do
		K.roundTable(bld, p, Color3.fromRGB(240, 240, 235), ({ C.RoofRed, C.Sky, C.Butter, C.Mint, C.Lilac })[i])
		for _, s in { -1, 1 } do
			K.chair(bld, p + Vector3.new(s * 2.6, 0, 0), Vector3.new(-s, 0, 0), C.Sky)
		end
	end
	for _, p in { Vector3.new(268, 0.2, 34), Vector3.new(268, 0.2, 90), Vector3.new(268, 0.2, 124), Vector3.new(312, 0.2, 124), Vector3.new(268, 0.2, -18), Vector3.new(268, 0.2, -62), Vector3.new(345, 0.2, 118), Vector3.new(455, 0.2, 118), Vector3.new(340, 0.2, -56), Vector3.new(460, 0.2, -56) } do
		K.roundTree(bld, p, rng:NextNumber(0.85, 1.05), rng)
	end
	for _, x in { 375, 425 } do
		City.bench(bld, Vector3.new(x, 0.2, 118), S)
		City.bench(bld, Vector3.new(x, 0.2, -52), N)
	end

	-- east yard: parking, delivery truck unloading at the back of the hall, crates
	B.parking(bld, CFrame.lookAt(Vector3.new(546, 0.1, -48), Vector3.new(546, 0.1, -148)), 4, 1)
	City.truck(bld, CFrame.lookAt(Vector3.new(512, 0.1, 30), Vector3.new(512, 0.1, -70)), Color3.fromRGB(60, 120, 200), rng)
	City.truck(bld, CFrame.lookAt(Vector3.new(560, 0.1, 60), Vector3.new(560, 0.1, -40)), Color3.fromRGB(220, 160, 40), rng)
	local kinds = { "veg", "fruit", "fish", nil }
	for i = 0, 5 do
		for j = 0, 1 do
			crate(bld, CFrame.new(486 + j * 2.8, 0.1, 6 + i * 2.4) * CFrame.Angles(0, math.rad(90), 0), kinds[(i + j) % 4 + 1], rng)
		end
	end
	for i = 0, 3 do
		crate(bld, CFrame.new(486, 1.7, 8.4 + i * 4.8) * CFrame.Angles(0, math.rad(90), 0), nil, rng)
	end

	-- street trees and lamps on the side street
	local deco = Instance.new("Model")
	deco.Name = "StreetDecor"
	deco.Parent = root
	City.streetDecor(deco, Vector3.new(236, 0, -76), Vector3.new(592, 0, -76), S, rng)
	City.streetDecor(deco, Vector3.new(236, 0, -104), Vector3.new(592, 0, -104), N, rng)
	return root
end

------------------------------------------------------------------ Plaza (the town park)

local V = Vector3.new
local STONE = Color3.fromRGB(232, 214, 178)
local STONE_TRIM = Color3.fromRGB(248, 240, 222)
local STONE_DARK = Color3.fromRGB(190, 168, 132)
local GOLD = Color3.fromRGB(225, 185, 80)
local WOOD_DARK = Color3.fromRGB(95, 60, 35)
local GLASS_COLORS = { Color3.fromRGB(205, 50, 60), Color3.fromRGB(50, 90, 205), Color3.fromRGB(245, 190, 50), Color3.fromRGB(60, 165, 90), Color3.fromRGB(150, 70, 185) }

local function stone(m, cf, size, color, props)
	return box(m, cf, size, color or STONE, Enum.Material.Sandstone, props)
end

-- Thick wall along local X of `frame` (its centre line) from x0..x1 and y0..y1, with rectangular holes
-- for openings { x, w, y, h }.
local function stoneWall(m, frame, x0, x1, y0, y1, thick, color, openings)
	table.sort(openings, function(a, b) return a.x < b.x end)
	local function piece(a, b, c, d)
		if b - a > 0.05 and d - c > 0.05 then
			stone(m, frame * CFrame.new((a + b) / 2, (c + d) / 2, 0), V(b - a, d - c, thick), color, { Name = "Wall" })
		end
	end
	local cursor = x0
	for _, o in openings do
		piece(cursor, o.x - o.w / 2, y0, y1)
		piece(o.x - o.w / 2, o.x + o.w / 2, y0, o.y)
		piece(o.x - o.w / 2, o.x + o.w / 2, o.y + o.h, y1)
		cursor = o.x + o.w / 2
	end
	piece(cursor, x1, y0, y1)
end

-- Rounds the top of a rectangular opening (centre cx, width w, top y) with stepped fillers.
local function archTop(m, frame, cx, w, top, thick, color)
	local r = w / 2
	local n = 4
	for i = 1, n do
		local y0 = top - r + (i - 1) * r / n
		local half = math.sqrt(math.max(0, r * r - ((i - 0.5) * r / n) ^ 2))
		local fw = r - half
		if fw > 0.05 then
			for _, s in { -1, 1 } do
				stone(m, frame * CFrame.new(cx + s * (r - fw / 2), y0 + r / n / 2, 0), V(fw, r / n, thick), color)
			end
		end
	end
end

-- Stone archivolt (a ring of blocks) around the round top of an opening, proud of the wall face.
local function archivolt(m, frame, cx, w, top, z, color)
	local r = w / 2 + 0.5
	local yc = top - w / 2
	for i = 0, 10 do
		local a = math.rad(i * 18)
		local p = frame * CFrame.new(cx + math.cos(a) * r, yc + math.sin(a) * r, z)
		box(m, p * CFrame.Angles(0, 0, a), V(0.8, 1.1, 0.6), color, Enum.Material.Sandstone, { CanCollide = false })
	end
end

local function cylY(m, pos: Vector3, d: number, h: number, color: Color3, material: Enum.Material?, props)
	local p = props or {}
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	return K.disc(m, pos, d, h, p)
end

local function ball(m, pos: Vector3, d: number, color: Color3, material: Enum.Material?)
	return K.part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * d, CFrame = CFrame.new(pos), Color = color, Material = material or Enum.Material.SmoothPlastic, CanCollide = false })
end

-- Simple statue: pedestal, robed body and head (`cf` = floor point, facing out).
local function statue(m, cf, robe: Color3, mantle: Color3?)
	box(m, cf * CFrame.new(0, 0.6, 0), V(1.8, 1.2, 1.8), STONE_TRIM, Enum.Material.Marble)
	K.cyl(m, (cf * CFrame.new(0, 1.2, 0)).Position, (cf * CFrame.new(0, 4.6, 0)).Position, 1.3, { Color = robe, Material = Enum.Material.SmoothPlastic })
	if mantle then
		box(m, cf * CFrame.new(0, 3.2, 0.25), V(1.5, 3.4, 0.6), mantle, nil, { CanCollide = false })
	end
	ball(m, (cf * CFrame.new(0, 5.1, 0)).Position, 1, Color3.fromRGB(235, 215, 190))
	K.disc(m, (cf * CFrame.new(0, 5.25, 0.35)).Position, 1.6, 0.08, { Color = GOLD, Material = Enum.Material.Neon, CanCollide = false })
end

-- Parish church in Spanish colonial style: stone facade with a baroque pediment, rose window, arched
-- doors, niches with saints, twin bell towers with domes, stained-glass windows between buttresses,
-- clay-tile roof. Enterable: pews (tagged Bench: NPCs and players can sit), aisle carpet, chandeliers, a
-- raised sanctuary with altar, gilded retablo and crucifix. `cf` = ground point at the middle of the
-- facade line, LookVector out of the doors; the nave runs back from there (local +Z).
function City.parishChurch(parent, cf, rng, title: string?, sub: string?)
	local m = Instance.new("Model")
	m.Name = "Simbahan"
	local Wn, L, H, t = 30, 54, 22, 1.6
	local outer = Wn / 2 + t -- outside face of the side walls
	-- floor, carpet and front steps
	box(m, cf * CFrame.new(0, 0.2, L / 2), V(Wn, 0.4, L), Color3.fromRGB(236, 228, 214), Enum.Material.Marble, { Name = "Floor" })
	box(m, cf * CFrame.new(0, 0.42, L / 2 - 6), V(4, 0.05, L - 14), Color3.fromRGB(170, 35, 45), Enum.Material.Fabric, { CanCollide = false, Name = "Carpet" })
	stone(m, cf * CFrame.new(0, 0.2, -t - 1.6), V(14, 0.4, 3.2), STONE_DARK)
	-- facade wall with the main door
	local front = cf * CFrame.new(0, 0, -t / 2)
	stoneWall(m, front, -outer, outer, 0, H, t, STONE, { { x = 0, w = 8, y = 0, h = 16 } })
	archTop(m, front, 0, 8, 16, t, STONE)
	archivolt(m, front, 0, 8, 16, -t / 2 - 0.3, STONE_TRIM)
	for _, s in { -1, 1 } do
		-- doors swung open against the inside of the doorway
		box(m, cf * CFrame.new(s * 3.8, 6.6, 2.1), V(0.35, 12.4, 4), WOOD_DARK, Enum.Material.Wood, { Name = "DoorPanel" })
		for _, y in { 3, 6.5, 10 } do
			box(m, cf * CFrame.new(s * 3.6, y, 2.1), V(0.1, 0.3, 3.6), GOLD, Enum.Material.Metal, { CanCollide = false })
		end
		-- pilasters, niches with saints
		for _, x in { 6.2, 13 } do
			stone(m, cf * CFrame.new(s * x, H / 2, -t - 0.3), V(1.4, H, 0.6), STONE_TRIM)
		end
		box(m, cf * CFrame.new(s * 9.6, 7.2, -t - 0.02), V(3, 7.6, 0.1), Color3.fromRGB(120, 95, 70), nil, { CanCollide = false })
		statue(m, cf * CFrame.new(s * 9.6, 3.4, -t - 0.9), if s < 0 then Color3.fromRGB(245, 245, 250) else Color3.fromRGB(150, 100, 60), if s < 0 then Color3.fromRGB(80, 130, 210) else nil)
		stone(m, cf * CFrame.new(s * 9.6, 3.2, -t - 0.6), V(3.4, 0.4, 1.2), STONE_TRIM)
		-- holy water fonts inside the door
		cylY(m, (cf * CFrame.new(s * 6, 1.6, 3)).Position, 0.8, 2.4, STONE_TRIM, Enum.Material.Marble)
		cylY(m, (cf * CFrame.new(s * 6, 2.9, 3)).Position, 2, 0.5, STONE_TRIM, Enum.Material.Marble)
		cylY(m, (cf * CFrame.new(s * 6, 3.1, 3)).Position, 1.5, 0.1, Color3.fromRGB(150, 200, 230), Enum.Material.SmoothPlastic, { Transparency = 0.3, CanCollide = false })
	end
	-- cornices
	stone(m, cf * CFrame.new(0, H + 0.4, -t / 2 - 0.2), V(outer * 2 + 1, 1, t + 1), STONE_TRIM)
	stone(m, cf * CFrame.new(-11, 12.5, -t - 0.25), V(9.2, 0.6, 0.6), STONE_TRIM)
	stone(m, cf * CFrame.new(11, 12.5, -t - 0.25), V(9.2, 0.6, 0.6), STONE_TRIM)
	B.sign(m, cf * CFrame.new(0, 18.6, -t - 0.4), 12.6, 2.4, title or "SIMBAHAN NG MALIGAYA", Color3.fromRGB(110, 70, 40), C.White, { sub = sub or "Parokya ng Mahal na Birhen", light = true })
	-- baroque pediment with the rose window and a cross
	stone(m, cf * CFrame.new(0, H + 4.5, -t / 2), V(20, 8, t))
	stone(m, cf * CFrame.new(0, H + 10.5, -t / 2), V(10, 4, t))
	box(m, cf * CFrame.new(-7.5, H + 10, -t / 2) * CFrame.Angles(0, math.rad(90), 0), V(t, 3, 5), STONE, Enum.Material.Sandstone, { ClassName = "WedgePart" })
	box(m, cf * CFrame.new(7.5, H + 10, -t / 2) * CFrame.Angles(0, math.rad(-90), 0), V(t, 3, 5), STONE, Enum.Material.Sandstone, { ClassName = "WedgePart" })
	stone(m, cf * CFrame.new(0, H + 8.7, -t / 2 - 0.1), V(21, 0.6, t + 0.6), STONE_TRIM)
	stone(m, cf * CFrame.new(0, H + 12.7, -t / 2 - 0.1), V(11, 0.6, t + 0.6), STONE_TRIM)
	for i, d in { 6.4, 5.4, 3.4, 1.4 } do
		local color = ({ STONE_TRIM, GLASS_COLORS[2], GLASS_COLORS[1], GOLD })[i]
		local disc = K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.3 + i * 0.05, d, d), CFrame = cf * CFrame.new(0, H + 4.3, -t - 0.1 - i * 0.04) * CFrame.Angles(0, math.rad(90), 0), Color = color, CanCollide = false })
		disc.Material = if i == 1 then Enum.Material.Sandstone else Enum.Material.Neon
	end
	box(m, cf * CFrame.new(0, H + 16, -t / 2), V(0.7, 6, 0.7), STONE_TRIM, Enum.Material.Marble)
	box(m, cf * CFrame.new(0, H + 17, -t / 2), V(3.4, 0.7, 0.7), STONE_TRIM, Enum.Material.Marble)

	-- side walls: stained-glass windows between buttresses
	for _, s in { -1, 1 } do
		local frame = cf * CFrame.new(s * (Wn / 2 + t / 2), 0, L / 2) * CFrame.Angles(0, math.rad(90), 0)
		local outZ = if s < 0 then -1 else 1 -- frame Z that points outside
		local ops = {}
		for _, z in { 14, 22, 30, 38, 46 } do
			local x = L / 2 - z
			table.insert(ops, { x = x, w = 3.6, y = 6, h = 11 })
		end
		stoneWall(m, frame, -L / 2, L / 2, 0, H, t, STONE, ops)
		for i, o in ops do
			archTop(m, frame, o.x, o.w, o.y + o.h, t, STONE)
			for k = 0, 2 do
				local col = GLASS_COLORS[(i + k) % #GLASS_COLORS + 1]
				box(m, frame * CFrame.new(o.x - o.w / 3 + k * o.w / 3, o.y + o.h / 2, 0), V(o.w / 3, o.h, 0.15), col, Enum.Material.SmoothPlastic, { Transparency = 0.15, CanCollide = false, Name = "StainedGlass" })
			end
			box(m, frame * CFrame.new(o.x, o.y + o.h * 0.55, 0), V(o.w, 0.18, 0.25), Color3.fromRGB(40, 35, 30), nil, { CanCollide = false })
			box(m, frame * CFrame.new(o.x, o.y - 0.25, outZ * (t / 2 + 0.3)), V(o.w + 1, 0.5, 0.8), STONE_TRIM, Enum.Material.Sandstone, { CanCollide = false })
		end
		for _, z in { 10, 18, 26, 34, 42, 50 } do
			stone(m, cf * CFrame.new(s * (outer + 1), H * 0.36, z), V(2, H * 0.72, 2), STONE_DARK, { Name = "Buttress" })
			stone(m, cf * CFrame.new(s * (outer + 0.8), H * 0.72 + 0.5, z), V(1.6, 1, 2.2), STONE_TRIM)
		end
		stone(m, cf * CFrame.new(s * (outer + 0.1), 0.5, L / 2), V(0.4, 1, L), STONE_DARK, { CanCollide = false })
	end
	-- back wall
	stoneWall(m, cf * CFrame.new(0, 0, L + t / 2) * CFrame.Angles(0, math.pi, 0), -outer, outer, 0, H, t, STONE, {})

	-- clay-tile gable roof and the gable ends
	local hr = outer + 1
	local rise = 9
	local a = math.atan2(rise, hr)
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(s * hr / 2, H + 0.6 + rise / 2, L / 2 + 0.4) * CFrame.Angles(0, 0, -s * a), V(hr / math.cos(a) + 0.6, 0.6, L + 2.2), Color3.fromRGB(180, 80, 55), Enum.Material.Slate, { Name = "Roof" })
		for _, z in { -t / 2, L + t / 2 } do
			box(m, cf * CFrame.new(s * outer / 2, H + 0.3 + rise * 0.47, z) * CFrame.Angles(0, math.rad(-s * 90), 0), V(t, rise * 0.94, outer), STONE, Enum.Material.Sandstone, { ClassName = "WedgePart" })
		end
	end
	K.cyl(m, (cf * CFrame.new(0, H + 0.9 + rise, -1)).Position, (cf * CFrame.new(0, H + 0.9 + rise, L + 1.4)).Position, 0.9, { Color = Color3.fromRGB(160, 70, 50), Material = Enum.Material.Slate })
	-- wooden ceiling with beams
	box(m, cf * CFrame.new(0, H - 0.2, L / 2), V(Wn, 0.4, L), Color3.fromRGB(165, 115, 75), Enum.Material.WoodPlanks, { Name = "Ceiling" })
	for z = 4, L - 2, 6 do
		box(m, cf * CFrame.new(0, H - 0.8, z), V(Wn, 0.8, 0.8), WOOD_DARK, Enum.Material.Wood, { CanCollide = false })
	end

	-- bell towers
	for _, s in { -1, 1 } do
		local tc = cf * CFrame.new(s * (outer + 5), 0, 4)
		stone(m, tc * CFrame.new(0, H / 2, 0), V(10, H, 10), STONE, { Name = "Tower" })
		stone(m, tc * CFrame.new(0, 0.6, 0), V(10.8, 1.2, 10.8), STONE_DARK)
		stone(m, tc * CFrame.new(0, H + 0.4, 0), V(11.2, 1, 11.2), STONE_TRIM)
		for _, y in { 9, 15 } do
			box(m, tc * CFrame.new(0, y, -5.05), V(1.2, 3, 0.2), Color3.fromRGB(60, 50, 45), nil, { CanCollide = false })
		end
		-- belfry: corner piers, arches, a bell
		for _, px in { -1, 1 } do
			for _, pz in { -1, 1 } do
				stone(m, tc * CFrame.new(px * 4, H + 5.9, pz * 4), V(2, 10, 2), STONE)
			end
		end
		for _, f in { 0, 90, 180, 270 } do
			local fc = tc * CFrame.Angles(0, math.rad(f), 0) * CFrame.new(0, 0, -4)
			archTop(m, fc, 0, 6, H + 10.9, 1.6, STONE)
			stone(m, fc * CFrame.new(0, H + 1.6, 0), V(6, 1.2, 1.2), STONE_TRIM)
		end
		stone(m, tc * CFrame.new(0, H + 11.4, 0), V(10.4, 1, 10.4), STONE)
		stone(m, tc * CFrame.new(0, H + 12.2, 0), V(11, 0.6, 11), STONE_TRIM)
		box(m, tc * CFrame.new(0, H + 9, 0), V(6, 0.5, 0.5), WOOD_DARK, Enum.Material.Wood)
		cylY(m, (tc * CFrame.new(0, H + 6.8, 0)).Position, 3.2, 2.6, Color3.fromRGB(180, 130, 60), Enum.Material.Metal)
		ball(m, (tc * CFrame.new(0, H + 8.1, 0)).Position, 2.2, Color3.fromRGB(180, 130, 60), Enum.Material.Metal)
		-- dome, lantern and cross
		cylY(m, (tc * CFrame.new(0, H + 13.3, 0)).Position, 8.6, 1.6, STONE)
		local dome = ball(m, (tc * CFrame.new(0, H + 14.2, 0)).Position, 8, Color3.fromRGB(185, 95, 65), Enum.Material.Slate)
		dome.CanCollide = true
		cylY(m, (tc * CFrame.new(0, H + 19, 0)).Position, 2, 2, STONE_TRIM)
		ball(m, (tc * CFrame.new(0, H + 20.3, 0)).Position, 1.6, Color3.fromRGB(185, 95, 65), Enum.Material.Slate)
		box(m, tc * CFrame.new(0, H + 22.6, 0), V(0.4, 3.4, 0.4), GOLD, Enum.Material.Metal)
		box(m, tc * CFrame.new(0, H + 23.2, 0), V(2, 0.4, 0.4), GOLD, Enum.Material.Metal)
		if s > 0 then
			-- clock face on the right tower
			local clock = tc * CFrame.new(0, H - 4, -5.1)
			K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.3, 5.2, 5.2), CFrame = clock * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(60, 50, 40), CanCollide = false })
			K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.3, 4.5, 4.5), CFrame = clock * CFrame.new(0, 0, -0.1) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(250, 245, 230), CanCollide = false })
			box(m, clock * CFrame.new(0, 0.8, -0.3), V(0.25, 1.8, 0.1), Color3.fromRGB(30, 30, 30), nil, { CanCollide = false })
			box(m, clock * CFrame.new(0.55, 0, -0.32) * CFrame.Angles(0, 0, math.rad(90)), V(0.25, 1.2, 0.1), Color3.fromRGB(30, 30, 30), nil, { CanCollide = false })
		end
	end

	-- interior: pews facing the altar (NPCs and players can sit)
	local toAltar = -cf.LookVector
	for row = 0, 6 do
		local z = 9 + row * 4.5
		for _, s in { -1, 1 } do
			local p = (cf * CFrame.new(s * 8.6, 0.4, z)).Position
			local seatCF = CFrame.lookAt(p + V(0, 1.6, 0), p + V(0, 1.6, 0) + toAltar)
			local seat = box(m, seatCF, V(10.6, 0.35, 1.5), Color3.fromRGB(120, 75, 45), Enum.Material.Wood, { Name = "Pew" })
			seat:SetAttribute("FaceFront", true)
			seat:AddTag("Bench")
			box(m, seatCF * CFrame.new(0, 1.2, 0.75), V(10.6, 2.4, 0.3), Color3.fromRGB(110, 68, 40), Enum.Material.Wood)
			for _, x in { -5.2, 5.2 } do
				box(m, seatCF * CFrame.new(x, -0.4, 0.1), V(0.3, 2.4, 1.7), WOOD_DARK, Enum.Material.Wood)
			end
		end
	end
	-- chandeliers
	for _, z in { 13, 25, 37 } do
		local top = cf * CFrame.new(0, H - 1, z)
		K.cyl(m, top.Position, (top * CFrame.new(0, -5, 0)).Position, 0.15, { Color = GOLD, Material = Enum.Material.Metal, CanCollide = false })
		cylY(m, (top * CFrame.new(0, -5.2, 0)).Position, 4.6, 0.3, GOLD, Enum.Material.Metal, { CanCollide = false })
		for i = 0, 5 do
			local ang = math.rad(i * 60)
			local cp = top * CFrame.new(math.cos(ang) * 2.1, -4.6, math.sin(ang) * 2.1)
			box(m, cp, V(0.25, 0.8, 0.25), C.White, nil, { CanCollide = false })
			box(m, cp * CFrame.new(0, 0.55, 0), V(0.2, 0.3, 0.2), Color3.fromRGB(255, 210, 120), Enum.Material.Neon, { CanCollide = false })
		end
		local core = box(m, top * CFrame.new(0, -5.6, 0), V(0.6, 0.6, 0.6), GOLD, Enum.Material.Metal, { CanCollide = false })
		local light = Instance.new("PointLight")
		light.Range = 24
		light.Brightness = 1.1
		light.Color = Color3.fromRGB(255, 220, 170)
		light.Parent = core
	end
	-- sanctuary: raised floor, altar, retablo with crucifix, tabernacle, ambo, saints, flowers
	local sy = 1
	box(m, cf * CFrame.new(0, 0.7, L - 7), V(Wn, 0.6, 14), Color3.fromRGB(225, 210, 190), Enum.Material.Marble, { Name = "Sanctuary" })
	box(m, cf * CFrame.new(0, 0.55, L - 14.6), V(Wn - 6, 0.3, 1.2), Color3.fromRGB(225, 210, 190), Enum.Material.Marble)
	box(m, cf * CFrame.new(0, sy + 1.5, L - 8), V(8, 3, 3), Color3.fromRGB(245, 242, 235), Enum.Material.Marble, { Name = "Altar" })
	box(m, cf * CFrame.new(0, sy + 3.1, L - 8), V(8.6, 0.2, 3.4), C.White, Enum.Material.Fabric)
	box(m, cf * CFrame.new(0, sy + 1.9, L - 9.56), V(4.4, 2, 0.1), GOLD, Enum.Material.Fabric, { CanCollide = false })
	box(m, cf * CFrame.new(0, sy + 1.9, L - 9.6), V(0.4, 1.4, 0.05), Color3.fromRGB(180, 30, 40), nil, { CanCollide = false })
	for _, x in { -3.2, -2.2, 2.2, 3.2 } do
		cylY(m, (cf * CFrame.new(x, sy + 3.8, L - 7.6)).Position, 0.3, 1.2, C.White)
		box(m, cf * CFrame.new(x, sy + 4.55, L - 7.6), V(0.18, 0.35, 0.18), Color3.fromRGB(255, 200, 90), Enum.Material.Neon, { CanCollide = false })
	end
	box(m, cf * CFrame.new(0, sy + 10, L - 0.4), V(15, 18, 0.5), Color3.fromRGB(200, 160, 75), Enum.Material.Metal, { Name = "Retablo" })
	box(m, cf * CFrame.new(0, sy + 10, L - 0.7), V(11, 15, 0.2), Color3.fromRGB(120, 30, 40), Enum.Material.Fabric, { CanCollide = false })
	for _, x in { -6.2, 6.2 } do
		K.cyl(m, (cf * CFrame.new(x, sy, L - 1.2)).Position, (cf * CFrame.new(x, sy + 18, L - 1.2)).Position, 1.2, { Color = GOLD, Material = Enum.Material.Metal })
	end
	box(m, cf * CFrame.new(0, sy + 19.4, L - 0.6), V(16, 1, 1), GOLD, Enum.Material.Metal)
	box(m, cf * CFrame.new(0, sy + 10.5, L - 1), V(0.9, 11, 0.5), WOOD_DARK, Enum.Material.Wood)
	box(m, cf * CFrame.new(0, sy + 13.5, L - 1), V(6, 0.9, 0.5), WOOD_DARK, Enum.Material.Wood)
	box(m, cf * CFrame.new(0, sy + 12, L - 1.35), V(0.7, 2.8, 0.25), Color3.fromRGB(225, 190, 160), nil, { CanCollide = false })
	box(m, cf * CFrame.new(0, sy + 13.5, L - 1.35), V(4.6, 0.45, 0.25), Color3.fromRGB(225, 190, 160), nil, { CanCollide = false })
	ball(m, (cf * CFrame.new(0, sy + 14.3, L - 1.35)).Position, 0.75, Color3.fromRGB(225, 190, 160))
	box(m, cf * CFrame.new(0, sy + 9.6, L - 1.4), V(1.2, 0.7, 0.3), Color3.fromRGB(240, 240, 240), nil, { CanCollide = false })
	box(m, cf * CFrame.new(0, sy + 1.4, L - 3), V(2.4, 2.8, 1.6), GOLD, Enum.Material.Metal, { Name = "Tabernacle" })
	box(m, cf * CFrame.new(-10, sy + 1.8, L - 12), V(1.6, 3.6, 1.2), Color3.fromRGB(120, 75, 45), Enum.Material.Wood, { Name = "Ambo" })
	box(m, cf * CFrame.new(-10, sy + 3.75, L - 12.2) * CFrame.Angles(math.rad(-20), 0, 0), V(2.2, 0.25, 1.6), Color3.fromRGB(120, 75, 45), Enum.Material.Wood)
	statue(m, cf * CFrame.new(-12.4, sy, L - 4), Color3.fromRGB(245, 245, 250), Color3.fromRGB(80, 130, 210))
	statue(m, cf * CFrame.new(12.4, sy, L - 4), Color3.fromRGB(150, 100, 60))
	for _, x in { -6, 6 } do
		cylY(m, (cf * CFrame.new(x, sy + 0.7, L - 6)).Position, 1, 1.4, STONE_TRIM, Enum.Material.Marble)
		for i = 0, 4 do
			ball(m, (cf * CFrame.new(x + math.cos(i * 1.26) * 0.5, sy + 1.8 + (i % 2) * 0.3, L - 6 + math.sin(i * 1.26) * 0.5)).Position, 0.7, ({ Color3.fromRGB(240, 240, 240), Color3.fromRGB(250, 200, 60), Color3.fromRGB(230, 80, 110) })[i % 3 + 1])
		end
	end
	m.Parent = parent
	return m
end

-- Park bench with a slatted back and cast-iron ends (seat tagged Bench: 2 seats for NPCs and players).
function City.parkBench(parent, p: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(p, p + (facing * V(1, 0, 1)).Unit)
	local seat = box(parent, cf * CFrame.new(0, 1.6, 0), V(7, 0.35, 1.7), C.Wood, Enum.Material.WoodPlanks, { Name = "Bench" })
	seat:SetAttribute("FaceFront", true)
	seat:AddTag("Bench")
	box(parent, cf * CFrame.new(0, 2.85, 0.85) * CFrame.Angles(math.rad(12), 0, 0), V(7, 1.5, 0.25), C.Wood, Enum.Material.WoodPlanks)
	local iron = Color3.fromRGB(45, 50, 55)
	for _, x in { -3.3, 3.3 } do
		box(parent, cf * CFrame.new(x, 1, 0.1), V(0.3, 2, 1.8), iron, Enum.Material.Metal)
		box(parent, cf * CFrame.new(x, 2.35, -0.1), V(0.35, 0.25, 1.5), iron, Enum.Material.Metal)
	end
	local sk = streetKit()
	if sk then
		sk.convertBench(seat)
	end
	return seat
end

-- Three-tier fountain with a crown jet, cascades from the bowls and spouts around the pool.
function City.grandFountain(parent, c: Vector3)
	local m = Instance.new("Model")
	m.Name = "GrandFountain"
	local white = Color3.fromRGB(228, 222, 210)
	local function water(pos, d, h)
		return cylY(m, pos, d, h, Color3.fromRGB(80, 165, 215), Enum.Material.SmoothPlastic, { Transparency = 0.25, CanCollide = false })
	end
	cylY(m, c + V(0, 0.9, 0), 28, 1.8, white, Enum.Material.Marble, { Name = "Basin" })
	cylY(m, c + V(0, 1.85, 0), 28.4, 0.1, Color3.fromRGB(200, 190, 175), Enum.Material.Marble)
	water(c + V(0, 1.95, 0), 25.6, 0.12)
	K.cyl(m, c + V(0, 1.8, 0), c + V(0, 6.6, 0), 3.2, { Color = white, Material = Enum.Material.Marble })
	cylY(m, c + V(0, 6.9, 0), 12.4, 0.9, white, Enum.Material.Marble)
	water(c + V(0, 7.38, 0), 11.2, 0.1)
	K.cyl(m, c + V(0, 7.3, 0), c + V(0, 10.6, 0), 1.9, { Color = white, Material = Enum.Material.Marble })
	cylY(m, c + V(0, 10.9, 0), 6.6, 0.6, white, Enum.Material.Marble)
	water(c + V(0, 11.22, 0), 5.8, 0.08)
	K.cyl(m, c + V(0, 11.2, 0), c + V(0, 13, 0), 1, { Color = white, Material = Enum.Material.Marble })
	ball(m, c + V(0, 13.5, 0), 1.4, GOLD, Enum.Material.Metal)
	local function emitter(cframe: CFrame, rate: number, speed: NumberRange, spread: number, size: number, life: number)
		local p = box(m, cframe, V(0.4, 0.4, 0.4), C.White, nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "Spray" })
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(Color3.fromRGB(205, 235, 255))
		pe.Transparency = NumberSequence.new(0.15, 0.6)
		pe.Size = NumberSequence.new(size, size * 0.3)
		pe.Lifetime = NumberRange.new(life * 0.8, life)
		pe.Rate = rate
		pe.Speed = speed
		pe.SpreadAngle = Vector2.new(spread, spread)
		pe.Acceleration = V(0, -28, 0)
		pe.EmissionDirection = Enum.NormalId.Front
		pe.Parent = p
	end
	emitter(CFrame.lookAt(c + V(0, 14.2, 0), c + V(0, 20, 0)), 45, NumberRange.new(11, 14), 10, 0.55, 1.2)
	for i = 0, 5 do
		local a = math.rad(i * 60)
		local dir = V(math.cos(a), 0, math.sin(a))
		local p1 = c + dir * 6 + V(0, 7.2, 0)
		emitter(CFrame.lookAt(p1, p1 + dir), 14, NumberRange.new(1.5, 2.5), 25, 0.45, 0.8)
	end
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		local dir = V(math.cos(a), 0, math.sin(a))
		local p2 = c + dir * 3.2 + V(0, 11.1, 0)
		emitter(CFrame.lookAt(p2, p2 + dir), 10, NumberRange.new(1, 2), 25, 0.35, 0.6)
	end
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local dir = V(math.cos(a), 0, math.sin(a))
		local p3 = c + dir * 12.4 + V(0, 2.2, 0)
		box(m, CFrame.lookAt(p3, p3 - dir), V(0.6, 0.6, 1), white, Enum.Material.Marble, { CanCollide = false })
		emitter(CFrame.lookAt(p3, p3 - dir * 1 + V(0, 1.3, 0)), 12, NumberRange.new(7, 9), 4, 0.35, 0.9)
	end
	local glow = box(m, CFrame.new(c + V(0, 2.4, 0)), V(0.5, 0.5, 0.5), C.White, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	local light = Instance.new("PointLight")
	light.Range = 22
	light.Brightness = 0.7
	light.Color = Color3.fromRGB(170, 215, 255)
	light.Parent = glow
	m.Parent = parent
	return m
end

-- Gazebo (kiosko): round raised floor, eight columns, tiered roof, benches inside. `entry` = direction
-- of the main opening (there's another one opposite).
function City.gazebo(parent, c: Vector3, entry: Vector3)
	local a0 = math.atan2(entry.Z, entry.X) - math.rad(22.5)
	local m = Instance.new("Model")
	m.Name = "Kiosko"
	cylY(m, c + V(0, 0.4, 0), 22, 0.8, STONE_DARK, Enum.Material.Concrete)
	cylY(m, c + V(0, 1, 0), 20, 0.4, Color3.fromRGB(236, 228, 214), Enum.Material.Marble, { Name = "Floor" })
	local roof = Color3.fromRGB(60, 140, 120)
	for i = 0, 7 do
		local a = a0 + math.rad(i * 45)
		local p = c + V(math.cos(a) * 9, 0, math.sin(a) * 9)
		K.cyl(m, p + V(0, 1.2, 0), p + V(0, 10, 0), 0.9, { Color = C.White, Material = Enum.Material.Marble })
		if i % 4 ~= 0 then
			-- railing between this column and the next (two openings for the paths)
			local b = c + V(math.cos(a + math.rad(45)) * 9, 0, math.sin(a + math.rad(45)) * 9)
			local mid = (p + b) / 2
			box(m, CFrame.lookAt(mid + V(0, 3.4, 0), b + V(0, 3.4, 0)), V(0.3, 0.3, (b - p).Magnitude), C.White, nil, { Name = "Rail" })
			box(m, CFrame.lookAt(mid + V(0, 1.9, 0), b + V(0, 1.9, 0)), V(0.2, 1.4, (b - p).Magnitude), C.White, nil, { Transparency = 0.6, Name = "Rail" })
		end
	end
	cylY(m, c + V(0, 10.3, 0), 20, 0.6, C.White, Enum.Material.Marble)
	for i, d in { 24, 19, 14, 9, 4.5 } do
		cylY(m, c + V(0, 10.6 + i * 0.75, 0), d, 0.75, roof:Lerp(Color3.new(1, 1, 1), (i - 1) * 0.05), Enum.Material.Slate)
	end
	K.cyl(m, c + V(0, 14.5, 0), c + V(0, 16.5, 0), 0.4, { Color = GOLD, Material = Enum.Material.Metal })
	ball(m, c + V(0, 16.8, 0), 0.9, GOLD, Enum.Material.Metal)
	local lamp = box(m, CFrame.new(c + V(0, 9.2, 0)), V(1.2, 1, 1.2), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { CanCollide = false })
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 0.8
	light.Color = Color3.fromRGB(255, 225, 170)
	light.Parent = lamp
	for _, deg in { 90, 270 } do
		local a = a0 + math.rad(deg + 22.5)
		local dir = V(math.cos(a), 0, math.sin(a))
		City.parkBench(m, c + dir * 6.2 + V(0, 1.2, 0), -dir)
	end
	m.Parent = parent
	return m
end

-- Playground: sand pad, swings, slide and a see-saw (`c` = centre, `look` = the side facing the path).
function City.playground(parent, c: Vector3, rng)
	local m = Instance.new("Model")
	m.Name = "Palaruan"
	local cf = CFrame.new(c)
	box(m, cf * CFrame.new(0, 0.12, 0), V(32, 0.24, 26), Color3.fromRGB(225, 200, 150), Enum.Material.Sand, { Name = "Playground" })
	local red, yellow, blue, steel = Color3.fromRGB(220, 60, 50), Color3.fromRGB(250, 200, 50), Color3.fromRGB(50, 120, 210), Color3.fromRGB(150, 155, 160)
	-- swings
	local sw = cf * CFrame.new(-8, 0, -5)
	for _, x in { -5, 5 } do
		for _, z in { -2.5, 2.5 } do
			K.cyl(m, (sw * CFrame.new(x, 0, z)).Position, (sw * CFrame.new(x, 9, 0)).Position, 0.5, { Color = blue, Material = Enum.Material.Metal })
		end
	end
	K.cyl(m, (sw * CFrame.new(-5.4, 9, 0)).Position, (sw * CFrame.new(5.4, 9, 0)).Position, 0.6, { Color = red, Material = Enum.Material.Metal })
	for _, x in { -2.2, 2.2 } do
		for _, dx in { -0.7, 0.7 } do
			K.cyl(m, (sw * CFrame.new(x + dx, 9, 0)).Position, (sw * CFrame.new(x + dx, 2.6, 0)).Position, 0.08, { Color = steel, Material = Enum.Material.Metal, CanCollide = false })
		end
		box(m, sw * CFrame.new(x, 2.5, 0), V(1.8, 0.25, 0.9), yellow, nil, { CanCollide = false })
	end
	-- slide: platform, ladder, chute
	local sl = cf * CFrame.new(8, 0, -3)
	for _, px in { -1.4, 1.4 } do
		for _, pz in { -1.4, 1.4 } do
			K.cyl(m, (sl * CFrame.new(px, 0, pz)).Position, (sl * CFrame.new(px, 6.5, pz)).Position, 0.35, { Color = yellow, Material = Enum.Material.Metal })
		end
	end
	box(m, sl * CFrame.new(0, 5, 0), V(3.4, 0.4, 3.4), blue)
	box(m, sl * CFrame.new(0, 6.6, 0), V(3.6, 0.3, 3.6), red)
	for i = 0, 5 do
		box(m, sl * CFrame.new(0, 0.6 + i * 0.8, 2.6 + i * 0.05), V(2.4, 0.2, 0.5), yellow, Enum.Material.Metal)
	end
	for _, x in { -1.3, 1.3 } do
		box(m, sl * CFrame.new(x, 2.6, 2.7), V(0.25, 5.4, 0.25), yellow, Enum.Material.Metal)
	end
	local len = math.sqrt(4.6 * 4.6 + 8.5 * 8.5)
	local chute = sl * CFrame.new(0, 0.6 + 4.6 / 2, -1.7 - 8.5 / 2) * CFrame.Angles(-math.atan2(4.6, 8.5), 0, 0)
	box(m, chute, V(2.2, 0.25, len), red, Enum.Material.SmoothPlastic, { Name = "Slide" })
	for _, x in { -1.2, 1.2 } do
		box(m, chute * CFrame.new(x, 0.4, 0), V(0.2, 0.7, len), red)
	end
	-- see-saw
	local ss = cf * CFrame.new(0, 0, 7)
	box(m, ss * CFrame.new(0, 0.6, 0), V(0.8, 1.2, 1), steel, Enum.Material.Metal)
	box(m, ss * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(12)), V(11, 0.3, 1), blue)
	for _, x in { -4.5, 4.5 } do
		box(m, ss * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(12)) * CFrame.new(x, 0.6, 0), V(0.2, 1, 0.8), yellow, nil, { CanCollide = false })
	end
	-- benches for the parents along the long sides
	City.parkBench(m, c + V(-6, 0.24, 15.5), V(0, 0, -1))
	City.parkBench(m, c + V(6, 0.24, -15.5), V(0, 0, 1))
	m.Parent = parent
	return m
end

-- Painted statue of Rene Clert Baterbonia, the people's MVP, after the memorial statue: tall and slim,
-- short black hair, looking up, blue PILIPINAS #2 jersey and shorts with red and white trim, long white
-- socks and white sneakers, a basketball held at the hip. `fig` = point between the feet, facing out
-- (LookVector); `u` = scale (1 = player size).
function City.reneStatue(m, fig: CFrame, u: number)
	local SKIN = Color3.fromRGB(178, 126, 92)
	local BLUE = Color3.fromRGB(26, 70, 190)
	local RED = Color3.fromRGB(206, 32, 46)
	local WHITE = Color3.fromRGB(246, 246, 244)
	local HAIR = Color3.fromRGB(24, 20, 18)
	local DARK = Color3.fromRGB(40, 28, 24)
	local plastic = Enum.Material.SmoothPlastic
	local function at(x, y, z)
		return fig * CFrame.new(x * u, y * u, z * u)
	end
	local function P(x, y, z)
		return at(x, y, z).Position
	end
	local function limb(a, b, d, color)
		return K.cyl(m, a, b, d * u, { Color = color, Material = plastic })
	end
	local function blob(cf, sx, sy, sz, color)
		local p = box(m, cf, V(sx, sy, sz) * u, color, plastic, { CanCollide = false })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end
	local function flat(cf, sx, sy, sz, color, material)
		return box(m, cf, V(sx, sy, sz) * u, color, material or plastic, { CanCollide = false })
	end
	-- legs: sneakers, long socks, knees, thighs
	for _, s in { -1, 1 } do
		flat(at(s * 0.33, 0.05, -0.1), 0.58, 0.1, 1.16, Color3.fromRGB(200, 200, 200))
		flat(at(s * 0.33, 0.26, 0.05), 0.55, 0.38, 0.8, WHITE)
		blob(at(s * 0.33, 0.25, -0.42), 0.55, 0.42, 0.5, WHITE)
		flat(at(s * 0.33, 0.3, -0.25), 0.2, 0.12, 0.5, Color3.fromRGB(120, 120, 125))
		limb(P(s * 0.33, 0.4, 0.05), P(s * 0.33, 1.75, 0.02), 0.42, WHITE)
		limb(P(s * 0.33, 1.7, 0.02), P(s * 0.34, 2.4, 0), 0.44, SKIN)
		blob(at(s * 0.34, 2.4, -0.02), 0.46, 0.5, 0.48, SKIN)
		limb(P(s * 0.34, 2.4, 0), P(s * 0.36, 3.1, 0), 0.5, SKIN)
		-- shorts legs with a white hem and red/white side stripes
		limb(P(s * 0.37, 2.55, 0), P(s * 0.37, 3.25, 0), 0.76, BLUE)
		limb(P(s * 0.37, 2.53, 0), P(s * 0.37, 2.62, 0), 0.78, WHITE)
		flat(at(s * 0.745, 2.95, 0), 0.03, 0.75, 0.22, RED)
		flat(at(s * 0.74, 2.95, 0.15), 0.03, 0.75, 0.08, WHITE)
	end
	flat(at(0, 3.2, 0), 1.48, 0.5, 0.8, BLUE)
	-- jersey: body, chest, red V-neck, white and red armhole trim
	local torso = flat(at(0, 4.05, 0), 1.3, 1.5, 0.7, BLUE)
	torso.Name = "Jersey"
	for _, s in { -1, 1 } do
		flat(at(s * 0.09, 4.72, -0.36) * CFrame.Angles(0, 0, math.rad(s * 30)), 0.08, 0.2, 0.03, RED)
		flat(at(s * 0.66, 4.42, 0), 0.06, 0.62, 0.64, WHITE)
		flat(at(s * 0.69, 4.42, 0), 0.03, 0.66, 0.68, RED)
	end
	-- flag patch (statue's left chest) and federation crest (right chest)
	local flag = at(-0.36, 4.7, -0.365)
	flat(flag * CFrame.new(0, 0.03 * u, 0), 0.2, 0.06, 0.02, Color3.fromRGB(0, 56, 168))
	flat(flag * CFrame.new(0, -0.03 * u, 0), 0.2, 0.06, 0.02, Color3.fromRGB(206, 17, 38))
	flat(flag * CFrame.new(-0.08 * u, 0, -0.005 * u), 0.05, 0.12, 0.02, WHITE)
	blob(at(0.36, 4.7, -0.36), 0.14, 0.14, 0.04, Color3.fromRGB(230, 190, 80))
	local function jerseyText(face: Enum.NormalId, top: string, number: string)
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 1
		for _, row in { { top, 0.2, 0.17 }, { number, 0.38, 0.28 } } do
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(0.08, row[2])
			l.Size = UDim2.fromScale(0.84, row[3])
			l.Text = row[1]
			l.TextScaled = true
			l.Font = Enum.Font.GothamBlack
			l.TextColor3 = WHITE
			local stroke = Instance.new("UIStroke")
			stroke.Color = RED
			stroke.Thickness = 2
			stroke.Parent = l
			l.Parent = gui
		end
		gui.Parent = torso
	end
	jerseyText(Enum.NormalId.Front, "PILIPINAS", "2")
	jerseyText(Enum.NormalId.Back, "BATERBONIA", "2")
	-- neck and head, tilted up and turned to his left
	limb(P(0, 4.75, 0), P(0, 5.12, 0), 0.42, SKIN)
	local head = at(0, 5.1, 0) * CFrame.Angles(0, math.rad(15), 0) * CFrame.Angles(math.rad(11), 0, 0) * CFrame.new(0, 0.45 * u, 0)
	local function H(x, y, z)
		return head * CFrame.new(x * u, y * u, z * u)
	end
	blob(head, 0.78, 0.98, 0.86, SKIN)
	blob(H(0, -0.25, -0.08), 0.66, 0.5, 0.7, SKIN)
	for _, s in { -1, 1 } do
		blob(H(s * 0.39, 0, 0.03), 0.12, 0.26, 0.2, SKIN)
		flat(H(s * 0.17, 0.04, -0.39), 0.14, 0.06, 0.04, DARK)
		flat(H(s * 0.17, 0.15, -0.395) * CFrame.Angles(0, 0, math.rad(-s * 6)), 0.2, 0.045, 0.04, HAIR)
	end
	flat(H(0, -0.08, -0.43), 0.12, 0.2, 0.1, SKIN)
	flat(H(0, -0.29, -0.405), 0.18, 0.08, 0.04, Color3.fromRGB(110, 45, 40))
	-- short black hair: cap, back, and a fringe swept up at the front
	blob(H(0, 0.17, 0.04), 0.84, 0.74, 0.92, HAIR)
	blob(H(0, 0.02, 0.17), 0.8, 0.74, 0.62, HAIR)
	for _, x in { -0.2, 0, 0.2 } do
		blob(H(x * 1.1, 0.3, -0.3) * CFrame.Angles(math.rad(-12), 0, 0), 0.34, 0.2, 0.3, HAIR)
	end
	-- arms: both hands on the ball at his left hip
	local ballAt = at(-0.35, 3.45, -0.55)
	for _, arm in {
		{ P(-0.86, 4.62, 0), P(-0.97, 3.95, 0.12), P(-0.86, 3.5, -0.52) },
		{ P(0.86, 4.62, 0), P(0.82, 3.85, -0.12), P(0.1, 3.35, -0.75) },
	} do
		blob(CFrame.new(arm[1]), 0.5, 0.5, 0.5, SKIN)
		limb(arm[1], arm[2], 0.4, SKIN)
		blob(CFrame.new(arm[2]), 0.38, 0.38, 0.38, SKIN)
		limb(arm[2], arm[3], 0.36, SKIN)
		blob(CFrame.lookAt(arm[3], ballAt.Position), 0.3, 0.4, 0.42, SKIN)
	end
	-- basketball with black seams
	local ball = K.part(m, { Shape = Enum.PartType.Ball, Size = Vector3.one * u, CFrame = ballAt, Color = Color3.fromRGB(196, 100, 48), Material = Enum.Material.Fabric, CanCollide = false })
	ball.Name = "Basketball"
	for _, r in { CFrame.Angles(0, 0, 0), CFrame.Angles(0, math.rad(90), 0), CFrame.Angles(0, 0, math.rad(90)) } do
		K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.03, 1.02, 1.02) * u, CFrame = ballAt * r, Color = Color3.fromRGB(30, 25, 22), CanCollide = false })
	end
end

-- Hero's memorial for Rene Clert Baterbonia: grass, stone steps, a dark granite pedestal with his name
-- plaque, his painted statue, flowers and candles. A `PayRespect` marker in front lets players pay
-- their respects (Memorials service: coins and Honor, with a cooldown).
function City.monument(parent, c: Vector3, facing: Vector3, rng)
	local m = Instance.new("Model")
	m.Name = "Bantayog"
	local cf = CFrame.lookAt(c, c + facing)
	local granite = Color3.fromRGB(46, 46, 52)
	cylY(m, c + V(0, 0.15, 0), 24, 0.3, Color3.fromRGB(95, 150, 70), Enum.Material.Grass, { Name = "ParkGrass" })
	stone(m, cf * CFrame.new(0, 0.5, 0), V(10, 1, 10), STONE_DARK)
	stone(m, cf * CFrame.new(0, 1.5, 0), V(7.5, 1, 7.5), STONE)
	box(m, cf * CFrame.new(0, 3.2, 0), V(4.6, 2.4, 4.6), granite, Enum.Material.Granite, { Name = "Pedestal" })
	box(m, cf * CFrame.new(0, 4.55, 0), V(5, 0.3, 5), Color3.fromRGB(30, 30, 34), Enum.Material.Granite)
	B.sign(m, cf * CFrame.new(0, 3.2, -2.32), 4.3, 1.9, "RENE CLERT BATERBONIA", Color3.fromRGB(26, 26, 30), Color3.fromRGB(240, 200, 110), { sub = "Pilipinas #2 \u{2022} Our MVP \u{2022} Salamat, Idol!", stroke = false })
	City.reneStatue(m, cf * CFrame.new(0, 4.7, 0), 1.55)
	-- flowers and candles on the front step
	local petals = { Color3.fromRGB(240, 240, 240), Color3.fromRGB(230, 60, 80), Color3.fromRGB(250, 200, 60), Color3.fromRGB(200, 90, 200) }
	for i, x in { -3.2, -2.55, -1.9, 1.9, 2.55, 3.2 } do
		local p = (cf * CFrame.new(x, 2, -3 + (i % 2) * 0.4)).Position
		if i % 3 == 1 then
			cylY(m, p + V(0, 0.35, 0), 0.35, 0.7, Color3.fromRGB(250, 245, 230))
			box(m, CFrame.new(p + V(0, 0.82, 0)), V(0.15, 0.25, 0.15), Color3.fromRGB(255, 190, 80), Enum.Material.Neon, { CanCollide = false })
		else
			K.cyl(m, p, p + V(0, 0.8, 0), 0.08, { Color = Color3.fromRGB(60, 120, 50), CanCollide = false })
			for k = 0, 2 do
				ball(m, p + V(math.cos(k * 2.1) * 0.22, 0.85 + k * 0.08, math.sin(k * 2.1) * 0.22), 0.4, petals[(i + k) % #petals + 1])
			end
		end
	end
	local glow = box(m, cf * CFrame.new(0, 3, -6), V(0.4, 0.4, 0.4), C.White, nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "StatueLight" })
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Back
	light.Angle = 50
	light.Range = 18
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 230, 190)
	light.Parent = glow
	-- where players pay their respects (the prompt is added by the server)
	local spot = box(m, cf * CFrame.new(0, 3, -4.4), V(3, 2, 1), C.White, nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "RespectSpot" })
	spot:SetAttribute("HeroName", "Rene Clert Baterbonia")
	spot:SetAttribute("ShortName", "Rene")
	spot:AddTag("PayRespect")
	-- shrubs around, leaving the paths in front and behind open
	local look = cf.LookVector
	for i = 0, 11 do
		local a = math.rad(i * 30)
		local dir = V(math.cos(a), 0, math.sin(a))
		if math.abs(dir:Dot(look)) < 0.8 then
			K.bush(m, c + dir * 9.5 + V(0, 0.3, 0), rng)
		end
	end
	m.Parent = parent
	return m
end

local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local ab = (b - a) * V(1, 0, 1)
	local ap = (p - a) * V(1, 0, 1)
	local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (ap - ab * t).Magnitude
end

-- The Plaza as the town's main park (x/z -180..180): lawn everywhere, a grand fountain in the middle of a
-- round paved plaza ringed by benches, brick walkways to the four sides and the corners, the parish
-- church at the south end, a gazebo (NW), a playground and the sari-sari store (NE), the heroes'
-- monument (SW), picnic tables by the food court (SE), benches and lamps along every walkway, trees.
-- Keeps the begging zone, safe zone, poso, trash cans, the food court, the restroom and the district sign.
function City.plaza()
	local rng = Random.new(3796)
	local district = workspace.Map.Districts.Plaza
	local old = oldMapFolder("Plaza")
	local prev = district:FindFirstChild("New")
	if prev then
		prev:Destroy()
	end
	local decor = workspace.Map.Decor
	if not district:GetAttribute("PlazaCut") then
		local keep = { Ground = true, Zone = true, DistrictSign = true, SignPost = true, TrashCan = true, PlazaSafeZone = true, Poso = true, BeggingZone = true, New = true }
		for _, c in district:GetChildren() do
			if not keep[c.Name] then
				c.Parent = old
			end
		end
		for _, f in { decor.PlazaTrees, decor.PlazaLamps } do
			for _, c in f:GetChildren() do
				c.Parent = old
			end
		end
		local function inside(c)
			local pos = if c:IsA("BasePart") then c.Position elseif c:IsA("Model") then c:GetPivot().Position else nil
			return pos and math.abs(pos.X) < 172 and math.abs(pos.Z) < 172
		end
		for _, g in decor.Flat:GetChildren() do
			if inside(g) and g.Name ~= "FoodCourtFloor" then
				g.Parent = old
			end
		end
		for _, g in decor.Chairs:GetChildren() do
			if inside(g) then
				g.Parent = old
			end
		end
		City.untag(old)
		district:SetAttribute("PlazaCut", true)
	end
	-- brick paving like the old walkways
	local ref = old:FindFirstChild("Walkway")
	local paveColor = if ref then ref.Color else Color3.fromRGB(190, 120, 90)
	local paveMat = if ref then ref.Material else Enum.Material.Brick
	local paveVariant = if ref then ref.MaterialVariant else ""

	local root = Instance.new("Model")
	root.Name = "New"
	root.Parent = district
	local ground = Instance.new("Model")
	ground.Name = "Grounds"
	ground.Parent = root
	local bld = Instance.new("Model")
	bld.Name = "Buildings"
	bld.Parent = root
	local deco = Instance.new("Model")
	deco.Name = "ParkDecor"
	deco.Parent = root

	box(ground, CFrame.new(0, 0.05, 0), V(344, 0.1, 344), Color3.fromRGB(100, 160, 72), Enum.Material.Grass, { Name = "ParkGrass" })
	local paths = {}
	local function path(a: Vector3, b: Vector3, w: number, top: number)
		local mid = (a + b) / 2
		box(ground, CFrame.lookAt(V(mid.X, top / 2, mid.Z), V(b.X, top / 2, b.Z)), V(w, top, (b - a).Magnitude), paveColor, paveMat, { Name = "PlazaPaving", MaterialVariant = paveVariant })
		table.insert(paths, { a = a, b = b, w = w })
	end
	local C0 = V(0, 0, 15)
	-- central plaza with a contrasting ring, the fountain in the middle
	cylY(ground, C0 + V(0, 0.17, 0), 84, 0.34, paveColor, paveMat, { Name = "PlazaPaving", MaterialVariant = paveVariant })
	cylY(ground, C0 + V(0, 0.18, 0), 62, 0.36, Color3.fromRGB(215, 200, 175), Enum.Material.Pavement, { Name = "PlazaPaving" })
	cylY(ground, C0 + V(0, 0.19, 0), 58, 0.38, paveColor, paveMat, { Name = "PlazaPaving", MaterialVariant = paveVariant })
	City.grandFountain(bld, C0 + V(0, 0.38, 0))
	for i = 0, 7 do
		local a = math.rad(22.5 + i * 45)
		local dir = V(math.cos(a), 0, math.sin(a))
		City.parkBench(deco, C0 + dir * 21 + V(0, 0.38, 0), -dir)
		local planter = C0 + dir * 27.5
		cylY(deco, planter + V(0, 0.9, 0), 5, 1.2, STONE_TRIM, Enum.Material.Concrete)
		K.bush(deco, planter + V(0, 1.4, 0), rng)
		K.lamp(deco, C0 + dir * 37 + V(0, 0.34, 0), -dir, 24)
	end
	-- walkways: the four axes (10 wide), diagonals (6 wide), the church patio
	path(V(0, 0, 56), V(0, 0, 172), 10, 0.3)
	path(V(0, 0, -26), V(0, 0, -89), 10, 0.3)
	path(V(-41, 0, 15), V(-172, 0, 15), 10, 0.3)
	path(V(41, 0, 15), V(172, 0, 15), 10, 0.3)
	path(V(140, 0, 10), V(140, 0, -8), 6, 0.28)
	path(V(137, 0, -8), V(148, 0, -8), 6, 0.28)
	box(ground, CFrame.new(0, 0.16, -100.2), V(64, 0.32, 24.4), paveColor, paveMat, { Name = "PlazaPaving", MaterialVariant = paveVariant })
	table.insert(paths, { a = V(-32, 0, -100), b = V(32, 0, -100), w = 24 })
	local nwA, nwB = V(-28, 0, 43), V(-160, 0, 160)
	local nwU = (nwB - nwA).Unit
	local gazeboAt = nwA + nwU * 88
	path(nwA, nwA + nwU * 77, 6, 0.28)
	path(nwA + nwU * 99, nwA + nwU * 152, 6, 0.28)
	local swA, swB = V(-28, 0, -13), V(-150, 0, -140)
	local swU = (swB - swA).Unit
	local monumentAt = swA + swU * 80
	path(swA, swA + swU * 67, 6, 0.28)
	path(swA + swU * 93, swA + swU * 160, 6, 0.28)
	local storeAt = V(128, 0, 128)
	local storeLook = (V(0, 0, 15) - storeAt).Unit
	path(V(28, 0, 43), storeAt + storeLook * 11, 6, 0.28)
	path(V(28, 0, -13), V(66, 0, -40), 6, 0.28)

	-- church at the south end, facing the fountain
	City.parishChurch(bld, CFrame.lookAt(V(0, 0, -114), V(0, 0, 0)), rng)
	City.gazebo(bld, gazeboAt, -nwU)
	City.playground(bld, V(105, 0, 60), rng)
	City.monument(bld, monumentAt, (C0 - monumentAt) * V(1, 0, 1), rng)
	Shops.build(bld, "SariSari", CFrame.lookAt(storeAt, storeAt + storeLook), {
		W = 20, D = 20, wall = C.Butter, title = "SARI-SARI STORE", sub = "Pagpag • Pandesal • Biskwit", signBg = Color3.fromRGB(30, 120, 200),
		interior = "store", shopId = "SariSari", awning = { Color3.fromRGB(30, 120, 200), C.White },
	}, rng)
	for _, p in { V(32, 0.1, -55), V(50, 0.1, -72), V(24, 0.1, -80) } do
		K.roundTable(deco, p, Color3.fromRGB(240, 240, 235), ({ C.RoofRed, C.Sky, C.Butter })[rng:NextInteger(1, 3)])
		for _, s in { -1, 1 } do
			K.chair(deco, p + V(s * 2.6, 0, 0), V(-s, 0, 0), C.Mint)
		end
	end

	-- benches and lamps along the walkways (benches face the walk), palms along the north walk
	local function sideItems(a: Vector3, b: Vector3, every: number, startAt: number, skip: ((Vector3) -> boolean)?)
		local u = (b - a).Unit
		local n = V(-u.Z, 0, u.X)
		local len = (b - a).Magnitude
		local t = startAt
		local i = 0
		while t < len - 6 do
			for _, s in { -1, 1 } do
				local p = a + u * t + n * s * 7.5
				if not (skip and skip(p)) then
					if i % 2 == 0 then
						City.parkBench(deco, p + V(0, 0.1, 0), -n * s)
					else
						K.lamp(deco, p + V(0, 0.1, 0), -n * s, 24)
					end
				end
			end
			t += every / 2
			i += 1
		end
	end
	sideItems(V(0, 0, 56), V(0, 0, 172), 24, 14)
	sideItems(V(0, 0, -26), V(0, 0, -89), 30, 12)
	sideItems(V(-41, 0, 15), V(-172, 0, 15), 24, 14)
	sideItems(V(41, 0, 15), V(172, 0, 15), 24, 14, function(p)
		return p.X > 132 and p.Z < 15
	end)
	for z = 66, 162, 24 do
		for _, s in { -1, 1 } do
			K.palm(deco, V(s * 12, 0.1, z), rng:NextNumber(15, 19), rng)
		end
	end

	-- trees and shrubs on the lawns, clear of walkways and features
	local avoid = {
		{ C0, 50 }, { gazeboAt, 17 }, { monumentAt, 15 }, { storeAt, 20 }, { V(60, 0, 60), 6 },
		{ V(-150, 0, -150), 6 }, { V(150, 0, -150), 6 }, { V(-150, 0, 150), 6 }, { V(0, 0, 170), 8 },
		{ V(32, 0, -55), 7 }, { V(50, 0, -72), 7 }, { V(24, 0, -80), 7 },
	}
	local rects = {
		{ -34, 34, -172, -86 }, -- church
		{ 60, 156, -130, -34 }, -- food court
		{ 136, 170, -20, 6 }, -- restroom
		{ 86, 124, 42, 80 }, -- playground
	}
	local function clear(p: Vector3): boolean
		if math.abs(p.X) > 164 or math.abs(p.Z) > 164 then
			return false
		end
		for _, c in avoid do
			if ((p - c[1]) * V(1, 0, 1)).Magnitude < c[2] then
				return false
			end
		end
		for _, r in rects do
			if p.X > r[1] and p.X < r[2] and p.Z > r[3] and p.Z < r[4] then
				return false
			end
		end
		for _, s in paths do
			if segmentDistance(p, s.a, s.b) < s.w / 2 + 6 then
				return false
			end
		end
		return true
	end
	for x = -160, 160, 17 do
		for z = -160, 160, 17 do
			local p = V(x + rng:NextNumber(-6, 6), 0.1, z + rng:NextNumber(-6, 6))
			if clear(p) then
				local roll = rng:NextNumber()
				if roll < 0.45 then
					K.roundTree(deco, p, rng:NextNumber(0.9, 1.25), rng)
				elseif roll < 0.6 then
					K.palm(deco, p, rng:NextNumber(14, 20), rng)
				elseif roll < 0.8 then
					K.bush(deco, p, rng)
				end
			end
		end
	end
	return root
end

------------------------------------------------------------------ Terminal (jeepneys, tricycles, buses)

local CHROME = Color3.fromRGB(205, 210, 215)
local TIRE = Color3.fromRGB(35, 35, 38)

local function wheel(m, cf, width, d)
	K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(width, d, d), CFrame = cf, Color = TIRE, Material = Enum.Material.SmoothPlastic })
	K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(width + 0.06, d * 0.5, d * 0.5), CFrame = cf, Color = CHROME, Material = Enum.Material.Metal, CanCollide = false })
end

local function textPanel(m, cf, size, color, faces, text, textColor, font)
	local p = box(m, cf, size, color, nil, { CanCollide = false })
	for _, face in faces do
		K.label(p, face, text, textColor, font or Enum.Font.FredokaOne)
	end
	return p
end

-- Jeepney: long chrome-nosed hood with horse ornaments, open-window passenger body with painted
-- stripes, roof rack, route board, rear entrance with a step ("God bless our trip"). `cf` = ground
-- centre, LookVector = front. colors = { body, stripe1, stripe2 }.
function City.jeepney(parent, cf: CFrame, colors, route: string, name: string)
	local m = Instance.new("Model")
	m.Name = "Jeepney"
	local body, s1, s2 = colors[1], colors[2], colors[3]
	local dark = Color3.fromRGB(45, 45, 50)
	local function at(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	for _, z in { -6.4, 6.6 } do
		for _, s in { -1, 1 } do
			wheel(m, at(s * 3, 1.5, z), 1.1, 3)
		end
	end
	box(m, at(0, 2.2, 0), V(5.8, 0.6, 19.6), dark, Enum.Material.Metal)
	-- hood, grille, bumper, lights, ornaments
	box(m, at(0, 3.7, -7.4), V(5.2, 2.4, 5), body)
	box(m, at(0, 4.95, -7.4), V(5.3, 0.15, 5.1), CHROME, Enum.Material.Metal)
	box(m, at(0, 3.5, -9.95), V(4.4, 2, 0.2), CHROME, Enum.Material.Metal, { Name = "Grille" })
	for i = -3, 3 do
		box(m, at(i * 0.55, 3.5, -10.08), V(0.12, 1.8, 0.1), Color3.fromRGB(90, 95, 100), Enum.Material.Metal, { CanCollide = false })
	end
	box(m, at(0, 2.4, -10.2), V(6.4, 0.7, 0.5), CHROME, Enum.Material.Metal)
	for _, s in { -1, 1 } do
		K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.2, 1, 1), CFrame = at(s * 2.2, 4.1, -10.02) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(255, 250, 215), Material = Enum.Material.Neon, CanCollide = false })
		-- chrome horses on the hood
		local h = at(s * 1.3, 5.6, -9.2)
		box(m, h, V(0.25, 0.7, 1), CHROME, Enum.Material.Metal, { CanCollide = false })
		box(m, h * CFrame.new(0, 0.5, -0.5) * CFrame.Angles(math.rad(-35), 0, 0), V(0.22, 0.8, 0.3), CHROME, Enum.Material.Metal, { CanCollide = false })
		box(m, h * CFrame.new(0, -0.55, 0.3), V(0.2, 0.5, 0.2), CHROME, Enum.Material.Metal, { CanCollide = false })
		-- side mirrors
		box(m, at(s * 3.5, 5.6, -4.6), V(0.5, 0.1, 0.1), dark, nil, { CanCollide = false })
		box(m, at(s * 3.8, 5.8, -4.6), V(0.15, 0.8, 0.6), CHROME, Enum.Material.Metal, { CanCollide = false })
	end
	-- cab and passenger body
	box(m, at(0, 6.1, -4.85), V(5.6, 2.4, 0.12), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.35, CanCollide = false })
	box(m, at(0, 2.6, 2.4), V(6, 0.3, 14.8), Color3.fromRGB(110, 110, 115), Enum.Material.DiamondPlate, { Name = "Floor" })
	for _, s in { -1, 1 } do
		local face = if s > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		box(m, at(s * 3.1, 3.9, 2.4), V(0.3, 2.6, 14.8), body)
		box(m, at(s * 3.13, 4.6, 2.4), V(0.3, 0.45, 14.8), s1, nil, { CanCollide = false })
		box(m, at(s * 3.13, 3.4, 2.4), V(0.3, 0.3, 14.8), s2, nil, { CanCollide = false })
		for k = 0, 6 do
			box(m, at(s * 3.1, 6.1, -4.7 + k * 2.4), V(0.25, 2.2, 0.25), CHROME, Enum.Material.Metal, { CanCollide = false })
		end
		textPanel(m, at(s * 3.1, 7.65, 2.4), V(0.3, 0.9, 14.8), s1, { face }, name, Color3.new(1, 1, 1))
		-- inside: long benches facing each other
		box(m, at(s * 2.2, 3.55, 3.4), V(1.3, 0.4, 11.6), Color3.fromRGB(150, 40, 40), Enum.Material.Fabric)
		box(m, at(s * 2.82, 4.5, 3.4), V(0.25, 1.4, 11.6), Color3.fromRGB(150, 40, 40), Enum.Material.Fabric, { CanCollide = false })
		-- rear corner panels, mud flaps
		box(m, at(s * 2.45, 5.1, 9.75), V(1.6, 5.1, 0.3), body)
		box(m, at(s * 3, 1.3, 8.6), V(1, 1.4, 0.12), dark, nil, { CanCollide = false })
	end
	box(m, at(0, 2.7, -3.4), V(5.4, 1.4, 1.2), dark, nil, { Name = "Dashboard" })
	box(m, at(-1.4, 3.6, -1.8), V(2, 0.4, 1.6), Color3.fromRGB(150, 40, 40), Enum.Material.Fabric)
	box(m, at(0, 7.55, 9.75), V(6.2, 0.9, 0.3), body)
	textPanel(m, at(0, 7.55, 9.92), V(5.4, 0.7, 0.05), s1, { Enum.NormalId.Back }, "GOD BLESS OUR TRIP", Color3.new(1, 1, 1))
	textPanel(m, at(0, 3.3, 9.92), V(2.6, 0.6, 0.05), Color3.fromRGB(250, 250, 250), { Enum.NormalId.Back }, route, Color3.fromRGB(30, 30, 30), Enum.Font.GothamBold)
	box(m, at(0, 2.05, 10.5), V(3.2, 0.25, 1.2), CHROME, Enum.Material.DiamondPlate, { Name = "Step" })
	for _, s in { -1, 1 } do
		K.cyl(m, at(s * 1.6, 2.8, 9.9).Position, at(s * 1.6, 7, 9.9).Position, 0.15, { Color = CHROME, Material = Enum.Material.Metal, CanCollide = false })
	end
	-- roof, rack and the route board
	box(m, at(0, 8.25, 2.2), V(6.6, 0.4, 15.6), Color3.fromRGB(235, 235, 238), Enum.Material.Metal, { Name = "Roof" })
	for _, s in { -1, 1 } do
		box(m, at(s * 3, 8.75, 2.2), V(0.15, 0.15, 14), CHROME, Enum.Material.Metal, { CanCollide = false })
	end
	textPanel(m, at(0, 9.3, -5.2), V(5.8, 1.4, 0.3), Color3.fromRGB(250, 250, 245), { Enum.NormalId.Front }, route, Color3.fromRGB(200, 30, 40), Enum.Font.GothamBlack)
	K.cyl(m, at(2.6, 8.4, -5.6).Position, at(2.9, 11.6, -5.6).Position, 0.08, { Color = CHROME, Material = Enum.Material.Metal, CanCollide = false })
	m.Parent = parent
	return m
end

-- Tricycle: motorcycle with a covered sidecar (TODA number on the side). `cf` = ground centre, front.
function City.tricycle(parent, cf: CFrame, color: Color3, number: number)
	local m = Instance.new("Model")
	m.Name = "Tricycle"
	local function at(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	local dark = Color3.fromRGB(40, 40, 45)
	-- motorcycle on the left
	wheel(m, at(-1.4, 1, -2.4), 0.5, 2)
	wheel(m, at(-1.4, 1, 1.8), 0.5, 2)
	box(m, at(-1.4, 1.9, -0.3), V(0.8, 1, 3.4), color)
	box(m, at(-1.4, 2.6, -1.1), V(0.9, 0.7, 1.2), color, Enum.Material.Metal)
	box(m, at(-1.4, 2.7, 0.6), V(0.9, 0.35, 1.8), dark, Enum.Material.Fabric)
	K.cyl(m, at(-1.4, 1.2, -2.4).Position, at(-1.4, 3.4, -2.1).Position, 0.2, { Color = CHROME, Material = Enum.Material.Metal })
	box(m, at(-1.4, 3.5, -2.1), V(1.8, 0.15, 0.15), CHROME, Enum.Material.Metal)
	box(m, at(-1.4, 3.1, -2.45), V(0.6, 0.5, 0.2), Color3.fromRGB(255, 250, 215), Enum.Material.Neon, { CanCollide = false })
	-- sidecar on the right
	wheel(m, at(2.7, 0.8, 0.4), 0.4, 1.6)
	box(m, at(1.2, 1.3, 0), V(2.8, 0.4, 4.2), dark)
	box(m, at(1.2, 2.6, -2.05), V(2.8, 2.4, 0.3), color)
	box(m, at(2.55, 2.4, 0), V(0.3, 2, 4.2), color)
	box(m, at(1.2, 2.4, 2.05), V(2.8, 2, 0.3), color)
	textPanel(m, at(2.72, 2.4, 0), V(0.05, 1, 2.6), color, { Enum.NormalId.Right }, `TODA {number}`, Color3.new(1, 1, 1))
	box(m, at(1.2, 1.9, 0.8), V(2.2, 0.5, 1.6), Color3.fromRGB(150, 40, 40), Enum.Material.Fabric)
	box(m, at(1.2, 2.9, 1.7), V(2.2, 1.6, 0.3), Color3.fromRGB(150, 40, 40), Enum.Material.Fabric, { CanCollide = false })
	for _, x in { -0.1, 2.5 } do
		for _, z in { -2, 2 } do
			box(m, at(x, 4.2, z), V(0.15, 2.6, 0.15), CHROME, Enum.Material.Metal, { CanCollide = false })
		end
	end
	box(m, at(1.2, 5.55, 0), V(3.4, 0.25, 4.8), color, Enum.Material.Metal, { Name = "Roof" })
	box(m, at(1.2, 5.75, -2.3), V(3.2, 0.6, 0.15), Color3.new(1, 1, 1), nil, { CanCollide = false })
	box(m, at(1.2, 4.6, -2.05), V(2.4, 1.6, 0.1), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.4, CanCollide = false })
	m.Parent = parent
	return m
end

-- Provincial bus: long body, tinted window band, destination sign, company name on the sides.
function City.bus(parent, cf: CFrame, color: Color3, destination: string)
	local m = Instance.new("Model")
	m.Name = "Bus"
	local function at(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	for _, z in { -11, 9, 12.4 } do
		for _, s in { -1, 1 } do
			wheel(m, at(s * 3.8, 1.6, z), 1.2, 3.2)
		end
	end
	box(m, at(0, 5.3, 0), V(8, 7.4, 34), Color3.fromRGB(245, 245, 245), nil, { Name = "Body" })
	box(m, at(0, 2.3, 0), V(8.06, 1.2, 34.06), color, nil, { CanCollide = false })
	box(m, at(0, 3.3, 0), V(8.06, 0.4, 34.06), color:Lerp(Color3.new(1, 1, 1), 0.4), nil, { CanCollide = false })
	box(m, at(0, 6.4, 1), V(8.08, 2.6, 30), Color3.fromRGB(40, 55, 70), Enum.Material.SmoothPlastic, { Transparency = 0.1, CanCollide = false, Name = "Windows" })
	box(m, at(0, 6.2, -17.03), V(7.4, 3.8, 0.1), Color3.fromRGB(60, 80, 95), Enum.Material.SmoothPlastic, { Transparency = 0.15, CanCollide = false })
	textPanel(m, at(0, 8.5, -17.05), V(6.4, 0.9, 0.1), Color3.fromRGB(20, 20, 20), { Enum.NormalId.Front }, destination, Color3.fromRGB(255, 170, 40), Enum.Font.Arcade)
	for _, s in { -1, 1 } do
		local face = if s > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		textPanel(m, at(s * 4.05, 4.1, 2), V(0.1, 1.1, 18), Color3.fromRGB(245, 245, 245), { face }, "MALIGAYA BUS LINES", color)
		K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.2, 1, 1), CFrame = at(s * 3, 2.6, -17.05) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(255, 250, 215), Material = Enum.Material.Neon, CanCollide = false })
	end
	box(m, at(4.06, 4.2, -13.5), V(0.1, 6, 2.6), Color3.fromRGB(60, 80, 95), Enum.Material.SmoothPlastic, { Transparency = 0.2, CanCollide = false, Name = "Door" })
	box(m, at(0, 9.3, 4), V(5, 0.7, 7), Color3.fromRGB(220, 220, 225), Enum.Material.Metal, { Name = "AirCon" })
	box(m, at(0, 2.4, -17.2), V(8.2, 0.9, 0.5), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
	m.Parent = parent
	return m
end

-- x 220..600, z 220..600 (map corner; the Main Avenue avenue runs straight in at z = 400).
-- Jeepney terminal: the avenue continues into a yard with a covered shed over the four JeepBay
-- markers, a passenger platform with benches and a dispatcher, jeepneys at the bays and queueing.
-- South of the platform a food row (carinderia, stalls, pasalubong, bakery) and dine-in tables;
-- a TODA tricycle stand by the entrance, provincial buses and a ticket office east, parking, a pocket
-- park and houses north. Keeps Ground/Zone/DistrictSign/SignPost, the JeepBay markers and the
-- public restroom at (400, 470).
function City.terminal()
	local rng = Random.new(1972)
	local district = workspace.Map.Districts.Terminal
	local old = oldMapFolder("Terminal")
	local prev = district:FindFirstChild("New")
	if prev then
		prev:Destroy()
	end
	if not district:GetAttribute("TerminalCut") then
		for _, c in district:GetChildren() do
			local keep = c.Name == "Ground" or c.Name == "Zone" or c.Name == "DistrictSign" or c.Name == "SignPost" or c.Name == "New" or c:HasTag("JeepBay")
			if not keep then
				c.Parent = old
			end
		end
		local decor = workspace.Map.Decor
		moveDecorIn(Vector2.new(229, 229), Vector2.new(597, 597), old, { decor.DistrictTrees, decor.Flat, decor.Chairs, decor.StreetLamps })
		-- the entrance cuts the west sidewalk (and anything planted on it)
		moveDecorIn(Vector2.new(216, 374), Vector2.new(229, 426), old, { decor.DistrictTrees, decor.Flat, decor.StreetLamps })
		for _, p in workspace.Map.Sidewalks:GetChildren() do
			if p:IsA("BasePart") and math.abs(p.Position.X - 224) < 1 and p.Position.Z > 300 and p.Size.Z > 300 then
				splitAlongZ(p, 376, 424)
			end
		end
		City.untag(old)
		district:SetAttribute("TerminalCut", true)
	end

	local root = Instance.new("Model")
	root.Name = "New"
	root.Parent = district
	local streets = Instance.new("Model")
	streets.Name = "Streets"
	streets.Parent = root
	local bld = Instance.new("Model")
	bld.Name = "Buildings"
	bld.Parent = root
	local deco = Instance.new("Model")
	deco.Name = "Decor"
	deco.Parent = root
	local PAVE = Color3.fromRGB(200, 192, 180)
	local YELLOW = Color3.fromRGB(240, 200, 50)

	-- ground: entrance road, yard, the walk in front of the food row, platform, paving patches
	B.road(streets, CFrame.new(260, 0, 400), 80, 44)
	box(streets, CFrame.new(420, 0.05, 408), V(240, 0.1, 104), B.C.Asphalt, Enum.Material.Asphalt, { Name = "Yard" })
	box(streets, CFrame.new(568, 0.05, 345), V(56, 0.1, 110), B.C.Asphalt, Enum.Material.Asphalt, { Name = "Yard" })
	box(streets, CFrame.new(420, 0.1, 351), V(248, 0.2, 18), PAVE, Enum.Material.Pavement, { Name = "PlazaPaving" })
	box(streets, CFrame.new(266, 0.1, 446), V(68, 0.2, 48), PAVE, Enum.Material.Pavement, { Name = "PlazaPaving" })
	box(streets, CFrame.new(400, 0.1, 470), V(44, 0.2, 24), PAVE, Enum.Material.Pavement, { Name = "PlazaPaving" })
	box(streets, CFrame.new(400, 0.3, 373), V(176, 0.6, 26), Color3.fromRGB(215, 210, 200), Enum.Material.Concrete, { Name = "Platform" })
	box(streets, CFrame.new(400, 0.33, 385.7), V(176, 0.66, 0.6), YELLOW, Enum.Material.Concrete, { Name = "Curb" })
	for _, x in { 320, 360, 400, 440, 480 } do
		box(streets, CFrame.new(x, 0.12, 400), V(0.4, 0.04, 24), Color3.fromRGB(245, 245, 245), nil, { CanCollide = false, Name = "BayLine" })
	end
	for i = 0, 8 do
		box(streets, CFrame.new(300 + i * 26, 0.12, 446), V(10, 0.04, 0.4), Color3.fromRGB(245, 245, 245), nil, { CanCollide = false, Name = "LaneDash" })
	end

	-- the jeepney shed: steel columns, corrugated gable roof, signs, route boards over the bays
	local shed = Instance.new("Model")
	shed.Name = "JeepneyShed"
	shed.Parent = bld
	local steel = Color3.fromRGB(40, 120, 90)
	for i = 0, 8 do
		local x = 312 + i * 22
		for _, z in { 356, 418 } do
			box(shed, CFrame.new(x, 6.3, z), V(0.9, 12.6, 0.9), steel, Enum.Material.Metal, { Name = "Column" })
		end
		box(shed, CFrame.new(x, 12.4, 387), V(0.6, 0.8, 62), steel, Enum.Material.Metal, { CanCollide = false })
	end
	for _, z in { 356, 418 } do
		box(shed, CFrame.new(400, 12.4, z), V(178, 0.8, 0.6), steel, Enum.Material.Metal, { CanCollide = false })
	end
	local a = math.atan2(4, 33)
	local slope = 33 / math.cos(a) + 1.5
	box(shed, CFrame.new(400, 14.9, 370.5) * CFrame.Angles(-a, 0, 0), V(184, 0.4, slope), Color3.fromRGB(190, 70, 50), Enum.Material.Metal, { Name = "Roof", MaterialVariant = "CorrugatedRoof" })
	box(shed, CFrame.new(400, 14.9, 403.5) * CFrame.Angles(a, 0, 0), V(184, 0.4, slope), Color3.fromRGB(190, 70, 50), Enum.Material.Metal, { Name = "Roof", MaterialVariant = "CorrugatedRoof" })
	for _, x in { 334, 400, 466 } do
		B.ceilingLight(shed, V(x, 12, 372), 26)
	end
	B.sign(shed, CFrame.lookAt(V(400, 14.6, 354.4), V(400, 14.6, 340)), 40, 4, "TERMINAL NG MALIGAYA", Color3.fromRGB(30, 110, 80), C.White, { sub = "Jeepney • Tricycle • Bus" })
	B.sign(shed, CFrame.lookAt(V(308.6, 14, 387), V(290, 14, 387)), 26, 4, "JEEPNEY TERMINAL", Color3.fromRGB(200, 40, 50), C.White, { sub = "Sakayan dito →" })
	local ROUTES = {
		{ "BAYAN – PALENGKE", Color3.fromRGB(200, 40, 50) },
		{ "CENTRO – SIMBAHAN", Color3.fromRGB(40, 90, 190) },
		{ "PIER – ILOG", Color3.fromRGB(30, 140, 90) },
		{ "BAGONG NAYON", Color3.fromRGB(220, 130, 30) },
	}
	local JEEP_COLORS = {
		{ Color3.fromRGB(235, 235, 240), Color3.fromRGB(200, 40, 50), Color3.fromRGB(40, 90, 190) },
		{ Color3.fromRGB(250, 210, 60), Color3.fromRGB(200, 40, 50), Color3.fromRGB(30, 140, 90) },
		{ Color3.fromRGB(130, 200, 240), Color3.fromRGB(240, 190, 40), Color3.fromRGB(200, 40, 50) },
		{ Color3.fromRGB(220, 80, 160), Color3.fromRGB(250, 220, 70), Color3.fromRGB(40, 90, 190) },
		{ Color3.fromRGB(120, 210, 140), Color3.fromRGB(250, 250, 250), Color3.fromRGB(220, 60, 40) },
	}
	local NAMES = { "MALIGAYA EXPRESS", "KUYA JUN", "BIYAHENG LANGIT", "LOLA NENA", "SWERTE KING" }
	local fleet = Instance.new("Model")
	fleet.Name = "Jeepneys"
	fleet.Parent = bld
	for i, x in { 340, 380, 420, 460 } do
		local r = ROUTES[i]
		B.sign(shed, CFrame.lookAt(V(x, 10.6, 387.5), V(x, 10.6, 370)), 9, 1.8, r[1], r[2], C.White, { sub = `Bay {i}` })
		K.cyl(shed, V(x - 3.5, 11.5, 387.5), V(x - 3.5, 12.4, 387.5), 0.1, { Color = steel, CanCollide = false })
		K.cyl(shed, V(x + 3.5, 11.5, 387.5), V(x + 3.5, 12.4, 387.5), 0.1, { Color = steel, CanCollide = false })
		City.jeepney(fleet, CFrame.lookAt(V(x, 0.1, 400), V(x, 0.1, 420)), JEEP_COLORS[i], r[1], NAMES[i])
	end
	for i, x in { 352, 396, 440 } do
		City.jeepney(fleet, CFrame.lookAt(V(x, 0.1, 438), V(x - 20, 0.1, 438)), JEEP_COLORS[(i + 2) % #JEEP_COLORS + 1], ROUTES[(i % 4) + 1][1], NAMES[(i + 3) % #NAMES + 1])
	end
	City.jeepney(fleet, CFrame.lookAt(V(268, 0.1, 390), V(300, 0.1, 390)), JEEP_COLORS[5], ROUTES[1][1], NAMES[5])

	-- platform: benches facing the bays, dispatcher booth, trash bins
	for _, x in { 340, 380, 420, 460 } do
		for _, dx in { -6, 6 } do
			City.parkBench(deco, V(x + dx, 0.6, 377), N)
			City.parkBench(deco, V(x + dx, 0.6, 366), N)
		end
	end
	local booth = CFrame.lookAt(V(318, 0.6, 373), V(330, 0.6, 373))
	box(bld, booth * CFrame.new(0, 2, 2.2), V(5, 4, 0.4), C.Butter)
	box(bld, booth * CFrame.new(0, 2, -2.2), V(5, 4, 0.4), C.Butter)
	box(bld, booth * CFrame.new(2.3, 1, 0), V(0.4, 2, 4), C.Butter)
	box(bld, booth * CFrame.new(2.3, 3.2, 0), V(0.3, 1.6, 4), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.5, CanCollide = false })
	box(bld, booth * CFrame.new(0, 4.2, 0), V(6, 0.4, 5.6), C.RoofRed, Enum.Material.Metal)
	B.sign(bld, booth * CFrame.new(2.6, 5.2, 0) * CFrame.Angles(0, math.rad(-90), 0), 4.6, 1.2, "DISPATCHER", Color3.fromRGB(30, 110, 80), C.White, { stroke = false })

	-- food row facing the platform, dine-in tables east of it
	local sh = function(name, spec) return City.shop(bld, rng, name, spec) end
	local st = function(name, spec) return City.stall(bld, rng, name, spec) end
	local house = function(spec) return City.house(bld, rng, spec) end
	City.row(V(300, 0, 342), E, N, {
		sh("KainanTerminal", { W = 26, D = 22, wall = C.Butter, roof = "gable", roofColor = C.RoofRed, title = "KAINAN SA TERMINAL", sub = "Ulam • Silog • Lugaw • Kape", signBg = Color3.fromRGB(200, 60, 40), interior = "eatery", bukasPinto = true, shopId = "Carinderia", menu = { title = "ULAM NGAYON", lines = { "Ulam + Kanin ₱50", "Silog ₱60", "Lugaw ₱30" } }, awning = { Color3.fromRGB(200, 60, 40), C.Butter }, gap = 0 }),
		st("BalutStall", { title = "BALUT", sub = "Balut • Penoy • Chicharon", kind = "fishball", W = 11, wall = C.Salmon, gap = 3 }),
		st("MaisStall", { title = "MAIS", sub = "Nilagang Mais • Kamote", kind = "turon", W = 11, wall = C.Butter, gap = 2 }),
		st("SiomaiStall", { title = "SIOMAI", sub = "Siomai • Siopao • Gulaman", kind = "fishball", W = 11, wall = C.Mint, gap = 2 }),
		sh("Pasalubong", { W = 24, D = 20, wall = C.Cream, title = "PASALUBONG CENTER", sub = "Otap • Piaya • Dried Mangoes", signBg = Color3.fromRGB(160, 90, 40), interior = "store", bukasPinto = true, awning = { Color3.fromRGB(160, 90, 40), C.Cream }, gap = 3 }),
		st("BukoStall", { title = "BUKO JUICE", sub = "Buko • Sago't Gulaman", kind = "fruit", W = 11, wall = C.Sky, gap = 2 }),
		sh("Tinapayan", { W = 20, D = 20, wall = C.Salmon, title = "TINAPAYAN", sub = "Pandesal • Ensaymada • Monay", signBg = Color3.fromRGB(180, 110, 50), interior = "bakery", bukasPinto = true, awning = { Color3.fromRGB(180, 110, 50), C.White }, gap = 3 }),
	})
	for i, p in { V(470, 0.2, 322), V(486, 0.2, 334), V(502, 0.2, 322), V(518, 0.2, 334), V(470, 0.2, 304), V(502, 0.2, 304) } do
		Shops.chairsAround(deco, CFrame.new(), p, ({ C.Sky, C.Mint, C.Salmon })[i % 3 + 1], "meal")
	end
	box(streets, CFrame.new(494, 0.1, 321), V(60, 0.2, 40), PAVE, Enum.Material.Pavement, { Name = "PlazaPaving" })
	for _, x in { 462, 494, 526 } do
		local p = V(x, 0.2, 313)
		K.cyl(deco, p, p + V(0, 8, 0), 0.3, { Color = steel })
	end
	K.bunting(deco, V(462, 8, 313), V(494, 8, 313), 1.2)
	K.bunting(deco, V(494, 8, 313), V(526, 8, 313), 1.2)

	-- south row facing the Palengke road
	City.row(V(256, 0, 228), E, S, {
		house({ W = 18, D = 16, gap = 0 }),
		sh("Vulcanizing", { W = 20, D = 18, wall = C.Concrete, title = "VULCANIZING", sub = "Gulong • Hangin • Vulcanize", signBg = Color3.fromRGB(30, 30, 35), signFg = Color3.fromRGB(255, 210, 60), interior = "repair", bukasPinto = true, awning = false, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		st("TahoStall", { title = "TAHO", sub = "Taho • Sago • Arnibal", kind = "turon", W = 11, wall = C.Lilac, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		sh("LoadCenter", { W = 18, D = 18, wall = C.Sky, title = "LOAD • GCASH", sub = "Padala • Bills • Load", signBg = Color3.fromRGB(20, 90, 200), interior = "store", bukasPinto = true, awning = false, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
		house({ W = 18, D = 16 }),
	})
	-- west row facing the cross road, south of the entrance
	City.row(V(228, 0, 236), N, W, {
		house({ W = 18, D = 16, gap = 0 }),
		house({ W = 18, D = 16 }),
		sh("TerminalLodge", { W = 22, D = 20, floors = 3, wall = C.Mint, title = "TERMINAL LODGE", sub = "Aircon • Hot Shower • Overnight", signBg = Color3.fromRGB(40, 120, 110), interior = "store", bukasPinto = true, awning = false, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }),
		st("KwekStall", { title = "KWEK-KWEK", sub = "Kwek-Kwek • Tokneneng", kind = "fishball", W = 11, wall = C.Butter, gap = 3 }),
	})

	-- TODA stand north of the entrance: tricycles in a row, a waiting shed
	local TRIKE = { Color3.fromRGB(30, 90, 190), Color3.fromRGB(200, 40, 50), Color3.fromRGB(30, 140, 90), Color3.fromRGB(240, 180, 30) }
	for i = 0, 5 do
		City.tricycle(bld, CFrame.lookAt(V(244 + i * 7, 0.2, 436), V(244 + i * 7, 0.2, 420)), TRIKE[i % #TRIKE + 1], 17 + i)
	end
	local todaShed = CFrame.lookAt(V(268, 0.2, 462), V(268, 0.2, 440))
	box(bld, todaShed * CFrame.new(0, 4.5, 3), V(22, 9, 0.6), C.Sky)
	for _, x in { -10.5, 10.5 } do
		box(bld, todaShed * CFrame.new(x, 4.5, -2.5), V(0.5, 9, 0.5), C.Grille, Enum.Material.Metal)
	end
	box(bld, todaShed * CFrame.new(0, 9.2, 0) * CFrame.Angles(math.rad(-6), 0, 0), V(24, 0.3, 8), Color3.fromRGB(30, 90, 190), Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof" })
	B.sign(bld, todaShed * CFrame.new(0, 7.6, -3.1), 12, 1.8, "TODA TERMINAL", Color3.fromRGB(30, 90, 190), C.White, { sub = "Pila dito • ₱15 pasahe" })
	for _, x in { -6, 0, 6 } do
		City.bench(bld, (todaShed * CFrame.new(x, 0, 1.4)).Position, todaShed.LookVector)
	end

	-- provincial buses and the ticket office
	City.bus(bld, CFrame.lookAt(V(560, 0.1, 330), V(560, 0.1, 360)), Color3.fromRGB(200, 40, 50), "MAYNILA")
	City.bus(bld, CFrame.lookAt(V(584, 0.1, 336), V(584, 0.1, 366)), Color3.fromRGB(40, 90, 190), "PROBINSYA")
	for _, z in { 306, 320, 340 } do
		City.parkBench(deco, V(546, 0.1, z), E)
	end
	City.row(V(544, 0, 404), N, W, {
		sh("BusTickets", { W = 26, D = 22, wall = C.White, title = "MALIGAYA BUS LINES", sub = "Tickets • Maynila • Probinsya", signBg = Color3.fromRGB(200, 40, 50), interior = "bank", bukasPinto = true, awning = false, gap = 0 }),
	})

	-- north: parking, pocket park, restroom benches, houses along the map edge
	B.parking(bld, CFrame.lookAt(V(520, 0.1, 500), V(520, 0.1, 460)), 5, 1)
	City.pocketPark(bld, V(320, 0, 515), Vector2.new(70, 50), rng)
	for _, x in { 384, 416 } do
		City.parkBench(deco, V(x, 0.2, 478), S)
	end
	City.row(V(256, 0, 576), E, S, {
		house({ W = 18, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16, gap = 3 }),
		sh("SariSariTerminal", { W = 16, D = 16, wall = C.Butter, title = "SARI-SARI", sub = "Yelo • Softdrinks • Load", signBg = Color3.fromRGB(30, 120, 200), interior = "store", bukasPinto = true, awning = { Color3.fromRGB(30, 120, 200), C.White }, gap = 3 }),
		house({ W = 18, D = 16, gap = 3 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16, gap = 3 }),
		house({ W = 18, D = 16 }), house({ W = 18, D = 16, gap = 3 }), house({ W = 18, D = 16 }),
		house({ W = 18, D = 16, gap = 3 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16 }),
	})
	City.row(V(228, 0, 484), N, W, {
		house({ W = 18, D = 16, gap = 0 }), house({ W = 18, D = 16 }), house({ W = 18, D = 16, gap = 3 }), house({ W = 18, D = 16 }),
	})

	-- lawns with shade trees on the open ground between the rows (fixTrees nudges any that clip)
	local LAWN = Color3.fromRGB(100, 160, 72)
	local lawns = { { 258, 540, 256, 308 }, { 232, 596, 482, 556 } }
	box(streets, CFrame.new(399, 0.05, 282), V(282, 0.1, 52), LAWN, Enum.Material.Grass, { Name = "ParkGrass" })
	box(streets, CFrame.new(414, 0.05, 519), V(364, 0.1, 74), LAWN, Enum.Material.Grass, { Name = "ParkGrass" })
	local keepOut = {
		{ 486, 554, 474, 526 }, -- parking
		{ 283, 357, 488, 542 }, -- pocket park
		{ 376, 424, 456, 486 }, -- restroom
		{ 228, 248, 470, 560 }, -- west houses
	}
	for _, l in lawns do
		for x = l[1] + 8, l[2] - 8, 22 do
			for z = l[3] + 8, l[4] - 8, 22 do
				local p = V(x + rng:NextNumber(-5, 5), 0.1, z + rng:NextNumber(-5, 5))
				local free = true
				for _, r in keepOut do
					if p.X > r[1] and p.X < r[2] and p.Z > r[3] and p.Z < r[4] then
						free = false
					end
				end
				if free then
					local roll = rng:NextNumber()
					if roll < 0.5 then
						K.roundTree(deco, p, rng:NextNumber(0.85, 1.15), rng)
					elseif roll < 0.75 then
						K.palm(deco, p, rng:NextNumber(14, 19), rng)
					else
						K.bush(deco, p, rng)
					end
				end
			end
		end
	end

	-- trees and lamps inside the terminal grounds
	for _, p in { V(300, 0.2, 470), V(300, 0.2, 490), V(440, 0.2, 490), V(460, 0.2, 470), V(536, 0.2, 440), V(536, 0.2, 470), V(452, 0.2, 296), V(536, 0.2, 296), V(260, 0.2, 360), V(290, 0.2, 360) } do
		K.roundTree(deco, p, rng:NextNumber(0.85, 1.1), rng)
	end
	for _, p in { V(300, 0.2, 432), V(340, 0.2, 460), V(460, 0.2, 460), V(540, 0.2, 380), V(300, 0.2, 345), V(540, 0.2, 290) } do
		K.lamp(deco, p, (V(420, 0, 400) - p) * V(1, 0, 1), 26)
	end
	return root
end

------------------------------------------------------------------ West side (homes, river, bridge, dump)

local PLYWOOD = {
	Color3.fromRGB(196, 160, 110), Color3.fromRGB(120, 170, 200), Color3.fromRGB(165, 200, 150),
	Color3.fromRGB(230, 170, 160), Color3.fromRGB(235, 210, 130), Color3.fromRGB(205, 185, 230),
}
local TIN = { Color3.fromRGB(160, 95, 60), Color3.fromRGB(150, 160, 170), Color3.fromRGB(120, 140, 160), Color3.fromRGB(175, 110, 70) }
local TARP = { Color3.fromRGB(40, 110, 200), Color3.fromRGB(230, 120, 40), Color3.fromRGB(60, 160, 90), Color3.fromRGB(200, 50, 60) }
local BAMBOO = Color3.fromRGB(180, 160, 90)
local CLOTHES = { Color3.fromRGB(230, 60, 70), Color3.fromRGB(60, 120, 220), Color3.fromRGB(250, 220, 70), Color3.fromRGB(245, 245, 245), Color3.fromRGB(90, 190, 120), Color3.fromRGB(240, 140, 190) }

local function pick(rng, list)
	return list[rng:NextInteger(1, #list)]
end

local function tin(m, cf, size, color)
	return box(m, cf, size, color, Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof", CanCollide = false })
end

local function sphereMesh(part)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function laundry(m, a: Vector3, b: Vector3, h: number, rng)
	for _, p in { a, b } do
		K.cyl(m, p, p + V(0, h, 0), 0.3, { Color = BAMBOO, Material = Enum.Material.Wood })
	end
	K.cyl(m, a + V(0, h - 0.3, 0), b + V(0, h - 0.3, 0), 0.06, { Color = Color3.fromRGB(230, 230, 230), CanCollide = false })
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local t = 1.2
	while t < len - 1.2 do
		local w = rng:NextNumber(1, 1.8)
		local hh = rng:NextNumber(1.4, 2.4)
		local p = a + dir * (t + w / 2) + V(0, h - 0.3 - hh / 2, 0)
		box(m, CFrame.lookAt(p, p + V(-dir.Z, 0, dir.X)), V(w, hh, 0.06), pick(rng, CLOTHES), Enum.Material.Fabric, { CanCollide = false })
		t += w + rng:NextNumber(0.3, 1)
	end
end

local function waterDrum(m, p: Vector3, color: Color3)
	cylY(m, p + V(0, 1.6, 0), 2.4, 3.2, color, Enum.Material.Plastic)
	cylY(m, p + V(0, 3.25, 0), 2.5, 0.12, color:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Plastic, { CanCollide = false })
	box(m, CFrame.new(p + V(0.5, 3.45, 0)), V(1.4, 0.2, 0.3), Color3.fromRGB(230, 200, 60), Enum.Material.Plastic, { CanCollide = false })
end

local function tire(m, p: Vector3, d: number)
	cylY(m, p, d, 0.7, Color3.fromRGB(30, 30, 32), Enum.Material.Rubber, { CanCollide = false })
	cylY(m, p + V(0, 0.02, 0), d * 0.5, 0.72, Color3.fromRGB(55, 50, 45), Enum.Material.Rubber, { CanCollide = false })
end

-- Dresses a shack: plywood/tin patches, a shuttered window on each side, tires and rocks on the roof,
-- an antenna, a tarp awning over the door, a water drum, a monobloc chair, plants, a laundry line
-- and a warm bulb inside. `F` = floor centre at ground level, LookVector out of the front door;
-- halfW = half the width (local X), dFront / dBack = distance from the centre to the front / back wall,
-- H = wall height, roofY = top of the roof.
local function dressShack(m, F: CFrame, halfW: number, dFront: number, dBack: number, H: number, roofY: number, rng)
	local function at(x, y, z)
		return F * CFrame.new(x, y, -z) -- z > 0 = towards the front
	end
	-- patches on the side and back walls
	for _, s in { -1, 1 } do
		for _, half in { -1, 1 } do
			local w = rng:NextNumber(3, 5)
			local h = rng:NextNumber(3, H - 2)
			local room = (if half > 0 then dFront else dBack) - w / 2 - 0.6
			local z = half * rng:NextNumber(math.min(3.2, room), math.max(3.2, room))
			local y = rng:NextNumber(h / 2 + 0.4, H - h / 2 - 0.2)
			local cf = at(s * (halfW + 0.56), y, z)
			if rng:NextNumber() < 0.65 then
				tin(m, cf * CFrame.Angles(0, 0, math.rad(90)), V(h, 0.1, w), pick(rng, TIN))
			else
				box(m, cf, V(0.1, h, w), pick(rng, TARP), Enum.Material.Fabric, { CanCollide = false })
			end
		end
		-- window with a propped wooden shutter
		local wc = at(s * (halfW + 0.62), 6, 0)
		box(m, wc, V(0.12, 3, 3.4), Color3.fromRGB(90, 60, 40), Enum.Material.Wood, { CanCollide = false })
		box(m, wc * CFrame.new(s * 0.04, 0, 0), V(0.12, 2.4, 2.8), Color3.fromRGB(35, 30, 28), nil, { CanCollide = false })
		box(m, wc * CFrame.new(s * 0.9, 1.7, 0) * CFrame.Angles(0, 0, math.rad(s * 35)), V(0.15, 2.6, 3), pick(rng, PLYWOOD), Enum.Material.WoodPlanks, { CanCollide = false })
	end
	for _ = 1, 2 do
		local w = rng:NextNumber(4, 7)
		local h = rng:NextNumber(3, H - 2)
		tin(m, at(rng:NextNumber(-halfW + w / 2 + 0.5, halfW - w / 2 - 0.5), rng:NextNumber(h / 2 + 0.4, H - h / 2 - 0.2), -(dBack + 0.56)) * CFrame.Angles(math.rad(90), 0, 0), V(w, 0.1, h), pick(rng, TIN))
	end
	-- roof clutter: tires, rocks, a plank, an antenna on a bamboo pole
	for _ = 1, rng:NextInteger(2, 3) do
		tire(m, at(rng:NextNumber(-halfW + 2, halfW - 2), roofY + 0.4, rng:NextNumber(-dBack + 2, dFront - 2)).Position, rng:NextNumber(2, 2.6))
	end
	for _ = 1, rng:NextInteger(2, 4) do
		ball(m, at(rng:NextNumber(-halfW + 1.5, halfW - 1.5), roofY + 0.4, rng:NextNumber(-dBack + 1.5, dFront - 1.5)).Position, rng:NextNumber(0.8, 1.3), Color3.fromRGB(120, 115, 110), Enum.Material.Slate)
	end
	box(m, at(rng:NextNumber(-2, 2), roofY + 0.2, 0) * CFrame.Angles(0, math.rad(rng:NextNumber(-30, 30)), 0), V(0.8, 0.25, 7), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, { CanCollide = false })
	local ant = at(-halfW + 1, roofY, -dBack + 1).Position
	K.cyl(m, ant, ant + V(0, 7, 0), 0.25, { Color = BAMBOO, Material = Enum.Material.Wood, CanCollide = false })
	for i = 0, 2 do
		box(m, CFrame.new(ant + V(0, 5.6 + i * 0.6, 0)), V(2.6 - i * 0.6, 0.08, 0.08), Color3.fromRGB(170, 170, 175), Enum.Material.Metal, { CanCollide = false })
	end
	-- tarp awning over the door on bamboo poles
	box(m, at(0, H - 2.4, dFront + 2.3) * CFrame.Angles(math.rad(-12), 0, 0), V(9, 0.12, 4.8), pick(rng, TARP), Enum.Material.Fabric, { CanCollide = false, Name = "Awning" })
	for _, x in { -4.2, 4.2 } do
		local p = at(x, 0.3, dFront + 4.4).Position
		K.cyl(m, p, p + V(0, H - 2.8, 0), 0.3, { Color = BAMBOO, Material = Enum.Material.Wood })
	end
	-- outside: water drum, chair, plants, laundry
	waterDrum(m, at(halfW - 1.6, 0.3, dFront + 1.7).Position, pick(rng, { Color3.fromRGB(40, 90, 190), Color3.fromRGB(60, 140, 200) }))
	K.chair(m, at(-halfW + 1.8, 0.3, dFront + 2.2).Position, F.LookVector, pick(rng, { C.Sky, C.Mint, C.Salmon, Color3.fromRGB(240, 240, 235) }))
	B.plant(m, at(-halfW + 0.9, 0.3, dFront + 4.6).Position, rng)
	B.plant(m, at(halfW - 0.9, 0.3, dFront + 4.6).Position, rng)
	laundry(m, at(-halfW - 3, 0.3, dFront - 1).Position, at(-halfW - 3, 0.3, -dBack + 1).Position, 6.4, rng)
	-- a bulb inside
	local bulb = box(m, at(0, H - 1.4, 0), V(0.5, 0.6, 0.5), Color3.fromRGB(255, 230, 170), Enum.Material.Neon, { CanCollide = false, Name = "Bulb" })
	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 0.9
	light.Color = Color3.fromRGB(255, 210, 150)
	light.Parent = bulb
	K.cyl(m, bulb.Position, bulb.Position + V(0, 1.4, 0), 0.05, { Color = Color3.fromRGB(30, 30, 30), CanCollide = false })
end

City.dressShack, City.waterDrum, City.laundry, City.tire = dressShack, waterDrum, laundry, tire

-- Restyles a player home plot (HomePlot model) as a barong-barong without moving any tagged part
-- (door, shower, banig, alkansya, food shelf, spawn, safe zone): walls get painted plywood, the roof
-- becomes rusty corrugated tin, and a "Dressing" model adds the shack details around it.
function City.restyleHome(plot: Model, rng)
	local door, floor, back, right = plot:FindFirstChild("Door"), plot:FindFirstChild("Floor"), plot:FindFirstChild("Back"), plot:FindFirstChild("Right")
	if not (door and floor and back and right) then
		return false
	end
	local prev = plot:FindFirstChild("Dressing")
	if prev then
		prev:Destroy()
	end
	local c = floor.Position * V(1, 0, 1)
	local out = door.CFrame.LookVector * V(1, 0, 1)
	if (door.Position - floor.Position):Dot(out) < 0 then
		out = -out
	end
	out = out.Unit
	local F = CFrame.lookAt(c, c + out)
	local dFront = (door.Position - c):Dot(out)
	local dBack = -(back.Position - c):Dot(out)
	local halfW = math.abs((right.Position - c):Dot(F.RightVector))
	local H = right.Position.Y + right.Size.Y / 2
	local wall = pick(rng, PLYWOOD)
	for _, name in { "Right", "Left", "Back", "FrontL", "FrontR", "FrontTop" } do
		local p = plot:FindFirstChild(name)
		if p then
			p.Color = wall
			p.Material = Enum.Material.WoodPlanks
		end
	end
	door.Color = pick(rng, { Color3.fromRGB(60, 100, 160), Color3.fromRGB(150, 60, 50), Color3.fromRGB(60, 130, 90) })
	door.Material = Enum.Material.WoodPlanks
	local roof = plot:FindFirstChild("Roof")
	local roofY = H + 1
	if roof then
		roof.Color = pick(rng, TIN)
		roof.Material = Enum.Material.Metal
		roof.MaterialVariant = "CorrugatedRoof"
		roofY = roof.Position.Y + roof.Size.Y / 2
	end
	local m = Instance.new("Model")
	m.Name = "Dressing"
	dressShack(m, F, halfW, dFront, dBack, H, roofY, rng)
	-- a short dirt path from the door
	local pathStart = c + out * (dFront + 4.5)
	box(m, CFrame.lookAt(pathStart + out * 5 + V(0, 0.18, 0), pathStart + out * 10 + V(0, 0.18, 0)), V(4, 0.06, 10), Color3.fromRGB(150, 120, 85), Enum.Material.Ground, { Name = "PlazaPaving" })
	m.Parent = plot
	return true
end

-- A decorative shack (not a player home): floor, plywood walls with a curtained doorway, tin roof,
-- and the same dressing. `cf` = ground centre, LookVector = front.
function City.shack(parent, cf: CFrame, rng, W: number?, D: number?)
	local w, d, h = W or rng:NextInteger(12, 16), D or rng:NextInteger(10, 13), 9
	local m = Instance.new("Model")
	m.Name = "Shack"
	local wall = pick(rng, PLYWOOD)
	box(m, cf * CFrame.new(0, 0.25, 0), V(w, 0.5, d), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks)
	box(m, cf * CFrame.new(-w / 2 + 0.5, h / 2, 0), V(1, h, d), wall, Enum.Material.WoodPlanks)
	box(m, cf * CFrame.new(w / 2 - 0.5, h / 2, 0), V(1, h, d), wall, Enum.Material.WoodPlanks)
	box(m, cf * CFrame.new(0, h / 2, d / 2 - 0.5), V(w, h, 1), wall, Enum.Material.WoodPlanks)
	local side = (w - 4) / 2
	box(m, cf * CFrame.new(-w / 2 + side / 2, h / 2, -d / 2 + 0.5), V(side, h, 1), wall, Enum.Material.WoodPlanks)
	box(m, cf * CFrame.new(w / 2 - side / 2, h / 2, -d / 2 + 0.5), V(side, h, 1), wall, Enum.Material.WoodPlanks)
	box(m, cf * CFrame.new(0, h - 1, -d / 2 + 0.5), V(4, 2, 1), wall, Enum.Material.WoodPlanks)
	box(m, cf * CFrame.new(0, (h - 2) / 2, -d / 2 + 0.4), V(4, h - 2, 0.1), pick(rng, CLOTHES), Enum.Material.Fabric, { CanCollide = false, Transparency = 0.1, Name = "Curtain" })
	box(m, cf * CFrame.new(0, h + 0.6, 0) * CFrame.Angles(math.rad(4), 0, 0), V(w + 2, 0.4, d + 2), pick(rng, TIN), Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof", Name = "Roof" })
	dressShack(m, cf, w / 2 - 0.5, d / 2 - 0.5, d / 2 - 0.5, h, h + 0.8, rng)
	m.Parent = parent
	return m
end

-- Bangka: outrigger canoe (`cf` = water-level centre, LookVector = bow).
function City.bangka(parent, cf: CFrame, color: Color3)
	local m = Instance.new("Model")
	m.Name = "Bangka"
	box(m, cf * CFrame.new(0, 0.5, 0), V(2.4, 1.2, 9), color, Enum.Material.Wood)
	box(m, cf * CFrame.new(0, 1.12, 0), V(2.5, 0.2, 9.1), Color3.fromRGB(245, 245, 240), Enum.Material.Wood, { CanCollide = false })
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(0, 0.5, s * 5.6) * CFrame.Angles(0, if s < 0 then math.pi else 0, 0), V(2.4, 1.2, 2.2), color, Enum.Material.Wood, { ClassName = "WedgePart" })
	end
	for _, z in { -2.4, 2.4 } do
		K.cyl(m, (cf * CFrame.new(-5.5, 1.3, z)).Position, (cf * CFrame.new(5.5, 1.3, z)).Position, 0.25, { Color = BAMBOO, Material = Enum.Material.Wood, CanCollide = false })
	end
	for _, x in { -5.5, 5.5 } do
		K.cyl(m, (cf * CFrame.new(x, 0.4, -5)).Position, (cf * CFrame.new(x, 0.4, 5)).Position, 0.5, { Color = BAMBOO, Material = Enum.Material.Wood, CanCollide = false })
	end
	box(m, cf * CFrame.new(0, 0.9, 1), V(2, 0.2, 0.6), Color3.fromRGB(120, 85, 55), Enum.Material.Wood, { CanCollide = false })
	m.Parent = parent
	return m
end

-- Nipa kubo tambayan: raised bamboo floor, thatched gable roof, benches on both sides (cf = ground centre).
function City.kubo(parent, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Kubo"
	local thatch = Color3.fromRGB(190, 160, 95)
	for _, x in { -4.5, 4.5 } do
		for _, z in { -3.5, 3.5 } do
			K.cyl(m, (cf * CFrame.new(x, 0, z)).Position, (cf * CFrame.new(x, 8, z)).Position, 0.5, { Color = BAMBOO, Material = Enum.Material.Wood })
		end
	end
	box(m, cf * CFrame.new(0, 1.6, 0), V(10, 0.4, 8), BAMBOO, Enum.Material.WoodPlanks, { Name = "Floor" })
	box(m, cf * CFrame.new(0, 2.6, 3.9), V(10, 1.6, 0.2), BAMBOO, Enum.Material.WoodPlanks)
	local a = math.atan2(3.5, 6)
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(0, 9.7, s * 3) * CFrame.Angles(s * a, 0, 0), V(12.5, 0.6, 7.6), thatch, Enum.Material.Grass, { Name = "Roof" })
	end
	K.cyl(m, (cf * CFrame.new(-6.2, 11.4, 0)).Position, (cf * CFrame.new(6.2, 11.4, 0)).Position, 0.5, { Color = thatch:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.Grass, CanCollide = false })
	for _, s in { -1, 1 } do
		City.bench(m, (cf * CFrame.new(s * 7.5, 0, 0)).Position, cf.RightVector * -s)
	end
	m.Parent = parent
	return m
end

-- Garbage heap over a TrashPile footprint: lumpy mounds with bags, sacks, tires, boxes and junk,
-- flies buzzing, optionally smoking (burning trash).
function City.heap(parent, c: Vector3, size: Vector3, rng, smoke: boolean?)
	local m = Instance.new("Model")
	m.Name = "GarbageHeap"
	m.Parent = workspace -- parented early so the raycasts below can hit the mounds
	local muck = { Color3.fromRGB(95, 80, 60), Color3.fromRGB(80, 75, 65), Color3.fromRGB(110, 95, 70) }
	local junk = { Color3.fromRGB(30, 30, 32), Color3.fromRGB(40, 90, 50), Color3.fromRGB(235, 235, 230), Color3.fromRGB(60, 110, 200), Color3.fromRGB(200, 60, 50), Color3.fromRGB(230, 190, 60), Color3.fromRGB(150, 110, 70) }
	local h = math.min(size.Y, 12)
	for i = 1, 5 do
		local sx = size.X * rng:NextNumber(0.45, 0.8)
		local sz = size.Z * rng:NextNumber(0.45, 0.8)
		local sy = h * (if i == 1 then 1.6 else rng:NextNumber(0.7, 1.2))
		local p = c + V(rng:NextNumber(-size.X / 4, size.X / 4), 0, rng:NextNumber(-size.Z / 4, size.Z / 4))
		sphereMesh(box(m, CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), V(sx, sy, sz), pick(rng, muck), Enum.Material.Ground, { Name = "Mound" }))
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { m }
	for _ = 1, math.floor(size.X * size.Z / 40) do
		local x = c.X + rng:NextNumber(-size.X / 2, size.X / 2)
		local z = c.Z + rng:NextNumber(-size.Z / 2, size.Z / 2)
		local hit = workspace:Raycast(V(x, 40, z), V(0, -60, 0), ray)
		if hit and hit.Instance.Name == "Mound" then
			local p = hit.Position
			local roll = rng:NextNumber()
			local cf = CFrame.new(p) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi), rng:NextNumber(-0.4, 0.4))
			if roll < 0.45 then
				sphereMesh(box(m, cf * CFrame.new(0, 0.5, 0), V(rng:NextNumber(1.4, 2.2), rng:NextNumber(1.2, 1.8), rng:NextNumber(1.4, 2.2)), pick(rng, { junk[1], junk[1], junk[2], junk[3] }), Enum.Material.Plastic, { CanCollide = false, CanQuery = false }))
			elseif roll < 0.6 then
				tire(m, p + V(0, 0.3, 0), rng:NextNumber(2, 2.8))
			elseif roll < 0.85 then
				box(m, cf * CFrame.new(0, 0.6, 0), V(rng:NextNumber(1, 2.4), rng:NextNumber(0.6, 1.6), rng:NextNumber(1, 2.4)), pick(rng, junk), pick(rng, { Enum.Material.Cardboard, Enum.Material.Plastic, Enum.Material.Metal }), { CanCollide = false, CanQuery = false })
			else
				K.cyl(m, p, p + cf.LookVector * rng:NextNumber(2, 4), rng:NextNumber(0.2, 0.5), { Color = pick(rng, junk), Material = Enum.Material.Metal, CanCollide = false, CanQuery = false })
			end
		end
	end
	local fx = box(m, CFrame.new(c + V(0, h * 0.7, 0)), V(size.X * 0.6, 1, size.Z * 0.6), C.White, nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "Flies" })
	local flies = Instance.new("ParticleEmitter")
	flies.Color = ColorSequence.new(Color3.fromRGB(20, 20, 20))
	flies.Size = NumberSequence.new(0.18)
	flies.Lifetime = NumberRange.new(1.5, 2.5)
	flies.Rate = 8
	flies.Speed = NumberRange.new(1, 3)
	flies.SpreadAngle = Vector2.new(180, 180)
	flies.Parent = fx
	if smoke then
		local s = Instance.new("ParticleEmitter")
		s.Texture = "rbxasset://textures/particles/smoke_main.dds"
		s.Color = ColorSequence.new(Color3.fromRGB(110, 105, 100))
		s.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		s.Size = NumberSequence.new(3, 9)
		s.Lifetime = NumberRange.new(4, 7)
		s.Rate = 4
		s.Speed = NumberRange.new(3, 5)
		s.SpreadAngle = Vector2.new(12, 12)
		s.EmissionDirection = Enum.NormalId.Top
		s.Parent = fx
	end
	m.Parent = parent
	return m
end

local function chicken(m, p: Vector3, rng)
	local col = pick(rng, { Color3.fromRGB(245, 240, 230), Color3.fromRGB(170, 100, 50), Color3.fromRGB(60, 50, 45) })
	local cf = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	sphereMesh(box(m, cf * CFrame.new(0, 0.8, 0), V(0.9, 0.9, 1.3), col, nil, { CanCollide = false, Name = "Chicken" }))
	ball(m, (cf * CFrame.new(0, 1.45, -0.55)).Position, 0.55, col)
	box(m, cf * CFrame.new(0, 1.8, -0.55), V(0.12, 0.3, 0.35), Color3.fromRGB(210, 40, 40), nil, { CanCollide = false })
	box(m, cf * CFrame.new(0, 1.42, -0.88), V(0.15, 0.12, 0.25), Color3.fromRGB(240, 180, 40), nil, { CanCollide = false })
	box(m, cf * CFrame.new(0, 1.2, 0.65) * CFrame.Angles(math.rad(30), 0, 0), V(0.5, 0.7, 0.2), col:Lerp(Color3.new(0, 0, 0), 0.3), nil, { CanCollide = false })
	for _, x in { -0.2, 0.2 } do
		box(m, cf * CFrame.new(x, 0.2, 0), V(0.08, 0.4, 0.08), Color3.fromRGB(240, 180, 40), nil, { CanCollide = false })
	end
end

local function kariton(m, cf: CFrame, rng)
	box(m, cf * CFrame.new(0, 1.8, 0), V(3.4, 0.25, 5), Color3.fromRGB(140, 100, 60), Enum.Material.WoodPlanks)
	for _, s in { -1, 1 } do
		box(m, cf * CFrame.new(s * 1.6, 2.4, 0), V(0.2, 1, 5), Color3.fromRGB(120, 85, 50), Enum.Material.WoodPlanks, { CanCollide = false })
		wheel(m, cf * CFrame.new(s * 1.9, 1.2, 0.6), 0.3, 2.4)
		K.cyl(m, (cf * CFrame.new(s * 1.2, 2, -2.5)).Position, (cf * CFrame.new(s * 1.2, 2.6, -5)).Position, 0.2, { Color = Color3.fromRGB(120, 85, 50), CanCollide = false })
	end
	box(m, cf * CFrame.new(0, 0.9, 2.3), V(0.25, 1.8, 0.25), Color3.fromRGB(120, 85, 50), Enum.Material.Wood)
	for i = 1, rng:NextInteger(2, 4) do
		sphereMesh(box(m, cf * CFrame.new(rng:NextNumber(-0.8, 0.8), 2.6, -1.8 + i * 1.1), V(1.4, 1.2, 1.1), pick(rng, { Color3.fromRGB(235, 235, 225), Color3.fromRGB(60, 120, 70), Color3.fromRGB(40, 40, 45) }), Enum.Material.Fabric, { CanCollide = false }))
	end
end

local function westPrepare(districtName: string, guard: string, min: Vector2, max: Vector2)
	local district = workspace.Map.Districts[districtName]
	local old = oldMapFolder(districtName)
	local prev = district:FindFirstChild("New")
	if prev then
		prev:Destroy()
	end
	if not district:GetAttribute(guard) then
		local decor = workspace.Map.Decor
		moveDecorIn(min, max, old, { decor.DistrictTrees, decor.Flat, decor.Chairs, decor.StreetLamps })
		City.untag(old)
		district:SetAttribute(guard, true)
	end
	local root = Instance.new("Model")
	root.Name = "New"
	root.Parent = district
	local ground, bld, deco = Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
	ground.Name, bld.Name, deco.Name = "Grounds", "Buildings", "Decor"
	ground.Parent, bld.Parent, deco.Parent = root, root, root
	return district, old, root, ground, bld, deco
end

local function scatterTrees(parent, x0, x1, z0, z1, step, rects, rng)
	for x = x0, x1, step do
		for z = z0, z1, step do
			local p = V(x + rng:NextNumber(-step / 3, step / 3), 0.1, z + rng:NextNumber(-step / 3, step / 3))
			local free = true
			for _, r in rects do
				if p.X > r[1] and p.X < r[2] and p.Z > r[3] and p.Z < r[4] then
					free = false
					break
				end
			end
			if free then
				local roll = rng:NextNumber()
				if roll < 0.4 then
					K.roundTree(parent, p, rng:NextNumber(0.85, 1.2), rng)
				elseif roll < 0.7 then
					K.palm(parent, p, rng:NextNumber(14, 20), rng)
				elseif roll < 0.85 then
					K.bush(parent, p, rng)
				end
			end
		end
	end
end

local DIRT = Color3.fromRGB(150, 120, 85)
local EMBANK = Color3.fromRGB(150, 145, 135)

-- Riverside (x -580..-220, z -180..180): 12 player homes restyled as barong-barong along dirt lanes,
-- grass, a stone embankment on the river with a pier and bangkas, a riverbank laundry spot, a
-- sari-sari store, a basketball court, two nipa kubos, gardens, chickens, banderitas.
function City.riverside()
	local rng = Random.new(1521)
	local district, _, root, ground, bld, deco = westPrepare("Riverside", "RiversideCut", Vector2.new(-546, -176), Vector2.new(-229, 176))
	box(ground, CFrame.new(-387, 0.05, 0), V(318, 0.1, 352), Color3.fromRGB(105, 150, 75), Enum.Material.Grass, { Name = "ParkGrass" })
	for _, x in { -475.5, -400.5, -325 } do
		box(ground, CFrame.new(x, 0.14, 0), V(6, 0.08, 348), DIRT, Enum.Material.Ground, { Name = "PlazaPaving" })
	end
	for _, z in { -95, -15, 65, 150 } do
		box(ground, CFrame.new(-387, 0.15, z), V(316, 0.08, 6), DIRT, Enum.Material.Ground, { Name = "PlazaPaving" })
	end
	for _, plot in district.Homes:GetChildren() do
		City.restyleHome(plot, rng)
	end
	-- river embankment, pier, bangkas, laundry spot
	box(ground, CFrame.new(-546.6, -0.3, 0), V(2.8, 2.2, 352), EMBANK, Enum.Material.Cobblestone, { Name = "Embankment" })
	box(ground, CFrame.new(-543, 0.12, 0), V(4.6, 0.1, 352), Color3.fromRGB(125, 105, 75), Enum.Material.Mud, { Name = "PlazaPaving" })
	for z = -170, 170, 9 do
		ball(ground, V(-548.4, 0.1, z + rng:NextNumber(-3, 3)), rng:NextNumber(1.2, 2.2), Color3.fromRGB(130, 125, 118), Enum.Material.Slate)
	end
	box(bld, CFrame.new(-552, 0.7, 40), V(12, 0.4, 5), Color3.fromRGB(140, 100, 60), Enum.Material.WoodPlanks, { Name = "Pier" })
	for _, x in { -557, -552, -547 } do
		for _, z in { 38, 42 } do
			K.cyl(bld, V(x, -1.5, z), V(x, 0.6, z), 0.5, { Color = Color3.fromRGB(110, 80, 50), Material = Enum.Material.Wood })
		end
	end
	City.bangka(bld, CFrame.lookAt(V(-561, -0.3, 28), V(-561, -0.3, 10)), Color3.fromRGB(60, 120, 200))
	City.bangka(bld, CFrame.lookAt(V(-561, -0.3, 54), V(-561, -0.3, 72)), Color3.fromRGB(230, 90, 60))
	for i = 0, 3 do
		local p = V(-543, 0.2, -60 + i * 3.5)
		cylY(deco, p + V(0, 0.4, 0), 2.6, 0.8, pick(rng, { Color3.fromRGB(60, 120, 200), Color3.fromRGB(220, 70, 70), Color3.fromRGB(240, 200, 60) }), Enum.Material.Plastic, { CanCollide = false })
		box(deco, CFrame.new(p + V(2.2, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), V(1.6, 0.25, 1.2), pick(rng, CLOTHES), Enum.Material.Fabric, { CanCollide = false })
	end
	-- community: sari-sari store, court, kubos, gardens
	Shops.build(bld, "TindahanIlog", CFrame.lookAt(V(-250, 0, -40), V(-230, 0, -40)), {
		W = 18, D = 20, wall = C.Mint, title = "TINDAHAN NI ALING PURING", sub = "Bigas • Sardinas • Kape • Load", signBg = Color3.fromRGB(40, 140, 110),
		interior = "store", shopId = "SariSari", awning = { Color3.fromRGB(40, 140, 110), C.White },
	}, rng)
	City.court(bld, CFrame.lookAt(V(-283, 0.1, 100), V(-283, 0.1, 80)), rng)
	City.kubo(bld, CFrame.new(-285, 0.1, -130))
	City.kubo(bld, CFrame.new(-440, 0.1, 150) * CFrame.Angles(0, math.rad(90), 0))
	for i, p in { V(-290, 0.1, 20), V(-290, 0.1, 40) } do
		box(deco, CFrame.new(p + V(0, 0.3, 0)), V(16, 0.6, 8), Color3.fromRGB(85, 60, 40), Enum.Material.Ground, { Name = "GardenBed" })
		for k = 0, 9 do
			ball(deco, p + V(-6.5 + (k % 5) * 3.2, 1, if k < 5 then -2 else 2), rng:NextNumber(1, 1.5), ({ Color3.fromRGB(70, 150, 60), Color3.fromRGB(110, 170, 70) })[i], Enum.Material.LeafyGrass)
		end
	end
	for _ = 1, 10 do
		chicken(deco, V(rng:NextNumber(-530, -300), 0.1, rng:NextNumber(-160, 160)), rng)
	end
	for _, z in { -95, -15, 65 } do
		K.bunting(deco, V(-470, 7, z), V(-406, 7, z), 1)
		K.bunting(deco, V(-395, 7, z), V(-331, 7, z), 1)
	end
	for _, p in { V(-478.5, 0.2, -60), V(-478.5, 0.2, 60), V(-403.5, 0.2, -120), V(-403.5, 0.2, 20), V(-403.5, 0.2, 120), V(-328, 0.2, -60), V(-328, 0.2, 50), V(-500, 0.2, -18), V(-360, 0.2, 148) } do
		K.lamp(deco, p, E, 22)
	end
	local rects = {
		{ -580, -536, -180, 180 }, -- bank
		{ -268, -228, -56, -24 }, -- store
		{ -302, -264, 78, 122 }, -- court
		{ -300, -270, -142, -118 }, { -452, -428, 138, 162 }, -- kubos
		{ -300, -280, 14, 46 }, -- gardens
	}
	for _, plot in district.Homes:GetChildren() do
		local p = plot:GetPivot().Position
		table.insert(rects, { p.X - 24, p.X + 24, p.Z - 24, p.Z + 24 })
	end
	for _, x in { -475.5, -400.5, -325 } do
		table.insert(rects, { x - 6, x + 6, -180, 180 })
	end
	for _, z in { -95, -15, 65, 150 } do
		table.insert(rects, { -580, -228, z - 6, z + 6 })
	end
	scatterTrees(deco, -530, -240, -165, 165, 20, rects, rng)
	return root
end

-- Under the Bridge (x -580..-220, z -580..-220): the 4 player homes sit under the unfinished
-- Maligaya Skyway (deck at y 24 on hammerhead piers, an exit ramp at the east end), with a court,
-- cardboard shelters and a fire barrel underneath, murals on the piers, and an informal settlement
-- of shacks along lanes to the south with a sari-sari store.
function City.underBridge()
	local rng = Random.new(1986)
	local district, _, root, ground, bld, deco = westPrepare("UnderBridge", "UnderBridgeCut", Vector2.new(-546, -576), Vector2.new(-229, -229))
	local CONCRETE = Color3.fromRGB(175, 172, 165)
	box(ground, CFrame.new(-387, 0.05, -400), V(318, 0.1, 344), Color3.fromRGB(150, 140, 120), Enum.Material.Ground, { Name = "PlazaPaving" })
	box(ground, CFrame.new(-390, 0.08, -278), V(300, 0.08, 80), Color3.fromRGB(165, 160, 150), Enum.Material.Concrete, { Name = "PlazaPaving" })
	box(ground, CFrame.new(-546.6, -0.3, -400), V(2.8, 2.2, 344), EMBANK, Enum.Material.Cobblestone, { Name = "Embankment" })
	for _, plot in district.Homes:GetChildren() do
		City.restyleHome(plot, rng)
	end

	-- the skyway: deck, parapets, girders, piers with murals, lamps, the exit ramp
	local sky = Instance.new("Model")
	sky.Name = "Skyway"
	sky.Parent = bld
	local deckY, zc, width = 24, -278, 70
	box(sky, CFrame.new(-467, deckY, zc), V(274, 2.4, width), CONCRETE, Enum.Material.Concrete, { Name = "Deck" })
	box(sky, CFrame.new(-467, deckY + 1.25, zc), V(274, 0.1, width - 4), Color3.fromRGB(70, 70, 75), Enum.Material.Asphalt, { Name = "Road" })
	for _, s in { -1, 1 } do
		box(sky, CFrame.new(-467, deckY + 2, zc + s * (width / 2 - 0.6)), V(274, 2.4, 1.2), CONCRETE, Enum.Material.Concrete, { Name = "Parapet" })
		box(sky, CFrame.new(-467, deckY - 2.4, zc + s * 22), V(274, 2.6, 3), CONCRETE:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.Concrete, { Name = "Girder" })
	end
	for x = -590, -350, 48 do
		K.lamp(sky, V(x, deckY + 1.2, zc - width / 2 + 2), N, 26)
	end
	B.sign(sky, CFrame.lookAt(V(-420, deckY, zc + width / 2 + 0.05), V(-420, deckY, zc + width / 2 + 10)), 40, 2.2, "MALIGAYA SKYWAY", Color3.fromRGB(30, 110, 80), C.White, { stroke = false })
	local murals = { { "BAYANIHAN", Color3.fromRGB(230, 90, 60) }, { "PAG-ASA", Color3.fromRGB(60, 140, 210) }, { "MALIGAYA", Color3.fromRGB(240, 190, 50) }, { "KAPIT LANG", Color3.fromRGB(150, 80, 190) } }
	for i, x in { -560, -490, -400, -340 } do
		local h = deckY - 3.7
		box(sky, CFrame.new(x, h / 2, zc), V(5, h, 5), CONCRETE, Enum.Material.Concrete, { Name = "Pier" })
		box(sky, CFrame.new(x, deckY - 2.4, zc), V(7, 2.6, 60), CONCRETE, Enum.Material.Concrete, { Name = "PierCap" })
		for _, s in { -1, 1 } do
			local face = CFrame.lookAt(V(x + s * 2.56, 7, zc), V(x + s * 10, 7, zc))
			local panel = box(sky, face, V(4.4, 8, 0.1), murals[i][2], nil, { CanCollide = false, Name = "Mural" })
			K.label(panel, Enum.NormalId.Front, murals[i][1], Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		end
	end
	-- exit ramp down to the east: closed to cars, people can walk up for the view
	local rx0, rx1 = -330, -240
	local run = rx1 - rx0
	local a = math.atan2(deckY, run)
	local len = math.sqrt(run * run + deckY * deckY)
	local rampCF = CFrame.new((rx0 + rx1) / 2, deckY / 2 - 0.2, zc) * CFrame.Angles(0, 0, -a)
	box(sky, rampCF, V(len + 1, 2.4, 36), CONCRETE, Enum.Material.Concrete, { Name = "Ramp" })
	box(sky, rampCF * CFrame.new(0, 1.25, 0), V(len + 1, 0.1, 32), Color3.fromRGB(70, 70, 75), Enum.Material.Asphalt, { CanCollide = false })
	for _, s in { -1, 1 } do
		box(sky, rampCF * CFrame.new(0, 2, s * 17.4), V(len + 1, 2.4, 1.2), CONCRETE, Enum.Material.Concrete, { Name = "Parapet" })
	end
	for _, z in { -10, 10 } do
		local p = V(-234, 0.1, zc + z)
		box(sky, CFrame.new(p + V(0, 1.2, 0)), V(1, 2.4, 8), Color3.fromRGB(240, 140, 40), Enum.Material.Plastic, { Name = "Barrier" })
		box(sky, CFrame.new(p + V(0.55, 1.6, 0)), V(0.1, 0.5, 8), Color3.fromRGB(250, 250, 250), nil, { CanCollide = false })
	end
	B.sign(sky, CFrame.lookAt(V(-233, 4.6, zc), V(-220, 4.6, zc)), 10, 1.8, "SARADO SA SASAKYAN", Color3.fromRGB(240, 140, 40), Color3.fromRGB(30, 30, 30), { sub = "Skyway under construction", stroke = false })

	-- under the deck: court, cardboard shelters, fire barrel, string lights
	City.court(bld, CFrame.lookAt(V(-372, 0.1, -282), V(-352, 0.1, -282)), rng)
	for i = 0, 2 do
		local p = V(-432 + i * 9, 0.1, -255)
		box(deco, CFrame.new(p + V(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(-20)), V(0.2, 3.6, 5), Color3.fromRGB(190, 150, 100), Enum.Material.Cardboard, { CanCollide = false })
		box(deco, CFrame.new(p + V(1.4, 0.15, 0)), V(3, 0.3, 5), Color3.fromRGB(200, 165, 115), Enum.Material.Cardboard, { CanCollide = false })
	end
	local barrel = V(-422, 0.1, -300)
	cylY(deco, barrel + V(0, 1.6, 0), 2.2, 3.2, Color3.fromRGB(130, 70, 40), Enum.Material.CorrodedMetal)
	local fire = box(deco, CFrame.new(barrel + V(0, 3.4, 0)), V(1.4, 0.6, 1.4), Color3.fromRGB(255, 140, 40), Enum.Material.Neon, { CanCollide = false, Name = "Fire" })
	local fl = Instance.new("PointLight")
	fl.Range = 18
	fl.Brightness = 1.4
	fl.Color = Color3.fromRGB(255, 150, 70)
	fl.Parent = fire
	local flame = Instance.new("Fire")
	flame.Size = 3
	flame.Heat = 6
	flame.Parent = fire
	for _, d in { -3.5, 3.5 } do
		City.bench(deco, barrel + V(d, 0, 0), V(-d, 0, 0))
	end
	for x = -540, -350, 38 do
		local p = V(x, deckY - 5, zc + 12)
		K.cyl(deco, p + V(0, 0.4, 0), p + V(0, 2.6, 0), 0.04, { Color = Color3.fromRGB(30, 30, 30), CanCollide = false })
		local bulb = box(deco, CFrame.new(p), V(0.6, 0.7, 0.6), Color3.fromRGB(255, 225, 160), Enum.Material.Neon, { CanCollide = false })
		local l = Instance.new("PointLight")
		l.Range = 20
		l.Brightness = 0.8
		l.Color = Color3.fromRGB(255, 210, 150)
		l.Parent = bulb
	end

	-- the settlement south of the skyway: rows of shacks along two lanes, a sari-sari store, karitons
	for _, z in { -405, -505 } do
		box(ground, CFrame.new(-390, 0.12, z), V(300, 0.08, 8), DIRT, Enum.Material.Ground, { Name = "PlazaPaving" })
	end
	local x = -532
	while x < -262 do
		local w = rng:NextInteger(12, 16)
		City.shack(bld, CFrame.lookAt(V(x + w / 2, 0.1, -390), V(x + w / 2, 0.1, -400)), rng, w)
		City.shack(bld, CFrame.lookAt(V(x + w / 2, 0.1, -420), V(x + w / 2, 0.1, -410)), rng, w)
		City.shack(bld, CFrame.lookAt(V(x + w / 2, 0.1, -490), V(x + w / 2, 0.1, -500)), rng, w)
		x += w + rng:NextInteger(9, 14)
	end
	Shops.build(bld, "TindahanTulay", CFrame.lookAt(V(-248, 0, -560), V(-230, 0, -560)), {
		W = 18, D = 18, wall = C.Butter, title = "TINDAHAN SA TULAY", sub = "Pandesal • Kape • Sardinas", signBg = Color3.fromRGB(200, 90, 40),
		interior = "store", shopId = "SariSari", awning = { Color3.fromRGB(200, 90, 40), C.White },
	}, rng)
	for i = 0, 2 do
		kariton(deco, CFrame.lookAt(V(-300 + i * 8, 0.1, -545), V(-300 + i * 8, 0.1, -565)), rng)
	end
	for _ = 1, 6 do
		chicken(deco, V(rng:NextNumber(-530, -270), 0.1, rng:NextNumber(-570, -525)), rng)
	end
	local rects = {
		{ -580, -536, -580, -220 }, { -580, -220, -330, -220 }, -- bank, skyway zone
		{ -546, -229, -436, -372 }, { -546, -229, -510, -474 }, -- settlement rows
		{ -266, -229, -572, -548 }, { -312, -280, -552, -530 },
	}
	scatterTrees(deco, -530, -245, -565, -340, 22, rects, rng)
	return root
end

-- Tambakan (x -580..-220, z 220..580): the dump. Mud ground, garbage heaps (with flies, two smoking)
-- over the old TrashPile spots, dirt roads in from the east gate, garbage trucks, a junkshop,
-- scavenger shacks and karitons, a tin fence on the north and west. Keeps the TrashCan scavenging spots.
function City.tambakan()
	local rng = Random.new(1999)
	local district, old, _, ground, bld, deco = westPrepare("Tambakan", "TambakanCut", Vector2.new(-546, 224), Vector2.new(-229, 576))
	local piles = {}
	for _, p in district:GetChildren() do
		if p.Name == "TrashPile" and p:IsA("BasePart") then
			p.Parent = old
		end
	end
	for _, p in old:GetChildren() do
		if p.Name == "TrashPile" and p:IsA("BasePart") then
			table.insert(piles, { p.Position, p.Size })
		end
	end
	box(ground, CFrame.new(-387, 0.05, 400), V(318, 0.1, 352), Color3.fromRGB(120, 100, 75), Enum.Material.Mud, { Name = "PlazaPaving" })
	box(ground, CFrame.new(-380, 0.12, 400), V(300, 0.08, 14), Color3.fromRGB(160, 135, 100), Enum.Material.Ground, { Name = "PlazaPaving" })
	box(ground, CFrame.new(-430, 0.12, 300), V(14, 0.08, 186), Color3.fromRGB(160, 135, 100), Enum.Material.Ground, { Name = "PlazaPaving" })
	box(ground, CFrame.new(-546.6, -0.3, 400), V(2.8, 2.2, 352), EMBANK, Enum.Material.Cobblestone, { Name = "Embankment" })
	for i, p in piles do
		City.heap(bld, V(p[1].X, 0.1, p[1].Z), p[2], rng, i == 2 or i == 6)
	end
	for _ = 1, 10 do
		local p = V(rng:NextNumber(-530, -250), 0.12, rng:NextNumber(235, 565))
		cylY(ground, p, rng:NextNumber(4, 9), 0.06, Color3.fromRGB(90, 85, 70), Enum.Material.SmoothPlastic, { Transparency = 0.2, CanCollide = false, Name = "Puddle" })
	end
	-- gate and tin fence (north and west); the east and south stay open
	City.arch(bld, CFrame.lookAt(V(-232, 0, 400), V(-220, 0, 400)), 20, "TAMBAKAN", "Tapunan ng Basura ng Bayan", Color3.fromRGB(90, 110, 60))
	for fx = -544, -240, 8 do
		tin(bld, CFrame.new(fx + 4, 3.5, 577) * CFrame.Angles(math.rad(90), 0, 0), V(8, 0.15, 7), pick(rng, TIN)).CanCollide = true
	end
	for fz = 226, 568, 8 do
		tin(bld, CFrame.new(-544, 3.5, fz + 4) * CFrame.Angles(0, 0, math.rad(90)), V(7, 0.15, 8), pick(rng, TIN)).CanCollide = true
	end
	-- garbage trucks
	local function garbageTruck(cf: CFrame, color: Color3)
		local m = Instance.new("Model")
		m.Name = "GarbageTruck"
		for _, z in { -6.6, 5.4, 8.2 } do
			for _, s in { -1, 1 } do
				wheel(m, cf * CFrame.new(s * 3.1, 1.5, z), 1.2, 3)
			end
		end
		box(m, cf * CFrame.new(0, 2, 0), V(6.2, 0.8, 21), Color3.fromRGB(45, 45, 50), Enum.Material.Metal)
		box(m, cf * CFrame.new(0, 4.6, -7.6), V(6.8, 5, 5), color)
		box(m, cf * CFrame.new(0, 5.4, -10.12), V(6, 2.2, 0.1), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.25 })
		local bin = box(m, cf * CFrame.new(0, 5.4, 3.2), V(7, 6.6, 14), color:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Metal, { Name = "Bin" })
		K.label(bin, Enum.NormalId.Right, "BASURA? DITO!", Color3.new(1, 1, 1))
		K.label(bin, Enum.NormalId.Left, "BASURA? DITO!", Color3.new(1, 1, 1))
		box(m, cf * CFrame.new(0, 7.2, 10.3), V(6.6, 3, 0.6), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		m.Parent = bld
	end
	garbageTruck(CFrame.lookAt(V(-330, 0.1, 396), V(-360, 0.1, 396)), Color3.fromRGB(40, 130, 70))
	garbageTruck(CFrame.lookAt(V(-436, 0.1, 330), V(-436, 0.1, 300)), Color3.fromRGB(230, 160, 40))
	-- junkshop: open shed with sacks, a scale and bottles
	local js = CFrame.lookAt(V(-255, 0.1, 280), V(-230, 0.1, 280))
	for _, sx in { -8, 8 } do
		for _, sz in { -6, 6 } do
			box(bld, js * CFrame.new(sx, 4.5, sz), V(0.6, 9, 0.6), Color3.fromRGB(110, 80, 50), Enum.Material.Wood)
		end
	end
	tin(bld, js * CFrame.new(0, 9.3, 0) * CFrame.Angles(math.rad(-5), 0, 0), V(18, 0.3, 14), pick(rng, TIN)).CanCollide = true
	B.sign(bld, js * CFrame.new(0, 7.6, -6.4), 14, 2.2, "JUNKSHOP", Color3.fromRGB(60, 60, 65), Color3.fromRGB(255, 210, 60), { sub = "Bumibili: Bote • Bakal • Plastik • Karton" })
	for i = 0, 7 do
		sphereMesh(box(bld, js * CFrame.new(-6 + (i % 4) * 3.2, 1, 2 + math.floor(i / 4) * 2.6), V(2.4, 2, 2), pick(rng, { Color3.fromRGB(235, 235, 225), Color3.fromRGB(60, 120, 70), Color3.fromRGB(40, 40, 45) }), Enum.Material.Fabric))
	end
	box(bld, js * CFrame.new(5, 1.2, -2), V(2, 2.4, 2), Color3.fromRGB(70, 70, 75), Enum.Material.Metal, { Name = "Scale" })
	box(bld, js * CFrame.new(5, 2.5, -2), V(2.6, 0.2, 2.6), CHROME, Enum.Material.Metal)
	for i = 0, 11 do
		local bp = js * CFrame.new(-6 + (i % 6) * 0.6, 0.1, -3 + math.floor(i / 6) * 0.6)
		K.cyl(bld, bp.Position, (bp * CFrame.new(0, 1.3, 0)).Position, 0.45, { Color = pick(rng, { Color3.fromRGB(60, 140, 70), Color3.fromRGB(140, 90, 40), Color3.fromRGB(200, 230, 240) }), Material = Enum.Material.SmoothPlastic, Transparency = 0.2, CanCollide = false })
	end
	-- scavengers' shacks, karitons, chickens, a few palms, lamps on the road
	for _, p in { V(-525, 0.1, 250), V(-525, 0.1, 375), V(-400, 0.1, 250), V(-260, 0.1, 470) } do
		City.shack(bld, CFrame.lookAt(p, p + E), rng)
	end
	for i, p in { V(-300, 0.1, 380), V(-360, 0.1, 420), V(-470, 0.1, 386), V(-300, 0.1, 500) } do
		kariton(deco, CFrame.lookAt(p, p + V(math.cos(i), 0, math.sin(i))), rng)
	end
	for _ = 1, 8 do
		chicken(deco, V(rng:NextNumber(-520, -260), 0.1, rng:NextNumber(240, 560)), rng)
	end
	for _, p in { V(-250, 0.1, 240), V(-250, 0.1, 560), V(-320, 0.1, 565), V(-400, 0.1, 565), V(-535, 0.1, 470), V(-535, 0.1, 540), V(-460, 0.1, 240), V(-330, 0.1, 240) } do
		K.palm(deco, p, rng:NextNumber(13, 18), rng)
	end
	for _, p in { V(-300, 0.2, 409), V(-380, 0.2, 391), V(-460, 0.2, 409), V(-439, 0.2, 260), V(-250, 0.2, 300) } do
		K.lamp(deco, p, N, 22)
	end
	return district.New
end


-- Main Avenue's San Isidro church: the old non-enterable landmark (moved to OldMap.MainAvenue) is replaced
-- by the enterable Spanish-colonial church (`City.parishChurch`) with its own sign. The facade stays on the
-- x = 0 street; houses beside it are nudged clear, park props behind it that would overlap go to OldMap.
function City.sanIsidro()
	local district = workspace.Map.Districts.MainAvenue
	if district:GetAttribute("SanIsidroCut") then
		return district
	end
	local new = district.New
	local bld = new.Buildings
	local SS = game:GetService("ServerStorage")
	local oldRoot = SS:FindFirstChild("OldMap") or Instance.new("Folder")
	oldRoot.Name = "OldMap"
	oldRoot.Parent = SS
	local old = oldRoot:FindFirstChild("MainAvenue") or Instance.new("Folder")
	old.Name = "MainAvenue"
	old.Parent = oldRoot
	for _, c in bld:GetChildren() do
		if c.Name == "Simbahan" and c:IsA("Model") and c:GetPivot().Position.Z > 480 then
			c.Parent = old
		end
	end
	local rng = Random.new(1588)
	local church = City.parishChurch(bld, CFrame.lookAt(V(-24, 0, 519), V(0, 0, 519)), rng, "PAROKYA NI SAN ISIDRO", "San Isidro Labrador")
	church.Name = "SimbahanSanIsidro"
	local ccf, csz = church:GetBoundingBox()
	csz = V(csz.Z, csz.Y, csz.X) -- the box is oriented with the church (facing +X); swap to world axes
	local function bounds(c)
		if c:IsA("Model") then
			local cf, sz = c:GetBoundingBox()
			return cf.Position, sz
		elseif c:IsA("BasePart") then
			local cf, sz = c.CFrame, c.Size
			-- world-axis extents of a rotated part
			local ex = math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z
			local ez = math.abs(cf.RightVector.Z) * sz.X + math.abs(cf.UpVector.Z) * sz.Y + math.abs(cf.LookVector.Z) * sz.Z
			return cf.Position, V(ex, sz.Y, ez)
		end
		return nil, nil
	end
	local function overlapZ(p, sz)
		local dx = math.abs(p.X - ccf.Position.X) - (sz.X + csz.X) / 2
		local dz = math.abs(p.Z - ccf.Position.Z) - (sz.Z + csz.Z) / 2
		return dx < -0.5 and dz < -0.5, dz
	end
	local moved, nudged = 0, 0
	for _, folder in { bld, new.StreetDecor } do
		for _, c in folder:GetChildren() do
			if c ~= church and c.Name ~= "Ground" and c.Name ~= "ParkGrass" then
				local p, sz = bounds(c)
				if p and sz.Magnitude < 80 then
					local hit, dz = overlapZ(p, sz)
					if hit then
						if c.Name == "House" then
							-- slide the house along the street, away from the church
							local s = if p.Z > ccf.Position.Z then 1 else -1
							c:PivotTo(c:GetPivot() + V(0, 0, s * (-dz + 1)))
							nudged += 1
						else
							c.Parent = old
							moved += 1
						end
					end
				end
			end
		end
	end
	-- the street tree in front of the doors moves down the sidewalk
	for _, c in new.StreetDecor:GetChildren() do
		local p = c:GetPivot().Position
		if c.Name == "Tree" and math.abs(p.X + 12.5) < 4 and math.abs(p.Z - 517) < 5 then
			c:PivotTo(c:GetPivot() + V(0, 0, -19))
		end
	end
	district:SetAttribute("SanIsidroCut", true)
	print("sanIsidro: church built, moved", moved, "nudged", nudged)
	return church
end

return City
