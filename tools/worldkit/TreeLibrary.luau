--!strict
-- Builds ServerStorage.TreeModels from the uploaded Blender trees (TreeAssets) and swaps them into the map.
--   require(WorldKit.TreeLibrary).build()      -- (re)load the 21 models, repaired
--   require(WorldKit.TreeLibrary).replaceMap() -- swap every part-built Tree/Palm in workspace.Map for a mesh tree
--
-- Each library model ("acacia_A" ...) has its pivot at the trunk base on the ground (the Blender origin) and holds:
--   Trunk      MeshPart, no collision (its box covers the limbs); bark SurfaceAppearance
--   Canopy1..n MeshParts, leaf cards with an alpha-cutout SurfaceAppearance; no collision/query/touch
--   Coconuts   (coconut palms only)
--   Collider   invisible cylinder round the trunk base, the only solid part
-- Attributes: Species, Variant, Height, Width. Tag "MeshTree" (client wind sway uses it).

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Assets = require(script.Parent.TreeAssets)

local TreeLibrary = {}

local VARIANTS = { "A", "B", "C" }
local COLLIDER = { -- trunk-base diameter, collider height
	acacia = { 2.4, 8 },
	talisay = { 1.8, 8 },
	narra = { 3.0, 8 },
	firetree = { 2.4, 8 },
	banaba = { 1.6, 8 },
	coconut = { 1.8, 10 },
	royal = { 2.2, 10 },
}

-- Plain-colour materials the importer leaves grey (sRGB of the GLB baseColorFactor; split parts get a "2").
local PLAIN = {
	coconut = { Coconuts = Color3.fromRGB(96, 122, 44), Coconuts2 = Color3.fromRGB(122, 86, 48) },
	royal = { Trunk2 = Color3.fromRGB(86, 124, 54) }, -- glossy crownshaft
}

local function suffix(name: string): string
	-- "AcaciaB_Canopy3" -> "Canopy3", "CoconutA_Trunk" -> "Trunk"
	return name:match("_(.+)$") or name
end

local function load(id: number): Model
	local holder = InsertService:LoadAsset(id)
	local m = holder:GetChildren()[1] :: Model
	m.Parent = nil
	holder:Destroy()
	return m
end

