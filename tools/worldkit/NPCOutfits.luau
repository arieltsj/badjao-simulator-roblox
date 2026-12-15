-- Builds the NPC look: classic blocky R15 Roblox bodies dressed in our own classic clothing (drawn by
-- tools/clothing/make_clothing.py, uploaded as images) plus hair, hats and shades. Writes one Model
-- per variant into ServerStorage.NPCAvatars; the NPCs service clones a random one and recolours the
-- skin (models carry the "Outfit" attribute). Build-time only, Edit mode:
--   require(game.ServerStorage.WorldKit.NPCOutfits).build()

local Players = game:GetService("Players")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local NPCOutfits = {}

-- Image ids of the uploaded clothing templates (tools/clothing/make_clothing.py).
local SHIRT = {
	sando = 91337793660585, polo = 85954239275881, office = 80904027917474, tindera = 139353787092912,
	duster = 89915488696118, hivis = 131449003400250, jersey = 87737955695459, scrubs = 111596175749718,
	teeYellow = 118761214885742, teeGreen = 114766252271839, teePurple = 128523398195880, teeOrange = 110362383776102,
	cassockWhite = 107275267246811, cassockBlack = 91052075944765,
	guard = 85483244815240,
	police = 101626490210137,
	tanod = 127690289326108,
}
local PANTS = {
	cargo = 93420901731871, navy = 75551939579803, grey = 86987741743876, capri = 138380909265484,
	dusterSkirt = 113755521231831, jeansBoots = 115936030854830, blackShorts = 91821880544294,
	scrubs = 93078980588742, jeans = 78842378138343, khakiShorts = 85690903594880,
	cassockWhite = 137090981509241, cassockBlack = 99970689695526,
	guard = 113192461675639,
	police = 130144510890417,
}
-- Free classic hair accessories (recoloured: their own textures are removed).
local HAIR = { pal = 63690008, normal = 13477818, spiky = 80922374, wavy = 62743701, short = 32278814, messy = 6026462825, neat = 62234425, bun = 451220849 }
local SHADES = 376527500

local BLACK, BROWN, GREY = Color3.fromRGB(28, 24, 22), Color3.fromRGB(62, 42, 30), Color3.fromRGB(178, 175, 170)

