--!strict
-- Roaming NPCs (GDD: NPCs). One shared crowd that runs errands instead of walking fixed loops:
-- stroll to a random spot in a nearby area (Jobs.NPC.Areas), stand and look around, or sit on a bench.
-- Other services borrow an NPC with Claim/Release (Bukas Pinto customers, NPCs walking up to beggars).
-- NPCs don't collide with players or each other, so beggars and doorways are never blocked.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Jobs = require(ReplicatedStorage.Shared.GameData.Jobs)

local NPCs = {}

export type NPC = {
	Model: Model,
	Root: BasePart,
	Humanoid: Humanoid,
	Premium: boolean,
	Owner: string?, -- nil while it runs its own errands; otherwise the service driving it
	Token: number, -- bumped on Claim/Release so the NPC's own walk stops
	Walking: boolean, -- true while strolling on its own (beggars can be noticed)
	Stashed: boolean, -- inside a building, out of the world
	Idle: AnimationTrack,
}

local cfg = Jobs.NPC
local all: { NPC } = {}
local premiumCount = 0
local folder: Folder
local stash: Folder
local template: Model? = nil

type BenchSeat = { Seat: Seat, Front: Vector3, Taken: NPC? }
local benchSeats: { BenchSeat } = {}

local WALK_ANIM = "rbxassetid://507777826" -- default R15 walk
local IDLE_ANIM = "rbxassetid://507766666" -- default R15 idle
local SIT_ANIM = "rbxassetid://2506281703" -- default R15 sit
local SKIN = {
	Color3.fromRGB(234, 192, 150), Color3.fromRGB(214, 168, 124), Color3.fromRGB(190, 142, 100),
	Color3.fromRGB(160, 112, 76), Color3.fromRGB(124, 86, 58),
}
local SHIRT = {
	Color3.fromRGB(200, 60, 60), Color3.fromRGB(60, 110, 200), Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(60, 160, 90), Color3.fromRGB(240, 200, 60), Color3.fromRGB(120, 80, 160),
	Color3.fromRGB(40, 40, 40), Color3.fromRGB(230, 130, 160), Color3.fromRGB(90, 190, 200),
}
local PANTS = { Color3.fromRGB(40, 50, 90), Color3.fromRGB(30, 30, 30), Color3.fromRGB(110, 90, 70), Color3.fromRGB(80, 80, 80) }

local FLAT = Vector3.new(1, 0, 1)

function NPCs.GetAll(): { NPC }
	return all
end

local function setCollisionGroup(model: Instance, group: string)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function getTemplate(): Model
	if template then
		return template
	end
	local desc = Instance.new("HumanoidDescription")
	local model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	model.Name = "NPC"
	template = model
	return model
end