local function repair(raw: Model, species: string, variant: string, shared: { [string]: Instance }?): Model
	local model = Instance.new("Model")
	model.Name = species .. "_" .. variant
	for _, d in raw:GetDescendants() do
		if d:IsA("MeshPart") then
			local key = suffix(d.Name)
			d.Name = key
			d.Anchored = true
			d.CanTouch = false
			d.CanCollide = false
			d.Massless = true
			local isCanopy = key:find("^Canopy") ~= nil
			local sa = d:FindFirstChildWhichIsA("SurfaceAppearance")
			if isCanopy then
				d.CanQuery = false
				-- Leaf cards shadowing each other flicker the whole canopy dark as the sway moves them
				-- (user report, 2026-12-15); trunks still cast shadows. Also cheaper on phones.
				d.CastShadow = false
				-- At Transparency 0 the alpha leaves render as opaque cutouts, and once the sway moves
				-- them their inner cards flicker dark/light frame to frame (measured on video: brightness
				-- jumps up to ~10 levels most frames; static trees are steady). 0.02 switches to the
				-- blended alpha path, which is steady while moving and no slower in tests (2026-12-15).
				d.Transparency = 0.02
				if not sa then
					sa = Instance.new("SurfaceAppearance")
					sa.ColorMap = d.TextureID
					sa.Parent = d
				end
				sa.AlphaMode = Enum.AlphaMode.Transparency
				d.TextureID = ""
			end
			-- Variants B/C reuse variant A's images, so a species costs one bark + one leaf texture.
			local donor = shared and shared[isCanopy and "Canopy" or key]
			if donor then
				if sa then
					sa:Destroy()
				end
				donor:Clone().Parent = d
				d.TextureID = ""
			end
			local plain = PLAIN[species] and PLAIN[species][key]
			if plain then
				d.Color = plain
				d.Material = if key == "Trunk2" then Enum.Material.SmoothPlastic else Enum.Material.Plastic
			end
			d.Parent = model
		end
	end
	raw:Destroy()

	local cf, size = model:GetBoundingBox()
	local spec = COLLIDER[species]
	local collider = Instance.new("Part")
	collider.Name = "Collider"
	collider.Shape = Enum.PartType.Cylinder
	collider.Size = Vector3.new(spec[2], spec[1], spec[1])
	collider.CFrame = CFrame.new(0, spec[2] / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
	collider.Anchored = true
	collider.Transparency = 1
	collider.CanTouch = false
	collider.CastShadow = false
	collider.Parent = model
	-- No PrimaryPart: the collider is turned (cylinder axis is X), so it would tip the pivot over.
	model.WorldPivot = CFrame.new()

	model:SetAttribute("Species", species)
	model:SetAttribute("Variant", variant)
	model:SetAttribute("Height", math.floor((cf.Position.Y + size.Y / 2) * 10) / 10)
	model:SetAttribute("Width", math.floor(math.max(size.X, size.Z) * 10) / 10)
	CollectionService:AddTag(model, "MeshTree")
	return model
end

function TreeLibrary.build(): Folder
	local old = ServerStorage:FindFirstChild("TreeModels")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "TreeModels"
	for species, ids in Assets do
		local shared: { [string]: Instance } = {}
		for i, id in ids do
			local model = repair(load(id), species, VARIANTS[i], i > 1 and shared or nil)
			if i == 1 then
				for _, p in model:GetChildren() do
					local sa = p:FindFirstChildWhichIsA("SurfaceAppearance")
					if sa then
						local key = p.Name:find("^Canopy") and "Canopy" or p.Name
						shared[key] = shared[key] or sa
					end
				end
			end
			model.Parent = folder
		end
		task.wait()
	end
	folder.Parent = ServerStorage
	return folder
end

-- Which species goes where (first match on the old tree's path wins). Weighted picks.
local RULES: { { path: string, kind: string?, pick: { [string]: number } } } = {
	{ path = "TreeHub", pick = { narra = 1 } },
	{ path = "Business", kind = "Palm", pick = { royal = 1 } },
	{ path = "Palm", kind = "Palm", pick = { coconut = 1 } },
	{ path = "Slums", pick = { talisay = 1 } },
	{ path = "FoodPark", pick = { talisay = 1 } },
	{ path = "TodaTerminal", pick = { talisay = 1 } },
	{ path = "TreePlanter", pick = { banaba = 1 } },
	{ path = "GardenBed", pick = { banaba = 1 } },
	{ path = "Business", pick = { banaba = 2, narra = 1 } },
	{ path = "Commercial", pick = { banaba = 1 } },
	{ path = "AreaA", pick = { banaba = 1 } },
	{ path = "Plaza", pick = { acacia = 4, narra = 3, firetree = 3 } },
	{ path = "", pick = { banaba = 1, narra = 1 } },
}

local function pickSpecies(path: string, kind: string, rng: Random): string
	for _, rule in RULES do
		if path:find(rule.path, 1, true) and (rule.kind == nil or rule.kind == kind) then
			local total = 0
			for _, w in rule.pick do
				total += w
			end
			local roll = rng:NextNumber() * total
			local names = {}
			for name in rule.pick do
				table.insert(names, name)
			end
			table.sort(names)
			for _, name in names do
				roll -= rule.pick[name]
				if roll <= 0 then
					return name
				end
			end
			return names[#names]
		end
	end
	return "banaba"
end

local function trunkBase(old: Model): Vector3
	local trunk = old:FindFirstChild("Trunk", true) :: BasePart?
	local cf, size = old:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	if trunk then
		return Vector3.new(trunk.Position.X, bottom, trunk.Position.Z)
	end
	return Vector3.new(cf.Position.X, bottom, cf.Position.Z)
end

-- Crown volume at a scale, for the clearance test. Palms only have a crown at the top.
local function crownBox(base: Vector3, h: number, w: number, s: number, palm: boolean): (CFrame, Vector3)
	if palm then
		return CFrame.new(base + Vector3.new(0, h * s * 0.85, 0)), Vector3.new(w * s * 0.6, h * s * 0.28, w * s * 0.6)
	end
	return CFrame.new(base + Vector3.new(0, h * s * 0.62, 0)), Vector3.new(w * s * 0.72, h * s * 0.5, w * s * 0.72)
end

-- Swap every part-built Tree/Palm under workspace.Map for a mesh tree. Old trees go to ServerStorage.OldMap.PartTrees.
function TreeLibrary.replaceMap(): { [string]: any }
	local lib = ServerStorage:FindFirstChild("TreeModels") or TreeLibrary.build()
	local oldMap = ServerStorage:FindFirstChild("OldMap") or Instance.new("Folder")
	oldMap.Name = "OldMap"
	oldMap.Parent = ServerStorage
	local parked = oldMap:FindFirstChild("PartTrees") or Instance.new("Folder")
	parked.Name = "PartTrees"
	parked.Parent = oldMap

	local olds: { Model } = {}
	for _, d in workspace.Map:GetDescendants() do
		if d:IsA("Model") and (d.Name == "Tree" or d.Name == "Palm") and not CollectionService:HasTag(d, "MeshTree") then
			table.insert(olds, d)
		end
	end

	local exclude: { Instance } = { lib }
	for _, o in olds do
		table.insert(exclude, o)
	end
	for _, t in CollectionService:GetTagged("MeshTree") do
		table.insert(exclude, t)
	end
	local preview = workspace:FindFirstChild("TreePreview")
	if preview then
		table.insert(exclude, preview)
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude

	local function blocked(cf: CFrame, size: Vector3): boolean
		for _, p in workspace:GetPartBoundsInBox(cf, size, params) do
			if p.Transparency < 0.95 and p ~= workspace.Terrain then
				return true
			end
		end
		return false
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = exclude

	local stats = { replaced = 0, shrunk = 0, moved = 0, atMinimum = 0, species = {} :: { [string]: number } }
	for i, old in olds do
		local base = trunkBase(old)
		local rng = Random.new(math.floor(base.X * 73 + base.Z * 131))
		local path = old:GetFullName()
		local kind = old.Name
		local species = pickSpecies(path, kind, rng)
		local template = lib:FindFirstChild(species .. "_" .. VARIANTS[rng:NextInteger(1, 3)]) :: Model
		local h = template:GetAttribute("Height") :: number
		local w = template:GetAttribute("Width") :: number
		local palm = species == "coconut" or species == "royal"

		local _, oldSize = old:GetBoundingBox()
		local inPlanter = path:find("TreePlanter", 1, true) or path:find("GardenBed", 1, true)
		local s = math.clamp(oldSize.Y * (if palm then 1.5 else 1.35) / h, 0.5, 1.3)
		if inPlanter then
			s = math.min(s, 22 / w)
		end
		local minScale = if palm then 0.55 else 0.5
		local start = s
		-- Try the spot itself, then nudges of up to 8 studs (planter trees stay put), shrinking between rounds.
		local offsets = { Vector3.zero }
		if not inPlanter then
			for _, r in { 4, 8 } do
				for k = 0, 7 do
					local a = k * math.pi / 4
					table.insert(offsets, Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
				end
			end
		end
		local function grounded(p: Vector3): boolean
			local hit = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -8, 0), rayParams)
			return hit ~= nil and math.abs(hit.Position.Y - p.Y) < 0.75 and not blocked(CFrame.new(p + Vector3.new(0, 4, 0)), Vector3.new(2, 6, 2))
		end
		local spot: Vector3? = nil
		local isHub = path:find("TreeHub", 1, true) ~= nil
		if isHub then
			-- The Food Park centrepiece: full size; its string lights are meant to run into the crown.
			s, start, spot = 1, 1, base
		end
		while not isHub do
			for _, off in offsets do
				local p = base + off
				if not blocked(crownBox(p, h, w, s, palm)) and (off == Vector3.zero or grounded(p)) then
					spot = p
					break
				end
			end
			if spot or s <= minScale then
				break
			end
			s = math.max(s * 0.92, minScale)
		end
		if s < start - 0.01 then
			stats.shrunk += 1
		end
		if not spot then
			stats.atMinimum += 1
		elseif spot ~= base then
			stats.moved += 1
		end
		local at = spot or base

		local tree = template:Clone()
		tree.Name = kind
		tree:ScaleTo(s)
		tree:PivotTo(CFrame.new(at) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0))
		tree.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		tree:SetAttribute("Scale", math.floor(s * 100) / 100)
		local source = Instance.new("ObjectValue")
		source.Name = "ReplacedTree" -- the parked part-built tree; restoreMap() puts it back
		source.Value = old
		source.Parent = tree
		tree.Parent = old.Parent

		old:SetAttribute("OldPath", path)
		old.Parent = parked
		stats.replaced += 1
		stats.species[species] = (stats.species[species] or 0) + 1
		if i % 20 == 0 then
			task.wait()
		end
	end
	return stats
end

-- Undo replaceMap(): mesh trees out, parked part-built trees back where they were.
function TreeLibrary.restoreMap(): number
	local n = 0
	for _, tree in CollectionService:GetTagged("MeshTree") do
		if tree:IsDescendantOf(workspace.Map) then
			local source = tree:FindFirstChild("ReplacedTree") :: ObjectValue?
			local old = source and source.Value
			if old then
				old.Parent = tree.Parent
				n += 1
			end
			tree:Destroy()
		end
	end
	return n
end

return TreeLibrary
