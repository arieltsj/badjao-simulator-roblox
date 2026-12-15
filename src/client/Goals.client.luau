--!strict
-- Goal tracker under the stats panel: tells a new player what to do next until they know the basics.
-- The server's Goals service sets the "Goal" Player attribute (the next step's number, 0 when done).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors

-- Indexed by step number; step 1 (joined) is always done before the tracker shows.
local GOALS: { [number]: { Icon: string, Text: string } } = {
	[2] = { Icon = UIKit.Icons.Beg, Text = "Walk east to the Plaza: cross the footbridge over the highway" },
	[3] = { Icon = UIKit.Icons.Beg, Text = "Press Beg to sit down and hold up your sign" },
	[4] = { Icon = UIKit.Icons.Coin, Text = "Wait for a passerby to give you coins" },
	[5] = { Icon = UIKit.Icons.Star, Text = "Keep begging to reach Lv 3 and unlock Bukas Pinto" },
	[6] = { Icon = UIKit.Icons.Star, Text = "Keep begging to reach Lv 3 and unlock Bukas Pinto" },
	[7] = { Icon = UIKit.Icons.DoorIn, Text = "Open a shop door for a customer. Look for the door markers" },
	[8] = { Icon = UIKit.Icons.Alkansya, Text = "Go home and save your coins in your Coin Bank" },
}

local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD") :: ScreenGui
local stats = hud:WaitForChild("Stats") :: Frame

local card = UIKit.panel({
	Name = "Goal",
	Size = UDim2.fromOffset(250, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Visible = false,
	Parent = hud,
}, {
	UIKit.padding(10, 12),
})

local icon = UIKit.icon(UIKit.Icons.Beg, {
	Size = UDim2.fromOffset(30, 30),
	Position = UDim2.fromOffset(0, 2),
	Parent = card,
})
local header = UIKit.label({
	Size = UDim2.new(1, -40, 0, 14),
	Position = UDim2.fromOffset(40, 0),
	Text = "NEXT GOAL",
	TextColor3 = C.Accent,
	Font = UIKit.Fonts.Heavy,
	Parent = card,
})
local body = UIKit.label({
	Size = UDim2.new(1, -40, 0, 0),
	Position = UDim2.fromOffset(40, 17),
	AutomaticSize = Enum.AutomaticSize.Y,
	TextScaled = false,
	TextSize = 15,
	TextWrapped = true,
	Parent = card,
})
UIKit.new("UIPadding", { PaddingBottom = UDim.new(0, 2), Parent = body })

local function place()
	card.Position = UDim2.fromOffset(stats.AbsolutePosition.X, stats.AbsolutePosition.Y + stats.AbsoluteSize.Y + 10)
end
stats:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
place()

local function flash(color: Color3)
	card.BackgroundColor3 = color
	TweenService:Create(card, TweenInfo.new(0.8), { BackgroundColor3 = C.Panel }):Play()
end

local shown = 0
local function refresh()
	local goal = (player:GetAttribute("Goal") :: number?) or 0
	local level = (player:GetAttribute("Level") :: number?) or 1
	local info = GOALS[goal]
	if goal ~= shown and shown ~= 0 then
		flash(C.Good) -- the previous goal was just completed
	end
	if info then
		icon.Image = info.Icon
		header.Text = "NEXT GOAL"
		body.Text = if goal == 5 or goal == 6 then `{info.Text} (now Lv {level})` else info.Text
		card.Visible = true
	elseif shown ~= 0 and goal == 0 then
		icon.Image = UIKit.Icons.Star
		header.Text = "ALL GOALS DONE"
		body.Text = "You know the basics. Explore the city and level up!"
		task.delay(6, function()
			if player:GetAttribute("Goal") == 0 then
				card.Visible = false
			end
		end)
	else
		card.Visible = false
	end
	shown = goal
end

player:GetAttributeChangedSignal("Goal"):Connect(refresh)
player:GetAttributeChangedSignal("Level"):Connect(refresh)
refresh()
