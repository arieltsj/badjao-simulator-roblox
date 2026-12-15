--!strict
-- Low-part car models for highway traffic, built at runtime (no Studio assets needed).
-- Every model is built at the origin: ground at y = 0, front toward -Z (the pivot's LookVector).
-- Parts are anchored and never collide (the client moves them every frame). Each car has:
--   Root       invisible PrimaryPart at the pivot
--   Windshield the glass the player wipes (the wipe prompt goes here)
--   Grime      a dirty film just outside the windshield; hidden once the car is wiped
--   Driver     a head behind the wheel
-- When ServerStorage.VehicleKit (the Blender vehicle kit, tools/worldkit/VehicleKit.luau) is loaded,
-- the body is its meshes instead: Body (the paint colour), Trim, Glass, Headlight, Taillight - five
-- parts per car instead of ~20, which the client moves every frame.

local ServerStorage = game:GetService("ServerStorage")

local CarModels = {}

local V = Vector3.new
local DARK = Color3.fromRGB(40, 40, 45)
local GLASS = Color3.fromRGB(70, 95, 115)
local CHROME = Color3.fromRGB(200, 205, 210)
local TIRE = Color3.fromRGB(30, 30, 32)
local SKIN = { Color3.fromRGB(150, 105, 75), Color3.fromRGB(120, 85, 60), Color3.fromRGB(175, 130, 95) }

local function part(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = size.Magnitude > 3
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

local function wheels(m: Model, halfW: number, zs: { number }, d: number)
	for _, z in zs do
		for _, s in { -1, 1 } do
			part(m, "Wheel", V(0.9, d, d), CFrame.new(s * halfW, d / 2, z), TIRE, nil, Enum.PartType.Cylinder)
			part(m, "Hub", V(0.95, d * 0.5, d * 0.5), CFrame.new(s * halfW, d / 2, z), CHROME, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
end

local function lights(m: Model, halfW: number, y: number, zFront: number, zBack: number)
	for _, s in { -1, 1 } do
		part(m, "Headlight", V(1.1, 0.5, 0.1), CFrame.new(s * (halfW - 0.9), y, zFront - 0.05), Color3.fromRGB(255, 250, 220), Enum.Material.Neon)
		part(m, "Taillight", V(1.1, 0.45, 0.1), CFrame.new(s * (halfW - 0.9), y, zBack + 0.05), Color3.fromRGB(200, 30, 30), Enum.Material.Neon)
	end
	part(m, "Plate", V(1.8, 0.6, 0.08), CFrame.new(0, y - 0.6, zBack + 0.06), Color3.fromRGB(245, 245, 245))
end

-- Slanted windshield from (y0, z0) at the bottom to (y1, z1) at the top, `w` wide, plus the grime film
-- just in front of it and a driver's head behind it.
local function windshield(m: Model, w: number, y0: number, z0: number, y1: number, z1: number, rng: Random)
	local mid = V(0, (y0 + y1) / 2, (z0 + z1) / 2)
	local len = math.sqrt((y1 - y0) ^ 2 + (z1 - z0) ^ 2)
	local tilt = math.atan2(z1 - z0, y1 - y0) -- lean back toward +Z
	local cf = CFrame.new(mid) * CFrame.Angles(tilt, 0, 0)
	local glass = part(m, "Windshield", V(w, len, 0.12), cf, GLASS, Enum.Material.SmoothPlastic)
	glass.Transparency = 0.35
	local grime = part(m, "Grime", V(w - 0.2, len - 0.2, 0.05), cf * CFrame.new(0, 0, -0.1), Color3.fromRGB(120, 100, 70))
	grime.Transparency = 0.35
	grime.Material = Enum.Material.Sand
	part(m, "Driver", V(1.1, 1.1, 1.1), CFrame.new(-1.2, y1 - 0.9, z1 + 1.3), SKIN[rng:NextInteger(1, #SKIN)], nil, Enum.PartType.Ball)
end

-- Clone the kit's <base>_* meshes into the car (built at the origin). False when the kit is missing.
local MESH_NAME = { Body = "Body", Trim = "Trim", Glass = "Glass", Head = "Headlight", Tail = "Taillight" }
local function meshes(m: Model, base: string, color: Color3): boolean
	local kit = ServerStorage:FindFirstChild("VehicleKit")
	if not kit or not kit:FindFirstChild(base .. "_Body") then
		return false
	end
	for _, src in kit:GetChildren() do
		local b, suffix = src.Name:match("^(%a+)_(%a+)$")
		if b == base and suffix and src:IsA("MeshPart") then
			local c = src:Clone()
			c.Name = MESH_NAME[suffix] or suffix
			if suffix == "Body" then
				c.Color = color
			end
			c.Parent = m
		end
	end
	m:SetAttribute("Mesh", true)
	return true
end

local function finish(m: Model, kind: string): Model
	local root = part(m, "Root", V(1, 1, 1), CFrame.new(0, 0.5, 0), Color3.new(1, 1, 1))
	root.Transparency = 1
	m.PrimaryPart = root
	m:SetAttribute("Kind", kind)
	return m
end

local function sedan(m: Model, color: Color3, rng: Random)
	if meshes(m, "Sedan", color) then
		windshield(m, 4.9, 2.8, -3.4, 4.7, -1.75, rng)
		return
	end
	wheels(m, 2.65, { -4.2, 4.2 }, 2.3)
	part(m, "Body", V(5.6, 1.7, 13), CFrame.new(0, 1.95, 0), color, Enum.Material.SmoothPlastic)
	part(m, "Bumper", V(5.8, 0.6, 0.5), CFrame.new(0, 1.35, -6.6), DARK)
	part(m, "Bumper", V(5.8, 0.6, 0.5), CFrame.new(0, 1.35, 6.6), DARK)
	part(m, "Cabin", V(5, 1.8, 4.6), CFrame.new(0, 3.7, 0.4), GLASS, Enum.Material.SmoothPlastic).Transparency = 0.3
	part(m, "Roof", V(5.2, 0.3, 4.2), CFrame.new(0, 4.75, 0.5), color)
	windshield(m, 4.9, 2.8, -3.4, 4.7, -1.75, rng)
	part(m, "RearWindow", V(4.9, 2.3, 0.12), CFrame.new(0, 3.75, 3.35) * CFrame.Angles(math.rad(-40), 0, 0), GLASS, Enum.Material.SmoothPlastic).Transparency = 0.35
	lights(m, 2.8, 2.2, -6.5, 6.5)
end

local BUILDERS: { [string]: (Model, Color3, Random) -> () } = {}

BUILDERS.Sedan = sedan

BUILDERS.Taxi = function(m, color, rng)
	sedan(m, color, rng)
	local signY = if m:GetAttribute("Mesh") then 5.05 else 5.25
	local sign = part(m, "TaxiSign", V(2.4, 0.7, 0.9), CFrame.new(0, signY, 0.5), Color3.fromRGB(206, 170, 82))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(240, 70)
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "TAXI"
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(30, 30, 30)
		label.Parent = gui
		gui.Parent = sign
	end
end

-- Boxy AUV (the "FX"): tall cabin running to the back, upright windshield.
BUILDERS.AUV = function(m, color, rng)
	if meshes(m, "AUV", color) then
		for _, s in { -1, 1 } do
			part(m, "Stripe", V(0.05, 0.4, 13.6), CFrame.new(s * 2.97, 2.5, 0), Color3.fromRGB(214, 208, 196))
		end
		windshield(m, 5.5, 3.15, -3.3, 5.5, -2.7, rng)
		return
	end
	wheels(m, 2.8, { -4.6, 4.4 }, 2.4)
	part(m, "Body", V(5.9, 2, 14), CFrame.new(0, 2.1, 0), color)
	part(m, "Bumper", V(6.1, 0.6, 0.5), CFrame.new(0, 1.4, -7.1), DARK)
	part(m, "Bumper", V(6.1, 0.6, 0.5), CFrame.new(0, 1.4, 7.1), DARK)
	part(m, "Cabin", V(5.7, 2.5, 9.6), CFrame.new(0, 4.3, 2), GLASS, Enum.Material.SmoothPlastic).Transparency = 0.3
	part(m, "Roof", V(5.9, 0.3, 9.8), CFrame.new(0, 5.65, 2.1), color)
	for _, s in { -1, 1 } do
		part(m, "Stripe", V(0.05, 0.4, 13.6), CFrame.new(s * 2.96, 2.5, 0), Color3.fromRGB(245, 245, 245))
	end
	windshield(m, 5.5, 3.15, -3.3, 5.5, -2.7, rng)
	lights(m, 2.95, 2.4, -7, 7)
end

-- Pickup: cab in front, open bed behind.
BUILDERS.Pickup = function(m, color, rng)
	if meshes(m, "Pickup", color) then
		windshield(m, 5.3, 3.05, -4.3, 5.25, -2.6, rng)
		return
	end
	wheels(m, 2.75, { -4.6, 4.6 }, 2.5)
	part(m, "Body", V(5.8, 1.8, 14.5), CFrame.new(0, 2.15, 0), color)
	part(m, "Bumper", V(6, 0.6, 0.5), CFrame.new(0, 1.4, -7.35), CHROME, Enum.Material.Metal)
	part(m, "Cabin", V(5.4, 2.2, 4.4), CFrame.new(0, 4.15, -0.6), GLASS, Enum.Material.SmoothPlastic).Transparency = 0.3
	part(m, "Roof", V(5.6, 0.3, 4), CFrame.new(0, 5.35, -0.4), color)
	windshield(m, 5.3, 3.05, -4.3, 5.25, -2.6, rng)
	part(m, "BedFloor", V(5.4, 0.2, 6), CFrame.new(0, 3.1, 4.2), DARK)
	for _, s in { -1, 1 } do
		part(m, "BedSide", V(0.25, 1.2, 6.4), CFrame.new(s * 2.8, 3.6, 4.1), color)
	end
	part(m, "Tailgate", V(5.8, 1.2, 0.25), CFrame.new(0, 3.6, 7.2), color)
	lights(m, 2.9, 2.4, -7.25, 7.3)
end

-- Jeepney (simplified for traffic): chrome hood, flat upright windshield, long open-sided body, white roof.
BUILDERS.Jeepney = function(m, color, rng)
	if meshes(m, "Jeepney", color) then
		windshield(m, 5.4, 4.95, -4.9, 7.25, -4.8, rng)
		return
	end
	wheels(m, 3, { -6.4, 6.6 }, 3)
	part(m, "Chassis", V(5.8, 0.6, 19.6), CFrame.new(0, 2.2, 0), DARK, Enum.Material.Metal)
	part(m, "Hood", V(5.2, 2.4, 5), CFrame.new(0, 3.7, -7.4), color)
	part(m, "Grille", V(4.4, 2, 0.2), CFrame.new(0, 3.5, -9.95), CHROME, Enum.Material.Metal)
	part(m, "Bumper", V(6.4, 0.7, 0.5), CFrame.new(0, 2.4, -10.2), CHROME, Enum.Material.Metal)
	for _, s in { -1, 1 } do
		part(m, "Headlight", V(0.2, 1, 1), CFrame.new(s * 2.2, 4.1, -10.02) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 250, 215), Enum.Material.Neon, Enum.PartType.Cylinder)
		part(m, "Horse", V(0.25, 0.9, 1), CFrame.new(s * 1.3, 5.4, -9.2), CHROME, Enum.Material.Metal)
		part(m, "Side", V(0.3, 2.6, 14.8), CFrame.new(s * 3.1, 3.9, 2.4), color)
		part(m, "Stripe", V(0.32, 0.45, 14.8), CFrame.new(s * 3.12, 4.6, 2.4), Color3.fromRGB(250, 250, 250))
		part(m, "Stripe2", V(0.32, 0.3, 14.8), CFrame.new(s * 3.12, 3.4, 2.4), Color3.fromRGB(220, 40, 50))
		for k = 0, 3 do
			part(m, "Post", V(0.25, 2.2, 0.25), CFrame.new(s * 3.1, 6.1, -4.7 + k * 4.8), CHROME, Enum.Material.Metal)
		end
	end
	part(m, "Back", V(6.2, 2.6, 0.3), CFrame.new(0, 3.9, 9.75), color)
	part(m, "Roof", V(6.6, 0.4, 15.6), CFrame.new(0, 7.45, 2.2), Color3.fromRGB(235, 235, 238), Enum.Material.Metal)
	windshield(m, 5.4, 4.95, -4.9, 7.25, -4.8, rng)
	part(m, "Taillight", V(1, 0.5, 0.1), CFrame.new(-2.4, 3.2, 9.95), Color3.fromRGB(200, 30, 30), Enum.Material.Neon)
	part(m, "Taillight", V(1, 0.5, 0.1), CFrame.new(2.4, 3.2, 9.95), Color3.fromRGB(200, 30, 30), Enum.Material.Neon)
end

-- muted paint (the modern palette: no out-of-context brights)
local PALETTE = {
	Sedan = { Color3.fromRGB(146, 50, 48), Color3.fromRGB(226, 224, 216), Color3.fromRGB(46, 66, 104), Color3.fromRGB(58, 60, 64), Color3.fromRGB(160, 164, 168) },
	Taxi = { Color3.fromRGB(230, 228, 220) },
	AUV = { Color3.fromRGB(222, 220, 212), Color3.fromRGB(110, 40, 44), Color3.fromRGB(52, 82, 66) },
	Pickup = { Color3.fromRGB(226, 224, 216), Color3.fromRGB(36, 38, 42), Color3.fromRGB(140, 104, 66) },
	Jeepney = { Color3.fromRGB(84, 110, 140), Color3.fromRGB(164, 84, 66), Color3.fromRGB(188, 148, 72), Color3.fromRGB(94, 122, 96) },
}

-- Weighted mix of kinds for traffic.
CarModels.Mix = { "Sedan", "Sedan", "Sedan", "Taxi", "AUV", "AUV", "Pickup", "Jeepney", "Jeepney" }

-- Half the car's length (studs), for spacing.
CarModels.HalfLength = { Sedan = 6.9, Taxi = 6.9, AUV = 7.4, Pickup = 7.6, Jeepney = 10.5 }

function CarModels.Build(kind: string, rng: Random): Model
	local m = Instance.new("Model")
	m.Name = kind
	local colors = PALETTE[kind] or PALETTE.Sedan
	local build = BUILDERS[kind] or BUILDERS.Sedan
	build(m, colors[rng:NextInteger(1, #colors)], rng)
	return finish(m, kind)
end

return CarModels
