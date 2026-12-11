--!strict
-- Studio-only test hooks. The command bar loads its own copy of modules, so it can't reach live game
-- state directly; instead it calls this BindableFunction, which runs inside the real server scripts:
--
--   game.ServerStorage.DebugCommand:Invoke("set", "Hunger", 1)        -- first player
--   game.ServerStorage.DebugCommand:Invoke("coins", 200)
--   game.ServerStorage.DebugCommand:Invoke("dump")
--
-- Never created in live servers.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local PlayerData = require(script.Parent.PlayerData)

local DebugCommands = {}

local commands: { [string]: (Player, ...any) -> any } = {
	set = function(player, key: string, value: any)
		local data = PlayerData.Get(player) :: any
		data[key] = value
		PlayerData.Sync(player)
		return `{key} = {value}`
	end,
	coins = function(player, amount: number)
		return "overflow " .. PlayerData.AddCoins(player, amount)
	end,
	xp = function(player, amount: number)
		return "levels gained " .. PlayerData.AddXP(player, amount)
	end,
	dump = function(player)
		local data = PlayerData.Get(player) :: any
		local HttpService = game:GetService("HttpService")
		return HttpService:JSONEncode(data)
	end,
}

-- Lets other services register extra commands (e.g. Survival adds "knockout").
function DebugCommands.Register(name: string, fn: (Player, ...any) -> any)
	commands[name] = fn
end

function DebugCommands.Init()
	if not RunService:IsStudio() then
		return
	end
	local fn = Instance.new("BindableFunction")
	fn.Name = "DebugCommand"
	fn.OnInvoke = function(name: string, ...)
		local player = Players:GetPlayers()[1]
		local command = commands[name]
		if not player or not PlayerData.Get(player) then
			return "no loaded player"
		end
		if not command then
			return "unknown command " .. tostring(name)
		end
		return command(player, ...)
	end
	fn.Parent = ServerStorage
end

return DebugCommands
