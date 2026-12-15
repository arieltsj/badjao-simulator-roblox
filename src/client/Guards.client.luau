--!strict
-- Security guards on the client: the GuardBarrier in front of each guarded door is solid only while
-- this player's Hygiene is below the guard limit, and guards' words show as a speech bubble.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local BLOCK_BELOW = Stats.Hygiene.GuardBlockBelow

local function blocked(): boolean
	local hygiene = player:GetAttribute("Hygiene") :: number?
	return hygiene ~= nil and hygiene < BLOCK_BELOW
end

local function apply()
	local solid = blocked()
	for _, barrier in CollectionService:GetTagged("GuardBarrier") do
		if barrier:IsA("BasePart") and barrier.CanCollide ~= solid then
			barrier.CanCollide = solid
		end
	end
end

player:GetAttributeChangedSignal("Hygiene"):Connect(apply)
-- barriers stream in with their buildings
CollectionService:GetInstanceAddedSignal("GuardBarrier"):Connect(function()
	task.defer(apply)
end)
apply()

------------------------------------------------------------------ Speech bubbles

local bubbles: { [Model]: BillboardGui } = {}

local function showBubble(guard: Model, text: string)
	local head = guard:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local old = bubbles[guard]
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "GuardBubble"
	gui.Size = UDim2.fromOffset(240, 64)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 60
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	frame.BackgroundTransparency = 0.05
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = frame
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = Color3.fromRGB(30, 39, 66)
	label.Text = text
	label.Parent = frame
	local size = Instance.new("UITextSizeConstraint")
	size.MaxTextSize = 18
	size.Parent = label
	gui.Adornee = head
	gui.Parent = head
	bubbles[guard] = gui
	task.delay(4, function()
		if bubbles[guard] == gui then
			bubbles[guard] = nil
		end
		gui:Destroy()
	end)
end

Remotes.GuardSay.OnClientEvent:Connect(function(guard: Model, text: string)
	if typeof(guard) == "Instance" and guard:IsA("Model") and type(text) == "string" then
		showBubble(guard, text)
	end
end)
