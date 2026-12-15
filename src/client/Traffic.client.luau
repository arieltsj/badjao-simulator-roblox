--!strict
-- Highway traffic on the client: animates the cars from the motion segment the server puts on each
-- car model, lights the stoplight lamps from the shared cycle (TrafficMath) and plays the crosswalk ding
-- when they turn yellow, and shows a car's
-- "Wipe Windshield" prompt only when this player can use it (Wiper in hand, Lv 10, the car waiting at
-- a light, not wiped yet). While the prompt is held, the grime on that windshield wipes away.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jobs = require(Shared.GameData.Jobs)
local Leveling = require(Shared.GameData.Leveling)
local TrafficMath = require(Shared.TrafficMath)

local player = Players.LocalPlayer
local cfg = Jobs.Traffic
local wipeCfg = Jobs.Wiping
local MIN_LEVEL = Leveling.Unlocks.WindshieldWiping

local folder = workspace:WaitForChild("Traffic") :: Folder

type CarView = {
	Model: Model,
	Parts: { BasePart },
	Offsets: { CFrame },
	Grime: BasePart?,
	Prompt: ProximityPrompt?,
	LastX: number?,
	Fade: number,
	GrimeFade: number,
}

local cars: { [Model]: CarView } = {}
local LANES = {}
for _, lane in cfg.Lanes do
	LANES[lane.Name] = lane
end
local holding: { Car: CarView, Since: number, Duration: number }? = nil

local function cache(model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local pivot = model:GetPivot()
	local view: CarView = {
		Model = model,
		Parts = {},
		Offsets = {},
		Grime = model:FindFirstChild("Grime") :: BasePart?,
		Prompt = nil,
		LastX = nil,
		Fade = -1,
		GrimeFade = -1,
	}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(view.Parts, d)
			table.insert(view.Offsets, pivot:ToObjectSpace(d.CFrame))
		end
	end
	local windshield = model:FindFirstChild("Windshield")
	view.Prompt = windshield and windshield:FindFirstChildOfClass("ProximityPrompt")
	if view.Prompt then
		view.Prompt.Enabled = false
	end
	cars[model] = view
end

local function track(model: Instance)
	if not model:IsA("Model") then
		return
	end
	task.defer(function()
		-- wait for the whole model (it streams in as one) and its prompt
		local windshield = model:WaitForChild("Windshield", 10)
		if windshield then
			windshield:WaitForChild("WipePrompt", 10)
		end
		cache(model)
	end)
end

folder.ChildAdded:Connect(track)
folder.ChildRemoved:Connect(function(child)
	cars[child :: Model] = nil
end)
for _, child in folder:GetChildren() do
	track(child)
end

------------------------------------------------------------------ Moving the cars

local function num(model: Model, name: string): number
	return (model:GetAttribute(name) :: number?) or 0
end

local function setFade(view: CarView, fade: number)
	if math.abs(fade - view.Fade) < 0.02 then
		return
	end
	view.Fade = fade
	for _, p in view.Parts do
		if p ~= view.Grime then
			p.LocalTransparencyModifier = fade
		end
	end
	view.GrimeFade = -1 -- recompute with the new fade
end

local function setGrime(view: CarView, wiped: number)
	local grime = view.Grime
	if not grime then
		return
	end
	local v = math.max(view.Fade, wiped)
	if math.abs(v - view.GrimeFade) < 0.02 then
		return
	end
	view.GrimeFade = v
	grime.LocalTransparencyModifier = v
end

local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	for model, view in cars do
		if model:GetAttribute("Hidden") then
			view.LastX = nil
			continue
		end
		local x = TrafficMath.X(num(model, "X0"), num(model, "X1"), num(model, "T0"), num(model, "T1"), num(model, "Ease"), t)
		local dir = num(model, "Dir")
		-- fade in after the lane start, out before its end
		local lane = LANES[model:GetAttribute("Lane") :: string? or ""]
		if not lane then
			continue
		end
		local fromStart = (x - lane.From) * dir
		local toEnd = (lane.To - x) * dir
		setFade(view, 1 - math.clamp(math.min(fromStart, toEnd) / cfg.FadeDistance, 0, 1))
		-- grime: gone once wiped, wiping away while this player holds the prompt
		local wiped = if model:GetAttribute("Clean") then 1 else 0
		if holding and holding.Car == view then
			wiped = math.max(wiped, math.clamp((os.clock() - holding.Since) / holding.Duration, 0, 1) * 0.85)
		end
		setGrime(view, wiped)
		if view.LastX and math.abs(view.LastX - x) < 0.001 then
			continue -- waiting at a light: already in place
		end
		view.LastX = x
		local p, ahead
		if lane.Axis == "Z" then
			p, ahead = Vector3.new(lane.C, cfg.RoadY, x), Vector3.new(0, 0, dir)
		else
			p, ahead = Vector3.new(x, cfg.RoadY, lane.C), Vector3.new(dir, 0, 0)
		end
		local pivot = CFrame.lookAt(p, p + ahead)
		for i, part in view.Parts do
			table.insert(bulkParts, part)
			table.insert(bulkCFrames, pivot * view.Offsets[i])
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

------------------------------------------------------------------ Prompts

local function canWipe(): (boolean, string?)
	local rarity = player:GetAttribute("WiperRarity") :: string?
	if player:GetAttribute("ActiveTool") ~= "Wiper" or not rarity then
		return false, nil
	end
	if ((player:GetAttribute("Level") :: number?) or 1) < MIN_LEVEL then
		return false, nil
	end
	if player:GetAttribute("KnockedOut") or player:GetAttribute("Begging") then
		return false, nil
	end
	return true, rarity
end

task.spawn(function()
	while true do
		task.wait(0.2)
		local t = workspace:GetServerTimeNow()
		local ok, rarity = canWipe()
		local hold = if rarity then wipeCfg.HoldSeconds[rarity] or wipeCfg.HoldSeconds.Common else wipeCfg.HoldSeconds.Common
		for model, view in cars do
			local prompt = view.Prompt
			if not prompt then
				continue
			end
			local stoppedUntil = num(model, "StoppedUntil")
			local show = ok
				and not model:GetAttribute("Hidden")
				and not model:GetAttribute("Clean")
				and t >= num(model, "T1")
				and t < stoppedUntil - wipeCfg.MinTimeLeft
			if prompt.Enabled ~= show then
				prompt.Enabled = show
			end
			if prompt.HoldDuration ~= hold then
				prompt.HoldDuration = hold
			end
		end
	end
end)

local function viewFor(prompt: ProximityPrompt): CarView?
	for _, view in cars do
		if view.Prompt == prompt then
			return view
		end
	end
	return nil
end

ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
	if prompt.Name ~= "WipePrompt" then
		return
	end
	local view = viewFor(prompt)
	if view then
		holding = { Car = view, Since = os.clock(), Duration = math.max(prompt.HoldDuration, 0.1) }
	end
end)

ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
	if prompt.Name == "WipePrompt" then
		holding = nil
	end
