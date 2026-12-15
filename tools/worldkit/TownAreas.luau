-- Lv 5 Area A (Barangay Hall & Sari-Sari) and Area B (Food Park & TODA terminal), plus the highway
-- lamps and the jeepney stop shed (map rework, 2026-12-14). Build-time only.
--   require(game.ServerStorage.WorldKit.TownAreas).build()
-- Rebuilds workspace.Map.Zones.Highway.Build. Directions follow Town: North = -Z, East = +X.
--
-- Area A, x -317..-230 between the Barangay road and the highway, z -222..58. One barangay compound
-- facing east onto the highway (rebuild on its own: M.rebuildAreaA()), north to south:
--   * barangay vehicle bay (patrol car, ronda tricycle, pickup) off the merge road;
--   * Tanod Outpost; TanodSpot markers (Tanods.luau puts a tanod on each);
--   * 2-storey Barangay Hall: ground floor with the BARANGAY HALL OF FAME wall (two boards tagged
--     HallOfFameBoard, Stat = LifetimeCoins / LifetimeHonor), blotter counter, waiting area and the
--     men's / women's comfort rooms (sinks tagged Poso); stairs up to the session hall and the offices
--     of the Punong Barangay, Secretary and Treasurer; balcony portico over the door;
--   * Barangay Health Station (enterable);
--   * a covered walkway along the fronts, the forecourt with the flag and a row of trees;
--   * parking lot (ambulance, staff cars), then the Sari-Sari store on the main road: its counter
--     (ShopId SariSari) is the box shop.
-- Area B, south of the main road from the ilog to the highway, z 102..246:
--   * the Food Park: stalls on three sides (some sell food: ShopCounter + ShopId), tables and monobloc
--     chairs under string lights, entrance arch on the main road;
--   * the TODA terminal on the highway side: tricycle queue, waiting shed, dispatcher booth and the
--     TricycleStand marker where players wait for a ride.

local B = require(script.Parent.BuildKit)
local Town = require(script.Parent.Town)
local Shops = require(script.Parent.Shops)
local City = require(script.Parent.City)
local Plaza = require(script.Parent.TownPlaza)
local BK = require(script.Parent.BarangayKit)
local SK = require(script.Parent.StreetKit)
local K, C = B.K, B.C
local box = B.box
local V = Vector3.new

local M = {}

local L = Town.L
local NAVY = Color3.fromRGB(35, 60, 130)
local GOLD = Color3.fromRGB(235, 185, 60)
local PAVER = Color3.fromRGB(205, 190, 165)
local TERMINAL = Color3.fromRGB(120, 120, 125)
local TODA_COLORS = { Color3.fromRGB(40, 120, 200), Color3.fromRGB(210, 50, 50), Color3.fromRGB(40, 160, 90), Color3.fromRGB(240, 180, 40) } -- VehicleKit.mute turns these muted

local function at(x, z, y)
	return V(x, y or 0, z)
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function marker(parent, cf: CFrame, name: string, tag: string)
	return Shops.marker(parent, cf * CFrame.new(0, 0.1, 0), name, tag)
end

-- Warm bulbs on a sagging wire (same look as the Commercial paseo).
local function stringLights(parent, a: Vector3, b: Vector3, sag: number)
	local m = model(parent, "StringLights")
	local n = math.max(2, math.floor((b - a).Magnitude / 2.6))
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

local function post(parent, pos: Vector3, h: number)
	K.cyl(parent, pos, pos + V(0, h, 0), 0.5, { Color = Color3.fromRGB(45, 45, 50), Material = Enum.Material.Metal, Name = "LightPost" })
	return pos + V(0, h - 0.3, 0)
end

-- A flag on a pole (simple tricolour; the sun and stars are left to the imagination).
local function flagpole(parent, base: Vector3, facing: Vector3, h: number, colors)
	K.cyl(parent, base, base + V(0, h, 0), 0.4, { Color = Color3.fromRGB(220, 220, 225), Material = Enum.Material.Metal, Name = "Flagpole" })
	K.part(parent, { Shape = Enum.PartType.Ball, Size = V(0.9, 0.9, 0.9), CFrame = CFrame.new(base + V(0, h + 0.3, 0)), Color = GOLD, Material = Enum.Material.Metal, CanCollide = false })
	local side = V(0, 1, 0):Cross(facing.Unit)
	local fl = CFrame.lookAt(base + V(0, h - 2.5, 0) + side * 2.8, base + V(0, h - 2.5, 0) + side * 2.8 + facing)
	box(parent, fl * CFrame.new(0, 0.9, 0), V(5, 1.8, 0.1), colors[1], Enum.Material.Fabric, { CanCollide = false })
	box(parent, fl * CFrame.new(0, -0.9, 0), V(5, 1.8, 0.1), colors[2], Enum.Material.Fabric, { CanCollide = false })
	box(parent, fl * CFrame.new(-2.1, 0, 0), V(1.2, 3.6, 0.12), colors[3], Enum.Material.Fabric, { CanCollide = false })
end

-- Indoor flag on a stand (cf = base, flag hangs to local +X).
local function standFlag(parent, cf: CFrame, colors)
	if BK.ready() then
		BK.place(parent, "FlagStand", cf)
	else
		box(parent, cf * CFrame.new(0, 0.6, 0), V(1.6, 1.2, 1.6), C.DarkWood, Enum.Material.Wood)
		K.cyl(parent, (cf * CFrame.new(0, 1, 0)).Position, (cf * CFrame.new(0, 9, 0)).Position, 0.25, { Color = GOLD, Material = Enum.Material.Metal })
	end
	for i, c in colors do
		box(parent, cf * CFrame.new(1.4, 8.4 - i * 1.2, 0) * CFrame.Angles(0, 0, math.rad(4)), V(2.6, 1.2, 0.08), c, Enum.Material.Fabric, { CanCollide = false })
	end
end

local function bench(parent, p: Vector3, facing: Vector3)
	return City.parkBench(parent, p, facing)
end

------------------------------------------------------------------ Hall of Fame board

-- Board part tagged HallOfFameBoard, facing cf.LookVector. The SurfaceGui has a Title label and rows
-- Row1..Row10 (each with Name and Value labels) for the Hall of Fame service to fill.
local function fameBoard(parent, cf: CFrame, w: number, h: number, title: string, stat: string, accent: Color3)
	local m = model(parent, "HallOfFame_" .. stat)
	box(m, cf * CFrame.new(0, 0, 0.2), V(w + 1, h + 1, 0.3), C.DarkWood, Enum.Material.Wood, { CanCollide = false })
	local board = box(m, cf, V(w, h, 0.3), Color3.fromRGB(25, 35, 60), Enum.Material.SmoothPlastic, { CanCollide = false, Name = "Board" })
	board:SetAttribute("Stat", stat)
	board:SetAttribute("Title", title)
	board:AddTag("HallOfFameBoard")
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Leaderboard"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	local head = Instance.new("TextLabel")
	head.Name = "Title"
	head.Size = UDim2.fromScale(1, 0.15)
	head.BackgroundColor3 = accent
	head.Text = title
	head.TextScaled = true
	head.Font = Enum.Font.FredokaOne
	head.TextColor3 = Color3.fromRGB(30, 30, 35)
	head.Parent = gui
	for i = 1, 10 do
		local row = Instance.new("Frame")
		row.Name = "Row" .. i
		row.Position = UDim2.fromScale(0.03, 0.17 + (i - 1) * 0.083)
		row.Size = UDim2.fromScale(0.94, 0.075)
		row.BackgroundTransparency = if i % 2 == 0 then 1 else 0.85
		row.BackgroundColor3 = Color3.new(1, 1, 1)
		row.Parent = gui
		local name = Instance.new("TextLabel")
		name.Name = "Name"
		name.BackgroundTransparency = 1
		name.Size = UDim2.fromScale(0.68, 1)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextScaled = true
		name.Font = Enum.Font.GothamBold
		name.TextColor3 = if i == 1 then GOLD elseif i <= 3 then Color3.fromRGB(220, 220, 230) else Color3.fromRGB(235, 235, 240)
		name.Text = `{i}.  ---`
		name.Parent = row
		local value = Instance.new("TextLabel")
		value.Name = "Value"
		value.BackgroundTransparency = 1
		value.Position = UDim2.fromScale(0.68, 0)
		value.Size = UDim2.fromScale(0.32, 1)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.TextScaled = true
		value.Font = Enum.Font.GothamBold
		value.TextColor3 = accent
		value.Text = ""
		value.Parent = row
	end
	gui.Parent = board
	return m
end

------------------------------------------------------------------ Area A: the barangay compound

-- One civic compound facing east, onto the highway and the footbridge (user, 2026-12-15). North to
-- south: the barangay vehicle bay, the Tanod Outpost, the 2-storey Barangay Hall, the Health Station
-- and the parking lot; a covered walkway joins the three fronts.
local FRONT_X = -262 -- every building front
local HALL = { Z = -122, W = 56, D = 34, H = 14 }
local TANOD = { Z = -172, W = 24, D = 22, H = 14 }
local HEALTH = { Z = -68, W = 32, D = 26, H = 14 }
local HEALTH_GREEN = Color3.fromRGB(40, 150, 110)
local HALL_WALL = Color3.fromRGB(247, 238, 214) -- warm cream render (Hall and Tanod Outpost)
local HEALTH_WALL = Color3.fromRGB(235, 245, 240)

-- Frame of a building `d` deep whose front is at FRONT_X: LookVector east (the front), local +X south,
-- local +Z west (the back).
local function facingEast(z: number, d: number): CFrame
	local cx = FRONT_X - d / 2
	return CFrame.lookAt(at(cx, z), at(cx + 100, z))
end

-- Interior wall in a building's local frame `cf`, from (x0, z0) to (x1, z1) along local X (z0 == z1)
-- or local Z (x0 == x1), y0..y1, with doorways { at = local x or z of the door centre, w, h }.
local function partition(parent, cf: CFrame, x0, z0, x1, z1, y0, y1, color, doors)
	local ops = {}
	if z0 == z1 then
		local mid = (x0 + x1) / 2
		for _, d in doors or {} do
			table.insert(ops, { x = d.at - mid, w = d.w, y = y0, h = d.h, kind = "door", trim = d.trim })
		end
		local len = math.abs(x1 - x0)
		B.wall(parent, cf * CFrame.new(mid, 0, z0), -len / 2, len / 2, y0, y1, color, ops)
	else
		-- turned 90 degrees: the wall's own X runs along local -Z
		local mid = (z0 + z1) / 2
		for _, d in doors or {} do
			table.insert(ops, { x = mid - d.at, w = d.w, y = y0, h = d.h, kind = "door", trim = d.trim })
		end
		local len = math.abs(z1 - z0)
		B.wall(parent, cf * CFrame.new(x0, 0, mid) * CFrame.Angles(0, math.rad(90), 0), -len / 2, len / 2, y0, y1, color, ops)
	end
end

-- Glass balustrade with a metal top rail from a to b (world points at floor level).
-- trimStart shortens the invisible collider at the `a` end (keeps a gap NPC pathfinding can use).
local function rail(parent, a: Vector3, b: Vector3, steel: boolean?, trimStart: number?)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	local kitName = (if steel then "SteelRail_" else "Balustrade_") .. string.format("%.1f", len)
	if BK.has(kitName) then
		BK.place(parent, kitName, cf, if steel then nil else Color3.fromRGB(250, 248, 242))
		local trim = trimStart or 0
		box(parent, cf * CFrame.new(0, 1.7, -trim / 2), V(0.6, 3.4, len - trim), Color3.new(1, 1, 1), nil, { Transparency = 1, Name = "RailGlass" })
		return
	end
	box(parent, cf * CFrame.new(0, 1.6, 0), V(0.15, 3.2, len), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.6, Name = "RailGlass" })
	box(parent, cf * CFrame.new(0, 3.3, 0), V(0.35, 0.25, len + 0.3), C.Grille, Enum.Material.Metal, { Name = "RailTop" })
end

