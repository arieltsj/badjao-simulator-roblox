--!strict
-- Blender Plaza landmarks (checklist #3): tools/blender/assets/plaza_church.py and plaza_kit.py.
--   require(WorldKit.PlazaKit).build()          -- (re)load both kits into ServerStorage.PlazaKit
--   require(WorldKit.PlazaKit).convertPlaza()   -- dress every landmark in Zones.Plaza.Build
--
-- Landmarks are converted in place. Each one's frame comes from an anchor part its builder made
-- (church Floor, fountain Basin, gazebo Floor, playground sand, memorial Pedestal, stage Platform,
-- CourtFloor, restroom Sink), then strip() clears the part-built look:
--   * named surfaces that stay as parts (floors, carpet, court paint, the stage backdrop) are kept;
--   * tagged parts, parts with lights or particles, and invisible markers stay, invisible;
--   * parts carrying text (SurfaceGui) stay visible;
--   * other colliders stay as invisible collision; purely decorative parts are removed.
-- Pieces the street kit already converted (MeshParts, models with the Mesh attribute) are left alone.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local CHURCH_ID = 77381007971271
local PLAZA_ID = 135579809366943

local PlazaKit = {}
local V = Vector3.new

local GLOW = {
	Church_Flames = Color3.fromRGB(255, 200, 120),
	Bantayog_Flames = Color3.fromRGB(255, 200, 120),
	Kiosko_Glow = Color3.fromRGB(255, 236, 200),
	Restroom_Glow = Color3.fromRGB(255, 240, 220),
}

local function kit(): Instance?
	return ServerStorage:FindFirstChild("PlazaKit")
end

function PlazaKit.build(): Model
	local old = kit()
	if old then
		old:Destroy()
	end
	local k = Instance.new("Model")
	k.Name = "PlazaKit"
	local turn = CFrame.Angles(0, math.pi, 0) -- the GLB arrives half a turn round
	for _, id in { CHURCH_ID, PLAZA_ID } do
		local holder = InsertService:LoadAsset(id)
		for _, d in holder:GetDescendants() do
			if d:IsA("MeshPart") then
				d.CFrame = turn * d.CFrame
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.Massless = true
				local glow = GLOW[d.Name]
				if glow or d.Name == "Fountain_Water" then
					for _, c in d:GetChildren() do
						c:Destroy()
					end
					d.TextureID = ""
					if glow then
						d.Material = Enum.Material.Neon
						d.Color = glow
					else
						d.Material = Enum.Material.SmoothPlastic
						d.Color = Color3.fromRGB(96, 150, 176)
						d.Transparency = 0.35
						d.Reflectance = 0.1
					end
					d.CastShadow = false
				else
					local sa = d:FindFirstChildWhichIsA("SurfaceAppearance")
					if not sa then
						sa = Instance.new("SurfaceAppearance")
						sa.ColorMap = d.TextureID
						sa.Parent = d
						d.TextureID = ""
					end
					if d.Name == "Church_Glass" then
						d.Transparency = 0.12
						d.CastShadow = false
					end
				end
				d.Parent = k
			end
		end
		holder:Destroy()
	end
	k.WorldPivot = CFrame.new()
	k.Parent = ServerStorage
	return k :: Model
end

function PlazaKit.ready(): boolean
	return kit() ~= nil
end

function PlazaKit.place(parent: Instance, name: string, cf: CFrame, scale: Vector3?): MeshPart?
	local k = kit()
	local src = k and k:FindFirstChild(name) :: MeshPart?
	if not src then
		warn("PlazaKit: missing", name)
		return nil
	end
	local c = src:Clone()
	if scale then
		c.Size = src.Size * scale
		c.CFrame = cf * CFrame.new(src.CFrame.Position * scale) * src.CFrame.Rotation
	else
		c.CFrame = cf * src.CFrame
	end
	c.Parent = parent
	return c
end

------------------------------------------------------------------ strip

local function convertedAncestor(p: Instance, root: Instance): boolean
	local a = p.Parent
	while a and a ~= root do
		if a:GetAttribute("Mesh") then
			return true
		end
		a = a.Parent
	end
	return false
end

local function functional(p: BasePart): boolean
	if #p:GetTags() > 0 or p.Transparency >= 1 then
		return true
	end
	for _, c in p:GetChildren() do
		if c:IsA("Light") or c:IsA("ParticleEmitter") or c:IsA("ProximityPrompt") or c:IsA("Attachment") then
			return true
		end
	end
	return false
end

local function strip(m: Instance, keep: ((BasePart) -> boolean)?)
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and not d:IsA("MeshPart") and not convertedAncestor(d, m) then
			table.insert(parts, d)
		end
	end
	for _, p in parts do
		if keep and keep(p) then
			continue
		end
		if p:FindFirstChildWhichIsA("SurfaceGui") then
			continue
		end
		if functional(p) then
			p.Transparency = 1
			p.CastShadow = false
		elseif p.CanCollide then
			p.Transparency = 1
			p.CastShadow = false
		else
			p:Destroy()
		end
	end
	m:SetAttribute("Mesh", true)
end

local function named(names: { string }): (BasePart) -> boolean
	local set = {}
	for _, n in names do
		set[n] = true
	end
	return function(p)
		return set[p.Name] == true
	end
end

local function recolorSign(sign: Instance?, bg: Color3, fg: Color3)
	local board = sign and sign:FindFirstChild("Board") :: BasePart?
	if not board then
		return
	end
	board.Color = bg
	local gui = board:FindFirstChildWhichIsA("SurfaceGui")
	if gui then
		for _, l in gui:GetChildren() do
			if l:IsA("TextLabel") then
				l.TextColor3 = fg
				l.TextStrokeTransparency = 1
			end
		end
	end
end

------------------------------------------------------------------ landmarks

function PlazaKit.convertChurch(m: Model): boolean
	local floor = m:FindFirstChild("Floor") :: BasePart?
	if not floor or m:GetAttribute("Mesh") then
		return false
	end
	local cf = floor.CFrame * CFrame.new(0, -0.2, -27)
	strip(m, named({ "Floor", "Carpet", "Ceiling", "Sanctuary" }))
	for _, n in { "Church_Stone", "Church_Trim", "Church_Roof", "Church_Domes", "Church_Glass", "Church_Interior", "Church_Statues", "Church_Flames" } do
		PlazaKit.place(m, n, cf)
	end
	local carpet = m:FindFirstChild("Carpet") :: BasePart?
	if carpet then
		carpet.Color = Color3.fromRGB(118, 44, 50)
	end
	local ceiling = m:FindFirstChild("Ceiling") :: BasePart?
	if ceiling then
		ceiling.Color = Color3.fromRGB(128, 86, 56)
	end
	recolorSign(m:FindFirstChild("Sign"), Color3.fromRGB(84, 56, 38), Color3.fromRGB(240, 230, 210))
	return true
end

function PlazaKit.convertFountain(m: Model): boolean
	local basin = m:FindFirstChild("Basin") :: BasePart?
	if not basin or m:GetAttribute("Mesh") then
		return false
	end
	local cf = CFrame.new(basin.Position - V(0, 0.9, 0))
	strip(m)
	PlazaKit.place(m, "Fountain_Stone", cf)
	PlazaKit.place(m, "Fountain_Water", cf)
	return true
end

function PlazaKit.convertGazebo(m: Model): boolean
	local floor = m:FindFirstChild("Floor") :: BasePart?
	if not floor or m:GetAttribute("Mesh") then
		return false
	end
	local c = floor.Position - V(0, 1, 0)
	-- the benches sit at +-90 degrees from the entry axis, so the entry runs along a seat's RightVector
	local axis = V(1, 0, 0)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Bench" then
			axis = (d.CFrame.RightVector * V(1, 0, 1)).Unit
			break
		end
	end
	strip(m)
	local cf = CFrame.lookAt(c, c + axis)
	PlazaKit.place(m, "Kiosko", cf)
	PlazaKit.place(m, "Kiosko_Glow", cf)
	return true
end

function PlazaKit.convertPlayground(m: Model): boolean
	local sand = m:FindFirstChild("Playground") :: BasePart?
	if not sand or m:GetAttribute("Mesh") then
		return false
	end
	local cf = CFrame.new(sand.Position - V(0, 0.12, 0))
	strip(m, named({ "Playground" }))
	PlazaKit.place(m, "Palaruan_Set", cf)
	return true
end

function PlazaKit.convertMemorial(m: Model): boolean
	local ped = m:FindFirstChild("Pedestal") :: BasePart?
	if not ped or m:GetAttribute("Mesh") then
		return false
	end
	local cf = ped.CFrame * CFrame.new(0, -3.2, 0)
	strip(m, named({ "ParkGrass" }))
	local jersey = m:FindFirstChild("Jersey") :: BasePart?
	if jersey then
		jersey.Transparency = 1 -- keeps PILIPINAS 2 / BATERBONIA 2 on the statue's jersey
		jersey.CastShadow = false
	end
	for _, n in { "Bantayog_Base", "Rene_Statue", "Bantayog_Offerings", "Bantayog_Flames" } do
		PlazaKit.place(m, n, cf)
	end
	return true
end

function PlazaKit.convertStage(m: Model): boolean
	local platform = m:FindFirstChild("Platform") :: BasePart?
	if not platform or m:GetAttribute("Mesh") then
		return false
	end
	local cf = platform.CFrame * CFrame.new(0, -1.6, -8)
	strip(m, named({ "Backdrop", "Bulb" }))
	local backdrop = m:FindFirstChild("Backdrop") :: BasePart?
	if backdrop then
		backdrop.Color = Color3.fromRGB(46, 58, 80)
	end
	recolorSign(m:FindFirstChild("Sign"), Color3.fromRGB(38, 52, 76), Color3.fromRGB(232, 200, 120))
	-- festoon string: warm, muted bulb tones instead of the old rainbow
	local warm = {
		Color3.fromRGB(255, 214, 150),
		Color3.fromRGB(240, 180, 120),
		Color3.fromRGB(226, 150, 120),
		Color3.fromRGB(250, 232, 190),
	}
	local i = 0
	for _, d in m:GetChildren() do
		if d.Name == "Bulb" and d:IsA("BasePart") then
			i += 1
			d.Color = warm[(i - 1) % #warm + 1]
		end
	end
	PlazaKit.place(m, "Stage_Set", cf)
	return true
end

function PlazaKit.convertCourt(m: Model): boolean
	local floor = m:FindFirstChild("CourtFloor") :: BasePart?
	if not floor or m:GetAttribute("Mesh") then
		return false
	end
	local cf = floor.CFrame * CFrame.new(0, -0.14, 0)
	local function ground(p: BasePart): boolean
		local thin = math.min(p.Size.X, p.Size.Y, p.Size.Z) < 0.5
		return thin and (p.Position.Y - cf.Y) < 0.5
	end
	strip(m, ground)
	floor.Color = Color3.fromRGB(74, 104, 132)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and ground(p) then
			if p.Name == "RunOff" then
				p.Color = Color3.fromRGB(106, 128, 104)
			elseif p.Name == "Key" or (p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and p.Size.Y < 12) then
				p.Color = Color3.fromRGB(176, 100, 74)
			end
		end
	end
	recolorSign(m:FindFirstChild("Sign"), Color3.fromRGB(34, 36, 40), Color3.fromRGB(232, 200, 120))
	PlazaKit.place(m, "Court_Fixtures", cf)
	return true
end

function PlazaKit.convertRestroom(m: Model): boolean
	local sink = m:FindFirstChild("Sink") :: BasePart?
	if not sink or m:GetAttribute("Mesh") then
		return false
	end
	local cf = sink.CFrame * CFrame.new(0, -3, 6)
	strip(m, named({ "Door" }))
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Door" then
			local x = cf:PointToObjectSpace(p.Position).X
			p.Color = if x < 0 then Color3.fromRGB(106, 128, 150) else Color3.fromRGB(184, 134, 134)
			p.Material = Enum.Material.SmoothPlastic
		elseif p:IsA("BasePart") and p.Name == "Sign" then
			p.Color = Color3.fromRGB(44, 72, 80)
		end
	end
	PlazaKit.place(m, "Restroom_Shell", cf)
	PlazaKit.place(m, "Restroom_Glow", cf)
	return true
end

-- Bamboo banderitas poles: the pole stays as invisible collision, its coloured cap goes.
function PlazaKit.convertBamboo(parent: Instance): number
	local n = 0
	local poles = {}
	for _, p in parent:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "BambooPole" and p.Transparency < 1 then
			table.insert(poles, p)
		end
	end
	for _, p in poles do
		local h = p.Size.X
		local axis = p.CFrame.RightVector
		if axis.Y < 0 then
			axis = -axis
		end
		local base = p.Position - axis * h / 2
		local top = base + axis * (h + 0.3)
		for _, q in (p.Parent :: Instance):GetChildren() do
			if q:IsA("BasePart") and q ~= p and q.Name ~= "BambooPole" and (q.Position - top).Magnitude < 0.6 and q.Size.X < 1 then
				q:Destroy()
			end
		end
		local name = if math.abs(h - 15) < 0.5 then "BambooPole_15" else "BambooPole_12"
		local scale = if math.abs(h - 15) < 0.5 or math.abs(h - 12) < 0.5 then nil else V(1, h / 12, 1)
		PlazaKit.place(p.Parent :: Instance, name, CFrame.new(base), scale)
		p.Transparency = 1
		p.CastShadow = false
		n += 1
	end
	return n
end

function PlazaKit.convertPlaza(): { [string]: any }
	local root = workspace.Map.Zones.Plaza.Build
	local f = root.Features
	local r: { [string]: any } = {}
	local function try(name: string, fn: (Model) -> boolean)
		local m = f:FindFirstChild(name)
		r[name] = if m then fn(m :: Model) else "missing"
		task.wait()
	end
	try("Simbahan", PlazaKit.convertChurch)
	try("GrandFountain", PlazaKit.convertFountain)
	try("Kiosko", PlazaKit.convertGazebo)
	try("Palaruan", PlazaKit.convertPlayground)
	try("Bantayog", PlazaKit.convertMemorial)
	try("EventStage", PlazaKit.convertStage)
	try("Court3v3", PlazaKit.convertCourt)
	try("PublicRestroom", PlazaKit.convertRestroom)
	r.bamboo = PlazaKit.convertBamboo(root.Banderitas)
	return r
end

return PlazaKit
