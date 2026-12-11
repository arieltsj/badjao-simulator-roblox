--!strict
-- Inventory (GDD: Inventory system): owned items, equip one per slot, lock, active tool, and a
-- snapshot the client UI renders. Duplicates never reach the inventory (Gacha turns them into Shards),
-- so the inventory doubles as the collection view.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Items = require(Shared.GameData.Items)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Inventory = {}

local SLOTS = { Drum = true, Wiper = true, Sign = true }

export type Snapshot = {
	Items: { { Id: string, TemplateId: string, Rarity: string, Locked: boolean } },
	Equipped: { [string]: string },
	Boxes: { [string]: number },
	Pity: { [string]: { SinceEpic: number, SinceLegendary: number } },
}

function Inventory.Snapshot(player: Player): Snapshot?
	local data = PlayerData.Get(player)
	if not data then
		return nil
	end
	local list = {}
	for id, record in data.Items do
		table.insert(list, { Id = id, TemplateId = record.TemplateId, Rarity = record.Rarity, Locked = record.Locked })
	end
	return {
		Items = list,
		Equipped = data.Equipped :: any,
		Boxes = data.Boxes,
		Pity = data.Pity,
	}
end

function Inventory.Push(player: Player)
	local snap = Inventory.Snapshot(player)
	if snap then
		Remotes.InventoryChanged:FireClient(player, snap)
	end
end

function Inventory.Equip(player: Player, itemId: unknown): (boolean, string)
	local data = PlayerData.Get(player)
	if type(itemId) ~= "string" or not data then
		return false, "Invalid request."
	end
	local record = data.Items[itemId]
	local template = record and Items.ById[record.TemplateId]
	if not record or not template then
		return false, "You don't own that."
	end
	if player:GetAttribute("Begging") and template.Type == "Sign" then
		return false, "Stand up before changing your sign."
	end
	(data.Equipped :: any)[template.Type] = itemId
	Inventory.Push(player)
	return true, "Equipped " .. template.Name .. "."
end

function Inventory.ToggleLock(player: Player, itemId: unknown): (boolean, string)
	local data = PlayerData.Get(player)
	if type(itemId) ~= "string" or not data then
		return false, "Invalid request."
	end
	local record = data.Items[itemId]
	if not record then
		return false, "You don't own that."
	end
	record.Locked = not record.Locked
	Inventory.Push(player)
	return true, if record.Locked then "Locked." else "Unlocked."
end

function Inventory.SetActiveTool(player: Player, slot: unknown): boolean
	if slot ~= nil and (type(slot) ~= "string" or not SLOTS[slot]) then
		return false
	end
	player:SetAttribute("ActiveTool", slot)
	return true
end

function Inventory.Init()
	Remotes.GetInventory.OnServerInvoke = Inventory.Snapshot
	Remotes.EquipItem.OnServerInvoke = Inventory.Equip
	Remotes.ToggleLock.OnServerInvoke = Inventory.ToggleLock
	Remotes.SetActiveTool.OnServerInvoke = Inventory.SetActiveTool
end

return Inventory