-- Office desk (cf = floor centre, LookVector toward the visitor) with a chair behind it.
local function desk(parent, cf: CFrame, w: number, plate: string?)
	local m = model(parent, "Desk")
	if BK.ready() then
		BK.place(m, "Desk7", cf)
		BK.place(m, "OfficeChair", cf * CFrame.new(0, 0, 2.8))
		if plate then
			B.sign(m, cf * CFrame.new(0, 3.75, -1.3), math.max(3.4, #plate * 0.45), 0.9, plate, Color3.fromRGB(40, 40, 45), GOLD, {})
		end
		return m
	end
	box(m, cf * CFrame.new(0, 1.5, 0), V(w, 3, 3), C.DarkWood, Enum.Material.Wood)
	box(m, cf * CFrame.new(0, 3.1, 0), V(w + 0.4, 0.2, 3.4), C.Wood, Enum.Material.Wood)
	box(m, cf * CFrame.new(w / 2 - 1.4, 3.8, 0.6), V(1.6, 1.1, 0.2), Color3.fromRGB(30, 30, 35), nil, { CanCollide = false, Name = "Monitor" })
	box(m, cf * CFrame.new(-w / 2 + 1.4, 3.3, 0.3), V(1.6, 0.25, 1.2), C.White, nil, { CanCollide = false, Name = "Papers" })
	local ch = cf * CFrame.new(0, 0, 2.8)
	box(m, ch * CFrame.new(0, 1.8, 0), V(2.4, 0.4, 2.2), Color3.fromRGB(30, 30, 35), Enum.Material.Fabric)
	box(m, ch * CFrame.new(0, 3.6, 1), V(2.4, 3.2, 0.35), Color3.fromRGB(30, 30, 35), Enum.Material.Fabric)
	box(m, ch * CFrame.new(0, 0.8, 0), V(0.35, 1.6, 0.35), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
	if plate then
		B.sign(m, cf * CFrame.new(0, 3.6, -1.3), math.max(3.4, #plate * 0.45), 0.9, plate, Color3.fromRGB(40, 40, 45), GOLD, {})
	end
	return m
end

local function cabinet(parent, cf: CFrame)
	if BK.ready() then
		return BK.place(parent, "FilingCabinet", cf)
	end
	return box(parent, cf * CFrame.new(0, 2.6, 0), V(2, 5.2, 2), Color3.fromRGB(120, 125, 130), Enum.Material.Metal, { Name = "Cabinet" })
end

local function waterDispenser(parent, cf: CFrame)
	if BK.ready() then
		BK.place(parent, "WaterDispenser", cf)
		return
	end
	box(parent, cf * CFrame.new(0, 1.8, 0), V(1.6, 3.6, 1.6), C.White, nil, { Name = "WaterDispenser" })
	K.part(parent, { Shape = Enum.PartType.Cylinder, Size = V(1.8, 1.4, 1.4), CFrame = cf * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 180, 235), Material = Enum.Material.SmoothPlastic, Transparency = 0.3, CanCollide = false })
end

-- Comfort room fittings against a wall (cf = floor point at the wall, LookVector into the room).
local function crFittings(parent, cf: CFrame, label: string)
	local toilet = cf * CFrame.new(-2.5, 0, -1.1)
	if BK.ready() then
		BK.place(parent, "Toilet", toilet)
		BK.place(parent, "Lavatory", cf * CFrame.new(2.2, 0, -0.8))
		local sink = box(parent, cf * CFrame.new(2.2, 3, -0.8), V(2.6, 0.6, 1.4), C.White, nil, { Name = "Sink", Transparency = 1, CanCollide = false })
		sink:SetAttribute("DisplayName", label .. " CR sink")
		sink:AddTag("Poso") -- wash up here like at the poso
		BK.place(parent, "MirrorFrame", cf * CFrame.new(2.2, 5.4, -0.08))
		box(parent, cf * CFrame.new(2.2, 5.4, -0.05), V(2, 2.2, 0.1), Color3.fromRGB(200, 220, 230), Enum.Material.SmoothPlastic, { Reflectance = 0.3, CanCollide = false, Name = "Mirror" })
		return
	end
	box(parent, toilet * CFrame.new(0, 0.8, 0), V(1.6, 1.6, 2), C.White, Enum.Material.Marble, { Name = "Toilet" })
	box(parent, toilet * CFrame.new(0, 2.2, 0.8), V(1.8, 1.6, 0.6), C.White, Enum.Material.Marble)
	local sink = box(parent, cf * CFrame.new(2.2, 3, -0.8), V(2.6, 0.6, 1.4), Color3.fromRGB(245, 245, 245), Enum.Material.Marble, { Name = "Sink" })
	sink:SetAttribute("DisplayName", label .. " CR sink")
	sink:AddTag("Poso") -- wash up here like at the poso
	box(parent, cf * CFrame.new(2.2, 1.4, -0.6), V(0.6, 2.6, 0.6), Color3.fromRGB(235, 235, 235), Enum.Material.Marble)
	box(parent, cf * CFrame.new(2.2, 3.6, -0.2), V(0.2, 0.7, 0.2), Color3.fromRGB(190, 190, 195), Enum.Material.Metal, { CanCollide = false })
	box(parent, cf * CFrame.new(2.2, 5.4, -0.05), V(2, 2.2, 0.1), Color3.fromRGB(200, 220, 230), Enum.Material.SmoothPlastic, { Reflectance = 0.3, CanCollide = false, Name = "Mirror" })
end

-- Indoor waiting seats: steel gang chairs from the kit over an invisible Bench seat (NPCs and players
-- sit on the seat part), or the park bench without the kit.
local function seats(parent, p: Vector3, facing: Vector3)
	if not BK.ready() then
		return bench(parent, p, facing)
	end
	local cf = CFrame.lookAt(p, p + (facing * V(1, 0, 1)).Unit)
	local seat = box(parent, cf * CFrame.new(0, 1.6, 0), V(7, 0.35, 1.7), C.Wood, nil, { Name = "Bench", Transparency = 1 })
	seat:SetAttribute("FaceFront", true)
	seat:AddTag("Bench")
	BK.place(parent, "GangChair", cf)
	return seat
end

local function plant(parent, pos: Vector3, rng)
	if BK.ready() then
		local kind = if rng:NextNumber() < 0.5 then "PlantSnake" else "PlantRubber"
		return BK.place(parent, kind, CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0))
	end
	return B.plant(parent, pos, rng)
end

-- Ceiling fan; the kit's blades are tagged CeilingFanBlades (Axis = the hub) for the client to spin.
local function ceilingFan(parent, pos: Vector3)
	if not BK.ready() then
		return B.ceilingFan(parent, pos)
	end
	local m = model(parent, "CeilingFan")
	local top = CFrame.new(pos + V(0, 0.3, 0))
	BK.place(m, "CeilingFan", top)
	local blades = BK.place(m, "FanBlades", top)
	if blades then
		blades:SetAttribute("Axis", top.Position)
		blades:AddTag("CeilingFanBlades")
	end
	return m
end

-- Ceiling tube light: the Neon CeilingLight part (light source, night-light rule) in a kit fixture.
local function ceilingLight(parent, pos: Vector3, range: number?)
	local p = B.ceilingLight(parent, pos, range)
	if BK.ready() then
		p.Size = V(3.1, 0.14, 0.22)
		BK.place(parent, "LightFixture", CFrame.new(pos + V(0, 0.1, 0)))
	end
	return p
end

local function acUnit(parent, cf: CFrame)
	if BK.ready() then
		return BK.place(parent, "ACOutdoor", cf)
	end
	return B.acUnit(parent, cf)
end

-- B.counter with the kit's reception counter over it (the body part stays: invisible collision).
local function counter(parent, cf: CFrame, w: number, color: Color3, top: Color3)
	local cm, body = B.counter(parent, cf, w, color, top)
	if BK.has(`Counter{w}_Body`) then
		for _, p in cm:GetChildren() do
			if p ~= body then
				p:Destroy()
			end
		end
		body.Transparency = 1
		BK.place(cm, `Counter{w}_Body`, cf, color)
		BK.place(cm, `Counter{w}_Top`, cf)
	end
	return cm, body
end

local function portrait(parent, frameCf: CFrame, color: Color3)
	if BK.ready() then
		BK.place(parent, "PortraitFrame", frameCf * CFrame.new(0, 0, -0.02))
	else
		box(parent, frameCf, V(2.8, 3.4, 0.15), GOLD, Enum.Material.Wood, { CanCollide = false, Name = "Portrait" })
	end
	box(parent, frameCf * CFrame.new(0, 0, -0.1), V(2.2, 2.8, 0.05), color, nil, { CanCollide = false })
end

-- The Barangay Hall: two floors, balcony portico over the entrance.
--   Ground: lobby, BARANGAY HALL OF FAME wall (north), blotter / information counter, waiting area,
--           men's and women's comfort rooms (south), stairs along the back wall.
--   Upper:  Sangguniang session hall (north), lobby around the stairwell, offices of the Punong
--           Barangay, Secretary and Treasurer (south), balcony.
local function barangayHall(parent, rng)
	local W, D, H = HALL.W, HALL.D, HALL.H
	local cf = facingEast(HALL.Z, D)
	local function hl(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	local IX, IZ = W / 2 - B.T / 2, D / 2 - B.T / 2 -- interior faces: x +-27.6, z +-16.6
	local U = H + 0.3 -- upper floor surface
	local WALL_IN = Color3.fromRGB(245, 242, 235)
	local win = function(x, y, h, w) return { x = x, w = w or 6, y = y, h = h, kind = "window", grille = true } end
	local m = B.shell(parent, "BarangayHall", cf, {
		W = W, D = D, H = H, floors = 2, wall = HALL_WALL, trim = NAVY, roof = "gable", roofColor = C.RoofRed,
		front = {
			[1] = { { x = 0, w = 8, y = 0, h = 11, kind = "door" }, win(-11, 3.5, 6.5), win(11, 3.5, 6.5), win(-21, 3.5, 6.5), win(21, 3.5, 6.5) },
			[2] = { { x = 0, w = 6, y = 0.3, h = 9.5, kind = "door" }, win(-11, 3.5, 5.5), win(11, 3.5, 5.5), win(-21, 3.5, 5.5), win(21, 3.5, 5.5) },
		},
		-- the back frame is mirrored: its x = -hall x
		back = {
			[1] = { win(21, 4, 5.5), { x = -21, w = 4, y = 9.5, h = 2.5, kind = "window" } },
			[2] = { win(21, 3.5, 5.5), win(-21, 3.5, 5.5), { x = 0, w = 8, y = 4, h = 6, kind = "window" } },
		},
		-- left (north) frame x = -hall z; right (south) frame x = +hall z
		left = { [2] = { win(-9, 3.5, 5.5, 5), win(9, 3.5, 5.5, 5) } },
		right = {
			[1] = { { x = 2.5, w = 4, y = 9.5, h = 2.5, kind = "window" }, { x = 12, w = 4, y = 9.5, h = 2.5, kind = "window" }, win(-9, 3.5, 6.5) },
			[2] = { win(-11, 3.5, 5.5, 5), win(0, 3.5, 5.5, 5), win(11, 3.5, 5.5, 5) },
		},
	})
	if BK.ready() then
		BK.dressShell(m, cf, "Hall", { trim = NAVY, roof = C.RoofRed, wall = HALL_WALL })
	end

	-- upper floor slab with the stairwell open: stairs run along the back wall, bottom at x 10, top at x -9.6
	local hx0, hx1, hz0 = -9.6, 10, 11.4
	for _, p in m:GetChildren() do
		if p.Name == "FloorSlab" then
			p:Destroy()
		end
	end
	local W2, D2 = (W + B.T) / 2, (D + B.T) / 2
	local slabColor = HALL_WALL:Lerp(Color3.new(0, 0, 0), 0.08)
	for _, s in { { -W2, W2, -D2, hz0 }, { -W2, hx0, hz0, D2 }, { hx1, W2, hz0, D2 } } do
		box(m, hl((s[1] + s[2]) / 2, H, (s[3] + s[4]) / 2), V(s[2] - s[1], 0.6, s[4] - s[3]), slabColor, Enum.Material.Concrete, { Name = "FloorSlab" })
		local tx0, tx1 = math.max(s[1], -IX), math.min(s[2], IX)
		local tz0, tz1 = math.max(s[3], -IZ), math.min(s[4], IZ)
		box(m, hl((tx0 + tx1) / 2, H + 0.32, (tz0 + tz1) / 2), V(tx1 - tx0, 0.05, tz1 - tz0), C.White, Enum.Material.CeramicTiles, { MaterialVariant = "CheckerTiles", Name = "Floor2" })
	end
	local steps = 14
	local run, rise = (hx1 - hx0) / steps, (U - 0.4) / steps
	for i = 1, steps do
		local top = 0.4 + i * rise
		box(m, hl(hx1 - (i - 0.5) * run, top / 2, (hz0 + IZ) / 2), V(run + 0.02, top, IZ - hz0), C.Concrete:Lerp(C.White, 0.45), Enum.Material.Concrete, { Name = "Step" })
	end
	local ra, rb = hl(hx1, 3.4, hz0 + 0.2).Position, hl(hx0, U + 3, hz0 + 0.2).Position
	K.cyl(m, ra, rb, 0.3, { Color = C.Grille, Material = Enum.Material.Metal, Name = "Handrail" })
	for i = 0, 4 do
		local p = ra:Lerp(rb, i / 4)
		K.cyl(m, p - V(0, 3, 0), p, 0.2, { Color = C.Grille, Material = Enum.Material.Metal, CanCollide = false })
	end
	rail(m, hl(hx0, U, hz0).Position, hl(hx1, U, hz0).Position, true, 1.5) -- gap at the stair top: the 4-stud landing corridor is too tight for the navmesh otherwise
	rail(m, hl(hx1, U, hz0).Position, hl(hx1, U, IZ).Position, true)

	-- facade: name board under the gable, balcony portico over the door, entrance platform
	local zf = -D / 2 - B.T / 2
	B.sign(m, hl(0, 25.6, zf - 0.35), 30, 3, "BARANGAY HALL", NAVY, C.White, { sub = "Brgy. Maligaya", light = true })
	for _, x in { -9, 9 } do
		local col = box(m, hl(x, H / 2, zf - 6), V(1.4, H, 1.4), C.White, Enum.Material.Concrete, { Name = "Column" })
		if BK.ready() then
			col.Transparency = 1
			BK.place(m, "Column14", hl(x, 0, zf - 6), Color3.fromRGB(250, 248, 242))
		end
	end
	box(m, hl(0, H, zf - 3.2), V(20, 0.6, 6.4), slabColor, Enum.Material.Concrete, { Name = "Balcony" })
	if BK.ready() then
		BK.place(m, "BalconyEdge", cf, NAVY)
	else
		box(m, hl(0, H, zf - 3.2), V(20.6, 0.8, 7), NAVY, nil, { CanCollide = false, Name = "Band" })
	end
	box(m, hl(0, U + 0.025, zf - 3.2), V(19.6, 0.05, 6.2), C.White, Enum.Material.CeramicTiles, { MaterialVariant = "CheckerTiles" })
	rail(m, hl(-10, U, zf - 6.3).Position, hl(10, U, zf - 6.3).Position)
	rail(m, hl(-10, U, zf - 0.2).Position, hl(-10, U, zf - 6.3).Position)
	rail(m, hl(10, U, zf - 0.2).Position, hl(10, U, zf - 6.3).Position)
	box(m, hl(0, 0.2, zf - 3.6), V(22, 0.4, 7.2), C.Concrete:Lerp(C.White, 0.3), Enum.Material.Concrete, { Name = "EntrancePlatform" })
	for _, x in { -IX, IX } do
		acUnit(m, hl(x * 0.8, 9, D / 2 + B.T / 2 + 0.75) * CFrame.Angles(0, math.pi, 0))
	end

	-- GROUND FLOOR ------------------------------------------------------------
	-- the Hall of Fame wall: the whole north wall
	local fw = hl(-IX + 0.3, 0, 0) * CFrame.Angles(0, math.rad(-90), 0) -- faces local +X
	B.sign(m, fw * CFrame.new(0, 12, -0.1), 24, 2, "BARANGAY HALL OF FAME", Color3.fromRGB(150, 30, 40), GOLD, { sub = "Mga Bida ng Brgy. Maligaya", light = true })
	fameBoard(m, fw * CFrame.new(6.8, 6.8, 0), 12, 8, "Total Money Earned", "LifetimeCoins", GOLD)
	fameBoard(m, fw * CFrame.new(-6.8, 6.8, 0), 12, 8, "Total Goodjao Points", "LifetimeHonor", Color3.fromRGB(120, 210, 140))
	for _, x in { -13.6, 0, 13.6 } do
		K.part(m, { Shape = Enum.PartType.Ball, Size = V(1.3, 1.3, 1.3), CFrame = fw * CFrame.new(x, 6.8, -0.5), Color = GOLD, Material = Enum.Material.Metal, CanCollide = false, Name = "Star" })
	end
	if BK.ready() then
		BK.place(m, "TrophyShelf", fw * CFrame.new(0, 0.4, -1.2))
	else
		box(m, fw * CFrame.new(0, 1.2, -1.2), V(26, 1.6, 1.6), C.DarkWood, Enum.Material.Wood, { Name = "TrophyShelf" })
		for i = 0, 6 do
			local tp = (fw * CFrame.new(-10.5 + i * 3.5, 2, -1.2)).Position
			K.cyl(m, tp, tp + V(0, 0.6, 0), 0.9, { Color = Color3.fromRGB(60, 50, 45), CanCollide = false })
			K.cyl(m, tp + V(0, 0.6, 0), tp + V(0, 1.6, 0), 0.4, { Color = GOLD, Material = Enum.Material.Metal, CanCollide = false })
			K.part(m, { Shape = Enum.PartType.Ball, Size = V(1, 1, 1), CFrame = CFrame.new(tp + V(0, 1.9, 0)), Color = GOLD, Material = Enum.Material.Metal, CanCollide = false })
		end
	end
	for _, z in { -9, 1 } do
		seats(m, hl(-16, 0.4, z).Position, -cf.RightVector)
	end
	B.indoorSpot(m, hl(-23, 0.4, -4).Position, -cf.RightVector)
	B.indoorSpot(m, hl(-23, 0.4, 6).Position, -cf.RightVector)
	cabinet(m, hl(-25.6, 0.4, 15.3))
	cabinet(m, hl(-23.4, 0.4, 15.3))

	-- blotter / information counter facing the door, a tanod behind it
	local bc = hl(-3, 0.4, 6)
	local _, blotter = counter(m, bc, 12, NAVY, C.White)
	blotter.Name = "BlotterCounter"
	box(m, bc * CFrame.new(-3, 3.8, 0.3), V(2.4, 0.4, 1.8), Color3.fromRGB(150, 40, 40), Enum.Material.Fabric, { CanCollide = false, Name = "BlotterBook" })
	box(m, bc * CFrame.new(-3, 4.02, 0.3), V(2.2, 0.06, 1.6), C.White, nil, { CanCollide = false })
	box(m, bc * CFrame.new(3, 4, 0.4), V(1.6, 0.6, 1.2), Color3.fromRGB(40, 40, 45), nil, { CanCollide = false, Name = "Phone" })
	B.sign(m, bc * CFrame.new(0, 9.6, 0), 12, 1.8, "BLOTTER • INFORMATION", Color3.fromRGB(150, 40, 40), C.White, { sub = "Dito po mag-report" })
	for _, x in { -5, 5 } do
		K.cyl(m, (bc * CFrame.new(x, 10.6, 0)).Position, (bc * CFrame.new(x, 13.6, 0)).Position, 0.1, { Color = C.Grille, CanCollide = false })
	end
	marker(m, CFrame.lookAt(hl(-6, 0.4, 8.6).Position, hl(-6, 0.4, 0).Position), "TanodSpot", "TanodSpot")
	B.indoorSpot(m, hl(0, 0.4, 2.6).Position, -cf.LookVector)

	-- comfort rooms in the south-back corner: men (z -2..7) and women (z 7..IZ), doors off the lobby
	partition(m, cf, 16, -2, 16, IZ, 0, H, WALL_IN, { { at = 2.5, w = 3.6, h = 8 }, { at = 12, w = 3.6, h = 8 } })
	partition(m, cf, 16, -2, IX, -2, 0, H, WALL_IN)
	partition(m, cf, 16, 7, IX, 7, 0, H, WALL_IN)
	for _, d in { { 2.5, "MEN", Color3.fromRGB(50, 110, 200) }, { 12, "WOMEN", Color3.fromRGB(220, 80, 140) } } do
		B.sign(m, hl(15.4, 9.4, d[1]) * CFrame.Angles(0, math.rad(90), 0), 3.6, 1.2, d[2], d[3], C.White, {})
	end
	B.sign(m, hl(15.4, 11.6, 7.2) * CFrame.Angles(0, math.rad(90), 0), 8, 1.2, "COMFORT ROOM", Color3.fromRGB(30, 90, 110), C.White, {})
	crFittings(m, hl(22, 0.4, -1.6) * CFrame.Angles(0, math.pi, 0), "Men's")
	crFittings(m, hl(22, 0.4, 7.4) * CFrame.Angles(0, math.pi, 0), "Women's")
	for _, z in { 2.5, 12 } do
		ceilingLight(m, hl(22, H - 0.4, z).Position, 14)
	end

	-- waiting area by the front door (south) with the bulletin board
	seats(m, hl(21.5, 0.4, -14.4).Position, -cf.LookVector)
	waterDispenser(m, hl(14.6, 0.4, -15.4) * CFrame.Angles(0, math.pi, 0))
	local bb = hl(IX - 0.25, 6.5, -9.5) * CFrame.Angles(0, math.rad(90), 0)
	box(m, bb, V(9, 5, 0.3), Color3.fromRGB(180, 140, 90), Enum.Material.Fabric, { CanCollide = false, Name = "BulletinBoard" })
	box(m, bb * CFrame.new(0, 0, 0.1), V(9.8, 5.8, 0.2), C.DarkWood, Enum.Material.Wood, { CanCollide = false })
	B.sign(m, bb * CFrame.new(0, 3.5, -0.1), 6, 1.1, "ANUNSYO", NAVY, C.White, {})
	local notes = { C.White, Color3.fromRGB(250, 240, 150), Color3.fromRGB(180, 220, 250), Color3.fromRGB(250, 190, 200) }
	for i = 1, 7 do
		local nx = -3.4 + ((i - 1) % 4) * 2.3 + rng:NextNumber(-0.3, 0.3)
		local ny = (if i <= 4 then 1 else -1.2) + rng:NextNumber(-0.3, 0.3)
		box(m, bb * CFrame.new(nx, ny, -0.2) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-8, 8))), V(1.8, 2, 0.05), notes[rng:NextInteger(1, #notes)], nil, { CanCollide = false })
	end
	B.indoorSpot(m, hl(23.5, 0.4, -9.5).Position, cf.RightVector)

	for _, p in { { -20, -9 }, { -20, 4 }, { -6, -9 }, { 6, -9 }, { 6, 3 }, { 22, -9 } } do
		ceilingLight(m, hl(p[1], H - 0.4, p[2]).Position, 22)
	end
	ceilingFan(m, hl(-12, H - 0.3, -3).Position)
	ceilingFan(m, hl(6, H - 0.3, -3).Position)
	if BK.ready() then
		BK.place(m, "WallClock", hl(0, 12.2, -IZ + 0.15) * CFrame.Angles(0, math.pi, 0))
	else
		K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.2, 2.2, 2.2), CFrame = hl(0, 12.2, -IZ + 0.2) * CFrame.Angles(0, math.rad(90), 0), Color = C.White, CanCollide = false, Name = "Clock" })
	end
	plant(m, hl(-6, 0.4, -15).Position, rng)
	plant(m, hl(6, 0.4, -15).Position, rng)

	-- UPPER FLOOR -------------------------------------------------------------
	-- session hall (north) behind a partition with double doors; offices (south) off the lobby
	partition(m, cf, -14, -IZ, -14, IZ, H, 2 * H, WALL_IN, { { at = -2, w = 6, h = 9 } })
	partition(m, cf, 14, -IZ, 14, IZ, H, 2 * H, WALL_IN, { { at = -11, w = 4, h = 8.5 }, { at = 0, w = 4, h = 8.5 }, { at = 11, w = 4, h = 8.5 } })
	partition(m, cf, 14, -5.5, IX, -5.5, H, 2 * H, WALL_IN)
	partition(m, cf, 14, 5.5, IX, 5.5, H, 2 * H, WALL_IN)
	B.sign(m, hl(-13.4, U + 10.6, -2) * CFrame.Angles(0, math.rad(-90), 0), 10, 1.6, "SESSION HALL", NAVY, C.White, { sub = "Sangguniang Barangay" })
	for _, o in { { -11, "PUNONG BARANGAY" }, { 0, "SECRETARY" }, { 11, "TREASURER" } } do
		B.sign(m, hl(13.4, U + 10.2, o[1]) * CFrame.Angles(0, math.rad(90), 0), 8.5, 1.2, o[2], NAVY, C.White, {})
	end

	-- session hall: long table, chairs on both sides, the kapitan at the head, the seal and flags
	local tableCf = hl(-21, U, 0)
	if BK.ready() then
		BK.place(m, "SessionTable", tableCf)
	else
		box(m, tableCf * CFrame.new(0, 2.85, 0), V(4.6, 0.3, 20), C.DarkWood, Enum.Material.Wood, { Name = "SessionTable" })
		for _, z in { -8.5, 8.5 } do
			box(m, tableCf * CFrame.new(0, 1.35, z), V(3.6, 2.7, 0.5), C.DarkWood, Enum.Material.Wood)
		end
	end
	local function officeChair(c: CFrame)
		if BK.ready() then
			BK.place(m, "OfficeChair", c)
			return
		end
		box(m, c * CFrame.new(0, 1.7, 0), V(2, 0.35, 2), Color3.fromRGB(30, 30, 35), Enum.Material.Fabric)
		box(m, c * CFrame.new(0, 3.3, 0.9), V(2, 2.8, 0.3), Color3.fromRGB(30, 30, 35), Enum.Material.Fabric)
		box(m, c * CFrame.new(0, 0.8, 0), V(0.3, 1.6, 0.3), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
	end
	for _, z in { -7.5, -4.5, -1.5, 1.5, 4.5, 7.5 } do
		officeChair(CFrame.lookAt(hl(-24.4, U, z).Position, hl(-21, U, z).Position))
		officeChair(CFrame.lookAt(hl(-17.6, U, z).Position, hl(-21, U, z).Position))
	end
	officeChair(CFrame.lookAt(hl(-21, U, -12).Position, hl(-21, U, 0).Position))
	B.sign(m, tableCf * CFrame.new(0, 3.5, -9.4) * CFrame.Angles(0, math.pi, 0), 3.6, 0.9, "KAPITAN", Color3.fromRGB(40, 40, 45), GOLD, {})
	local seal = hl(-IX + 0.2, U + 8.6, 0)
	K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.3, 5.4, 5.4), CFrame = seal, Color = GOLD, Material = Enum.Material.Metal, CanCollide = false, Name = "Seal" })
	K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.5, 4.4, 4.4), CFrame = seal * CFrame.new(0.15, 0, 0), Color = NAVY, CanCollide = false })
	B.sign(m, hl(-IX + 0.35, U + 4.8, 0) * CFrame.Angles(0, math.rad(-90), 0), 12, 1.4, "SANGGUNIANG BARANGAY NG MALIGAYA", NAVY, C.White, {})
	standFlag(m, hl(-25.5, U, -5.5), { Color3.fromRGB(40, 70, 170), C.White, Color3.fromRGB(200, 40, 50) })
	standFlag(m, hl(-25.5, U, 5.5), { Color3.fromRGB(40, 140, 80), C.White, NAVY })
	ceilingLight(m, hl(-21, 2 * H - 0.4, -8).Position, 20)
	ceilingLight(m, hl(-21, 2 * H - 0.4, 8).Position, 20)
	B.indoorSpot(m, hl(-16, U, -13).Position, -cf.RightVector)

	-- offices: the Punong Barangay (front), Secretary, Treasurer; desks face the doors
	local function office(z: number, plate: string, props)
		local dcf = CFrame.lookAt(hl(22.5, U, z).Position, hl(14, U, z).Position)
		desk(m, dcf, 7, plate)
		cabinet(m, hl(IX - 1.1, U, z + 3.4) * CFrame.Angles(0, math.rad(90), 0))
		ceilingLight(m, hl(21, 2 * H - 0.4, z).Position, 16)
		if props then
			props(dcf)
		end
	end
	office(-11, "KAPITAN", function(dcf)
		standFlag(m, hl(26, U, -15), { Color3.fromRGB(40, 70, 170), C.White, Color3.fromRGB(200, 40, 50) })
		for i, z in { -13, -9 } do
			portrait(m, hl(IX - 0.15, U + 8, z) * CFrame.Angles(0, math.rad(90), 0), ({ Color3.fromRGB(150, 120, 100), Color3.fromRGB(120, 100, 90) })[i])
		end
		plant(m, hl(15.5, U, -15).Position, rng)
	end)
	office(0, "SECRETARY", function()
		cabinet(m, hl(IX - 1.1, U, -3.4) * CFrame.Angles(0, math.rad(90), 0))
	end)
	office(11, "TREASURER", function()
		if BK.ready() then
			BK.place(m, "Safe", hl(16, U + 1.5, 15.2))
		else
			box(m, hl(16, U + 1.5, 15.2), V(2.6, 3, 2.2), Color3.fromRGB(50, 55, 60), Enum.Material.Metal, { Name = "Safe" })
			K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.2, 1, 1), CFrame = hl(16, U + 1.8, 14.05) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(200, 200, 205), Material = Enum.Material.Metal, CanCollide = false })
		end
	end)

	-- upper lobby: benches under the front windows, the balcony door, a gallery of past kapitans
	seats(m, hl(-8, U, -14.4).Position, -cf.LookVector)
	seats(m, hl(8, U, -14.4).Position, -cf.LookVector)
	waterDispenser(m, hl(12.6, U, -6) * CFrame.Angles(0, math.rad(90), 0))
	plant(m, hl(-12.6, U, -15).Position, rng)
	for i, x in { -7.5, 7.5 } do
		portrait(m, hl(x, U + 8, IZ - 0.15), ({ Color3.fromRGB(170, 140, 120), Color3.fromRGB(130, 110, 95) })[i]) -- faces into the room
	end
	for _, p in { { -6, -7 }, { 6, -7 }, { 0, 4 } } do
		ceilingLight(m, hl(p[1], 2 * H - 0.4, p[2]).Position, 20)
	end
	B.indoorSpot(m, hl(0, U, -10).Position, cf.LookVector)

	-- tanods at the door, under the balcony
	for _, x in { -5.5, 5.5 } do
		marker(m, CFrame.lookAt(hl(x, 0.4, zf - 2.6).Position, hl(x, 0.4, zf - 20).Position), "TanodSpot", "TanodSpot")
	end
	local safe = box(m, hl(0, H, 0), V(W - 1.6, 2 * H - 1, D - 1.6), Color3.new(1, 1, 1), nil, { Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false, Name = "SafeZone" })
	safe:AddTag("SafeZone")
	if BK.ready() then
		BK.finish(m)
	end
	return m
