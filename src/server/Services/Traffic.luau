--!strict
-- Highway traffic (Jobs.Traffic). Cars loop along the highway lanes and stop at red lights.
--
-- The server plans each car's motion as segments (steady, slowing to a stop, pulling away) and puts the
-- current segment on the car model as attributes; the client animates the car from them, so nothing is
-- sent per frame. The lights need no updates either: everyone computes them from the Epoch attribute on
-- workspace.Traffic (see TrafficMath).
--
-- Car model attributes: Lane, Axis ("X" or "Z", the axis the lane runs along), C (the lane's fixed
-- coordinate on the other axis), Dir, X0, X1 (positions along the axis), T0, T1, Ease, Hidden,
-- StoppedUntil (server time the car pulls away; 0 while driving), StopId (counts stops), Clean (wiped
-- during this trip).
-- The server moves the model itself only when the car stops or hides, so prompts and distance checks
-- are right while it waits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Shared
local Jobs = require(Shared.GameData.Jobs)
local TrafficMath = require(Shared.TrafficMath)
local CarModels = require(script.Parent.Parent.CarModels)

local cfg = Jobs.Traffic
local Ease = TrafficMath.Ease

export type Car = {
	Model: Model,
	Lane: typeof(cfg.Lanes[1]),
	HalfLength: number,
	X: number, -- position along the lane's axis at the end of the current segment
	Stopped: boolean,
	StopId: number,
	DepartAt: number,
}

local Traffic = {}
Traffic.Cars = {} :: { Car }
Traffic.ByModel = {} :: { [Model]: Car }
-- Called with (car) when a car comes to a stop at a light, and when it pulls away.
Traffic.OnStopped = nil :: ((Car) -> ())?
Traffic.OnDeparted = nil :: ((Car) -> ())?

local folder: Folder
local epoch = 0
local HIDE_CF = CFrame.new(0, -200, 0)

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Queue bookkeeping: per lane, stop line and red cycle, how much of the lane is taken by waiting cars.
local queues: { [string]: { Length: number, Count: number } } = {}

local function queueKey(lane, stopX: number, cycle: number): string
	return `{lane.Name}:{stopX}:{cycle}`
end

local function stopLines(lane): { number }
	local list = table.clone(lane.Stops)
	table.sort(list, function(a, b)
		return a * lane.Dir < b * lane.Dir
	end)
	return list
end

local LINES: { [string]: { number } } = {}

local function pose(car: Car, x: number): CFrame
	local lane = car.Lane
	if lane.Axis == "Z" then
		local p = Vector3.new(lane.C, cfg.RoadY, x)
		return CFrame.lookAt(p, p + Vector3.new(0, 0, lane.Dir))
	end
	local p = Vector3.new(x, cfg.RoadY, lane.C)
	return CFrame.lookAt(p, p + Vector3.new(lane.Dir, 0, 0))
end

local function setSegment(car: Car, x1: number, duration: number, ease: number): number
	local t0 = now()
	local m = car.Model
	m:SetAttribute("X0", car.X)
	m:SetAttribute("X1", x1)
	m:SetAttribute("T0", t0)
	m:SetAttribute("T1", t0 + duration)
	m:SetAttribute("Ease", ease)
	car.X = x1
	return t0 + duration
end

local function waitUntil(t: number)
	local d = t - now()
	if d > 0 then
		task.wait(d)
	end
end

-- Where a car is right now (for spawn spacing).
local function currentX(car: Car): number
	local m = car.Model
	local t0 = m:GetAttribute("T0") :: number? or 0
	local t1 = m:GetAttribute("T1") :: number? or 0
	return TrafficMath.X(m:GetAttribute("X0") :: number? or car.X, car.X, t0, t1, m:GetAttribute("Ease") :: number? or 0, now())
end

local function laneStartClear(car: Car): boolean
	for _, other in Traffic.Cars do
		if other ~= car and other.Lane == car.Lane and not other.Model:GetAttribute("Hidden") then
			local d = (currentX(other) - car.Lane.From) * car.Lane.Dir
			if d < cfg.SpawnClearance + other.HalfLength + car.HalfLength then
				return false
			end
		end
	end
	return true
