--!strict
-- Blender stall kit (tools/blender/assets/stall_kit.py, uploaded 2026-12-15) for Shops.stall's 11 x 8 food stalls.
--   require(WorldKit.StallKit).build()        -- (re)load the kit into ServerStorage.StallKit
--   require(WorldKit.StallKit).convert(stall) -- swap one part-built stall's structure for the meshes
--   require(WorldKit.StallKit).convertMap()   -- convert every stall under workspace.Map
-- Shops.stall calls convert() itself when ServerStorage.StallKit exists, so rebuilt areas get meshes too.
--
-- Kept from the part-built stall: concrete pad, Sign, CeilingLight, VendorSpot, the Counter body (now
-- invisible: it still carries ShopId / ShopCounter and the prompts), the ihaw grill glow and smoke.
-- Mesh pieces: Frame, Roof, Wall, Counter, CounterTop, Goods, BackShelf, plus Grill (ihaw) or Fryer (fishball).
-- Roof, Wall and Counter are tinted with the stall's old colours (SurfaceAppearance.Color).

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET_ID = 86712239363068
local W, D = 11, 8

local StallKit = {}

local SOLID = { Wall = true, Counter = true, CounterTop = true, Roof = true }
local TINTED = { Roof = true, Wall = true, Counter = true }

function StallKit.build(): Model
	local old = ServerStorage:FindFirstChild("StallKit")
	if old then
		old:Destroy()
	end
	local holder = InsertService:LoadAsset(ASSET_ID)
	local raw = holder:GetChildren()[1]
	local kit = Instance.new("Model")
	kit.Name = "StallKit"
	-- The GLB comes in turned half a turn (its front faces +Z); Shops.stall's front is -Z.
	local turn = CFrame.Angles(0, math.pi, 0)
	for _, d in raw:GetDescendants() do
		if d:IsA("MeshPart") then
			d.Name = d.Name:gsub("^Stall_", "")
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
				-- A SurfaceAppearance (not TextureID) so the tint works.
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

local function near(a: number, b: number, tol: number?): boolean
	return math.abs(a - b) <= (tol or 0.05)
end

local function sized(p: BasePart, x: number, y: number, z: number): boolean
	return near(p.Size.X, x) and near(p.Size.Y, y) and near(p.Size.Z, z)
end

-- Returns true if the stall was converted.
function StallKit.convert(stall: Model): boolean
	if stall:GetAttribute("MeshStall") then
		return false
	end
	local kit = ServerStorage:FindFirstChild("StallKit") :: Model?
	if not kit then
		return false
	end
	local pad: BasePart? = nil
	for _, p in stall:GetChildren() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Concrete and sized(p, W, 0.4, D) then
			pad = p
		end
	end
	if not pad then
		return false -- not an 11 x 8 Shops.stall
	end
	local cf = pad.CFrame * CFrame.new(0, -0.2, 0)

	local wallColor, roofColor, counterColor
	local kind = "plain"
	for _, d in stall:GetDescendants() do
		if d:IsA("BasePart") then
			if sized(d, W, 9, 0.8) then
				wallColor = d.Color
				d:Destroy()
			elseif sized(d, 0.5, 9, 0.5) then
				d:Destroy()
			elseif sized(d, W + 2, 0.3, D + 2) then
				roofColor = d.Color
				d:Destroy()
			elseif d.Name == "Counter" and d.Parent and d.Parent.Name == "Counter" then
				counterColor = d.Color
				d.Transparency = 1 -- keeps ShopId, ShopCounter and prompts
			elseif d.Parent and d.Parent.Name == "Counter" and d.Material == Enum.Material.Marble then
				d:Destroy()
			elseif sized(d, 2.6, 3.2, 2) and d.Material == Enum.Material.Metal then
				d:Destroy()
			elseif sized(d, 1.4, 0.3, 1.4) and not d.CanCollide then
				d:Destroy()
			elseif d.Material == Enum.Material.Neon and sized(d, 2.4, 0.1, 1.8) then
				if d.Color.G > 0.6 then
					kind = "fishball"
					d.Transparency = 1 -- the fryer's own oil shows instead; the smoke stays
				else
					kind = "ihaw"
				end
			end
		end
	end

	local skip = { Grill = kind ~= "ihaw", Fryer = kind ~= "fishball" }
	local tints = { Roof = roofColor, Wall = wallColor, Counter = counterColor }
	local mesh = Instance.new("Model")
	mesh.Name = "StallMesh"
	for _, p in kit:GetChildren() do
		if p:IsA("BasePart") and not skip[p.Name] then
			local c = p:Clone()
			c.CFrame = cf * p.CFrame
			local tint = TINTED[p.Name] and tints[p.Name]
			if tint then
				local sa = c:FindFirstChildWhichIsA("SurfaceAppearance")
				if sa then
					-- Lift the old flat colour a little: the texture already darkens it with grime.
					sa.Color = (tint :: Color3):Lerp(Color3.new(1, 1, 1), 0.12)
				end
			end
			c.Parent = mesh
		end
	end
	mesh.Parent = stall
	stall:SetAttribute("MeshStall", true)
	stall:SetAttribute("StallKind", kind)
	return true
end

function StallKit.convertMap(): (number, number)
	if not ServerStorage:FindFirstChild("StallKit") then
		StallKit.build()
	end
	local converted, seen = 0, 0
	for _, d in workspace.Map:GetDescendants() do
		if d:IsA("Model") and d:FindFirstChild("Sign") and d:FindFirstChild("Counter") and not d:GetAttribute("MeshStall") then
			seen += 1
			if StallKit.convert(d) then
				converted += 1
			end
			if seen % 10 == 0 then
				task.wait()
			end
		end
	end
	return converted, seen
end

return StallKit