NPCOutfits.VARIANTS = {
	{ name = "JeepneyDriver", shirt = "sando", pants = "cargo", hair = "pal", hairColor = BLACK, hat = "cap" },
	{ name = "JeepneyDriver2", shirt = "sando", pants = "cargo", hair = "messy", hairColor = BLACK },
	{ name = "StudentBoy", shirt = "polo", pants = "navy", hair = "normal", hairColor = BLACK },
	{ name = "StudentBoy2", shirt = "polo", pants = "navy", hair = "spiky", hairColor = BLACK },
	{ name = "StudentGirl", shirt = "polo", pants = "navy", hair = "bun", hairColor = BLACK },
	{ name = "OfficeWorker", shirt = "office", pants = "grey", hair = "neat", hairColor = BLACK },
	{ name = "OfficeWorker2", shirt = "office", pants = "grey", hair = "bun", hairColor = BROWN },
	{ name = "Tindera", shirt = "tindera", pants = "capri", hair = "bun", hairColor = BLACK },
	{ name = "Tindera2", shirt = "tindera", pants = "capri", hair = "wavy", hairColor = BROWN },
	{ name = "Lola", shirt = "duster", pants = "dusterSkirt", hair = "bun", hairColor = GREY },
	{ name = "Construction", shirt = "hivis", pants = "jeansBoots", hair = "short", hairColor = BLACK, hat = "hardhat" },
	{ name = "Tambay", shirt = "jersey", pants = "blackShorts", hair = "messy", hairColor = BLACK, shades = true },
	{ name = "Tambay2", shirt = "jersey", pants = "blackShorts", hair = "spiky", hairColor = BROWN },
	{ name = "Nurse", shirt = "scrubs", pants = "scrubs", hair = "neat", hairColor = BLACK },
	{ name = "Nurse2", shirt = "scrubs", pants = "scrubs", hair = "bun", hairColor = BLACK },
	{ name = "CasualYellow", shirt = "teeYellow", pants = "jeans", hair = "normal", hairColor = BLACK },
	{ name = "CasualGreen", shirt = "teeGreen", pants = "khakiShorts", hair = "pal", hairColor = BROWN, hat = "cap" },
	{ name = "CasualPurple", shirt = "teePurple", pants = "jeans", hair = "wavy", hairColor = BLACK },
	{ name = "CasualOrange", shirt = "teeOrange", pants = "khakiShorts", hair = "short", hairColor = BLACK, shades = true },
	-- role outfits: only used for NPCs with that role (Jobs.NPC.Roles), never for the general crowd
	{ name = "Priest", role = "Priest", shirt = "cassockWhite", pants = "cassockWhite", hair = "neat", hairColor = BLACK },
	{ name = "Priest2", role = "Priest", shirt = "cassockWhite", pants = "cassockWhite", hair = "short", hairColor = GREY },
	{ name = "Priest3", role = "Priest", shirt = "cassockBlack", pants = "cassockBlack", hair = "normal", hairColor = BLACK },
	{ name = "Guard", role = "Guard", shirt = "guard", pants = "guard", hair = "short", hairColor = BLACK, hat = "guardcap" },
	{ name = "Guard2", role = "Guard", shirt = "guard", pants = "guard", hair = "neat", hairColor = BLACK, hat = "guardcap" },
	{ name = "Guard3", role = "Guard", shirt = "guard", pants = "guard", hair = "bun", hairColor = BLACK, hat = "guardcap" },
	{ name = "Police", role = "Police", shirt = "police", pants = "police", hair = "short", hairColor = BLACK, hat = "policecap" },
	{ name = "Police2", role = "Police", shirt = "police", pants = "police", hair = "neat", hairColor = BLACK, hat = "policecap" },
	{ name = "Police3", role = "Police", shirt = "police", pants = "police", hair = "bun", hairColor = BLACK, hat = "policecap" },
	{ name = "Tanod", role = "Tanod", shirt = "tanod", pants = "jeans", hair = "short", hairColor = BLACK, hat = "tanodcap" },
	{ name = "Tanod2", role = "Tanod", shirt = "tanod", pants = "jeans", hair = "messy", hairColor = BLACK },
	{ name = "Tanod3", role = "Tanod", shirt = "tanod", pants = "jeans", hair = "bun", hairColor = BROWN, hat = "tanodcap" },
}

local accessoryCache = {}
local function loadAccessory(id: number): Accessory?
	if accessoryCache[id] == nil then
		local ok, acc = pcall(function()
			local model = InsertService:LoadAsset(id)
			return model:FindFirstChildWhichIsA("Accessory", true)
		end)
		accessoryCache[id] = if ok and acc then acc else false
	end
	local a = accessoryCache[id]
	return if a then a:Clone() else nil
end

local function recolour(acc: Accessory, color: Color3)
	local h = acc:FindFirstChild("Handle")
	if not h then
		return
	end
	for _, d in h:GetChildren() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
			d.VertexColor = Vector3.new(1, 1, 1)
		end
	end
	if h:IsA("MeshPart") then
		h.TextureID = ""
	end
	h.Color = color
end

