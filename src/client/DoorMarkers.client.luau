--!strict
-- Bukas Pinto markers above shop doors, visible from far away:
--   "Going in"   (green arrow in)   a customer is walking up to go inside
--   "Coming out" (orange arrow out) a customer inside is about to come out
-- While the door prompt is open, a bar shows how long is left. Below Lv 3 the marker says so.
-- The server drives it with the door's Waiting and WindowEndsAt attributes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Leveling = require(ReplicatedStorage.Shared.GameData.Leveling)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors
local MIN_LEVEL = Leveling.Unlocks.BukasPinto

type Marker = { Gui: BillboardGui, Icon: ImageLabel, Text: TextLabel, Fill: Frame, Track: Frame }
local markers: { [BasePart]: Marker } = {}

local function build(door: BasePart): Marker
	local gui = Instance.new("BillboardGui")
	gui.Name = "DoorMarker"
	gui.Size = UDim2.fromOffset(150, 52)
	gui.StudsOffset = Vector3.new(0, 8, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 220
	gui.Adornee = door
	gui.Enabled = false
	local pill = UIKit.new("Frame", {
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.25,
		Parent = gui,
	}, { UIKit.corner(20) })
	local icon = UIKit.icon(UIKit.Icons.DoorIn, {
		Size = UDim2.fromOffset(32, 32),
		Position = UDim2.new(0, 6, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = pill,
	})
	local text = UIKit.label({
		Size = UDim2.new(1, -50, 0, 18),
		Position = UDim2.new(0, 44, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Font = UIKit.Fonts.Heavy,
		Parent = pill,
	})
	local track = UIKit.new("Frame", {
		Size = UDim2.new(0.8, 0, 0, 6),
		Position = UDim2.new(0.5, 0, 1, -2),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.3,
		Visible = false,
		Parent = gui,
	}, { UIKit.corner(3) })
	local fill = UIKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Accent, Parent = track }, { UIKit.corner(3) })
	gui.Parent = player:WaitForChild("PlayerGui")
	return { Gui = gui, Icon = icon, Text = text, Fill = fill, Track = track }
end

local function refresh(door: BasePart, marker: Marker)
	local waiting = door:GetAttribute("Waiting") :: string?
	marker.Gui.Enabled = waiting ~= nil
	if not waiting then
		return
	end
	local level = (player:GetAttribute("Level") :: number?) or 1
	local out = waiting == "out"
	marker.Icon.Image = if out then UIKit.Icons.DoorOut else UIKit.Icons.DoorIn
	if level < MIN_LEVEL then
		marker.Text.Text = `Lv {MIN_LEVEL} job`
		marker.Text.TextColor3 = C.Muted
	else
		marker.Text.Text = if out then "Coming out!" else "Going in!"
		marker.Text.TextColor3 = if out then Color3.fromRGB(255, 190, 80) else C.Good
	end
end

local function add(door: Instance)
	if not door:IsA("BasePart") or markers[door] then
		return
	end
	local marker = build(door)
	markers[door] = marker
	door:GetAttributeChangedSignal("Waiting"):Connect(function()
		refresh(door, marker)
	end)
	refresh(door, marker)
end

local function remove(door: Instance)
	local marker = markers[door :: BasePart]
	if marker then
		marker.Gui:Destroy()
		markers[door :: BasePart] = nil
	end
end

-- Doors stream in and out with StreamingEnabled.
for _, door in CollectionService:GetTagged("BukasPintoDoor") do
	add(door)
end
CollectionService:GetInstanceAddedSignal("BukasPintoDoor"):Connect(add)
CollectionService:GetInstanceRemovedSignal("BukasPintoDoor"):Connect(remove)
player:GetAttributeChangedSignal("Level"):Connect(function()
	for door, marker in markers do
		refresh(door, marker)
	end
end)

-- Countdown bar while the prompt is open.
RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	for door, marker in markers do
		local endsAt = door:GetAttribute("WindowEndsAt") :: number?
		if marker.Gui.Enabled and endsAt then
			local left = math.max(0, endsAt - now)
			marker.Track.Visible = true
			marker.Fill.Size = UDim2.fromScale(math.clamp(left / 4, 0, 1), 1)
		else
			marker.Track.Visible = false
		end
	end
end)
