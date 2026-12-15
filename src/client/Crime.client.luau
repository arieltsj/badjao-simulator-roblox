--!strict
-- Spit button (V on keyboard, R1 on gamepad) and visibility of the crime prompts:
-- "Pickpocket" on NPCs and "Steal coins" on fainted players only show once you reach the unlock level,
-- and never the steal prompt on your own body. The server checks everything again.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Leveling = require(Shared.GameData.Leveling)
local Jobs = require(Shared.GameData.Jobs)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local gui = UIKit.screen("Crime", 2)

------------------------------------------------------------------ Spit

local button = UIKit.iconButton({
	Name = "SpitButton",
	Icon = "",
	Label = "Spit",
	Key = "V",
	Position = UDim2.new(1, -16, 0.5, 222),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = gui,
})
UIKit.label({
	Name = "Glyph",
	Size = UDim2.new(1, 0, 0.62, 0),
	Position = UDim2.new(0.5, 0, 0.06, 0),
	AnchorPoint = Vector2.new(0.5, 0),
	Text = "💦",
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = button,
})

local COOLDOWN = Jobs.Crime.Spit.Cooldown
local readyAt = 0
local context = UIKit.new("InputContext", { Name = "SpitContext", Parent = script })
local action = UIKit.new("InputAction", { Name = "Spit", Parent = context })
UIKit.new("InputBinding", { Name = "Keyboard", KeyCode = Enum.KeyCode.V, Parent = action })
UIKit.new("InputBinding", { Name = "Gamepad", KeyCode = Enum.KeyCode.ButtonR1, Parent = action })
UIKit.new("InputBinding", { Name = "Touch", UIButton = button, Parent = action })
action.Pressed:Connect(function()
	local now = os.clock()
	if now < readyAt or player:GetAttribute("KnockedOut") then
		return
	end
	readyAt = now + COOLDOWN
	Remotes.Spit:FireServer()
	button.BackgroundTransparency = 0.7
	task.delay(COOLDOWN, function()
		button.BackgroundTransparency = UIKit.PanelTransparency
	end)
end)

------------------------------------------------------------------ Crime prompts

local function apply()
	local level = (player:GetAttribute("Level") :: number?) or 1
	local allowed = level >= Leveling.Unlocks.Pickpocket and not player:GetAttribute("KnockedOut")
	for _, prompt in CollectionService:GetTagged("CrimePrompt") do
		if prompt:IsA("ProximityPrompt") then
			local mine = prompt:GetAttribute("Owner") == player.UserId
			local want = allowed and not mine
			if prompt.Enabled ~= want then
				prompt.Enabled = want
			end
		end
	end
end

CollectionService:GetInstanceAddedSignal("CrimePrompt"):Connect(function()
	task.defer(apply)
end)
player:GetAttributeChangedSignal("Level"):Connect(apply)
player:GetAttributeChangedSignal("KnockedOut"):Connect(apply)
apply()

------------------------------------------------------------------ Wanted / detained banner

local banner = UIKit.new("Frame", {
	Name = "WantedBanner",
	Size = UDim2.fromOffset(0, 40),
	AutomaticSize = Enum.AutomaticSize.X,
	Position = UDim2.new(0.5, 0, 0, 64),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundColor3 = Color3.fromRGB(190, 30, 40),
	Visible = false,
	Parent = gui,
}, { UIKit.corner(12), UIKit.padding(6, 16) })
local bannerText = UIKit.label({
	Size = UDim2.fromScale(0, 1),
	AutomaticSize = Enum.AutomaticSize.X,
	TextColor3 = Color3.new(1, 1, 1),
	Font = UIKit.Fonts.Heavy,
	TextSize = 20,
	TextScaled = false,
	Parent = banner,
})

RunService.Heartbeat:Connect(function()
	local wantedUntil = player:GetAttribute("WantedUntil") :: number?
	if player:GetAttribute("Detained") then
		banner.Visible = true
		bannerText.Text = "DETAINED by the police"
	elseif wantedUntil then
		local left = math.max(0, math.ceil(wantedUntil - workspace:GetServerTimeNow()))
		banner.Visible = true
		bannerText.Text = `WANTED  {left}s  ·  Run, or hide at home!`
	else
		banner.Visible = false
	end
end)
