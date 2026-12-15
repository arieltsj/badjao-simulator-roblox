-- Lv 1 Slums & Player Plots (map rework, 2026-12-14). Build-time only.
--   require(game.ServerStorage.WorldKit.TownSlums).build()
-- Rebuilds workspace.Map.Zones.Slums.Build (the 16 plots and the purok around them) and
-- ServerStorage.HomeTemplates (the player houses). Directions follow Town: North = -Z, East = +X.
--
-- Slums x -560..-337, z -250..58: the ilog to the west, the Barangay road to the east, the main road
-- to the south. Two eskinitas (alleys A and B) run north from the main road; 16 plots face them in
-- four columns of four. The "Starter Corner" between the plots and the main road has the Tindahan,
-- a poso, a half court and the videoke shed. A small dump with heaps is in the north.
--
-- Plots are permanent: HomePlot<N> (tag HomePlot, PlotId) holds the Lot, a HouseAnchor (where the
-- house goes), SpawnPoint, SafeZone and a "LOTE N" sign. The house is not in the map: Homes.luau
-- clones one of ServerStorage.HomeTemplates onto the anchor when the plot's owner joins and removes it
-- when they leave. Template parts keep their tags in a SpawnTags attribute (comma separated) so
-- nothing in ServerStorage is tagged; Homes adds the tags and PlotId on the clone. Parts with a Paint
-- attribute (Wall, Roof, Door) are recoloured per plot.

local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local B = require(script.Parent.BuildKit)
local Town = require(script.Parent.Town)
local Shops = require(script.Parent.Shops)
local City = require(script.Parent.City)
local Plaza = require(script.Parent.TownPlaza)
local K, C = B.K, B.C
local box = B.box
local V = Vector3.new

local M = {}

local L = Town.L
local X0 = L.WestRiver.X1 -- -560, ilog bank
local X1 = L.SlumsX1 -- -337
local Z0 = L.Z0 + L.Wall.T / 2 -- -248
local ZS = L.Main.Z - L.Main.Road / 2 - L.Main.Walk -- 58, back of the main road's north sidewalk

local ALLEYS = { { X0 = -518, X1 = -508 }, { X0 = -442, X1 = -432 } }
local NORTH_LANE = { Z0 = -162, Z1 = -152 }
local SOUTH_LANE = { Z0 = -26, Z1 = -16 }
local COLUMNS = { { X = -534, Front = 1 }, { X = -492, Front = -1 }, { X = -458, Front = 1 }, { X = -416, Front = -1 } }
local ROWS = { -136, -106, -76, -46 }
local LOT_W, LOT_D = 28, 32 -- along the alley, away from it
local HOUSE = { W = 18, D = 16, H = 10, Back = 5 } -- house centre is Back studs behind the lot centre

local GRAVEL = Color3.fromRGB(165, 150, 125)
local DIRT = Color3.fromRGB(140, 110, 80)
local BAMBOO = Color3.fromRGB(205, 175, 105)
local PLYWOOD = { Color3.fromRGB(196, 160, 112), Color3.fromRGB(170, 130, 90), Color3.fromRGB(205, 180, 140) }

local function at(x, z, y)
	return V(x, y or 0, z)
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function flat(parent, x0, x1, z0, z1, y, color, material, name)
	return box(parent, CFrame.new((x0 + x1) / 2, y / 2, (z0 + z1) / 2), V(x1 - x0, y, z1 - z0), color, material or Enum.Material.Ground, { Name = name or "Path" })
end

local function invisible(parent, cf, size, name)
	return box(parent, cf, size, Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = name })
end

------------------------------------------------------------------ house template