end)

------------------------------------------------------------------ Stoplight lamps

local ON = { Red = Color3.fromRGB(255, 50, 40), Yellow = Color3.fromRGB(255, 190, 30), Green = Color3.fromRGB(40, 230, 90) }
local OFF = { Red = Color3.fromRGB(70, 20, 20), Yellow = Color3.fromRGB(70, 55, 15), Green = Color3.fromRGB(15, 55, 25) }

-- Crosswalk ding: one AudioPlayer wired to an emitter on each stoplight, played when the lights turn
-- yellow (heard only near the junction).
local dingPlayer = Instance.new("AudioPlayer")
dingPlayer.Name = "CrosswalkDing"
dingPlayer.Asset = cfg.DingSound
dingPlayer.Volume = 0.8
dingPlayer.Parent = player:WaitForChild("PlayerScripts")
local dingEmitters: { [BasePart]: AudioEmitter } = {}

local function ding()
	for _, light in CollectionService:GetTagged("Stoplight") do
		if light:IsA("BasePart") and not dingEmitters[light] then
			local emitter = Instance.new("AudioEmitter")
			emitter.Name = "DingEmitter"
			emitter:SetDistanceAttenuation({ [0] = 1, [40] = 0.5, [90] = 0 })
			emitter.Parent = light
			local wire = Instance.new("Wire")
			wire.SourceInstance = dingPlayer
			wire.TargetInstance = emitter
			wire.Parent = emitter
			dingEmitters[light] = emitter
		end
	end
	for light, emitter in dingEmitters do
		if not light.Parent then
			emitter:Destroy()
			dingEmitters[light] = nil
		end
	end
	if dingPlayer.IsReady then
		dingPlayer.TimePosition = 0
		dingPlayer:Play()
	end
end

local lastState: string? = nil
local function paintLamps(state: string, force: boolean)
	if state == lastState and not force then
		return
	end
	if state == "Yellow" and lastState == "Green" then
		task.spawn(ding)
	end
	lastState = state
	for _, light in CollectionService:GetTagged("Stoplight") do
		local lamps = light:FindFirstChild("Lamps")
		if not lamps then
			continue
		end
		for _, lamp in lamps:GetChildren() do
			if lamp:IsA("BasePart") and ON[lamp.Name] then
				local lit = lamp.Name == state
				lamp.Color = if lit then ON[lamp.Name] else OFF[lamp.Name]
				lamp.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
end

-- lamps stream in with the map: repaint when one arrives
CollectionService:GetInstanceAddedSignal("Stoplight"):Connect(function()
	task.wait(0.5)
	if lastState then
		paintLamps(lastState, true)
	end
end)

task.spawn(function()
	local n = 0
	while true do
		local epoch = folder:GetAttribute("Epoch") :: number?
		if epoch then
			local state = TrafficMath.Light(workspace:GetServerTimeNow(), epoch)
			paintLamps(state, n % 25 == 0) -- every 5 s, repaint all (lamps stream in with the map)
		end
		n += 1
		task.wait(0.2)
	end
end)
