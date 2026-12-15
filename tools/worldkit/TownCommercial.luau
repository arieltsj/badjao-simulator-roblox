-- Lv 15 Commercial Strip & VIP Parking (map rework, 2026-12-14). Build-time only.
--   require(game.ServerStorage.WorldKit.TownCommercial).build()
-- Rebuilds workspace.Map.Zones.Commercial.Build. Directions follow Town: North = -Z, East = +X.
--
-- Commercial x -158..170, z 100..248 (south of the main road; the highway sidewalk to the west, the
-- river to the east, the perimeter wall to the south). North to south:
--   curbside parking slots in the main road's parking lane (Bantay-Kotse, later)
--   Row A storefronts facing the main road, then a driveway, Sangla, E-Load and JELLYBIG
--   the Paseo (a pedestrian lane with string lights) | JellyBig's terrace with the mascot
--   Row B shops facing the Paseo, with a lane through to the back
--   Shoppers' parking (replaced the back alley and the Tiangge, user 2026-12-15; rebuild it alone with
--   M.rebuildBackLot()) | VIP parking lot with the attendant booth
-- Guarded shops (*) have a door guard and no Bukas Pinto: Bangko, Botika, Suki Mart, Gadget Hub,
-- Sangla, JellyBig, KwikMart, Padala.
-- Tags: ShopShelf (Value: guarded shops 20, open shops 6) for shoplifting later,
-- CurbParking (Index; LookVector = the way a parked car faces), ParkingStall/ParkingBooth (the VIP lot),
-- plus Shops.build's BukasPintoDoor, GuardSpot, ShopCounter, VendorSpot, SafeZone, NPC spots.

local B = require(script.Parent.BuildKit)
local Town = require(script.Parent.Town)
local Shops = require(script.Parent.Shops)
local City = require(script.Parent.City)
local Plaza = require(script.Parent.TownPlaza)
local SK = require(script.Parent.StreetKit)
local K, C = B.K, B.C
local box = B.box
local V = Vector3.new

local M = {}

local L = Town.L
local X0 = L.Hwy.X + L.Hwy.Road / 2 + L.Hwy.Walk -- -158
local X1 = L.EastRiver.X0 -- 170
local Z1 = L.Z1 - L.Wall.T / 2 -- 248, inner face of the south wall
local PARK_Z0 = L.Main.Z + L.Main.Road / 2 -- 92, parking lane
local PARK_Z1 = PARK_Z0 + L.Main.Park -- 100
local WALK_Z1 = PARK_Z1 + L.Main.Walk -- 110, back of the sidewalk
local ROW_A = 112 -- front face of Row A
local PASEO = { Z0 = 140, Z1 = 154 }
local ROW_B = 156 -- front face of Row B
local ALLEY = { Z0 = 178, Z1 = 190 }
local DRIVE = { X0 = 58, X1 = 76 } -- driveway from the main road to the lots
local VIP = { X0 = 78, X1 = 166, Z0 = 178, Z1 = 246 }
local SHELF_VALUE = { Guarded = 20, Open = 6 }

local RED = Color3.fromRGB(215, 35, 40)
local YELLOW = Color3.fromRGB(255, 200, 30)
local PAVER = Color3.fromRGB(200, 190, 175)
local cylY = Plaza.cylY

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
	return box(parent, CFrame.new((x0 + x1) / 2, y / 2, (z0 + z1) / 2), V(x1 - x0, y, z1 - z0), color, material or Enum.Material.Pavement, { Name = name or "Paving" })
end

local function marker(parent, cf: CFrame, size: Vector3, name: string, tag: string)
	local p = box(parent, cf, size, Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = name,
	})
	p:AddTag(tag)
	return p
end

