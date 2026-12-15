--!strict
-- Hall of Fame: all-time top 10 boards in the Barangay Hall (parts tagged HallOfFameBoard, attribute Stat).
-- Saved stats LifetimeCoins and LifetimeHonor (PlayerData) are copied into one OrderedDataStore per stat,
-- keyed tostring(UserId) so automated right-to-be-forgotten deletion can match it. The same stores can be
-- registered in Creator Hub as the experience's Friends/Global leaderboard.
-- Writes: on join (so every player has an entry), every minute when the value changed, and on leave.
-- Reads: top 10 every minute; players in this server are merged in so the boards are never stale for them.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")

local PlayerData = require(script.Parent.PlayerData)

local STATS = { "LifetimeCoins", "LifetimeHonor" }
local TOP = 10
local INTERVAL = 60

local HallOfFame = {}

local stores: { [string]: OrderedDataStore } = {}
local written: { [Player]: { [string]: number } } = {} -- last value saved per stat
local top: { [string]: { { UserId: number, Value: number } } } = {} -- last good read per stat
local names: { [number]: string } = {}

local function storeFor(stat: string): OrderedDataStore
	local store = stores[stat]
	if not store then
		store = DataStoreService:GetOrderedDataStore("HallOfFame_" .. stat .. "_v1")
		stores[stat] = store
	end
	return store
end

local function valueOf(player: Player, stat: string): number?
	local data = PlayerData.Get(player)
	local value = data and (data :: any)[stat]
	return if type(value) == "number" then math.floor(value) else nil
end

-- Saves the player's stats that changed since the last write. Values are read before any yield.
local function push(player: Player, force: boolean?)
	local last = written[player]
	if not last then
		return
	end
	local pending = {}
	for _, stat in STATS do
		local value = valueOf(player, stat)
		if value and (force or last[stat] ~= value) then
			pending[stat] = value
		end
	end
	for stat, value in pending do
		local ok, err = pcall(function()
			storeFor(stat):SetAsync(tostring(player.UserId), value)
		end)
		if ok then
			last[stat] = value
		else
			warn("[HallOfFame] save", stat, player.UserId, err)
		end
	end
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.DisplayName
	end
	return names[userId] or "???"
end

local function fetchNames(userIds: { number })
	local missing = {}
	for _, id in userIds do
		if not names[id] and not Players:GetPlayerByUserId(id) and id > 0 then
			table.insert(missing, id)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok then
		for _, info in infos do
			names[info.Id] = info.DisplayName
		end
	end
end

local function comma(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (formatted:gsub("^,", ""))
end

-- The saved top list plus everyone in this server, best first.
local function ranking(stat: string): { { UserId: number, Value: number } }
	local byId: { [number]: number } = {}
	for _, entry in top[stat] or {} do
		byId[entry.UserId] = entry.Value
	end
	for _, player in Players:GetPlayers() do
		local value = valueOf(player, stat)
		if value then
			byId[player.UserId] = math.max(byId[player.UserId] or 0, value)
		end
	end
	local list = {}
	for userId, value in byId do
		if value > 0 then
			table.insert(list, { UserId = userId, Value = value })
		end
	end
	table.sort(list, function(a, b)
		return a.Value > b.Value
	end)
	return list
end

local function read(stat: string)
	local ok, result = pcall(function()
		local page = storeFor(stat):GetSortedAsync(false, TOP):GetCurrentPage()
		local list = {}
		for _, entry in page do
			local userId = tonumber(entry.key)
			if userId then
				table.insert(list, { UserId = userId, Value = entry.value })
			end
		end
		return list
	end)
	if ok then
		top[stat] = result
	else
		warn("[HallOfFame] read", stat, result) -- keep the last good list
	end
end

local function render()
	local ranked: { [string]: { { UserId: number, Value: number } } } = {}
	local ids = {}
	for _, stat in STATS do
		ranked[stat] = ranking(stat)
		for i = 1, math.min(TOP, #ranked[stat]) do
			table.insert(ids, ranked[stat][i].UserId)
		end
	end
	fetchNames(ids)
	for _, board in CollectionService:GetTagged("HallOfFameBoard") do
		local list = ranked[board:GetAttribute("Stat") :: string]
		local gui = board:FindFirstChild("Leaderboard")
		if list and gui then
			for i = 1, TOP do
				local row = gui:FindFirstChild("Row" .. i)
				local entry = list[i]
				if row then
					local nameLabel = row:FindFirstChild("Name") :: TextLabel?
					local valueLabel = row:FindFirstChild("Value") :: TextLabel?
					if nameLabel then
						nameLabel.Text = if entry then `{i}.  {nameOf(entry.UserId)}` else `{i}.  ---`
					end
					if valueLabel then
						valueLabel.Text = if entry then comma(entry.Value) else ""
					end
				end
			end
		end
	end
end

local function refresh()
	for _, player in Players:GetPlayers() do
		push(player)
	end
	for _, stat in STATS do
		read(stat)
	end
	render()
end

function HallOfFame.OnPlayerAdded(player: Player)
	written[player] = {}
	task.spawn(function()
		push(player, true) -- a default entry even at 0
		render()
	end)
end

function HallOfFame.OnPlayerRemoving(player: Player)
	-- Snapshot now: the profile is released right after this returns.
	local last = written[player]
	if not last then
		return
	end
	local snapshot = {}
	for _, stat in STATS do
		local value = valueOf(player, stat)
		if value and last[stat] ~= value then
			snapshot[stat] = value
		end
	end
	written[player] = nil
	task.spawn(function()
		for stat, value in snapshot do
			pcall(function()
				storeFor(stat):SetAsync(tostring(player.UserId), value)
			end)
		end
	end)
end

function HallOfFame.DebugRefresh(): string
	refresh()
	local parts = {}
	for _, stat in STATS do
		table.insert(parts, `{stat}: {#(top[stat] or {})} saved`)
	end
	return table.concat(parts, ", ")
end

function HallOfFame.Init()
	task.spawn(function()
		while true do
			refresh()
			task.wait(INTERVAL)
		end
	end)
end

return HallOfFame
