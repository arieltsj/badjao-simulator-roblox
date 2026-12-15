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
local Stats = require(ReplicatedStorage.Shared.GameData.Stats)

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
	Busy: boolean?, -- shopping, eating or sitting on a bench: not free to join a drum crowd
	Role: string?, -- special NPCs (e.g. "Priest") keep to their Home area and are never borrowed
	Home: any?, -- area ({ Min, Max }) a role NPC strolls in
}

local cfg = Jobs.NPC
local all: { NPC } = {}
local premiumCount = 0
local folder: Folder
local stash: Folder
local template: Model? = nil

type BenchSeat = { Seat: Seat, Front: Vector3, Taken: NPC? }
local benchSeats: { BenchSeat } = {}

-- Spots inside enterable buildings (parts tagged NPCIndoorSpot): NPCs walk in through the door, do
-- something there for a while, then walk back out on their next errand. Kind (attribute):
--   Queue  - line up at the counter (Order 1 = front; customers join at the front-most free place)
--   Seat   - sit at SeatCFrame; with a Table point, a plate of the shop's Food appears while they eat
--   Browse - stand facing shelves / racks / a display
type IndoorSpot = {
	Part: BasePart,
	Taken: NPC?,
	Reserved: boolean?,
	Kind: string,
	Order: number,
	SeatCFrame: CFrame?,
	Table: Vector3?,
	Food: string?,
	Seat: Seat?,
	Props: Model?,
}
local indoorSpots: { IndoorSpot } = {}
local KIND_WEIGHT = { Seat = 3, Browse = 2, Queue = 1.5 }
local foodFolder: Folder

local WALK_ANIM = "rbxassetid://913402848" -- default R15 walk (the one the Animate script uses)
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

-- Stands a character model on a ground point, facing `ground`'s LookVector. Places it by its root
-- part, not Model:PivotTo alone: generated avatars have their pivot at the feet, not the root.
local function standAt(model: Model, ground: CFrame)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) then
		model:PivotTo(ground + Vector3.new(0, 3, 0))
		return
	end
	local look = ground.LookVector * FLAT
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	end
	local pos = ground.Position + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 + 0.05, 0)
	local rootTarget = CFrame.lookAt(pos, pos + look)
	model:PivotTo(rootTarget * root.CFrame:ToObjectSpace(model:GetPivot()))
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