-- Warm bulbs hanging on a sagging wire between a and b.
local function stringLights(parent, a: Vector3, b: Vector3, sag: number)
	local m = model(parent, "StringLights")
	local n = math.max(2, math.floor((b - a).Magnitude / 2.2))
	local prev = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - V(0, sag * 4 * t * (1 - t), 0)
		K.part(m, { Size = V(0.06, 0.06, (p - prev).Magnitude), CFrame = CFrame.lookAt((prev + p) / 2, p), Color = Color3.fromRGB(40, 40, 40), CanCollide = false, CastShadow = false })
		if i < n then
			K.part(m, { Shape = Enum.PartType.Ball, Size = V(0.5, 0.5, 0.5), CFrame = CFrame.new(p - V(0, 0.3, 0)), Color = Color3.fromRGB(255, 220, 150), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		end
		prev = p
	end
	if SK.ready() then
		SK.convertStringLights(m)
	end
	return m
end

local function tagShelves(m: Instance, value: number)
	for _, d in m:GetDescendants() do
		if d:IsA("Model") and d.Name == "Shelf" then
			d:AddTag("ShopShelf")
			d:SetAttribute("Value", value)
		end
	end
end

-- Builds a row of shops left to right (west to east) with their fronts on z = frontZ, facing north.
-- Each entry: { name, W, spec } or { gap = n }.
local function row(parent, x0: number, frontZ: number, D: number, entries, rng)
	local x = x0
	for _, e in entries do
		if e.gap then
			x += e.gap
		else
			local name, W, spec = e[1], e[2], e[3]
			spec.W, spec.D = W, spec.D or D
			local c = at(x + W / 2, frontZ + spec.D / 2 + B.T / 2)
			local m = Shops.build(parent, name, CFrame.lookAt(c, c - Vector3.zAxis), spec, rng)
			tagShelves(m, if spec.guard then SHELF_VALUE.Guarded else SHELF_VALUE.Open)
			m:SetAttribute("Guarded", spec.guard == true)
			x += W + 2
		end
	end
end

------------------------------------------------------------------ JellyBig

-- "Jelly", JellyBig's own mascot: a cheerful red jelly with a yellow cap, waving. cf = feet, facing out.
local function jelly(parent, cf: CFrame, s: number, caption: string?)
	local m = model(parent, "JellyMascot")
	local function ball(offset: Vector3, size: Vector3, color: Color3, mat)
		return K.part(m, { Shape = Enum.PartType.Ball, Size = size * s, CFrame = cf * CFrame.new(offset * s), Color = color, Material = mat or Enum.Material.SmoothPlastic, CanCollide = false })
	end
	local function part(offset: CFrame, size: Vector3, color: Color3, shape)
		return K.part(m, { Shape = shape or Enum.PartType.Block, Size = size * s, CFrame = cf * CFrame.new(offset.Position * s) * offset.Rotation, Color = color, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end
	-- pedestal
	cylY(m, (cf * CFrame.new(0, 0.8, 0)).Position, 6 * s, 1.6, YELLOW, Enum.Material.SmoothPlastic, { CanCollide = true })
	local base = cf * CFrame.new(0, 1.6, 0)
	cf = base
	-- feet, body (a wobbly jelly dome), shiny highlight, belly
	ball(V(-1.1, 0.4, -0.3), V(1.8, 0.9, 2.4), YELLOW)
	ball(V(1.1, 0.4, -0.3), V(1.8, 0.9, 2.4), YELLOW)
	local body = ball(V(0, 3.2, 0), V(5.2, 5.8, 5), RED)
	body.Name = "Body"
	part(CFrame.new(0, 1.2, 0), V(5.4, 1.6, 5.2), RED, Enum.PartType.Cylinder).CFrame = base * CFrame.new(0, 1.2 * s, 0) * CFrame.Angles(0, 0, math.rad(90))
	ball(V(-1.2, 4.8, -1.6), V(0.9, 1.4, 0.6), Color3.fromRGB(255, 170, 170), Enum.Material.Neon)
	ball(V(0, 2.4, -1.9), V(3, 2.6, 1.4), Color3.fromRGB(255, 235, 200))
	-- face: eyes with pupils, rosy cheeks, a big smile
	for _, sx in { -0.8, 0.8 } do
		ball(V(sx, 4.4, -2.2), V(1.3, 1.6, 0.6), Color3.new(1, 1, 1))
		ball(V(sx * 1.05, 4.3, -2.5), V(0.6, 0.8, 0.3), Color3.fromRGB(30, 30, 35))
		ball(V(sx * 1.05 - 0.12, 4.55, -2.62), V(0.2, 0.2, 0.1), Color3.new(1, 1, 1))
		ball(V(sx * 1.9, 3.6, -1.95), V(0.8, 0.5, 0.3), Color3.fromRGB(255, 130, 150))
	end
	for i = -3, 3 do
		local a = math.rad(i * 18)
		ball(V(math.sin(a) * 1.1, 3.3 - math.cos(a) * 0.45 + 0.45, -2.45 + math.abs(math.sin(a)) * 0.2), V(0.32, 0.32, 0.3), Color3.fromRGB(120, 20, 25))
	end
	-- yellow cap with a red "J" badge
	part(CFrame.new(0, 6.2, 0) * CFrame.Angles(0, 0, math.rad(90)), V(1.2, 3.8, 3.8), YELLOW, Enum.PartType.Cylinder)
	part(CFrame.new(0, 5.75, -1.9) * CFrame.Angles(math.rad(-12), 0, 0), V(3.2, 0.25, 1.6), YELLOW)
	ball(V(0, 6.6, 0), V(0.9, 0.9, 0.9), Color3.new(1, 1, 1))
	local badge = part(CFrame.new(0, 6.2, -1.92), V(1, 1, 0.1), RED)
	K.label(badge, Enum.NormalId.Front, "J", YELLOW, Enum.Font.LuckiestGuy)
	-- arms: the right one waving, white gloves
	for _, sx in { -1, 1 } do
		local shoulder = V(sx * 2.4, 3.4, 0)
		local hand = if sx > 0 then V(3.6, 5.6, -0.6) else V(-3.2, 2, -0.6)
		local a, b = (cf * CFrame.new(shoulder * s)).Position, (cf * CFrame.new(hand * s)).Position
		K.cyl(m, a, b, 0.9 * s, { Color = RED, CanCollide = false })
		ball(hand, V(1.3, 1.3, 1.3), Color3.new(1, 1, 1))
	end
	if caption then
		B.sign(m, base * CFrame.new(0, -0.8, -3 * s - 0.1), 5 * s, 0.9, caption, RED, YELLOW, { stroke = true })
	end
	return m
end

local function jellyBig(parent, rng)
	local W, D = 49, 36
	local c = at(117 + W / 2, ROW_A + D / 2 + B.T / 2)
	local cf = CFrame.lookAt(c, c - Vector3.zAxis)
	local m = Shops.build(parent, "JellyBig", cf, {
		W = W, D = D, floors = 2, H = 12, wall = RED, trim = YELLOW, roof = "flat",
		title = "JellyBig", sub = "Langhap-Sarap na Saya!", signBg = YELLOW, signFg = RED, subColor = RED,
		awning = { YELLOW, RED }, counterColor = RED, interior = "eatery", food = "meal",
		shopId = "JellyBig", guard = true,
		menu = { title = "JELLYBIG MENU", lines = { "Crispy JellyChicken + Rice ... P99", "Sweet-Style Spaghetti ... P65", "Big Jelly Burger ... P55", "Fries & Peach Mango Pie ... P45" } },
	}, rng)
	tagShelves(m, SHELF_VALUE.Guarded)
	m:SetAttribute("Guarded", true)
	-- yellow stripe bands and a giant rooftop sign with the mascot beside it
	local top = 24
	box(m, cf * CFrame.new(0, top + 0.5, 0), V(W + 1.2, 1, D + 1.2), YELLOW, nil, { Name = "Parapet" })
	box(m, cf * CFrame.new(-3, top + 4.6, 4), V(32, 8.4, 1.2), Color3.fromRGB(60, 60, 65), Enum.Material.Metal, { Name = "SignFrame" })
	B.sign(m, cf * CFrame.new(-3, top + 4.6, 3.3), 30, 7.6, "JellyBig", RED, YELLOW, { light = true, font = Enum.Font.LuckiestGuy })
	jelly(m, cf * CFrame.new(W / 2 - 4.5, top + 1, 2) * CFrame.Angles(0, math.rad(-15), 0), 1.6)
	-- the back wall faces the terrace and the VIP lot: a second sign there
	B.sign(m, cf * CFrame.new(0, 17, D / 2 + B.T / 2 + 0.35) * CFrame.Angles(0, math.pi, 0), 26, 4.4, "JellyBig", YELLOW, RED, { sub = "Party Terrace • Dine-in", light = true })
	-- big mascot face medallion on the facade's corner (2nd floor)
	local med = cf * CFrame.new(-W / 2 + 6, 18, -D / 2 - 0.9)
	K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.6, 8, 8), CFrame = med * CFrame.Angles(0, math.rad(90), 0), Color = YELLOW, CanCollide = false })
	K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.7, 6.6, 6.6), CFrame = med * CFrame.new(0, 0, -0.1) * CFrame.Angles(0, math.rad(90), 0), Color = RED, CanCollide = false })
	for _, sx in { -1.2, 1.2 } do
		K.part(m, { Shape = Enum.PartType.Ball, Size = V(1.6, 2, 0.6), CFrame = med * CFrame.new(sx, 0.8, -0.5), Color = Color3.new(1, 1, 1), CanCollide = false })
		K.part(m, { Shape = Enum.PartType.Ball, Size = V(0.7, 1, 0.4), CFrame = med * CFrame.new(sx, 0.7, -0.75), Color = Color3.fromRGB(30, 30, 35), CanCollide = false })
	end
	box(m, med * CFrame.new(0, -1.4, -0.5), V(3, 0.4, 0.3), Color3.fromRGB(120, 20, 25), nil, { CanCollide = false })
	return m
