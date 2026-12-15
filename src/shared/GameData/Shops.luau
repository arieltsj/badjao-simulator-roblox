--!strict
-- What each shop counter sells. Keys match the ShopId attribute on tagged ShopCounter parts in the map.

export type Shop = {
	Name: string,
	Foods: { string }, -- food ids from Foods.luau
}

local shops: { [string]: Shop } = {
	-- neighbourhood store: cheap leftovers and bread, plus packed snacks
	SariSari = { Name = "Sari-Sari Store", Foods = { "Pagpag", "DayOldPandesal", "Pandesal", "Crackers" } },
	-- the slums' corner store (food only; boxes are sold at the Sari-Sari in area A)
	Tindahan = { Name = "Tindahan ni Aling Nena", Foods = { "Pagpag", "DayOldPandesal", "Pandesal", "Crackers" } },
	-- convenience store: bread, packed snacks, instant food from the warmer
	SukiMart = { Name = "Suki Mart", Foods = { "Pandesal", "Crackers", "CupNoodles", "Siopao" } },
	-- burger joint: burgers only
	BidaBurger = { Name = "Bida Burger", Foods = { "Burger", "Fries", "BurgerMeal", "FastFood" } },
	-- JellyBig (Commercial strip flagship): fried chicken and burger meals
	JellyBig = { Name = "JellyBig", Foods = { "FastFood", "BurgerMeal", "Burger", "Fries" } },
	-- street food carts
	KwekKwekStall = { Name = "Kwek-Kwek Stall", Foods = { "Fishball", "KwekKwek" } },
	LugawStall = { Name = "Lugaw Stall", Foods = { "Lugaw" } },
	-- Food Park stalls (area B)
	Silogan = { Name = "Silogan", Foods = { "Silog", "UlamRice" } },
	BurgerStand = { Name = "Burger Stand", Foods = { "Burger", "Fries" } },
	IhawIhaw = { Name = "Ihaw-Ihaw", Foods = { "Fishball", "UlamRice" } },
	Siopaohan = { Name = "Siopao at Siomai", Foods = { "Siopao", "CupNoodles" } },
	-- home-cooked rice meals
	Carinderia = { Name = "Carinderia ni Aling Bebang", Foods = { "UlamRice", "Silog", "Lugaw" } },
	-- Botika and Bangko get their own stock later (medicine, banking).
}

return {
	Shops = shops,
	InteractDistance = 14, -- studs from the counter; checked on the server
}
