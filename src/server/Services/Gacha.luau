--!strict
-- Gacha boxes (GDD: Gacha system). Basura Box (scavenging, VIP daily), Kalye Box (250 coins or 1
-- Gacha Ticket at the sari-sari store), and Tambol/Kotse/Karatula (600 coins or a ticket at the
-- store, or bought with Robux anywhere: Monetization.luau puts them in the Bag).
--
-- Pity per box type: Epic or better guaranteed within 30 pulls, Legendary or better within 90
-- (only for boxes that contain those rarities). Duplicates become Shards.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Boxes = require(Shared.GameData.Boxes)
local Items = require(Shared.GameData.Items)
local Shops = require(Shared.GameData.Shops)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Inventory = require(script.Parent.Inventory)
local KalyePass = require(script.Parent.KalyePass)

local Gacha = {}

local EPIC = Items.Rarities.Epic.Order
local LEGENDARY = Items.Rarities.Legendary.Order

export type PullResult = {
	TemplateId: string,
	Name: string,
	Rarity: string,
	New: boolean,
	Shards: number, -- shards given instead of the item (duplicates)
}

-- Rolls with exactly the odds the odds panel shows for this player's next pull.
local function rollRarity(box: Boxes.Box, pity: Boxes.PityState): string
	local odds = Boxes.EffectiveOdds(box, pity)
	local pick = math.random() * 100
	local last = "Common"
	for _, info in Items.RarityList do
		local pct = odds[info.Name]
		if pct then
			last = info.Name
			pick -= pct
			if pick <= 0 then
				return info.Name
			end
		end
	end
	return last
end

local function nearVendor(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		if counter:GetAttribute("ShopId") == Boxes.VendorShopId and counter:IsA("BasePart") then
			if (counter.Position - root.Position).Magnitude <= Shops.InteractDistance then
				return true
			end
		end
	end
	return false
end

-- Rolls one pull for a player and applies it (item or shards, pity counters). Caller has already paid.
function Gacha.Pull(player: Player, boxId: string): PullResult?
	local data = PlayerData.Get(player)
	local box = Boxes.Boxes[boxId]
	if not data or not box then
		return nil
	end
	local pity = data.Pity[boxId]
	if not pity then
		pity = { SinceEpic = 0, SinceLegendary = 0 }
		data.Pity[boxId] = pity
	end

	local rarity = rollRarity(box, pity)
	local options = Boxes.Pool(box)[rarity]
	local template = options[math.random(1, #options)]
	local order = Items.Rarities[rarity].Order

	pity.SinceEpic = if order >= EPIC then 0 else pity.SinceEpic + 1
	pity.SinceLegendary = if order >= LEGENDARY then 0 else pity.SinceLegendary + 1

	local result: PullResult = { TemplateId = template.Id, Name = template.Name, Rarity = rarity, New = false, Shards = 0 }
	if PlayerData.OwnsTemplate(player, template.Id) then
		result.Shards = Items.Rarities[rarity].Shards
		data.Shards += result.Shards
	else
		local itemId = PlayerData.AddItem(player, template.Id, if box.Paid then "paid_box" else "earned")
		result.New = true
		local equipped = data.Equipped :: any
		if itemId and not equipped[template.Type] then
			equipped[template.Type] = itemId -- first item of a type auto-equips
		end
	end
	PlayerData.Sync(player)

	if rarity == "Mythic" then
		for _, other in Players:GetPlayers() do
			Remotes.Notify:FireClient(other, `{player.DisplayName} pulled a MYTHIC {template.Name}!`, "good")
		end
	end
	return result
end

function Gacha.OpenBox(player: Player, boxId: unknown, payWith: unknown): (boolean, string, PullResult?)
	local data = PlayerData.Get(player)
	if type(boxId) ~= "string" or type(payWith) ~= "string" or not data then
		return false, "Invalid request."
	end
	local box = Boxes.Boxes[boxId]
	if not box or box.Phase then
		return false, "That box isn't available yet."
	end
	if player:GetAttribute("KnockedOut") then
		return false, "You're knocked out."
	end

	if payWith == "owned" then
		local count = data.Boxes[boxId] or 0
		if count <= 0 then
			return false, "You don't have that box."
		end
		data.Boxes[boxId] = if count > 1 then count - 1 else nil
	elseif payWith == "coins" then
		if not box.CoinPrice then
			return false, "That box can't be bought with coins."
		end
		if not nearVendor(player) then
			return false, "Buy boxes at the sari-sari store."
		end
		if not PlayerData.SpendCoins(player, box.CoinPrice, "Box_" .. tostring(boxId)) then
			return false, `You need {box.CoinPrice} coins.`
		end
	elseif payWith == "ticket" then
		if not box.TicketCost then
			return false, "Tickets can't open that box."
		end
		if not nearVendor(player) then
			return false, "Use tickets at the sari-sari store."
		end
		if data.Tickets < box.TicketCost then
			return false, "You don't have a Gacha Ticket."
		end
		data.Tickets -= box.TicketCost
	else
		return false, "Invalid payment."
	end

	local result = Gacha.Pull(player, boxId)
	Inventory.Push(player)
	if not result then
		return false, "Something went wrong."
	end
	KalyePass.Track(player, "OpenBox")
	return true, "Opened " .. box.Name .. ".", result
end

local function setupVendor(counter: Instance)
	if counter:GetAttribute("ShopId") ~= Boxes.VendorShopId or not counter:IsA("BasePart") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Gacha boxes"
	prompt.ObjectText = "Kalye Box"
	prompt.KeyboardKeyCode = Enum.KeyCode.R
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.UIOffset = Vector2.new(0, 70)
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	prompt.Triggered:Connect(function(player)
		if not player:GetAttribute("KnockedOut") then
			Remotes.OpenBoxShop:FireClient(player)
		end
	end)
end

-- True when the player stands at the box vendor counter (the Sari-Sari). Robux box purchases check it too.
Gacha.NearVendor = nearVendor

function Gacha.Init()
	Remotes.OpenBox.OnServerInvoke = Gacha.OpenBox
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		setupVendor(counter)
	end
	CollectionService:GetInstanceAddedSignal("ShopCounter"):Connect(setupVendor)
end

return Gacha