end

------------------------------------------------------------------ build

-- The lane through Row B (x -39..-25) from the Paseo to the shoppers' parking, with an arch.
local LANE_X = -32
local function parkingLane(ground, deco)
	flat(ground, LANE_X - 7, LANE_X + 7, ROW_B, ALLEY.Z0, 0.3, PAVER, nil, "ParkingLane")
	City.arch(deco, CFrame.lookAt(at(LANE_X, ROW_B + 1, 0.3), at(LANE_X, 0, 0.3)), 10, "PARKING", "Shoppers' Parking", Color3.fromRGB(25, 25, 30))
end

-- Shoppers' parking behind Row B, from the highway side to the driveway: two rows of stalls like the
-- VIP lot (same depth, z 178..246), the attendant booth and an arch at the driveway entrance, and
-- the four trash cans (scavenging) at its corners.
local function backLot(root, game_)
	local cols = math.floor((DRIVE.X0 - X0 - 12) / 12) -- 17
	local W = cols * 12 + 4
	local cx, cz = X0 + 4 + W / 2, (VIP.Z0 + VIP.Z1) / 2
	local lot = B.parking(root, CFrame.new(cx, 0, cz), cols, 2)
	lot.Name = "ShoppersParking"
	for _, stall in lot:GetChildren() do
		if stall.Name == "ParkingStall" then
			stall:SetAttribute("Lot", "Shoppers")
		end
	end
	-- asphalt between the lot and the driveway
	box(lot, CFrame.new((cx + W / 2 + DRIVE.X0) / 2, 0.08, cz), V(DRIVE.X0 - cx - W / 2 + 0.2, 0.16, VIP.Z1 - VIP.Z0), C.Asphalt, Enum.Material.Asphalt, { Name = "Lot" })
	City.arch(lot, CFrame.lookAt(at(DRIVE.X0 - 1, cz, 0), at(200, cz, 0)), 22, "PAY PARKING", "Para sa mga Mamimili", Color3.fromRGB(25, 25, 30))
	for _, p in { at(X0 + 2, VIP.Z0 + 3), at(X0 + 2, VIP.Z1 - 3), at(DRIVE.X0 - 2, VIP.Z0 + 4), at(DRIVE.X0 - 2, VIP.Z1 - 3) } do
		Plaza.trashCan(game_, p, "Commercial")
	end
	return lot
