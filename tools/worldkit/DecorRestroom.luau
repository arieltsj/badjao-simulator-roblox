-- Public restroom (Plaza, Palengke, Terminal): two doors, a sign, and a sink tagged Poso so
-- players can wash up. Built in Studio from the command bar / MCP; not used at runtime.
local K = require(script.Parent.DecorKit)
local R = {}
local WALL = Color3.fromRGB(228, 232, 226)
local TILE = Color3.fromRGB(80, 150, 160)
function R.build(parent, cf)
	local m = Instance.new("Model")
	m.Name = "PublicRestroom"
	local function at(x, y, z) return cf * CFrame.new(x, y, z) end
	local function wall(size, pos, color, mat)
		return K.part(m, { Size = size, CFrame = at(pos.X, pos.Y, pos.Z), Color = color or WALL, Material = mat or Enum.Material.Plaster })
	end
	K.part(m, { Size = Vector3.new(17, 0.4, 12), CFrame = at(0, 0.2, 0.5), Material = Enum.Material.Concrete, Color = Color3.fromRGB(170, 170, 165) })
	wall(Vector3.new(16, 10, 0.6), Vector3.new(0, 5, 5))
	wall(Vector3.new(0.6, 10, 10), Vector3.new(-8, 5, 0))
	wall(Vector3.new(0.6, 10, 10), Vector3.new(8, 5, 0))
	wall(Vector3.new(2.25, 7, 0.6), Vector3.new(-6.875, 3.5, -5))
	wall(Vector3.new(4.5, 7, 0.6), Vector3.new(0, 3.5, -5))
	wall(Vector3.new(2.25, 7, 0.6), Vector3.new(6.875, 3.5, -5))
	wall(Vector3.new(16, 3, 0.6), Vector3.new(0, 8.5, -5))
	-- tiled skirting on the front
	for _, x in { -6.875, 0, 6.875 } do
		local w = if x == 0 then 4.5 else 2.25
		wall(Vector3.new(w + 0.05, 2.6, 0.1), Vector3.new(x, 1.3, -5.35), TILE, Enum.Material.SmoothPlastic).Reflectance = 0
	end
	K.part(m, { Size = Vector3.new(17.4, 0.6, 11.4), CFrame = at(0, 10.3, 0), Material = Enum.Material.Concrete, Color = Color3.fromRGB(150, 150, 150) })
	K.part(m, { Size = Vector3.new(17.8, 0.3, 1.2), CFrame = at(0, 10.1, -5.9), Material = Enum.Material.Metal, Color = Color3.fromRGB(90, 120, 130) })
	-- doors
	for _, d in { { -4, "MEN", Color3.fromRGB(50, 110, 200) }, { 4, "WOMEN", Color3.fromRGB(220, 80, 140) } } do
		K.part(m, { Size = Vector3.new(3.5, 7, 0.2), CFrame = at(d[1], 3.5, -4.75), Color = d[3], Material = Enum.Material.Wood, Name = "Door" })
		local tag = K.part(m, { Size = Vector3.new(2.6, 0.8, 0.1), CFrame = at(d[1], 5.6, -4.9), Color = Color3.new(1, 1, 1), CanCollide = false })
		K.label(tag, Enum.NormalId.Front, d[2], d[3])
	end
	local sign = K.part(m, { Size = Vector3.new(11, 1.6, 0.15), CFrame = at(0, 8.6, -5.4), Color = Color3.fromRGB(30, 90, 110), CanCollide = false, Name = "Sign" })
	K.label(sign, Enum.NormalId.Front, "PUBLIC RESTROOM", Color3.new(1, 1, 1))
	-- sink between the doors: wash up here like at the poso
	local sink = K.part(m, { Size = Vector3.new(2.6, 0.6, 1.4), CFrame = at(0, 3, -6), Color = Color3.fromRGB(245, 245, 245), Material = Enum.Material.Marble, Name = "Sink" })
	sink:SetAttribute("DisplayName", "Restroom sink")
	sink:AddTag("Poso")
	K.part(m, { Size = Vector3.new(0.6, 2.6, 0.6), CFrame = at(0, 1.4, -5.8), Color = Color3.fromRGB(235, 235, 235), Material = Enum.Material.Marble })
	K.part(m, { Size = Vector3.new(0.2, 0.7, 0.2), CFrame = at(0, 3.6, -5.5), Color = Color3.fromRGB(190, 190, 195), Material = Enum.Material.Metal, CanCollide = false })
	K.part(m, { Size = Vector3.new(1.6, 2, 0.1), CFrame = at(0, 5.2, -5.32), Color = Color3.fromRGB(200, 220, 230), Material = Enum.Material.SmoothPlastic, Reflectance = 0.3, CanCollide = false, Name = "Mirror" })
	-- lamp over the door
	local bulb = K.part(m, { Size = Vector3.new(1.2, 0.4, 0.6), CFrame = at(0, 7.3, -5.5), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 240, 210), CanCollide = false, CastShadow = false })
	local l = Instance.new("PointLight"); l.Range = 16; l.Brightness = 1; l.Color = Color3.fromRGB(255, 230, 200); l.Parent = bulb
	m.Parent = parent
	return m
end
return R
