--!strict
-- Spins the ceiling fan blades (MeshParts tagged CeilingFanBlades, Axis attribute = the hub, from
-- WorldKit.BarangayKit). Client only: fans within RADIUS of the camera turn in one BulkMoveTo per
-- frame; the rest stay where they are.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "CeilingFanBlades"
local RADIUS = 70
local SPEED = math.rad(400) -- radians per second (just over one turn a second)
local RESCAN_EVERY = 0.5

type Fan = { Part: BasePart, Rest: CFrame, Axis: Vector3 }

local fans: { [BasePart]: Fan } = {}
local near: { Fan } = {}

local function add(part: Instance)
	if part:IsA("BasePart") and not fans[part] then
		local axis = part:GetAttribute("Axis")
		if typeof(axis) == "Vector3" then
			fans[part] = { Part = part, Rest = part.CFrame, Axis = axis }
		end
	end
end

for _, p in CollectionService:GetTagged(TAG) do
	add(p)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(p)
	fans[p :: BasePart] = nil
end)

local sinceScan = RESCAN_EVERY
local angle = 0
local parts: { BasePart } = {}
local cframes: { CFrame } = {}

RunService.RenderStepped:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	sinceScan += dt
	if sinceScan >= RESCAN_EVERY then
		sinceScan = 0
		table.clear(near)
		local cam = camera.CFrame.Position
		for part, fan in fans do
			if part.Parent and (fan.Axis - cam).Magnitude < RADIUS then
				table.insert(near, fan)
			end
		end
	end
	if #near == 0 then
		return
	end
	angle = (angle + SPEED * dt) % (math.pi * 2)
	table.clear(parts)
	table.clear(cframes)
	for _, fan in near do
		local spin = CFrame.new(fan.Axis) * CFrame.Angles(0, angle, 0) * CFrame.new(-fan.Axis)
		table.insert(parts, fan.Part)
		table.insert(cframes, spin * fan.Rest)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end)