end

-- Rebuild only the shoppers' parking and the lane arch (clears whatever stands in the back strip).
function M.rebuildBackLot()
	local root = workspace.Map.Zones.Commercial.Build
	local function inStrip(c)
		local cf
		if c:IsA("Model") then cf = c:GetBoundingBox() elseif c:IsA("BasePart") then cf = c.CFrame else return false end
		return cf.X > X0 - 2 and cf.X < DRIVE.X0 and cf.Z > ALLEY.Z0 - 2 and cf.Z < Z1 + 2
	end
	for _, name in { "Tiangge", "ShoppersParking" } do
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	for _, name in { "Ground", "Decor", "Gameplay" } do
		for _, c in root[name]:GetChildren() do
			if inStrip(c) then
				c:Destroy()
			end
		end
	end
	-- the lane and its arch (they said TIANGGE)
	for _, c in root.Ground:GetChildren() do
		if c.Name == "TianggeLane" or c.Name == "ParkingLane" then
			c:Destroy()
		end
	end
	for _, c in root.Decor:GetChildren() do
		local cf = if c:IsA("Model") then c:GetBoundingBox() else nil
		if cf and math.abs(cf.X - LANE_X) < 4 and math.abs(cf.Z - (ROW_B + 1)) < 4 then
			c:Destroy()
		end
	end
	parkingLane(root.Ground, root.Decor)
	local lot = backLot(root, root.Gameplay)
	local shopping = root:FindFirstChild("ShoppersParking")
	if shopping and game:GetService("ServerStorage"):FindFirstChild("ShopKit") then
		require(script.Parent.ShopKit).convertLot(shopping)
	end
	return lot
