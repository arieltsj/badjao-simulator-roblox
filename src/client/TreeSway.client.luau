--!strict
-- Gentle wind sway for the Blender mesh trees (models tagged MeshTree, built by WorldKit.TreeLibrary).
-- Client only and cheap: only canopies within SWAY_RADIUS of the camera move, at SWAY_HZ, in one
-- BulkMoveTo call; trees leaving the radius snap back to rest. Off at low graphics quality.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "MeshTree"
local SWAY_RADIUS = 80
local SWAY_HZ = 30
local RESCAN_EVERY = 0.5 -- seconds between "which trees are near" checks
local MIN_QUALITY = 4 -- Roblox graphics level 1..10; below this, no sway

type Piece = { Part: BasePart, Rest: CFrame, Hinge: Vector3 }
type Tree = { Model: Model, Pieces: { Piece }, Phase: number, Amp: number, Speed: number }

local trees: { [Model]: Tree } = {}
local near: { Tree } = {}

local function collect(model: Model): Tree
	local tree = trees[model]
	if not tree then
		local palm = model:GetAttribute("Species") == "coconut" or model:GetAttribute("Species") == "royal"
		local p = model:GetPivot().Position
		tree = {
			Model = model,
			Pieces = {},
			Phase = (p.X * 0.37 + p.Z * 0.23) % (math.pi * 2),
			Amp = math.rad(if palm then 2.6 else 1.4),
			Speed = if palm then 1.3 else 0.9,
		}
		trees[model] = tree
	end
	-- Parts may stream in after the model, so pick up any canopy not seen yet.
	local known: { [BasePart]: boolean } = {}
	for _, piece in tree.Pieces do
		known[piece.Part] = true
	end
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name:find("^Canopy") and not known[child] then
			-- Hinge at the canopy's lower side, nearest the trunk, so leaves rock instead of sliding.
			local hinge = child.Position - Vector3.new(0, child.Size.Y * 0.45, 0)
			table.insert(tree.Pieces, { Part = child, Rest = child.CFrame, Hinge = hinge })
		end
	end
	return tree
end

local function rest(tree: Tree)
	local parts, cframes = {}, {}
	for _, piece in tree.Pieces do
		if piece.Part.Parent then
			table.insert(parts, piece.Part)
			table.insert(cframes, piece.Rest)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
	trees[inst :: Model] = nil
end)

local function enabled(): boolean
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	-- 0 = Automatic: let it run; the engine already lowers detail on weak devices.
	return not ok or level == 0 or level >= MIN_QUALITY
end

local wasEnabled = true
local function rescan()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local on = enabled()
	local focus = camera.CFrame.Position
	local nowNear: { Tree } = {}
	local keep: { [Tree]: boolean } = {}
	if on then
		for _, inst in CollectionService:GetTagged(TAG) do
			if inst:IsA("Model") and inst:IsDescendantOf(workspace) then
				if (inst:GetPivot().Position - focus).Magnitude < SWAY_RADIUS then
					local tree = collect(inst)
					table.insert(nowNear, tree)
					keep[tree] = true
				end
			end
		end
	end
	for _, tree in near do
		if not keep[tree] then
			rest(tree)
		end
	end
	near = nowNear
	wasEnabled = on
end

local sinceScan, sinceStep = math.huge, 0
RunService.Heartbeat:Connect(function(dt)
	sinceScan += dt
	if sinceScan >= RESCAN_EVERY then
		sinceScan = 0
		rescan()
	end
	sinceStep += dt
	if sinceStep < 1 / SWAY_HZ or not wasEnabled or #near == 0 then
		return
	end
	sinceStep = 0
	local t = os.clock()
	local parts, cframes = {}, {}
	for _, tree in near do
		-- Two slow waves give an irregular gust; each canopy is a little out of step with the next.
		for i, piece in tree.Pieces do
			if piece.Part.Parent then
				local w = t * tree.Speed + tree.Phase + i * 0.7
				local ax = (math.sin(w) + 0.4 * math.sin(w * 2.3)) * tree.Amp
				local az = math.sin(w * 0.8 + 1.1) * tree.Amp * 0.6
				local hinge = CFrame.new(piece.Hinge)
				table.insert(parts, piece.Part)
				table.insert(cframes, hinge * CFrame.Angles(ax, 0, az) * hinge:Inverse() * piece.Rest)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
