-- Enterable shops built from BuildKit: shell, readable sign, glass door, display window, themed interior,
-- shopkeeper, NPC indoor spots, and the gameplay tags the systems need. Build-time only.
--
-- Shops.build(parent, name, cf, spec, rng) -> Model
--   cf: ground-level footprint centre, LookVector out of the front door (see BuildKit).
--   spec = {
--     W, D (defaults 24 x 22), H (floor height, default 14 for 1 floor / 12 when floors > 1), floors,
--     wall, trim, roof ("shed" | "gable" | "flat"), roofColor,
--     title, sub, signBg, signFg, subColor   -- the big sign
--     interior = "store" | "pharmacy" | "hardware" | "ukay" | "eatery" | "bakery" | "bank" | "salon"
--              | "laundry" | "computer" | "repair",
--     doorSide = "left" | "right" as seen from the street (default left), awning = { colorA, colorB } or false,
--     bukasPinto (bool): glass door tagged BukasPintoDoor, shopId (string): counter tagged ShopCounter,
--     guard (bool): GuardSpot just inside the door, vendor (default true): shopkeeper behind the counter,
--     menu = { title, lines } for eateries,
--   }

local B = require(script.Parent.BuildKit)
local K, C = B.K, B.C
local box = B.box

local Shops = {}

local function marker(parent, cframe, name, tag)
	local p = box(parent, cframe, Vector3.new(2, 0.2, 2), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = name,
	})
	if tag then
		p:AddTag(tag)
	end
	return p
end

-- NPC spots (parts tagged NPCIndoorSpot, see NPCs.luau). Kind:
--   "Queue"  - the line at the counter, Order 1 = front of the line
--   "Seat"   - SeatCFrame = where to sit (facing front), Table = table-top point for dine-in food, Food = kind
--   "Browse" - stand facing shelves, racks or a display
local function spot(m, pos, facing, kind, attrs)
	local p = B.indoorSpot(m, pos, facing)
	p:SetAttribute("Kind", kind)
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	return p
end

