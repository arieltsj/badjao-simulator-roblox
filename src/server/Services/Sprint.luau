--!strict
-- Sprint. The client only says whether the player is holding Sprint; the server decides the speed,
-- so a client can't give itself extra speed. Sprinting while moving drains Hunger faster (Survival
-- reads the Sprinting attribute). No sprinting while knocked out, busy, seated, or too hungry.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Sprint = {}

local cfg = Stats.Sprint
local wants: { [Player]: boolean } = {}
local warned: { [Player]: number } = {}

local function update(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local data = PlayerData.Get(player)
	local blocked = player:GetAttribute("KnockedOut") or player:GetAttribute("Busy") or humanoid.Sit
		or player:GetAttribute("Drumming")
	local tooHungry = data ~= nil and data.Hunger < cfg.MinHunger
	local sprinting = wants[player] == true and not blocked and not tooHungry and data ~= nil

	if wants[player] and tooHungry and os.clock() - (warned[player] or 0) > 8 then
		warned[player] = os.clock()
		Remotes.Notify:FireClient(player, "Too hungry to run. Eat something first.", "bad")
	end

	local speed = if player:GetAttribute("Drumming") then 0 elseif sprinting then cfg.SprintSpeed else cfg.WalkSpeed
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
	local moving = sprinting and humanoid.MoveDirection.Magnitude > 0.1
	if (player:GetAttribute("Sprinting") == true) ~= moving then
		player:SetAttribute("Sprinting", moving or nil)
	end
end

function Sprint.OnPlayerRemoving(player: Player)
	wants[player] = nil
	warned[player] = nil
end

function Sprint.Init()
	Remotes.Sprint.OnServerEvent:Connect(function(player, on)
		if type(on) ~= "boolean" then
			return
		end
		wants[player] = on or nil
		update(player)
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			for _, player in Players:GetPlayers() do
				update(player)
			end
		end
	end)
end

return Sprint
