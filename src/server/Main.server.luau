--!strict
local Players = game:GetService("Players")

local Services = script.Parent.Services
local PlayerData = require(Services.PlayerData)
local KalyePass = require(Services.KalyePass)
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
local Memorials = require(Services.Memorials)
local Traffic = require(Services.Traffic)
local Wiping = require(Services.Wiping)
local Guards = require(Services.Guards)
local Tanods = require(Services.Tanods)
local Crime = require(Services.Crime)
local Police = require(Services.Police)
local DayNight = require(Services.DayNight)
local HallOfFame = require(Services.HallOfFame)
local DebugCommands = require(Services.DebugCommands)
local Items = require(game:GetService("ReplicatedStorage").Shared.GameData.Items)

KalyePass.Init()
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
Memorials.Init()
Traffic.Init()
Wiping.Init()
Guards.Init()
Tanods.Init()
Crime.Init()
Police.Init()
DayNight.Init()
HallOfFame.Init()
DebugCommands.Init()
DebugCommands.Register("vip", function(player, on: boolean?) -- test only: VIP perks without the pass
	Monetization.DebugSetVIP(player, on ~= false)
	return "vip " .. tostring(on ~= false)
end)
DebugCommands.Register("receipt", function(player, key: string, purchaseId: string?) -- test only
	return Monetization.DebugReceipt(player, key, purchaseId)
end)
DebugCommands.Register("passpoints", function(player, points: number)
	KalyePass.AddPoints(player, points)
	return "ok"
end)
DebugCommands.Register("premium", function(player) -- test only: as if the Kalye Pass was bought
	KalyePass.GrantPremium(player)
	return "premium"
end)
DebugCommands.Register("track", function(player, trackName: string, amount: number?)
	KalyePass.Track(player, trackName, amount)
	return "ok"
end)
DebugCommands.Register("time", function(_player, clock: number) -- jump the day-night clock (0..24)
	DayNight.SetClock(clock)
	return "clock " .. tostring(clock)
end)
DebugCommands.Register("fame", function(_player) -- push saved stats and refresh the boards now
	return HallOfFame.DebugRefresh()
end)
DebugCommands.Register("knockout", function(player)
	Survival.Knockout(player)
	return "knocked out"
end)
DebugCommands.Register("revive", function(player) -- test only: the player feeds themselves
	local _, message = Survival.Revive(player, player, true)
	return message
end)
DebugCommands.Register("pickpocket", function(player)
	return Crime.DebugPickpocket(player)
end)
DebugCommands.Register("steal", function(player) -- test only: steal from yourself while fainted
	return Crime.DebugSteal(player)
end)
DebugCommands.Register("wanted", function(player, seconds: number?, stolen: number?)
	Crime.MakeWanted(player, seconds or 60, stolen or 0)
	return "wanted"
end)
DebugCommands.Register("spit", function(player)
	Crime.DebugSpit(player)
	return "spat"
end)
DebugCommands.Register("food", function(player, foodId: string, count: number?)
	return Survival.GiveFood(player, foodId, count)
end)
DebugCommands.Register("pay", function(player, amount: number)
	return "paid " .. Coins.Pay(player, amount, "Debug")
end)
DebugCommands.Register("level", function(player, level: number)
	local data = PlayerData.Get(player)
	if not data then
		return "no data"
	end
	data.Level = math.clamp(math.floor(level), 1, 50)
	data.XP = 0
	PlayerData.Sync(player)
	return "level " .. data.Level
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
		KalyePass.OnPlayerAdded(player)
		Survival.OnPlayerAdded(player)
		Homes.OnPlayerAdded(player)
		HallOfFame.OnPlayerAdded(player)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	Begging.OnPlayerRemoving(player)
	Drums.OnPlayerRemoving(player)
	Wiping.OnPlayerRemoving(player)
	Guards.OnPlayerRemoving(player)
	Crime.OnPlayerRemoving(player)
	Police.OnPlayerRemoving(player)
	Sprint.OnPlayerRemoving(player)
	Scavenging.OnPlayerRemoving(player)
	Homes.OnPlayerRemoving(player)
	Survival.OnPlayerRemoving(player)
	Coins.OnPlayerRemoving(player)
	HallOfFame.OnPlayerRemoving(player) -- reads the profile, so before Release
	PlayerData.Release(player)
	Monetization.OnPlayerRemoving(player)
end)

-- ProfileStore saves and releases every profile on shutdown by itself.
