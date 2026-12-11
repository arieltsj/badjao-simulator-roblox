--!strict
local Players = game:GetService("Players")

local Services = script.Parent.Services
local PlayerData = require(Services.PlayerData)
local Monetization = require(Services.Monetization)
local Survival = require(Services.Survival)
local Coins = require(Services.Coins)
local Homes = require(Services.Homes)
local NPCs = require(Services.NPCs)
local Begging = require(Services.Begging)
local BukasPinto = require(Services.BukasPinto)
local Scavenging = require(Services.Scavenging)
local Inventory = require(Services.Inventory)
local Gacha = require(Services.Gacha)
local Sprint = require(Services.Sprint)
local Goals = require(Services.Goals)
local Drums = require(Services.Drums)
local DebugCommands = require(Services.DebugCommands)
local Items = require(game:GetService("ReplicatedStorage").Shared.GameData.Items)

Monetization.Init()
Survival.Init()
Coins.Init()
Homes.Init()
NPCs.Init()
Begging.Init()
BukasPinto.Init()
Scavenging.Init()
Inventory.Init()
Gacha.Init()
Sprint.Init()
Goals.Init()
Drums.Init()
DebugCommands.Init()
DebugCommands.Register("knockout", function(player)
	Survival.Knockout(player)
	return "knocked out"
end)
DebugCommands.Register("food", function(player, foodId: string, count: number?)
	return Survival.GiveFood(player, foodId, count)
end)
DebugCommands.Register("pay", function(player, amount: number)
	return "paid " .. Coins.Pay(player, amount, "Debug")
end)
DebugCommands.Register("box", function(player, boxId: string, count: number?)
	PlayerData.AddBox(player, boxId, count)
	Inventory.Push(player)
	return "ok"
end)
DebugCommands.Register("equip", function(player, templateId: string)
	local data = PlayerData.Get(player)
	local template = Items.ById[templateId]
	if not data or not template then
		return "unknown item"
	end
	local itemId = PlayerData.AddItem(player, templateId, "Debug")
	if not itemId then
		for id, record in data.Items do
			if record.TemplateId == templateId then
				itemId = id
			end
		end
	end
	data.Equipped[template.Type] = itemId
	Inventory.Push(player)
	return "equipped " .. tostring(itemId)
end)

local function onPlayerAdded(player: Player)
	if PlayerData.Load(player) then
		Monetization.OnPlayerAdded(player)
		Survival.OnPlayerAdded(player)
		Homes.OnPlayerAdded(player)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	Begging.OnPlayerRemoving(player)
	Drums.OnPlayerRemoving(player)
	Sprint.OnPlayerRemoving(player)
	Scavenging.OnPlayerRemoving(player)
	Homes.OnPlayerRemoving(player)
	Survival.OnPlayerRemoving(player)
	Coins.OnPlayerRemoving(player)
	PlayerData.Release(player)
	Monetization.OnPlayerRemoving(player)
end)

-- ProfileStore saves and releases every profile on shutdown by itself.
