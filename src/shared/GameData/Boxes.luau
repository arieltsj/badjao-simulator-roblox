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
	Phase: number?, -- set = not available yet (hidden)
	Products: { One: string, Ten: string }?, -- Config.Products keys for Robux purchases
	Blurb: string?, -- one line under the name in the shop
}

local ALL = { "Drum", "Wiper", "Sign" }

local boxes: { [string]: Box } = {
	Basura = {
		Id = "Basura",
		Name = "Basura Box",
		Blurb = "Found in the trash",
		Types = ALL,
		Odds = { Common = 70, Uncommon = 25, Rare = 5 },
		Paid = false,
		FreeOnly = true, -- scavenging drop, daily login
	},
	Kalye = {
		Id = "Kalye",
		Name = "Kalye Box",
		Blurb = "Drums, wipers and signs",
		Types = ALL,
		Odds = { Common = 55, Uncommon = 26, Rare = 13, Epic = 5, Legendary = 1 },
		CoinPrice = 250,
		TicketCost = 1,
		Paid = false,
	},
	Tambol = {
		Id = "Tambol",
		Name = "Tambol Box",
		Blurb = "Drums only, Mythic included",
		Products = { One = "TambolBox1", Ten = "TambolBox10" },
		Types = { "Drum" },
		Odds = { Common = 50, Uncommon = 26, Rare = 14, Epic = 7, Legendary = 2.7, Mythic = 0.3 },
		CoinPrice = 600,
		TicketCost = 1,
		Paid = true,
	},
	Kotse = {
		Id = "Kotse",
		Name = "Kotse Box",
		Blurb = "Wipers only, Mythic included",
		Products = { One = "KotseBox1", Ten = "KotseBox10" },
		Types = { "Wiper" },
		Odds = { Common = 50, Uncommon = 26, Rare = 14, Epic = 7, Legendary = 2.7, Mythic = 0.3 },
		CoinPrice = 600,
		TicketCost = 1,
		Paid = true,
	},
	Karatula = {
		Id = "Karatula",
		Name = "Karatula Box",
		Blurb = "Signs only, Mythic included",
		Products = { One = "KaratulaBox1", Ten = "KaratulaBox10" },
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
		if table.find(box.Types, item.Type) and (box.Odds[item.Rarity] or 0) > 0 and not item.Exclusive then
			byRarity[item.Rarity] = byRarity[item.Rarity] or {}
			table.insert(byRarity[item.Rarity], item)
		end
	end
	return byRarity
end

local function hasRarityAtLeast(box: Box, minOrder: number): boolean
	for rarity, pct in box.Odds do
		if pct > 0 and Items.Rarities[rarity].Order >= minOrder then
			return true
		end
	end
	return false
end

local PITY = { EpicWithin = 30, LegendaryWithin = 90 } -- counted per box type
export type PityState = { SinceEpic: number, SinceLegendary: number }

-- Lowest rarity order the NEXT pull can give, after pity. 1 = no guarantee.
local function minOrder(box: Box, pity: PityState?): number
	local p = pity or { SinceEpic = 0, SinceLegendary = 0 }
	local legendary, epic = Items.Rarities.Legendary.Order, Items.Rarities.Epic.Order
	if hasRarityAtLeast(box, legendary) and p.SinceLegendary + 1 >= PITY.LegendaryWithin then
		return legendary
	elseif hasRarityAtLeast(box, epic) and p.SinceEpic + 1 >= PITY.EpicWithin then
		return epic
	end
	return 1
end

-- The real odds of the next pull for this player: base odds, or rescaled to sum to 100 when pity
-- guarantees a rarity. The server rolls with these and the odds panel shows these (Roblox policy:
-- probability modifiers like pity must show the updated odds).
local function effectiveOdds(box: Box, pity: PityState?): { [string]: number }
	local floor = minOrder(box, pity)
	local total = 0
	for rarity, pct in box.Odds do
		if Items.Rarities[rarity].Order >= floor then
			total += pct
		end
	end
	local result = {}
	for rarity, pct in box.Odds do
		if pct > 0 and Items.Rarities[rarity].Order >= floor then
			result[rarity] = pct * 100 / total
		end
	end
	return result
end

export type ItemOdds = { Item: Items.ItemTemplate, Percent: number }

-- Every possible outcome with its exact percent for the next pull (shown in the odds panel; sums to 100).
local function itemOdds(box: Box, pity: PityState?): { ItemOdds }
	local result = {}
	local odds = effectiveOdds(box, pity)
	local byRarity = pool(box)
	for _, info in Items.RarityList do
		local list = byRarity[info.Name]
		if list and odds[info.Name] then
			for _, item in list do
				table.insert(result, { Item = item, Percent = odds[info.Name] / #list })
			end
		end
	end
	return result
end

return {
	Boxes = boxes,
	Pity = PITY,
	Pool = pool,
	ItemOdds = itemOdds,
	EffectiveOdds = effectiveOdds,
	MinOrder = minOrder,
	HasRarityAtLeast = hasRarityAtLeast,
	VendorShopId = "SariSari", -- counter that sells boxes for coins and tickets
	Shop = { "Kalye", "Tambol", "Kotse", "Karatula", "Basura" }, -- display order
}