-- A chair (from K.chair) becomes a customer seat: no longer a roaming "Bench", and a Seat spot behind it.
local function seatSpot(m, chair, tableTop, food)
	local seat = chair:FindFirstChild("ChairSeat")
	seat:RemoveTag("Bench")
	local front = (seat.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local floor = Vector3.new(seat.Position.X, seat.Position.Y - 1.6, seat.Position.Z)
	return spot(m, floor - front * 1.8, front, "Seat", {
		SeatCFrame = seat.CFrame * CFrame.new(0, 0.15, 0),
		Table = tableTop,
		Food = if tableTop then food else nil,
	})
end

local function browse(m, cf, localPos, localTarget)
	local p = (cf * CFrame.new(localPos)).Position
	local t = (cf * CFrame.new(localTarget)).Position
	return spot(m, p, (t - p) * Vector3.new(1, 0, 1), "Browse")
end

local function chairsAround(m, cf, tablePos, color, food)
	local p = (cf * CFrame.new(tablePos)).Position
	K.roundTable(m, p, Color3.fromRGB(240, 240, 235))
	for _, s in { -1, 1 } do
		local cp = (cf * CFrame.new(tablePos + Vector3.new(s * 2.6, 0, 0))).Position
		local chair = K.chair(m, cp, p - cp, color)
		seatSpot(m, chair, p + Vector3.new(0, 2.8, 0), food or "meal")
	end
end

local GOODS_DARK = { Color3.fromRGB(120, 120, 125), Color3.fromRGB(200, 90, 40), Color3.fromRGB(60, 90, 150), Color3.fromRGB(230, 190, 60) }

-- Props in the room's middle zone. `zone` = { x0, x1, z0, z1 } in local coordinates (floor at y = 0.4),
-- clear of the doorway column.
local INTERIOR = {}

function INTERIOR.store(m, cf, zone, rng)
	local len = zone.z1 - zone.z0 - 2
	local zc = (zone.z0 + zone.z1) / 2
	local x = zone.x0 + 2.5
	while x <= zone.x1 - 2 and len >= 4 do
		B.shelf(m, cf * CFrame.new(x, 0.4, zc) * CFrame.Angles(0, math.rad(90), 0), len, rng, true)
		-- a shopper in the aisle beside the shelf
		if x + 4.4 <= zone.x1 + 0.8 then
			local z = zc + rng:NextNumber(-len / 4, len / 4)
			browse(m, cf, Vector3.new(x + 3.3, 0.4, z), Vector3.new(x, 0.4, z))
		end
		x += 7
	end
end
INTERIOR.pharmacy = INTERIOR.store
INTERIOR.ukay = function(m, cf, zone, rng)
	-- clothes racks: a rail on two stands with hanging shirts
	local x = zone.x0 + 2.5
	while x <= zone.x1 - 2 do
		local zc = (zone.z0 + zone.z1) / 2
		local len = math.min(10, zone.z1 - zone.z0 - 2)
		K.cyl(m, (cf * CFrame.new(x, 5.4, zc - len / 2)).Position, (cf * CFrame.new(x, 5.4, zc + len / 2)).Position, 0.25, { Color = Color3.fromRGB(180, 180, 185), Material = Enum.Material.Metal })
		for _, e in { -1, 1 } do
			box(m, cf * CFrame.new(x, 2.9, zc + e * len / 2), Vector3.new(0.3, 5, 0.3), Color3.fromRGB(180, 180, 185), Enum.Material.Metal)
		end
		if x + 3.8 <= zone.x1 + 0.8 then
			browse(m, cf, Vector3.new(x + 2.8, 0.4, zc), Vector3.new(x, 0.4, zc))
		end
		local z = zc - len / 2 + 0.6
		while z < zc + len / 2 - 0.4 do
			box(m, cf * CFrame.new(x, 4.1, z), Vector3.new(2.2, 2.4, 0.3), B.C[({ "Sky", "Salmon", "Butter", "Mint", "Lilac", "RoofRed" })[rng:NextInteger(1, 6)]], Enum.Material.Fabric, { CanCollide = false })
			z += 0.55
		end
		x += 6
	end
end
INTERIOR.hardware = function(m, cf, zone, rng)
	INTERIOR.store(m, cf, zone, rng)
	-- paint cans and a stack of pipes near the front
	for i = 0, 5 do
		K.cyl(m, (cf * CFrame.new(zone.x1 - 1.5, 0.4 + i * 0.01, zone.z0 + 1 + i * 1.1)).Position, (cf * CFrame.new(zone.x1 - 1.5, 1.6, zone.z0 + 1 + i * 1.1)).Position, 1, { Color = GOODS_DARK[i % 4 + 1], CanCollide = false })
	end
end

function INTERIOR.eatery(m, cf, zone, rng, spec)
	local food = spec and spec.food or "meal"
	local cols = { C.Sky, C.Mint, C.Butter, C.Salmon }
	local i = 0
	local x = zone.x0 + 3.2
	while x <= zone.x1 - 3 do
		local z = zone.z0 + 2.5
		while z <= zone.z1 - 2.5 do
			i += 1
			chairsAround(m, cf, Vector3.new(x, 0.4, z), cols[i % #cols + 1], food)
			z += 6
		end
		x += 8
	end
end
INTERIOR.bakery = function(m, cf, zone, rng, spec)
	-- glass display case with bread + a couple of tables
	local zc = zone.z0 + 3
	box(m, cf * CFrame.new((zone.x0 + zone.x1) / 2, 1.9, zc), Vector3.new(math.min(10, zone.x1 - zone.x0 - 2), 3, 2), C.Wood, Enum.Material.WoodPlanks)
	box(m, cf * CFrame.new((zone.x0 + zone.x1) / 2, 4, zc), Vector3.new(math.min(10, zone.x1 - zone.x0 - 2), 1.2, 2), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.5 })
	for i = 0, 7 do
		K.part(m, { Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), CFrame = cf * CFrame.new((zone.x0 + zone.x1) / 2 - 3.5 + i, 3.7, zc), Color = Color3.fromRGB(215, 160, 90), CanCollide = false })
	end
	local xc = (zone.x0 + zone.x1) / 2
	for _, dx in { -2.2, 2.2 } do
		browse(m, cf, Vector3.new(xc + dx, 0.4, zc - 2.4), Vector3.new(xc + dx, 0.4, zc))
	end
	INTERIOR.eatery(m, cf, { x0 = zone.x0, x1 = zone.x1, z0 = zc + 3, z1 = zone.z1 }, rng, { food = spec and spec.food or "bread" })
end

function INTERIOR.bank(m, cf, zone, rng)
	-- waiting benches facing the counter + queue posts
	local x = zone.x0 + 3
	local z = zone.z0 + 3
	while z <= zone.z1 - 3 do
		local bench = box(m, cf * CFrame.new((zone.x0 + zone.x1) / 2, 1.6, z), Vector3.new(math.min(10, zone.x1 - zone.x0 - 3), 0.4, 1.6), C.Sky, Enum.Material.SmoothPlastic, { Name = "Bench" })
		bench.CFrame = bench.CFrame * CFrame.Angles(0, math.pi, 0) -- LookVector toward the counter (+Z)
		-- waiting customers sit here (Seat spots, not a roaming "Bench")
		local blen = bench.Size.X
		local n = math.max(1, math.floor(blen / 3.2))
		for k = 1, n do
			local seatCF = bench.CFrame * CFrame.new((k - (n + 1) / 2) * 3.2, 0.3, 0)
			local front = (bench.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
			local floor = Vector3.new(seatCF.Position.X, seatCF.Position.Y - 1.5, seatCF.Position.Z)
			spot(m, floor - front * 1.8, front, "Seat", { SeatCFrame = seatCF })
		end
		box(m, cf * CFrame.new((zone.x0 + zone.x1) / 2, 0.8, z), Vector3.new(math.min(10, zone.x1 - zone.x0 - 3) - 1, 1.2, 1), C.Grille, Enum.Material.Metal)
		z += 5
	end
	for i = 0, 3 do
		K.cyl(m, (cf * CFrame.new(x - 1, 0.4, zone.z0 + 1 + i * 3)).Position, (cf * CFrame.new(x - 1, 3.4, zone.z0 + 1 + i * 3)).Position, 0.35, { Color = Color3.fromRGB(200, 170, 60), Material = Enum.Material.Metal, CanCollide = false })
	end
end
INTERIOR.pawnshop = INTERIOR.bank
INTERIOR.service = INTERIOR.bank -- service counter (photo studio, e-load)

function INTERIOR.salon(m, cf, zone, rng)
	-- chairs facing a mirror along the right wall
	local wallX = zone.x1
	local z = zone.z0 + 2
	while z <= zone.z1 - 2 do
		local pos = (cf * CFrame.new(wallX - 3, 0.4, z)).Position
		seatSpot(m, K.chair(m, pos, (cf * CFrame.new(wallX, 0.4, z)).Position - pos, Color3.fromRGB(40, 40, 45)))
		box(m, cf * CFrame.new(wallX - 0.2, 5, z), Vector3.new(0.15, 3.2, 2.6), Color3.fromRGB(200, 225, 240), Enum.Material.SmoothPlastic, { Reflectance = 0.3, CanCollide = false })
		box(m, cf * CFrame.new(wallX - 0.6, 2.8, z), Vector3.new(0.8, 0.2, 2.6), C.White)
		z += 4
	end
end
INTERIOR.barber = INTERIOR.salon

function INTERIOR.laundry(m, cf, zone, rng)
	local z = zone.z0 + 1.5
	while z <= zone.z1 - 1.5 do
		for _, side in { zone.x1 - 1.3, zone.x1 - 3.8 } do
			if side > zone.x0 + 1 then
				box(m, cf * CFrame.new(side, 1.9, z), Vector3.new(2.4, 3, 2.4), C.White, Enum.Material.SmoothPlastic)
				local door = K.disc(m, (cf * CFrame.new(side - 1.22, 2, z)).Position, 1.6, 0.1, { Color = Color3.fromRGB(80, 110, 140), CanCollide = false })
				door.CFrame = cf * CFrame.new(side - 1.22, 2, z)
			end
		end
		z += 2.6
	end
	box(m, cf * CFrame.new(zone.x0 + 3, 1.9, (zone.z0 + zone.z1) / 2), Vector3.new(3, 0.3, 6), C.Wood, Enum.Material.WoodPlanks)
	-- customers waiting at the machines
	local z2 = zone.z0 + 1.5
	while z2 <= zone.z1 - 1.5 do
		if zone.x1 - 6.4 > zone.x0 + 5 then
			browse(m, cf, Vector3.new(zone.x1 - 6.4, 0.4, z2), Vector3.new(zone.x1, 0.4, z2))
		end
		z2 += 5.2
	end
end

function INTERIOR.computer(m, cf, zone, rng)
	local z = zone.z0 + 2
	while z <= zone.z1 - 2 do
		local x = zone.x0 + 2
		while x <= zone.x1 - 2 do
			box(m, cf * CFrame.new(x, 2.6, z), Vector3.new(3, 0.25, 1.6), C.DarkWood, Enum.Material.Wood)
			box(m, cf * CFrame.new(x, 3.6, z + 0.4), Vector3.new(2, 1.4, 0.2), Color3.fromRGB(30, 30, 35))
			box(m, cf * CFrame.new(x, 3.6, z + 0.29), Vector3.new(1.8, 1.2, 0.05), Color3.fromRGB(90, 170, 240), Enum.Material.Neon, { CanCollide = false })
			local cp = (cf * CFrame.new(x, 0.4, z - 1.8)).Position
			seatSpot(m, K.chair(m, cp, (cf * CFrame.new(x, 0.4, z)).Position - cp, Color3.fromRGB(50, 50, 55)))
			x += 4
		end
		z += 5
	end
end
INTERIOR.repair = function(m, cf, zone, rng)
	box(m, cf * CFrame.new((zone.x0 + zone.x1) / 2, 2.6, zone.z0 + 3), Vector3.new(6, 0.3, 2.4), C.DarkWood, Enum.Material.Wood)
	browse(m, cf, Vector3.new((zone.x0 + zone.x1) / 2, 0.4, zone.z0 + 0.9), Vector3.new((zone.x0 + zone.x1) / 2, 0.4, zone.z0 + 3))
	for i = 0, 5 do
		box(m, cf * CFrame.new((zone.x0 + zone.x1) / 2 - 2.5 + i, 2.85, zone.z0 + 3), Vector3.new(0.5, 0.15, 0.9), Color3.fromRGB(30, 30, 35), nil, { CanCollide = false })
	end
	INTERIOR.store(m, cf, { x0 = zone.x0, x1 = zone.x1, z0 = zone.z0 + 6, z1 = zone.z1 }, rng)
end

function Shops.build(parent, name, cf, spec, rng)
	local W, D = spec.W or 24, spec.D or 22
	local floors = spec.floors or 1
	local H = spec.H or (if floors > 1 then 12 else 14)
	local trim = spec.trim or C.Trim
	local doorW = 5
	-- local +X is on the left of someone standing in the street looking at the shop
	local doorX = if spec.doorSide == "right" then -W / 2 + 4.5 else W / 2 - 4.5

	-- front: door + display window; upper floors: grilled windows
	local winL = if doorX < 0 then doorX + doorW / 2 + 1.8 else -W / 2 + 1.8
	local winR = if doorX < 0 then W / 2 - 1.8 else doorX - doorW / 2 - 1.8
	local front = { [1] = { { x = doorX, w = doorW, y = 0, h = 8, kind = "door" } } }
	local hasWindow = winR - winL >= 4
	if hasWindow then
		table.insert(front[1], { x = (winL + winR) / 2, w = winR - winL, y = 2, h = 5.6, kind = "glass", trim = trim })
	end
	for f = 2, floors do
		front[f] = {}
		local n = math.max(1, math.floor(W / 9))
		for i = 1, n do
			table.insert(front[f], { x = -W / 2 + i * W / (n + 1), w = 4.4, y = 3.6, h = 4.2, kind = "window", grille = rng:NextNumber() < 0.7 })
		end
	end
	local side = {}
	for f = 1, floors do
		side[f] = if f == 1 then {} else { { x = 0, w = 4, y = 3.6, h = 4, kind = "window", grille = true } }
	end
	local m = B.shell(parent, name, cf, {
		W = W, D = D, H = H, floors = floors, wall = spec.wall, trim = trim, roof = spec.roof or "flat", roofColor = spec.roofColor,
		front = front, left = side, right = table.clone(side),
	})
	local zf = -D / 2 - B.T / 2 -- outer face of the front wall

	-- sign: above the shopfront (1 floor) or across the bottom of the 2nd floor
	local signY = if floors > 1 then H + 1.9 else H - 2.2
	local signW = W - 3
	B.sign(m, cf * CFrame.new(0, signY, zf - 0.35), signW, 2.6, spec.title or name, spec.signBg or C.RoofRed, spec.signFg or C.White, {
		sub = spec.sub, subColor = spec.subColor, light = true,
	})
	if hasWindow and spec.awning ~= false then
		local a = spec.awning or { C.RoofRed, C.White }
		B.awning(m, cf * CFrame.new((winL + winR) / 2, 9.6, zf - 0.1), winR - winL + 1.2, 2.6, a[1], a[2])
	end

	-- the door: a glass panel. Guarded shops get the door (the guard stands by it) but no Bukas Pinto:
	-- the guard opens it (map rework ruling, 2026-12-14).
	if spec.bukasPinto or spec.guard then
		local door = box(m, cf * CFrame.new(doorX, 4.4, -D / 2), Vector3.new(doorW - 0.2, 7.6, 0.3), C.Glass, Enum.Material.SmoothPlastic, {
			Transparency = 0.5, CanCollide = false, Name = "Door",
		})
		door:SetAttribute("Outward", cf.LookVector)
		if spec.bukasPinto and not spec.guard then
			door:AddTag("BukasPintoDoor")
		end
		-- handle
		box(m, cf * CFrame.new(doorX + doorW / 2 - 0.8, 4, -D / 2 - 0.25), Vector3.new(0.2, 1.4, 0.2), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { CanCollide = false })
	end
	-- OPEN sign hanging inside the window next to the door (or above the door)
	if hasWindow then
		local sx = if doorX < 0 then winL + 2.2 else winR - 2.2
		B.openSign(m, cf * CFrame.new(sx, 6.4, -D / 2 + 0.5))
	else
		B.openSign(m, cf * CFrame.new(doorX, 9.4, zf - 0.3))
	end
	-- doormat
	box(m, cf * CFrame.new(doorX, 0.45, -D / 2 + 1.8), Vector3.new(4, 0.1, 2.2), Color3.fromRGB(150, 60, 50), Enum.Material.Fabric, { CanCollide = false })

	-- counter at the back with the shopkeeper behind it
	local inX0, inX1 = -W / 2 + 0.8, W / 2 - 0.8
	local inZ0, inZ1 = -D / 2 + 0.8, D / 2 - 0.8
	local counterW = math.min(W - 8, 14)
	-- counter far enough from the back wall for the shopkeeper to stand between it and the shelf
	local counterZ = inZ1 - 4.2
	local _, counter = B.counter(m, cf * CFrame.new(0, 0.4, counterZ), counterW, spec.counterColor or C.Wood)
	if spec.shopId then
		counter:SetAttribute("ShopId", spec.shopId)
		counter:AddTag("ShopCounter")
	end
	if spec.interior == "bank" or spec.interior == "pawnshop" or spec.interior == "service" then
		-- glass teller partition
		box(m, cf * CFrame.new(0, 5.2, counterZ + 0.4), Vector3.new(counterW, 3.2, 0.15), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.5, CanCollide = false })
	end
	if spec.vendor ~= false then
		marker(m, CFrame.lookAt((cf * CFrame.new(0, 0.5, counterZ + 2.1)).Position, (cf * CFrame.new(0, 0.5, counterZ - 5)).Position), "VendorSpot", "VendorSpot")
	end
	if spec.menu then
		B.menuBoard(m, cf * CFrame.new(0, 8, inZ1 - 0.1), math.min(counterW, 10), 3.6, spec.menu.title, spec.menu.lines)
	else
		-- shelf behind the counter
		B.shelf(m, cf * CFrame.new(0, 0.4, inZ1 - 0.6), counterW, rng)
	end

	-- middle zone props, clear of the doorway column and of the queue band in front of the counter
	local zone = { x0 = inX0, x1 = inX1, z0 = inZ0 + 1, z1 = counterZ - 9 }
	if doorX < 0 then
		zone.x0 = doorX + doorW / 2 + 1.5
	else
		zone.x1 = doorX - doorW / 2 - 1.5
	end
	local fill = INTERIOR[spec.interior or "store"]
	if fill and zone.z1 - zone.z0 >= 4 and zone.x1 - zone.x0 >= 4 then
		fill(m, cf, zone, rng, spec)
	end

	-- lights, fans, plants
	local nl = math.max(1, math.floor(W / 12))
	for i = 1, nl do
		B.ceilingLight(m, (cf * CFrame.new(-W / 2 + i * W / (nl + 1), H - 0.4, 0)).Position, 22)
	end
	if spec.interior == "eatery" or spec.interior == "bakery" or spec.interior == "laundry" then
		B.ceilingFan(m, (cf * CFrame.new((zone.x0 + zone.x1) / 2, H - 0.3, (zone.z0 + zone.z1) / 2)).Position)
	end
	B.plant(m, (cf * CFrame.new(doorX + (if doorX < 0 then -1.6 else 1.6), 0.4, inZ0 + 1.2)).Position, rng)

	-- NPC + gameplay markers: the line at the counter (seats and browse spots come from the interior)
	for i = 1, 3 do
		spot(m, (cf * CFrame.new(0, 0.4, counterZ - 0.2 - i * 2.4)).Position, cf.LookVector * -1, "Queue", { Order = i })
	end
	if spec.guard then
		marker(m, CFrame.lookAt((cf * CFrame.new(doorX + (if doorX < 0 then 3 else -3), 0.5, inZ0 + 2)).Position, (cf * CFrame.new(doorX, 0.5, inZ0 - 2)).Position), "GuardSpot", "GuardSpot")
	end
	local safe = box(m, cf * CFrame.new(0, H / 2, 0), Vector3.new(W - 1.6, H - 1, D - 1.6), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false, Name = "SafeZone",
	})
	safe:AddTag("SafeZone")

	-- rooftop clutter
	if (spec.roof or "flat") == "flat" then
		local top = H * floors + 0.6
		if rng:NextNumber() < 0.7 then
			B.waterTank(m, (cf * CFrame.new(W / 2 - 4, top, D / 2 - 4)).Position)
		end
		B.acUnit(m, cf * CFrame.new(-W / 2 + 4, top + 0.8, D / 2 - 3))
	elseif floors > 1 then
		-- high on the top floor, clear of the sign band
		B.acUnit(m, cf * CFrame.new(W / 2 - 3, H * floors - 2.4, zf - 0.8))
	end
	return m
