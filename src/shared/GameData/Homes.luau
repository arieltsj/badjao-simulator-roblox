--!strict
-- Home system numbers from the GDD (Home system). Playtest starting values.

return {
	Shower = {
		Seconds = 10,
		CooldownSeconds = 120, -- VIP: Config.VIP.ShowerCooldownMultiplier
		Cost = 5, -- coins for water; paid from carried coins, then the alkansya
	},
	Banig = {
		SleepSeconds = 30,
		CooldownSeconds = 300,
		-- GDD says "+10 Mood"; Mood is Sad/Neutral/Happy, so sleeping raises it one step.
	},
	CoinHolderShopId = "Bangko", -- ShopCounter whose clerk sells coin holder upgrades
	CoinPickup = {
		LifetimeSeconds = 60,
		MaxValuePerPickup = 25, -- big overflows split into several pickups
		MaxPickups = 150, -- server-wide cap, oldest removed first
	},
}
