--!strict
-- Gacha boxes from the GDD. Odds are percentages per rarity and must sum to 100.
-- Within a rarity every eligible item has equal odds.
-- These exact numbers are shown in the odds panel before every purchase (Roblox policy).

export type Box = {
	Id: string,
	Name: string,
	Types: { string }, -- item types it can drop
	Odds: { [string]: number }, -- rarity -> percent
	CoinPrice: number?, -- nil = not sold for coins
	TicketCost: number?, -- nil = cannot open with a Gacha Ticket
	Paid: boolean, -- sold for Robux (paid random item rules apply)
	FreeOnly: boolean?,
	Phase: number?, -- 2 = ships at public launch (hidden in the MVP)
}

local ALL = { "Drum", "Wiper", "Sign" }

local boxes: { [string]: Box } = {
	Basura = {
		Id = "Basura",
		Name = "Basura Box",
		Types = ALL,
		Odds = { Common = 70, Uncommon = 25, Rare = 5 },
		Paid = false,
		FreeOnly = true, -- scavenging drop, daily login
	},
	Kalye = {
		Id = "Kalye",
		Name = "Kalye Box",
		Types = ALL,
		Odds = { Common = 55, Uncommon = 26, Rare = 13, Epic = 5, Legendary = 1 },
		CoinPrice = 250,
		TicketCost = 1,
		Paid = false,
	},
	Tambol = {
		Id = "Tambol",
		Name = "Tambol Box",
		Phase = 2,
		Types = { "Drum" },
		Odds = { Common = 50, Uncommon = 26, Rare = 14, Epic = 7, Legendary = 2.7, Mythic = 0.3 },
		CoinPrice = 600,
		TicketCost = 1,
		Paid = true,
	},
	Kotse = {
		Id = "Kotse",
		Name = "Kotse Box",
		Phase = 2,
		Types = { "Wiper" },
		Odds = { Common = 50, Uncommon = 26, Rare = 14, Epic = 7, Legendary = 2.7, Mythic = 0.3 },
		CoinPrice = 600,
		TicketCost = 1,
		Paid = true,
	},
	Karatula = {
		Id = "Karatula",
		Name = "Karatula Box",
		Phase = 2,
		Types = { "Sign" },
		Odds = { Common = 50, Uncommon = 26, Rare = 14, Epic = 7, Legendary = 2.7, Mythic = 0.3 },
		CoinPrice = 600,
		TicketCost = 1,
		Paid = true,
	},
}

for id, box in boxes do
	local total = 0
	for _, pct in box.Odds do
		total += pct
	end
	assert(math.abs(total - 100) < 1e-6, `odds for {id} sum to {total}, not 100`)
end

local Items = require(script.Parent.Items)

-- Templates a box can drop, grouped by rarity.
local function pool(box: Box): { [string]: { Items.ItemTemplate } }
	local byRarity: { [string]: { Items.ItemTemplate } } = {}
	for _, item in Items.List do
		if table.find(box.Types, item.Type) and (box.Odds[item.Rarity] or 0) > 0 then
			byRarity[item.Rarity] = byRarity[item.Rarity] or {}
			table.insert(byRarity[item.Rarity], item)
		end
	end
	return byRarity
end

export type ItemOdds = { Item: Items.ItemTemplate, Percent: number }

-- Every possible outcome with its exact percent (shown in the odds panel; sums to 100).
local function itemOdds(box: Box): { ItemOdds }
	local result = {}
	local byRarity = pool(box)
	for _, info in Items.RarityList do
		local list = byRarity[info.Name]
		if list then
			for _, item in list do
				table.insert(result, { Item = item, Percent = (box.Odds[info.Name] :: number) / #list })
			end
		end
	end
	return result
end

local function hasRarityAtLeast(box: Box, minOrder: number): boolean
	for rarity, pct in box.Odds do
		if pct > 0 and Items.Rarities[rarity].Order >= minOrder then
			return true
		end
	end
	return false
end

return {
	Boxes = boxes,
	Pity = { EpicWithin = 30, LegendaryWithin = 90 }, -- counted per box type
	Pool = pool,
	ItemOdds = itemOdds,
	HasRarityAtLeast = hasRarityAtLeast,
	VendorShopId = "SariSari", -- counter that sells boxes in the MVP
}
