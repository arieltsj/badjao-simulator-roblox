--!strict
-- Day-night cycle, server side: sets the shared clock's epoch (workspace attribute DayEpoch) and keeps
-- workspace attributes ClockHour (whole hour, 0..23) and IsNight up to date for future features
-- (night events, NPC counts, shop hours). Clients compute the exact time and the look themselves
-- (DayNight.client.luau), so nothing is sent per frame. Nothing in gameplay changes at night yet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DayNight = require(ReplicatedStorage.Shared.DayNight)

local Service = {}

local TAG = "NightLight"
-- Models whose own lights (not ceiling lights) are outdoor lights that follow the clock.
local LIGHT_HOSTS = {
	Simbahan = true, Court3v3 = true, Kiosko = true, PublicRestroom = true, GrandFountain = true,
	EventStage = true, GoldenStreetStage = true, Bantayog = true,
}

local function insideHost(inst: Instance): boolean
	local a: Instance? = inst
	while a and a ~= workspace do
		if LIGHT_HOSTS[a.Name] then
			return true
		end
		a = a.Parent
	end
	return false
end

-- Tags the outdoor lights so rebuilt areas never need a manual pass: lamp/stage bulbs, string-light
-- bulbs and bollard caps (the part glows, its lights follow), sign board lights and the lights of the
-- LIGHT_HOSTS models. Indoor CeilingLights and vehicle lights stay on all the time.
local function tagNightLights()
	for _, d in workspace:GetDescendants() do
		local host = d.Parent
		if d:IsA("BasePart") then
			if d.Name == "Bulb"
				or (host and (host.Name == "StringLights" or host.Name == "Bollard") and d.Material == Enum.Material.Neon)
			then
				d:AddTag(TAG)
			end
		elseif d:IsA("Light") and host and host.Name ~= "CeilingLight" and not host:HasTag(TAG) then
			if host.Name == "Board" or insideHost(host) then
				d:AddTag(TAG)
			end
		end
	end
end

-- Moves the clock to `clock` (0..24) for everyone, by shifting the epoch.
function Service.SetClock(clock: number)
	workspace:SetAttribute("DayEpoch", workspace:GetServerTimeNow() - DayNight.PhaseFromClock(clock))
end

function Service.Init()
	Service.SetClock(DayNight.StartClock)
	tagNightLights()
	task.spawn(function()
		while true do
			local clock = DayNight.Clock()
			workspace:SetAttribute("ClockHour", math.floor(clock))
			workspace:SetAttribute("IsNight", DayNight.IsNight(clock))
			task.wait(1)
		end
	end)
end

return Service
