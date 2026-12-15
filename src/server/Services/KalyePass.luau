--!strict
-- Kalye Pass (Battlepass) and the daily/weekly quests that fill it. Config: GameData/Pass.luau.
--
-- Other services report progress with KalyePass.Track(player, trackName, amount).
-- Finishing a quest adds Pass Points; every Pass.PointsPerTier points is a tier.
-- Free-track rewards can be claimed by everyone; premium needs this season's Kalye Pass
-- (developer product, granted through Monetization.luau -> KalyePass.GrantPremium).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Pass = require(Shared.GameData.Pass)
local Items = require(Shared.GameData.Items)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Inventory = require(script.Parent.Inventory)

local KalyePass = {}

local function pickQuests(pool: { Pass.QuestDef }, count: number, level: number): { PlayerData.QuestState }
	local eligible = {}
	for _, q in pool do
		if (q.MinLevel or 1) <= level then
			table.insert(eligible, q)
		end
	end
	local picked = {}
	while #picked < count and #eligible > 0 do
		local q = table.remove(eligible, math.random(1, #eligible)) :: Pass.QuestDef
		table.insert(picked, { Id = q.Id, Progress = 0, Done = false })
	end
	return picked
end

-- Starts a new season or new quests when their time has come. Returns true if anything changed.
local function rollover(data: PlayerData.Data): boolean
	local now = os.time()
	local changed = false
	local season = Pass.SeasonAt(now)
	if data.Pass.Season ~= season then
		data.Pass = { Season = season, Points = 0, Premium = false, ClaimedFree = {}, ClaimedPremium = {} }
		changed = true
	end
	local day, week = Pass.DayAt(now), Pass.WeekAt(now)
	if data.Quests.Day ~= day then
		data.Quests.Day = day
		data.Quests.Daily = pickQuests(Pass.Daily, Pass.DailyQuests, data.Level)
		changed = true
	end
	if data.Quests.Week ~= week then
		data.Quests.Week = week
		data.Quests.Weekly = pickQuests(Pass.Weekly, Pass.WeeklyQuests, data.Level)
		changed = true
	end
	return changed
end

export type Snapshot = {
	Season: number,
	SeasonName: string,
	SeasonEnds: number,
	Points: number,
	Tier: number,
	Premium: boolean,
	ClaimedFree: { [string]: boolean },
	ClaimedPremium: { [string]: boolean },
	Daily: { PlayerData.QuestState },
	Weekly: { PlayerData.QuestState },
	DailyResets: number,
	WeeklyResets: number,
}

function KalyePass.Snapshot(player: Player): Snapshot?
	local data = PlayerData.Get(player)
	if not data then
		return nil
	end
	rollover(data)
	local now = os.time()
	return {
		Season = data.Pass.Season,
		SeasonName = Pass.SeasonInfo(data.Pass.Season).Name,
		SeasonEnds = Pass.SeasonEnds(data.Pass.Season),
		Points = data.Pass.Points,
		Tier = Pass.TierFor(data.Pass.Points),
		Premium = data.Pass.Premium,
		ClaimedFree = data.Pass.ClaimedFree,
		ClaimedPremium = data.Pass.ClaimedPremium,
		Daily = data.Quests.Daily,
		Weekly = data.Quests.Weekly,
		DailyResets = (Pass.DayAt(now) + 1) * 86400,
		WeeklyResets = ((Pass.WeekAt(now) + 1) * 7 - 3) * 86400,
	}
end

function KalyePass.Push(player: Player)
	local snap = KalyePass.Snapshot(player)
	if snap then
		Remotes.PassChanged:FireClient(player, snap)
		-- The HUD shows a dot on the Pass button while something can be claimed.
		local claimable = false
		for tier = 1, snap.Tier do
			local key = tostring(tier)
			if (Pass.RewardFor(snap.Season, tier, "Free") and not snap.ClaimedFree[key])
				or (snap.Premium and not snap.ClaimedPremium[key]) then
				claimable = true
				break
			end
		end
		player:SetAttribute("PassClaimable", claimable)
	end
end

function KalyePass.AddPoints(player: Player, points: number)
	local data = PlayerData.Get(player)
	if not data or points <= 0 then
		return
	end
	rollover(data)
	local before = Pass.TierFor(data.Pass.Points)
	data.Pass.Points = math.min(data.Pass.Points + points, Pass.Tiers * Pass.PointsPerTier)
	local after = Pass.TierFor(data.Pass.Points)
	if after > before then
		Remotes.Notify:FireClient(player, `Kalye Pass tier {after}! Claim your reward in the Pass menu.`, "good")
	end
	KalyePass.Push(player)
end

-- Reports progress: trackName matches QuestDef.Track ("Coins" with an amount, job names, "Eat", ...).
function KalyePass.Track(player: Player, trackName: string, amount: number?)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local rolled = rollover(data)
	local gained = 0
	local progressed = false
	for _, list in { data.Quests.Daily, data.Quests.Weekly } do
		for _, state in list do
			local def = Pass.QuestById[state.Id]
			if def and def.Track == trackName and not state.Done then
				state.Progress = math.min(def.Goal, state.Progress + (amount or 1))
				progressed = true
				if state.Progress >= def.Goal then
					state.Done = true
					local points = if list == data.Quests.Daily then Pass.DailyPoints else Pass.WeeklyPoints
					gained += points
					Remotes.Notify:FireClient(player, `Quest done: {Pass.QuestText(def)} (+{points} Pass Points)`, "good")
				end
			end
		end
	end
	if gained > 0 then
		KalyePass.AddPoints(player, gained) -- pushes
	elseif progressed or rolled then
		KalyePass.Push(player)
	end
end

local function grant(player: Player, data: PlayerData.Data, reward: Pass.Reward): string
	if reward.Kind == "Coins" then
		data.Bank += reward.Amount or 0 -- straight to the Coin Bank, so a full holder never wastes it
		PlayerData.Sync(player)
		return `+{reward.Amount} coins (in your Coin Bank)`
	elseif reward.Kind == "Tickets" then
		data.Tickets += reward.Amount or 1
		PlayerData.Sync(player)
		return `+{reward.Amount or 1} Gacha Ticket`
	elseif reward.Kind == "Box" then
		PlayerData.AddBox(player, reward.BoxId :: string, reward.Amount or 1)
		Inventory.Push(player)
		return `{reward.BoxId} Box added to your Bag`
	elseif reward.Kind == "XPBoost" then
		data.XPBoostUntil = math.max(data.XPBoostUntil, os.time()) + (reward.Amount or 30) * 60
		PlayerData.Sync(player)
		return `2x XP for {reward.Amount} minutes!`
	elseif reward.Kind == "Item" then
		local templateId = reward.TemplateId :: string
		local template = Items.ById[templateId]
		if template and not PlayerData.OwnsTemplate(player, templateId) then
			local itemId = PlayerData.AddItem(player, templateId, "battlepass")
			local equipped = data.Equipped :: any
			if itemId and not equipped[template.Type] then
				equipped[template.Type] = itemId
			end
		end
		Inventory.Push(player)
		return `{if template then template.Name else templateId} added to your collection!`
	end
	return ""
end

function KalyePass.Claim(player: Player, tier: unknown, track: unknown): (boolean, string)
	local data = PlayerData.Get(player)
	if not data or type(tier) ~= "number" or (track ~= "Free" and track ~= "Premium") then
		return false, "Invalid request."
	end
	rollover(data)
	tier = math.floor(tier :: number)
	if (tier :: number) < 1 or (tier :: number) > Pass.TierFor(data.Pass.Points) then
		return false, "You haven't reached that tier yet."
	end
	if track == "Premium" and not data.Pass.Premium then
		return false, "Get the Kalye Pass to claim premium rewards."
	end
	local claimed = if track == "Free" then data.Pass.ClaimedFree else data.Pass.ClaimedPremium
	local key = tostring(tier)
	if claimed[key] then
		return false, "Already claimed."
	end
	local reward = Pass.RewardFor(data.Pass.Season, tier :: number, track :: any)
	if not reward then
		return false, "No reward on that tier."
	end
	claimed[key] = true
	local message = grant(player, data, reward)
	KalyePass.Push(player)
	return true, message
end

-- Called by Monetization after a KalyePass purchase. Must not yield.
function KalyePass.GrantPremium(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	rollover(data)
	data.Pass.Premium = true
	Remotes.Notify:FireClient(player, "Kalye Pass unlocked! Claim your premium rewards.", "good")
	task.defer(KalyePass.Push, player)
end

function KalyePass.HasPremium(player: Player): boolean
	local data = PlayerData.Get(player)
	return data ~= nil and data.Pass.Season == Pass.SeasonAt(os.time()) and data.Pass.Premium
end

function KalyePass.OnPlayerAdded(player: Player)
	KalyePass.Push(player)
end

function KalyePass.Init()
	Remotes.GetPass.OnServerInvoke = function(player)
		return KalyePass.Snapshot(player)
	end
	Remotes.ClaimPassReward.OnServerInvoke = KalyePass.Claim
	-- Quests and seasons roll over at UTC midnight even for players who stay online.
	task.spawn(function()
		while true do
			task.wait(30)
			for _, player in Players:GetPlayers() do
				local data = PlayerData.Get(player)
				if data and rollover(data) then
					KalyePass.Push(player)
				end
			end
		end
	end)
end

return KalyePass
