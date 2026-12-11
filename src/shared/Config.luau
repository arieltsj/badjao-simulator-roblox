--!strict
-- General settings and Roblox IDs. Gameplay numbers live in Shared/GameData.
--
-- Put real IDs here after creating them in the Creator Dashboard
-- (Creations > your experience > Monetization > Passes / Developer Products).
-- 0 = not set yet; the code skips anything still at 0.

local Config = {}

Config.GamePasses = {
	VIP = 0, -- permanent: 1.25x coins, 1.25x XP, VIP tag, daily Basura Box, 15-slot food bag, half shower cooldown
}

Config.Products = {
	-- Filled in during the launch phase (gacha pulls, Kalye Pass, 2x XP, coin packs).
}

Config.VIP = {
	CoinMultiplier = 1.25,
	XPMultiplier = 1.25,
	FoodBagSlots = 15,
	ShowerCooldownMultiplier = 0.5,
}

Config.MaxPlayers = 12
Config.HomePlotCount = 16

return Config