-- A fresh NPC body: one of the dressed characters in ServerStorage.NPCAvatars (generated R15 avatars
-- with their outfits baked in), or the plain body, recoloured, if that folder is empty. Outfits with a
-- Role attribute (priests) are only used for that role.
local function newBody(rng: Random, role: string?): Model
	local avatars = ServerStorage:FindFirstChild("NPCAvatars")
	local choices = avatars and avatars:GetChildren() or {}
	local valid = {}
	for _, m in choices do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and m:FindFirstChild("HumanoidRootPart") and m:GetAttribute("Role") == role then
			table.insert(valid, m)
		end
	end
	if #valid == 0 and role then
		return newBody(rng, nil)
	end
	if #valid > 0 then
		local model = valid[rng:NextInteger(1, #valid)]:Clone()
		model.Name = "NPC"
		if model:GetAttribute("Outfit") then
			-- blocky body under classic clothing: the body colour shows as skin (arms, legs, face)
			local skin = SKIN[rng:NextInteger(1, #SKIN)]
			for _, part in model:GetChildren() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.Color = skin
				end
			end
		end
		return model
	end
	local model = getTemplate():Clone()
	paint(model, rng)
	return model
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
	-- Taller avatars take longer strides: scale the cycle by hip height (standard R15 hip height = 2).
	local heightScale = math.max(0.5, humanoid.HipHeight / 2)
	humanoid.Running:Connect(function(speed)
		if speed > 0.5 then
			if not walk.IsPlaying then
				walk:Play(0.3)
			end
			walk:AdjustSpeed(speed * cfg.WalkAnimSpeedPerStud / heightScale)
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

-- Players at 0 Hygiene: wandering NPCs step around them (Stats.Hygiene.EmptyAvoidRadius).
-- Only NPCs on their own errands avoid; one walking over to give a beggar coins still comes close.
local AVOID = Stats.Hygiene.EmptyAvoidRadius

local function emptyHygieneRoots(): { BasePart }
	local roots = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Hygiene") == 0 then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				table.insert(roots, root)
			end
		end
	end
	return roots
end

local function nearEmptyHygiene(point: Vector3, roots: { BasePart }): boolean
	for _, root in roots do
		if flatDistance(root.Position, point) < AVOID then
			return true
		end
	end
	return false
end

-- A point beside the first empty-Hygiene player in the NPC's way, or nil if nobody's in the way.
-- goal is the end of the whole walk: a player standing at it isn't avoided.
local function detourFor(npc: NPC, target: Vector3, goal: Vector3): Vector3?
	if npc.Owner then
		return nil
	end
	local roots = emptyHygieneRoots()
	if #roots == 0 or nearEmptyHygiene(goal, roots) then
		return nil
	end
	local pos = npc.Root.Position
	local toTarget = (target - pos) * FLAT
	local length = toTarget.Magnitude
	if length < 1 then
		return nil
	end
	local dir = toTarget / length
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for _, root in roots do
		local rel = (root.Position - pos) * FLAT
		local ahead = rel:Dot(dir)
		local lateral = rel:Dot(side)
		-- in front, within reach, and close to the line we're walking
		if ahead > -1 and ahead < math.min(length, AVOID * 2) + AVOID and math.abs(lateral) < AVOID then
			local away = if lateral >= 0 then -side else side
			return Vector3.new(root.Position.X, pos.Y, root.Position.Z) + away * (AVOID + 1) + dir * 2
		end
	end
	return nil
end

-- Moves to one point, re-issuing MoveTo past its 8 s limit. Stops if the NPC is claimed or released.
local function moveTo(npc: NPC, target: Vector3, token: number, tolerance: number, goal: Vector3?): boolean
	local finalGoal = goal or target
	local detours = 0
	for _ = 1, 6 do
		if npc.Token ~= token or not npc.Model.Parent or npc.Stashed then
			return false
		end
		npc.Humanoid:MoveTo(target)
		local finished = false
		local conn = npc.Humanoid.MoveToFinished:Once(function()
			finished = true
		end)
		while not finished do
			task.wait(0.2)
			if npc.Token ~= token or not npc.Model.Parent or npc.Stashed then
				conn:Disconnect()
				return false
			end
			local detour = if detours < 3 then detourFor(npc, target, finalGoal) else nil
			if detour then
				detours += 1
				conn:Disconnect()
				npc.Humanoid:MoveTo(detour)
				npc.Humanoid.MoveToFinished:Wait()
				npc.Humanoid:MoveTo(target)
				finished = false
				conn = npc.Humanoid.MoveToFinished:Once(function()
					finished = true
				end)
			end
		end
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
			local point = waypoints[i].Position
			-- skip waypoints right next to a player at 0 Hygiene (the detour walks around them instead)
			if i < #waypoints and not npc.Owner then
				local roots = emptyHygieneRoots()
				if #roots > 0 and nearEmptyHygiene(point, roots) and not nearEmptyHygiene(target, roots) then
					continue
				end
			end
			local tolerance = if i == #waypoints then 2.5 else 4
			if not moveTo(npc, point, token, tolerance, target) then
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

------------------------------------------------------------------ Indoor spots

local function spotOf(part: BasePart): IndoorSpot?
	for _, spot in indoorSpots do
		if spot.Part == part then
			return spot
		end
	end
	return nil
end

local function seatOf(spot: IndoorSpot): Seat?
	if not spot.SeatCFrame then
		return nil
	end
	if not (spot.Seat and spot.Seat.Parent) then
		local seat = Instance.new("Seat")
		seat.Name = "SpotSeat"
		seat.Size = Vector3.new(2, 0.2, 2)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false -- only NPCs are seated here, by script
		seat.Anchored = true
		seat.CFrame = spot.SeatCFrame
		seat.Parent = spot.Part
		spot.Seat = seat
	end
	return spot.Seat
end

-- Dine-in food: a few small parts on the table in front of the diner, removed when they leave. Cheap
-- (3-6 parts per seated customer), so it's simply there while someone eats.
local function serveFood(spot: IndoorSpot): Model?
	local top, seatCF = spot.Table, spot.SeatCFrame
	if not (top and seatCF) then
		return nil
	end
	local toward = (seatCF.Position - top) * FLAT
	toward = if toward.Magnitude > 0.1 then toward.Unit else Vector3.xAxis
	local side = toward:Cross(Vector3.yAxis)
	local at = top + toward * 1
	local m = Instance.new("Model")
	m.Name = "Food"
	local function part(shape: Enum.PartType, size: Vector3, pos: Vector3, color: Color3, props: { [string]: any }?)
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = if shape == Enum.PartType.Cylinder then CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)) else CFrame.lookAt(pos, pos + toward)
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		for k, v in props or {} do
			(p :: any)[k] = v
		end
		p.Parent = m
		return p
	end
	local cyl, ball, block = Enum.PartType.Cylinder, Enum.PartType.Ball, Enum.PartType.Block
	local white, tan = Color3.fromRGB(245, 245, 240), Color3.fromRGB(215, 160, 90)
	local kind = spot.Food or "meal"
	if kind == "burger" then
		part(cyl, Vector3.new(0.05, 1.5, 1.5), at + Vector3.new(0, 0.03, 0), Color3.fromRGB(220, 60, 50)) -- tray paper
		part(cyl, Vector3.new(0.2, 0.9, 0.9), at + Vector3.new(0, 0.15, 0), tan)
		part(cyl, Vector3.new(0.14, 0.95, 0.95), at + Vector3.new(0, 0.32, 0), Color3.fromRGB(90, 50, 30))
		part(ball, Vector3.new(0.9, 0.45, 0.9), at + Vector3.new(0, 0.5, 0), tan)
		part(block, Vector3.new(0.45, 0.5, 0.3), at + side * 0.85 + Vector3.new(0, 0.25, 0), Color3.fromRGB(220, 50, 40))
		part(block, Vector3.new(0.35, 0.25, 0.2), at + side * 0.85 + Vector3.new(0, 0.6, 0), Color3.fromRGB(245, 200, 60))
		part(cyl, Vector3.new(0.75, 0.45, 0.45), at - side * 0.85 + Vector3.new(0, 0.38, 0), Color3.fromRGB(220, 50, 40))
	elseif kind == "noodles" then
		part(cyl, Vector3.new(0.5, 1.2, 1.2), at + Vector3.new(0, 0.25, 0), white)
		part(cyl, Vector3.new(0.06, 1.05, 1.05), at + Vector3.new(0, 0.48, 0), Color3.fromRGB(240, 200, 110))
		part(block, Vector3.new(0.08, 0.08, 1.6), at + side * 0.3 + Vector3.new(0, 0.6, 0), Color3.fromRGB(150, 100, 60))
	elseif kind == "coffee" then
		part(cyl, Vector3.new(0.6, 0.55, 0.55), at + Vector3.new(0, 0.3, 0), white)
		part(cyl, Vector3.new(0.04, 0.48, 0.48), at + Vector3.new(0, 0.61, 0), Color3.fromRGB(110, 70, 40))
		part(cyl, Vector3.new(0.05, 1, 1), at + side * 0.8 + Vector3.new(0, 0.03, 0), white)
		part(ball, Vector3.new(0.7, 0.4, 0.7), at + side * 0.8 + Vector3.new(0, 0.22, 0), tan)
	elseif kind == "bread" then
		part(cyl, Vector3.new(0.05, 1.5, 1.5), at + Vector3.new(0, 0.03, 0), white)
		for i = -1, 1 do
			part(ball, Vector3.new(0.5, 0.4, 0.5), at + side * (i * 0.42) + Vector3.new(0, 0.2, 0), tan)
		end
	else -- rice meal
		part(cyl, Vector3.new(0.05, 1.5, 1.5), at + Vector3.new(0, 0.03, 0), white)
		part(ball, Vector3.new(0.8, 0.5, 0.8), at + side * 0.25 + Vector3.new(0, 0.2, 0), white)
		part(block, Vector3.new(0.55, 0.25, 0.45), at - side * 0.35 + Vector3.new(0, 0.16, 0), Color3.fromRGB(120, 70, 40))
		part(cyl, Vector3.new(0.6, 0.35, 0.35), at - side * 0.95 + Vector3.new(0, 0.3, 0), Color3.fromRGB(200, 230, 245), { Transparency = 0.4 })
	end
	m.Parent = foodFolder
	return m
end

-- Picks a free spot among candidates: first a kind (weighted), then a spot of that kind (queues fill
-- from the front).
local function pickSpot(candidates: { IndoorSpot }): IndoorSpot?
	local byKind: { [string]: { IndoorSpot } } = {}
	local total = 0
	for _, spot in candidates do
		if not byKind[spot.Kind] then
			byKind[spot.Kind] = {}
			total += KIND_WEIGHT[spot.Kind] or 1
		end
		table.insert(byKind[spot.Kind], spot)
	end
	if total == 0 then
		return nil
	end
	local roll = math.random() * total
	local chosen: { IndoorSpot } = {}
	for kind, list in byKind do
		chosen = list
		roll -= KIND_WEIGHT[kind] or 1
		if roll <= 0 then
			break
		end
	end
	if chosen[1].Kind == "Queue" then
		table.sort(chosen, function(a, b)
			return a.Order < b.Order
		end)
		return chosen[1]
	end
	return chosen[math.random(1, #chosen)]
end

-- At the spot: sit down (and get served) or face what the spot faces.
local function occupy(npc: NPC, spot: IndoorSpot)
	local seat = seatOf(spot)
	if seat and not seat.Occupant then
		seat:Sit(npc.Humanoid)
		if spot.Table then
			if spot.Props then
				spot.Props:Destroy()
			end
			spot.Props = serveFood(spot)
		end
		return
	end
	faceTowards(npc, npc.Root.Position + spot.Part.CFrame.LookVector)
end

local function vacate(npc: NPC, spot: IndoorSpot)
	if npc.Humanoid.Sit then
		npc.Humanoid.Sit = false
	end
	if spot.Props then
		spot.Props:Destroy()
		spot.Props = nil
	end
end

------------------------------------------------------------------ Errands

local overlap = OverlapParams.new()
overlap.RespectCanCollide = true

local function areaCentre(area): Vector3
	local c = (area.Min + area.Max) / 2
	return Vector3.new(c.X, 0, c.Y)
end

local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Exclude
groundRay.RespectCanCollide = true

-- A walkable ground point in the area: the ground there is low (street level, not the top of a table,
-- fountain or counter) and there's head room clear of props.
local function randomPoint(area, rng: Random): Vector3?
	overlap.FilterDescendantsInstances = { folder }
	groundRay.FilterDescendantsInstances = { folder }
	for _ = 1, 8 do
		local x, z = rng:NextNumber(area.Min.X, area.Max.X), rng:NextNumber(area.Min.Y, area.Max.Y)
		local hit = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -60, 0), groundRay)
		if hit and hit.Position.Y > 18 then
			-- a high deck (the skyway): look for ground under it; lower roofs still reject the point
			hit = workspace:Raycast(Vector3.new(x, hit.Position.Y - 4, z), Vector3.new(0, -40, 0), groundRay)
		end
		if hit and hit.Position.Y < 1.2 then
			local clearAt = hit.Position + Vector3.new(0, 2.7, 0)
			if #workspace:GetPartBoundsInBox(CFrame.new(clearAt), Vector3.new(4, 4, 4), overlap) == 0 then
				return hit.Position
			end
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
		npc.Busy = true
		interruptibleWait(npc, token, rng:NextNumber(15, 40))
		npc.Busy = false
		if npc.Humanoid.Sit then
			npc.Humanoid.Sit = false
		end
	end
	bench.Taken = nil
	return true
end

local function visitIndoors(npc: NPC, token: number, rng: Random): boolean
	local free = {}
	for _, spot in indoorSpots do
		if not spot.Taken and not spot.Reserved and spot.Part.Parent and flatDistance(spot.Part.Position, npc.Root.Position) < cfg.NextAreaRange then
			table.insert(free, spot)
		end
	end
	if #free == 0 then
		return false
	end
	local spot = pickSpot(free) :: IndoorSpot
	spot.Taken = npc
	npc.Walking = true
	local arrived = walk(npc, spot.Part.Position, token)
	npc.Walking = false
	if arrived and npc.Token == token then
		occupy(npc, spot)
		npc.Busy = true -- shopping or eating: a drummer outside doesn't pull them away
		interruptibleWait(npc, token, rng:NextNumber(cfg.IndoorStay.Min, cfg.IndoorStay.Max))
		npc.Busy = false
	end
	vacate(npc, spot)
	spot.Taken = nil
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
		if npc.Home then
			-- role NPCs (priests) stroll and pause around their own area only
			local spot = randomPoint(npc.Home, rng)
			if spot then
				npc.Walking = true
				local arrived = walk(npc, spot, token)
				npc.Walking = false
				if arrived then
					interruptibleWait(npc, token, rng:NextNumber(4, 12))
				end
			end
			task.wait(0.5)
			continue
		end
		if rng:NextNumber() < cfg.BenchChance and sitOnBench(npc, token, rng) then
			continue
		end
		if rng:NextNumber() < cfg.IndoorChance and visitIndoors(npc, token, rng) then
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

local function spawnNPC(at: Vector3, stashed: boolean?, role: string?): NPC
	local rng = Random.new()
	local model = newBody(rng, role)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = cfg.WalkSpeed * rng:NextNumber(0.85, 1.15) * (if role then 0.8 else 1)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local premium = role == nil and premiumCount < cfg.MaxPremium and rng:NextNumber() < cfg.PremiumChance
	if premium then
		premiumCount += 1
		makePremium(model)
	end

	standAt(model, CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0))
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
		Role = role,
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

-- A walkable ground point inside an area ({ Min, Max } Vector2s, like Jobs.NPC.Areas entries), or nil.
function NPCs.RandomPoint(area, rng: Random?): Vector3?
	return randomPoint(area, rng or Random.new())
end

-- A walkable open-ground point near pos (a character root height, ~3 above the floor): floor at about
-- the same level with head room, or nil (on a counter, in a wall or a stall...). Cast from just above
-- pos, so it works under roofs (the market hall) too. Used to place drum crowds where NPCs can stand.
function NPCs.OpenGround(pos: Vector3): Vector3?
	overlap.FilterDescendantsInstances = { folder }
	groundRay.FilterDescendantsInstances = { folder }
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), groundRay)
	if not hit or hit.Position.Y > pos.Y - 1.8 then
		return nil
	end
	if #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.new(0, 2.7, 0)), Vector3.new(3, 4, 3), overlap) > 0 then
		return nil
	end
	return hit.Position
