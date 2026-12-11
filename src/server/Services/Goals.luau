--!strict
-- New-player goals and the onboarding analytics funnel, built on the same step list.
-- The client's goal tracker reads the "Goal" Player attribute (the next step's number, 0 when done).
--
-- Steps only advance in order, so the funnel never auto-completes a step the player skipped.
-- Each step is a state check ("has this ever happened?"), so doing things early still counts once
-- the player gets there. Never renumber steps: append new ones, the dashboard keeps history per number.

local Players = game:GetService("Players")

local PlayerData = require(script.Parent.PlayerData)
local Analytics = require(script.Parent.Analytics)

type Data = PlayerData.Data
type Step = { Name: string, Done: (Player, Data) -> boolean }

local function first(key: string): (Player, Data) -> boolean
	return function(_, data)
		return data.Firsts[key] == true
	end
end

local STEPS: { Step } = {
	{ Name = "Player Joined", Done = function() return true end },
	{
		Name = "Reached Plaza",
		Done = function(player, data)
			return data.Firsts.Plaza == true or player:GetAttribute("InBegZone") == true
		end,
	},
	{ Name = "Started Begging", Done = first("Begged") },
	{ Name = "First Coins From Begging", Done = first("BegCoins") },
	{ Name = "Reached Level 2", Done = function(_, data) return data.Level >= 2 end },
	{ Name = "Reached Level 3 (Bukas Pinto)", Done = function(_, data) return data.Level >= 3 end },
	{ Name = "First Bukas Pinto Customer", Done = first("Door") },
	{ Name = "First Coins Banked", Done = function(_, data) return data.Firsts.Banked == true or data.Bank > 0 end },
}

local FIRST_JOB_STEP = 6

local Goals = {}

-- Records a one-time milestone (e.g. "Begged", "BegCoins", "Door", "Banked").
function Goals.Mark(player: Player, key: string)
	local data = PlayerData.Get(player)
	if data and not data.Firsts[key] then
		data.Firsts[key] = true
	end
end

local function advance(player: Player, data: Data)
	while data.Onboarding < #STEPS and STEPS[data.Onboarding + 1].Done(player, data) do
		data.Onboarding += 1
		Analytics.OnboardingStep(player, data.Onboarding, STEPS[data.Onboarding].Name)
		if data.Onboarding == FIRST_JOB_STEP then
			-- The playtest gate: a new player should unlock their first job in under 10 minutes.
			local minutes = math.floor(data.PlaySeconds / 6) / 10
			Analytics.Custom(player, "FirstJobUnlocked", minutes)
		end
	end
	local nextStep = if data.Onboarding >= #STEPS then 0 else data.Onboarding + 1
	if player:GetAttribute("Goal") ~= nextStep then
		player:SetAttribute("Goal", nextStep)
	end
end

function Goals.Init()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = PlayerData.Get(player)
				if data then
					data.PlaySeconds += 1
					if player:GetAttribute("InBegZone") then
						data.Firsts.Plaza = true
					end
					advance(player, data)
				end
			end
		end
	end)
end

return Goals
