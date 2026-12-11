--!strict
-- Survival stats, Honor and titles from the GDD. All values are playtest starting points.

local Stats = {}

Stats.Hunger = {
	Max = 100,
	SecondsToEmpty = 25 * 60, -- normal play
	ActiveJobMultiplier = 1.5, -- drums, wiping
	KnockoutSeconds = 12,
	WakeUpHunger = 15,
	GutomStreak = { Count = 3, WindowSeconds = 30 * 60, KnockoutSeconds = 20 },
}

-- Sprint: hold Shift / L3 / the Run button. Costs extra Hunger while you are actually moving.
Stats.Sprint = {
	WalkSpeed = 16,
	SprintSpeed = 24,
	HungerMultiplier = 3, -- hunger drains this many times faster while sprinting
	MinHunger = 15, -- too hungry to run below this
}

Stats.Hygiene = {
	Max = 100,
	SecondsToEmpty = 60 * 60, -- "drains slowly"; tune in playtest
	ScavengeCost = 10,
	SpitCost = 5,
	PosoMax = 60, -- public water pump restores up to this
	GuardBlockBelow = 40,
	-- Lowest threshold first; payout multiplier for NPC giving.
	PayoutBands = {
		{ Min = 0, Payout = 0.30, Flies = true },
		{ Min = 20, Payout = 0.50 },
		{ Min = 40, Payout = 0.70 },
		{ Min = 60, Payout = 0.85 },
		{ Min = 80, Payout = 1.00 },
	},
}

function Stats.HygienePayout(hygiene: number): number
	local payout = Stats.Hygiene.PayoutBands[1].Payout
	for _, band in Stats.Hygiene.PayoutBands do
		if hygiene >= band.Min then
			payout = band.Payout
		end
	end
	return payout
end

Stats.Mood = {
	SadFoodsInARow = 3,
	Sadjao = { WalkSpeedMultiplier = 0.9, SympathyBonus = 0.15, DrumsDisabled = true },
}

Stats.Honor = {
	Min = -1000,
	Max = 1000,
	GoodjaoAt = 100,
	BadjaoAt = -100,
	Changes = {
		Revive = 15,
		FeedStray = 5,
		DoorService = 1,
		SpitNPC = -10,
		PickpocketSuccess = -15,
		PickpocketFail = -20,
		StealKnockedOut = -25,
		SpitPolice = -30,
	},
}

-- Display names for titles. Kept here so they can be renamed in one place if moderation requires it.
Stats.Titles = {
	Good = "Goodjao",
	Neutral = "Baguhan",
	Bad = "Badjao",
	Sad = "Sadjao",
}

function Stats.TitleFor(honor: number, mood: string): string
	if mood == "Sad" then
		return Stats.Titles.Sad
	elseif honor >= Stats.Honor.GoodjaoAt then
		return Stats.Titles.Good
	elseif honor <= Stats.Honor.BadjaoAt then
		return Stats.Titles.Bad
	end
	return Stats.Titles.Neutral
end

return Stats