-- A player's bahay. `F` = lot centre at ground, LookVector = toward the alley (the front).
local function house(parent, F: CFrame, rng)
	local m = model(parent, "House")
	local W, D, H = HOUSE.W, HOUSE.D, HOUSE.H
	local Hc = F * CFrame.new(0, 0, HOUSE.Back) -- house centre (-Z = front)
	local function at_(x, y, z)
		return Hc * CFrame.new(x, y, z)
	end
	local function wall(name, cf, size)
		local p = box(m, cf, size, PLYWOOD[1], Enum.Material.WoodPlanks, { Name = name })
		p:SetAttribute("Paint", "Wall")
		return p
	end
	box(m, at_(0, 0.25, 0), V(W, 0.5, D), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, { Name = "Floor" })
	wall("Left", at_(-W / 2 + 0.5, H / 2, 0), V(1, H, D))
	wall("Right", at_(W / 2 - 0.5, H / 2, 0), V(1, H, D))
	wall("Back", at_(0, H / 2, D / 2 - 0.5), V(W, H, 1))
	wall("FrontL", at_(-6, H / 2, -D / 2 + 0.5), V(6, H, 1))
	wall("FrontR", at_(6, H / 2, -D / 2 + 0.5), V(6, H, 1))
	wall("FrontTop", at_(0, 9, -D / 2 + 0.5), V(6, 2, 1))
	local door = box(m, at_(0, 4.25, -D / 2 + 0.5), V(5.8, 7.5, 0.4), Color3.fromRGB(60, 100, 160), Enum.Material.WoodPlanks, { Name = "Door" })
	door:SetAttribute("Paint", "Door")
	door:AddTag("HomeDoor")
	local roof = box(m, at_(0, H + 0.6, 0) * CFrame.Angles(math.rad(4), 0, 0), V(W + 2, 0.4, D + 2), Color3.fromRGB(150, 90, 60), Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof", Name = "Roof" })
	roof:SetAttribute("Paint", "Roof")

	-- shower corner (back left): tiled floor and walls, a curtain, the shower head and a tabo
	local sc = at_(-W / 2 + 3.4, 0, D / 2 - 3.4)
	box(m, sc * CFrame.new(0, 0.55, 0), V(4.8, 0.1, 4.8), Color3.fromRGB(200, 225, 235), Enum.Material.Slate, { CanCollide = false })
	box(m, sc * CFrame.new(2.45, 3.6, 0), V(0.2, 6.2, 4.8), Color3.fromRGB(200, 225, 235), Enum.Material.Slate)
	box(m, sc * CFrame.new(-1.2, 3.8, -2.4), V(2.4, 6.4, 0.08), Color3.fromRGB(110, 180, 220), Enum.Material.Fabric, { CanCollide = false, Name = "Curtain" })
	K.cyl(m, (sc * CFrame.new(-1.6, 0.6, 1.6)).Position, (sc * CFrame.new(-1.6, 7.6, 1.6)).Position, 0.2, { Color = Color3.fromRGB(170, 170, 175), Material = Enum.Material.Metal, CanCollide = false })
	box(m, sc * CFrame.new(-1, 7.4, 1), V(0.9, 0.3, 0.9), Color3.fromRGB(170, 170, 175), Enum.Material.Metal, { CanCollide = false })
	City.waterDrum(m, (sc * CFrame.new(1.3, 0.5, 1.4)).Position, Color3.fromRGB(40, 90, 190))
	local shower = invisible(m, sc * CFrame.new(0, 3.5, 0), V(4, 7, 4), "Shower")
	shower:AddTag("HomeShower")

	-- banig with a pillow and a folded blanket (back right)
	local banig = box(m, at_(W / 2 - 3.5, 0.6, D / 2 - 5), V(4, 0.2, 7), Color3.fromRGB(215, 185, 120), Enum.Material.Fabric, { Name = "Banig" })
	banig:AddTag("HomeBanig")
	for i = -1, 1 do
		box(m, banig.CFrame * CFrame.new(0, 0.02, i * 2), V(3.8, 0.2, 0.3), Color3.fromRGB(180, 70, 70), Enum.Material.Fabric, { CanCollide = false })
	end
	box(m, banig.CFrame * CFrame.new(0, 0.35, 2.6), V(2.6, 0.5, 1.2), Color3.new(1, 1, 1), Enum.Material.Fabric, { CanCollide = false, Name = "Pillow" })
	box(m, banig.CFrame * CFrame.new(0, 0.3, -2.4), V(3.2, 0.4, 1.4), Color3.fromRGB(70, 110, 170), Enum.Material.Fabric, { CanCollide = false, Name = "Blanket" })

	-- alkansya (coin bank) on a crate beside the banig
	box(m, at_(W / 2 - 2.2, 1, -2.4), V(2.4, 1, 2.4), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, { Name = "Crate" })
	local alk = box(m, at_(W / 2 - 2.2, 2.75, -2.4), V(2, 2.5, 2), BAMBOO, Enum.Material.Wood, { Name = "Alkansya" })
	alk:AddTag("HomeAlkansya")
	box(m, alk.CFrame * CFrame.new(0, 1.26, 0), V(1, 0.05, 0.2), Color3.fromRGB(40, 30, 20), nil, { CanCollide = false })
	box(m, alk.CFrame * CFrame.new(0, 0.3, -1.01), V(1.2, 0.8, 0.05), Color3.fromRGB(240, 200, 60), Enum.Material.SmoothPlastic, { CanCollide = false, Name = "Coin" })

	-- food shelf by the door with cans, rice and bread
	local shelf = box(m, at_(-W / 2 + 1.75, 3, -2.5), V(1.5, 5, 4), Color3.fromRGB(120, 85, 55), Enum.Material.Wood, { Name = "FoodShelf" })
	shelf:AddTag("HomeFoodShelf")
	local goods = { Color3.fromRGB(220, 60, 50), Color3.fromRGB(240, 200, 60), Color3.fromRGB(245, 240, 225), Color3.fromRGB(200, 150, 90) }
	for lvl = 0, 2 do
		for k = -1, 1 do
			box(m, shelf.CFrame * CFrame.new(0.2, -1.6 + lvl * 1.6, k * 1.2), V(0.8, 0.9, 0.8), goods[rng:NextInteger(1, #goods)], nil, { CanCollide = false })
		end
	end
	-- low table with a stool and a radio, a calendar and a family photo on the walls
	box(m, at_(1.5, 1.4, -3), V(4, 0.3, 2.6), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks, { Name = "Table" })
	for _, o in { { -1.7, -1.1 }, { 1.7, -1.1 }, { -1.7, 1.1 }, { 1.7, 1.1 } } do
		box(m, at_(1.5 + o[1], 0.95, -3 + o[2]), V(0.3, 0.9, 0.3), Color3.fromRGB(120, 85, 55), Enum.Material.Wood, { CanCollide = false })
	end
	box(m, at_(2.4, 1.95, -3), V(1.6, 0.8, 0.6), Color3.fromRGB(50, 50, 55), nil, { CanCollide = false, Name = "Radio" })
	K.chair(m, at_(1.5, 0.5, -5.2).Position, Hc.LookVector * -1, C.Mint)
	box(m, at_(0, 6, D / 2 - 1.05), V(2.2, 2.8, 0.1), Color3.new(1, 1, 1), nil, { CanCollide = false, Name = "Calendar" })
	box(m, at_(3.5, 6.5, D / 2 - 1.05), V(2, 1.6, 0.1), Color3.fromRGB(120, 85, 55), nil, { CanCollide = false, Name = "Photo" })
	box(m, at_(3.5, 6.5, D / 2 - 1.12), V(1.6, 1.2, 0.05), Color3.fromRGB(170, 200, 220), nil, { CanCollide = false })

	-- shack dressing outside (patches, windows, roof clutter, awning, drum, chair, plants, laundry, bulb)
	City.dressShack(m, Hc, W / 2 - 0.5, D / 2 - 0.5, D / 2 - 0.5, H, H + 0.8, rng)
	return m
end

-- Moves every tag in `root` into a SpawnTags attribute, so the template is inert in ServerStorage.
local function stashTags(root: Instance)
	for _, d in root:GetDescendants() do
		local tags = d:GetTags()
		if #tags > 0 then
			d:SetAttribute("SpawnTags", table.concat(tags, ","))
			for _, t in tags do
				d:RemoveTag(t)
			end
		end
	end
end

function M.buildTemplates()
	local old = ServerStorage:FindFirstChild("HomeTemplates")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "HomeTemplates"
	for i = 1, 3 do
		local holder = Instance.new("Folder")
		local h = house(holder, CFrame.new(), Random.new(4000 + i))
		h.Name = "House" .. i
		h.WorldPivot = CFrame.new()
		stashTags(h)
		h.Parent = folder
		holder:Destroy()
	end
	folder.Parent = ServerStorage
	return folder
end

------------------------------------------------------------------ plots

local function plot(parent, id: number, F: CFrame, rng)
	local m = Instance.new("Model")
	m.Name = "HomePlot" .. id
	m:SetAttribute("PlotId", id)
	box(m, F * CFrame.new(0, 0.12, 0), V(LOT_W, 0.24, LOT_D), DIRT, Enum.Material.Ground, { Name = "Lot" })
	local anchor = invisible(m, F, V(1, 1, 1), "HouseAnchor")
	anchor:SetAttribute("PlotId", id)
	local spawn = invisible(m, F * CFrame.new(-3, 0.6, HOUSE.Back - 4), V(2, 0.2, 2), "SpawnPoint") -- inside, clear of the table
	spawn:SetAttribute("PlotId", id)
	spawn:AddTag("HomeSpawn")
	local safe = invisible(m, F * CFrame.new(0, 6, HOUSE.Back), V(HOUSE.W + 1, 11, HOUSE.D + 1), "SafeZone")
	safe:SetAttribute("PlotId", id)
	safe:AddTag("SafeZone")
	-- bamboo fence on the sides and back, open to the alley
	for _, s in { -1, 1 } do
		box(m, F * CFrame.new(s * (LOT_W / 2 - 0.3), 1.5, 2), V(0.3, 3, LOT_D - 4), BAMBOO, Enum.Material.Wood, { Name = "Fence" })
	end
	box(m, F * CFrame.new(0, 1.5, LOT_D / 2 - 0.3), V(LOT_W, 3, 0.3), BAMBOO, Enum.Material.Wood, { Name = "Fence" })
	-- the lot number on a post by the alley
	local post = F * CFrame.new(-LOT_W / 2 + 2, 0, -LOT_D / 2 + 1.5)
	K.cyl(m, post.Position, (post * CFrame.new(0, 5, 0)).Position, 0.35, { Color = Color3.fromRGB(110, 80, 50), Material = Enum.Material.Wood })
	B.sign(m, post * CFrame.new(0, 5.4, 0), 4, 1.4, "LOTE " .. id, Color3.fromRGB(245, 240, 225), Color3.fromRGB(60, 40, 30), { stroke = false })
	m:AddTag("HomePlot")
	m.Parent = parent
	return m
end

------------------------------------------------------------------ build

function M.build()
	local rng = Random.new(101)
	local zone = workspace.Map.Zones.Slums
	local old = zone:FindFirstChild("Build")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Build"
	root.Parent = zone
	local ground = model(root, "Ground")
	local plots = model(root, "Plots")
	local deco = model(root, "Decor")
	local game_ = model(root, "Gameplay")

	-- Eskinitas: two alleys north from the main road, two cross lanes, the riverside boardwalk
	for _, a in ALLEYS do
		flat(ground, a.X0, a.X1, Z0 + 8, ZS, 0.26, GRAVEL, Enum.Material.Pebble, "Eskinita")
	end
	flat(ground, X0 + 8, X1, NORTH_LANE.Z0, NORTH_LANE.Z1, 0.26, GRAVEL, Enum.Material.Pebble, "Eskinita")
	flat(ground, X0 + 8, X1, SOUTH_LANE.Z0, SOUTH_LANE.Z1, 0.26, GRAVEL, Enum.Material.Pebble, "Eskinita")
	flat(ground, X0, X0 + 8, Z0 + 8, ZS, 0.5, Color3.fromRGB(130, 95, 60), Enum.Material.WoodPlanks, "Boardwalk")

	-- Plots: four columns of four, facing the alleys
	local id = 0
	for _, col in COLUMNS do
		for _, z in ROWS do
			id += 1
			local c = at(col.X, z)
			plot(plots, id, CFrame.lookAt(c, c + V(col.Front, 0, 0)), rng)
		end
	end

	-- Purok arches at the alley mouths on the main road
	for _, a in ALLEYS do
		local x = (a.X0 + a.X1) / 2
		City.arch(deco, CFrame.lookAt(at(x, ZS - 1, 0.26), at(x, 200, 0.26)), 10, "PUROK MALIGAYA", "Lv 1 • Slums & Player Plots", Color3.fromRGB(150, 70, 40))
	end

	-- Starter Corner (between the plots and the main road)
	local tindahan = Shops.build(deco, "Tindahan", CFrame.lookAt(at(-535, 44.6), at(-535, 200)), {
		W = 16, D = 14, wall = C.Butter, title = "TINDAHAN", sub = "ni Aling Nena", signBg = Color3.fromRGB(40, 120, 70),
		interior = "store", shopId = "Tindahan", bukasPinto = true, awning = { Color3.fromRGB(40, 120, 70), C.Butter },
	}, rng)
	tindahan:SetAttribute("Guarded", false)
	Plaza.poso(game_, at(-535, 4, 0.26), V(1, 0, 0))
	City.court(deco, CFrame.lookAt(at(-475, 24, 0.26), at(-475, -100, 0.26)), rng)
	-- videoke shed: tin roof on bamboo posts, benches, a TV on a cart, banderitas
	local shed = model(deco, "VideokeShed")
	local sc = CFrame.lookAt(at(-395, 22, 0.26), at(-395, -100, 0.26))
	box(shed, sc * CFrame.new(0, 0.15, 0), V(24, 0.3, 16), C.Concrete, Enum.Material.Concrete)
	for _, sx in { -11, 11 } do
		for _, sz in { -7, 7 } do
			K.cyl(shed, (sc * CFrame.new(sx, 0.3, sz)).Position, (sc * CFrame.new(sx, 10, sz)).Position, 0.6, { Color = BAMBOO, Material = Enum.Material.Wood })
		end
	end
	box(shed, sc * CFrame.new(0, 10.4, 0) * CFrame.Angles(math.rad(5), 0, 0), V(26, 0.4, 18), Color3.fromRGB(150, 90, 60), Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof" })
	box(shed, sc * CFrame.new(0, 2, -6), V(4, 3.4, 2), Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
	box(shed, sc * CFrame.new(0, 5.2, -6), V(5, 3, 0.4), Color3.fromRGB(25, 25, 30))
	box(shed, sc * CFrame.new(0, 5.2, -5.78), V(4.6, 2.6, 0.05), Color3.fromRGB(80, 150, 230), Enum.Material.Neon, { CanCollide = false, Name = "Screen" })
	B.sign(shed, sc * CFrame.new(0, 8.4, -7.6), 10, 1.4, "VIDEOKE • P5/kanta", Color3.fromRGB(180, 40, 90), C.White, { stroke = true })
	for _, z in { 0, 4 } do
		for _, x in { -5, 5 } do
			City.parkBench(shed, (sc * CFrame.new(x, 0.3, z)).Position, sc.LookVector)
		end
	end
	K.bunting(shed, (sc * CFrame.new(-11, 9, -7)).Position, (sc * CFrame.new(11, 9, -7)).Position, 0.8)
	-- laundry, water drums, plants around the corner
	City.laundry(deco, at(-548, -8, 0.26), at(-548, 30, 0.26), 6.4, rng)
	City.laundry(deco, at(-425, 46, 0.26), at(-345, 46, 0.26), 6.4, rng)
	for _, p in { at(-522, 20), at(-505, 46), at(-445, -6), at(-350, -6) } do
		City.waterDrum(deco, p + V(0, 0.26, 0), Color3.fromRGB(40, 90, 190))
	end
	for _, p in { at(-500, 50), at(-447, 50), at(-375, 50), at(-520, -30), at(-400, -160) } do
		Plaza.trashCan(game_, p + V(0, 0.26, 0), "Slums")
	end

	-- North: a small dump (better scavenging) and NPC shacks by the river
	City.heap(deco, at(-478, -210), V(40, 9, 28), rng, true)
	City.heap(deco, at(-395, -218), V(30, 7, 22), rng, false)
	for _, p in { at(-500, -188), at(-455, -190), at(-415, -196), at(-372, -200) } do
		Plaza.trashCan(game_, p + V(0, 0.26, 0), "Tambakan")
	end
	for _, z in { -238, -220, -202, -184 } do
		City.shack(deco, CFrame.lookAt(at(-540, z), at(0, z)), rng)
	end

	-- East strip: NPC shacks facing the Barangay road
	for z = -142, -40, 20 do
		City.shack(deco, CFrame.lookAt(at(-362, z), at(0, z)), rng)
	end
	for z = -146, -36, 20 do
		K.palm(deco, at(-345, z + 10), rng:NextNumber(14, 18), rng)
	end

	-- Laundry strung across the alleys, lamps along them
	for _, a in ALLEYS do
		for _, z in { -121, -61 } do
			City.laundry(deco, at(a.X0 - 0.6, z, 0.26), at(a.X1 + 0.6, z, 0.26), 9, rng)
		end
		for z = -150, 40, 38 do
			K.lamp(deco, at(a.X0 - 0.8, z, 0.26), V(1, 0, 0), 22)
		end
	end

	-- Bangkas in the ilog
	for i, z in { -150, -60, 10 } do
		City.bangka(deco, CFrame.lookAt(at(-582, z, -2.6), at(-582, z + 10, -2.6)), ({ C.Sky, C.Salmon, C.Mint })[i])
	end

	-- Blender bangkas (VehicleKit.luau), when the kit is loaded
	if game:GetService("ServerStorage"):FindFirstChild("VehicleKit") then
		require(script.Parent.VehicleKit).convertVehicles(deco)
	end

	M.buildTemplates()
	return root
end

return M
