--!strict
-- Blender barangay compound kit (tools/blender/assets/barangay_kit.py, uploaded 2026-12-15) for
-- TownAreas' Area A: the Barangay Hall, Tanod Outpost, Health Station and the covered walkway.
--   require(WorldKit.BarangayKit).build()   -- (re)load both kits into ServerStorage.BarangayKit
--   then rebuild Area A: require(WorldKit.TownAreas).rebuildAreaA()
-- TownAreas uses the kit when ServerStorage.BarangayKit exists, and falls back to its part-built
-- props otherwise. Functional parts stay as they were (often invisible): Bench seats, Poso sinks,
-- counters, colliders, markers, signs and the Hall of Fame boards.
--
-- Kit pieces are modelled in the builders' own local frames (front = -Z), so a piece goes at the
-- same CFrame the part-built prop used. Tinted pieces (SurfaceAppearance.Color) take a colour.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local ARCH_ID = 96461246427346
local PROPS_ID = 76011065001400
local SARI_ID = 121790440191871 -- tools/blender/assets/sari_kit.py: Sari-Sari store, trash bins, markers, banderitas

local BarangayKit = {}

-- Props that block players (Box collision); everything else in the kit is visual only.
local SOLID = {
	Desk7 = true, FilingCabinet = true, Locker = true, WaterDispenser = true, Toilet = true, Lavatory = true,
	TrophyShelf = true, SessionTable = true, Safe = true, ExamBed = true, MedCabinet8 = true, Scale = true,
	WallShelf_14 = true, ["Gondola_4.2"] = true, DrinksFridge = true, ChestFreezer = true, WaterRack = true,
}
local GLASS = { MedCabinet8_Glass = true }

function BarangayKit.build(): Model
	local old = ServerStorage:FindFirstChild("BarangayKit")
	if old then
		old:Destroy()
	end
	local kit = Instance.new("Model")
	kit.Name = "BarangayKit"
	local turn = CFrame.Angles(0, math.pi, 0) -- the GLB arrives half a turn round (see StallKit)
	for _, id in { ARCH_ID, PROPS_ID, SARI_ID } do
		local holder = InsertService:LoadAsset(id)
		for _, d in holder:GetDescendants() do
			if d:IsA("MeshPart") then
				d.CFrame = turn * d.CFrame
				d.Anchored = true
				d.CanTouch = false
				d.Massless = true
				d.CanCollide = SOLID[d.Name] == true
				d.CanQuery = SOLID[d.Name] == true
				d.CastShadow = true
				if d.CanCollide then
					d.CollisionFidelity = Enum.CollisionFidelity.Box
				end
				if GLASS[d.Name] or d.Name:match("_Glass$") then
					for _, c in d:GetChildren() do
						c:Destroy()
					end
					d.TextureID = ""
					d.Material = Enum.Material.SmoothPlastic
					d.Color = Color3.fromRGB(190, 220, 230)
					d.Transparency = 0.55
					d.CastShadow = false
				else
					local sa = d:FindFirstChildWhichIsA("SurfaceAppearance")
					if not sa then
						sa = Instance.new("SurfaceAppearance")
						sa.ColorMap = d.TextureID
						sa.Parent = d
						d.TextureID = ""
					end
				end
				d.Parent = kit
			end
		end
		holder:Destroy()
	end
	kit.WorldPivot = CFrame.new()
	kit.Parent = ServerStorage
	return kit
end

function BarangayKit.ready(): boolean
	return ServerStorage:FindFirstChild("BarangayKit") ~= nil
end

function BarangayKit.has(name: string): boolean
	local kit = ServerStorage:FindFirstChild("BarangayKit")
	return kit ~= nil and kit:FindFirstChild(name) ~= nil
end

-- place() for a piece modelled at unit size (MysteryBox): scaled by `s` about its origin.
function BarangayKit.placeScaled(parent: Instance, name: string, cf: CFrame, s: number, tint: Color3?): MeshPart?
	local c = BarangayKit.place(parent, name, cf, tint)
	local kit = ServerStorage:FindFirstChild("BarangayKit")
	local src = kit and kit:FindFirstChild(name) :: MeshPart?
	if c and src then
		c.Size = src.Size * s
		c.CFrame = cf * CFrame.new(src.CFrame.Position * s) * src.CFrame.Rotation
	end
	return c
end

-- Clone kit piece `name` to `cf` (the frame it was modelled in) under `parent`; tint if given.
function BarangayKit.place(parent: Instance, name: string, cf: CFrame, tint: Color3?): MeshPart?
	local kit = ServerStorage:FindFirstChild("BarangayKit")
	local src = kit and kit:FindFirstChild(name) :: MeshPart?
	if not src then
		return nil
	end
	local c = src:Clone()
	c.CFrame = cf * src.CFrame
	if tint then
		local sa = c:FindFirstChildWhichIsA("SurfaceAppearance")
		if sa then
			sa.Color = tint
		end
	end
	c.Parent = parent
	return c
