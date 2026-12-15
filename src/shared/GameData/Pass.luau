--!strict
-- Kalye Pass (the GDD's Battlepass): a 30-day season with 50 tiers on a free and a premium track.
-- Tiers come from Pass Points, earned by finishing daily and weekly quests.
-- Premium is a developer product (Config.Products.KalyePass) bought once per season.
--
-- Pacing: daily quests give 3 x 50 = 150 points a day and weekly quests 3 x 200 = 600 a week,
-- about 7,100 points in a 30-day season. Tier 50 needs 4,900, so a player who does most quests
-- on most days finishes the pass in about three weeks.

export type Reward = {
	Kind: "Coins" | "Tickets" | "Box" | "Item" | "XPBoost",
	Amount: number?, -- coins, tickets, boxes, or boost minutes
	BoxId: string?,
	TemplateId: string?,
}

export type Tier = { Free: Reward?, Premium: Reward? }

export type QuestDef = {
	Id: string,
	Text: string, -- "{n}" is replaced by the goal
	Track: string, -- event name passed to Quests.Track
	Goal: number,
	MinLevel: number?,
}

local Items = require(script.Parent.Items)

local Pass = {}

Pass.Tiers = 50
Pass.PointsPerTier = 100
Pass.SeasonDays = 30
-- Season 1 starts 2026-12-01 00:00 UTC; each season is SeasonDays long.
Pass.SeasonEpoch = 1796083200
Pass.Seasons = {
	[1] = { Name = "Pasko", Exclusive = "Pass1" },
}
-- Shown for seasons not listed above (rewards fall back to non-exclusive ones).
Pass.DefaultSeason = { Name = "Kalye", Exclusive = nil :: string? }

Pass.DailyQuests = 3
Pass.WeeklyQuests = 3
Pass.DailyPoints = 50
Pass.WeeklyPoints = 200

function Pass.SeasonAt(t: number): number
	return math.floor((t - Pass.SeasonEpoch) / (Pass.SeasonDays * 86400)) + 1
end

function Pass.SeasonEnds(season: number): number
	return Pass.SeasonEpoch + season * Pass.SeasonDays * 86400
end

function Pass.SeasonInfo(season: number)
	return Pass.Seasons[season] or Pass.DefaultSeason
end

-- Day and week numbers (UTC) used to roll quests over.
function Pass.DayAt(t: number): number
	return math.floor(t / 86400)
end

function Pass.WeekAt(t: number): number
	return math.floor((t / 86400 + 3) / 7) -- weeks start on Monday 00:00 UTC
end

function Pass.TierFor(points: number): number
	return math.min(Pass.Tiers, math.floor(points / Pass.PointsPerTier))
end

-- Rewards per tier. Exclusive items are filled in per season by Pass.RewardFor.
local EXCLUSIVE_TIERS = { [10] = "Sign", [30] = "Wiper", [50] = "Drum" }

function Pass.RewardFor(season: number, tier: number, track: "Free" | "Premium"): Reward?
	if track == "Free" then
		if tier % 10 == 0 then
			return { Kind = "Box", BoxId = "Kalye", Amount = 1 }
		elseif tier % 5 == 0 then
			return { Kind = "Tickets", Amount = 1 }
		elseif tier % 2 == 1 then
			return { Kind = "Coins", Amount = 25 }
		end
		return nil
	end
	local slot = EXCLUSIVE_TIERS[tier]
	if slot then
		local exclusive = Pass.SeasonInfo(season).Exclusive
		if exclusive then
			for _, item in Items.List do
				if item.Exclusive == exclusive and item.Type == slot then
					return { Kind = "Item", TemplateId = item.Id }
				end
			end
		end
		return { Kind = "Box", BoxId = if slot == "Drum" then "Tambol" elseif slot == "Wiper" then "Kotse" else "Karatula", Amount = 1 }
	end
	if tier % 10 == 5 then
		return { Kind = "XPBoost", Amount = 30 }
	elseif tier % 3 == 0 then
		return { Kind = "Tickets", Amount = 1 }
	elseif tier % 4 == 0 then
		return { Kind = "Box", BoxId = "Kalye", Amount = 1 }
	end
	return { Kind = "Coins", Amount = 60 }
end

function Pass.Describe(reward: Reward?): string
	if not reward then
		return "-"
	end
	if reward.Kind == "Coins" then
		return `{reward.Amount} coins`
	elseif reward.Kind == "Tickets" then
		return if reward.Amount == 1 then "Gacha Ticket" else `{reward.Amount} Gacha Tickets`
	elseif reward.Kind == "Box" then
		return `{reward.BoxId} Box`
	elseif reward.Kind == "XPBoost" then
		return `2x XP ({reward.Amount} min)`
	elseif reward.Kind == "Item" then
		local template = Items.ById[reward.TemplateId or ""]
		return if template then template.Name else tostring(reward.TemplateId)
	end
	return "?"
end

-- Quest pools. Track names are fired from the server (see Quests.Track callers).
-- "Coins" counts coins earned from jobs (amount); the job names count payouts.
Pass.Daily = {
	{ Id = "D_Beg", Text = "Get {n} coin drops from begging", Track = "Begging", Goal = 10 },
	{ Id = "D_Drum", Text = "Get {n} drum payouts", Track = "StreetDrums", Goal = 5 },
	{ Id = "D_Coins", Text = "Earn {n} coins from jobs", Track = "Coins", Goal = 150 },
	{ Id = "D_Trash", Text = "Find coins in the trash {n} times", Track = "Scavenging", Goal = 3 },
	{ Id = "D_Eat", Text = "Eat {n} times", Track = "Eat", Goal = 3 },
	{ Id = "D_Shower", Text = "Take a shower", Track = "Shower", Goal = 1 },
	{ Id = "D_Door", Text = "Get {n} tips at shop doors", Track = "BukasPinto", Goal = 5, MinLevel = 3 },
	{ Id = "D_Wipe", Text = "Wipe {n} windshields", Track = "Wipe", Goal = 5, MinLevel = 10 },
} :: { QuestDef }

Pass.Weekly = {
	{ Id = "W_Coins", Text = "Earn {n} coins from jobs", Track = "Coins", Goal = 1500 },
	{ Id = "W_Drum", Text = "Get {n} drum payouts", Track = "StreetDrums", Goal = 40 },
	{ Id = "W_Beg", Text = "Get {n} coin drops from begging", Track = "Begging", Goal = 80 },
	{ Id = "W_Eat", Text = "Eat {n} times", Track = "Eat", Goal = 20 },
	{ Id = "W_Box", Text = "Open {n} gacha boxes", Track = "OpenBox", Goal = 3 },
	{ Id = "W_Respect", Text = "Pay respect at the memorial {n} times", Track = "PayRespect", Goal = 3 },
	{ Id = "W_Revive", Text = "Revive a fainted player", Track = "Revive", Goal = 1 },
	{ Id = "W_Door", Text = "Get {n} tips at shop doors", Track = "BukasPinto", Goal = 30, MinLevel = 3 },
} :: { QuestDef }

Pass.QuestById = {} :: { [string]: QuestDef }
for _, q in Pass.Daily do
	Pass.QuestById[q.Id] = q
end
for _, q in Pass.Weekly do
	Pass.QuestById[q.Id] = q
end

function Pass.QuestText(q: QuestDef): string
	return (q.Text:gsub("{n}", tostring(q.Goal)))
end

return Pass
