--!strict
-- Sprint input: hold Left Shift or press in the left stick (L3); on touch, tap the Run button to toggle.
-- The server sets the actual speed (Sprint service).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local gui = UIKit.screen("Sprint", 2)

local runButton = UIKit.iconButton({
	Name = "RunButton",
	Icon = UIKit.Icons.Sprint,
	Label = "Run",
	Key = "Shift",
	Position = UDim2.new(1, -16, 0.5, 74),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = gui,
})

local held = false -- keyboard / gamepad hold
local toggled = false -- touch toggle

local function send()
	local on = held or toggled
	Remotes.Sprint:FireServer(on)
	UIKit.setActive(runButton, on)
end

-- Always shown so players learn Sprint exists; the key hint only shows with a keyboard.
local function refreshVisibility()
	local key = runButton:FindFirstChild("Key") :: TextLabel?
	if key then
		key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshVisibility)
refreshVisibility()

local context = UIKit.new("InputContext", { Name = "SprintContext", Parent = script })
local holdAction = UIKit.new("InputAction", { Name = "SprintHold", Parent = context })
UIKit.new("InputBinding", { Name = "Keyboard", KeyCode = Enum.KeyCode.LeftShift, Parent = holdAction })
UIKit.new("InputBinding", { Name = "Gamepad", KeyCode = Enum.KeyCode.ButtonL3, Parent = holdAction })
holdAction.Pressed:Connect(function()
	held = true
	send()
end)
holdAction.Released:Connect(function()
	held = false
	send()
end)

local toggleAction = UIKit.new("InputAction", { Name = "SprintToggle", Parent = context })
UIKit.new("InputBinding", { Name = "Touch", UIButton = runButton, Parent = toggleAction })
toggleAction.Pressed:Connect(function()
	toggled = not toggled
	send()
end)

-- A respawn or knockout ends a touch toggle.
player.CharacterAdded:Connect(function()
	toggled = false
	send()
end)
