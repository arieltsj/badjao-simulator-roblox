--!strict
-- Bukas Pinto (door service), GDD: Jobs. Unlocks at Lv 3.
-- NPCs go in and out of every establishment on a timer, whether or not a player is nearby, so the
-- streets look alive from far away. Each time a customer reaches a door (from outside or inside), an
-- "Open door" prompt appears for a few seconds; the FIRST player to press it is rewarded (XP + Honor,
-- 40% chance of a tip). Nobody helps: the customer opens the door themselves.
-- Entering customers are borrowed from the roaming crowd; leaving customers rejoin it.
-- Buildings with a real interior (NPCIndoorSpot markers inside the door's model) keep customers
-- visible: they walk in to a spot, stay, and walk back out. Buildings without one hide them (Stash).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Jobs = require(Shared.GameData.Jobs)
local Leveling = require(Shared.GameData.Leveling)
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Coins = require(script.Parent.Coins)
local NPCs = require(script.Parent.NPCs)
local Goals = require(script.Parent.Goals)

local BukasPinto = {}

local cfg = Jobs.BukasPinto
local MIN_LEVEL = Leveling.Unlocks.BukasPinto
local OWNER = "BukasPinto"

type Inside = { NPC: NPCs.NPC, ReadyAt: number, Spot: BasePart? }
type Door = {
	Part: BasePart,
	Prompt: ProximityPrompt,
	Outward: Vector3,
	Outside: Vector3, -- where an entering customer waits
	InFront: Vector3, -- where a leaving customer waits, just inside
	Deep: Vector3, -- where customers vanish / appear inside (buildings without spots)
	Spots: { BasePart }, -- indoor spots customers walk to and stay at
	Inside: { Inside },
}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function swingOpen(part: BasePart, seconds: number)
	if part:GetAttribute("Open") then
		return
	end
	local original = part.Transparency
	part:SetAttribute("Open", true)
	part.Transparency = 0.9
	task.delay(seconds, function()
		part.Transparency = original
		part:SetAttribute("Open", nil)
	end)
end

local function reward(player: Player, npc: NPCs.NPC)
	PlayerData.AddXP(player, cfg.XP)
	Goals.Mark(player, "Door")
	PlayerData.AddHonor(player, Stats.Honor.Changes.DoorService)
	if math.random() < cfg.TipChance then
		local tip = Coins.Pay(player, math.random(cfg.TipMin, cfg.TipMax), "BukasPinto")
		Remotes.CoinPopup:FireClient(player, npc.Root.Position + Vector3.new(0, 1.5, 0), tip, false)
		Remotes.Notify:FireClient(player, "Salamat! The customer tipped you.", "good")
	else
		Remotes.Notify:FireClient(player, "You opened the door. No tip this time.")
	end
end

local function helperNear(door: Door): boolean
	for _, player in Players:GetPlayers() do
		local data = PlayerData.Get(player)
		local root = rootOf(player)
		if data and root and data.Level >= MIN_LEVEL and not player:GetAttribute("KnockedOut")
			and (root.Position - door.Part.Position).Magnitude <= cfg.ExtendRadius then
			return true
		end
	end
	return false
end

-- Door attributes drive the client's marker above the door:
-- Waiting = "in" | "out" | nil, WindowEndsAt = server time the prompt closes (nil before the window).
local function setWaiting(door: Door, waiting: string?)
	door.Part:SetAttribute("Waiting", waiting)
	door.Part:SetAttribute("WindowEndsAt", nil)
end

-- Shows the prompt while the customer waits at the door. Returns true if a player opened it.
-- A Lv 3+ player on the way keeps it open longer, up to ExtendMaxSeconds extra.
local function window(door: Door, npc: NPCs.NPC): boolean
	local claimed = false
	local conn = door.Prompt.Triggered:Connect(function(player)
		if claimed then
			return
		end
		local data = PlayerData.Get(player)
		local root = rootOf(player)
		if not data or not root or player:GetAttribute("KnockedOut") then
			return
		end
		if data.Level < MIN_LEVEL then
			Remotes.Notify:FireClient(player, `Bukas Pinto unlocks at Lv {MIN_LEVEL}.`, "bad")
			return
		end
		if (root.Position - door.Part.Position).Magnitude > door.Prompt.MaxActivationDistance + 4 then
			return
		end
		claimed = true
		door.Prompt.Enabled = false
		swingOpen(door.Part, 2.5)
		reward(player, npc)
	end)
	door.Prompt.Enabled = true
	local start = os.clock()
	local deadline = start + cfg.WindowSeconds
	local hardLimit = deadline + cfg.ExtendMaxSeconds
	local serverOffset = workspace:GetServerTimeNow() - start
	door.Part:SetAttribute("WindowEndsAt", deadline + serverOffset)
	while not claimed and os.clock() < deadline do
		task.wait(0.1)
		if os.clock() + 1 > deadline and deadline < hardLimit and helperNear(door) then
			deadline = math.min(deadline + 1, hardLimit)
			door.Part:SetAttribute("WindowEndsAt", deadline + serverOffset)
		end
	end
	door.Prompt.Enabled = false
	conn:Disconnect()
	setWaiting(door, nil)
	if not claimed then
		swingOpen(door.Part, 2.5) -- nobody helped; the customer opens it themselves
	end
	return claimed
end

local function enter(door: Door): boolean
	local npc = NPCs.FindFree(door.Outside, cfg.RecruitRadius)
	if not npc then
		return false
	end
	NPCs.Claim(npc, OWNER)
	-- Show the "coming in" marker once the customer is close enough to be clearly heading here.
	task.spawn(function()
		while npc.Owner == OWNER and not npc.Stashed and door.Part:GetAttribute("Waiting") == nil do
			if ((npc.Root.Position - door.Outside) * Vector3.new(1, 0, 1)).Magnitude <= cfg.AnnounceRadius then
				setWaiting(door, "in")
				break
			end
			task.wait(0.25)
		end
	end)
	if not NPCs.WalkTo(npc, door.Outside) then
		setWaiting(door, nil)
		NPCs.Release(npc)
		return true
	end
	NPCs.Face(npc, door.Part.Position)
	task.wait(0.3)
	window(door, npc)
	local spot = NPCs.TakeSpot(door.Spots, npc)
	NPCs.StepTo(npc, door.InFront)
	if spot then
		NPCs.WalkTo(npc, spot.Position)
		NPCs.Occupy(npc, spot) -- sit and eat, join the queue, or browse
	else
		NPCs.StepTo(npc, door.Deep)
		NPCs.Stash(npc)
	end
	table.insert(door.Inside, { NPC = npc, ReadyAt = os.clock() + math.random(cfg.DwellMin, cfg.DwellMax), Spot = spot })
	return true
end

local function leave(door: Door, index: number)
	local entry = table.remove(door.Inside, index)
	local npc = entry.NPC
	setWaiting(door, "out")
	if entry.Spot then
		-- already visible inside: stand up and walk to the door (takes about as long as the notice)
		NPCs.Vacate(npc, entry.Spot)
		NPCs.WalkTo(npc, door.InFront)
		NPCs.FreeSpot(entry.Spot)
	else
		NPCs.Unstash(npc, CFrame.lookAt(door.Deep, door.Deep + door.Outward))
		task.wait(cfg.LeaveNoticeSeconds) -- visible inside, so players can head for the door
	end
	NPCs.StepTo(npc, door.InFront)
	NPCs.Face(npc, door.Outside)
	task.wait(0.3)
	window(door, npc)
	NPCs.StepTo(npc, door.Outside + door.Outward * 3)
	NPCs.Release(npc)
end

local function readyIndex(door: Door): number?
	local now = os.clock()
	for i, entry in door.Inside do
		if now >= entry.ReadyAt then
			return i
		end
	end
	return nil
end

local function doorEvent(door: Door, rng: Random)
	local ready = readyIndex(door)
	local canEnter = #door.Inside < cfg.MaxInside
	if ready and (not canEnter or rng:NextNumber() < 0.5) then
		leave(door, ready)
	elseif not (canEnter and enter(door)) and ready then
		leave(door, ready) -- nobody free to come in, so someone leaves instead
	end
end

local function setupDoor(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local outward = (part:GetAttribute("Outward") :: Vector3?) or part.CFrame.LookVector
	outward = (outward * Vector3.new(1, 0, 1)).Unit
	local ground = Vector3.new(part.Position.X, 1, part.Position.Z)

	local anchor = Instance.new("Attachment")
	anchor.Name = "PromptAnchor"
	anchor.Parent = part
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open door"
	prompt.ObjectText = `Bukas Pinto (Lv {MIN_LEVEL}+)`
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = anchor

	local door: Door = {
		Part = part,
		Prompt = prompt,
		Outward = outward,
		Outside = ground + outward * 3,
		InFront = ground - outward * 2.5,
		Deep = ground - outward * 8,
		Spots = if part.Parent then NPCs.IndoorSpotsIn(part.Parent) else {},
		Inside = {},
	}
	NPCs.ReserveSpots(door.Spots)
	local rng = Random.new()
	for _ = 1, cfg.StartInside do
		local readyAt = os.clock() + rng:NextNumber(0, cfg.DwellMax)
		if #door.Spots > 0 then
			-- start already inside, standing at a spot
			local placeholder = door.Spots[1]
			local npc = NPCs.SpawnAt(placeholder.Position, placeholder.CFrame.LookVector, OWNER)
			local spot = NPCs.TakeSpot(door.Spots, npc)
			if spot then
				npc.Model:PivotTo(CFrame.lookAt(spot.Position + Vector3.new(0, 3, 0), spot.Position + Vector3.new(0, 3, 0) + spot.CFrame.LookVector))
				NPCs.Occupy(npc, spot)
			end
			table.insert(door.Inside, { NPC = npc, ReadyAt = readyAt, Spot = spot })
		else
			table.insert(door.Inside, { NPC = NPCs.SpawnStashed(OWNER), ReadyAt = readyAt })
		end
	end

	task.spawn(function()
		task.wait(rng:NextNumber(2, cfg.CustomerIntervalMax)) -- stagger doors
		while part.Parent do
			local ok, err = pcall(doorEvent, door, rng)
			if not ok then
				warn("[BukasPinto]", err)
				prompt.Enabled = false
			end
			task.wait(rng:NextNumber(cfg.CustomerIntervalMin, cfg.CustomerIntervalMax))
		end
	end)
end

-- Guarded shops have no Bukas Pinto (the guard opens the door; map rework ruling): a door whose
-- building has a GuardSpot is skipped even if it is tagged.
local function guarded(part: Instance): boolean
	local building = part.Parent
	if not building then
		return false
	end
	for _, d in building:GetDescendants() do
		if CollectionService:HasTag(d, "GuardSpot") then
			return true
		end
	end
	return false
end

local function setupUnguarded(part: Instance)
	if guarded(part) then
		return
	end
	setupDoor(part)
end

function BukasPinto.Init()
	for _, part in CollectionService:GetTagged("BukasPintoDoor") do
		setupUnguarded(part)
	end
	CollectionService:GetInstanceAddedSignal("BukasPintoDoor"):Connect(setupUnguarded)
end

return BukasPinto
