--!strict
-- Blender Highway zone kit (checklist #4): tools/blender/assets/highway_kit.py.
--   require(WorldKit.HighwayKit).build()             -- (re)load the kit into ServerStorage.HighwayKit
--   require(WorldKit.HighwayKit).convertHighway()    -- Food Park, TODA terminal, barangay yard, jeepney stop
--   require(WorldKit.HighwayKit).convertOverpass(f)  -- the covered footbridge (Infra.Overpass)
--
-- Like PlazaKit, everything is converted in place from an anchor part its builder made. Colliders
-- stay as invisible parts, tagged and marker parts stay, text boards stay (in a slim graphite frame,
-- muted), purely decorative parts are removed. Wheel stops, sign posts and the parking booth reuse
-- the ShopKit pieces; potted plants reuse the BarangayKit ones.

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET_ID = 81874082485574

local HighwayKit = {}
local V = Vector3.new

local function kit(): Instance?
	return ServerStorage:FindFirstChild("HighwayKit")
end

function HighwayKit.build(): Model
	local old = kit()
	if old then
		old:Destroy()
	end
	local k = Instance.new("Model")
	k.Name = "HighwayKit"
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
			if d.Name:match("_Glass$") then
				for _, c in d:GetChildren() do
					c:Destroy()
				end
				d.TextureID = ""
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.fromRGB(168, 196, 206)
				d.Transparency = 0.55
				d.Reflectance = 0.08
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
			d.Parent = k
		end
	end
	holder:Destroy()
	k.WorldPivot = CFrame.new()
	k.Parent = ServerStorage
	return k :: Model
end

function HighwayKit.ready(): boolean
	return kit() ~= nil
end

function HighwayKit.place(parent: Instance, name: string, cf: CFrame): MeshPart?
	local k = kit()
	local src = k and k:FindFirstChild(name) :: MeshPart?
	if not src then
		warn("HighwayKit: missing", name)
		return nil
	end
	local c = src:Clone()
	c.CFrame = cf * src.CFrame
	c.Parent = parent
	return c
end

-- a piece from another loaded kit (ShopKit, BarangayKit), optionally scaled
local function other(kitName: string, parent: Instance, name: string, cf: CFrame, scale: Vector3?): MeshPart?
	local k = ServerStorage:FindFirstChild(kitName)
	local src = k and k:FindFirstChild(name) :: MeshPart?
	if not src then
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

local function near(a: number, b: number, tol: number?): boolean
	return math.abs(a - b) <= (tol or 0.06)
end

local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

local function fmt(v: number): string
	local s = string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
	return s
end

------------------------------------------------------------------ signs

local function softText(c: Color3): Color3
	local h, s, v = c:ToHSV()
	if s < 0.2 then
		return if v > 0.6 then Color3.fromRGB(246, 242, 234) else c
	end
	return Color3.fromHSV(h, math.min(s, 0.45), math.max(v, 0.88))
end

local function muteBoard(c: Color3): Color3
	local ok, ShopKit = pcall(require, script.Parent.ShopKit)
	if ok then
		return (ShopKit :: any).muteSign(c)
	end
	return c
end

-- A B.sign or B.menuBoard: the board keeps its text, its part frame becomes a slim graphite frame.
function HighwayKit.convertSign(s: Instance): boolean
	local board = s:FindFirstChild("Board") :: BasePart?
	if not board or s:GetAttribute("Mesh") then
		return false
	end
	if not HighwayKit.place(s, `SignFrame_{fmt(board.Size.X)}x{fmt(board.Size.Y)}`, board.CFrame) then
		return false
	end
	for _, d in s:GetChildren() do
		if d:IsA("BasePart") and d ~= board and not d:IsA("MeshPart") then
			d:Destroy()
		end
	end
	board.Color = muteBoard(board.Color)
	board.Material = Enum.Material.SmoothPlastic
	local gui = board:FindFirstChildWhichIsA("SurfaceGui")
	if gui then
		for _, l in gui:GetDescendants() do
			if l:IsA("TextLabel") then
				l.TextColor3 = softText(l.TextColor3)
				l.TextStrokeTransparency = 1
			end
		end
	end
	s:SetAttribute("Mesh", true)
	return true
end

------------------------------------------------------------------ strip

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

local function inSign(p: Instance, root: Instance): boolean
	local a = p.Parent
	while a and a ~= root.Parent do
		if a.Name == "Sign" or a.Name == "MenuBoard" then
			return true
		end
		if a == root then
			break
		end
		a = a.Parent
	end
	return false
end

local function converted(p: Instance, root: Instance): boolean
	local a = p.Parent
	while a and a ~= root do
		if a:GetAttribute("Mesh") then
			return true
		end
		a = a.Parent
	end
	return false
end

-- Clears the part-built look of `m` (signs are framed instead, see convertSign).
local function strip(m: Instance, keep: ((BasePart) -> boolean)?)
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and not d:IsA("MeshPart") and not converted(d, m) and not inSign(d, m) then
			table.insert(parts, d)
		end
	end
	for _, p in parts do
		if (keep and keep(p)) or p:FindFirstChildWhichIsA("SurfaceGui") then
			continue
		end
		if functional(p) or p.CanCollide then
			hide(p)
		else
			p:Destroy()
		end
	end
	for _, d in m:GetDescendants() do
		if (d.Name == "Sign" or d.Name == "MenuBoard") and d:IsA("Model") then
			HighwayKit.convertSign(d)
		end
	end
	m:SetAttribute("Mesh", true)
end

-- A K.cyl pole (Size.X = length, standing upright) as the ShopKit sign post, stretched to fit.
local function convertPole(p: BasePart): boolean
	local len = p.Size.X
	local base = CFrame.new(p.Position - V(0, len / 2, 0))
	if other("ShopKit", p.Parent :: Instance, "SignPost", base, V(1, len / 6.8, 1)) then
		hide(p)
		return true
	end
	return false
end

local function isPole(p: Instance): boolean
	return p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and p.Material == Enum.Material.Metal
		and p.Size.X > 4 and p.Size.Y < 0.5 and math.abs(p.CFrame.RightVector.Y) > 0.99
end

------------------------------------------------------------------ pieces

function HighwayKit.convertPicnicTable(m: Model): boolean
	local top = m:FindFirstChild("Top") :: BasePart?
	if not top or m:GetAttribute("Mesh") then
		return false
	end
	local cf = top.CFrame * CFrame.new(0, -2.75, 0)
	strip(m)
	HighwayKit.place(m, "PicnicTable", cf)
	return true
end

function HighwayKit.convertHugasan(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local body: BasePart? = nil
	for _, p in m:GetChildren() do
		if p:IsA("Part") and near(p.Size.X, 10) and near(p.Size.Y, 3.2) then
			body = p
		end
	end
	if not body then
		return false
	end
	local cf = CFrame.new(body.Position - V(0, 1.6, 0))
	strip(m)
	HighwayKit.place(m, "Hugasan", cf)
	return true
end

function HighwayKit.convertHub(m: Model): boolean
	local planter = m:FindFirstChild("Planter") :: BasePart?
	if not planter or planter.Transparency >= 1 then
		return false
	end
	HighwayKit.place(m, "HubPlanter", CFrame.new(planter.Position - V(0, 1, 0)))
	hide(planter)
	for _, p in m:GetChildren() do
		if p:IsA("Part") and p.Material == Enum.Material.Grass and near(math.max(p.Size.Y, p.Size.Z), 14.6) then
			p:Destroy()
		end
	end
	return true
end

-- BarangayKit potted plants, as the shops use (the pot is the cylinder).
local function convertPottedPlant(m: Model, rng: Random): boolean
	for _, p in m:GetChildren() do
		if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
			local kind = if rng:NextNumber() < 0.5 then "PlantSnake" else "PlantRubber"
			local cf = CFrame.new(p.Position - V(0, 0.7, 0)) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
			if other("BarangayKit", m.Parent :: Instance, kind, cf) then
				m:Destroy()
				return true
			end
			return false
		end
	end
	return false
end

function HighwayKit.convertFoodPark(f: Instance): { [string]: number }
	local n = { tables = 0, posts = 0, plants = 0 }
	local rng = Random.new(6060)
	local seating = f:FindFirstChild("Seating")
	if seating then
		for _, m in seating:GetChildren() do
			if m:IsA("Model") and m.Name == "PicnicTable" and HighwayKit.convertPicnicTable(m) then
				n.tables += 1
			end
		end
	end
	local deco = f:FindFirstChild("Decor")
	if deco then
		for _, d in deco:GetChildren() do
			if d:IsA("BasePart") and d.Name == "LightPost" and d.Transparency < 1 then
				HighwayKit.place(deco, "LightPost13", CFrame.new(d.Position - V(0, d.Size.X / 2, 0)))
				hide(d)
				n.posts += 1
			elseif d:IsA("Model") and d.Name == "PottedPlant" and convertPottedPlant(d, rng) then
				n.plants += 1
			elseif d:IsA("Model") and d.Name == "Hugasan" then
				HighwayKit.convertHugasan(d)
			elseif d:IsA("Model") and d.Name == "TreeHub" then
				HighwayKit.convertHub(d)
			end
		end
	end
	return n
end

function HighwayKit.convertBooth(m: Model): boolean
	local floor = m:FindFirstChild("Floor") :: BasePart?
	if not floor or m:GetAttribute("Mesh") then
		return false
	end
	local cf = floor.CFrame * CFrame.new(0, -0.2, 0)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Roof" or p:IsA("WedgePart")) then
			p:Destroy()
		end
	end
	strip(m, function(p)
		return p.Name == "Glass"
	end)
	local glass = m:FindFirstChild("Glass") :: BasePart?
	if glass then
		glass.Material = Enum.Material.SmoothPlastic
		glass.Color = Color3.fromRGB(168, 196, 206)
		glass.Transparency = 0.5
		glass.Reflectance = 0.08
		glass.CastShadow = false
	end
	HighwayKit.place(m, "DispatchBooth", cf)
	return true
end

-- The TODA waiting shed (anchor: its floor slab) or the jeepney stop (anchor: its back panel).
function HighwayKit.convertShed(m: Model): boolean
	if m:GetAttribute("Mesh") then
		return false
	end
	local cf: CFrame? = nil
	local name = ""
	for _, p in m:GetChildren() do
		if p:IsA("Part") and near(p.Size.X, 27) and near(p.Size.Y, 0.3) and near(p.Size.Z, 9) then
			cf, name = p.CFrame * CFrame.new(0, -0.3, -0.3), "WaitingShed27"
		elseif p:IsA("Part") and p.Name == "BackPanel" then
			cf, name = p.CFrame * CFrame.new(0, -5, -3.4), "JeepneyShed25"
		end
	end
	if not cf then
		return false
	end
	for _, p in m:GetChildren() do
		if isPole(p) then
			convertPole(p :: BasePart)
		end
	end
	strip(m)
	HighwayKit.place(m, name, cf)
	if name == "JeepneyShed25" then
		HighwayKit.place(m, "JeepneyShed25_Glass", cf)
	end
	return true
end

function HighwayKit.convertToda(t: Instance): boolean
	local booth = t:FindFirstChild("DispatcherBooth")
	if booth then
		HighwayKit.convertBooth(booth :: Model)
	end
	local shed = t:FindFirstChild("WaitingShed")
	if shed then
		HighwayKit.convertShed(shed :: Model)
	end
	for _, d in t:GetChildren() do
		if isPole(d) then
			convertPole(d :: BasePart)
		elseif d:IsA("Model") and d.Name == "MenuBoard" then
			HighwayKit.convertSign(d)
		end
	end
	return true
end

-- Area A: the vehicle bay, the parking lot and the generator.
function HighwayKit.convertYard(a: Instance): { [string]: number }
	local n = { stops = 0 }
	local ok, ShopKit = pcall(require, script.Parent.ShopKit)
	local lot = a:FindFirstChild("BarangayParking")
	if lot and ok and ServerStorage:FindFirstChild("ShopKit") then
		(ShopKit :: any).convertLot(lot)
	end
	local bay = a:FindFirstChild("VehicleBay")
	if bay then
		for _, d in bay:GetChildren() do
			if d:IsA("BasePart") and d.Name == "WheelStop" and d.Transparency < 1 then
				if other("ShopKit", bay, "WheelStop", d.CFrame) then
					hide(d)
					n.stops += 1
				end
			elseif isPole(d) then
				convertPole(d :: BasePart)
			elseif d:IsA("Model") and d.Name == "Sign" then
				HighwayKit.convertSign(d)
			end
		end
	end
	local gen = a:FindFirstChild("Generator") :: BasePart?
	if gen and gen.Transparency < 1 then
		-- the part stays (invisible) so its GENERATOR label still shows on the mesh's side
		HighwayKit.place(a, "Generator", CFrame.new(gen.Position - V(0, gen.Size.Y / 2, 0)))
		hide(gen)
	end
	return n
end

function HighwayKit.convertOverpass(f: Instance): boolean
	local deck = f:FindFirstChild("Deck") :: BasePart?
	if not deck or f:GetAttribute("Mesh") then
		return false
	end
	if not (near(deck.Size.X, 98, 0.1) and near(deck.Size.Z, 12, 0.1)) then
		warn("HighwayKit: footbridge deck is", deck.Size, "- the mesh is built for 98 x 12")
		return false
	end
	local cf = CFrame.new(deck.Position.X, 0, deck.Position.Z)
	strip(f)
	HighwayKit.place(f, "Footbridge_Span", cf)
	for _, sx in { -43.5, 43.5 } do
		HighwayKit.place(f, "Footbridge_Stair", cf * CFrame.new(sx, 0, 6))
	end
	return true
end

function HighwayKit.convertHighway(): { [string]: any }
	local root = workspace.Map.Zones.Highway.Build
	local r: { [string]: any } = {}
	local fp = root:FindFirstChild("FoodPark")
	if fp then
		r.foodPark = HighwayKit.convertFoodPark(fp)
	end
	task.wait()
	local toda = root:FindFirstChild("TodaTerminal")
	if toda then
		r.toda = HighwayKit.convertToda(toda)
	end
	local ex = root:FindFirstChild("HighwayExtras")
	local js = ex and ex:FindFirstChild("JeepneyShed")
	if js then
		r.jeepney = HighwayKit.convertShed(js :: Model)
	end
	local a = root:FindFirstChild("AreaA")
	if a then
		r.yard = HighwayKit.convertYard(a)
	end
	return r
end

return HighwayKit