end

function M.build()
	local rng = Random.new(1515)
	local zone = workspace.Map.Zones.Commercial
	local old = zone:FindFirstChild("Build")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Build"
	root.Parent = zone
	local ground = model(root, "Ground")
	local shopsA = model(root, "RowA")
	local shopsB = model(root, "RowB")
	local deco = model(root, "Decor")
	local game_ = model(root, "Gameplay")

	-- Curbside parallel parking in the main road's parking lane (cars face east, the lane's direction)
	local idx = 0
	for _, r in { { -146, DRIVE.X0 - 2 }, { DRIVE.X1 + 2, 166 } } do
		local n = math.floor((r[2] - r[1]) / 20)
		for i = 0, n - 1 do
			idx += 1
			local x = r[1] + i * 20 + 10
			local zc = (PARK_Z0 + PARK_Z1) / 2
			local stall = marker(game_, CFrame.lookAt(at(x, zc, 0.2), at(x + 10, zc, 0.2)), V(7, 0.2, 18), "CurbStall", "CurbParking")
			stall:SetAttribute("Index", idx)
			for _, ex in { x - 10, x + 10 } do
				box(ground, CFrame.new(ex, 0.13, zc), V(0.35, 0.05, PARK_Z1 - PARK_Z0 - 1), Color3.fromRGB(245, 245, 245), nil, { CanCollide = false, CastShadow = false, Name = "StallLine" })
			end
		end
	end
	-- Driveway: across the sidewalk (a dropped curb) and down to the lots
	flat(ground, DRIVE.X0, DRIVE.X1, PARK_Z1, 225, 0.2, C.Asphalt, Enum.Material.Asphalt, "Driveway")
	for i = 0, 4 do
		box(ground, CFrame.new(DRIVE.X0 + 2 + i * 3.5, 0.22, (PASEO.Z0 + PASEO.Z1) / 2), V(1.6, 0.05, PASEO.Z1 - PASEO.Z0 - 2), Color3.fromRGB(245, 245, 245), nil, { CanCollide = false, CastShadow = false, Name = "Zebra" })
	end
	-- Sidewalk lamps and trash cans
	for x = -140, 160, 30 do
		if x < DRIVE.X0 - 4 or x > DRIVE.X1 + 4 then
			K.lamp(deco, at(x, PARK_Z1 + 1.5, 0.6), V(0, 0, -1), 24)
		end
	end
	for _, x in { -128, -40, 46, 112 } do
		Plaza.trashCan(game_, at(x, WALK_Z1 - 1.8, 0.6), "Commercial")
	end

	-- Row A: storefronts facing the main road
	row(shopsA, -155, ROW_A, 26, {
		{ "Bangko", 26, { floors = 2, wall = C.Cream, trim = Color3.fromRGB(30, 60, 120), title = "BANGKO MALIGAYA", sub = "Savings • Remittance • ATM", shopId = "Bangko", signBg = Color3.fromRGB(30, 60, 120), signFg = C.Butter, interior = "bank", guard = true, awning = false } },
		{ "Panaderia", 20, { wall = C.Butter, title = "PANADERIA", sub = "Pandesal • Ensaymada • Monay", signBg = Color3.fromRGB(150, 90, 40), interior = "bakery", food = "bread", bukasPinto = true, awning = { Color3.fromRGB(150, 90, 40), C.Cream } } },
		{ "Botika", 22, { wall = C.White, title = "BOTIKA NG BAYAN", sub = "Gamot • Bitamina • Pang-alaga", signBg = Color3.fromRGB(30, 140, 80), interior = "pharmacy", guard = true, awning = { Color3.fromRGB(30, 140, 80), C.White } } },
		{ "Carinderia", 24, { wall = C.Salmon, title = "CARINDERIA", sub = "ni Aling Bebang • Ulam + Rice", signBg = Color3.fromRGB(190, 70, 40), interior = "eatery", food = "meal", shopId = "Carinderia", bukasPinto = true, awning = { Color3.fromRGB(190, 70, 40), C.Butter } } },
		{ "UkayUkay", 22, { floors = 2, wall = C.Lilac, title = "UKAY-UKAY", sub = "Bagsak Presyo • P20 Pataas", signBg = Color3.fromRGB(190, 60, 90), interior = "ukay", bukasPinto = true, awning = { Color3.fromRGB(190, 60, 90), C.White } } },
		{ "SukiMart", 28, { wall = C.White, title = "SUKI MART", sub = "Bukas 24 Oras", signBg = Color3.fromRGB(230, 90, 30), interior = "store", shopId = "SukiMart", guard = true, awning = { Color3.fromRGB(230, 90, 30), C.White } } },
		{ "Barberya", 16, { wall = C.Sky, title = "BARBERYA", sub = "Gupit P60", signBg = Color3.fromRGB(40, 70, 160), interior = "barber", bukasPinto = true, awning = { Color3.fromRGB(200, 40, 40), C.White } } },
		{ "GadgetHub", 22, { floors = 2, wall = Color3.fromRGB(60, 65, 75), trim = Color3.fromRGB(90, 200, 230), title = "GADGET HUB", sub = "Cellphones • Accessories • Repair", signBg = Color3.fromRGB(25, 30, 40), signFg = Color3.fromRGB(90, 220, 255), interior = "repair", guard = true, awning = false } },
		{ "Labada", 15, { wall = C.Mint, title = "LABADA", sub = "Wash • Dry • Fold", signBg = Color3.fromRGB(40, 140, 170), interior = "laundry", bukasPinto = true } },
		{ gap = DRIVE.X1 - DRIVE.X0 + 2 }, -- Sangla starts at x 78
		{ "Sangla", 22, { wall = C.Cream, trim = Color3.fromRGB(150, 110, 30), title = "SANGLAAN", sub = "Alahas • Gadgets • Appliances", signBg = Color3.fromRGB(120, 30, 30), signFg = Color3.fromRGB(255, 215, 110), interior = "pawnshop", guard = true, awning = false } },
		{ "ELoad", 13, { wall = C.Butter, title = "E-LOAD", sub = "GCash • Bills", signBg = Color3.fromRGB(20, 100, 220), interior = "service", bukasPinto = true } },
	}, rng)
	jellyBig(shopsA, rng)

	-- The Paseo: a pedestrian lane between the rows, from the highway sidewalk to the driveway
	flat(ground, X0, DRIVE.X0, PASEO.Z0, PASEO.Z1, 0.3, PAVER, nil, "Paseo")
	for x = X0 + 4, DRIVE.X0 - 4, 8 do
		box(ground, CFrame.new(x, 0.31, (PASEO.Z0 + PASEO.Z1) / 2), V(4, 0.02, PASEO.Z1 - PASEO.Z0), Color3.fromRGB(180, 120, 90), Enum.Material.Pavement, { CanCollide = false, Name = "Band" })
	end
	local prevPole
	for i, x in { -150, -122, -94, -66, -38, -10, 18, 46 } do
		local z = if i % 2 == 0 then PASEO.Z0 + 1.2 else PASEO.Z1 - 1.2
		local top = at(x, z, 10)
		K.cyl(deco, at(x, z, 0.3), top, 0.35, { Color = Color3.fromRGB(45, 50, 55), Material = Enum.Material.Metal, Name = "LightPole" })
		if prevPole then
			stringLights(deco, prevPole, top, 1.4)
		end
		prevPole = top
	end
	for _, x in { -136, -80, -24, 32 } do
		City.parkBench(deco, at(x, PASEO.Z0 + 2, 0.3), V(0, 0, 1))
		City.parkBench(deco, at(x + 14, PASEO.Z1 - 2, 0.3), V(0, 0, -1))
	end
	Plaza.cart(deco, CFrame.lookAt(at(-108, (PASEO.Z0 + PASEO.Z1) / 2, 0.3), at(-108, 0, 0.3)), "Taho", rng)
	Plaza.cart(deco, CFrame.lookAt(at(4, (PASEO.Z0 + PASEO.Z1) / 2, 0.3), at(4, 0, 0.3)), "Sorbetes", rng)

	-- Row B: smaller shops facing the Paseo, a lane through to the parking in the middle
	row(shopsB, -155, ROW_B, 20, {
		{ "TibayHardware", 24, { wall = C.Cream, title = "TIBAY HARDWARE", sub = "Pako • Pintura • Tubo", signBg = Color3.fromRGB(200, 120, 20), interior = "hardware", bukasPinto = true } },
		{ "Litrato", 16, { wall = C.Sky, title = "LITRATO", sub = "ID Photo • Xerox", signBg = Color3.fromRGB(90, 60, 160), interior = "service", bukasPinto = true } },
		{ "NetKanto", 22, { wall = Color3.fromRGB(80, 85, 95), title = "NET KANTO", sub = "P15/oras • Print", signBg = Color3.fromRGB(20, 20, 25), signFg = Color3.fromRGB(90, 255, 140), interior = "computer", bukasPinto = true } },
		{ "KwikMart", 24, { wall = C.White, title = "KWIK MART", sub = "Snacks • Drinks • Load", signBg = Color3.fromRGB(200, 30, 60), interior = "store", guard = true } },
		{ "Kapehan", 20, { wall = Color3.fromRGB(150, 110, 80), title = "KAPEHAN", sub = "Barako • Pandesal", signBg = Color3.fromRGB(70, 45, 30), signFg = C.Butter, interior = "eatery", food = "bread", bukasPinto = true } },
		{ gap = 14 },
		{ "Padala", 18, { wall = C.Butter, title = "PADALA CENTER", sub = "Remittance • Bills", signBg = Color3.fromRGB(220, 160, 20), signFg = Color3.fromRGB(40, 30, 20), interior = "service", guard = true } },
		{ "Panciteria", 22, { wall = C.Salmon, title = "PANCITERIA", sub = "Canton • Bihon • Lomi", signBg = Color3.fromRGB(180, 40, 30), interior = "eatery", food = "noodles", bukasPinto = true } },
		{ "SiomaiHouse", 18, { wall = C.Mint, title = "SIOMAI HOUSE", sub = "4 for P50", signBg = Color3.fromRGB(30, 120, 90), interior = "eatery", food = "meal", bukasPinto = true } },
		{ "WaterRefill", 13, { wall = C.Sky, title = "REFILLING", sub = "Purified P25", signBg = Color3.fromRGB(30, 110, 200), interior = "service", bukasPinto = true } },
	}, rng)
	parkingLane(ground, deco)
	backLot(root, game_)

	-- JellyBig terrace behind the restaurant: tables under red and yellow umbrellas, the mascot
	flat(ground, DRIVE.X1, X1 - 4, 150, VIP.Z0 - 1, 0.3, Color3.fromRGB(240, 220, 170), nil, "JellyTerrace")
	for i, p in { at(86, 158), at(100, 166), at(114, 158), at(128, 166), at(142, 158), at(86, 172) } do
		K.roundTable(deco, V(p.X, 0.3, p.Z), Color3.new(1, 1, 1), if i % 2 == 0 then RED else YELLOW)
		for c = 0, 2 do
			local a = math.rad(c * 120 + 30)
			local d = V(math.cos(a), 0, math.sin(a))
			K.chair(deco, V(p.X, 0.3, p.Z) + d * 3, -d, if c % 2 == 0 then RED else YELLOW)
		end
	end
	jelly(deco, CFrame.lookAt(at(156, 166, 0.3), at(96, 200, 0.3)), 1.2, "Hi! I'm Jelly!")
	for x = DRIVE.X1 + 3, X1 - 6, 6 do
		K.bush(deco, at(x, VIP.Z0 - 0.5, 0.3), rng)
	end

	-- VIP parking (attendant booth at the entrance from the driveway)
	local lot = B.parking(root, CFrame.new((VIP.X0 + VIP.X1) / 2, 0, (VIP.Z0 + VIP.Z1) / 2) * CFrame.Angles(0, math.pi, 0), 7, 2)
	lot.Name = "VIPParking"
	City.arch(deco, CFrame.lookAt(at(VIP.X0 + 1, 212, 0), at(0, 212, 0)), 22, "VIP PARKING", "Para sa mga Suki ng JellyBig", Color3.fromRGB(25, 25, 30))

	-- Palms along the river rail
	for z = 152, VIP.Z0 - 4, 12 do
		K.palm(deco, at(X1 - 2.5, z, 0.3), rng:NextNumber(15, 18), rng)
	end
	-- Blender shop kit (checklist #2): dress the shops, lots and paseo poles once everything is built
	if game:GetService("ServerStorage"):FindFirstChild("ShopKit") then
		require(script.Parent.ShopKit).convertZone()
	end
	return root
end

return M
