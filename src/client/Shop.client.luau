--!strict
-- Store window (right rail "Store" button): VIP game pass and Kalye Pass. Gacha boxes (coins, tickets
-- and Robux) are sold only at the Sari-Sari Store counter; the card here just says where.
-- Purchases go through Store.buy, so the server checks policy and ownership before any prompt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local player = Players.LocalPlayer
local C = UIKit.Colors
local gui = UIKit.screen("Shop", 5)

local window, body, title = UIKit.modal(gui, "Store", 480, UIKit.Icons.Crown)
title.Text = "Store"
UIKit.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })

local status = UIKit.label({
	Size = UDim2.new(1, 0, 0, 20),
	Text = "",
	TextColor3 = C.Bad,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = 99,
	Parent = body,
})

-- A card with an icon, a title, lines of text and one button on the right.
local function card(order: number, icon: string, heading: string, lines: { string }): (Frame, TextButton)
	local height = 44 + #lines * 18
	local frame = UIKit.new("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = C.Tile,
		LayoutOrder = order,
		Parent = body,
	}, { UIKit.corner(12) })
	UIKit.icon(icon, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(10, 10), Parent = frame })
	UIKit.label({ Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(64, 10), Text = heading, Parent = frame })
	for i, text in lines do
		UIKit.label({
			Size = UDim2.new(1, -200, 0, 16),
			Position = UDim2.fromOffset(64, 16 + i * 18),
			Text = text,
			TextColor3 = C.Muted,
			Font = UIKit.Fonts.Regular,
			Parent = frame,
		})
	end
	local button = UIKit.button({
		Size = UDim2.fromOffset(120, 38),
		Position = UDim2.new(1, -10, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Text = "",
		Parent = frame,
	})
	return frame, button
end

local _, vipButton = card(1, UIKit.Icons.Crown, "VIP (permanent)", {
	`{Config.VIP.CoinMultiplier}x coins and {Config.VIP.XPMultiplier}x XP from every job`,
	"VIP tag over your head",
	"A free Basura Box every day",
	`{Config.VIP.FoodBagSlots}-slot food bag, half shower cooldown`,
})
local _, passButton = card(2, UIKit.Icons.Star, "Kalye Pass", {
	"50 tiers of rewards each season, from quests",
	"Premium: exclusive drum, wiper and sign,",
	"more coins, tickets, boxes and 2x XP",
})
local _, boxButton = card(3, UIKit.Icons.Box, "Gacha boxes", {
	"Sold at the Sari-Sari Store counter,",
	"next to the Barangay Hall",
})
boxButton.Visible = false

local function render()
	local vip = player:GetAttribute("VIP") == true
	if vip then
		vipButton.Text = "You're VIP!"
		vipButton.BackgroundColor3 = C.PanelLight
		vipButton.TextColor3 = C.Good
	elseif Store.available("VIP") then
		vipButton.Text = `Buy  {Store.price("VIP")}`
		vipButton.BackgroundColor3 = Color3.fromRGB(0, 176, 111)
		vipButton.TextColor3 = C.Text
	else
		vipButton.Text = "Coming soon"
		vipButton.BackgroundColor3 = C.PanelLight
		vipButton.TextColor3 = C.Muted
	end
	passButton.Text = "Open Pass"
end

vipButton.Activated:Connect(function()
	if player:GetAttribute("VIP") or not Store.available("VIP") then
		return
	end
	local ok, message = Store.buy("VIP")
	status.Text = if ok then "" else message
end)
passButton.Activated:Connect(function()
	window.Visible = false
	Store.Open:Fire("Pass")
end)

local storeButton = UIKit.iconButton({
	Name = "StoreButton",
	Icon = UIKit.Icons.Crown,
	Label = "Store",
	Position = UDim2.new(1, -16, 0.5, -148),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = gui,
})
local function toggle()
	window.Visible = not window.Visible
	if window.Visible then
		status.Text = ""
		render()
	end
end
storeButton.Activated:Connect(toggle)
Store.Open.Event:Connect(function(what: string)
	if what == "Store" then
		window.Visible = false
		toggle()
	end
end)
window:GetPropertyChangedSignal("Visible"):Connect(function()
	UIKit.setActive(storeButton, window.Visible)
end)
for _, attr in { "VIP", "PaidRandomRestricted" } do
	player:GetAttributeChangedSignal(attr):Connect(function()
		if window.Visible then
			render()
		end
	end)
end
Store.PricesLoaded.Event:Connect(function()
	if window.Visible then
		render()
	end
end)
