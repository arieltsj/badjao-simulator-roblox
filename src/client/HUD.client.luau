--!strict
-- Stats HUD (coins, bank, level/XP, Hunger, Hygiene, Mood), toast notifications, and the Gutom overlay.
-- Reads the Player attributes that the server's PlayerData.Sync mirrors.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Stats = require(ReplicatedStorage.Shared.GameData.Stats)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors
local gui = UIKit.screen("HUD", 1)

------------------------------------------------------------------ Stats panel (top-left)

local panel = UIKit.panel({
	Name = "Stats",
	Size = UDim2.fromOffset(250, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Position = UDim2.fromOffset(16, 16),
	Parent = gui,
}, {
	UIKit.padding(12, 14),
	UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})

-- Coins (carried / cap) and the alkansya at home.
local money = UIKit.new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 1, Parent = panel })
UIKit.icon(UIKit.Icons.Coin, { Size = UDim2.fromOffset(34, 34), Parent = money })
local coinsLabel = UIKit.new("TextLabel", {
	Size = UDim2.new(0.6, -40, 1, -6),
	Position = UDim2.fromOffset(40, 3),
	BackgroundTransparency = 1,
	RichText = true,
	TextScaled = false,
	TextSize = 26,
	Font = UIKit.Fonts.Heavy,
	TextColor3 = C.Coin,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = money,
})
UIKit.icon(UIKit.Icons.Alkansya, {
	Size = UDim2.fromOffset(22, 22),
	Position = UDim2.new(1, -50, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = money,
})
local bankLabel = UIKit.label({
	Size = UDim2.fromOffset(48, 16),
	Position = UDim2.new(1, 0, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	TextColor3 = C.Muted,
	Parent = money,
})

local _, setXP = UIKit.statRow(panel, UIKit.Icons.Star, C.XP, 2)
local _, setHunger = UIKit.statRow(panel, UIKit.Icons.Hunger, C.Hunger, 3)
local _, setHygiene = UIKit.statRow(panel, UIKit.Icons.Hygiene, C.Hygiene, 4)
local moodLabel = UIKit.label({
	Size = UDim2.new(1, 0, 0, 14),
	TextColor3 = C.Muted,
	Font = UIKit.Fonts.Regular,
	LayoutOrder = 5,
	Parent = panel,
})

local function num(name: string): number
	return (player:GetAttribute(name) :: number?) or 0
end

local function refresh()
	local coins, cap = num("Coins"), num("CoinCap")
	local full = cap > 0 and coins >= cap
	local hex = if full then "#F0605A" else "#FFD27A"
	coinsLabel.Text = `<font color="{hex}">{coins}</font><font color="#CFC8D6" size="17"> / {cap}</font>`
	bankLabel.Text = tostring(num("Bank"))
	local toNext = num("XPToNext")
	setXP(if toNext > 0 then num("XP") / toNext else 1, `Level {num("Level")}`, `{num("XP")} / {toNext}`)
	local hunger, hygiene = num("Hunger"), num("Hygiene")
	setHunger(hunger / Stats.Hunger.Max, if player:GetAttribute("Sprinting") then "Hunger (running)" else "Hunger", tostring(hunger))
	setHygiene(hygiene / Stats.Hygiene.Max, "Hygiene", tostring(hygiene))
	local mood = (player:GetAttribute("Mood") :: string?) or "Neutral"
	moodLabel.Text = `{mood}  ·  {Stats.TitleFor(num("Honor"), mood)}`
end

player.AttributeChanged:Connect(refresh)
refresh()

------------------------------------------------------------------ Toasts (top-center)

local toasts = UIKit.new("Frame", {
	Name = "Toasts",
	Size = UDim2.fromOffset(460, 220),
	Position = UDim2.new(0.5, 0, 0, 16),
	AnchorPoint = Vector2.new(0.5, 0),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	UIKit.new("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local toastCount = 0
local function toast(text: string, kind: string?)
	toastCount += 1
	local dot = if kind == "good" then C.Good elseif kind == "bad" then C.Bad else C.Accent
	local frame = UIKit.new("Frame", {
		Size = UDim2.fromOffset(0, 36),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.25,
		LayoutOrder = toastCount,
		Parent = toasts,
	}, {
		UIKit.corner(18),
		UIKit.padding(0, 16),
		UIKit.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local marker = UIKit.new("Frame", { Size = UDim2.fromOffset(8, 8), BackgroundColor3 = dot, LayoutOrder = 1, Parent = frame }, { UIKit.corner(4) })
	local label = UIKit.label({
		Size = UDim2.fromOffset(0, 36),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 17,
		Text = text,
		LayoutOrder = 2,
		Parent = frame,
	})
	task.delay(3, function()
		local info = TweenInfo.new(0.4)
		TweenService:Create(frame, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(marker, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(label, info, { TextTransparency = 1 }):Play()
		task.wait(0.4)
		frame:Destroy()
	end)
end

Remotes.Notify.OnClientEvent:Connect(toast)

------------------------------------------------------------------ Gutom overlay

local overlay = UIKit.new("Frame", {
	Name = "GutomOverlay",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(60, 0, 0),
	BackgroundTransparency = 0.45,
	Visible = false,
	ZIndex = 10,
	Parent = gui,
})
local overlayText = UIKit.label({
	Size = UDim2.new(0.8, 0, 0, 90),
	Position = UDim2.fromScale(0.5, 0.4),
	AnchorPoint = Vector2.new(0.5, 0.5),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = UIKit.Fonts.Heavy,
	TextColor3 = Color3.fromRGB(255, 210, 80),
	TextStrokeTransparency = 0,
	ZIndex = 11,
	Parent = overlay,
})

RunService.RenderStepped:Connect(function()
	local endsAt = player:GetAttribute("KnockoutEndsAt") :: number?
	if player:GetAttribute("KnockedOut") and endsAt then
		local left = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
		overlay.Visible = true
		overlayText.Text = `STARVING!\nKnocked out: {left}s`
	else
		overlay.Visible = false
	end
end)