-- Part-built hats as Accessories that attach to the head's HatAttachment.
local function partHat(kind: string): Accessory
	local acc = Instance.new("Accessory")
	acc.Name = kind
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.Parent = acc
	local att = Instance.new("Attachment")
	att.Name = "HatAttachment"
	att.Parent = handle
	local function extra(size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Shape = shape or Enum.PartType.Block
		p.CanCollide = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = handle.CFrame * offset
		-- welds don't move parts outside the running game: re-placed after AddAccessory (see placeExtras)
		p:SetAttribute("Offset", handle.CFrame:Inverse() * p.CFrame)
		p.Name = "HatPiece"
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		p.Parent = handle
	end
	if kind == "hardhat" then
		handle.Size = Vector3.new(1.3, 0.55, 1.3)
		handle.Shape = Enum.PartType.Cylinder
		handle.Color = Color3.fromRGB(250, 205, 40)
		handle.CFrame = CFrame.Angles(0, 0, math.rad(90))
		att.CFrame = CFrame.new(0.15, 0, 0) * CFrame.Angles(0, 0, math.rad(-90)) -- local X is up on the cylinder; sit it low on the head
		extra(Vector3.new(0.12, 1.6, 1.6), CFrame.new(-0.25, 0, 0), Color3.fromRGB(240, 190, 30), Enum.PartType.Cylinder)
		extra(Vector3.new(0.2, 0.3, 1.32), CFrame.new(0.2, 0, 0), Color3.fromRGB(240, 190, 30))
	elseif kind == "guardcap" then
		-- navy peaked security cap with a gold badge
		local navy = Color3.fromRGB(29, 39, 66)
		handle.Size = Vector3.new(1.3, 0.5, 1.3)
		handle.Color = navy
		att.CFrame = CFrame.new(0, 0.1, 0)
		extra(Vector3.new(1.15, 0.1, 0.6), CFrame.new(0, -0.2, -0.85), Color3.fromRGB(15, 15, 18))
		extra(Vector3.new(1.32, 0.12, 1.32), CFrame.new(0, -0.18, 0), Color3.fromRGB(15, 15, 18))
		extra(Vector3.new(0.32, 0.3, 0.06), CFrame.new(0, 0.02, -0.66), Color3.fromRGB(217, 165, 33))
	elseif kind == "tanodcap" then
		-- black baseball cap with a yellow TANOD-style front panel
		handle.Size = Vector3.new(1.25, 0.45, 1.25)
		handle.Color = Color3.fromRGB(30, 30, 34)
		att.CFrame = CFrame.new(0, 0.12, 0)
		extra(Vector3.new(1.1, 0.12, 0.7), CFrame.new(0, -0.17, -0.85), Color3.fromRGB(30, 30, 34))
		extra(Vector3.new(0.6, 0.22, 0.05), CFrame.new(0, 0.02, -0.63), Color3.fromRGB(242, 194, 48))
	elseif kind == "policecap" then
		-- dark navy peaked police cap: black/white checkered band, silver badge
		local navy = Color3.fromRGB(34, 48, 92)
		handle.Size = Vector3.new(1.3, 0.5, 1.3)
		handle.Color = navy
		att.CFrame = CFrame.new(0, 0.1, 0)
		extra(Vector3.new(1.15, 0.1, 0.6), CFrame.new(0, -0.2, -0.85), Color3.fromRGB(15, 15, 18))
		extra(Vector3.new(1.32, 0.14, 1.32), CFrame.new(0, -0.17, 0), Color3.fromRGB(15, 15, 18))
		for i = 0, 5 do
			extra(Vector3.new(0.2, 0.14, 0.02), CFrame.new(-0.55 + i * 0.22, -0.17, -0.665), if i % 2 == 0 then Color3.fromRGB(240, 240, 240) else Color3.fromRGB(15, 15, 18))
		end
		extra(Vector3.new(0.3, 0.3, 0.06), CFrame.new(0, 0.06, -0.66), Color3.fromRGB(216, 221, 230))
	else -- baseball cap
		handle.Size = Vector3.new(1.25, 0.45, 1.25)
		handle.Color = Color3.fromRGB(200, 50, 50)
		att.CFrame = CFrame.new(0, 0.12, 0) -- sit it low on the head
		extra(Vector3.new(1.1, 0.12, 0.7), CFrame.new(0, -0.17, -0.85), Color3.fromRGB(200, 50, 50))
		extra(Vector3.new(0.4, 0.1, 0.4), CFrame.new(0, 0.26, 0), Color3.fromRGB(240, 240, 240))
	end
	return acc
end

function NPCOutfits.make(v): Model
	local skin = Color3.fromRGB(198, 146, 104)
	local desc = Instance.new("HumanoidDescription")
	for _, f in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		desc[f] = skin
	end
	local m = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	m.Name = v.name
	local shirt = Instance.new("Shirt")
	shirt.ShirtTemplate = "rbxassetid://" .. SHIRT[v.shirt]
	shirt.Parent = m
	local pants = Instance.new("Pants")
	pants.PantsTemplate = "rbxassetid://" .. PANTS[v.pants]
	pants.Parent = m
	local humanoid = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	-- accessories only snap onto the head inside the world: attach them there, far from the map
	local rootPart = m:FindFirstChild("HumanoidRootPart") :: BasePart
	rootPart.Anchored = true
	m:PivotTo(CFrame.new(0, 500, 3000))
	m.Parent = workspace
	if v.hair and not v.hat or v.hat == "cap" or v.hat == "guardcap" or v.hat == "policecap" or v.hat == "tanodcap" then
		local hair = loadAccessory(HAIR[v.hair])
		if hair then
			recolour(hair, v.hairColor or BLACK)
			humanoid:AddAccessory(hair)
		end
	end
	if v.hat then
		local hat = partHat(v.hat)
		humanoid:AddAccessory(hat)
		local handle = hat:FindFirstChild("Handle") :: BasePart
		for _, piece in handle:GetChildren() do
			if piece:IsA("BasePart") then
				piece.CFrame = handle.CFrame * piece:GetAttribute("Offset")
			end
		end
	end
	if v.shades then
		local s = loadAccessory(SHADES)
		if s then
			humanoid:AddAccessory(s)
		end
	end
	task.wait()
	m.Parent = nil
	rootPart.Anchored = false
	m:SetAttribute("Outfit", true)
	if v.role then
		m:SetAttribute("Role", v.role)
	end
	-- no scripts in NPC bodies
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	return m
end

-- Adds (or replaces) only the named variants in ServerStorage.NPCAvatars, e.g. buildOnly({ "Guard", "Guard2" }).
function NPCOutfits.buildOnly(names: { string }): string
	local folder = ServerStorage:FindFirstChild("NPCAvatars") :: Folder
	local made = {}
	for _, v in NPCOutfits.VARIANTS do
		if table.find(names, v.name) then
			local old = folder:FindFirstChild(v.name)
			if old then
				old:Destroy()
			end
			local m = NPCOutfits.make(v)
			m.Parent = folder
			table.insert(made, v.name)
		end
	end
	return #made .. " built: " .. table.concat(made, ", ")
end

-- Replaces ServerStorage.NPCAvatars with the outfit variants. Previous avatars are kept in
-- ServerStorage.OldMap.NPCAvatarsPrevious.
function NPCOutfits.build(): string
	local folder = ServerStorage:FindFirstChild("NPCAvatars") or Instance.new("Folder")
	folder.Name = "NPCAvatars"
	folder.Parent = ServerStorage
	local oldRoot = ServerStorage:FindFirstChild("OldMap") or Instance.new("Folder")
	oldRoot.Name = "OldMap"
	oldRoot.Parent = ServerStorage
	local keep = oldRoot:FindFirstChild("NPCAvatarsPrevious") or Instance.new("Folder")
	keep.Name = "NPCAvatarsPrevious"
	keep.Parent = oldRoot
	for _, c in folder:GetChildren() do
		if c:GetAttribute("Outfit") then
			c:Destroy()
		else
			c.Parent = keep
		end
	end
	local names = {}
	for _, v in NPCOutfits.VARIANTS do
		local m = NPCOutfits.make(v)
		m.Parent = folder
		table.insert(names, v.name)
	end
	return #names .. " outfits: " .. table.concat(names, ", ")
end

return NPCOutfits
