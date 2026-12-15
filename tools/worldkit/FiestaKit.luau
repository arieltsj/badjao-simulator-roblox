--!strict
-- Blender fiesta tent and vendor push cart (tools/blender/assets/fiesta_kit.py, uploaded 2026-12-15)
-- for TownPlaza's tent() and cart().
--   require(WorldKit.FiestaKit).build()       -- (re)load the kit into ServerStorage.FiestaKit
--   require(WorldKit.FiestaKit).convertTent(m) / convertCart(m)
--   require(WorldKit.FiestaKit).convertMap()  -- every FiestaTent and *Cart under workspace.Map
-- TownPlaza calls the converters itself when ServerStorage.FiestaKit exists.
--
-- Kept from the part-built version: Sign, VendorSpot, the tent's Counter body (invisible: it still
-- carries ShopId / ShopCounter and the prompt, and is the table's collision), the Lobo cart's balloons.
-- Tinted pieces (SurfaceAppearance.Color): Tent_Canopy (tent colour), Tent_Cloth (tent colour, lightened),
-- Cart_Body (cart colour), Cart_UmbrellaA / B (the umbrella's two colours).

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET_ID = 131758052171986

local FiestaKit = {}

local SOLID = { Cart_Body = true }
local CART_TOP = { Sorbetes = "Cart_TopLids", Taho = "Cart_TopTaho", Mais = "Cart_TopPot", ["Cotton Candy"] = "Cart_TopCandy" }

function FiestaKit.build(): Model
	local old = ServerStorage:FindFirstChild("FiestaKit")
	if old then
		old:Destroy()
	end
	local holder = InsertService:LoadAsset(ASSET_ID)
	local raw = holder:GetChildren()[1]
	local kit = Instance.new("Model")
	kit.Name = "FiestaKit"
	local turn = CFrame.Angles(0, math.pi, 0) -- the GLB arrives half a turn round (see StallKit)
	for _, d in raw:GetDescendants() do
		if d:IsA("MeshPart") then
			d.CFrame = turn * d.CFrame
			d.Anchored = true
			d.CanTouch = false
			d.Massless = true
			d.CanCollide = SOLID[d.Name] == true
			d.CanQuery = SOLID[d.Name] == true
			if d.CanCollide then
				d.CollisionFidelity = Enum.CollisionFidelity.Box
			end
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
	kit.WorldPivot = CFrame.new()
	kit.Parent = ServerStorage
	return kit
end

local function place(model: Model, cf: CFrame, names: { string }, tints: { [string]: Color3 })
	local kit = ServerStorage:FindFirstChild("FiestaKit") :: Model
	local mesh = Instance.new("Model")
	mesh.Name = "FiestaMesh"
	for _, name in names do
		local p = kit:FindFirstChild(name) :: BasePart?
		if p then
			local c = p:Clone()
			c.CFrame = cf * p.CFrame
			local tint = tints[name]
			local sa = c:FindFirstChildWhichIsA("SurfaceAppearance")
			if tint and sa then
				sa.Color = tint
			end
			c.Parent = mesh
		end
	end
	mesh.Parent = model
	model:SetAttribute("MeshFiesta", true)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.05
end

function FiestaKit.convertTent(tent: Model): boolean
	if tent:GetAttribute("MeshFiesta") or not ServerStorage:FindFirstChild("FiestaKit") then
		return false
	end
	local counter = tent:FindFirstChild("Counter")
	local body = counter and counter:FindFirstChild("Counter") :: BasePart?
	local canopy = tent:FindFirstChild("Canopy") :: BasePart?
	if not (body and canopy) then
		return false
	end
	local cf = body.CFrame * CFrame.new(0, -1.7, -1.6)
	local color = canopy.Color
	for _, p in tent:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Pole" or p.Material == Enum.Material.Fabric or (near(p.Size.X, 1.1) and near(p.Size.Y, 0.45))) then
			p:Destroy()
		end
	end
	for _, p in (counter :: Instance):GetChildren() do
		if p:IsA("BasePart") and p ~= body then
			p:Destroy()
		end
	end
	body.Transparency = 1
	place(tent, cf, { "Tent_Frame", "Tent_Canopy", "Tent_Cloth", "Tent_Goods" }, {
		Tent_Canopy = color,
		Tent_Cloth = color:Lerp(Color3.new(1, 1, 1), 0.45),
	})
	return true
end

function FiestaKit.convertCart(cart: Model): boolean
	if cart:GetAttribute("MeshFiesta") or not ServerStorage:FindFirstChild("FiestaKit") then
		return false
	end
	local body = cart:FindFirstChild("Body") :: BasePart?
	if not body then
		return false
	end
	local kind = cart.Name:gsub("Cart$", "")
	local cf = body.CFrame * CFrame.new(0, -2.6, 0)
	local bodyColor, umbA, umbB = body.Color, nil, nil
	for _, p in cart:GetChildren() do
		if p:IsA("BasePart") then
			local s = p.Size
			if near(s.X, 0.3) and near(s.Y, 7) then
				umbA = p.Color
			elseif near(s.X, 0.3) and near(s.Y, 3.5) then
				umbB = p.Color
			end
			local balloon = p.Shape == Enum.PartType.Ball or math.min(s.X, s.Y, s.Z) < 0.1
			local markerPart = p.Transparency >= 1 or #p:GetTags() > 0 -- VendorSpot and other markers stay
			if not balloon and not markerPart then
				p:Destroy()
			end
		end
	end
	local names = { "Cart_Body", "Cart_Frame", "Cart_UmbrellaA", "Cart_UmbrellaB" }
	if CART_TOP[kind] then
		table.insert(names, CART_TOP[kind])
	end
	place(cart, cf, names, {
		Cart_Body = bodyColor:Lerp(Color3.new(1, 1, 1), 0.1),
		Cart_UmbrellaA = umbA or Color3.new(1, 1, 1),
		Cart_UmbrellaB = umbB or bodyColor,
	})
	return true
end

function FiestaKit.convertMap(): (number, number)
	if not ServerStorage:FindFirstChild("FiestaKit") then
		FiestaKit.build()
	end
	local tents, carts = 0, 0
	for _, d in workspace.Map:GetDescendants() do
		if d:IsA("Model") then
			if d.Name == "FiestaTent" and FiestaKit.convertTent(d) then
				tents += 1
			elseif d.Name:match("Cart$") and d:FindFirstChild("Body") and FiestaKit.convertCart(d) then
				carts += 1
			end
		end
	end
	return tents, carts
end

return FiestaKit
