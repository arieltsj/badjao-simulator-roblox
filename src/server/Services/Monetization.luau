--!strict
-- Game passes (one-time) + developer products (repeatable).
-- ProcessReceipt only returns PurchaseGranted AFTER the reward is saved.
-- If it returns NotProcessedYet, Roblox retries later, so the player never pays for nothing.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Monetization = {}

local vipOwners: { [Player]: boolean } = {}

-- Map product ID -> what it gives. Products are added in the launch phase.
local productHandlers: { [number]: (Player) -> () } = {}

function Monetization.HasVIP(player: Player): boolean
	return vipOwners[player] == true
end

local function setVIP(player: Player, owns: boolean)
	vipOwners[player] = owns
	player:SetAttribute("VIP", owns)
end

function Monetization.OnPlayerAdded(player: Player)
	if Config.GamePasses.VIP == 0 then
		setVIP(player, false)
		return
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Config.GamePasses.VIP)
	end)
	setVIP(player, ok and owns == true)
end

function Monetization.OnPlayerRemoving(player: Player)
	vipOwners[player] = nil
end

local function processReceipt(receipt): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or not PlayerData.Get(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- retried next time they join
	end

	local purchaseId = tostring(receipt.PurchaseId)
	if PlayerData.HasReceipt(player, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already given
	end

	local handler = productHandlers[receipt.ProductId]
	if not handler then
		warn("[Monetization] no handler for product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	handler(player)
	PlayerData.AddReceipt(player, purchaseId)

	-- The profile is session-locked, so the grant and the receipt id are saved together.
	if PlayerData.SaveNow(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function Monetization.Init()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Config.GamePasses.VIP then
			setVIP(player, true)
		end
	end)
end

return Monetization
