--!strict
-- Beg button: shown while you stand inside the begging area (the Plaza). Press it, G on keyboard, or
-- L1 on gamepad to sit down and beg where you stand; press it again (or Jump) to stand up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors
local gui = UIKit.screen("Begging", 2)

local button = UIKit.new("TextButton", {
	Name = "BegButton",
	Size = UDim2.fromOffset(0, 46),
	AutomaticSize = Enum.AutomaticSize.X,
	Position = UDim2.new(0.5, 0, 1, -96),
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundColor3 = C.Accent,
	Text = "",
	AutoButtonColor = true,
	Visible = false,
	Parent = gui,
}, {
	UIKit.corner(23),
	UIKit.padding(0, 18),
	UIKit.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
local icon = UIKit.icon(UIKit.Icons.Beg, { Size = UDim2.fromOffset(32, 32), LayoutOrder = 1, Parent = button })
local text = UIKit.label({
	Size = UDim2.fromOffset(0, 46),
	AutomaticSize = Enum.AutomaticSize.X,
	TextScaled = false,
	TextSize = 19,
	TextColor3 = C.Dark,
	LayoutOrder = 2,
	Parent = button,
})
local hint = UIKit.label({
	Size = UDim2.fromOffset(0, 46),
	AutomaticSize = Enum.AutomaticSize.X,
	TextScaled = false,
	TextSize = 15,
	Font = UIKit.Fonts.Regular,
	Text = "G",
	TextTransparency = 0.35,
	TextColor3 = C.Dark,
	LayoutOrder = 3,
	Parent = button,
})

local function refresh()
	local begging = player:GetAttribute("Begging") == true
	local canBeg = player:GetAttribute("InBegZone") == true and not player:GetAttribute("KnockedOut")
		and not player:GetAttribute("Drumming")
	button.Visible = begging or canBeg
	text.Text = if begging then "Stand up" else "Beg here"
	button.BackgroundColor3 = if begging then C.Panel else C.Accent
	button.BackgroundTransparency = if begging then UIKit.PanelTransparency else 0
	text.TextColor3 = if begging then C.Text else C.Dark
	hint.TextColor3 = text.TextColor3
	icon.Visible = not begging
end
for _, name in { "Begging", "InBegZone", "KnockedOut", "Drumming" } do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
refresh()

local context = UIKit.new("InputContext", { Name = "BegContext", Parent = script })
local action = UIKit.new("InputAction", { Name = "ToggleBeg", Parent = context })
UIKit.new("InputBinding", { Name = "Keyboard", KeyCode = Enum.KeyCode.G, Parent = action })
UIKit.new("InputBinding", { Name = "Gamepad", KeyCode = Enum.KeyCode.ButtonL1, Parent = action })
UIKit.new("InputBinding", { Name = "Touch", UIButton = button, Parent = action })
action.Pressed:Connect(function()
	if player:GetAttribute("Begging") then
		Remotes.Beg:FireServer(false)
	elseif button.Visible then
		Remotes.Beg:FireServer(true)
	end
end)
