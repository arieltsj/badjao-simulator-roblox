--!strict
-- Subtle background music: a shuffled playlist of chill tracks from Roblox's licensed APM library.
-- Fades out while you play the drums and dips while someone nearby is drumming, so street
-- drums always carry the beat.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local PLAYLIST = {
	"rbxassetid://9046862941", -- Sunset Chill (Bed Version), APM
	"rbxassetid://9046863253", -- Poolside, APM
	"rbxassetid://1842601084", -- Twilight Beach, APM
	"rbxassetid://9046863579", -- City Lights, APM
}
local VOLUME = 0.3
local NEAR_DRUMS = 70 -- studs: another drummer this close dips the music
local NEAR_DRUM_SHARE = 0.35 -- volume share kept while someone nearby drums
local FADE_PER_SECOND = 0.6

local folder = Instance.new("Folder")
folder.Name = "BackgroundMusic"
folder.Parent = player:WaitForChild("PlayerScripts")

local audio = Instance.new("AudioPlayer")
audio.Volume = 0
audio.Parent = folder
local output = Instance.new("AudioDeviceOutput")
output.Parent = folder
local wire = Instance.new("Wire")
wire.SourceInstance = audio
wire.TargetInstance = output
wire.Parent = folder

-- Shuffled order, reshuffled each time it runs out (never the same track twice in a row).
local order: { string } = {}
local last: string? = nil
local function nextTrack(): string
	if #order == 0 then
		order = table.clone(PLAYLIST)
		for i = #order, 2, -1 do
			local j = math.random(1, i)
			order[i], order[j] = order[j], order[i]
		end
		if order[#order] == last and #order > 1 then
			order[1], order[#order] = order[#order], order[1]
		end
	end
	last = table.remove(order) :: string
	return last :: string
end

local function play()
	audio.Asset = nextTrack()
	local waited = 0
	while not audio.IsReady and waited < 10 do
		waited += task.wait(0.2)
	end
	audio.TimePosition = 0
	audio:Play()
end

audio.Ended:Connect(function()
	task.wait(2) -- a short breath between songs
	play()
end)
task.spawn(play)

local function targetVolume(): number
	if player:GetAttribute("Drumming") then
		return 0
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		for _, other in Players:GetPlayers() do
			if other ~= player and other:GetAttribute("Drumming") then
				local theirs = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if theirs and (theirs.Position - root.Position).Magnitude < NEAR_DRUMS then
					return VOLUME * NEAR_DRUM_SHARE
				end
			end
		end
	end
	return VOLUME
end

local target = VOLUME
local checkAt = 0
RunService.Heartbeat:Connect(function(dt)
	if os.clock() >= checkAt then
		checkAt = os.clock() + 0.5
		target = targetVolume()
	end
	local v = audio.Volume
	if v < target then
		audio.Volume = math.min(target, v + FADE_PER_SECOND * VOLUME * dt)
	elseif v > target then
		audio.Volume = math.max(target, v - FADE_PER_SECOND * VOLUME * dt * 2)
	end
end)
