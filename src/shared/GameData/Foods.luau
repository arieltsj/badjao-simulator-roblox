--!strict
-- Food table from the GDD (Player stats > Hunger). Prices in coins.

export type Mood = "Sad" | "Neutral" | "Happy"
export type Food = {
	Id: string,
	Name: string,
	Price: number?, -- nil = cannot be bought (scavenged only)
	Hunger: number,
	Mood: Mood,
}

local list: { Food } = {
	{ Id = "Pagpag", Name = "Pagpag", Price = 2, Hunger = 10, Mood = "Sad" },
	{ Id = "RottenBread", Name = "Rotten bread", Price = nil, Hunger = 8, Mood = "Sad" },
	{ Id = "DayOldPandesal", Name = "Day-old pandesal", Price = 5, Hunger = 15, Mood = "Neutral" },
	{ Id = "Pandesal", Name = "Pandesal", Price = 10, Hunger = 20, Mood = "Neutral" },
	{ Id = "KwekKwek", Name = "Kwek-kwek", Price = 20, Hunger = 30, Mood = "Neutral" },
	{ Id = "Lugaw", Name = "Lugaw", Price = 30, Hunger = 40, Mood = "Happy" },
	{ Id = "Silog", Name = "Silog meal", Price = 60, Hunger = 60, Mood = "Happy" },
	{ Id = "FastFood", Name = "Fast food meal", Price = 120, Hunger = 90, Mood = "Happy" },
	-- shop-specific menus (each shop's list in Shops.luau should match what the place is)
	{ Id = "Fishball", Name = "Fishball (10 pcs)", Price = 10, Hunger = 12, Mood = "Neutral" },
	{ Id = "Crackers", Name = "Crackers", Price = 8, Hunger = 10, Mood = "Neutral" },
	{ Id = "CupNoodles", Name = "Cup noodles", Price = 25, Hunger = 30, Mood = "Neutral" },
	{ Id = "Siopao", Name = "Siopao", Price = 35, Hunger = 35, Mood = "Happy" },
	{ Id = "UlamRice", Name = "Ulam + kanin", Price = 50, Hunger = 55, Mood = "Happy" },
	{ Id = "Burger", Name = "Bida Burger", Price = 45, Hunger = 35, Mood = "Happy" },
	{ Id = "Fries", Name = "Cheesy fries", Price = 35, Hunger = 25, Mood = "Happy" },
	{ Id = "BurgerMeal", Name = "Burger meal (burger, fries, drink)", Price = 99, Hunger = 70, Mood = "Happy" },
}

local byId: { [string]: Food } = {}
for _, food in list do
	byId[food.Id] = food
end

return {
	List = list,
	ById = byId,
	FoodBagSlots = 10, -- distinct stacks; VIP gets Config.VIP.FoodBagSlots
	StackSize = 10,
}
