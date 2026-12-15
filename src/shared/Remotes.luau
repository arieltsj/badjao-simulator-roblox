--!strict
-- All RemoteEvents/RemoteFunctions in one place. The server creates them; clients wait for them.
-- Add a name here, then use Remotes.<Name> on both sides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	"Notify", -- server -> client: (text, kind?)
	"OpenShop", -- server -> client: (shopId)
	"FoodBagChanged", -- server -> client: (bag: { [foodId]: count })
	"OpenHolderShop", -- server -> client: ()
	"CoinPopup", -- server -> client: (fromPosition, amount, premium)
	"InventoryChanged", -- server -> client: (inventory snapshot)
	"OpenBoxShop", -- server -> client: ()
	"Beg", -- client -> server: (true = sit down and beg here, false = stand up)
	"Sprint", -- client -> server: (wants to sprint: boolean)
	"DrumHit", -- client -> server: (note number n, counted across loops since DrumStart)
	"GuardSay", -- server -> client: (model, text) speech bubble over an NPC's head (guards, pickpocket and spit reactions)
	"Spit", -- client -> server: () spit forward
	"PassChanged", -- server -> client: (Kalye Pass snapshot)
	"PurchaseGranted", -- server -> client: (boxId, count) after a Robux box purchase
}
local FUNCTIONS = {
	"GetInventory", -- client -> server: () -> snapshot
	"EquipItem", -- client -> server: (itemId) -> (ok, message)
	"ToggleLock", -- client -> server: (itemId) -> (ok, message)
	"SetActiveTool", -- client -> server: (slot "Drum"|"Wiper"|"Sign"|nil) -> ok
	"OpenBox", -- client -> server: (boxId, payWith "owned"|"coins"|"ticket") -> (ok, message, result?)
	"BuyCoinHolder", -- client -> server: () -> (ok, message)
	"BuyFood", -- client -> server: (shopId, foodId) -> (ok, message)
	"EatFood", -- client -> server: (foodId) -> (ok, message)
	"GetFoodBag", -- client -> server: () -> bag
	"GetPass", -- client -> server: () -> Kalye Pass snapshot
	"ClaimPassReward", -- client -> server: (tier, "Free"|"Premium") -> (ok, message)
	"BuyProduct", -- client -> server: (Config.Products key or "VIP") -> (ok, message); the server shows the prompt
}

local Remotes: { [string]: any } = {}

if RunService:IsServer() then
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in EVENTS do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
		Remotes[name] = r
	end
	for _, name in FUNCTIONS do
		local r = Instance.new("RemoteFunction")
		r.Name = name
		r.Parent = folder
		Remotes[name] = r
	end
	folder.Parent = ReplicatedStorage
else
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in EVENTS do
		Remotes[name] = folder:WaitForChild(name)
	end
	for _, name in FUNCTIONS do
		Remotes[name] = folder:WaitForChild(name)
	end
end

return Remotes
