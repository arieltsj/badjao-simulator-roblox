--!strict
-- Blender vehicle kit (checklist #5): tools/blender/assets/vehicle_kit.py.
--   require(WorldKit.VehicleKit).build()            -- (re)load the kit into ServerStorage.VehicleKit
--   require(WorldKit.VehicleKit).convertVehicles()  -- parked cars, TODA tricycles, bangkas on the map
--
-- Traffic cars are built at runtime by src/server/CarModels.luau, which uses ServerStorage.VehicleKit
-- when it is there (Body / Trim / Glass / Headlight / Taillight meshes plus CarModels' own Root,
-- Windshield, Grime and Driver parts). Each vehicle's <Kind>_Body mesh is untextured: its Color is
-- the paint colour.
--
-- On the map, the part-built vehicles are converted in place: the frame comes from an anchor part,
-- the decorative parts go, collision stays as invisible parts, and text panels (TODA numbers,
-- patrol and ambulance decals) stay.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET_ID = 116651768457271

local VehicleKit = {}
local V = Vector3.new

local HEAD = Color3.fromRGB(255, 244, 214)
local TAIL = Color3.fromRGB(176, 44, 40)
local GLASS = Color3.fromRGB(60, 78, 92)

local function kit(): Instance?
	return ServerStorage:FindFirstChild("VehicleKit")
end

function VehicleKit.build(): Model
	local old = kit()
	if old then
		old:Destroy()
	end
	local k = Instance.new("Model")
	k.Name = "VehicleKit"
	local turn = CFrame.Angles(0, math.pi, 0) -- the GLB arrives half a turn round
	local holder = InsertService:LoadAsset(ASSET_ID)
	for _, d in holder:GetDescendants() do
		if d:IsA("MeshPart") then
			d.CFrame = turn * d.CFrame
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			local suffix = d.Name:match("_(%a+)$")
			if suffix ~= "Trim" then
				for _, c in d:GetChildren() do
					c:Destroy()
				end
				d.TextureID = ""
				d.Material = Enum.Material.SmoothPlastic
			end
			if suffix == "Body" then
				d.Color = Color3.new(1, 1, 1)
			elseif suffix == "Glass" then
				d.Color = GLASS
				d.Transparency = 0.35
				d.Reflectance = 0.1
				d.CastShadow = false
			elseif suffix == "Head" or suffix == "Tail" then
				d.Color = if suffix == "Head" then HEAD else TAIL
				d.Material = Enum.Material.Neon
				d.CastShadow = false
			elseif suffix == "Trim" then
				local sa = d:FindFirstChildWhichIsA("SurfaceAppearance")
				if not sa then
					sa = Instance.new("SurfaceAppearance")
					sa.ColorMap = d.TextureID
					sa.Parent = d
					d.TextureID = ""
				end
			end
			d.Parent = k
		end
	end
	holder:Destroy()
	k.WorldPivot = CFrame.new()
	k.Parent = ServerStorage
	return k :: Model
end

function VehicleKit.ready(): boolean
	return kit() ~= nil
end

local PART_NAME = { Body = "Body", Trim = "Trim", Glass = "Glass", Head = "Headlight", Tail = "Taillight" }

-- Clone every <base>_* mesh into `parent` at `cf` (vehicle origin: ground centre, front -Z); the
-- Body mesh gets `color`. Returns the Body mesh, or nil when the kit is missing.
function VehicleKit.dress(parent: Instance, base: string, cf: CFrame, color: Color3): MeshPart?
	local k = kit()
	if not k or not k:FindFirstChild(base .. "_Body") then
		return nil
	end
	local body: MeshPart? = nil
	for _, src in k:GetChildren() do
		local b, suffix = src.Name:match("^(%a+)_(%a+)$")
		if b == base and suffix and src:IsA("MeshPart") then
			local c = src:Clone()
			c.Name = PART_NAME[suffix] or suffix
			c.CFrame = cf * src.CFrame
			if suffix == "Body" then
				c.Color = color
				body = c
			end
			c.Parent = parent
		end
	end
	return body
end

-- ---------------------------------------------------------------- muted map colours

local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.06
end

-- old bright builder colours -> the muted family (unknown colours are kept)
local MUTE = {
	{ Color3.fromRGB(40, 120, 200), Color3.fromRGB(84, 110, 140) }, -- TODA blue -> dusty blue
	{ Color3.fromRGB(210, 50, 50), Color3.fromRGB(164, 84, 66) }, -- TODA red -> terracotta
	{ Color3.fromRGB(40, 160, 90), Color3.fromRGB(94, 122, 96) }, -- TODA green -> sage
	{ Color3.fromRGB(240, 180, 40), Color3.fromRGB(188, 148, 72) }, -- TODA yellow -> mustard
	{ Color3.fromRGB(35, 60, 130), Color3.fromRGB(46, 62, 94) }, -- barangay navy -> muted navy
	{ Color3.fromRGB(150, 200, 235), Color3.fromRGB(96, 124, 150) }, -- bangka sky
	{ Color3.fromRGB(245, 165, 140), Color3.fromRGB(170, 104, 86) }, -- bangka salmon
	{ Color3.fromRGB(160, 220, 190), Color3.fromRGB(104, 132, 110) }, -- bangka mint
}

function VehicleKit.mute(c: Color3): Color3
	for _, pair in MUTE do
		if near(c, pair[1]) then
			return pair[2]
		end
	end
	return c
end

local function hasText(p: Instance): boolean
	return p:FindFirstChildWhichIsA("SurfaceGui", true) ~= nil
end

local function collider(parent: Instance, cf: CFrame, size: Vector3, name: string?)
	local p = Instance.new("Part")
	p.Name = name or "Collider"
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Transparency = 1
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
end

-- ---------------------------------------------------------------- tricycles

-- City.tricycle: the Roof part sits at (1.2, 5.55, 0) from the ground centre.
function VehicleKit.convertTricycle(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local roof = m:FindFirstChild("Roof") :: BasePart?
	if not roof then
		return false
	end
	local cf = roof.CFrame * CFrame.new(-1.2, -5.55, 0)
	local color = VehicleKit.mute(roof.Color)
	if not VehicleKit.dress(m, "Tricycle", cf, color) then
		return false
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and not p:IsA("MeshPart") then
			if hasText(p) then
				p.Color = color
				p.CFrame = cf * CFrame.new(2.71, 2.45, 0)
			else
				p:Destroy()
			end
		end
	end
	collider(m, cf * CFrame.new(-1.4, 1.6, -0.3), V(1, 3.2, 5.4))
	collider(m, cf * CFrame.new(1.25, 1.9, 0), V(3, 3.4, 4.4))
	m:SetAttribute("Mesh", true)
	return true
end

-- ---------------------------------------------------------------- bangkas

-- City.bangka: the hull box (2.4 x 1.2 x 9) sits 0.5 above the water-level centre.
function VehicleKit.convertBangka(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local hull: BasePart? = nil
	for _, p in m:GetChildren() do
		if p:IsA("Part") and (p.Size - V(2.4, 1.2, 9)).Magnitude < 0.01 then
			hull = p
		end
	end
	if not hull then
		return false
	end
	local cf = hull.CFrame * CFrame.new(0, -0.5, 0)
	if not VehicleKit.dress(m, "Bangka", cf, VehicleKit.mute(hull.Color)) then
		return false
	end
	for _, p in m:GetChildren() do
		if p ~= hull and p:IsA("BasePart") and not p:IsA("MeshPart") then
			p:Destroy()
		end
	end
	hull.Transparency = 1
	hull.Name = "Collider"
	m:SetAttribute("Mesh", true)
	return true
end

-- ---------------------------------------------------------------- parked cars

-- parts CarModels' part builders make (anything else on a parked car - decals, light bars, the
-- patrol stripes, Collider, Windshield - is kept)
local CAR_PARTS = {
	Wheel = true, Hub = true, Headlight = true, Taillight = true, Plate = true, Body = true, Bumper = true,
	Cabin = true, Roof = true, RearWindow = true, BedFloor = true, BedSide = true, Tailgate = true,
	Chassis = true, Hood = true, Grille = true, Horse = true, Side = true, Stripe2 = true, Post = true,
	Back = true, TaxiSign = true,
}
local ROOF_Y = { Sedan = 4.72, AUV = 5.62 } -- light bars sit on the mesh roof

function VehicleKit.convertParkedCar(car: Model): boolean
	if car:GetAttribute("Fitted") then
		return false
	end
	local kind = car:GetAttribute("Kind")
	local root = car:FindFirstChild("Root") :: BasePart?
	local body = car:FindFirstChild("Body") :: BasePart?
	if type(kind) ~= "string" or not root or not body then
		return false
	end
	local base = if kind == "Taxi" then "Sedan" else kind
	local cf = root.CFrame * CFrame.new(0, -0.5, 0)
	if not car:GetAttribute("Mesh") then
		-- a part-built car: swap the body for the meshes
		if not VehicleKit.dress(car, base, cf, body.Color) then
			return false
		end
		for _, p in car:GetChildren() do
			if p:IsA("BasePart") and not p:IsA("MeshPart") and CAR_PARTS[p.Name] then
				p:Destroy()
			end
		end
		car:SetAttribute("Mesh", true)
	end
	-- fit the extras TownAreas adds (stripes, light bars, the ambulance cross) to the mesh body
	for _, p in car:GetChildren() do
		if p:IsA("BasePart") and not p:IsA("MeshPart") then
			local lp = cf:PointToObjectSpace(p.Position)
			if p.Name == "Stripe" then
				p.CFrame = cf * CFrame.new(math.sign(lp.X) * 2.97, 2.5, 0)
			elseif p.Material == Enum.Material.Neon and ROOF_Y[base] and (p.Size - V(1.6, 0.4, 0.8)).Magnitude < 0.01 then
				p.CFrame = cf * CFrame.new(lp.X, ROOF_Y[base] + 0.2, lp.Z)
			elseif base == "AUV" and p.Name ~= "Collider" and p.Name ~= "Windshield" and math.abs(lp.X) > 2.9 and lp.Y > 3.5 then
				p.CFrame = cf * CFrame.new(math.sign(lp.X) * 2.8, lp.Y, lp.Z)
			end
		end
	end
	car:SetAttribute("Fitted", true)
	return true
end

-- ---------------------------------------------------------------- whole map

function VehicleKit.convertVehicles(root: Instance?): { [string]: number }
	local counts = { Tricycle = 0, Bangka = 0, Car = 0 }
	local map = root or workspace:FindFirstChild("Map")
	if not map then
		return counts
	end
	for _, d in map:GetDescendants() do
		if d:IsA("Model") then
			if d.Name == "Tricycle" or d.Name == "RondaTricycle" then
				if VehicleKit.convertTricycle(d) then
					counts.Tricycle += 1
				end
			elseif d.Name == "Bangka" then
				if VehicleKit.convertBangka(d) then
					counts.Bangka += 1
				end
			elseif d:GetAttribute("Kind") and d:FindFirstChild("Root") and d:FindFirstChild("Collider") then
				if VehicleKit.convertParkedCar(d) then
					counts.Car += 1
				end
			end
		end
	end
	return counts
end

return VehicleKit
