--!strict
-- Blender street furniture kit (tools/blender/assets/street_kit.py, checklist #1).
--   require(WorldKit.StreetKit).build()       -- (re)load the kit into ServerStorage.StreetKit
--   require(WorldKit.StreetKit).convertMap()  -- swap every part-built piece under workspace.Map
-- The builders (DecorKit lamp/chair/roundTable/bush/bunting, City.parkBench/arch, TownPlaza
-- trashCan/poso/planter, TownAreas bollard/planterBox/stringLights/stoplight, B.waterTank) call
-- the matching convert* themselves when ServerStorage.StreetKit exists, so rebuilt areas get meshes too.
--
-- Rule for every piece: gameplay parts stay where they were, invisible (Bench / ChairSeat seats,
-- TrashCan, the Poso pump, Stoplight housings, colliders); light parts stay visible and keep their
-- names (Bulb, the Neon string-light balls and bollard bands) so DayNight still tags them.
--
-- Palette: graphite metal, warm concrete and teak, with muted accents. mute() maps the old bright
-- builder colours onto that family, so tinted pieces (chairs, table tops, umbrellas, tanks, flags,
-- arch beams) stay coordinated.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET_ID = 86879129724133 -- v2 (smooth bushes), uploaded 2026-12-15; v1 103776027588865 unused
local StreetKit = {}

local SOLID: { [string]: boolean } = {}

local MUTED = {
	terracotta = Color3.fromRGB(176, 100, 74),
	mustard = Color3.fromRGB(198, 158, 78),
	sand = Color3.fromRGB(206, 184, 140),
	sage = Color3.fromRGB(124, 146, 116),
	teal = Color3.fromRGB(66, 114, 114),
	dustyblue = Color3.fromRGB(100, 124, 148),
	dustyrose = Color3.fromRGB(184, 136, 136),
	cream = Color3.fromRGB(232, 224, 206),
	warmwhite = Color3.fromRGB(234, 230, 220),
	stone = Color3.fromRGB(172, 166, 156),
	charcoal = Color3.fromRGB(62, 64, 68),
	slate = Color3.fromRGB(86, 106, 124),
	clay = Color3.fromRGB(176, 140, 116),
	ecru = Color3.fromRGB(222, 212, 192),
}
StreetKit.Muted = MUTED
local FLAG_CYCLE = { MUTED.terracotta, MUTED.cream, MUTED.teal, MUTED.mustard, MUTED.dustyblue, MUTED.sage }

-- Old bright colour -> its muted counterpart in the street palette.
function StreetKit.mute(c: Color3, soft: boolean?): Color3
	local h, s, v = c:ToHSV()
	if s < 0.2 then
		if v > 0.8 then
			return MUTED.warmwhite
		elseif v > 0.45 then
			return MUTED.stone
		end
		return MUTED.charcoal
	end
	if h < 0.05 or h >= 0.93 then
		return MUTED.terracotta
	elseif h < 0.11 then
		return if soft then MUTED.terracotta else MUTED.mustard
	elseif h < 0.18 then
		return if soft then MUTED.sand else MUTED.mustard
	elseif h < 0.45 then
		return MUTED.sage
	elseif h < 0.54 then
		return MUTED.teal
	elseif h < 0.75 then
		return MUTED.dustyblue
	end
	return MUTED.dustyrose
end

-- Seating: neutrals plus soft sage / slate; warm hues become clay or sand, never orange.
function StreetKit.muteChair(c: Color3): Color3
	local h, s = c:ToHSV()
	if s < 0.2 then
		return StreetKit.mute(c)
	elseif h < 0.11 or h >= 0.9 then
		return MUTED.clay
	elseif h < 0.18 then
		return MUTED.sand
	elseif h < 0.5 then
		return MUTED.sage
	end
	return MUTED.dustyblue
end

-- Umbrella canvas: mostly ecru; cool old colours keep a cool muted accent.
function StreetKit.muteCanvas(c: Color3): Color3
	local h, s = c:ToHSV()
	if s >= 0.2 and h >= 0.2 and h < 0.5 then
		return MUTED.sage
	elseif s >= 0.2 and h >= 0.5 and h < 0.75 then
		return MUTED.dustyblue
	end
	return MUTED.ecru
end

function StreetKit.build(): Model
	local old = ServerStorage:FindFirstChild("StreetKit")
	if old then
		old:Destroy()
	end
	local kit = Instance.new("Model")
	kit.Name = "StreetKit"
	local turn = CFrame.Angles(0, math.pi, 0) -- the GLB arrives half a turn round (see StallKit)
	local holder = InsertService:LoadAsset(ASSET_ID)
	for _, d in holder:GetDescendants() do
		if d:IsA("MeshPart") then
			d.CFrame = turn * d.CFrame
			d.Anchored = true
			d.CanTouch = false
			d.Massless = true
			d.CanCollide = SOLID[d.Name] == true
			d.CanQuery = false
			local sa = d:FindFirstChildWhichIsA("SurfaceAppearance")
			if not sa then
				sa = Instance.new("SurfaceAppearance")
				sa.ColorMap = d.TextureID
				sa.Parent = d
				d.TextureID = ""
			end
			d.Parent = kit
		end
	end
	holder:Destroy()
	-- small pieces never cast useful shadows; skipping them saves shadow-map work on phones
	for _, n in { "Pennant", "FestoonSocket", "Bunting10_A", "Bunting10_B", "Umbrella_Pole" } do
		local p = kit:FindFirstChild(n) :: BasePart?
		if p then
			p.CastShadow = false
		end
	end
	kit.WorldPivot = CFrame.new()
	kit.Parent = ServerStorage
	return kit
end

function StreetKit.ready(): boolean
	return ServerStorage:FindFirstChild("StreetKit") ~= nil
end

-- Places a kit piece at cf (the piece's own origin), optionally tinted and scaled per axis.
function StreetKit.place(parent: Instance, name: string, cf: CFrame, tint: Color3?, scale: Vector3?): MeshPart?
	local kit = ServerStorage:FindFirstChild("StreetKit")
	local src = kit and kit:FindFirstChild(name) :: MeshPart?
	if not src then
		return nil
	end
	local c = src:Clone()
	if scale then
		-- the mesh's local axes are the model's, so per-axis scale is a plain component multiply
		local off = src.CFrame.Position
		c.Size = src.Size * scale
		c.CFrame = cf * CFrame.new(off * scale) * src.CFrame.Rotation
	else
		c.CFrame = cf * src.CFrame
	end
	if tint then
		local sa = c:FindFirstChildWhichIsA("SurfaceAppearance")
		if sa then
			sa.Color = tint
		end
	end
	c.Parent = parent
	return c
end

-- Inverse of a placed piece's offset from its origin: placed = origin * T(off * scale) * rot.
local function src_inv(src: BasePart, scale: Vector3): CFrame
	return (CFrame.new(src.CFrame.Position * scale) * src.CFrame.Rotation):Inverse()
end

local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
	for _, d in p:GetChildren() do
		if d:IsA("Decal") or d:IsA("Texture") then
			d:Destroy()
		end
	end
end

local function near(a: number, b: number, tol: number?): boolean
	return math.abs(a - b) <= (tol or 0.06)
end

local function flatLook(pos: Vector3, dir: Vector3): CFrame
	local f = dir * Vector3.new(1, 0, 1)
	if f.Magnitude < 1e-3 then
		f = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(pos, pos + f.Unit)
end

-- The part-built cylinder along Y (K.cyl): its axis is the part's longest dimension.
local function cylLength(p: BasePart): number
	return math.max(p.Size.X, p.Size.Y, p.Size.Z)
end

------------------------------------------------------------------ lamp

function StreetKit.convertLamp(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local pole = m:FindFirstChild("Pole") :: BasePart?
	local bulb = m:FindFirstChild("Bulb") :: BasePart?
	if not (pole and bulb and near(cylLength(pole), 13, 0.1)) then
		return false
	end
	local base = pole.Position - Vector3.new(0, 6.5, 0)
	local cf = flatLook(base, bulb.Position - base)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d ~= pole and d ~= bulb then
			d:Destroy()
		end
	end
	hide(pole)
	StreetKit.place(m, "Lamp_Pole", cf)
	bulb.Size = Vector3.new(0.84, 0.06, 1.86)
	bulb.CFrame = cf * CFrame.new(0, 12.95, -3.0)
	bulb.Color = Color3.fromRGB(255, 240, 216)
	m:SetAttribute("Mesh", true)
	return true
end

------------------------------------------------------------------ seating

-- City.parkBench: the seat part named "Bench" (tag Bench) plus four loose siblings.
function StreetKit.convertBench(seat: BasePart): boolean
	if seat:GetAttribute("Mesh") then
		return false
	end
	if near(seat.Size.X, 6) and near(seat.Size.Y, 0.4) and near(seat.Size.Z, 1.6) then
		-- City.bench: a 6-stud seat on a wooden block (5 x 1.4 x 1, 0.9 below the seat)
		local parent = seat.Parent :: Instance
		for _, d in parent:GetChildren() do
			if d:IsA("BasePart") and near(d.Size.X, 5) and near(d.Size.Y, 1.4) and near(d.Size.Z, 1) and (d.Position - seat.Position).Magnitude < 1.2 then
				hide(d)
			end
		end
		hide(seat)
		local mesh = StreetKit.place(parent, "ParkBench", seat.CFrame * CFrame.new(0, -1.6, 0), nil, Vector3.new(6 / 7, 1, 1))
		if mesh then
			mesh.Name = "BenchMesh"
		end
		seat:SetAttribute("Mesh", true)
		return true
	end
	if not (near(seat.Size.X, 7) and near(seat.Size.Y, 0.35) and near(seat.Size.Z, 1.7)) then
		return false
	end
	local cf = seat.CFrame * CFrame.new(0, -1.6, 0)
	local parent = seat.Parent :: Instance
	for _, d in parent:GetChildren() do
		if d:IsA("BasePart") and d ~= seat and not d:IsA("MeshPart") and (d.Position - seat.Position).Magnitude < 4.2 then
			local s = d.Size
			local back = near(s.X, 7) and near(s.Y, 1.5) and near(s.Z, 0.25)
			local side = near(s.X, 0.3) and near(s.Y, 2) and near(s.Z, 1.8)
			local arm = near(s.X, 0.35) and near(s.Y, 0.25) and near(s.Z, 1.5)
			if back or side then
				hide(d)
			elseif arm then
				d:Destroy()
			end
		end
	end
	hide(seat)
	local mesh = StreetKit.place(parent, "ParkBench", cf)
	if mesh then
		mesh.Name = "BenchMesh"
	end
	seat:SetAttribute("Mesh", true)
	return true
end

function StreetKit.convertChair(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local seat = m:FindFirstChild("ChairSeat") :: BasePart?
	if not seat then
		return false
	end
	local tint = StreetKit.muteChair(seat.Color)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d ~= seat then
			d:Destroy()
		end
	end
	hide(seat)
	StreetKit.place(m, "Monobloc", seat.CFrame * CFrame.new(0, -1.6, 0), tint)
	m:SetAttribute("Mesh", true)
	return true
end

-- DecorKit.roundTable: top disc (4.2 wide at y 2.7), post, foot, optional umbrella pole and discs.
function StreetKit.convertTable(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local top: BasePart?, foot: BasePart?, canopy: BasePart?
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			local diam = math.max(d.Size.Y, d.Size.Z)
			if near(diam, 4.2) and d.Size.X < 0.5 then
				top = d
			elseif near(diam, 2) and d.Size.X < 0.5 then
				foot = d
			elseif near(diam, 7) then
				canopy = d
			end
		end
	end
	if not (top and foot) then
		return false
	end
	local pos = foot.Position - Vector3.new(0, 0.1, 0)
	local cf = CFrame.new(pos)
	local tint = StreetKit.mute(top.Color, true)
	local umbrella = canopy and StreetKit.muteCanvas(canopy.Color)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d ~= top then
			d:Destroy()
		end
	end
	hide(top)
	StreetKit.place(m, "CafeTable_Top", cf, tint)
	StreetKit.place(m, "CafeTable_Base", cf)
	if umbrella then
		StreetKit.place(m, "Umbrella_Pole", cf)
		StreetKit.place(m, "Umbrella_Canopy", cf, umbrella)
	end
	m:SetAttribute("Mesh", true)
	return true
end

------------------------------------------------------------------ bins

-- TownPlaza.trashCan: the TrashCan part (3.6 x 5 x 3.6) with Lid and Label siblings.
function StreetKit.convertTrashCan(can: BasePart, facing: Vector3?): boolean
	if can:GetAttribute("Mesh") then
		return false
	end
	local parent = can.Parent :: Instance
	for _, n in { "Lid", "Label" } do
		for _, d in parent:GetChildren() do
			if d.Name == n and d:IsA("BasePart") and (d.Position - can.Position).Magnitude < 3.2 then
				d:Destroy()
			end
		end
	end
	hide(can)
	local base = can.Position - Vector3.new(0, can.Size.Y / 2, 0)
	local mesh = StreetKit.place(parent, "StreetBin", flatLook(base, facing or Vector3.new(0, 0, -1)))
	if mesh then
		mesh.Name = "BinMesh"
	end
	can:SetAttribute("Mesh", true)
	return true
end

------------------------------------------------------------------ greenery

local function hash(p: Vector3): number
	return math.abs(math.floor(p.X * 7.31 + p.Z * 3.17 + p.Y * 1.3))
end

-- DecorKit.bush: 2-3 LeafyGrass balls round a ground point.
function StreetKit.convertBush(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local n = 0
	for _, d in m:GetChildren() do
		if d:IsA("Part") and d.Shape == Enum.PartType.Ball then
			local r = d.Size.X / 2
			lo = lo:Min(d.Position - Vector3.one * r)
			hi = hi:Max(d.Position + Vector3.one * r)
			n += 1
		end
	end
	if n == 0 then
		return false
	end
	local ground = lo.Y + (hi.Y - lo.Y) * 0.15 -- the balls sat partly sunk into the ground
	local centre = Vector3.new((lo.X + hi.X) / 2, ground, (lo.Z + hi.Z) / 2)
	local width = math.max(hi.X - lo.X, hi.Z - lo.Z)
	local h = hash(centre)
	local name = if h % 2 == 0 then "Bush_A" else "Bush_B"
	local base = if name == "Bush_A" then 4.6 else 3.6
	local s = math.clamp(width / base, 0.75, 1.5)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d:Destroy()
		end
	end
	StreetKit.place(m, name, CFrame.new(centre) * CFrame.Angles(0, math.rad(h % 360), 0), nil, Vector3.one * s)
	m:SetAttribute("Mesh", true)
	return true
end

local GRASS = Color3.fromRGB(88, 118, 64)

-- TownPlaza.planter: the Ledge cylinder (9 x 1.8) and a grass disc; the tree is left alone.
function StreetKit.convertPlanter(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local ledge = m:FindFirstChild("Ledge") :: BasePart?
	if not (ledge and near(math.max(ledge.Size.Y, ledge.Size.Z), 9, 0.1)) then
		return false
	end
	hide(ledge)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Grass then
			d:Destroy() -- the mesh carries its own soil top
		end
	end
	StreetKit.place(m, "PlanterRound9", CFrame.new(ledge.Position - Vector3.new(0, 0.9, 0)))
	m:SetAttribute("Mesh", true)
	return true
end

-- TownAreas.planterBox: Box (w x 1.8 x 3.2), grass, bushes and flower balls.
local FLOWERS = { Color3.fromRGB(236, 228, 210), Color3.fromRGB(206, 160, 150), Color3.fromRGB(170, 156, 190) }
function StreetKit.convertPlanterBox(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local box = m:FindFirstChild("Box") :: BasePart?
	if not box then
		return false
	end
	hide(box)
	local i = 0
	for _, d in m:GetChildren() do
		if d:IsA("Part") and d.Material == Enum.Material.Grass then
			d:Destroy()
		elseif d:IsA("Part") and d.Shape == Enum.PartType.Ball and d.Material == Enum.Material.SmoothPlastic then
			i += 1
			d.Color = FLOWERS[i % #FLOWERS + 1]
			d.Size = Vector3.one * 0.6
		elseif d:IsA("Model") and d.Name == "Bush" then
			StreetKit.convertBush(d)
		end
	end
	StreetKit.place(m, "PlanterBox6", box.CFrame * CFrame.new(0, -0.9, 0), nil, Vector3.new(box.Size.X / 6, 1, 1))
	m:SetAttribute("Mesh", true)
	return true
end

------------------------------------------------------------------ bollard, poso, tank

function StreetKit.convertBollard(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local body: BasePart?, cap: BasePart?
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			if d.Material == Enum.Material.Neon or d:FindFirstChildWhichIsA("Light") then
				cap = d
			else
				body = d
			end
		end
	end
	if not (body and cap) then
		return false
	end
	local base = body.Position - Vector3.new(0, cylLength(body) / 2, 0)
	body:Destroy()
	cap.Size = Vector3.new(0.48, 0.78, 0.78)
	cap.CFrame = CFrame.new(base + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	cap.Color = Color3.fromRGB(255, 232, 196)
	StreetKit.place(m, "Bollard", CFrame.new(base))
	m:SetAttribute("Mesh", true)
	return true
end

function StreetKit.convertPoso(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local pump = m:FindFirstChild("Poso") :: BasePart?
	local pad: BasePart?
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and near(d.Size.X, 6) and near(d.Size.Y, 0.5) and near(d.Size.Z, 6) then
			pad = d
		end
	end
	if not (pump and pad) then
		return false
	end
	local cf = pad.CFrame * CFrame.new(0, -0.25, 0)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			if d == pump or d == pad or d.Name == "Basin" then
				hide(d)
			else
				d:Destroy()
			end
		end
	end
	StreetKit.place(m, "Poso_Pad", cf)
	StreetKit.place(m, "Poso_Pump", cf)
	m:SetAttribute("Mesh", true)
	return true
end

function StreetKit.convertWaterTank(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local tank = m:FindFirstChild("Tank") :: BasePart?
	if not tank then
		return false
	end
	local base = tank.Position - Vector3.new(0, 4, 0)
	local h, s, v = tank.Color:ToHSV()
	local tint = if s > 0.25 and h > 0.45 and h < 0.75 then MUTED.slate elseif v < 0.35 then MUTED.charcoal else MUTED.stone
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d ~= tank then
			d:Destroy()
		end
	end
	hide(tank)
	local cf = CFrame.new(base) * CFrame.Angles(0, math.rad(hash(base) % 4 * 90), 0)
	StreetKit.place(m, "WaterTank_Stand", cf)
	StreetKit.place(m, "WaterTank_Body", cf, tint)
	m:SetAttribute("Mesh", true)
	return true
end

------------------------------------------------------------------ flags and lights

local WIRE = Color3.fromRGB(36, 37, 40)

-- Banderitas (DecorKit.bunting): each 0.75 diamond flag becomes a pennant in the muted cycle.
function StreetKit.convertBunting(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local flags = {}
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			if near(d.Size.X, 0.75) and near(d.Size.Y, 0.75) and d.Size.Z < 0.1 then
				table.insert(flags, d)
			elseif d.Size.X < 0.1 and d.Size.Y < 0.1 then
				d.Color = WIRE
			end
		end
	end
	if #flags == 0 then
		return false
	end
	-- order along the string so the colour cycle reads left to right
	local a = flags[1].Position
	local far = a
	for _, f in flags do
		if (f.Position - a).Magnitude > (far - a).Magnitude then
			far = f.Position
		end
	end
	table.sort(flags, function(x, y)
		return (x.Position - far).Magnitude > (y.Position - far).Magnitude
	end)
	for i, f in flags do
		local top = f.CFrame * CFrame.Angles(0, 0, math.rad(-45)) * CFrame.new(0, 0.45, 0)
		local p = StreetKit.place(m, "Pennant", top, FLAG_CYCLE[(i - 1) % #FLAG_CYCLE + 1])
		if p then
			p.Name = "Flag"
		end
		f:Destroy()
	end
	m:SetAttribute("Mesh", true)
	return true
end

-- StringLights: Neon balls on a wire. The balls stay (they are the night lights); each gets a socket cap.
function StreetKit.convertStringLights(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local any = false
	for _, d in m:GetChildren() do
		if d:IsA("Part") then
			if d.Shape == Enum.PartType.Ball and d.Material == Enum.Material.Neon then
				d.Size = Vector3.one * 0.42
				d.Color = Color3.fromRGB(255, 234, 200)
				StreetKit.place(m, "FestoonSocket", CFrame.new(d.Position))
				any = true
			elseif d.Size.X < 0.1 and d.Size.Y < 0.1 then
				d.Color = WIRE
			end
		end
	end
	m:SetAttribute("Mesh", true)
	return any
end

------------------------------------------------------------------ stoplight and arch

function StreetKit.convertStoplight(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local pole = m:FindFirstChild("Pole") :: BasePart?
	local arm = m:FindFirstChild("Arm") :: BasePart?
	if not (pole and arm) then
		return false
	end
	local base = pole.Position - Vector3.new(0, cylLength(pole) / 2, 0)
	local mid = arm.Position
	local dir = (Vector3.new(mid.X, base.Y, mid.Z) - base)
	local start = Vector3.new(base.X, mid.Y, base.Z)
	local stop = start + dir.Unit * (dir.Magnitude * 2)
	hide(pole)
	arm:Destroy()
	StreetKit.place(m, "Stoplight_Pole", flatLook(base, dir))
	StreetKit.place(m, "Stoplight_Arm", CFrame.lookAt(start, stop), nil, Vector3.new(1, 1, (stop - start).Magnitude))
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Housing" then
			hide(d)
			StreetKit.place(m, "Stoplight_Housing", d.CFrame)
		elseif d:IsA("BasePart") and d ~= pole and d.Size.Y < 1 and not d:IsA("MeshPart") then
			d:Destroy() -- hanger rods (now part of the housing mesh)
		end
	end
	m:SetAttribute("Mesh", true)
	return true
end

function StreetKit.convertArch(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local pillars = {}
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Pillar" then
			table.insert(pillars, d)
		end
	end
	if #pillars == 0 then
		return false
	end
	local accent: Color3? = nil
	for _, p in pillars do
		local base = p.CFrame * CFrame.new(0, -p.Size.Y / 2, 0)
		-- the coloured cap block sits on the pillar top
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and near(d.Size.X, 3) and near(d.Size.Y, 0.8) and (d.Position - (base * CFrame.new(0, 14.4, 0)).Position).Magnitude < 0.5 then
				accent = d.Color
				d:Destroy()
			end
		end
		hide(p)
		StreetKit.place(m, "Arch_Pillar", base)
	end
	if accent then
		local muted = StreetKit.mute(accent)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Color == accent then
				d.Color = muted
			elseif d:IsA("BasePart") and d.Material == Enum.Material.Metal and d.Size.Y < 0.5 then
				d.Color = Color3.fromRGB(58, 61, 66) -- the corrugated top
			end
		end
	end
	m:SetAttribute("Mesh", true)
	return true
end

------------------------------------------------------------------ whole map

-- Area A pieces placed from the sari kit (BarangayKit): swap for this kit's restyled version in
-- the same spot and size (the bunting is stretched per span).
function StreetKit.replaceBarangayPiece(old: MeshPart): boolean
	local bk = ServerStorage:FindFirstChild("BarangayKit")
	local kit = ServerStorage:FindFirstChild("StreetKit")
	local bsrc = bk and bk:FindFirstChild(old.Name) :: MeshPart?
	local ssrc = kit and kit:FindFirstChild(old.Name) :: MeshPart?
	if not (bsrc and ssrc) then
		return false
	end
	local scale = old.Size / bsrc.Size
	-- origin of the old placement, undoing its (possibly scaled) source offset
	local origin = old.CFrame * src_inv(bsrc, scale)
	local new = StreetKit.place(old.Parent :: Instance, old.Name, origin, nil, scale)
	if new then
		new:SetAttribute("Mesh", true)
	end
	old:Destroy()
	return true
end

function StreetKit.convertMap(root: Instance?): { [string]: number }
	root = root or workspace:FindFirstChild("Map")
	local n: { [string]: number } = {}
	local function count(k: string, ok: boolean)
		if ok then
			n[k] = (n[k] or 0) + 1
		end
	end
	local MODELS = {
		StreetLamp = StreetKit.convertLamp, Chair = StreetKit.convertChair, Table = StreetKit.convertTable,
		PlanterBox = StreetKit.convertPlanterBox, Bush = StreetKit.convertBush, TreePlanter = StreetKit.convertPlanter,
		Bollard = StreetKit.convertBollard, Poso = StreetKit.convertPoso, WaterTank = StreetKit.convertWaterTank,
		Banderitas = StreetKit.convertBunting, StringLights = StreetKit.convertStringLights,
		Stoplight = StreetKit.convertStoplight, Arch = StreetKit.convertArch,
	}
	local list = (root :: Instance):GetDescendants()
	-- planter boxes first, so their bushes are handled with them
	table.sort(list, function(a, b)
		return (a.Name == "PlanterBox" and 0 or 1) < (b.Name == "PlanterBox" and 0 or 1)
	end)
	for i, d in list do
		if d.Parent == nil then
			continue
		end
		if d:IsA("Model") and MODELS[d.Name] then
			count(d.Name, MODELS[d.Name](d))
		elseif d:IsA("BasePart") and d.Name == "Bench" and d:HasTag("Bench") then
			count("Bench", StreetKit.convertBench(d))
		elseif d:IsA("BasePart") and d.Name == "TrashCan" and d:HasTag("TrashCan") then
			if d.Transparency < 1 then -- Area A's cans are already hidden under TwinBins
				count("TrashCan", StreetKit.convertTrashCan(d))
			end
		elseif d:IsA("MeshPart") and (d.Name == "TwinBins" or d.Name == "Bunting10_A" or d.Name == "Bunting10_B") and not d:GetAttribute("Mesh") then
			count(d.Name, StreetKit.replaceBarangayPiece(d))
		end
		if i % 400 == 0 then
			task.wait()
		end
	end
	return n
end

return StreetKit
