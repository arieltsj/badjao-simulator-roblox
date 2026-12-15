--!strict
-- General settings and Roblox IDs. Gameplay numbers live in Shared/GameData.
--
-- Put real IDs here after creating them in the Creator Dashboard
-- (Creations > your experience > Monetization > Passes / Developer Products).
-- 0 = not set yet; the code skips anything still at 0.

local Config = {}

Config.GamePasses = {
	VIP = 2121622286, -- permanent: 1.25x coins, 1.25x XP, VIP tag, daily Basura Box, 15-slot food bag, half shower cooldown
}

-- Developer products (repeatable). Names are what Monetization.luau and the store UI use.
Config.Products = {
	TambolBox1 = 3744233195,
	TambolBox10 = 3744233207,
	KotseBox1 = 3744233215,
	KotseBox10 = 3744233338,
	KaratulaBox1 = 3744233346,
	KaratulaBox10 = 3744233357,
	KalyePass = 3744233366, -- premium track for the current season
}

-- Shown in the UI only until the live price loads from MarketplaceService (the dashboard price wins).
-- Temporary prices from the GDD; change them on the Creator Dashboard, no code change needed.
Config.FallbackPrices = {
	VIP = 299,
	TambolBox1 = 49,
	TambolBox10 = 449,
	KotseBox1 = 49,
	KotseBox10 = 449,
	KaratulaBox1 = 49,
	KaratulaBox10 = 449,
	KalyePass = 399,
}

Config.VIP = {
	CoinMultiplier = 1.25,
	XPMultiplier = 1.25,
	FoodBagSlots = 15,
	ShowerCooldownMultiplier = 0.5,
}

Config.MaxPlayers = 16 -- one per home plot (map rework); also set in the game settings
Config.HomePlotCount = 16

return Config
