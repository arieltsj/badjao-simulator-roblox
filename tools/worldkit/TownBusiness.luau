-- Lv 20 Business District (map rework, 2026-12-14). Build-time only.
--   require(game.ServerStorage.WorldKit.TownBusiness).build()
-- Rebuilds workspace.Map.Zones.Business.Build. Directions follow Town: North = -Z, East = +X.
--
-- East of the river, x 215..478. The avenue (x 350, walks to x 330 / 370), the side street (z -120,
-- walks to z -140 / -100) and the main road (z 80, walks z 58 / 102) split it into six blocks:
--   NW: two office towers on the side street      NE: Skyline Tower (the tallest)
--   W:  fountain park + the Golden Street Stage    E:  Bida Burger, a coffee shop, Bank Tower and
--       plaza (drum performances, mechanic later)      the luxury parking lot (attendant booth)
--   SW: Grand Maligaya Hotel                        SE: The Residences (condo tower)
-- A decorative gate stands at the east end of the main-road bridge (no real gate).

local B = require(script.Parent.BuildKit)
local Shops = require(script.Parent.Shops)
local City = require(script.Parent.City)
local Plaza = require(script.Parent.TownPlaza)
local K, C = B.K, B.C
local box = B.box
local V = Vector3.new

local M = {}

local GOLD = Color3.fromRGB(230, 185, 70)
local DARK = Color3.fromRGB(30, 32, 40)
local PAVE = Color3.fromRGB(215, 210, 200)
local GREEN = Color3.fromRGB(95, 150, 70)

local AVE = { X0 = 330, X1 = 370 } -- avenue including its walks
local SIDE = { Z0 = -140, Z1 = -100 } -- side street including its walks
local MAIN = { Z0 = 58, Z1 = 102 } -- main road including its walks
local XW, XE = 217, 476 -- river bank, east wall

local function at(x, z, y)
	return V(x, y or 0, z)
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function pad(parent, x0, x1, z0, z1, color, material, name)
	return box(parent, CFrame.new((x0 + x1) / 2, 0.15, (z0 + z1) / 2), V(x1 - x0, 0.3, z1 - z0), color, material or Enum.Material.Pavement, { Name = name or "Paving" })
end

local function facing(pos: Vector3, dir: Vector3)
	return CFrame.lookAt(pos, pos + dir)
end

------------------------------------------------------------------ the bridge gate

local function gate(parent)
	local m = model(parent, "BusinessGate")
	local x = 222
	for _, z in { 54, 106 } do
		box(m, CFrame.new(x, 13, z), V(4, 26, 4), C.White, Enum.Material.Marble, { Name = "Pillar" })
		box(m, CFrame.new(x, 26.6, z), V(5, 1.2, 5), GOLD, Enum.Material.Metal)
		box(m, CFrame.new(x, 1, z), V(5.4, 2, 5.4), GOLD:Lerp(DARK, 0.5), Enum.Material.Marble)
		K.part(m, { Shape = Enum.PartType.Ball, Size = V(2.4, 2.4, 2.4), CFrame = CFrame.new(x, 28.4, z), Color = GOLD, Material = Enum.Material.Metal })
	end
	box(m, CFrame.new(x, 23, 80), V(3, 5, 56), DARK, Enum.Material.Metal, { Name = "Beam" })
	box(m, CFrame.new(x, 25.7, 80), V(3.4, 0.6, 56.6), GOLD, Enum.Material.Metal, { CanCollide = false })
	box(m, CFrame.new(x, 20.3, 80), V(3.4, 0.6, 56.6), GOLD, Enum.Material.Metal, { CanCollide = false })
	for _, d in { -1, 1 } do
		B.sign(m, facing(at(x + d * 1.7, 80, 23), V(d, 0, 0)), 40, 3.6, "MALIGAYA BUSINESS DISTRICT", DARK, GOLD, { sub = "Lv 20 • Welcome!", light = true })
	end
	return m
end

------------------------------------------------------------------ Golden Street Stage