end

local function hide(car: Car)
	car.Model:SetAttribute("Hidden", true)
	car.Model:SetAttribute("StoppedUntil", 0)
	car.Model:PivotTo(HIDE_CF)
end

-- Wait at a stop line (or behind the cars already waiting there) until the light turns green and the
-- cars in front have pulled away.
local function stopAt(car: Car, stopX: number, cycle: number)
	local lane = car.Lane
	local key = queueKey(lane, stopX, cycle)
	local q = queues[key]
	if not q then
		q = { Length = 0, Count = 0 }
		queues[key] = q
	end
	local index = q.Count
	local target = stopX - lane.Dir * (q.Length + car.HalfLength)
	q.Length += car.HalfLength * 2 + cfg.QueueGap
	q.Count += 1

	-- cruise to the braking point, then slow to a stop
	local brakeAt = target - lane.Dir * cfg.BrakeDistance
	if (brakeAt - car.X) * lane.Dir > 0 then
		waitUntil(setSegment(car, brakeAt, TrafficMath.Duration(brakeAt - car.X, cfg.Speed, Ease.Steady), Ease.Steady))
	end
	if (target - car.X) * lane.Dir > 0.05 then
		waitUntil(setSegment(car, target, TrafficMath.Duration(target - car.X, cfg.Speed, Ease.Stop), Ease.Stop))
	end
	car.Model:PivotTo(pose(car, car.X))

	local green = TrafficMath.GreenStart(cycle + 1, epoch)
	car.DepartAt = math.max(green + index * cfg.DepartStagger, now() + 0.3)
	car.Stopped = true
	car.StopId += 1
	car.Model:SetAttribute("StopId", car.StopId)
	car.Model:SetAttribute("StoppedUntil", car.DepartAt)
	if Traffic.OnStopped then
		task.spawn(Traffic.OnStopped, car)
	end
	waitUntil(car.DepartAt)
	car.Stopped = false
	car.Model:SetAttribute("StoppedUntil", 0)
	if Traffic.OnDeparted then
		task.spawn(Traffic.OnDeparted, car)
	end
	-- pull away
	local away = car.X + lane.Dir * cfg.PullAwayDistance
	waitUntil(setSegment(car, away, TrafficMath.Duration(cfg.PullAwayDistance, cfg.Speed, Ease.Start), Ease.Start))
end

-- One trip from the lane start to its end.
local function drive(car: Car)
	local lane = car.Lane
	local lines = LINES[lane.Name]
	car.X = lane.From
	car.Model:SetAttribute("Clean", false)
	car.Model:SetAttribute("X0", lane.From)
	car.Model:SetAttribute("X1", lane.From)
	car.Model:SetAttribute("T0", now())
	car.Model:SetAttribute("T1", now())
	car.Model:PivotTo(pose(car, lane.From))
	car.Model:SetAttribute("Hidden", false)
	while true do
		local nextLine: number? = nil
		for _, sx in lines do
			if (sx - car.X) * lane.Dir > 0.5 then
				nextLine = sx
				break
			end
		end
		if not nextLine then
			waitUntil(setSegment(car, lane.To, TrafficMath.Duration(lane.To - car.X, cfg.Speed, Ease.Steady), Ease.Steady))
			return
		end
		local sx = nextLine :: number
		local arrive = now() + math.abs(sx - car.X) / cfg.Speed
		local state, cycle = TrafficMath.Light(arrive, epoch)
		if state ~= "Green" then
			stopAt(car, sx, cycle)
		else
			-- green on arrival, but cars from the last red may still be pulling away: queue behind them
			local q = queues[queueKey(lane, sx, cycle - 1)]
			local clearAt = TrafficMath.GreenStart(cycle, epoch) + (if q then q.Count * cfg.DepartStagger + 1.5 else 0)
			if q and q.Count > 0 and arrive < clearAt then
				stopAt(car, sx, cycle - 1)
			else
				waitUntil(setSegment(car, sx, TrafficMath.Duration(sx - car.X, cfg.Speed, Ease.Steady), Ease.Steady))
			end
		end
	end
