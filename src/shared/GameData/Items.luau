--!strict
-- Gacha items from the GDD: 3 types x 15 items, 6 rarities.
-- TemplateIds are saved in player data: never rename one after launch.

export type ItemType = "Drum" | "Wiper" | "Sign"
export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"
export type ItemTemplate = {
	Id: string,
	Name: string,
	Type: ItemType,
	Rarity: Rarity,
	Aura: string?,
	Exclusive: string?, -- "Pass1" = Kalye Pass season 1 reward; never in boxes
}
export type RarityInfo = {
	Name: Rarity,
	Order: number,
	Color: Color3,
	Multiplier: number,
	Shards: number, -- shards given for a duplicate
}

local rarityList: { RarityInfo } = {
	{ Name = "Common", Order = 1, Color = Color3.fromRGB(170, 170, 170), Multiplier = 1.00, Shards = 5 },
	{ Name = "Uncommon", Order = 2, Color = Color3.fromRGB(80, 200, 90), Multiplier = 1.15, Shards = 10 },
	{ Name = "Rare", Order = 3, Color = Color3.fromRGB(60, 140, 255), Multiplier = 1.30, Shards = 25 },
	{ Name = "Epic", Order = 4, Color = Color3.fromRGB(170, 80, 255), Multiplier = 1.50, Shards = 60 },
	{ Name = "Legendary", Order = 5, Color = Color3.fromRGB(255, 190, 40), Multiplier = 1.80, Shards = 150 },
	{ Name = "Mythic", Order = 6, Color = Color3.fromRGB(255, 80, 160), Multiplier = 2.20, Shards = 400 }, -- shown as rainbow
}

local rarities: { [string]: RarityInfo } = {}
for _, info in rarityList do
	rarities[info.Name] = info
end

