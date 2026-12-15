--!strict
-- Day-night cycle, client side: moves the sun and blends the lighting look from the shared clock
-- (Shared.DayNight), and switches the outdoor lights. Parts and lights tagged NightLight are on from
-- dusk to dawn: a tagged part glows (Neon) and its child lights shine; by day it's plain plastic with
-- its lights off. Indoor ceiling lights aren't tagged, so lit rooms glow through their windows at night.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local DayNight = require(game:GetService("ReplicatedStorage").Shared.DayNight)

local TAG = "NightLight"
local UPDATE_EVERY = 0.1 -- seconds between lighting updates (the sun moves ~0.005 h per step)

local lightsOn: boolean? = nil

local function setLight(inst: Instance, on: boolean)
	if inst:IsA("Light") then
		inst.Enabled = on
	elseif inst:IsA("BasePart") then
		inst.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		for _, child in inst:GetChildren() do
			if child:IsA("Light") then
				child.Enabled = on
			end
		end
	end
end

local function switchAll(on: boolean)
	lightsOn = on
	local all = CollectionService:GetTagged(TAG)
	-- a little stagger, so the town lights up over a couple of seconds instead of all at once
	task.spawn(function()
		local rng = Random.new()
		for i, inst in all do
			if lightsOn ~= on then
				return -- switched back meanwhile
			end
			if inst.Parent then
				setLight(inst, on)
			end
			if i % 60 == 0 then
				task.wait(rng:NextNumber(0.02, 0.08))
			end
		end
	end)
end

-- Parts streaming in get the current state.
CollectionService:GetInstanceAddedSignal(TAG):Connect(function(inst)
	if lightsOn ~= nil then
		setLight(inst, lightsOn)
	end
end)

local elapsed = UPDATE_EVERY
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < UPDATE_EVERY then
		return
	end
	elapsed = 0
	local clock = DayNight.Clock()
	DayNight.Apply(Lighting, clock)
	local night = DayNight.IsNight(clock)
	if night ~= lightsOn then
		switchAll(night)
	end
end)
