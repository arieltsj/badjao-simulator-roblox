--!strict
-- What each shop counter sells. Keys match the ShopId attribute on tagged ShopCounter parts in the map.

export type Shop = {
	Name: string,
	Foods: { string }, -- food ids from Foods.luau
}

local shops: { [string]: Shop } = {
	SariSari = { Name = "Sari-Sari Store", Foods = { "Pagpag", "DayOldPandesal", "Pandesal", "KwekKwek" } },
	SukiMart = { Name = "Suki Mart", Foods = { "Pandesal", "KwekKwek", "Lugaw", "Silog" } },
	BidaBurger = { Name = "Bida Burger", Foods = { "Silog", "FastFood" } },
	KwekKwekStall = { Name = "Kwek-Kwek Stall", Foods = { "DayOldPandesal", "KwekKwek" } },
	LugawStall = { Name = "Lugaw Stall", Foods = { "Pandesal", "Lugaw" } },
	-- Botika and Bangko get their own stock later (medicine, banking).
}

return {
	Shops = shops,
	InteractDistance = 14, -- studs from the counter; checked on the server
}