local list: { ItemTemplate } = {
	-- Drums
	{ Id = "DRUM_PAINT_BUCKET", Name = "Paint bucket drum", Type = "Drum", Rarity = "Common" },
	{ Id = "DRUM_KALDERO", Name = "Kaldero drum", Type = "Drum", Rarity = "Common" },
	{ Id = "DRUM_BISCUIT_TIN", Name = "Biscuit tin drum", Type = "Drum", Rarity = "Common" },
	{ Id = "DRUM_WATER_GALLON", Name = "Water gallon drum", Type = "Drum", Rarity = "Common" },
	{ Id = "DRUM_COCONUT_BONGO", Name = "Coconut shell bongo", Type = "Drum", Rarity = "Uncommon" },
	{ Id = "DRUM_BAMBOO_TUBE", Name = "Bamboo tube drum", Type = "Drum", Rarity = "Uncommon" },
	{ Id = "DRUM_MINI_OIL", Name = "Mini oil drum", Type = "Drum", Rarity = "Uncommon" },
	{ Id = "DRUM_BRASS_GONG", Name = "Brass gong", Type = "Drum", Rarity = "Rare" },
	{ Id = "DRUM_MARCHING_TAMBOL", Name = "Marching tambol", Type = "Drum", Rarity = "Rare" },
	{ Id = "DRUM_BONGO_PAIR", Name = "Bongo pair", Type = "Drum", Rarity = "Rare" },
	{ Id = "DRUM_FIESTA_SNARE", Name = "Fiesta parade snare", Type = "Drum", Rarity = "Epic" },
	{ Id = "DRUM_NEON_LED", Name = "Neon LED drum", Type = "Drum", Rarity = "Epic" },
	{ Id = "DRUM_GOLDEN_KALDERO", Name = "Golden kaldero", Type = "Drum", Rarity = "Legendary", Aura = "Gold sparkle" },
	{ Id = "DRUM_THUNDER_TAMBOL", Name = "Thunder tambol", Type = "Drum", Rarity = "Legendary", Aura = "Lightning" },
	{ Id = "DRUM_BAGYO", Name = "Bagyo drum", Type = "Drum", Rarity = "Mythic", Aura = "Swirling wind and rain" },

	-- Wipers
	{ Id = "WIPER_OLD_RAG", Name = "Old rag (basahan)", Type = "Wiper", Rarity = "Common" },
	{ Id = "WIPER_KITCHEN_SPONGE", Name = "Kitchen sponge", Type = "Wiper", Rarity = "Common" },
	{ Id = "WIPER_NEWSPAPER_WAD", Name = "Newspaper wad", Type = "Wiper", Rarity = "Common" },
	{ Id = "WIPER_STICK_SQUEEGEE", Name = "Stick squeegee", Type = "Wiper", Rarity = "Common" },
	{ Id = "WIPER_RUBBER_SQUEEGEE", Name = "Rubber squeegee", Type = "Wiper", Rarity = "Uncommon" },
	{ Id = "WIPER_FEATHER_DUSTER", Name = "Feather duster", Type = "Wiper", Rarity = "Uncommon" },
	{ Id = "WIPER_MICROFIBER", Name = "Microfiber cloth", Type = "Wiper", Rarity = "Uncommon" },
	{ Id = "WIPER_PRO_SQUEEGEE", Name = "Pro squeegee", Type = "Wiper", Rarity = "Rare" },
	{ Id = "WIPER_TWIN_BLADE", Name = "Twin-blade wiper", Type = "Wiper", Rarity = "Rare" },
	{ Id = "WIPER_SPRAY_RAG", Name = "Spray bottle and rag", Type = "Wiper", Rarity = "Rare" },
	{ Id = "WIPER_XL_MITT", Name = "XL car wash mitt", Type = "Wiper", Rarity = "Epic" },
	{ Id = "WIPER_TURBO_SPINNER", Name = "Turbo spinner wiper", Type = "Wiper", Rarity = "Epic" },
	{ Id = "WIPER_GOLDEN_SQUEEGEE", Name = "Golden squeegee", Type = "Wiper", Rarity = "Legendary", Aura = "Gold shine" },
	{ Id = "WIPER_BUBBLE_BLASTER", Name = "Bubble blaster", Type = "Wiper", Rarity = "Legendary", Aura = "Bubbles" },
	{ Id = "WIPER_BAHAGHARI", Name = "Bahaghari wiper", Type = "Wiper", Rarity = "Mythic", Aura = "Rainbow trail" },

	-- Signs
	{ Id = "SIGN_CARDBOARD", Name = 'Cardboard "Pa-limos po"', Type = "Sign", Rarity = "Common" },
	{ Id = "SIGN_TORN_CARTON", Name = "Torn carton", Type = "Sign", Rarity = "Common" },
	{ Id = "SIGN_NOTEBOOK_PAGE", Name = "Notebook page", Type = "Sign", Rarity = "Common" },
	{ Id = "SIGN_PAPER_PLATE", Name = "Paper plate sign", Type = "Sign", Rarity = "Common" },
	{ Id = "SIGN_PLYWOOD", Name = "Plywood sign", Type = "Sign", Rarity = "Uncommon" },
	{ Id = "SIGN_WHITEBOARD", Name = "Whiteboard sign", Type = "Sign", Rarity = "Uncommon" },
	{ Id = "SIGN_LAMINATED", Name = "Laminated sign", Type = "Sign", Rarity = "Uncommon" },
	{ Id = "SIGN_TARP", Name = "Tarp sign", Type = "Sign", Rarity = "Rare" },
	{ Id = "SIGN_LIGHT_BOX", Name = "Light-box sign", Type = "Sign", Rarity = "Rare" },
	{ Id = "SIGN_LED_SCROLL", Name = "LED scrolling sign", Type = "Sign", Rarity = "Rare" },
	{ Id = "SIGN_GLOWING_HEART", Name = "Glowing heart sign", Type = "Sign", Rarity = "Epic" },
	{ Id = "SIGN_ANIMATED_SCREEN", Name = "Animated screen sign", Type = "Sign", Rarity = "Epic" },
	{ Id = "SIGN_GOLDEN_FRAME", Name = "Golden frame sign", Type = "Sign", Rarity = "Legendary", Aura = "Spotlight" },
	{ Id = "SIGN_BANDERITAS", Name = "Banderitas sign", Type = "Sign", Rarity = "Legendary", Aura = "Fiesta confetti" },
	{ Id = "SIGN_SARIMANOK", Name = "Sarimanok sign", Type = "Sign", Rarity = "Mythic", Aura = "Glowing sarimanok spirit" },

	-- Kalye Pass exclusives (premium track only, never in boxes). Season 1: Pasko.
	{ Id = "SIGN_PAROL_S1", Name = "Parol sign", Type = "Sign", Rarity = "Legendary", Aura = "Parol lights", Exclusive = "Pass1" },
	{ Id = "WIPER_TINSEL_S1", Name = "Tinsel wiper", Type = "Wiper", Rarity = "Legendary", Aura = "Christmas sparkle", Exclusive = "Pass1" },
	{ Id = "DRUM_BELEN_S1", Name = "Belen drum", Type = "Drum", Rarity = "Legendary", Aura = "Falling star", Exclusive = "Pass1" },
}

local byId: { [string]: ItemTemplate } = {}
for _, item in list do
	assert(byId[item.Id] == nil, "duplicate item id " .. item.Id)
	assert(rarities[item.Rarity], "unknown rarity on " .. item.Id)
	byId[item.Id] = item
end

return {
	List = list,
	ById = byId,
	Rarities = rarities,
	RarityList = rarityList,
	StarterItems = { "DRUM_PAINT_BUCKET", "SIGN_CARDBOARD" },
}