end

local function run(car: Car, rng: Random)
	-- spread the first trips out
	task.wait(rng:NextNumber(0, cfg.RespawnMax * cfg.CarsPerLane / 2))
	while true do
		while not laneStartClear(car) do
			task.wait(0.5)
		end
		drive(car)
		hide(car)
		task.wait(rng:NextNumber(cfg.RespawnMin, cfg.RespawnMax))
	end
end

local function cleanQueues()
	local _, cycle = TrafficMath.Light(now(), epoch)
	for key in queues do
		local c = tonumber(string.match(key, ":(%-?%d+)$"))
		if c and c < cycle - 2 then
			queues[key] = nil
		end
	end
end

------------------------------------------------------------------ Stoplight heads and road paint

local LAMP_OFF = { Red = Color3.fromRGB(70, 20, 20), Yellow = Color3.fromRGB(70, 55, 15), Green = Color3.fromRGB(15, 55, 25) }

local function decorPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- Three lamps on the front of each stoplight housing (its LookVector faces the traffic it controls).
-- The client lights them; their names (Red, Yellow, Green) are what it looks for.
local function buildHeads()
	for _, light in CollectionService:GetTagged("Stoplight") do
		if not light:IsA("BasePart") or light:FindFirstChild("Lamps") then
			continue
		end
		local lamps = Instance.new("Model")
		lamps.Name = "Lamps"
		light.Color = Color3.fromRGB(35, 35, 38)
		local c = light.CFrame
		local face = c * CFrame.new(0, 0, -(light.Size.Z / 2 + 0.05))
		for i, name in { "Red", "Yellow", "Green" } do
			local y = (2 - i) * 1.2
			-- cylinders run along their X axis: turn them to point out of the face
			decorPart(lamps, name, Vector3.new(0.2, 0.95, 0.95), face * CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(90), 0), LAMP_OFF[name], Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			-- visor
			decorPart(lamps, "Visor", Vector3.new(1.1, 0.1, 0.5), face * CFrame.new(0, y + 0.55, -0.25), Color3.fromRGB(25, 25, 28))
		end
		lamps.Parent = light
	end
end

------------------------------------------------------------------ Setup

function Traffic.Epoch(): number
	return epoch
end

function Traffic.Init()
	epoch = now()
	folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder:SetAttribute("Epoch", epoch)
	folder.Parent = workspace
	for _, lane in cfg.Lanes do
		LINES[lane.Name] = stopLines(lane)
	end
	buildHeads()

	local rng = Random.new()
	for _, lane in cfg.Lanes do
		for i = 1, cfg.CarsPerLane do
			local kind = CarModels.Mix[rng:NextInteger(1, #CarModels.Mix)]
			local model = CarModels.Build(kind, rng)
			model.Name = `{lane.Name}{i}_{kind}`
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- moved on the client; always present
			model:SetAttribute("Lane", lane.Name)
			model:SetAttribute("Axis", lane.Axis)
			model:SetAttribute("C", lane.C)
			model:SetAttribute("Dir", lane.Dir)
			model:SetAttribute("Hidden", true)
			model:SetAttribute("StoppedUntil", 0)
			model:SetAttribute("StopId", 0)
			model:PivotTo(HIDE_CF)
			model.Parent = folder
			local car: Car = {
				Model = model,
				Lane = lane,
				HalfLength = CarModels.HalfLength[kind] or 7,
				X = lane.From,
				Stopped = false,
				StopId = 0,
				DepartAt = 0,
			}
			table.insert(Traffic.Cars, car)
			Traffic.ByModel[model] = car
			task.spawn(run, car, Random.new(rng:NextInteger(1, 1e9)))
		end
	end
	task.spawn(function()
		while true do
			task.wait(30)
			cleanQueues()
		end
	end)
end

return Traffic