end

-- Nearest NPC running its own errands within radius of position. NPCs busy shopping, eating or
-- sitting, and role NPCs (priests), aren't free.
function NPCs.FindFree(position: Vector3, radius: number): NPC?
	local best, bestDistance = nil, radius
	for _, npc in all do
		if npc.Owner == nil and not npc.Stashed and not npc.Busy and not npc.Role and npc.Model.Parent then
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
	standAt(npc.Model, cframe)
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

-- A new NPC standing at a point (e.g. an indoor spot), already claimed by owner. With a role (e.g.
-- "Guard") it wears that role's outfit and is never borrowed by other jobs.
function NPCs.SpawnAt(position: Vector3, facing: Vector3, owner: string, role: string?): NPC
	local npc = spawnNPC(position, nil, role)
	npc.Owner = owner
	standAt(npc.Model, CFrame.lookAt(position, position + facing * FLAT))
	return npc
end

-- Indoor spots inside a building (descendants of container). Services that run a building (Bukas
-- Pinto) mark them Reserved so roaming NPCs don't wander in without going through the door job.
function NPCs.IndoorSpotsIn(container: Instance): { BasePart }
	local list = {}
	for _, spot in indoorSpots do
		if spot.Part:IsDescendantOf(container) then
			table.insert(list, spot.Part)
		end
	end
	return list
