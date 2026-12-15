-- Style sample street built off-map (z ~ 900) to approve the BuildKit look before the city re-layout.
-- Run from the command bar / MCP: require(game.ServerStorage.WorldKit.SampleBlock).build()
-- No gameplay tags except NPCIndoorSpot / chair Bench seats.

local B = require(script.Parent.BuildKit)
local K, C = B.K, B.C
local box = B.box

local S = {}

local FRONT = 921 -- z of the building fronts (sidewalk edge is 920)

local function at(x, D)
	return CFrame.new(x, 0, FRONT + D / 2)
end

-- 1. Sari-sari store: buy through the grilled window, no indoor.
function S.sariSari(root, x, rng)
	local W, D = 14, 12
	local cf = at(x, D)
	local m = B.shell(root, "SariSari", cf, {
		W = W, D = D, H = 11, wall = C.Butter, roof = "shed", roofColor = C.RoofTeal,
		front = { [1] = { { x = 0, w = 9, y = 3.2, h = 4.2, kind = "stall", grille = true } } },
		right = { [1] = { { x = 0, w = 4, y = 4, h = 3.5, kind = "window", grille = true } } },
	})
	B.counter(m, cf * CFrame.new(0, 0.4, -D / 2 + 1.8), 9, C.Wood)
	B.shelf(m, cf * CFrame.new(0, 0.4, D / 2 - 1.2), 11, rng)
	-- snack sachets hanging in the window
	local cols = { C.RoofRed, C.Butter, C.Sky, C.Mint, C.Salmon }
	for i = 0, 12 do
		box(m, cf * CFrame.new(-4.1 + i * 0.68, 6.8, -D / 2 + 0.3), Vector3.new(0.5, 0.7, 0.05), cols[i % 5 + 1], nil, { CanCollide = false, CastShadow = false })
	end
	B.sign(m, cf * CFrame.new(0, 9.4, -D / 2 - 0.7), 11, 2.6, "ALING ROSA", Color3.fromRGB(220, 60, 50), Color3.fromRGB(255, 235, 140), { sub = "SARI-SARI STORE" })
	B.canopy(m, cf * CFrame.new(0, 0, -D / 2 - 0.4), 13, 4, 8, C.RoofTeal)
	-- wooden bench out front
	box(m, cf * CFrame.new(0, 1.6, -D / 2 - 3.2), Vector3.new(6, 0.3, 1.4), C.Wood, Enum.Material.WoodPlanks)
	for _, bx in { -2.6, 2.6 } do
		box(m, cf * CFrame.new(bx, 0.8, -D / 2 - 3.2), Vector3.new(0.4, 1.6, 1.2), C.DarkWood, Enum.Material.Wood)
	end
	B.ceilingLight(m, (cf * CFrame.new(0, 10.6, 0)).Position, 14)
	return m
end