local function paint(model: Model, rng: Random)
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	local shirt = SHIRT[rng:NextInteger(1, #SHIRT)]
	local pants = PANTS[rng:NextInteger(1, #PANTS)]
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local n = part.Name
			if n == "Head" or n:find("Hand") then
				part.Color = skin
			elseif n:find("Torso") or n:find("UpperArm") or n:find("LowerArm") then
				part.Color = shirt
			elseif n:find("Leg") or n:find("Foot") then
				part.Color = pants
			end
		end
	end
end

local function makePremium(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Name:find("Torso") or part.Name:find("Arm")) then
			part.Color = Color3.fromRGB(255, 205, 60)
			part.Material = Enum.Material.Foil
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 220, 80)
		sparkles.Parent = root
	end
	model:SetAttribute("Premium", true)
end

-- Walk, idle and sit animations driven by the humanoid's own state, with the walk slowed to match
-- the stroll speed (a full-speed walk cycle at a slow pace looks like jogging on the spot).
local function animate(humanoid: Humanoid): AnimationTrack
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local function load(id: string, priority: Enum.AnimationPriority): AnimationTrack
		local anim = Instance.new("Animation")
		anim.AnimationId = id
		local track = (animator :: Animator):LoadAnimation(anim)
		track.Priority = priority
		track.Looped = true
		return track
	end
	local walk = load(WALK_ANIM, Enum.AnimationPriority.Movement)
	local idle = load(IDLE_ANIM, Enum.AnimationPriority.Idle)
	local sit = load(SIT_ANIM, Enum.AnimationPriority.Action)
	idle:Play()
	humanoid.Running:Connect(function(speed)
		if speed > 0.5 then
			if not walk.IsPlaying then
				walk:Play(0.3)
			end
			walk:AdjustSpeed(speed * cfg.WalkAnimSpeedPerStud)
		elseif walk.IsPlaying then
			walk:Stop(0.3)
		end
	end)
	humanoid.Seated:Connect(function(active)
		if active then
			walk:Stop(0.2)
			sit:Play(0.3)
		else
			sit:Stop(0.3)
		end
	end)
	return idle
end

------------------------------------------------------------------ Movement

local agent = {
	AgentRadius = 1.5,
	AgentHeight = 5,
	AgentCanJump = false,
	WaypointSpacing = 8,
}

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- Moves to one point, re-issuing MoveTo past its 8 s limit. Stops if the NPC is claimed or released.
local function moveTo(npc: NPC, target: Vector3, token: number, tolerance: number): boolean
	for _ = 1, 6 do
		if npc.Token ~= token or not npc.Model.Parent or npc.Stashed then
			return false
		end
		npc.Humanoid:MoveTo(target)
		npc.Humanoid.MoveToFinished:Wait()
		if flatDistance(npc.Root.Position, target) < tolerance then
			return true
		end
	end
	return false
end

-- Walks around buildings with PathfindingService; falls back to a straight line.
local function walk(npc: NPC, target: Vector3, token: number): boolean
	if npc.Humanoid.Sit then
		npc.Humanoid.Sit = false
		task.wait(0.4)
	end
	local path = PathfindingService:CreatePath(agent)
	local ok = pcall(function()
		path:ComputeAsync(npc.Root.Position, target)
	end)
	if ok and path.Status == Enum.PathStatus.Success then
		local waypoints = path:GetWaypoints()
		for i = 2, #waypoints do
			local tolerance = if i == #waypoints then 2.5 else 4
			if not moveTo(npc, waypoints[i].Position, token, tolerance) then
				if npc.Token ~= token then
					return false
				end
				break -- stuck on a corner: finish in a straight line
			end
		end
		if flatDistance(npc.Root.Position, target) < 3 then
			return true
		end
	end
	return moveTo(npc, target, token, 2.5)
end

local function interruptibleWait(npc: NPC, token: number, seconds: number): boolean
	local untilTime = os.clock() + seconds
	while os.clock() < untilTime do
		if npc.Token ~= token then
			return false
		end
		task.wait(0.25)
	end
	return true
end

local function faceTowards(npc: NPC, point: Vector3)
	local pos = npc.Root.Position
	local look = Vector3.new(point.X, pos.Y, point.Z)
	if (look - pos).Magnitude > 0.1 then
		npc.Root.CFrame = CFrame.lookAt(pos, look)
	end
end

------------------------------------------------------------------ Errands

local overlap = OverlapParams.new()
overlap.RespectCanCollide = true

local function areaCentre(area): Vector3
	local c = (area.Min + area.Max) / 2
	return Vector3.new(c.X, 0, c.Y)
end

local function randomPoint(area, rng: Random): Vector3?
	overlap.FilterDescendantsInstances = { folder }
	for _ = 1, 8 do
		local p = Vector3.new(rng:NextNumber(area.Min.X, area.Max.X), 3, rng:NextNumber(area.Min.Y, area.Max.Y))
		if #workspace:GetPartBoundsInBox(CFrame.new(p), Vector3.new(4, 4, 4), overlap) == 0 then
			return Vector3.new(p.X, 1, p.Z)
		end
	end
	return nil
end

local function pickArea(from: Vector3, rng: Random)
	local total = 0
	local choices = {}
	for _, area in cfg.Areas do
		if flatDistance(areaCentre(area), from) <= cfg.NextAreaRange then
			total += area.Weight
			table.insert(choices, area)
		end
	end
	local roll = rng:NextNumber(0, total)
	for _, area in choices do
		roll -= area.Weight
		if roll <= 0 then
			return area
		end
	end
	return choices[1] or cfg.Areas.Plaza
end

local function sitOnBench(npc: NPC, token: number, rng: Random): boolean
	local free = {}
	for _, bench in benchSeats do
		if not bench.Taken and not bench.Seat.Occupant and flatDistance(bench.Front, npc.Root.Position) < cfg.NextAreaRange then
			table.insert(free, bench)
		end
	end
	if #free == 0 then
		return false
	end
	local bench = free[rng:NextInteger(1, #free)]
	bench.Taken = npc
	if walk(npc, bench.Front, token) and npc.Token == token and not bench.Seat.Occupant then
		bench.Seat:Sit(npc.Humanoid)
		interruptibleWait(npc, token, rng:NextNumber(15, 40))
		if npc.Humanoid.Sit then
			npc.Humanoid.Sit = false
		end
	end
	bench.Taken = nil
	return true
end

local function brain(npc: NPC)
	local rng = Random.new()
	task.wait(rng:NextNumber(0, 3))
	while npc.Model:GetAttribute("Removed") ~= true do
		if npc.Owner or npc.Stashed then
			task.wait(0.5)
			continue
		end
		local token = npc.Token
		if rng:NextNumber() < cfg.BenchChance and sitOnBench(npc, token, rng) then
			continue
		end
		local target = randomPoint(pickArea(npc.Root.Position, rng), rng)
		if not target then
			task.wait(1)
			continue
		end
		npc.Walking = true
		local arrived = walk(npc, target, token)
		npc.Walking = false
		if arrived and rng:NextNumber() < cfg.IdleChance then
			interruptibleWait(npc, token, rng:NextNumber(2, 7))
		end
		task.wait() -- never spin without yielding
	end
end

local function spawnNPC(at: Vector3, stashed: boolean?): NPC
	local rng = Random.new()
	local model = getTemplate():Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = cfg.WalkSpeed * rng:NextNumber(0.85, 1.15)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	paint(model, rng)

	local premium = premiumCount < cfg.MaxPremium and rng:NextNumber() < cfg.PremiumChance
	if premium then
		premiumCount += 1
		makePremium(model)
	end

	model:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0))
	setCollisionGroup(model, "NPC")
	model:AddTag("RoamingNPC")
	model.Parent = if stashed then stash else folder
	if not stashed then
		root:SetNetworkOwner(nil) -- server-simulated, so movement is smooth and can't be pushed by clients
	end

	local npc: NPC = {
		Model = model,
		Root = root,
		Humanoid = humanoid,
		Premium = premium,
		Owner = nil,
		Token = 0,
		Walking = false,
		Stashed = stashed == true,
		Idle = animate(humanoid),
	}
	table.insert(all, npc)
	task.spawn(brain, npc)
	return npc
end

------------------------------------------------------------------ API for other services

-- Takes control of an NPC: its own errand stops at the next step and it stands up if seated.
function NPCs.Claim(npc: NPC, owner: string)
	npc.Owner = owner
	npc.Token += 1
	npc.Walking = false
	if npc.Humanoid.Sit then
		npc.Humanoid.Sit = false
	end
end

-- Hands the NPC back to its own errands.
function NPCs.Release(npc: NPC)
	npc.Owner = nil
	npc.Token += 1
end

-- Walks a claimed NPC to a point (pathfinding). Returns true if it arrived.
function NPCs.WalkTo(npc: NPC, target: Vector3): boolean
	return walk(npc, target, npc.Token)
end

-- Short straight-line move (e.g. through a doorway). Returns true if it arrived.
function NPCs.StepTo(npc: NPC, target: Vector3): boolean
	return moveTo(npc, target, npc.Token, 2)
end

NPCs.Face = faceTowards

-- Nearest NPC running its own errands within radius of position.
function NPCs.FindFree(position: Vector3, radius: number): NPC?
	local best, bestDistance = nil, radius
	for _, npc in all do
		if npc.Owner == nil and not npc.Stashed and npc.Model.Parent then
			local d = flatDistance(npc.Root.Position, position)
			if d < bestDistance then
				best, bestDistance = npc, d
			end
		end
	end
	return best
end

-- Takes a claimed NPC out of the world (it went inside a building).
function NPCs.Stash(npc: NPC)
	npc.Stashed = true
	npc.Walking = false
	npc.Model.Parent = stash
end

-- Puts a stashed NPC back into the world at cframe (ground level).
function NPCs.Unstash(npc: NPC, cframe: CFrame)
	npc.Model:PivotTo(cframe + Vector3.new(0, 3, 0))
	npc.Model.Parent = folder
	npc.Root:SetNetworkOwner(nil)
	npc.Stashed = false
	npc.Idle:Play()
end

-- A new NPC that starts inside a building, already claimed by owner.
function NPCs.SpawnStashed(owner: string): NPC
	local npc = spawnNPC(Vector3.zero, true)
	npc.Owner = owner
	return npc
end

------------------------------------------------------------------ Setup

local function setupBench(bench: Instance)
	if not bench:IsA("BasePart") then
		return
	end
	-- Sit facing the plaza centre (the fountain), along the bench's short side. Chairs set FaceFront
	-- to sit facing their own front (e.g. towards a table).
	local centre = Vector3.new(0, bench.Position.Y, 30)
	local normal = bench.CFrame.LookVector
	if not bench:GetAttribute("FaceFront") and normal:Dot(centre - bench.Position) < 0 then
		normal = -normal
	end
	local along = bench.CFrame.RightVector
	local count = math.max(1, math.floor(bench.Size.X / 3.2))
	for i = 1, count do
		local offset = (i - (count + 1) / 2) * 3.2
		local pos = bench.Position + along * offset + Vector3.new(0, bench.Size.Y / 2 + 0.1, 0)
		local seat = Instance.new("Seat")
		seat.Name = "BenchSeat"
		seat.Size = Vector3.new(2, 0.2, 2)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false -- NPCs are seated by script; players don't snap onto it by walking over
		seat.Anchored = true
		seat.CFrame = CFrame.lookAt(pos, pos + normal)
		seat.Parent = bench
		table.insert(benchSeats, { Seat = seat, Front = Vector3.new(pos.X, 1, pos.Z) + normal * 2.5, Taken = nil })
	end
end

-- Stall vendors: a standing NPC on each part tagged VendorSpot, facing the spot's front.
-- They don't roam and other services can't claim them.
local function spawnVendor(spot: Instance)
	if not spot:IsA("BasePart") then
		return
	end
	local rng = Random.new()
	local model = getTemplate():Clone()
	model.Name = "Vendor"
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	paint(model, rng)
	local hipHeight = humanoid.HipHeight + root.Size.Y / 2
	local base = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	model:PivotTo(CFrame.lookAt(base + Vector3.new(0, hipHeight, 0), base + Vector3.new(0, hipHeight, 0) + spot.CFrame.LookVector * FLAT))
	root.Anchored = true
	setCollisionGroup(model, "NPC")
	model.Parent = folder
	animate(humanoid)
end

function NPCs.Init()
	PhysicsService:RegisterCollisionGroup("NPC")
	PhysicsService:RegisterCollisionGroup("Players")
	PhysicsService:CollisionGroupSetCollidable("NPC", "NPC", false)
	PhysicsService:CollisionGroupSetCollidable("NPC", "Players", false)

	folder = Instance.new("Folder")
	folder.Name = "NPCs"
	folder.Parent = workspace
	stash = Instance.new("Folder")
	stash.Name = "NPCsInside"
	stash.Parent = ServerStorage

	local function onCharacter(character: Model)
		setCollisionGroup(character, "Players")
		character.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then
				d.CollisionGroup = "Players"
			end
		end)
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			onCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	for _, bench in CollectionService:GetTagged("Bench") do
		setupBench(bench)
	end
	for _, spot in CollectionService:GetTagged("VendorSpot") do
		spawnVendor(spot)
	end

	task.spawn(function()
		local rng = Random.new()
		for _, area in cfg.Areas do
			for _ = 1, area.Spawn or 0 do
				local at = randomPoint(area, rng)
				if at then
					spawnNPC(at)
				end
				task.wait(0.05)
			end
		end
	end)
end

return NPCs