end

function NPCs.ReserveSpots(parts: { BasePart })
	for _, spot in indoorSpots do
		if table.find(parts, spot.Part) then
			spot.Reserved = true
		end
	end
end

-- Takes a free spot from parts for npc (a seat, a place in the queue or something to browse).
-- Returns the part, or nil if all are taken.
function NPCs.TakeSpot(parts: { BasePart }, npc: NPC): BasePart?
	local free = {}
	for _, spot in indoorSpots do
		if not spot.Taken and table.find(parts, spot.Part) then
			table.insert(free, spot)
		end
	end
	local spot = pickSpot(free)
	if not spot then
		return nil
	end
	spot.Taken = npc
	return spot.Part
end

-- Call once the NPC has reached its spot: sits (with food on the table) or faces the spot's front.
function NPCs.Occupy(npc: NPC, part: BasePart)
	local spot = spotOf(part)
	if spot then
		occupy(npc, spot)
	end
end

-- Stands up and clears the table before the NPC walks away.
function NPCs.Vacate(npc: NPC, part: BasePart)
	local spot = spotOf(part)
	if spot then
		vacate(npc, spot)
	end
end

function NPCs.FreeSpot(part: BasePart)
	local spot = spotOf(part)
	if spot then
		spot.Taken = nil
		if spot.Props then
			spot.Props:Destroy()
			spot.Props = nil
		end
	end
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
		-- players sit with a prompt (walking over the seat doesn't snap them onto it)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Sit"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 6
		prompt.RequiresLineOfSight = false
		prompt.Parent = seat
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			prompt.Enabled = seat.Occupant == nil
		end)
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not humanoid or humanoid.Health <= 0 or humanoid.Sit or seat.Occupant then
				return
			end
			if player:GetAttribute("Drumming") or player:GetAttribute("Begging") or player:GetAttribute("KnockedOut") or player:GetAttribute("Busy") then
				return
			end
			seat:Sit(humanoid)
		end)
	end