-- 2. Ihaw-ihaw stall: open-air, food at the front, no indoor.
function S.ihawStall(root, x)
	local W, D = 11, 8
	local cf = at(x, D)
	local m = Instance.new("Model")
	m.Name = "IhawStall"
	box(m, cf * CFrame.new(0, 0.2, 0), Vector3.new(W, 0.4, D), C.Concrete, Enum.Material.Concrete)
	box(m, cf * CFrame.new(0, 4.5, D / 2 - 0.4), Vector3.new(W, 9, 0.8), C.Mint)
	for _, px in { -W / 2 + 0.4, W / 2 - 0.4 } do
		box(m, cf * CFrame.new(px, 4.5, -D / 2 + 0.6), Vector3.new(0.5, 9, 0.5), C.DarkWood, Enum.Material.Wood)
	end
	box(m, cf * CFrame.new(0, 9.4, 0) * CFrame.Angles(math.rad(-6), 0, 0), Vector3.new(W + 2, 0.3, D + 2), C.RoofRed, Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof" })
	B.counter(m, cf * CFrame.new(-1.5, 0.4, -D / 2 + 1.6), 7, C.Salmon)
	-- grill with skewers and a little smoke
	box(m, cf * CFrame.new(3.4, 1.8, -D / 2 + 1.6), Vector3.new(2.6, 3.2, 2), C.Grille, Enum.Material.Metal)
	local coals = box(m, cf * CFrame.new(3.4, 3.45, -D / 2 + 1.6), Vector3.new(2.4, 0.1, 1.8), Color3.fromRGB(255, 110, 40), Enum.Material.Neon, { CanCollide = false })
	for i = 0, 4 do
		box(m, cf * CFrame.new(2.6 + i * 0.4, 3.6, -D / 2 + 1.6), Vector3.new(0.25, 0.25, 1.8), Color3.fromRGB(140, 60, 40), nil, { CanCollide = false })
	end
	local smoke = Instance.new("Smoke")
	smoke.Size = 0.5
	smoke.RiseVelocity = 3
	smoke.Opacity = 0.08
	smoke.Color = Color3.fromRGB(220, 220, 220)
	smoke.Parent = coals
	local food = { Color3.fromRGB(180, 90, 50), Color3.fromRGB(240, 200, 80), Color3.fromRGB(120, 160, 70), Color3.fromRGB(200, 70, 50) }
	for i = 0, 3 do
		box(m, cf * CFrame.new(-4 + i * 1.7, 3.75, -D / 2 + 1.6), Vector3.new(1.4, 0.3, 1.4), food[i + 1], nil, { CanCollide = false })
	end
	B.sign(m, cf * CFrame.new(0, 8, -D / 2 - 0.1), 9.4, 2.2, "IHAW-IHAW", Color3.fromRGB(40, 40, 45), Color3.fromRGB(255, 160, 60), { sub = "BBQ • Isaw • Hotdog" })
	B.ceilingLight(m, (cf * CFrame.new(0, 7, 0)).Position, 14)
	m.Parent = root
	return m
end

-- 3. Carinderia: indoor dining room (players + NPCs walk in), living quarters upstairs.
function S.carinderia(root, x, rng)
	local W, D, H = 22, 18, 11
	local cf = at(x, D)
	local m = B.shell(root, "Carinderia", cf, {
		W = W, D = D, H = H, floors = 2, wall = C.Salmon, roof = "gable", roofColor = C.RoofRed,
		front = {
			[1] = { { x = -6, w = 5, y = 0, h = 8, kind = "door", panel = C.Wood }, { x = 4.5, w = 10, y = 2.5, h = 5, kind = "glass" } },
			[2] = { { x = -5.5, w = 5, y = 4.2, h = 4.2, kind = "window", grille = true }, { x = 5.5, w = 5, y = 4.2, h = 4.2, kind = "window", grille = true } },
		},
		right = { [1] = { { x = 0, w = 5, y = 3, h = 4, kind = "window" } }, [2] = { { x = 0, w = 4, y = 4, h = 4, kind = "window", grille = true } } },
		left = { [2] = { { x = 2, w = 4, y = 4, h = 4, kind = "window", grille = true } } },
	})
	B.sign(m, cf * CFrame.new(0, 13, -D / 2 - 0.9), 15, 2.6, "KAINAN NI NENA", Color3.fromRGB(255, 240, 200), Color3.fromRGB(200, 60, 40), { sub = "CARINDERIA • LUTONG BAHAY", subColor = Color3.fromRGB(90, 60, 40), light = true })
	B.awning(m, cf * CFrame.new(4.5, 9.8, -D / 2 - 0.5), 12, 3, C.RoofRed, C.White)
	B.openSign(m, cf * CFrame.new(-6, 9.6, -D / 2 - 0.6))
	B.acUnit(m, cf * CFrame.new(0, 18.5, -D / 2 - 1.1))
	B.plant(m, (cf * CFrame.new(-9.6, 0.6, -D / 2 - 1.4)).Position, rng)
	-- turo-turo counter with food trays, menu board behind
	B.counter(m, cf * CFrame.new(0, 0.4, D / 2 - 3), 12, C.Wood)
	local trays = { Color3.fromRGB(150, 70, 40), Color3.fromRGB(230, 180, 60), Color3.fromRGB(90, 140, 60), Color3.fromRGB(200, 90, 50), Color3.fromRGB(240, 230, 200), Color3.fromRGB(120, 60, 50) }
	for i = 0, 5 do
		box(m, cf * CFrame.new(-5 + i * 2, 4.1, D / 2 - 3), Vector3.new(1.6, 0.4, 1.6), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { CanCollide = false })
		box(m, cf * CFrame.new(-5 + i * 2, 4.3, D / 2 - 3), Vector3.new(1.3, 0.2, 1.3), trays[i + 1], nil, { CanCollide = false })
	end
	B.menuBoard(m, cf * CFrame.new(0, 7.6, D / 2 - 0.6), 10, 4, "MENU", { "Adobo ₱60   Sinigang ₱70", "Pancit ₱50   Kanin ₱15", "Turon ₱20   Gulaman ₱15" })
	local chairCols = { C.Sky, C.Mint, C.Butter, C.Salmon }
	local tables = { Vector3.new(1, 0.4, -4.5), Vector3.new(7.5, 0.4, -4.5), Vector3.new(1, 0.4, 1), Vector3.new(7.5, 0.4, 1) }
	for i, t in tables do
		local p = (cf * CFrame.new(t)).Position
		K.roundTable(m, p, Color3.fromRGB(240, 240, 235))
		for _, s in { -1, 1 } do
			local cp = (cf * CFrame.new(t + Vector3.new(s * 2.6, 0, 0))).Position
			K.chair(m, cp, p - cp, chairCols[i])
		end
	end
	B.ceilingFan(m, (cf * CFrame.new(4, H - 0.3, -2)).Position)
	B.ceilingFan(m, (cf * CFrame.new(-5, H - 0.3, 2)).Position)
	B.ceilingLight(m, (cf * CFrame.new(-4, H - 0.4, -4)).Position, 20)
	B.ceilingLight(m, (cf * CFrame.new(4, H - 0.4, 4)).Position, 20)
	B.indoorSpot(m, (cf * CFrame.new(-3, 0.4, D / 2 - 5.5)).Position, -cf.LookVector)
	B.indoorSpot(m, (cf * CFrame.new(3, 0.4, D / 2 - 5.5)).Position, -cf.LookVector)
	B.indoorSpot(m, (cf * CFrame.new(-6, 0.4, -2)).Position, cf.RightVector)
	return m
end

-- 4. Kanto Mart 24/7: glass front, aisles, fridges, cashier; parking lot in front.
function S.kantoMart(root, x, rng)
	local W, D, H = 28, 22, 14
	local green = Color3.fromRGB(40, 140, 90)
	local lotD = 21 + 26 -- one row of stalls + aisle (see B.parking)
	B.parking(root, CFrame.new(x, 0, FRONT + lotD / 2), 3, 1)
	local cf = at(x, D) * CFrame.new(0, 0, lotD + 1)
	local m = B.shell(root, "KantoMart", cf, {
		W = W, D = D, H = H, wall = C.White, trim = green, roof = "flat",
		front = { [1] = { { x = -9, w = 5, y = 0, h = 8, kind = "door" }, { x = 4.5, w = 17, y = 1, h = 8, kind = "glass", trim = green } } },
	})
	B.sign(m, cf * CFrame.new(0, 11.8, -D / 2 - 0.7), 22, 3.4, "KANTO MART", green, Color3.new(1, 1, 1), { sub = "BUKAS 24/7", subColor = Color3.fromRGB(255, 220, 90), light = true })
	B.awning(m, cf * CFrame.new(-9, 9.8, -D / 2 - 0.5), 7, 2.5, green, C.White)
	-- OPEN sign hanging just inside the shop window
	B.openSign(m, cf * CFrame.new(-1.5, 6.6, -D / 2 + 0.4))
	B.waterTank(m, (cf * CFrame.new(8, H + 0.6, 5)).Position)
	B.acUnit(m, cf * CFrame.new(-6, H + 1.4, 6))
	B.acUnit(m, cf * CFrame.new(-2, H + 1.4, 6))
	B.counter(m, cf * CFrame.new(-12, 0.4, -3) * CFrame.Angles(0, math.rad(-90), 0), 6, green)
	for _, sx in { -2, 4, 10 } do
		B.shelf(m, cf * CFrame.new(sx, 0.4, 0) * CFrame.Angles(0, math.rad(90), 0), 10, rng, true)
	end
	for _, fx in { -11, -7, -3, 1, 5, 9 } do
		B.fridge(m, cf * CFrame.new(fx, 0.4, D / 2 - 1.6), rng)
	end
	for _, lx in { -6, 6 } do
		for _, lz in { -5, 5 } do
			B.ceilingLight(m, (cf * CFrame.new(lx, H - 0.4, lz)).Position, 22)
		end
	end
	B.indoorSpot(m, (cf * CFrame.new(1, 0.4, 2)).Position, cf.RightVector)
	B.indoorSpot(m, (cf * CFrame.new(7, 0.4, -2)).Position, -cf.RightVector)
	B.indoorSpot(m, (cf * CFrame.new(-9, 0.4, -3)).Position, -cf.RightVector)
	return m
end

function S.build()
	local rng = Random.new(7)
	local old = workspace:FindFirstChild("SampleBlock")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "SampleBlock"
	root.Parent = workspace

	box(root, CFrame.new(100, -0.5, 935), Vector3.new(340, 1, 140), Color3.fromRGB(110, 160, 80), Enum.Material.Grass, { Name = "Ground" })
	B.road(root, CFrame.new(100, 0, 900), 340, 24)
	B.sidewalk(root, CFrame.new(100, 0, 916), 340, 8)
	B.sidewalk(root, CFrame.new(100, 0, 884) * CFrame.Angles(0, math.pi, 0), 340, 8)

	S.sariSari(root, 0, rng)
	S.ihawStall(root, 15)
	S.carinderia(root, 34, rng)
	S.kantoMart(root, 80, rng)

	-- street furniture: poles + wires, lamps, trees in the gaps between buildings
	local poles = {}
	for i, px in { -20, 25, 70, 115 } do
		poles[i] = B.powerPole(root, Vector3.new(px, 0.6, 918.5), Vector3.new(1, 0, 0))
		if i > 1 then
			B.wires(root, poles[i - 1], poles[i])
		end
	end
	for _, lx in { 8, 48, 98 } do
		K.lamp(root, Vector3.new(lx, 0.6, 914), Vector3.new(0, 0, -1))
	end
	for _, tx in { -14, 54, 62, 104 } do
		K.roundTree(root, Vector3.new(tx, 0.6, 917), 1, rng)
	end
	return root
end

return S