local function goldenStage(parent)
	local m = model(parent, "GoldenStreetStage")
	-- faces east (toward the audience and the avenue); stage front edge at x 246
	local cf = facing(at(246, -12), V(1, 0, 0))
	local W, D, Hs = 34, 16, 3.2
	local function sl(x, y, z)
		return cf * CFrame.new(x, y, z) -- local -Z = toward the audience
	end
	box(m, sl(0, Hs / 2, D / 2), V(W, Hs, D), DARK, Enum.Material.Marble, { Name = "Deck" })
	box(m, sl(0, Hs + 0.1, D / 2), V(W, 0.2, D), Color3.fromRGB(120, 30, 40), Enum.Material.Fabric, { Name = "Carpet" })
	box(m, sl(0, Hs - 0.4, -0.05), V(W + 0.4, 0.8, 0.4), GOLD, Enum.Material.Metal, { CanCollide = false, Name = "Edge" })
	for i = 1, 3 do
		box(m, sl(0, (Hs / 4) * i - Hs / 8, -(4 - i) * 1.2 + 0.6), V(12, Hs / 4 * i, 1.2), PAVE, Enum.Material.Marble, { Name = "Step" })
	end
	-- back wall with the name, gold columns, truss with spotlights
	box(m, sl(0, Hs + 8, D + 0.4), V(W, 16, 0.8), Color3.fromRGB(60, 20, 30), Enum.Material.Fabric, { Name = "Backdrop" })
	B.sign(m, sl(0, Hs + 12.4, D - 0.3), 24, 3.4, "GOLDEN STREET STAGE", DARK, GOLD, { sub = "Tugtugan sa Business District", light = true })
	for _, x in { -W / 2, W / 2 } do
		box(m, sl(x, (Hs + 18) / 2, D / 2), V(1.6, Hs + 18, 1.6), GOLD, Enum.Material.Metal, { Name = "Column" })
	end
	box(m, sl(0, Hs + 18, 0.8), V(W + 1.6, 1.4, 1.4), Color3.fromRGB(70, 70, 75), Enum.Material.DiamondPlate, { Name = "Truss" })
	box(m, sl(0, Hs + 18, D / 2), V(1.4, 1.4, D), Color3.fromRGB(70, 70, 75), Enum.Material.DiamondPlate, { CanCollide = false })
	for i = -2, 2 do
		local lamp = box(m, sl(i * 6, Hs + 16.8, 1) * CFrame.Angles(math.rad(-40), 0, 0), V(1.4, 1.4, 2), DARK, Enum.Material.Metal, { CanCollide = false, Name = "Spot" })
		local l = Instance.new("SpotLight")
		l.Angle = 45
		l.Brightness = 2
		l.Range = 30
		l.Color = Color3.fromRGB(255, 225, 160)
		l.Face = Enum.NormalId.Front
		l.Parent = lamp
	end
	for _, x in { -W / 2 + 2.5, W / 2 - 2.5 } do
		box(m, sl(x, Hs + 2.6, 2.5), V(3, 5, 2.4), Color3.fromRGB(25, 25, 28), nil, { Name = "Speaker" })
		K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.2, 2, 2), CFrame = sl(x, Hs + 3.3, 1.25) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(70, 70, 75), CanCollide = false })
	end
	-- the performance spot (for the drum performance mechanic later)
	local mark = box(m, sl(0, Hs + 0.25, D / 2 - 2), V(8, 0.1, 8), GOLD, Enum.Material.Neon, { CanCollide = false, Transparency = 0.4, Name = "PerformSpot" })
	mark:AddTag("GoldenStreetStage")
	K.disc(m, sl(0, Hs + 0.22, D / 2 - 2).Position, 9, 0.1, { Color = GOLD:Lerp(C.White, 0.3), Material = Enum.Material.Metal, CanCollide = false })
	return m
end

------------------------------------------------------------------ West block: park + stage plaza