end

-- Stall vendors: a standing NPC on each part tagged VendorSpot, facing the spot's front.
-- They don't roam and other services can't claim them.
local function spawnVendor(spot: Instance)
	if not spot:IsA("BasePart") then
		return
	end
	local rng = Random.new()
	local model = newBody(rng)
	model.Name = "Vendor"
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local base = spot.Position - Vector3.new(0, spot.Size.Y / 2, 0)
	standAt(model, CFrame.lookAt(base, base + spot.CFrame.LookVector * FLAT))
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
	foodFolder = Instance.new("Folder")
	foodFolder.Name = "DinerFood"
	foodFolder.Parent = workspace
	for _, part in CollectionService:GetTagged("NPCIndoorSpot") do
		if part:IsA("BasePart") then
			table.insert(indoorSpots, {
				Part = part,
				Taken = nil,
				Kind = (part:GetAttribute("Kind") :: string?) or "Browse",
				Order = (part:GetAttribute("Order") :: number?) or 1,
				SeatCFrame = part:GetAttribute("SeatCFrame") :: CFrame?,
				Table = part:GetAttribute("Table") :: Vector3?,
				Food = part:GetAttribute("Food") :: string?,
			})
		end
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
		-- role NPCs: priests around each church (one Home area per group)
		for role, r in cfg.Roles or {} do
			for _, area in r.Areas or { r.Area } do
				for _ = 1, area.Count or r.Count do
					local at = randomPoint(area, rng)
					if at then
						local npc = spawnNPC(at, false, role)
						npc.Home = area
					end
					task.wait(0.05)
				end
			end
		end
	end)
end

return NPCs