end

-- Open-air food stall: concrete pad, back wall, corrugated roof on posts, counter at the front with
-- food, sign, vendor. `kind` = "ihaw" | "fishball" | "fruit" | "turon". Optional shopId on the counter.
function Shops.stall(parent, name, cf, spec, rng)
	local W, D = spec.W or 11, spec.D or 8
	local m = Instance.new("Model")
	m.Name = name
	box(m, cf * CFrame.new(0, 0.2, 0), Vector3.new(W, 0.4, D), C.Concrete, Enum.Material.Concrete)
	box(m, cf * CFrame.new(0, 4.5, D / 2 - 0.4), Vector3.new(W, 9, 0.8), spec.wall or C.Mint)
	for _, px in { -W / 2 + 0.4, W / 2 - 0.4 } do
		box(m, cf * CFrame.new(px, 4.5, -D / 2 + 0.6), Vector3.new(0.5, 9, 0.5), C.DarkWood, Enum.Material.Wood)
	end
	box(m, cf * CFrame.new(0, 9.4, 0) * CFrame.Angles(math.rad(-6), 0, 0), Vector3.new(W + 2, 0.3, D + 2), spec.roofColor or C.RoofRed, Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof" })
	local _, counter = B.counter(m, cf * CFrame.new(-1.2, 0.4, -D / 2 + 1.6), W - 4.4, spec.counterColor or C.Salmon)
	if spec.shopId then
		counter:SetAttribute("ShopId", spec.shopId)
		counter:AddTag("ShopCounter")
	end
	local kind = spec.kind or "ihaw"
	if kind == "ihaw" or kind == "fishball" then
		box(m, cf * CFrame.new(W / 2 - 2.1, 1.8, -D / 2 + 1.6), Vector3.new(2.6, 3.2, 2), C.Grille, Enum.Material.Metal)
		local hot = box(m, cf * CFrame.new(W / 2 - 2.1, 3.45, -D / 2 + 1.6), Vector3.new(2.4, 0.1, 1.8), if kind == "ihaw" then Color3.fromRGB(255, 110, 40) else Color3.fromRGB(230, 170, 60), Enum.Material.Neon, { CanCollide = false })
		local smoke = Instance.new("Smoke")
		smoke.Size = 0.5
		smoke.RiseVelocity = 3
		smoke.Opacity = 0.08
		smoke.Color = Color3.fromRGB(220, 220, 220)
		smoke.Parent = hot
	end
	local food = { Color3.fromRGB(180, 90, 50), Color3.fromRGB(240, 200, 80), Color3.fromRGB(120, 160, 70), Color3.fromRGB(200, 70, 50), Color3.fromRGB(240, 150, 60) }
	local n = math.floor((W - 5) / 1.7)
	for i = 0, n - 1 do
		box(m, cf * CFrame.new(-1.2 - (n - 1) * 0.85 + i * 1.7, 3.75, -D / 2 + 1.6), Vector3.new(1.4, 0.3, 1.4), food[rng:NextInteger(1, #food)], nil, { CanCollide = false })
	end
	B.sign(m, cf * CFrame.new(0, 8, -D / 2 - 0.1), W - 1.6, 2.2, spec.title or name, spec.signBg or Color3.fromRGB(40, 40, 45), spec.signFg or Color3.fromRGB(255, 160, 60), { sub = spec.sub })
	B.ceilingLight(m, (cf * CFrame.new(0, 7, 0)).Position, 14)
	if spec.vendor ~= false then
		marker(m, CFrame.lookAt((cf * CFrame.new(-1.2, 0.5, -D / 2 + 3.6)).Position, (cf * CFrame.new(-1.2, 0.5, -D / 2 - 3)).Position), "VendorSpot", "VendorSpot")
	end
	-- Swap the part-built structure for the Blender stall kit when it's loaded (11 x 8 stalls only).
	if game:GetService("ServerStorage"):FindFirstChild("StallKit") then
		require(script.Parent.StallKit).convert(m)
	end
	m.Parent = parent
	return m
end

-- Closed 2-3 storey residential building (apartment / house) used as city filler between shops.
function Shops.residence(parent, name, cf, spec, rng)
	local W, D = spec.W or 18, spec.D or 16
	local floors = spec.floors or 2
	local front = {}
	for f = 1, floors do
		front[f] = {}
		local n = math.max(1, math.floor(W / 8))
		for i = 1, n do
			local x = -W / 2 + i * W / (n + 1)
			if f == 1 and i == 1 then
				table.insert(front[f], { x = x, w = 4.4, y = 0, h = 8, kind = "door", closed = spec.doorColor or C.DarkWood })
			else
				table.insert(front[f], { x = x, w = 4, y = 3.4, h = 4, kind = "window", grille = rng:NextNumber() < 0.6 })
			end
		end
	end
	local m = B.shell(parent, name, cf, {
		W = W, D = D, H = spec.H or 11, floors = floors, wall = spec.wall, trim = spec.trim, roof = spec.roof or "gable", roofColor = spec.roofColor,
		front = front,
	})
	if floors > 1 and rng:NextNumber() < 0.6 then
		-- small balcony with a railing and laundry line on the 2nd floor
		local H = spec.H or 11
		local zf = -D / 2 - B.T / 2
		box(m, cf * CFrame.new(W / 4, H + 0.1, zf - 1.5), Vector3.new(W / 2.4, 0.4, 3), C.Concrete, Enum.Material.Concrete)
		box(m, cf * CFrame.new(W / 4, H + 1.6, zf - 2.9), Vector3.new(W / 2.4, 0.2, 0.2), C.Grille, Enum.Material.Metal, { CanCollide = false })
		for i = 0, 4 do
			box(m, cf * CFrame.new(W / 4 - W / 5.5 + i * W / 11, H + 0.9, zf - 2.9), Vector3.new(0.15, 1.6, 0.15), C.Grille, Enum.Material.Metal, { CanCollide = false })
		end
		for i = 0, 3 do
			box(m, cf * CFrame.new(W / 4 - 2 + i * 1.3, H + 3.2, zf - 2), Vector3.new(1, 1.4, 0.1), B.C[({ "Sky", "Salmon", "Butter", "White" })[i + 1]], Enum.Material.Fabric, { CanCollide = false })
		end
	end
	return m
end

-- NPC spot helpers for open-air builds (the market hall in City.luau).
Shops.marker = marker
Shops.spot = spot
Shops.browse = browse
Shops.chairsAround = chairsAround

return Shops
