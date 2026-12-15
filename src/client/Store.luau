--!strict
-- Client helpers for Robux purchases, shared by the Store, Bag (boxes) and Kalye Pass windows.
--   Store.price(key)  -> Robux price text ("\u{E002}49"), live from MarketplaceService once loaded
--   Store.available(key) -> the product/pass id is set in Config
--   Store.buy(key)    -> asks the server to show the purchase prompt (it checks policy first)
--   Store.Open        -> BindableEvent: Fire("Store" | "Pass" | "Boxes") to open a window

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Store = {}

Store.ROBUX = "\u{E002}" -- the Robux icon glyph in Roblox fonts
Store.Open = Instance.new("BindableEvent")
Store.PricesLoaded = Instance.new("BindableEvent")

local prices: { [string]: number } = {}

local function idFor(key: string): (number, Enum.InfoType)
	if key == "VIP" then
		return Config.GamePasses.VIP, Enum.InfoType.GamePass
	end
	return (Config.Products :: any)[key] or 0, Enum.InfoType.Product
end

function Store.available(key: string): boolean
	return (idFor(key)) ~= 0
end

function Store.price(key: string): string
	local robux = prices[key] or (Config.FallbackPrices :: any)[key]
	return if robux then Store.ROBUX .. tostring(robux) else ""
end

function Store.buy(key: string): (boolean, string)
	local ok, success, message = pcall(function()
		return Remotes.BuyProduct:InvokeServer(key)
	end)
	if not ok then
		return false, "Couldn't reach the store. Try again."
	end
	return success, message
end

task.spawn(function()
	local keys = { "VIP" }
	for key in Config.Products do
		table.insert(keys, key)
	end
	for _, key in keys do
		local id, infoType = idFor(key)
		if id ~= 0 then
			local ok, info = pcall(function()
				return (MarketplaceService :: any):GetProductInfoAsync(id, infoType)
			end)
			if not ok then
				ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, infoType)
			end
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				prices[key] = info.PriceInRobux
			end
		end
	end
	Store.PricesLoaded:Fire()
end)

return Store
