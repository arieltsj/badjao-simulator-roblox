--!strict
-- Coin holder tiers from the GDD (Currency and coin holders).
-- Each upgrade costs ~85% of the previous holder's cap.

export type CoinHolder = {
	Tier: number,
	Id: string,
	Name: string,
	Cap: number,
	Price: number, -- 0 = starter
}

local tiers: { CoinHolder } = {
	{ Tier = 1, Id = "Baso", Name = "Plastic cup (Baso)", Cap = 100, Price = 0 },
	{ Tier = 2, Id = "Lata", Name = "Tin can (Lata)", Cap = 300, Price = 85 },
	{ Tier = 3, Id = "Pitaka", Name = "Coin purse (Pitaka)", Cap = 750, Price = 250 },
	{ Tier = 4, Id = "BeltBag", Name = "Belt bag", Cap = 1500, Price = 640 },
	{ Tier = 5, Id = "Tupperware", Name = "Tupperware", Cap = 3000, Price = 1275 },
	{ Tier = 6, Id = "Bayong", Name = "Bayong", Cap = 6000, Price = 2550 },
	{ Tier = 7, Id = "SteelAlkansya", Name = "Steel coin bank", Cap = 12000, Price = 5100 },
	{ Tier = 8, Id = "MiniVault", Name = "Mini vault", Cap = 25000, Price = 10200 },
}

return {
	Tiers = tiers,
	TheftShare = 0.30, -- share of carried coins taken from a knocked-out player
}
