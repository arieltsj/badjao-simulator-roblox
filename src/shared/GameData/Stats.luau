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

-- Reviving a fainted (Gutom) player: hold the prompt on them to feed them one food from your own bag.
-- The cheapest food in the bag is used. They wake with at least that food's Hunger.
Stats.Revive = {
	HoldSeconds = 2,
	MaxDistance = 10,
	XP = 20,
	-- Honor (Stats.Honor.Changes.Revive) only once per helper/fainted pair in this window, and never while
	-- the fainted player is on a Gutom streak (fainting on purpose to farm Honor).
	PairHonorCooldown = 10 * 60,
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
	-- At exactly 0 (empty): pay drops further and wandering NPCs step around you.
	EmptyPayout = 0.15,
	EmptyAvoidRadius = 7, -- studs: wandering NPCs keep this far from a player at 0 Hygiene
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
	if hygiene <= 0 then
		return Stats.Hygiene.EmptyPayout
	end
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
	-- User ruling: Sad Jaw blocks drums. The GDD's slower walk isn't applied (WalkSpeedMultiplier is unused).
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
		PayRespect = 2, -- at a hero's memorial (Rene's statue in the Plaza), once per cooldown
		SpitNPC = -10,
		PickpocketSuccess = -15,
		PickpocketFail = -20,
		StealKnockedOut = -25,
		SpitPolice = -30,
	},
}

-- Display names for titles. Kept here so they can be renamed in one place if moderation requires it.
Stats.Titles = {
	Good = "Good Jaw",
	Neutral = "Baguhan",
	Bad = "Bad Jaw",
	Sad = "Sad Jaw",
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
