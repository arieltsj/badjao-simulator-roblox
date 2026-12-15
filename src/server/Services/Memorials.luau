--!strict
-- Heroes' memorials: parts tagged PayRespect (attributes HeroName, ShortName) get a "Pay Respect"
-- prompt. Paying respect lights a candle at the memorial and gives a few coins and a little Honor,
-- once per cooldown. The cooldown is saved (RespectAt), so rejoining doesn't reset it.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Jobs = require(Shared.GameData.Jobs)
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Coins = require(script.Parent.Coins)

local Memorials = {}

local cfg = Jobs.PayRespect
local offerings: { BasePart } = {}

-- A small lit candle at a random place in front of the memorial, gone after a while.
local function lightCandle(spot: BasePart)
	if #offerings >= cfg.MaxOfferings then
		local oldest = table.remove(offerings, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	local base = spot.CFrame * CFrame.new(math.random(-14, 14) / 10, -spot.Size.Y / 2, math.random(-3, 3) / 10)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { spot }
	local hit = workspace:Raycast(base.Position + Vector3.new(0, 2, 0), Vector3.new(0, -6, 0), ray)
	local y = if hit then hit.Position.Y else base.Position.Y
	local candle = Instance.new("Part")
	candle.Name = "RespectCandle"
	candle.Shape = Enum.PartType.Cylinder
	candle.Size = Vector3.new(0.5, 0.3, 0.3)
	candle.CFrame = CFrame.new(base.Position.X, y + 0.25, base.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
	candle.Color = Color3.fromRGB(250, 245, 230)
	candle.Material = Enum.Material.SmoothPlastic
	candle.Anchored = true
	candle.CanCollide = false
	candle.CanQuery = false
	candle.CanTouch = false
	local flame = Instance.new("Part")
	flame.Name = "Flame"
	flame.Size = Vector3.new(0.12, 0.2, 0.12)
	flame.CFrame = CFrame.new(candle.Position + Vector3.new(0, 0.35, 0))
	flame.Color = Color3.fromRGB(255, 190, 80)
	flame.Material = Enum.Material.Neon
	flame.Anchored = true
	flame.CanCollide = false
	flame.CanQuery = false
	flame.CanTouch = false
	flame.Parent = candle
	candle.Parent = spot.Parent
	table.insert(offerings, candle)
	task.delay(cfg.OfferingSeconds, function()
		local i = table.find(offerings, candle)
		if i then
			table.remove(offerings, i)
		end
		candle:Destroy()
	end)
end

local function payRespect(player: Player, spot: BasePart)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local name = (spot:GetAttribute("ShortName") :: string?) or "our hero"
	local wait = data.RespectAt + cfg.CooldownSeconds - os.time()
	if wait > 0 then
		local minutes = math.ceil(wait / 60)
		Remotes.Notify:FireClient(player, `You already paid your respects to {name}. Come back in {minutes} min.`)
		return
	end
	data.RespectAt = os.time()
	lightCandle(spot)
	PlayerData.AddHonor(player, Stats.Honor.Changes.PayRespect)
	local paid = Coins.Pay(player, cfg.Coins, "PayRespect")
	Remotes.CoinPopup:FireClient(player, spot.Position + Vector3.new(0, 2, 0), paid, false)
	Remotes.Notify:FireClient(player, `You lit a candle for {name}. Salamat, Idol! +{Stats.Honor.Changes.PayRespect} Honor`, "good")
end

local function setup(spot: Instance)
	if not spot:IsA("BasePart") or spot:FindFirstChild("RespectPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RespectPrompt"
	prompt.ActionText = "Pay Respect"
	prompt.ObjectText = (spot:GetAttribute("HeroName") :: string?) or "Hero"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player)
		payRespect(player, spot)
	end)
end

function Memorials.Init()
	for _, spot in CollectionService:GetTagged("PayRespect") do
		if spot:IsDescendantOf(workspace) then
			setup(spot)
		end
	end
	CollectionService:GetInstanceAddedSignal("PayRespect"):Connect(function(spot)
		if spot:IsDescendantOf(workspace) then
			setup(spot)
		end
	end)
end

return Memorials