end

-- Tanod Outpost (north wing): desk with the radio, lockers, the ronda schedule, a bench outside.
local function tanodOutpost(parent, rng)
	local W, D, H = TANOD.W, TANOD.D, TANOD.H
	local cf = facingEast(TANOD.Z, D)
	local function hl(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	local IX, IZ = W / 2 - B.T / 2, D / 2 - B.T / 2
	local m = B.shell(parent, "TanodOutpost", cf, {
		W = W, D = D, H = H, wall = HALL_WALL, trim = NAVY, roof = "shed", roofColor = NAVY,
		front = { [1] = { { x = -5, w = 5, y = 0, h = 9, kind = "door" }, { x = 5, w = 7, y = 3.5, h = 5, kind = "window", grille = true } } },
		left = { [1] = { { x = 0, w = 6, y = 3.5, h = 5, kind = "window", grille = true } } },
		back = { [1] = { { x = 0, w = 6, y = 3.5, h = 5, kind = "window", grille = true } } },
	})
	if BK.ready() then
		BK.dressShell(m, cf, "Tanod", { trim = NAVY, roof = NAVY, wall = HALL_WALL })
	end
	B.sign(m, hl(0, 12.1, -D / 2 - B.T / 2 - 0.35), 16, 1.8, "TANOD OUTPOST", NAVY, GOLD, { sub = "Ronda 24/7" })
	desk(m, hl(4, 0.4, 3), 7, "TANOD")
	if BK.ready() then
		BK.place(m, "Radio", hl(5.6, 3.6, 3.6) * CFrame.Angles(0, math.pi, 0))
		for i = 0, 2 do
			BK.place(m, "Locker", hl(IX - 1.1, 0.4, -6 + i * 2.2) * CFrame.Angles(0, math.rad(90), 0))
		end
	else
		box(m, hl(6, 3.9, 3.3), V(1.4, 1.4, 0.9), Color3.fromRGB(40, 40, 45), nil, { CanCollide = false, Name = "Radio" })
		K.cyl(m, hl(6.4, 4.6, 3.3).Position, hl(6.4, 6.4, 3.3).Position, 0.12, { Color = Color3.fromRGB(30, 30, 30), CanCollide = false })
		for i = 0, 2 do
			box(m, hl(IX - 1.1, 0.4 + 3, -6 + i * 2.2), V(2, 6, 2), Color3.fromRGB(90, 110, 140), Enum.Material.Metal, { Name = "Locker" })
		end
	end
	B.menuBoard(m, hl(-4, 7, IZ - 0.25), 8, 4.5, "RONDA SKED", { "Lun - Miy: Grupo A", "Huw - Sab: Grupo B", "Linggo: Lahat" })
	seats(m, hl(-IX + 1.6, 0.4, -1).Position, cf.RightVector)
	ceilingLight(m, hl(-4, H - 0.4, 0).Position, 18)
	ceilingLight(m, hl(5, H - 0.4, 0).Position, 18)
	plant(m, hl(-IX + 1.2, 0.4, IZ - 1.2).Position, rng)
	marker(m, CFrame.lookAt(hl(4, 0.4, 5.6).Position, hl(4, 0.4, -10).Position), "TanodSpot", "TanodSpot")
	marker(m, CFrame.lookAt(hl(-5, 0.4, -D / 2 - 3).Position, hl(-5, 0.4, -D / 2 - 20).Position), "TanodSpot", "TanodSpot")
	bench(m, hl(5, 0.4, -D / 2 - 2.4).Position, cf.LookVector)
	if BK.ready() then
		BK.finish(m)
	end
	return m
end

-- Barangay Health Station (south wing): registration counter, waiting benches, exam bed behind a
-- curtain, medicine cabinet.
local function healthStation(parent, rng)
	local W, D, H = HEALTH.W, HEALTH.D, HEALTH.H
	local cf = facingEast(HEALTH.Z, D)
	local function hl(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	local IX, IZ = W / 2 - B.T / 2, D / 2 - B.T / 2
	local win = function(x) return { x = x, w = 6, y = 3.5, h = 5.5, kind = "window", grille = true } end
	local m = B.shell(parent, "HealthStation", cf, {
		W = W, D = D, H = H, wall = HEALTH_WALL, trim = HEALTH_GREEN, roof = "shed", roofColor = HEALTH_GREEN,
		front = { [1] = { { x = 0, w = 6, y = 0, h = 9.5, kind = "door" }, win(-10), win(10) } },
		left = { [1] = { win(0) } },
		right = { [1] = { win(0) } },
		back = { [1] = { win(-9), win(9) } },
	})
	if BK.ready() then
		BK.dressShell(m, cf, "Health", { trim = HEALTH_GREEN, roof = HEALTH_GREEN, wall = HEALTH_WALL })
	end
	local zf = -D / 2 - B.T / 2
	B.sign(m, hl(0, 12.1, zf - 0.35), 20, 1.8, "BARANGAY HEALTH STATION", HEALTH_GREEN, C.White, { sub = "Bukas: Lunes - Biyernes" })
	K.part(m, { Size = V(2.6, 0.8, 0.2), CFrame = hl(12.6, 12.1, zf - 0.4), Color = Color3.fromRGB(220, 40, 40), Material = Enum.Material.Neon, CanCollide = false })
	K.part(m, { Size = V(0.8, 2.6, 0.2), CFrame = hl(12.6, 12.1, zf - 0.4), Color = Color3.fromRGB(220, 40, 40), Material = Enum.Material.Neon, CanCollide = false })
	-- registration counter (front right)
	local rc = hl(9, 0.4, 2)
	counter(m, rc, 10, HEALTH_GREEN, C.White)
	B.sign(m, rc * CFrame.new(0, 8.6, 0), 9, 1.4, "REGISTRATION", HEALTH_GREEN, C.White, {})
	B.indoorSpot(m, hl(9, 0.4, -1.5).Position, -cf.LookVector)
	-- waiting benches along the north side, facing the counter
	for _, z in { -6.5, 1.5 } do
		seats(m, hl(-IX + 2.2, 0.4, z).Position, cf.RightVector)
	end
	-- exam bed behind a curtain (back right)
	local bed = hl(9, 0.4, 9)
	if BK.ready() then
		BK.place(m, "ExamBed", bed)
		BK.place(m, "Curtain10", bed * CFrame.new(0, 0, -3), Color3.fromRGB(150, 205, 230))
		BK.place(m, "CurtainRail10", bed * CFrame.new(0, 0, -3))
		BK.place(m, "MedCabinet8", hl(-6, 0.4, IZ - 0.8))
		BK.place(m, "MedCabinet8_Glass", hl(-6, 0.4, IZ - 0.8))
		BK.place(m, "Scale", hl(-12.5, 0.4, 9.5))
	else
		box(m, bed * CFrame.new(0, 1.3, 0), V(8, 2.6, 3.4), C.White, Enum.Material.Fabric, { Name = "ExamBed" })
		box(m, bed * CFrame.new(-3.2, 2.85, 0), V(1.4, 0.5, 2.6), Color3.fromRGB(180, 220, 240), Enum.Material.Fabric, { CanCollide = false })
		box(m, bed * CFrame.new(0, 5.2, -3), V(10, 8.4, 0.15), Color3.fromRGB(170, 215, 235), Enum.Material.Fabric, { Transparency = 0.15, CanCollide = false, Name = "Curtain" })
		box(m, bed * CFrame.new(0, 9.5, -3), V(10.4, 0.2, 0.2), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { CanCollide = false })
		-- medicine cabinet on the back wall (left), a weighing scale and a poster
		B.shelf(m, hl(-6, 0.4, IZ - 0.8), 8, rng)
		box(m, hl(-6, 3.4, IZ - 1.6), V(8, 6, 0.1), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.6, CanCollide = false })
		box(m, hl(-12.5, 0.55, 9.5), V(1.8, 0.3, 1.8), Color3.fromRGB(230, 230, 230), Enum.Material.Metal, { Name = "Scale" })
		box(m, hl(-12.5, 3, 10.3), V(0.3, 5, 0.3), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { CanCollide = false })
	end
	B.indoorSpot(m, hl(-6, 0.4, 7.5).Position, -cf.LookVector)
	B.sign(m, hl(2, 9.4, IZ - 0.2), 10, 1.4, "KALUSUGAN AY KAYAMANAN", HEALTH_GREEN, C.White, {})
	for _, p in { { -8, -4 }, { 8, -4 }, { 0, 6 } } do
		ceilingLight(m, hl(p[1], H - 0.4, p[2]).Position, 20)
	end
	ceilingFan(m, hl(-6, H - 0.3, 0).Position)
	plant(m, hl(-IX + 1.5, 0.4, -IZ + 1.5).Position, rng)
	plant(m, hl(IX - 1.5, 0.4, -IZ + 1.5).Position, rng)
	bench(m, hl(-9, 0.4, zf - 2.4).Position, cf.LookVector)
	if BK.ready() then
		BK.finish(m, Color3.fromRGB(222, 226, 220))
	end
	return m
end

-- Covered walkway along the fronts, from z0 to z1 (navy corrugated roof on white posts).
local function coveredWalk(parent, z0: number, z1: number)
	local m = model(parent, "CoveredWalk")
	local x0, x1 = FRONT_X + 0.4, FRONT_X + 7
	local cz, len = (z0 + z1) / 2, z1 - z0
	box(m, CFrame.new((x0 + x1) / 2, 0.2, cz), V(x1 - x0, 0.4, len), Color3.fromRGB(205, 195, 180), Enum.Material.Pavement, { Name = "Walkway" })
	box(m, CFrame.new((x0 + x1) / 2 + 0.3, 10.8, cz), V(x1 - x0 + 0.6, 0.35, len), NAVY, Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof", Name = "Roof" })
	box(m, CFrame.new(x1 + 0.5, 10.6, cz), V(0.35, 0.9, len), C.White, nil, { CanCollide = false, Name = "Fascia" })
	local n = math.max(1, math.floor(len / 9))
	local kitRoof = string.format("Walk_Roof%d", len)
	local useKit = BK.has(kitRoof)
	for i = 0, n do
		local post = box(m, CFrame.new(x1 - 0.2, 5.5, z0 + i * len / n), V(0.7, 10.6, 0.7), C.White, Enum.Material.Concrete, { Name = "Post" })
		if useKit then
			post.Transparency = 1
			BK.place(m, "Walk_Post", CFrame.new(x1 - 0.2, 0, z0 + i * len / n))
		end
	end
	if useKit then
		for _, p in m:GetChildren() do
			if p.Name == "Roof" then
				p.Transparency = 1
			elseif p.Name == "Fascia" then
				p:Destroy()
			end
		end
		local c = CFrame.new((x0 + x1) / 2, 0, cz)
		BK.place(m, kitRoof, c, NAVY)
		BK.place(m, string.format("Walk_Frame%d", len), c)
		-- banderitas under the gutter, post to post
		if SK.ready() or BK.has("Bunting10_A") then
			for i = 0, n - 1 do
				local pa = V(x1 + 1.3, 9.6, z0 + i * len / n)
				local pb = V(x1 + 1.3, 9.6, z0 + (i + 1) * len / n)
				local name = if i % 2 == 0 then "Bunting10_A" else "Bunting10_B"
				local spanCf = CFrame.lookAt((pa + pb) / 2, pb)
				-- the street kit's strings use the curated muted palette
				local s = if SK.ready() then SK.place(m, name, spanCf) else BK.place(m, name, spanCf)
				if s then
					s.Size = V(s.Size.X, s.Size.Y, s.Size.Z * (pb - pa).Magnitude / 10)
				end
			end
		end
	end
	return m
end

local CarModels = require(game:GetService("ServerScriptService").Server.CarModels)

-- A parked car from the traffic car kit (no driver, no windshield grime) with an invisible collider.
-- `ground` = floor point under the car's centre, LookVector = where its nose points.
local function parkedCar(parent, ground: CFrame, kind: string, color: Color3?, rng): Model
	local car = CarModels.Build(kind, rng)
	for _, p in car:GetChildren() do
		if p.Name == "Grime" or p.Name == "Driver" then
			p:Destroy()
		elseif color and (p.Name == "Body" or p.Name == "Roof") then
			p.Color = color
		end
	end
	car:PivotTo(ground * CFrame.new(0, 0.5, 0))
	local half = (CarModels.HalfLength[kind] or 7) * 2
	box(car, ground * CFrame.new(0, 2.6, 0), V(5.8, 5.2, half), Color3.new(1, 1, 1), nil, { Transparency = 1, Name = "Collider" })
	car.Name = "Parked" .. kind
	car.Parent = parent
	return car
end

-- Side panels with text on both flanks of a car (y = height above the ground, z = along the car).
local function carDecal(car: Model, ground: CFrame, halfW: number, y: number, z: number, len: number, text: string, color: Color3)
	for _, s in { -1, 1 } do
		local p = box(car, ground * CFrame.new(s * (halfW + 0.04), y, z), V(0.05, 0.9, len), C.White, nil, { CanCollide = false, CanQuery = false })
		K.label(p, if s > 0 then Enum.NormalId.Right else Enum.NormalId.Left, text, color)
	end
end

local function lightBar(car: Model, ground: CFrame, y: number, z: number)
	box(car, ground * CFrame.new(-0.8, y, z), V(1.6, 0.4, 0.8), Color3.fromRGB(230, 40, 40), Enum.Material.Neon, { CanCollide = false })
	box(car, ground * CFrame.new(0.8, y, z), V(1.6, 0.4, 0.8), Color3.fromRGB(40, 90, 230), Enum.Material.Neon, { CanCollide = false })
end

local function patrolCar(parent, ground: CFrame, rng)
	local car = parkedCar(parent, ground, "Sedan", C.White, rng)
	for _, s in { -1, 1 } do
		box(car, ground * CFrame.new(s * 2.83, 2.35, 0), V(0.06, 0.45, 12.6), NAVY, nil, { CanCollide = false })
	end
	carDecal(car, ground, 2.8, 1.75, 0.5, 6, "BRGY. PATROL", NAVY)
	lightBar(car, ground, 5.1, 0.5)
	car.Name = "BarangayPatrol"
	return car
end

local function ambulance(parent, ground: CFrame, rng)
	local car = parkedCar(parent, ground, "AUV", C.White, rng)
	for _, p in car:GetChildren() do
		if p.Name == "Stripe" then
			p.Color = Color3.fromRGB(210, 40, 40)
		end
	end
	carDecal(car, ground, 2.95, 1.65, -1.5, 7, "AMBULANSYA", Color3.fromRGB(210, 40, 40))
	for _, s in { -1, 1 } do
		box(car, ground * CFrame.new(s * 2.98, 4.3, 4.6), V(0.06, 1.8, 0.6), Color3.fromRGB(210, 40, 40), nil, { CanCollide = false })
		box(car, ground * CFrame.new(s * 2.98, 4.3, 4.6), V(0.06, 0.6, 1.8), Color3.fromRGB(210, 40, 40), nil, { CanCollide = false })
	end
	lightBar(car, ground, 6, -2)
	car.Name = "BarangayAmbulance"
	return car
end

-- Barangay vehicle bay off the merge road, north of the Tanod Outpost: 4 stalls, noses south.
local function vehicleBay(parent, rng)
	local m = model(parent, "VehicleBay")
	box(m, CFrame.new(-268, 0.08, -207.5), V(56, 0.16, 27), C.Asphalt, Enum.Material.Asphalt, { Name = "Pad" })
	local xs = { -286, -274, -262, -250 }
	for i = 0, 4 do
		box(m, CFrame.new(-292 + i * 12, 0.17, -207), V(0.35, 0.03, 20), Color3.fromRGB(245, 245, 245), nil, { CanCollide = false, CastShadow = false, Name = "Line" })
	end
	for _, x in xs do
		box(m, CFrame.new(x, 0.35, -197.8), V(6, 0.4, 0.7), Color3.fromRGB(230, 200, 60), Enum.Material.Concrete, { Name = "WheelStop" })
	end
	local function stall(x)
		return CFrame.lookAt(at(x, -207, 0.16), at(x, 0, 0.16))
	end
	patrolCar(m, stall(xs[1]), rng)
	local tri = City.tricycle(m, CFrame.lookAt(at(xs[2], -205, 0.17), at(xs[2], 0, 0.17)), NAVY, 1)
	tri.Name = "RondaTricycle"
	B.sign(m, CFrame.lookAt(at(xs[2], -205, 6.5), at(xs[2], 0, 6.5)) * CFrame.new(1.2, 0, -2.5), 3, 0.7, "RONDA", NAVY, GOLD, {})
	parkedCar(m, stall(xs[4]), "Pickup", Color3.fromRGB(235, 235, 235), rng)
	local sc = CFrame.lookAt(at(-293.5, -219, 0), at(-293.5, -300, 0))
	K.cyl(m, sc.Position, sc.Position + V(0, 6.6, 0), 0.35, { Color = C.Grille, Material = Enum.Material.Metal })
	B.sign(m, sc * CFrame.new(0, 7.4, -0.3), 7, 1.6, "BARANGAY VEHICLES", NAVY, C.White, { sub = "Bawal pumarada ang iba" })
	return m
end

------------------------------------------------------------------ Area A: Sari-Sari (box shop)

local SARI_WALL = Color3.fromRGB(250, 215, 120)

-- Swap Shops.build's part props in the Sari-Sari for the sari kit (shelves, counter with grille and
-- snack strips, awning, lights) and stock it (fridge, freezer, water and LPG outside). The counter
-- body stays as the invisible ShopCounter; queue, vendor and browse spots are untouched.
local function dressSari(m: Model, cf: CFrame, rng)
	BK.dressShell(m, cf, "Sari", { trim = Color3.fromRGB(150, 60, 40), roof = C.RoofRed, wall = SARI_WALL })
	local H = 14
	for _, d in m:GetChildren() do
		if d:IsA("Model") and d.Name == "Awning" then
			d:Destroy()
		elseif d:IsA("Model") and d.Name == "Shelf" then
			local panel, two = nil, false
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") and math.abs(p.Size.Y - 6) < 0.01 and math.abs(p.Size.Z - 0.3) < 0.01 then
					panel = p
				elseif p:IsA("BasePart") and math.abs(p.Size.Z - 2.4) < 0.01 then
					two = true
				end
			end
			if panel then
				local name = (if two then "Gondola_" else "WallShelf_") .. BK.fmt(panel.Size.X)
				if BK.has(name) then
					local at = panel.CFrame * CFrame.new(0, -3, 0)
					d:Destroy()
					BK.place(m, name, at)
				end
			end
		elseif d:IsA("Model") and d.Name == "Counter" then
			local body = d:FindFirstChild("Counter") :: BasePart
			for _, p in d:GetChildren() do
				if p ~= body then
					p:Destroy()
				end
			end
			body.Transparency = 1
			local at = body.CFrame * CFrame.new(0, -1.7, 0)
			BK.place(m, "SariCounter14", at)
			BK.place(m, "SariCounter14_Glass", at)
			B.sign(m, at * CFrame.new(0, 9.75, -1.3), 10, 1.1, "NO CREDIT TODAY, TOMORROW OK", Color3.fromRGB(150, 60, 40), C.Butter, { sub = "Bawal ang utang ngayon, bukas pwede" })
		elseif d:IsA("Model") and d.Name == "PottedPlant" then
			local base = d:FindFirstChildWhichIsA("BasePart")
			if base then
				local pos = base.Position -- the pot (K.cyl from the floor point up 1.4)
				d:Destroy()
				plant(m, V(pos.X, cf.Position.Y + 0.4, pos.Z), rng)
			end
		elseif d:IsA("BasePart") and d.Name == "CeilingLight" then
			d.Size = V(3.1, 0.14, 0.22)
			BK.place(m, "LightFixture", CFrame.new(d.Position + V(0, 0.1, 0)) * d.CFrame.Rotation)
		end
	end
	-- awning over the display window (Shops.build: door on the left, window from x -11.2 to 4.2)
	BK.place(m, "Awning_16.6", cf * CFrame.new(-3.5, 9.6, -11 - B.T / 2 - 0.1))
	ceilingFan(m, (cf * CFrame.new(-4, H - 0.3, -4)).Position)
	BK.place(m, "DrinksFridge", cf * CFrame.new(-10.4, 0.4, 8.6))
	BK.place(m, "DrinksFridge_Glass", cf * CFrame.new(-10.4, 0.4, 8.6))
	local fz = cf * CFrame.new(10.9, 0.4, 6.5) * CFrame.Angles(0, math.rad(90), 0)
	BK.place(m, "ChestFreezer", fz)
	BK.place(m, "ChestFreezer_Glass", fz)
	BK.place(m, "WaterRack", cf * CFrame.new(13.2, 0.3, -12.7))
	BK.finish(m, Color3.fromRGB(214, 206, 190))
end

local function sariSari(parent, rng)
	local cf = CFrame.lookAt(at(-300, 41), at(-300, 100))
	local kit = BK.has("Sari_Trim")
	B.openingHook = if kit then BK.opening else nil
	local m = Shops.build(parent, "SariSari", cf, {
		W = 26, D = 22, wall = SARI_WALL, trim = Color3.fromRGB(150, 60, 40), roof = "shed", roofColor = C.RoofRed,
		title = "SARI-SARI STORE", sub = "Mystery Boxes Dito! • Tingi • Load", signBg = Color3.fromRGB(200, 50, 40), signFg = C.Butter,
		shopId = "SariSari", bukasPinto = true, interior = "store", awning = { Color3.fromRGB(40, 120, 200), C.White },
	}, rng)
	B.openingHook = nil
	if kit then
		dressSari(m, cf, rng)
	end
	-- mystery boxes stacked by the door and on the counter: the counter is the box shop
	local function mysteryBox(pos: Vector3, s: number, color: Color3)
		local b = box(m, CFrame.new(pos + V(0, s / 2, 0)) * CFrame.Angles(0, math.rad(rng:NextNumber(-15, 15)), 0), V(s, s, s), color, nil, { Name = "MysteryBox" })
		if BK.has("MysteryBox") then
			-- kit box and ribbon; the part stays as the collider carrying the "?" just proud of the mesh
			b.Transparency = 1
			b.Size = V(s + 0.12, s + 0.06, s + 0.12)
			BK.placeScaled(m, "MysteryBox", b.CFrame, s, color)
			BK.placeScaled(m, "MysteryBox_Ribbon", b.CFrame, s)
		else
			box(m, b.CFrame, V(s + 0.06, s * 0.22, s + 0.06), GOLD, nil, { CanCollide = false })
			box(m, b.CFrame, V(s * 0.22, s + 0.06, s + 0.06), GOLD, nil, { CanCollide = false })
		end
		K.label(b, Enum.NormalId.Front, "?", C.White)
		return b
	end
	local colors = { Color3.fromRGB(150, 70, 200), Color3.fromRGB(40, 140, 220), Color3.fromRGB(230, 80, 60), Color3.fromRGB(60, 170, 90) }
	-- outside, on the doorstep side of the window
	local base = cf * CFrame.new(-8, 0, -15)
	mysteryBox((base * CFrame.new(-1.4, 0.3, 0)).Position, 2.4, colors[1])
	mysteryBox((base * CFrame.new(1.4, 0.3, 0)).Position, 2.4, colors[2])
	mysteryBox((base * CFrame.new(0, 2.7, 0)).Position, 2, colors[3])
	B.sign(m, cf * CFrame.new(-8, 7.6, -15), 6, 1.4, "MYSTERY BOX!", Color3.fromRGB(150, 70, 200), C.Butter, { stroke = true })
	K.cyl(m, (cf * CFrame.new(-11.2, 0.3, -15)).Position, (cf * CFrame.new(-11.2, 6.9, -15)).Position, 0.3, { Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal })
	K.cyl(m, (cf * CFrame.new(-4.8, 0.3, -15)).Position, (cf * CFrame.new(-4.8, 6.9, -15)).Position, 0.3, { Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal })
	-- inside, on the counter
	local counterTop = cf * CFrame.new(0, 3.9, 22 / 2 - 0.8 - 4.2)
	for i, x in { -4.5, 4.5 } do
		mysteryBox((counterTop * CFrame.new(x, 0, 0)).Position, 1.4, colors[i + 2])
	end
	-- the tambayan bench out front
	bench(m, (cf * CFrame.new(-1.5, 0.3, -14)).Position, cf.LookVector)
	return m
end

------------------------------------------------------------------ Area A: the rest

local function areaA(root, rng)
	local a = model(root, "AreaA")
	-- forecourt along the highway with an accent path to the hall door
	box(a, CFrame.new(-244, 0.12, -119), V(24, 0.24, 142), Color3.fromRGB(222, 214, 198), Enum.Material.Pavement, { Name = "Forecourt" })
	box(a, CFrame.new(-245, 0.25, HALL.Z), V(22, 0.05, 12), Color3.fromRGB(190, 172, 145), Enum.Material.Pavement, { CanCollide = false, Name = "EntryPath" })
	B.openingHook = if BK.ready() then BK.opening else nil -- kit windows and doors (sizes it has)
	barangayHall(a, rng)
	task.wait()
	tanodOutpost(a, rng)
	healthStation(a, rng)
	B.openingHook = nil
	task.wait()
	coveredWalk(a, TANOD.Z - TANOD.W / 2, HALL.Z - 10)
	coveredWalk(a, HALL.Z + 10, HEALTH.Z + HEALTH.W / 2)

	-- stone markers either side of the path, the flag beside the Brgy. Maligaya one (clear of the name board)
	local fp = at(-239, HALL.Z - 16)
	Plaza.cylY(a, fp + V(0, 0.4, 0), 7, 0.8, C.White, Enum.Material.Concrete, { Name = "FlagBase" })
	flagpole(a, fp + V(0, 0.8, 0), V(1, 0, 0), 30, { Color3.fromRGB(40, 70, 170), Color3.fromRGB(200, 40, 50), C.White })
	for _, s in { { -140, "BRGY. MALIGAYA", "Itinatag 1952" }, { -104, "HALL OF FAME", "Sino ang pinakamasipag? Tingnan sa loob!" } } do
		local mk = CFrame.lookAt(at(-247, s[1]), at(0, s[1]))
		local stone = box(a, mk * CFrame.new(0, 1.8, 0), V(14, 3.6, 1.6), Color3.fromRGB(150, 140, 125), Enum.Material.Brick, { Name = "Marker" })
		if BK.has("Marker14_Stone") then
			stone.Transparency = 1
			BK.place(a, "Marker14_Stone", mk, Color3.fromRGB(196, 186, 168))
			BK.place(a, "Marker14_Trim", mk)
		end
		B.sign(a, mk * CFrame.new(0, 2.2, -0.95), 12, 2, s[2], NAVY, GOLD, { sub = s[3] })
	end

	-- one straight row of trees along the highway (round planters you can sit on), benches between
	for _, z in { -184, -166, -148, -96, -78, -60 } do
		Plaza.planter(a, at(-237, z, 0.24), rng)
	end
	for _, z in { -175, -157, -87, -69 } do
		bench(a, at(-241, z, 0.24), V(-1, 0, 0))
	end
	for _, p in { at(-252, -131), at(-252, -113), at(-268, -46), at(-300, -194) } do
		local can, lid, label = Plaza.trashCan(a, p + V(0, 0.24, 0), "Highway", true)
		if SK.ready() or BK.has("TwinBins") then
			-- twin swinging bins; the TrashCan part stays as the (invisible) scavenging spot
			can.Transparency = 1
			lid:Destroy()
			label:Destroy()
			local cf = CFrame.lookAt(p + V(0, 0.24, 0), p + V(10, 0.24, 0))
			if SK.ready() then
				SK.place(a, "TwinBins", cf):SetAttribute("Mesh", true)
			else
				BK.place(a, "TwinBins", cf)
			end
		end
	end

	vehicleBay(a, rng)
	task.wait()

	-- parking lot between the Health Station and the Sari-Sari, entered from the Barangay road
	local lot = B.parking(a, CFrame.lookAt(at(-290, -10, 0), at(-290, 100, 0)), 4, 2)
	lot.Name = "BarangayParking"
	local cars = { ["0,0"] = "Ambulance", ["0,2"] = "Sedan", ["1,0"] = "Sedan", ["1,1"] = "AUV", ["1,3"] = "Pickup" }
	for _, stall in lot:GetChildren() do
		if stall.Name == "ParkingStall" then
			stall:SetAttribute("Lot", "Barangay")
			local kind = cars[`{stall:GetAttribute("Row")},{stall:GetAttribute("Col")}`]
			if kind then
				local ground = CFrame.new(stall.Position.X, 0.16, stall.Position.Z) * stall.CFrame.Rotation
				if kind == "Ambulance" then
					ambulance(a, ground, rng)
				else
					parkedCar(a, ground, kind, nil, rng)
				end
			end
		end
	end
	for _, p in { at(-266, -42), at(-266, 20) } do
		K.lamp(a, p, V(-1, 0, 0), 26)
	end
	task.wait()

	-- the Barangay road side: service yard behind the hall, trees and lamps in straight rows
	B.waterTank(a, at(-306, -142), Color3.fromRGB(60, 90, 160))
	local gen = box(a, CFrame.new(-306, 2, -104), V(4, 4, 7), Color3.fromRGB(230, 200, 60), Enum.Material.Metal, { Name = "Generator" })
	K.label(gen, Enum.NormalId.Left, "GENERATOR", Color3.fromRGB(40, 40, 45))
	box(a, CFrame.new(-306, 0.15, -104), V(6, 0.3, 9), C.Concrete, Enum.Material.Concrete)
	for _, z in { -188, -170, -82, -62 } do
		Plaza.planter(a, at(-306, z, 0), rng)
	end
	for _, z in { -179, -141, -103, -72 } do
		K.lamp(a, at(-315, z), V(-1, 0, 0), 22)
	end

	sariSari(a, rng)
	Plaza.poso(a, at(-275, 36, 0.2), V(1, 0, 0))
	return a
end

-- Rebuild only Area A (the barangay compound and the Sari-Sari).
function M.rebuildAreaA()
	local build = workspace.Map.Zones.Highway.Build
	local old = build:FindFirstChild("AreaA")
	if old then
		old:Destroy()
	end
	return areaA(build, Random.new(404))
end

------------------------------------------------------------------ Area B: Food Park

-- { title, sub, shopId?, kind, sign bg, roof }
local STALLS = {
	{ "KWEK-KWEK", "Fishball • Kikiam", "KwekKwekStall", "fishball", Color3.fromRGB(240, 130, 40) },
	{ "SILOGAN", "Tapsilog • Longsilog", "Silogan", "plain", Color3.fromRGB(200, 60, 50) },
	{ "BURGER STAND", "Burger • Fries", "BurgerStand", "plain", Color3.fromRGB(230, 170, 40) },
	{ "LUGAWAN", "Lugaw • Goto • Arroz Caldo", "LugawStall", "plain", Color3.fromRGB(150, 110, 70) },
	{ "IHAW-IHAW", "Isaw • BBQ • Betamax", "IhawIhaw", "ihaw", Color3.fromRGB(150, 40, 40) },
	{ "BUKO JUICE", "Sariwang Buko", nil, "plain", Color3.fromRGB(80, 160, 80) },
	{ "SIOPAO • SIOMAI", "Mainit-init pa!", "Siopaohan", "plain", Color3.fromRGB(220, 90, 90) },
	{ "CARINDERIA", "Ulam + Kanin", "Carinderia", "plain", Color3.fromRGB(60, 120, 180) },
	{ "HALO-HALO", "Malamig • Masarap", nil, "plain", Color3.fromRGB(180, 100, 200) },
	{ "FISHBALL", "Sauce: Matamis • Maanghang", "KwekKwekStall", "fishball", Color3.fromRGB(240, 110, 70) },
	{ "TURON & BANANA-Q", "Kamote-Q din!", nil, "plain", Color3.fromRGB(210, 150, 50) },
	{ "SAGO'T GULAMAN", "P10 lang!", nil, "plain", Color3.fromRGB(70, 140, 200) },
}
local WALLS = { C.Mint, C.Salmon, C.Sky, C.Butter, C.Lilac, C.Cream }

local FP = { X0 = -556, X1 = -306, Z0 = 102, Z1 = 246, AisleX = -435 }

local function foodStall(parent, i: number, cf: CFrame, rng)
	local s = STALLS[(i - 1) % #STALLS + 1]
	return Shops.stall(parent, "FoodStall_" .. s[1], cf, {
		title = s[1], sub = s[2], shopId = s[3], kind = s[4], signBg = s[5], signFg = C.White,
		wall = WALLS[(i - 1) % #WALLS + 1], roofColor = s[5]:Lerp(C.RoofRed, 0.4), counterColor = s[5]:Lerp(C.White, 0.5),
	}, rng)
end

-- Food court palette: one chair colour, white tables, canvas umbrellas, wood and charcoal.
local COURT = {
	Chair = Color3.fromRGB(40, 128, 128),
	Table = C.White,
	Umbrella = Color3.fromRGB(240, 230, 210),
	Charcoal = Color3.fromRGB(58, 60, 64),
	Accent = Color3.fromRGB(184, 166, 140),
	Hub = at(FP.AisleX, 174), -- the big tree in the middle of the aisle
}

-- Long communal table (cf = centre at ground, long side along RightVector) with a bench on each side.
local function picnicTable(parent, cf: CFrame)
	local m = model(parent, "PicnicTable")
	box(m, cf * CFrame.new(0, 2.75, 0), V(10, 0.3, 3.2), C.Wood, Enum.Material.WoodPlanks, { Name = "Top" })
	for _, x in { -4, 4 } do
		box(m, cf * CFrame.new(x, 1.3, 0), V(0.35, 2.6, 2.4), COURT.Charcoal, Enum.Material.Metal)
		box(m, cf * CFrame.new(x, 0.9, 0), V(0.3, 0.3, 6.2), COURT.Charcoal, Enum.Material.Metal)
	end
	for _, s in { 1, -1 } do
		-- the seat's LookVector points at the table so NPCs sit facing it
		local seatCf = cf * CFrame.new(0, 1.6, s * 2.6) * (if s < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
		local seat = box(m, seatCf, V(10, 0.3, 1.2), C.Wood, Enum.Material.WoodPlanks, { Name = "Bench" })
		seat:SetAttribute("FaceFront", true)
		seat:AddTag("Bench")
	end
	return m
end

-- Round white table, canvas umbrella, four chairs in the court colour.
local function tableSet(parent, c: Vector3, rot: number)
	local m = model(parent, "TableSet")
	K.roundTable(m, c, COURT.Table, COURT.Umbrella)
	for k = 0, 3 do
		local a = math.rad(k * 90 + rot)
		local d = V(math.cos(a), 0, math.sin(a))
		K.chair(m, c + d * 3.4, -d, COURT.Chair)
	end
	return m
end

-- Charcoal planter box (cf = centre at ground, long along RightVector) with shrubs and flowers.
local FLOWERS = { Color3.fromRGB(245, 245, 240), Color3.fromRGB(240, 200, 80), Color3.fromRGB(230, 120, 140) }
local function planterBox(parent, cf: CFrame, w: number, rng)
	local m = model(parent, "PlanterBox")
	box(m, cf * CFrame.new(0, 0.9, 0), V(w, 1.8, 3.2), COURT.Charcoal, Enum.Material.Concrete, { Name = "Box" })
	box(m, cf * CFrame.new(0, 1.82, 0), V(w - 0.6, 0.1, 2.6), Color3.fromRGB(95, 150, 70), Enum.Material.Grass, { CanCollide = false })
	for x = -w / 2 + 2, w / 2 - 2, 3 do
		K.bush(m, (cf * CFrame.new(x, 1.5, 0)).Position, rng)
		local fp = cf * CFrame.new(x + 1.5, 2.6, rng:NextNumber(-0.6, 0.6))
		K.part(m, { Shape = Enum.PartType.Ball, Size = V(0.8, 0.8, 0.8), CFrame = fp, Color = FLOWERS[rng:NextInteger(1, #FLOWERS)], Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end
	if SK.ready() then
		SK.convertPlanterBox(m)
	end
	return m
end

-- Low light bollard with a warm glow.
local function bollard(parent, p: Vector3)
	local m = model(parent, "Bollard")
	K.cyl(m, p, p + V(0, 3, 0), 0.9, { Color = COURT.Charcoal, Material = Enum.Material.Metal })
	local cap = K.part(m, { Shape = Enum.PartType.Cylinder, Size = V(0.6, 0.95, 0.95), CFrame = CFrame.new(p + V(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 218, 160), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 205, 150)
	light.Brightness = 0.6
	light.Range = 14
	light.Shadows = false
	light.Parent = cap
	if SK.ready() then
		SK.convertBollard(m)
	end
	return m
end

-- The big tree in the middle: raised round planter, a ring of benches facing out, bollards and bins.
local function courtHub(parent, rng)
	local m = model(parent, "TreeHub")
	local h = COURT.Hub
	Plaza.cylY(m, h + V(0, 0.315, 0), 46, 0.04, COURT.Accent, Enum.Material.Pavement, { CanCollide = false, CastShadow = false, Name = "AccentRing" })
	Plaza.cylY(m, h + V(0, 0.32, 0), 40, 0.04, PAVER, Enum.Material.Pavement, { CanCollide = false, CastShadow = false })
	Plaza.cylY(m, h + V(0, 1, 0), 16, 2, Color3.fromRGB(215, 205, 185), Enum.Material.Concrete, { Name = "Planter" })
	Plaza.cylY(m, h + V(0, 2.02, 0), 14.6, 0.1, Color3.fromRGB(95, 150, 70), Enum.Material.Grass)
	K.roundTree(m, h + V(0, 2, 0), 2.1, rng)
	for i = 0, 5 do
		local a = math.rad(i * 60 + 20)
		K.bush(m, h + V(math.cos(a) * 5.5, 2, math.sin(a) * 5.5), rng)
	end
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local d = V(math.cos(a), 0, math.sin(a))
		City.parkBench(m, h + d * 11.5 + V(0, 0.3, 0), d)
	end
	for i = 0, 5 do
		local a = math.rad(i * 60 + 30)
		bollard(m, h + V(math.cos(a) * 20, 0.3, math.sin(a) * 20))
	end
	Plaza.trashCan(m, h + V(20, 0.3, 0), "FoodPark")
	Plaza.trashCan(m, h + V(-20, 0.3, 0), "FoodPark")
	return m
end

-- Seating and decor of the food park; rebuildable on its own (M.rebuildFoodParkCourt).
local function foodParkCourt(f, seating, deco)
	local rng = Random.new(5050)
	courtHub(deco, rng)

	-- 6 x 4 staggered spots, the aisle and the tree hub stay open.
	-- T = round table set, P = picnic table, G = planter box
	local cols = { -522, -498, -474, -396, -372, -348 }
	local rows = { 138, 162, 186, 210 }
	local plan = {
		"TPTTPT",
		"GTTTTP",
		"TTPPTT",
		"PTTTGT",
	}
	for r, z in rows do
		for ci, x in cols do
			local kind = string.sub(plan[r], ci, ci)
			local shift = if r % 2 == 0 then (if ci <= 3 then -8 else 8) else 0
			local c = at(x + shift + rng:NextNumber(-1.5, 1.5), z + rng:NextNumber(-1.5, 1.5), 0.3)
			if kind == "T" then
				tableSet(seating, c, rng:NextNumber(0, 90))
			elseif kind == "P" then
				local yaw = (if rng:NextNumber() < 0.5 then 0 else 90) + rng:NextNumber(-8, 8)
				picnicTable(seating, CFrame.new(c) * CFrame.Angles(0, math.rad(yaw), 0))
			else
				planterBox(deco, CFrame.new(c) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 180)), 0), 10, rng)
			end
		end
		task.wait()
	end

	-- string lights between posts along the rows; near the tree the posts step aside and the
	-- lights run out from the tree's crown instead of across the aisle
	local crown = COURT.Hub + V(0, 14, 0)
	local function toTree(p: Vector3)
		local d = ((p - crown) * V(1, 0, 1)).Unit
		stringLights(deco, p, crown + d * 3, 1.5)
	end
	for z = 126, 226, 20 do
		local nearHub = math.abs(z - COURT.Hub.Z) < 30
		local gap = if nearHub then 28 else 8
		local a = post(deco, at(-540, z, 0.3), 13)
		local m1 = post(deco, at(FP.AisleX - gap, z, 0.3), 13)
		local m2 = post(deco, at(FP.AisleX + gap, z, 0.3), 13)
		local b = post(deco, at(-318, z, 0.3), 13)
		stringLights(deco, a, m1, 2.2)
		stringLights(deco, m2, b, 2.2)
		if nearHub or z == 146 or z == 206 then
			toTree(m1)
			toTree(m2)
		else
			stringLights(deco, m1, m2, 1)
		end
	end
	for _, p in { at(-545, 124), at(-320, 124), at(-545, 228), at(-320, 228) } do
		K.lamp(deco, p + V(0, 0.3, 0), (COURT.Hub - p) * V(1, 0, 1), 26)
	end
	-- a handwashing sink, trash cans, banderitas over the aisle (stopping short of the tree)
	local sink = model(deco, "Hugasan")
	box(sink, CFrame.new(-435, 1.9, 226), V(10, 3.2, 2.4), C.White, Enum.Material.Concrete)
	box(sink, CFrame.new(-435, 3.6, 226), V(10.4, 0.3, 2.8), Color3.fromRGB(120, 180, 210), Enum.Material.Marble)
	for i = -1, 1 do
		K.cyl(sink, V(-435 + i * 3, 3.6, 226.8), V(-435 + i * 3, 4.8, 226.8), 0.3, { Color = Color3.fromRGB(200, 200, 205), Material = Enum.Material.Metal, CanCollide = false })
	end
	B.sign(sink, CFrame.lookAt(V(-435, 6.4, 227.2), V(-435, 6.4, 0)), 6, 1.2, "HUGASAN", Color3.fromRGB(40, 120, 200), C.White, {})
	for _, p in { at(-470, 126), at(-400, 126), at(-540, 176), at(-470, 228), at(-400, 228), at(-322, 176) } do
		Plaza.trashCan(deco, p + V(0, 0.3, 0), "FoodPark")
	end
	for _, x in { -14, 14 } do
		K.bunting(deco, V(FP.AisleX + x, 15, 108), V(FP.AisleX + x, 15, 146), 1.5)
		K.bunting(deco, V(FP.AisleX + x, 15, 202), V(FP.AisleX + x, 15, 228), 1.2)
	end
	-- planter boxes framing the entrance, potted plants at the stall corners
	for _, x in { -17, 17 } do
		planterBox(deco, CFrame.new(at(FP.AisleX + x, 124, 0.3)) * CFrame.Angles(0, math.rad(90), 0), 10, rng)
	end
	for _, p in { at(-536, 124), at(-330, 124), at(-536, 226), at(-330, 226) } do
		B.plant(deco, p + V(0, 0.3, 0), rng)
	end
	-- planters separating the food park from the terminal
	for z = 120, 230, 22 do
		Plaza.planter(deco, at(-309, z, 0.3), rng)
	end
end

-- Rebuild only the food park's seating and decor (the stalls stay as they are).
function M.rebuildFoodParkCourt()
	local f = workspace.Map.Zones.Highway.Build.FoodPark
	for _, name in { "Seating", "Decor" } do
		local old = f:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	foodParkCourt(f, model(f, "Seating"), model(f, "Decor"))
	return f
end

local function foodPark(root, rng)
	local f = model(root, "FoodPark")
	local stalls = model(f, "Stalls")
	local seating = model(f, "Seating")
	local deco = model(f, "Decor")
	box(f, CFrame.new((FP.X0 + FP.X1) / 2, 0.15, (FP.Z0 + FP.Z1) / 2), V(FP.X1 - FP.X0, 0.3, FP.Z1 - FP.Z0), PAVER, Enum.Material.Pavement, { Name = "Paving" })
	-- river railing on the ilog side
	box(f, CFrame.new(FP.X0 - 1, 1.2, (FP.Z0 + FP.Z1) / 2), V(1, 2.4, FP.Z1 - FP.Z0), C.Concrete, Enum.Material.Concrete, { Name = "RiverWall" })
	box(f, CFrame.new(FP.X0 - 1, 3.4, (FP.Z0 + FP.Z1) / 2), V(0.4, 0.3, FP.Z1 - FP.Z0), Color3.fromRGB(60, 60, 65), Enum.Material.Metal, { CanCollide = false })
	City.arch(f, CFrame.lookAt(at(FP.AisleX, 104), at(FP.AisleX, 0)), 30, "FOOD PARK", "Kain Tayo! • Murang Pagkain", Color3.fromRGB(220, 90, 40))

	local n = 0
	-- north row (backs to the main road, facing south), with the entrance gap
	for _, x in { -545, -532, -519, -506, -493, -480, -390, -377, -364, -351, -338, -325 } do
		n += 1
		foodStall(stalls, n, CFrame.lookAt(at(x, 112), at(x, 200)), rng)
	end
	task.wait()
	-- south row (backs to the town wall, facing north)
	for x = -545, -320, 13 do
		n += 1
		foodStall(stalls, n, CFrame.lookAt(at(x, 238), at(x, 0)), rng)
	end
	task.wait()
	-- west row (backs to the ilog, facing east)
	for z = 132, 222, 13 do
		n += 1
		foodStall(stalls, n, CFrame.lookAt(at(-550, z), at(0, z)), rng)
	end
	task.wait()

	foodParkCourt(f, seating, deco)
	return f
end

------------------------------------------------------------------ Area B: TODA terminal

local TT = { X0 = -304, X1 = -230, Z0 = 102, Z1 = 246 }

local function todaTerminal(root, rng)
	local m = model(root, "TodaTerminal")
	box(m, CFrame.new((TT.X0 + TT.X1) / 2, 0.12, (TT.Z0 + TT.Z1) / 2), V(TT.X1 - TT.X0, 0.24, TT.Z1 - TT.Z0), TERMINAL, Enum.Material.Asphalt, { Name = "TerminalPad" })
	City.arch(m, CFrame.lookAt(at(-276, 104), at(-276, 0)), 26, "TODA TERMINAL", "Maligaya TODA • Biyaheng Bayan", Color3.fromRGB(40, 110, 190))
	-- two queue lanes with lines, tricycles nose-to-tail facing the exit (north)
	local lanes = { -284, -268 }
	for _, x in lanes do
		for _, s in { -7, 7 } do
			box(m, CFrame.new(x + s, 0.26, 179), V(0.4, 0.04, 114), C.White, nil, { CanCollide = false, Name = "LaneLine" })
		end
	end
	local num = 0
	for li, x in lanes do
		for z = 126, 228, 8 do
			if rng:NextNumber() < 0.85 then
				num += 1
				City.tricycle(m, CFrame.lookAt(at(x - 1, z, 0.24), at(x - 1, z - 10, 0.24)), TODA_COLORS[(num + li) % #TODA_COLORS + 1], 10 + num)
			end
		end
	end
	-- dispatcher booth at the head of the queue
	local dc = CFrame.lookAt(at(-276, 116), at(-276, 0))
	local booth = B.shell(m, "DispatcherBooth", dc, {
		W = 6, D = 5, H = 8, wall = C.White, trim = Color3.fromRGB(40, 110, 190), roof = "shed", roofColor = Color3.fromRGB(40, 110, 190),
		front = { [1] = { { x = 0, w = 4, y = 3, h = 3, kind = "window" } } },
		left = { [1] = { { x = 0, w = 2.6, y = 0, h = 7, kind = "door" } } },
	})
	B.sign(booth, dc * CFrame.new(0, 7.2, -2.5 - B.T / 2 - 0.3), 6, 1, "DISPATCHER", Color3.fromRGB(40, 110, 190), C.White, {})
	B.menuBoard(m, CFrame.lookAt(at(-260, 112, 8), at(-260, 0, 8)), 7, 4, "PAMASAHE", { "Slums ......... P15", "Plaza .......... P20", "Commercial ... P25", "Business ...... P30" })
	K.cyl(m, at(-260, 112, 0.24), at(-260, 112, 6), 0.4, { Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal })
	-- waiting shed for passengers by the highway sidewalk; the TricycleStand marker is in front of it
	local sc = CFrame.lookAt(at(-240, 150), at(-300, 150)) -- faces west, toward the queue
	local shed = model(m, "WaitingShed")
	for _, x in { -12, 12 } do
		for _, z in { -2.5, 3 } do
			box(shed, sc * CFrame.new(x, 4.5, z), V(0.6, 9, 0.6), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		end
	end
	box(shed, sc * CFrame.new(0, 9.2, 0.3) * CFrame.Angles(math.rad(-6), 0, 0), V(27, 0.35, 9), Color3.fromRGB(40, 110, 190), Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof" })
	box(shed, sc * CFrame.new(0, 0.3, 0.3), V(27, 0.3, 9), C.Concrete, Enum.Material.Concrete)
	for _, x in { -7, 0, 7 } do
		bench(shed, (sc * CFrame.new(x, 0.45, 2.4)).Position, sc.LookVector)
	end
	B.sign(shed, sc * CFrame.new(0, 7.6, -4.2), 14, 1.6, "SAKAYAN NG TRICYCLE", Color3.fromRGB(40, 110, 190), C.White, { sub = "Pila po tayo!" })
	marker(shed, sc * CFrame.new(0, 0.45, -3.5), "TricycleStand", "TricycleStand")
	-- a few parked by the waiting shed and drivers' tambayan
	box(m, CFrame.new(-240, 0.27, 200), V(10, 0.06, 40), Color3.fromRGB(240, 200, 60), nil, { CanCollide = false, Name = "LoadingZone" })
	for _, p in { at(-244, 236), at(-300, 236), at(-300, 110) } do
		K.roundTree(m, p, rng:NextNumber(0.9, 1.1), rng)
	end
	for _, p in { at(-236, 112), at(-236, 240) } do
		K.lamp(m, p + V(0, 0.24, 0), V(-1, 0, 0), 26)
	end
	return m
end

------------------------------------------------------------------ highway lamps and the jeepney stop

local function highwayExtras(root, rng)
	local h = model(root, "HighwayExtras")
	local function skip(z)
		return math.abs(z + 20) < 24 or (z > 52 and z < 108)
	end
	for z = -210, 230, 40 do
		if not skip(z) then
			K.lamp(h, at(-222, z, 0.6), V(1, 0, 0), 30)
			local onBay = z >= L.Bay.Z0 and z <= L.Bay.Z1
			if not (onBay and math.abs(z + 90) < 14) then
				K.lamp(h, at(if onBay then -150 else -160, z, 0.6), V(-1, 0, 0), 30)
			end
		end
	end
	-- jeepney stop shed on the pushed-back sidewalk beside the bay
	local sc = CFrame.lookAt(at(-152, -90, 0.6), at(-200, -90, 0.6)) -- faces the bay (west)
	local shed = model(h, "JeepneyShed")
	for _, x in { -11, 11 } do
		for _, z in { -2, 2.5 } do
			box(shed, sc * CFrame.new(x, 4.5, z), V(0.6, 9, 0.6), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		end
	end
	box(shed, sc * CFrame.new(0, 9.2, 0.2) * CFrame.Angles(math.rad(-6), 0, 0), V(25, 0.35, 8), Color3.fromRGB(240, 180, 40), Enum.Material.Metal, { MaterialVariant = "CorrugatedRoof" })
	box(shed, sc * CFrame.new(0, 5, 3.4), V(23, 5, 0.3), C.Glass, Enum.Material.SmoothPlastic, { Transparency = 0.5, Name = "BackPanel" })
	for _, x in { -6, 0, 6 } do
		bench(shed, (sc * CFrame.new(x, 0, 2)).Position, sc.LookVector)
	end
	B.sign(shed, sc * CFrame.new(0, 7.6, -3.8), 12, 1.6, "JEEPNEY STOP", Color3.fromRGB(240, 180, 40), Color3.fromRGB(30, 30, 35), { sub = "Sakayan • Babaan" })
	K.cyl(shed, at(-157, -118, 0.6), at(-157, -118, 8), 0.3, { Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal })
	B.sign(shed, CFrame.lookAt(at(-157, -118, 8.6), at(-157, -60, 8.6)), 3.6, 1.6, "LOADING", Color3.fromRGB(30, 120, 60), C.White, { sub = "Jeep lang" })
	return h
end

------------------------------------------------------------------ junction stoplights

-- An overhead stoplight: a pole on the curb and an arm over the lanes with one housing per lane. The
-- housings are tagged Stoplight and face the traffic they control; Traffic adds the lamps at runtime.
local function stoplight(parent, base: Vector3, toward: Vector3, laneXs: { number }, armEndX: number)
	local m = model(parent, "Stoplight")
	local dark = Color3.fromRGB(45, 48, 52)
	K.cyl(m, base, base + V(0, 18, 0), 0.9, { Color = dark, Material = Enum.Material.Metal, Name = "Pole" })
	K.cyl(m, base + V(0, 17, 0), V(armEndX, base.Y + 17, base.Z), 0.5, { Color = dark, Material = Enum.Material.Metal, Name = "Arm" })
	for _, x in laneXs do
		local pos = V(x, base.Y + 14.6, base.Z)
		K.cyl(m, pos + V(0, 2, 0), pos + V(0, 2.4, 0), 0.25, { Color = dark, Material = Enum.Material.Metal, CanCollide = false })
		local housing = box(m, CFrame.lookAt(pos, pos + toward), V(1.6, 4, 1.2), dark, Enum.Material.Metal, { CanCollide = false, Name = "Housing" })
		housing:AddTag("Stoplight")
	end
	if SK.ready() then
		SK.convertStoplight(m)
	end
	return m
end

local function junctionLights(root)
	local f = model(root, "JunctionLights")
	-- southbound traffic stops at z 56 (west half), northbound at z 112 (east half)
	stoplight(f, at(-225, 52, 0.6), V(0, 0, -1), { -213.5, -200.5 }, -197)
	stoplight(f, at(-163, 116, 0.6), V(0, 0, 1), { -187.5, -174.5 }, -191)
	return f
end

------------------------------------------------------------------ build

function M.build()
	local rng = Random.new(505)
	local zone = workspace.Map.Zones.Highway
	local old = zone:FindFirstChild("Build")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Build"
	root.Parent = zone
	areaA(root, rng)
	task.wait()
	foodPark(root, rng)
	task.wait()
	todaTerminal(root, rng)
	task.wait()
	highwayExtras(root, rng)
	junctionLights(root)
	-- Blender pieces for the food park, TODA terminal, yard and jeepney stop (HighwayKit.luau)
	if game:GetService("ServerStorage"):FindFirstChild("HighwayKit") then
		require(script.Parent.HighwayKit).convertHighway()
	end
	-- Blender tricycles and parked cars (VehicleKit.luau)
	if game:GetService("ServerStorage"):FindFirstChild("VehicleKit") then
		require(script.Parent.VehicleKit).convertVehicles(root)
	end
	return root
end

return M
