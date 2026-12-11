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
