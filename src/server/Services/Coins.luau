--!strict
-- Coin payouts, ground pickups for overflow, and coin holder upgrades.
-- Every job pays through Coins.Pay so VIP and the holder cap apply the same way everywhere.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local CoinHolders = require(Shared.GameData.CoinHolders)
local Homes = require(Shared.GameData.Homes)
local Shops = require(Shared.GameData.Shops)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Analytics = require(script.Parent.Analytics)
local KalyePass = require(script.Parent.KalyePass)

-- Payouts that don't count for "earn coins from jobs" quests.
local NOT_A_JOB = { Pickpocket = true, Stealing = true }

local Coins = {}

local pickupFolder: Folder
local pickups: { BasePart } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	return model and Players:GetPlayerFromCharacter(model)
end

-- Spawns ground coins worth `amount` around `position`. Anyone with room in their holder can grab them.
-- Not used for full holders (those coins are discarded). Kept for Phase 2 events the GDD says drop coins,
-- such as an NPC slap dropping 10% of carried coins; those move existing coins, so they can't be farmed.
function Coins.Drop(amount: number, position: Vector3)
	local cfg = Homes.CoinPickup
	local rng = Random.new()
	while amount > 0 do
		local value = math.min(amount, cfg.MaxValuePerPickup)
		amount -= value

		local coin = Instance.new("Part")
		coin.Name = "CoinPickup"
		coin.Shape = Enum.PartType.Cylinder
		coin.Size = Vector3.new(0.3, 1.6, 1.6)
		coin.Color = Color3.fromRGB(255, 200, 50)
		coin.Material = Enum.Material.Neon
		coin.Anchored = true
		coin.CanCollide = false
		coin.CanQuery = false
		local offset = Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
		coin.CFrame = CFrame.new(position + offset + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90))
		coin:SetAttribute("Value", value)
		coin:AddTag("CoinPickup")

		local taken = false
		coin.Touched:Connect(function(hit)
			if taken then
				return
			end
			local player = playerFromHit(hit)
			if not player or not PlayerData.Get(player) or player:GetAttribute("KnockedOut") then
				return
			end
			local data = PlayerData.Get(player)
			if data and data.Coins >= PlayerData.CoinCap(player) then
				return -- full holders can't pick up
			end
			taken = true
			PlayerData.AddCoins(player, value) -- any part that doesn't fit is discarded, same as payouts
			coin:Destroy()
		end)

		coin.Parent = pickupFolder
		table.insert(pickups, coin)
		task.delay(cfg.LifetimeSeconds, function()
			if coin.Parent then
				coin:Destroy()
			end
		end)
	end

	-- keep the server-wide count bounded
	local alive = {}
	for _, p in pickups do
		if p.Parent then
			table.insert(alive, p)
		end
	end
	while #alive > Homes.CoinPickup.MaxPickups do
		table.remove(alive, 1):Destroy()
	end
	pickups = alive
end

local lastFullWarning: { [Player]: number } = {}

-- Pays a player for a job. Applies VIP. Coins that don't fit in the holder are lost, not dropped
-- (dropping them would let players farm full holders). Returns the amount that went into the holder.
-- source names the job for analytics ("Begging", "BukasPinto", "Scavenging").
function Coins.Pay(player: Player, baseAmount: number, source: string, applyVIP: boolean?): number
	local amount = baseAmount
	if applyVIP ~= false and player:GetAttribute("VIP") then
		amount = math.floor(amount * Config.VIP.CoinMultiplier + 0.5)
	end
	local overflow = PlayerData.AddCoins(player, amount)
	local data = PlayerData.Get(player)
	if data then
		Analytics.CoinSource(player, amount - overflow, data.Coins + data.Bank, source)
	end
	KalyePass.Track(player, source) -- one payout from this job
	if not NOT_A_JOB[source] and amount - overflow > 0 then
		KalyePass.Track(player, "Coins", amount - overflow)
		if data and source ~= "Debug" then
			data.LifetimeCoins += amount - overflow -- Hall of Fame
		end
	end
	if overflow > 0 then
		local now = os.clock()
		if now - (lastFullWarning[player] or 0) > 10 then
			lastFullWarning[player] = now
			Remotes.Notify:FireClient(player, "Your coin holder is full! Go home and bank your coins.", "bad")
		end
	end
	return amount - overflow
end

function Coins.OnPlayerRemoving(player: Player)
	lastFullWarning[player] = nil
end

------------------------------------------------------------------ Coin holder upgrades

local function nearCounter(player: Player, shopId: string): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		if counter:GetAttribute("ShopId") == shopId and counter:IsA("BasePart") then
			if (counter.Position - root.Position).Magnitude <= Shops.InteractDistance then
				return true
			end
		end
	end
	return false
end

function Coins.BuyCoinHolder(player: Player): (boolean, string)
	local data = PlayerData.Get(player)
	if not data then
		return false, "Data not loaded."
	end
	if not nearCounter(player, Homes.CoinHolderShopId) then
		return false, "Walk closer to the counter."
	end
	local nextTier = CoinHolders.Tiers[data.CoinHolderTier + 1]
	if not nextTier then
		return false, "You already have the best coin holder."
	end
	if not PlayerData.SpendCoins(player, nextTier.Price, "CoinHolder_" .. nextTier.Id) then
		return false, `You need {nextTier.Price} coins.`
	end
	data.CoinHolderTier = nextTier.Tier
	PlayerData.Sync(player)
	return true, `Upgraded to {nextTier.Name}! Holds {nextTier.Cap} coins.`
end

local function setupHolderCounter(counter: Instance)
	if counter:GetAttribute("ShopId") ~= Homes.CoinHolderShopId or not counter:IsA("BasePart") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Coin holders"
	prompt.ObjectText = "Bangko ng Bayan"
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	prompt.Triggered:Connect(function(player)
		if not player:GetAttribute("KnockedOut") then
			Remotes.OpenHolderShop:FireClient(player)
		end
	end)
end

function Coins.Init()
	pickupFolder = Instance.new("Folder")
	pickupFolder.Name = "CoinPickups"
	pickupFolder.Parent = workspace

	Remotes.BuyCoinHolder.OnServerInvoke = Coins.BuyCoinHolder
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		setupHolderCounter(counter)
	end
	CollectionService:GetInstanceAddedSignal("ShopCounter"):Connect(setupHolderCounter)
end

return Coins