local function westBlock(parent, rng)
	local w = model(parent, "WestBlock")
	-- stage plaza (z -60..58) and the fountain park (z -100..-60)
	pad(w, XW, AVE.X0, -64, MAIN.Z0, PAVE, Enum.Material.Pavement, "StagePlaza")
	-- golden inlay rings in front of the stage
	for i, r in { 30, 18 } do
		K.disc(w, at(272, -12, 0.31 + i * 0.01), r, 0.05, { Color = if i == 2 then GOLD else GOLD:Lerp(PAVE, 0.6), Material = Enum.Material.Metal, CanCollide = false })
	end
	goldenStage(w)
	-- bleacher steps across the plaza facing the stage
	for i = 0, 2 do
		box(w, CFrame.new(300 + i * 2.4, 0.6 + i * 0.9, -12), V(2.4, 1.2 + i * 1.8, 40), PAVE:Lerp(DARK, 0.1), Enum.Material.Concrete, { Name = "Bleacher" })
	end
	for z = -28, 4, 8 do
		City.bench(w, at(304.8, z, 4.8), V(-1, 0, 0))
	end
	for _, z in { -48, 24 } do
		for x = 300, 322, 22 do
			Plaza.planter(w, at(x, z, 0.3), rng)
		end
	end
	-- the park: grass, a fountain, hedges and benches
	box(w, CFrame.new((XW + AVE.X0) / 2, 0.2, -82), V(AVE.X0 - XW - 4, 0.4, 32), GREEN, Enum.Material.Grass, { Name = "ParkGrass" })
	City.fountain(w, at(275, -82, 0.4), 18)
	for _, x in { 240, 310 } do
		K.roundTree(w, at(x, -82, 0.4), rng:NextNumber(1, 1.2), rng)
	end
	for _, x in { 258, 292 } do
		box(w, CFrame.new(x, 1.4, -96), V(14, 2, 2), Color3.fromRGB(60, 120, 60), Enum.Material.LeafyGrass, { Name = "Hedge" })
		box(w, CFrame.new(x, 1.4, -68), V(14, 2, 2), Color3.fromRGB(60, 120, 60), Enum.Material.LeafyGrass, { Name = "Hedge" })
	end
	for _, d in { -1, 1 } do
		City.parkBench(w, at(275 + d * 14, -82, 0.4), V(-d, 0, 0))
	end
	for _, p in { at(300, -40), at(226, 40), at(326, 50) } do
		Plaza.trashCan(w, p + V(0, 0.3, 0), "Business")
	end
	return w
end

------------------------------------------------------------------ East block: shops, Bank Tower, luxury parking

local function eastBlock(parent, rng)
	local e = model(parent, "EastBlock")
	pad(e, AVE.X1, XE, SIDE.Z1, MAIN.Z0, PAVE, Enum.Material.Pavement, "Paving")
	-- shops along the avenue (fronts face west)
	Shops.build(e, "BidaBurger", facing(at(385, -80), V(-1, 0, 0)), {
		W = 30, D = 26, wall = Color3.fromRGB(250, 240, 220), trim = Color3.fromRGB(200, 40, 40), roof = "flat",
		title = "BIDA BURGER", sub = "Burger • Fries • Meals", signBg = Color3.fromRGB(200, 40, 40), signFg = C.Butter,
		shopId = "BidaBurger", guard = true, doorSide = "right", interior = "eatery", awning = { Color3.fromRGB(200, 40, 40), C.Butter },
		menu = { title = "BIDA MENU", lines = { "Burger ........ P45", "Cheesy Fries .. P35", "Burger Meal ... P99", "Fast Food ..... P120" } },
	}, rng)
	Shops.build(e, "BarakoCoffee", facing(at(385, -44), V(-1, 0, 0)), {
		W = 30, D = 26, wall = Color3.fromRGB(70, 50, 40), trim = Color3.fromRGB(200, 160, 110), roof = "flat",
		title = "BARAKO & CO.", sub = "Kape • Pastries", signBg = Color3.fromRGB(40, 30, 25), signFg = Color3.fromRGB(230, 200, 150),
		guard = true, doorSide = "right", interior = "eatery", awning = { Color3.fromRGB(40, 30, 25), Color3.fromRGB(230, 200, 150) },
	}, rng)
	City.tower(e, "BankTower", facing(at(444, -66), V(0, 0, -1)), {
		W = 40, D = 36, floors = 11, title = "BANCO MALIGAYA", lobbySub = "Tower One", glass = Color3.fromRGB(90, 140, 120), wall = Color3.fromRGB(215, 220, 215), trim = DARK,
		signBg = DARK, signFg = GOLD,
	})
	-- luxury parking: entrance from the main road
	local lot = B.parking(e, CFrame.new(424, 0.3, 18) * CFrame.Angles(0, math.pi, 0), 8, 2)
	lot.Name = "LuxuryParking"
	City.arch(e, facing(at(392, 54, 0.3), V(0, 0, 1)), 18, "LUXURY PARKING", "Valet • Bantay 24/7", DARK)
	for x = 380, 470, 18 do
		K.lamp(e, at(x, -19, 0.3), V(0, 0, 1), 24)
	end
	for x = 416, 470, 18 do
		K.lamp(e, at(x, 55, 0.3), V(0, 0, -1), 24)
	end
	return e
