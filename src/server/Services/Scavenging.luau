--!strict
-- Scavenging (GDD: Jobs, side activity at Lv 1): dig through a trash can for food, coins or a rare
-- Basura Box, at -10 Hygiene. Each can has a 3-minute cooldown per player. Tambakan cans have better loot.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Foods = require(Shared.GameData.Foods)
local Jobs = require(Shared.GameData.Jobs)
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Coins = require(script.Parent.Coins)
local Survival = require(script.Parent.Survival)
local Inventory = require(script.Parent.Inventory)

local Scavenging = {}

local cfg = Jobs.Scavenging
local cooldowns: { [Player]: { [Instance]: number } } = {}

local function roll(loot: { any })
	local total = 0
	for _, entry in loot do
		total += entry.Weight
	end
	local pick = math.random() * total
	for _, entry in loot do
		pick -= entry.Weight
		if pick <= 0 then
			return entry
		end
	end
	return loot[#loot]
end

local function setupCan(can: Instance)
	if not can:IsA("BasePart") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Dig"
	prompt.ObjectText = "Trash can"
	prompt.HoldDuration = 1.5
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = can

	prompt.Triggered:Connect(function(player)
		local data = PlayerData.Get(player)
		if not data or player:GetAttribute("KnockedOut") or player:GetAttribute("Busy") then
			return
		end
		local list = cooldowns[player]
		if not list then
			list = {}
			cooldowns[player] = list
		end
		local now = os.clock()
		local readyAt = list[can] or 0
		if readyAt > now then
			Remotes.Notify:FireClient(player, `Already dug here. Try again in {math.ceil(readyAt - now)}s.`)
			return
		end
		list[can] = now + ((can:GetAttribute("CooldownSeconds") :: number?) or cfg.CooldownSeconds)

		Survival.ChangeHygiene(player, -Stats.Hygiene.ScavengeCost)
		PlayerData.AddXP(player, cfg.XP)

		local loot = if can:GetAttribute("District") == "Tambakan" then cfg.TambakanLoot else cfg.Loot
		local found = roll(loot)
		if found.Kind == "Food" then
			local food = Foods.ById[found.Id]
			if Survival.GiveFood(player, found.Id) then
				Remotes.Notify:FireClient(player, `Found {food.Name}.`)
			else
				Remotes.Notify:FireClient(player, `Found {food.Name}, but your food bag is full.`)
			end
		elseif found.Kind == "Coins" then
			local paid = Coins.Pay(player, math.random(found.Min, found.Max), "Scavenging")
			Remotes.CoinPopup:FireClient(player, can.Position, paid, false)
		elseif found.Kind == "Box" then
			PlayerData.AddBox(player, found.Id)
			Inventory.Push(player)
			Remotes.Notify:FireClient(player, "You found a Basura Box!", "good")
		else
			Remotes.Notify:FireClient(player, "Nothing but trash.")
		end
	end)
end

function Scavenging.OnPlayerRemoving(player: Player)
	cooldowns[player] = nil
end

function Scavenging.Init()
	for _, can in CollectionService:GetTagged("TrashCan") do
		setupCan(can)
	end
	CollectionService:GetInstanceAddedSignal("TrashCan"):Connect(setupCan)
end

return Scavenging
