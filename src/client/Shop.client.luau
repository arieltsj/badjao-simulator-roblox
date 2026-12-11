--!strict
-- VIP menu button (only when the VIP game pass id is set in Config).
-- Replaced by the real shop UI in the launch phase.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local UIKit = require(script.Parent.UIKit)
local player = Players.LocalPlayer

if Config.GamePasses.VIP == 0 then
	return
end

local gui = UIKit.screen("Shop", 2)
local button = UIKit.iconButton({
	Name = "VIPButton",
	Icon = UIKit.Icons.Crown,
	Label = "VIP",
	Position = UDim2.new(1, -16, 0.5, 148),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = gui,
})
button.Activated:Connect(function()
	MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.VIP)
end)