end

------------------------------------------------------------------ towers

local function towers(parent, rng)
	local t = model(parent, "Towers")
	-- NW: two office towers on the side street
	pad(t, XW, AVE.X0, -246, SIDE.Z0, PAVE, Enum.Material.Pavement, "NWPaving")
	City.tower(t, "CorporateCenter", facing(at(248, -196), V(0, 0, 1)), {
		W = 40, D = 40, floors = 13, title = "MALIGAYA CORPORATE CENTER", lobbySub = "Lobby", glass = Color3.fromRGB(100, 160, 210), trim = Color3.fromRGB(60, 70, 90),
	})
	City.tower(t, "SunriseTower", facing(at(302, -196), V(0, 0, 1)), {
		W = 40, D = 40, floors = 15, title = "SUNRISE TOWER", lobbySub = "Offices", glass = Color3.fromRGB(140, 170, 200), wall = Color3.fromRGB(240, 235, 225), trim = Color3.fromRGB(180, 120, 60),
		signBg = Color3.fromRGB(180, 120, 60),
	})
	-- NE: Skyline Tower, the tallest, with a fountain court
	pad(t, AVE.X1, XE, -246, SIDE.Z0, PAVE, Enum.Material.Pavement, "NEPaving")
	City.tower(t, "SkylineTower", facing(at(424, -200), V(0, 0, 1)), {
		W = 48, D = 48, floors = 18, title = "SKYLINE TOWER", lobbySub = "The tallest in Maligaya", glass = Color3.fromRGB(80, 130, 190), trim = DARK, signBg = DARK, signFg = GOLD,
	})
	City.fountain(t, at(424, -158, 0.3), 14)
	-- SW: Grand Maligaya Hotel facing the main road
	pad(t, XW, AVE.X0, MAIN.Z1, 246, PAVE, Enum.Material.Pavement, "SWPaving")
	City.tower(t, "GrandHotel", facing(at(272, 150), V(0, 0, -1)), {
		W = 56, D = 40, floors = 14, title = "GRAND MALIGAYA HOTEL", lobbySub = "★★★★★", glass = Color3.fromRGB(170, 140, 90), wall = Color3.fromRGB(245, 235, 215), trim = Color3.fromRGB(150, 100, 50),
		signBg = Color3.fromRGB(120, 30, 40), signFg = GOLD,
	})
	-- hotel driveway flags and a doorman's podium
	for i, dx in { -22, -13, 13, 22 } do
		local p = at(272 + dx, 118, 0.3)
		K.cyl(t, p, p + V(0, 18, 0), 0.3, { Color = C.White, Material = Enum.Material.Metal })
		box(t, CFrame.new(p + V(1.6, 16, 0)), V(3, 2, 0.1), ({ Color3.fromRGB(40, 70, 170), Color3.fromRGB(200, 40, 50), GOLD, Color3.fromRGB(40, 140, 80), C.White })[i], Enum.Material.Fabric, { CanCollide = false })
	end
	for _, x in { 240, 304 } do
		Plaza.planter(t, at(x, 196, 0.3), rng)
	end
	-- SE: The Residences facing the avenue, with a garden
	pad(t, AVE.X1, XE, MAIN.Z1, 246, PAVE, Enum.Material.Pavement, "SEPaving")
	City.tower(t, "TheResidences", facing(at(430, 176), V(-1, 0, 0)), {
		W = 44, D = 44, floors = 16, title = "THE RESIDENCES", lobbySub = "Condominium", glass = Color3.fromRGB(120, 170, 190), wall = Color3.fromRGB(235, 230, 240), trim = Color3.fromRGB(90, 80, 120),
		signBg = Color3.fromRGB(90, 80, 120),
	})
	box(t, CFrame.new(423, 0.35, 124), V(100, 0.3, 30), GREEN, Enum.Material.Grass, { Name = "Garden" })
	for x = 385, 465, 20 do
		K.roundTree(t, at(x, 124, 0.5), rng:NextNumber(0.9, 1.15), rng)
	end
	box(t, CFrame.new(423, 0.35, 230), V(100, 0.3, 26), GREEN, Enum.Material.Grass, { Name = "Garden" })
	for x = 385, 465, 20 do
		K.palm(t, at(x, 230, 0.5), rng:NextNumber(16, 20), rng)
	end
	return t
