--!strict
-- Security guards (GDD: guards block low-hygiene players). One guard stands beside the door of each
-- guarded establishment (parts tagged GuardSpot, inside the building's model next to its Door).
--
-- Players with Hygiene below Stats.Hygiene.GuardBlockBelow can't get in:
--   * an invisible GuardBarrier part in front of the door is made solid on their own client
--     (Guards.client.luau), so they bump into it;
--   * near the door, the guard turns to them and tells them why (speech bubble + notification);
--   * anyone that low found inside anyway (an exploit, or hygiene dropping while shopping) is walked
--     back out by the guard.
-- NPC customers are never blocked (the barrier doesn't collide on the server).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Jobs = require(Shared.GameData.Jobs)
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local NPCs = require(script.Parent.NPCs)

local cfg = Jobs.Guards
local BLOCK_BELOW = Stats.Hygiene.GuardBlockBelow

type Post = {
	Building: Model,
	Door: BasePart,
	Guard: NPCs.NPC?,
	BoxCF: CFrame,
	BoxSize: Vector3,
}

local Guards = {}

local posts: { Post } = {}
local lastWarned: { [Player]: number } = {}

local LINES_WARN = {
	"Bawal pumasok nang madumi! Maligo ka muna.",
	"Sir/Ma'am, ligo muna po bago pumasok.",
	"Hindi ka puwede dito nang ganyan. Maligo ka muna!",
}
local LINE_ESCORT = "Labas muna! Balik ka pag malinis ka na."

local function hygieneOf(player: Player): number
	local data = PlayerData.Get(player)
	return if data then data.Hygiene else 100
end

local function say(player: Player, post: Post, text: string)
	local guard = post.Guard
	if guard and guard.Model.Parent then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			NPCs.Face(guard, root.Position)
		end
		Remotes.GuardSay:FireClient(player, guard.Model, text)
	end
end

local function isInside(post: Post, p: Vector3): boolean
	local lp = post.BoxCF:PointToObjectSpace(p)
	local half = post.BoxSize / 2
	if math.abs(lp.X) > half.X - 0.5 or math.abs(lp.Z) > half.Z - 0.5 or lp.Y > half.Y then
		return false
	end
	-- behind the door plane (the door's LookVector points out to the street)
	return (p - post.Door.Position):Dot(post.Door.CFrame.LookVector) < -1
end

local function outsidePoint(post: Post): CFrame
	local door = post.Door
	local out = door.CFrame.LookVector
	local ground = Vector3.new(door.Position.X, door.Position.Y - door.Size.Y / 2, door.Position.Z) + out * cfg.EscortDistance
	return CFrame.lookAt(ground + Vector3.new(0, 3, 0), ground + Vector3.new(0, 3, 0) + out)
end

local function check()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or hygieneOf(player) >= BLOCK_BELOW then
			continue
		end
		for _, post in posts do
			if isInside(post, root.Position) then
				player.Character:PivotTo(outsidePoint(post))
				say(player, post, LINE_ESCORT)
				Remotes.Notify:FireClient(player, `The guard walked you out. You need {BLOCK_BELOW}+ Hygiene to go in.`, "bad")
				lastWarned[player] = now
				break
			end
			local toDoor = root.Position - post.Door.Position
			if Vector3.new(toDoor.X, 0, toDoor.Z).Magnitude < cfg.WarnRadius and now - (lastWarned[player] or -1e9) > cfg.WarnCooldown then
				lastWarned[player] = now
				say(player, post, LINES_WARN[math.random(1, #LINES_WARN)])
				Remotes.Notify:FireClient(player, `Too dirty to go in. Take a bath (Hygiene {BLOCK_BELOW}+).`, "bad")
				break
			end
		end
	end
end

local function setupPost(spot: BasePart)
	local building = spot.Parent
	if not building or not building:IsA("Model") then
		return
	end
	local door = building:FindFirstChild("Door")
	if not door or not door:IsA("BasePart") then
		return
	end
	local boxCF, boxSize = building:GetBoundingBox()
	-- the barrier: just outside the doorway, a little wider and taller than the door
	local barrier = Instance.new("Part")
	barrier.Name = "GuardBarrier"
	barrier.Size = Vector3.new(door.Size.X + 1.2, door.Size.Y + 1.5, 0.6)
	barrier.CFrame = door.CFrame * CFrame.new(0, 0.75, -0.9)
	barrier.Anchored = true
	barrier.CanCollide = false -- made solid on the client of a blocked player
	barrier.CanQuery = false
	barrier.CanTouch = false
	barrier.Transparency = 1
	barrier:AddTag("GuardBarrier")
	barrier.Parent = building
	local post: Post = { Building = building, Door = door, Guard = nil, BoxCF = boxCF, BoxSize = boxSize }
	table.insert(posts, post)
	-- The GuardSpot markers sit just inside the entrance; the guard stands outside instead, beside the
	-- door on the same side as the marker, facing the street, so players see who's stopping them.
	local out = door.CFrame.LookVector
	local rel = spot.Position - door.Position
	local side = rel - out * rel:Dot(out)
	side = Vector3.new(side.X, 0, side.Z)
	local lateral = if side.Magnitude > 0.1 then side.Unit * (door.Size.X / 2 + 1.6) else door.CFrame.RightVector * (door.Size.X / 2 + 1.6)
	local doorGround = Vector3.new(door.Position.X, spot.Position.Y - spot.Size.Y / 2, door.Position.Z)
	local ground = doorGround + lateral + out * 1.8
	local ok, guard = pcall(NPCs.SpawnAt, ground, out, "Guards", "Guard")
	if ok then
		post.Guard = guard
		guard.Model.Name = "SecurityGuard"
		guard.Model:SetAttribute("GuardOf", building.Name)
	else
		warn("Guards: couldn't place a guard at", building:GetFullName(), guard)
	end
end

function Guards.OnPlayerRemoving(player: Player)
	lastWarned[player] = nil
end

function Guards.Init()
	for _, spot in CollectionService:GetTagged("GuardSpot") do
		if spot:IsA("BasePart") then
			setupPost(spot)
		end
	end
	task.spawn(function()
		while true do
			task.wait(cfg.CheckEvery)
			check()
		end
	end)
end

return Guards
