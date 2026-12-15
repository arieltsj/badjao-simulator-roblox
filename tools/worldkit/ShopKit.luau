--!strict
-- Blender shop kit (tools/blender/assets/shop_kit.py, checklist #2) for the Commercial zone.
--   require(WorldKit.ShopKit).build()          -- (re)load the kit into ServerStorage.ShopKit
--   require(WorldKit.ShopKit).convertShop(m)   -- dress one Shops.build shop in place
--   require(WorldKit.ShopKit).convertZone()    -- every shop, JellyBig extras, parking and paseo poles
--
-- Shops are converted in place (not rebuilt): Shops.build is deterministic, so the footprint comes
-- from the SafeZone part, floors from the FloorSlab count, and each opening from its Glass / Door part.
-- Kept as parts: walls (recoloured plaster), floors, ceilings, the glass of windows and the Door
-- (Bukas Pinto fades it), sign Boards with their text, screens, mirrors, every gameplay part and
-- marker (ShopCounter body, VendorSpot, NPCIndoorSpot, GuardSpot, SafeZone, BoothSpot, stalls).
-- Colours follow the modern muted palette (see StreetKit.mute and the design-decisions memory).

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET_ID = 128101914120587
local ShopKit = {}

local V = Vector3.new

local function kit(): Instance?
	return ServerStorage:FindFirstChild("ShopKit")
end

function ShopKit.build(): Model
	local old = kit()
	if old then
		old:Destroy()
	end
	local k = Instance.new("Model")
	k.Name = "ShopKit"
	local turn = CFrame.Angles(0, math.pi, 0) -- the GLB arrives half a turn round (see StallKit)
	local holder = InsertService:LoadAsset(ASSET_ID)
	for _, d in holder:GetDescendants() do
		if d:IsA("MeshPart") then
			d.CFrame = turn * d.CFrame
			d.Anchored = true
			d.CanTouch = false
			d.CanCollide = false
			d.CanQuery = false
			d.Massless = true
			if d.Name:match("_Glass$") then
				for _, c in d:GetChildren() do
					c:Destroy()
				end
				d.TextureID = ""
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.fromRGB(190, 220, 230)
				d.Transparency = 0.6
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

function ShopKit.ready(): boolean
	return kit() ~= nil
end

local function fmt(v: number): string
	local s = string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
	return s
end

function ShopKit.place(parent: Instance, name: string, cf: CFrame, tint: Color3?, scale: Vector3?): MeshPart?
	local k = kit()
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
	if tint then
		local sa = c:FindFirstChildWhichIsA("SurfaceAppearance")
		if sa then
			sa.Color = tint
		end
	end
	c.Parent = parent
	return c
end

local function near(a: number, b: number, tol: number?): boolean
	return math.abs(a - b) <= (tol or 0.06)
end

local function sized(p: BasePart, x: number, y: number, z: number, tol: number?): boolean
	return near(p.Size.X, x, tol) and near(p.Size.Y, y, tol) and near(p.Size.Z, z, tol)
end

local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

------------------------------------------------------------------ palette

local GRAPHITE = Color3.fromRGB(60, 63, 68)
local BRAND_RED = Color3.fromRGB(170, 50, 44)
local BRAND_GOLD = Color3.fromRGB(214, 166, 66)

-- Wall plaster: a family of warm light neutrals and soft muted tints.
function ShopKit.muteWall(c: Color3): Color3
	local h, s, v = c:ToHSV()
	if s < 0.12 then
		if v > 0.8 then
			return Color3.fromRGB(236, 232, 224)
		elseif v > 0.5 then
			return Color3.fromRGB(190, 184, 174)
		end
		return c:Lerp(Color3.fromRGB(70, 73, 78), 0.5)
	end
	if h < 0.08 or h >= 0.92 then
		return Color3.fromRGB(212, 176, 156) -- clay
	elseif h < 0.12 then
		return if v < 0.65 then Color3.fromRGB(150, 120, 96) else Color3.fromRGB(226, 208, 174)
	elseif h < 0.18 then
		return Color3.fromRGB(228, 212, 176) -- sand
	elseif h < 0.5 then
		return Color3.fromRGB(186, 198, 180) -- sage
	elseif h < 0.72 then
		return Color3.fromRGB(180, 194, 204) -- dusty blue
	end
	return Color3.fromRGB(192, 180, 190) -- mauve
end

-- Sign boards: deep, muted brand colours that keep each shop recognisable.
function ShopKit.muteSign(c: Color3): Color3
	local h, s, v = c:ToHSV()
	if s < 0.15 or v < 0.2 then
		return Color3.fromRGB(34, 36, 40)
	end
	if v < 0.35 then
		return Color3.fromRGB(62, 48, 40) -- espresso
	end
	if h < 0.05 or h >= 0.95 then
		return Color3.fromRGB(146, 58, 48)
	elseif h < 0.11 then
		return Color3.fromRGB(168, 92, 54)
	elseif h < 0.18 then
		return Color3.fromRGB(176, 136, 58)
	elseif h < 0.45 then
		return Color3.fromRGB(52, 96, 74)
	elseif h < 0.53 then
		return Color3.fromRGB(44, 100, 112)
	elseif h < 0.7 then
		return Color3.fromRGB(38, 62, 100)
	elseif h < 0.83 then
		return Color3.fromRGB(86, 70, 118)
	end
	return Color3.fromRGB(138, 64, 82)
end

-- Sign text: light text stays light; neon or saturated text is softened.
local function softText(c: Color3): Color3
	local h, s, v = c:ToHSV()
	if s < 0.2 then
		return if v > 0.6 then Color3.fromRGB(246, 242, 234) else c
	end
	return Color3.fromHSV(h, math.min(s, 0.45), math.max(v, 0.88))
end

local function awningTint(c: Color3): Color3
	local h, s, v = c:ToHSV()
	if s < 0.15 then
		return Color3.fromRGB(222, 212, 192)
	end
	if h < 0.06 or h >= 0.93 then
		return Color3.fromRGB(168, 96, 74)
	elseif h < 0.18 then
		return Color3.fromRGB(196, 158, 86)
	elseif h < 0.48 then
		return Color3.fromRGB(118, 140, 112)
	elseif h < 0.55 then
		return Color3.fromRGB(70, 116, 118)
	elseif h < 0.75 then
		return Color3.fromRGB(96, 120, 146)
	end
	return Color3.fromRGB(150, 104, 116)
end

------------------------------------------------------------------ pieces

local KEEP_NAMES = {
	Wall = true, Floor = true, Floor2 = true, FloorSlab = true, Ceiling = true, Door = true, SafeZone = true,
	VendorSpot = true, NPCIndoorSpot = true, GuardSpot = true, CeilingLight = true, Bench = true,
}

-- Clears the part-built frame, sill, mullions and grille around an opening (in its own frame `at`,
-- bottom centre on the wall's centre plane, -Z outward).
local function clearOpening(m: Instance, at: CFrame, w: number, h: number, keep: BasePart)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d ~= keep and not d:IsA("MeshPart") and not KEEP_NAMES[d.Name]
			and d.Transparency < 1 and #d:GetTags() == 0 and d.Material ~= Enum.Material.Fabric then
			local p = at:PointToObjectSpace(d.Position)
			if math.abs(p.X) < w / 2 + 1.0 and p.Y > -0.9 and p.Y < h + 1.0 and math.abs(p.Z) < 1.1
				and math.max(d.Size.X, d.Size.Z) <= w + 1.4 then
				d:Destroy()
			end
		end
	end
end

local function hasGrille(m: Instance, at: CFrame, w: number, h: number): boolean
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Metal and (near(d.Size.X, 0.14) or near(d.Size.Y, 0.14)) then
			local p = at:PointToObjectSpace(d.Position)
			if math.abs(p.X) < w / 2 + 0.2 and p.Y > -0.2 and p.Y < h + 0.2 and math.abs(p.Z) < 1 then
				return true
			end
		end
	end
	return false
end

local function styleGlass(g: BasePart, h: number)
	g.Material = Enum.Material.SmoothPlastic
	g.Color = if h < 5 then Color3.fromRGB(168, 196, 206) else Color3.fromRGB(150, 188, 204)
	g.Transparency = 0.5
	g.Reflectance = 0.08
	g.CastShadow = false
end

local function convertOpenings(m: Model, trim: Color3)
	local glasses, doors = {}, {}
	for _, d in m:GetChildren() do
		if d:IsA("Part") and d.Name == "Glass" and near(d.Size.Z, 0.15) then
			table.insert(glasses, d)
		elseif d:IsA("Part") and d.Name == "Door" then
			table.insert(doors, d)
		end
	end
	for _, g in glasses do
		local w, h = g.Size.X, g.Size.Y
		local at = g.CFrame * CFrame.new(0, -h / 2, 0)
		local grille = hasGrille(m, at, w, h)
		clearOpening(m, at, w, h, g)
		styleGlass(g, h)
		local size = `{fmt(w)}x{fmt(h)}`
		if near(h, 5.6) then
			ShopKit.place(m, `SF_{size}_Frame`, at)
			ShopKit.place(m, `SF_{size}_Surround`, at, trim)
		else
			ShopKit.place(m, `Win2_{size}_Frame`, at)
			ShopKit.place(m, `Win2_{size}_Surround`, at, trim)
			if grille then
				ShopKit.place(m, `Win2_{size}_Grille`, at)
			end
		end
	end
	for _, door in doors do
		local at = door.CFrame * CFrame.new(0, -4.4, 0)
		clearOpening(m, at, 5, 8, door)
		door.Color = Color3.fromRGB(176, 204, 214)
		door.Reflectance = 0.08
		ShopKit.place(m, "SDoor_5x8_Frame", at)
		ShopKit.place(m, "SDoor_5x8_Surround", at, trim)
	end
end

local function retext(board: BasePart, modernFont: boolean)
	local gui = board:FindFirstChildWhichIsA("SurfaceGui")
	if not gui then
		return
	end
	for i, l in gui:GetChildren() do
		if l:IsA("TextLabel") then
			l.TextColor3 = softText(l.TextColor3)
			l.TextStrokeTransparency = 1
			if modernFont then
				local main = l.Position.Y.Scale < 0.1
				l.FontFace = Font.fromEnum(if main then Enum.Font.GothamBlack else Enum.Font.GothamMedium)
			end
		end
	end
end

function ShopKit.convertSign(s: Model, modernFont: boolean, bg: Color3?): boolean
	local board = s:FindFirstChild("Board") :: BasePart?
	if not board or s:GetAttribute("Mesh") then
		return false
	end
	local name = `SignBox_{fmt(board.Size.X)}x{fmt(board.Size.Y)}`
	local placed = ShopKit.place(s, name, board.CFrame)
	if placed then
		for _, d in s:GetChildren() do
			if d:IsA("BasePart") and d ~= board and not d:IsA("MeshPart") then
				d:Destroy()
			end
		end
	end
	board.Color = bg or ShopKit.muteSign(board.Color)
	retext(board, modernFont)
	s:SetAttribute("Mesh", true)
	return placed ~= nil
end

local function convertAwning(a: Model): boolean
	local stripes = {}
	for _, p in a:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Stripe" then
			table.insert(stripes, p)
		end
	end
	if #stripes == 0 then
		return false
	end
	local depth, drop = 2.6, 1.6
	local ang = math.atan2(drop, depth)
	local sum = Vector3.zero
	for _, p in stripes do
		sum += p.Position
	end
	local mid = sum / #stripes
	local rot = stripes[1].CFrame.Rotation * CFrame.Angles(-ang, 0, 0)
	local cf = CFrame.new(mid) * rot * CFrame.new(0, drop / 2, depth / 2)
	local w = math.round(#stripes * stripes[1].Size.X * 10) / 10
	local tint = awningTint(stripes[1].Color)
	local parent = a.Parent :: Instance
	local ok = ShopKit.place(parent, `ShopAwning_{fmt(w)}`, cf, tint)
	if not ok then
		return false
	end
	ShopKit.place(parent, `ShopAwning_{fmt(w)}_Frame`, cf)
	a:Destroy()
	return true
end

local function convertCounter(c: Model): boolean
	local body = c:FindFirstChild("Counter") :: BasePart?
	if not body then
		return false
	end
	local ok = ShopKit.place(c, `ShopCounter_{fmt(body.Size.X)}`, body.CFrame * CFrame.new(0, -1.7, 0))
	if not ok then
		return false
	end
	for _, p in c:GetChildren() do
		if p:IsA("BasePart") and p ~= body and not p:IsA("MeshPart") then
			p:Destroy()
		end
	end
	hide(body)
	return true
end

local function convertShelf(s: Model): boolean
	local panel, two = nil, false
	for _, p in s:GetChildren() do
		if p:IsA("BasePart") and near(p.Size.Y, 6, 0.01) and near(p.Size.Z, 0.3, 0.01) then
			panel = p
		elseif p:IsA("BasePart") and near(p.Size.Z, 2.4, 0.01) then
			two = true
		end
	end
	if not panel then
		return false
	end
	local name = (if two then "ShopGondola_" else "ShopShelf_") .. fmt(panel.Size.X)
	local mesh = ShopKit.place(s.Parent :: Instance, name, panel.CFrame * CFrame.new(0, -3, 0))
	if not mesh then
		return false
	end
	mesh.Name = "Shelf"
	for _, t in s:GetTags() do
		mesh:AddTag(t)
	end
	for k, v in s:GetAttributes() do
		mesh:SetAttribute(k, v)
	end
	s:Destroy()
	return true
end

local function convertFrameBoard(m: Model, name: string): boolean
	local board = m:FindFirstChild("Board") :: BasePart?
	if not board then
		return false
	end
	if not ShopKit.place(m, name, board.CFrame) then
		return false
	end
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d ~= board and not d:IsA("MeshPart") then
			d:Destroy()
		end
	end
	return true
end

------------------------------------------------------------------ the Barangay kit's shared pieces

local function bk(parent: Instance, name: string, cf: CFrame): MeshPart?
	local k = ServerStorage:FindFirstChild("BarangayKit")
	local src = k and k:FindFirstChild(name) :: MeshPart?
	if not src then
		return nil
	end
	local c = src:Clone()
	c.CFrame = cf * src.CFrame
	c.Parent = parent
	return c
end

local function convertSharedProps(m: Model, rng: Random)
	for _, d in m:GetChildren() do
		if d:IsA("Model") and d.Name == "PottedPlant" then
			local pot: BasePart? = nil
			for _, p in d:GetChildren() do
				if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
					pot = p
				end
			end
			if pot then
				local pos = pot.Position
				local kind = if rng:NextNumber() < 0.5 then "PlantSnake" else "PlantRubber"
				if bk(m, kind, CFrame.new(V(pos.X, pot.Position.Y - 0.7, pos.Z)) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)) then
					d:Destroy()
				end
			end
		elseif d:IsA("Model") and d.Name == "AirCon" then
			local body: BasePart? = nil
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") and sized(p, 2.4, 1.6, 1.4) then
					body = p
				end
			end
			if body and bk(m, "ACOutdoor", body.CFrame) then
				d:Destroy()
			end
		elseif d:IsA("Model") and d.Name == "CeilingFan" and not d:GetAttribute("Mesh") then
			local rod: BasePart? = nil
			for _, p in d:GetChildren() do
				if p:IsA("BasePart") and near(math.max(p.Size.X, p.Size.Y, p.Size.Z), 1.2) then
					rod = p
				end
			end
			if rod then
				local top = CFrame.new(rod.Position + V(0, 0.6 + 0.3, 0))
				if bk(m, "CeilingFan", top) then
					local blades = bk(m, "FanBlades", top)
					if blades then
						blades:SetAttribute("Axis", top.Position)
						blades:AddTag("CeilingFanBlades")
					end
					d:Destroy()
				end
			end
		elseif d:IsA("BasePart") and d.Name == "CeilingLight" and not d:GetAttribute("Mesh") then
			d.Size = V(3.1, 0.14, 0.22)
			bk(m, "LightFixture", CFrame.new(d.Position + V(0, 0.1, 0)) * d.CFrame.Rotation)
			d:SetAttribute("Mesh", true)
		end
	end
end

------------------------------------------------------------------ interiors (by part signature)

local function convertInteriors(m: Model)
	local parts = {}
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and not d:IsA("MeshPart") then
			table.insert(parts, d)
		end
	end
	local function nearby(p: BasePart, r: number, test: (BasePart) -> boolean): { BasePart }
		local out = {}
		for _, q in parts do
			if q ~= p and q.Parent and (q.Position - p.Position).Magnitude <= r and test(q) then
				table.insert(out, q)
			end
		end
		return out
	end
	local cans = {}
	for _, p in parts do
		if not p.Parent then
			continue
		end
		local s = p.Size
		if p.Name == "Bench" and near(s.Y, 0.4) and near(s.Z, 1.6) then
			ShopKit.place(m, "WaitBench_10", p.CFrame, nil, V(s.X / 10, 1, 1))
			hide(p)
			for _, q in nearby(p, 1.5, function(q) return q.Material == Enum.Material.Metal and near(q.Size.Y, 1.2) end) do
				hide(q)
			end
		elseif p.Material == Enum.Material.Metal and sized(p, 3, 0.35, 0.35) then
			ShopKit.place(m, "Stanchion", CFrame.new(p.Position))
			p:Destroy()
		elseif p.Material == Enum.Material.Metal and sized(p, 8.2, 0.25, 0.25) then
			local axis = p.CFrame.RightVector
			ShopKit.place(m, "ClothesRack_8.2", CFrame.lookAt(p.Position, p.Position + axis))
			for _, q in nearby(p, 6.5, function(q) return sized(q, 0.3, 5, 0.3) or sized(q, 2.2, 2.4, 0.3) end) do
				q:Destroy()
			end
			p:Destroy()
		elseif sized(p, 2.4, 3, 2.4) then
			local disc = nearby(p, 2, function(q) return sized(q, 0.1, 1.6, 1.6) end)[1]
			local dir = if disc then (disc.Position - p.Position) * V(1, 0, 1) else V(0, 0, -1)
			ShopKit.place(m, "Washer", CFrame.lookAt(p.Position, p.Position + dir))
			if disc then
				disc:Destroy()
			end
			p:Destroy()
		elseif p.Material == Enum.Material.WoodPlanks and sized(p, 3, 0.3, 6) then
			ShopKit.place(m, "FoldTable", p.CFrame)
			p:Destroy()
		elseif p.Material == Enum.Material.Neon and sized(p, 1.8, 1.2, 0.05) then
			p.Color = Color3.fromRGB(150, 186, 200) -- calmer screen glow
		elseif p.Material == Enum.Material.Wood and sized(p, 3, 0.25, 1.6) then
			ShopKit.place(m, "PCDesk", p.CFrame)
			for _, q in nearby(p, 1.6, function(q) return sized(q, 2, 1.4, 0.2) end) do
				q:Destroy()
			end
			p:Destroy()
		elseif p.Material == Enum.Material.Wood and sized(p, 6, 0.3, 2.4) then
			ShopKit.place(m, "RepairBench", p.CFrame)
			for _, q in nearby(p, 3.5, function(q) return sized(q, 0.5, 0.15, 0.9) end) do
				q:Destroy()
			end
			p:Destroy()
		elseif p.Material == Enum.Material.Glass and sized(p, 0.15, 3.2, 2.6) then
			ShopKit.place(m, "BarberStation", p.CFrame)
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Color3.fromRGB(196, 212, 222)
			p.Reflectance = 0.35
			for _, q in nearby(p, 2.6, function(q) return sized(q, 0.8, 0.2, 2.6) end) do
				q:Destroy()
			end
		elseif p.Material == Enum.Material.WoodPlanks and sized(p, 8.7, 3, 2) then
			ShopKit.place(m, "BakeryCase", p.CFrame)
			ShopKit.place(m, "BakeryCase_Glass", p.CFrame)
			for _, q in nearby(p, 5, function(q) return sized(q, 8.7, 1.2, 2) or sized(q, 0.9, 0.9, 0.9) end) do
				q:Destroy()
			end
			p:Destroy()
		elseif near(s.Y, 1) and near(s.Z, 1) and s.X > 1.1 and s.X < 1.25 then
			table.insert(cans, p)
		elseif near(s.Y, 3.2) and near(s.Z, 0.15) and p.Transparency > 0.3 then
			-- teller partition glass
			ShopKit.place(m, `TellerFrame_{fmt(s.X)}`, p.CFrame)
			p.Color = Color3.fromRGB(176, 204, 214)
			p.Material = Enum.Material.SmoothPlastic
		elseif p.Material == Enum.Material.Fabric and sized(p, 4, 0.1, 2.2) then
			ShopKit.place(m, "Doormat", p.CFrame)
			p:Destroy()
		end
	end
	if #cans >= 2 then
		table.sort(cans, function(a, b)
			return a.Size.X > b.Size.X -- built tallest first (1.2 - i * 0.01)
		end)
		local first, last = cans[1].Position, cans[#cans].Position
		local dir = (last - first) * V(1, 0, 1)
		ShopKit.place(m, "PaintCans", CFrame.lookAt(first, first - dir))
		for _, c in cans do
			c:Destroy()
		end
	end
	for _, d in m:GetChildren() do
		if d:IsA("Model") and d.Name == "OpenSign" then
			convertFrameBoard(d, "OpenSignBox")
		elseif d:IsA("Model") and d.Name == "MenuBoard" then
			convertFrameBoard(d, "MenuFrame_10x3.6")
		end
	end
end

------------------------------------------------------------------ JellyBig

local function convertJelly(mascot: Model): boolean
	local pedestal: BasePart?, body: BasePart?, badge: BasePart?
	for _, p in mascot:GetDescendants() do
		if p:IsA("BasePart") then
			if p.CanCollide and p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
				pedestal = p
			elseif p.Name == "Body" then
				body = p
			elseif p:FindFirstChildWhichIsA("SurfaceGui") and p.Size.Z < 0.2 and not p:FindFirstAncestor("Sign") then
				badge = p
			end
		end
	end
	if not (pedestal and body) then
		return false
	end
	local s = math.max(pedestal.Size.Y, pedestal.Size.Z) / 6
	local base = pedestal.Position - V(0, 0.8, 0)
	local facing = if badge then (badge.Position - body.Position) * V(1, 0, 1) else V(0, 0, -1)
	local cf = CFrame.lookAt(base, base + facing)
	ShopKit.place(mascot, "Jelly_Pedestal", cf, nil, V(s, 1, s))
	ShopKit.place(mascot, "Jelly", cf * CFrame.new(0, 1.6, 0), nil, Vector3.one * s)
	for _, p in mascot:GetChildren() do
		if p:IsA("BasePart") and not p:IsA("MeshPart") then
			if p == pedestal then
				hide(p)
			else
				p:Destroy()
			end
		elseif p:IsA("Model") and p.Name == "Sign" then
			local board = p:FindFirstChild("Board") :: BasePart?
			if board then
				board.Color = BRAND_RED
				retext(board, false)
			end
		end
	end
	return true
end

local function convertJellyBig(m: Model)
	for _, p in m:GetChildren() do
		if p:IsA("Part") and p.Name == "SignFrame" then
			ShopKit.place(m, "RoofSignFrame_32", p.CFrame)
			p:Destroy()
		elseif p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and sized(p, 0.6, 8, 8) then
			ShopKit.place(m, "JellyMedallion", p.CFrame * CFrame.Angles(0, math.rad(-90), 0))
			for _, q in m:GetChildren() do
				if q:IsA("BasePart") and q ~= p and not q:IsA("MeshPart") and (q.Position - p.Position).Magnitude < 4.2
					and (sized(q, 0.7, 6.6, 6.6) or sized(q, 1.6, 2, 0.6) or sized(q, 0.7, 1, 0.4) or sized(q, 3, 0.4, 0.3)) then
					q:Destroy()
				end
			end
			p:Destroy()
		end
	end
	local mascot = m:FindFirstChild("JellyMascot") :: Model?
	if mascot then
		convertJelly(mascot)
	end
end

------------------------------------------------------------------ shop

-- JellyBig keeps its brand pair: gold text on the red roof sign, red text on the gold band.
function ShopKit.jellyText(board: BasePart, onRed: boolean)
	local gui = board:FindFirstChildWhichIsA("SurfaceGui")
	if not gui then
		return
	end
	for _, l in gui:GetChildren() do
		if l:IsA("TextLabel") then
			l.TextColor3 = if onRed then Color3.fromRGB(240, 204, 112) else BRAND_RED
			l.TextStrokeTransparency = 1
		end
	end
end

function ShopKit.convertShop(m: Model, rng: Random?): boolean
	if m:GetAttribute("MeshShop") then
		return false
	end
	local safe = m:FindFirstChild("SafeZone") :: BasePart?
	if not safe then
		return false
	end
	rng = rng or Random.new(m.Name:len() * 977)
	local H = safe.Size.Y + 1
	local W = math.round(safe.Size.X + 1.6)
	local D = math.round(safe.Size.Z + 1.6)
	local floors = 1
	local wallColor: Color3? = nil
	for _, d in m:GetChildren() do
		if d.Name == "FloorSlab" then
			floors += 1
		elseif d.Name == "Wall" and d:IsA("BasePart") and not wallColor then
			wallColor = d.Color
		end
	end
	local cf = safe.CFrame * CFrame.new(0, -H / 2, 0)
	local jelly = m.Name == "JellyBig"
	local wall = if jelly then BRAND_RED else ShopKit.muteWall(wallColor or Color3.new(1, 1, 1))
	local trim = if jelly then BRAND_GOLD else GRAPHITE
	local prefix = `Shop_{W}x{D}x{floors}`
	if not (kit() :: Instance):FindFirstChild(prefix .. "_Trim") then
		warn("ShopKit: no shell for", m.Name, prefix)
		return false
	end

	-- shell
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "Pilaster" or d.Name == "Band" or d.Name == "Plinth" or d.Name == "Parapet") then
			d:Destroy()
		elseif d:IsA("BasePart") and d.Name == "Wall" then
			d.Color = wall
			d.Material = Enum.Material.Plaster
			d.MaterialVariant = ""
		elseif d:IsA("BasePart") and (d.Name == "Floor" or d.Name == "Floor2") then
			d.Material = Enum.Material.CeramicTiles
			d.MaterialVariant = ""
			d.Color = Color3.fromRGB(222, 216, 204)
		elseif d:IsA("BasePart") and d.Name == "FloorSlab" then
			d.Color = Color3.fromRGB(150, 146, 140)
		elseif d:IsA("BasePart") and d.Name == "Ceiling" then
			d.Color = Color3.fromRGB(226, 222, 214)
		end
	end
	ShopKit.place(m, prefix .. "_Parapet", cf, wall)
	ShopKit.place(m, prefix .. "_Trim", cf, trim)
	ShopKit.place(m, prefix .. "_Base", cf)

	convertOpenings(m, trim)
	for _, d in m:GetChildren() do
		if d:IsA("Model") then
			if d.Name == "Sign" then
				local board = d:FindFirstChild("Board") :: BasePart?
				local big = board and board.Size.Y > 4
				ShopKit.convertSign(d, not jelly, if jelly then (if big then BRAND_RED else BRAND_GOLD) else nil)
				if jelly and board then
					ShopKit.jellyText(board, big == true)
				end
			elseif d.Name == "Awning" then
				convertAwning(d)
			elseif d.Name == "Counter" then
				convertCounter(d)
			elseif d.Name == "Shelf" then
				convertShelf(d)
			elseif d.Name == "Chair" and m.Name == "Barberya" then
				local seat = d:FindFirstChild("ChairSeat") :: BasePart?
				if seat then
					for _, p in d:GetChildren() do
						if p:IsA("MeshPart") then
							p:Destroy()
						end
					end
					ShopKit.place(d, "BarberChair", seat.CFrame * CFrame.new(0, -1.6, 0))
				end
			end
		end
	end
	convertSharedProps(m, rng :: Random)
	convertInteriors(m)
	if jelly then
		convertJellyBig(m)
	end
	m:SetAttribute("MeshShop", true)
	return true
end

------------------------------------------------------------------ parking and paseo

function ShopKit.convertBooth(b: Model): boolean
	if b:GetAttribute("Mesh") then
		return false
	end
	local pad: BasePart? = nil
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") and sized(p, 4.4, 0.4, 4.4) then
			pad = p
		end
	end
	if not pad then
		return false
	end
	local cf = pad.CFrame * CFrame.new(0, -0.2, 0)
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "BoothSpot" and not p:IsA("MeshPart") then
			if p.Transparency > 0.3 then
				p:Destroy() -- glass
			else
				hide(p)
			end
		end
	end
	ShopKit.place(b, "ParkingBooth", cf)
	ShopKit.place(b, "ParkingBooth_Glass", cf)
	b:SetAttribute("Mesh", true)
	return true
end

function ShopKit.convertLot(lot: Model)
	for _, d in lot:GetChildren() do
		if d:IsA("BasePart") and d.Name == "WheelStop" and d.Transparency < 1 then
			ShopKit.place(lot, "WheelStop", d.CFrame)
			hide(d)
		elseif d:IsA("Model") and d.Name == "AttendantBooth" then
			ShopKit.convertBooth(d)
		elseif d:IsA("Model") and d.Name == "Sign" then
			local board = d:FindFirstChild("Board") :: BasePart?
			if board and near(board.Size.X, 4.5) then
				ShopKit.convertSign(d, true, Color3.fromRGB(38, 62, 100))
			end
		elseif d:IsA("Part") and d.Name == "Part" and d.Shape == Enum.PartType.Cylinder and near(math.max(d.Size.X, d.Size.Y, d.Size.Z), 6.8, 0.1) then
			ShopKit.place(lot, "SignPost", CFrame.new(d.Position - V(0, 3.4, 0)))
			hide(d)
		end
	end
end

function ShopKit.convertZone(): { [string]: number }
	local root = workspace.Map.Zones.Commercial.Build
	local n: { [string]: number } = { shops = 0 }
	local rng = Random.new(2121)
	for _, row in { root.RowA, root.RowB } do
		for _, m in row:GetChildren() do
			if m:IsA("Model") and ShopKit.convertShop(m, rng) then
				n.shops += 1
			end
			task.wait()
		end
	end
	for _, name in { "ShoppersParking", "VIPParking" } do
		local lot = root:FindFirstChild(name)
		if lot then
			ShopKit.convertLot(lot :: Model)
		end
	end
	n.poles = 0
	for _, d in root.Decor:GetChildren() do
		if d:IsA("BasePart") and d.Name == "LightPole" and d.Transparency < 1 then
			ShopKit.place(root.Decor, "LightPole_10", CFrame.new(d.Position - V(0, 5, 0)))
			hide(d)
			n.poles += 1
		elseif d:IsA("Model") and d.Name == "JellyMascot" then
			convertJelly(d)
		end
	end
	return n
end

return ShopKit