end

------------------------------------------------------------------ street furniture

local function streets(parent, rng)
	local s = model(parent, "StreetDecor")
	local function avoid(v, ranges)
		for _, r in ranges do
			if v > r[1] and v < r[2] then
				return true
			end
		end
		return false
	end
	-- avenue walks: lamps facing the road
	for z = -232, 232, 36 do
		if not avoid(z, { { SIDE.Z0 - 6, SIDE.Z1 + 6 }, { MAIN.Z0 - 6, MAIN.Z1 + 6 } }) then
			K.lamp(s, at(AVE.X0 + 2, z, 0.6), V(1, 0, 0), 28)
			K.lamp(s, at(AVE.X1 - 2, z, 0.6), V(-1, 0, 0), 28)
		end
	end
	-- side street and main road walks
	for x = 240, 470, 36 do
		if not avoid(x, { { AVE.X0 - 6, AVE.X1 + 6 } }) then
			for _, w in { { SIDE.Z0 + 2, 1 }, { SIDE.Z1 - 2, -1 }, { MAIN.Z0 + 2, 1 }, { MAIN.Z1 - 2, -1 } } do
				K.lamp(s, at(x, w[1], 0.6), V(0, 0, w[2]), 28)
			end
		end
	end
	-- trees on the block edges along the avenue, trash cans at the corners
	for z = -220, 230, 36 do
		local zz = z + 18
		if not avoid(zz, { { SIDE.Z0 - 10, SIDE.Z1 + 10 }, { MAIN.Z0 - 10, MAIN.Z1 + 10 }, { -100, 58 } }) then
			K.roundTree(s, at(AVE.X0 - 4, zz, 0.3), rng:NextNumber(0.8, 1), rng)
			K.roundTree(s, at(AVE.X1 + 4, zz, 0.3), rng:NextNumber(0.8, 1), rng)
		end
	end
	for _, p in { at(326, -144), at(374, -144), at(326, -96), at(374, 106), at(326, 106), at(238, -144) } do
		Plaza.trashCan(s, p + V(0, 0.3, 0), "Business")
	end
	return s
end

------------------------------------------------------------------ build

function M.build()
	local rng = Random.new(2020)
	local zone = workspace.Map.Zones.Business
	local old = zone:FindFirstChild("Build")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Build"
	root.Parent = zone
	gate(root)
	westBlock(root, rng)
	task.wait()
	eastBlock(root, rng)
	task.wait()
	towers(root, rng)
	task.wait()
	streets(root, rng)
	return root
end

return M