end

function BarangayKit.fmt(v: number): string
	-- matches Python's f"{v:g}" for the sizes used here (6, 6.5, 3.6, 15.4), rounding float noise
	local s = string.format("%.2f", v)
	s = s:gsub("0+$", ""):gsub("%.$", "")
	return s
end
local fmt = BarangayKit.fmt

local WINDOW_TRIM = Color3.fromRGB(252, 250, 244)

-- B.openingHook: a framed window (aluminium sashes, iron grille, moulded surround) or a door (open
-- glass or wooden leaves) for a known opening size. Returns false for sizes the kit doesn't have, so
-- BuildKit draws its own detail.
function BarangayKit.opening(parent: Instance, frame: CFrame, o): boolean
	local kind = o.kind or "window"
	local size = `{fmt(o.w)}x{fmt(o.h)}`
	local at = frame * CFrame.new(o.x, o.y, 0)
	if kind == "window" or kind == "glass" then -- "glass" = a shop's display window
		if not BarangayKit.has(`Win_{size}_Trim`) then
			return false
		end
		BarangayKit.place(parent, `Win_{size}_Trim`, at, o.trimTint or WINDOW_TRIM)
		BarangayKit.place(parent, `Win_{size}_Metal`, at)
		local glass = Instance.new("Part")
		glass.Name = "Glass"
		glass.Anchored = true
		glass.Size = Vector3.new(o.w - 0.2, o.h - 0.2, 0.1)
		glass.CFrame = frame * CFrame.new(o.x, o.y + o.h / 2, 0)
		glass.Material = Enum.Material.SmoothPlastic
		glass.Color = if o.h < 3 then Color3.fromRGB(225, 235, 238) else Color3.fromRGB(150, 195, 215)
		glass.Transparency = if o.h < 3 then 0.2 else 0.45
		glass.Reflectance = 0.1
		glass.CastShadow = false
		glass.Parent = parent
		return true
	elseif kind == "door" then
		if not BarangayKit.has(`Door_{size}_Trim`) then
			return false
		end
		BarangayKit.place(parent, `Door_{size}_Trim`, at, o.trimTint or WINDOW_TRIM)
		BarangayKit.place(parent, `Door_{size}_Leaf`, at)
		BarangayKit.place(parent, `Door_{size}_Glass`, at)
		return true
	end
	return false
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.06
end

-- Swap a B.shell's cartoon trim (pilasters, floor bands, plinth) and roof (sheets, ridge, fascia,
-- gable wedges) for the kit's mouldings, long-span roof, gutters and gable walls. Roof sheets and
-- wedges stay as invisible colliders. Walls get a painted-render material.
function BarangayKit.dressShell(m: Model, cf: CFrame, prefix: string, colors: { trim: Color3, roof: Color3, wall: Color3 })
	for _, p in m:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "Pilaster" or p.Name == "Band" or p.Name == "Plinth" or p.Name == "Ridge" then
			p:Destroy()
		elseif p.Name == "Roof" or p:IsA("WedgePart") then
			p.Transparency = 1
			p.CastShadow = false
		elseif p.Name == "Wall" then
			p.Material = Enum.Material.Plaster -- plain render (the PaintedWall variant reads muddy here)
		elseif not p.CanCollide and near(p.Size.Y, 0.8) and near(p.Size.Z, 0.3) and p.Size.X > 20 then
			p:Destroy() -- the shed roof's fascia board
		end
	end
	BarangayKit.place(m, prefix .. "_Trim", cf, colors.trim)
	BarangayKit.place(m, prefix .. "_Roof", cf, colors.roof)
	BarangayKit.place(m, prefix .. "_RoofTrim", cf)
	BarangayKit.place(m, prefix .. "_Gable", cf, colors.wall)
	m:SetAttribute("MeshDressed", true)
end

-- Last pass over a dressed building (after its partitions and props): every wall part gets the
-- plaster render, floors plain beige tiles instead of the busy checker variant.
function BarangayKit.finish(m: Model, floorColor: Color3?)
	for _, p in m:GetDescendants() do
		if not p:IsA("BasePart") or p:IsA("MeshPart") then
			continue
		end
		if p.Name == "Wall" then
			p.Material = Enum.Material.Plaster
			p.MaterialVariant = ""
		elseif p.Name == "Floor" or p.Name == "Floor2" then
			p.Material = Enum.Material.CeramicTiles
			p.MaterialVariant = ""
			p.Color = floorColor or Color3.fromRGB(226, 218, 200)
		end
	end
end

return BarangayKit
