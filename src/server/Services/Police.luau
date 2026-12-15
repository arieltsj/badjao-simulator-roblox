--!strict
-- Police officers (Jobs.Police): patrol the busy districts and chase Wanted players (Crime.MakeWanted).
-- A catch takes back the coins stolen while Wanted (up to what the player carries; they're removed from
-- the game, not returned to the victim) and holds the player in place for a few seconds.
-- Players get away by outrunning them (sprint), by staying out of sight until the Wanted time runs out,
-- or by stepping into a SafeZone (home, a shop, the Plaza), which police won't follow into. They never
-- patrol or chase in the slums (Jobs.Police.NoChaseZones).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")

local Shared = ReplicatedStorage.Shared
local Jobs = require(Shared.GameData.Jobs)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local NPCs = require(script.Parent.NPCs)
local Crime = require(script.Parent.Crime)
local Survival = require(script.Parent.Survival)
local Analytics = require(script.Parent.Analytics)

local Police = {}

local cfg = Jobs.Police
local FLAT = Vector3.new(1, 0, 1)
local OWNER = "Police"

type Officer = { NPC: NPCs.NPC, Target: Player?, Busy: boolean }
local officers: { Officer } = {}
local chasedBy: { [Player]: Officer } = {}
local detained: { [Player]: boolean } = {}

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function pick<T>(list: { T }): T
	return list[math.random(1, #list)]
end

local function say(officer: Officer, text: string)
	Remotes.GuardSay:FireAllClients(officer.NPC.Model, text)
end

-- Police don't go into the slums (Jobs.Police.NoChaseZones).
local function inNoChaseZone(pos: Vector3): boolean
	for _, r in cfg.NoChaseZones do
		if pos.X >= r.Min.X and pos.X <= r.Max.X and pos.Z >= r.Min.Y and pos.Z <= r.Max.Y then
			return true
		end
	end
	return false
end

local function canSee(officer: Officer, player: Player, root: BasePart): boolean
	local from = officer.NPC.Root.Position + Vector3.new(0, 1.5, 0)
	sight.FilterDescendantsInstances = { officer.NPC.Model, player.Character :: Instance }
	return workspace:Raycast(from, root.Position - from, sight) == nil
end

------------------------------------------------------------------ Catch

local function detain(officer: Officer, player: Player)
	local root = rootOf(player)
	if not root then
		return
	end
	detained[player] = true
	local stolen = Crime.ClearWanted(player)
	local data = PlayerData.Get(player)
	local taken = 0
	if data then
		taken = math.min(stolen, data.Coins)
		if taken > 0 then
			data.Coins -= taken
			PlayerData.Sync(player)
			Analytics.CoinSink(player, taken, data.Coins + data.Bank, "PoliceConfiscated")
		end
	end
	NPCs.Face(officer.NPC, root.Position)
	say(officer, pick(cfg.CatchLines))
	local text = if taken > 0
		then `Caught by the police! They took back {taken} stolen coins. Held for {cfg.DetainSeconds}s.`
		else `Caught by the police! Held for {cfg.DetainSeconds}s.`
	notify(player, text, "bad")
	Analytics.Custom(player, "PoliceCatch", 1, Analytics.Fields("Taken - " .. taken))

	-- Hold the player in place, facing the officer (anchoring works with any movement controller).
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false
	end
	local hadBusy = player:GetAttribute("Busy")
	player:SetAttribute("Busy", true)
	player:SetAttribute("Detained", true)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(root.Position, root.Position + ((officer.NPC.Root.Position - root.Position) * FLAT))
	root.Anchored = true
	task.delay(cfg.DetainSeconds, function()
		detained[player] = nil
		if player.Parent then
			player:SetAttribute("Detained", nil)
			if not hadBusy then
				player:SetAttribute("Busy", nil)
			end
			if root.Parent and not Survival.IsKnockedOut(player) then
				root.Anchored = false
			end
			notify(player, "You're free to go. Behave!", "good")
		end
	end)
end

------------------------------------------------------------------ Chase

-- Next point to run to: straight at the player when in sight, otherwise a few pathfinding waypoints ahead.
local function stepTowards(officer: Officer, player: Player, root: BasePart): Vector3
	local npc = officer.NPC
	if canSee(officer, player, root) then
		return root.Position
	end
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false })
	local ok = pcall(function()
		path:ComputeAsync(npc.Root.Position, root.Position)
	end)
	if ok and path.Status == Enum.PathStatus.Success then
		local points = path:GetWaypoints()
		return points[math.min(#points, 3)].Position
	end
	return root.Position
end

local function chase(officer: Officer, player: Player)
	local npc = officer.NPC
	officer.Busy = true
	officer.Target = player
	chasedBy[player] = officer
	NPCs.Claim(npc, OWNER) -- stops the patrol walk
	npc.Humanoid.WalkSpeed = cfg.ChaseSpeed
	say(officer, pick(cfg.ChaseLines))
	notify(player, "A police officer is chasing you! Sprint, or get home!", "bad")

	local started = os.clock()
	local result = "lost"
	while true do
		local root = rootOf(player)
		if not player.Parent or not root or not Crime.IsWanted(player) or detained[player] then
			break
		end
		local distance = ((root.Position - npc.Root.Position) * FLAT).Magnitude
		if distance <= cfg.CatchDistance and math.abs(root.Position.Y - npc.Root.Position.Y) < 6 then
			result = "caught"
			break
		end
		if distance > cfg.GiveUpDistance or os.clock() - started > cfg.ChaseMaxSeconds then
			break
		end
		if Crime.InSafeZone(root.Position) then
			result = "safe"
			break
		end
		if inNoChaseZone(root.Position) then
			result = "slums"
			break
		end
		if Survival.IsKnockedOut(player) then
			result = "caught" -- fainted mid-chase: easy catch
			break
		end
		npc.Humanoid:MoveTo(stepTowards(officer, player, root))
		task.wait(0.25)
	end

	npc.Humanoid:MoveTo(npc.Root.Position)
	if result == "caught" then
		detain(officer, player)
		task.wait(2)
	elseif result == "safe" and player.Parent then
		say(officer, "Tsk. Next time!")
	elseif result == "slums" and player.Parent then
		say(officer, pick(cfg.NoChaseLines))
	end
	chasedBy[player] = nil
	officer.Target = nil
	npc.Humanoid.WalkSpeed = cfg.PatrolSpeed
	NPCs.Claim(npc, OWNER) -- fresh token for the patrol loop
	officer.Busy = false
end

------------------------------------------------------------------ Patrol

local function areaList()
	local list = {}
	for _, name in cfg.Areas do
		local area = Jobs.NPC.Areas[name]
		if area then
			table.insert(list, area)
		end
	end
	return list
end

local function patrol(officer: Officer, areas)
	local rng = Random.new()
	local npc = officer.NPC
	while npc.Model.Parent do
		if officer.Busy then
			task.wait(0.5)
			continue
		end
		local target = NPCs.RandomPoint(areas[rng:NextInteger(1, #areas)], rng)
		if target then
			NPCs.WalkTo(npc, target) -- returns early when a chase claims the NPC
			if not officer.Busy then
				local untilTime = os.clock() + rng:NextNumber(3, 8)
				while os.clock() < untilTime and not officer.Busy do
					task.wait(0.25)
				end
			end
		else
			task.wait(1)
		end
	end
end

-- Hands each Wanted player nobody is chasing yet to the nearest free officer that is close enough.
local function dispatch()
	for _, player in Players:GetPlayers() do
		if chasedBy[player] or detained[player] or not Crime.IsWanted(player) then
			continue
		end
		local root = rootOf(player)
		if not root or Crime.InSafeZone(root.Position) or inNoChaseZone(root.Position) then
			continue
		end
		local best: Officer? = nil
		local bestDistance = cfg.SightRadius
		for _, officer in officers do
			if not officer.Busy and officer.NPC.Model.Parent then
				local d = (officer.NPC.Root.Position - root.Position).Magnitude
				if d < bestDistance then
					best, bestDistance = officer, d
				end
			end
		end
		if best then
			task.spawn(chase, best, player)
		end
	end
end

------------------------------------------------------------------ Lifecycle

function Police.IsDetained(player: Player): boolean
	return detained[player] == true
end

function Police.OnPlayerRemoving(player: Player)
	chasedBy[player] = nil
	detained[player] = nil
end

function Police.Init()
	task.spawn(function()
		local areas = areaList()
		if #areas == 0 then
			warn("[Police] no patrol areas found")
			return
		end
		local rng = Random.new()
		for i = 1, cfg.Count do
			local area = areas[((i - 1) * math.max(1, #areas // cfg.Count)) % #areas + 1]
			local at = NPCs.RandomPoint(area, rng) or NPCs.RandomPoint(areas[1], rng)
			if at then
				local npc = NPCs.SpawnAt(at, Vector3.new(0, 0, 1), OWNER, "Police")
				npc.Model.Name = "Police"
				npc.Humanoid.WalkSpeed = cfg.PatrolSpeed
				local officer: Officer = { NPC = npc, Target = nil, Busy = false }
				table.insert(officers, officer)
				task.spawn(patrol, officer, areas)
			end
			task.wait(0.1)
		end
		while true do
			dispatch()
			task.wait(0.5)
		end
	end)
end

return Police
