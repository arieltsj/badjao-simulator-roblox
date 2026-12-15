--!strict
-- Trading button on the right rail, disabled until trading ships (GDD Phase 3).
-- Clicking it only shows a "Coming soon" tooltip.

local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local gui = UIKit.screen("Trading", 2)

local button = UIKit.iconButton({
	Name = "TradeButton",
	Icon = UIKit.Icons.Trade,
	Label = "Trade",
	Position = UDim2.new(1, -16, 0.5, 148),
	AnchorPoint = Vector2.new(1, 0.5),
	AutoButtonColor = false,
	Parent = gui,
})
local icon = button:FindFirstChild("Icon") :: ImageLabel
icon.ImageTransparency = 0.5
local caption = button:FindFirstChild("Caption") :: TextLabel?
if caption then
	caption.TextTransparency = 0.4
end

-- "SOON" badge on the top-right corner
local badge = UIKit.new("Frame", {
	Name = "Soon",
	Size = UDim2.fromOffset(40, 16),
	Position = UDim2.new(1, 6, 0, -6),
	AnchorPoint = Vector2.new(1, 0),
	BackgroundColor3 = C.Accent,
	Parent = button,
}, { UIKit.corner(8) })
UIKit.label({
	Size = UDim2.fromScale(1, 1),
	Text = "SOON",
	TextColor3 = Color3.fromRGB(43, 32, 48),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 11,
	Parent = badge,
})

local tip = UIKit.panel({
	Name = "ComingSoon",
	Size = UDim2.fromOffset(0, 40),
	AutomaticSize = Enum.AutomaticSize.X,
	Position = UDim2.new(1, -92, 0.5, 148),
	AnchorPoint = Vector2.new(1, 0.5),
	Visible = false,
	Parent = gui,
}, { UIKit.padding(10, 14) })
local tipLabel = UIKit.label({
	Size = UDim2.fromScale(0, 1),
	AutomaticSize = Enum.AutomaticSize.X,
	Text = "Trading is coming soon!",
	Parent = tip,
})

local hideAt = 0
button.Activated:Connect(function()
	tip.Visible = true
	tipLabel.TextTransparency = 0
	hideAt = os.clock() + 2
	task.delay(2, function()
		if os.clock() >= hideAt then
			TweenService:Create(tipLabel, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			task.wait(0.3)
			if os.clock() >= hideAt then
				tip.Visible = false
			end
		end
	end)
end)
