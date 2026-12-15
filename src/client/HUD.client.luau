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
	local text = `{mood}  ·  {Stats.TitleFor(num("Honor"), mood)}`
	if player:GetAttribute("VIP") then
		text ..= "  ·  VIP"
	end
	local boost = num("XPBoostUntil") - workspace:GetServerTimeNow()
	if boost > 0 then
		text ..= `  ·  2x XP {math.floor(boost / 60)}:{string.format("%02d", math.floor(boost % 60))}`
	end
	moodLabel.Text = text
end

player.AttributeChanged:Connect(refresh)
refresh()
task.spawn(function() -- ticks the 2x XP countdown
	while true do
		task.wait(1)
		if num("XPBoostUntil") > workspace:GetServerTimeNow() - 2 then
			refresh()
		end
	end
end)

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

overlayText.Size = UDim2.new(0.8, 0, 0, 130)

-- Others see a "Feed (Revive)" prompt on you while you're fainted; hide it on your own screen.
local function hideOwnRevivePrompt(character: Model)
	local function check(d: Instance)
		if d.Name == "RevivePrompt" and d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
	for _, d in character:GetDescendants() do
		check(d)
	end
	character.DescendantAdded:Connect(check)
end
if player.Character then
	hideOwnRevivePrompt(player.Character)
end
player.CharacterAdded:Connect(hideOwnRevivePrompt)

RunService.RenderStepped:Connect(function()
	local endsAt = player:GetAttribute("KnockoutEndsAt") :: number?
	if player:GetAttribute("KnockedOut") and endsAt then
		local left = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
		overlay.Visible = true
		overlayText.Text = `STARVING!\nKnocked out: {left}s\nAnyone with food can revive you.`
	else
		overlay.Visible = false
	end
end)

------------------------------------------------------------------ Hygiene tips (under the stats panel)
-- Activity tips: right after you start something that pays less when you're dirty (Begging, Wiping).
-- Idle tip: when Hygiene is low and you aren't doing anything, a reminder every few minutes and whenever
-- Hygiene drops into a worse band.

local ProximityPromptService = game:GetService("ProximityPromptService")

local LOW = Stats.Hygiene.GuardBlockBelow -- 40: same line where guards stop you
local FLIES = Stats.Hygiene.PayoutBands[2].Min -- 20: flies start below this
local TIP_SECONDS = 9
local IDLE_REPEAT = 180
local ACTIVITY_REPEAT = 60

local tipRow = UIKit.new("Frame", {
	Name = "HygieneTip",
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Hygiene,
	BackgroundTransparency = 0.82,
	LayoutOrder = 6,
	Visible = false,
	Parent = panel,
}, { UIKit.corner(8), UIKit.padding(6, 8) })
local tipLabel = UIKit.label({
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	TextScaled = false,
	TextSize = 14,
	TextWrapped = true,
	RichText = true,
	Font = UIKit.Fonts.Regular,
	Parent = tipRow,
})

local tipToken = 0
local function showTip(text: string)
	tipToken += 1
	local mine = tipToken
	tipLabel.Text = text
	tipRow.Visible = true
	task.delay(TIP_SECONDS, function()
		if tipToken == mine then
			tipRow.Visible = false
		end
	end)
end

local function percent(hygiene: number): number
	return math.floor(Stats.HygienePayout(hygiene) * 100 + 0.5)
end

local REFILL = "A wash at home or at the poso fills it back up."
local lastActivityTip: { [string]: number } = {}

-- what: "begging pays" / "drivers tip"; full: "coins" / "tips"
local function activityTip(key: string, what: string, full: string)
	local hygiene = num("Hygiene")
	if hygiene >= LOW or os.clock() - (lastActivityTip[key] or -math.huge) < ACTIVITY_REPEAT then
		return
	end
	lastActivityTip[key] = os.clock()
	showTip(`<b>Hygiene {hygiene}: {what} {percent(hygiene)}%.</b> Fill up your Hygiene at home or at the poso for full {full}.`)
end

player:GetAttributeChangedSignal("Begging"):Connect(function()
	if player:GetAttribute("Begging") then
		activityTip("Beg", "begging pays", "coins")
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "WipePrompt" then
		activityTip("Wipe", "drivers tip", "tips")
	end
end)

local function busy(): boolean
	for _, name in { "Begging", "Drumming", "Busy", "ActiveJob", "KnockedOut", "Detained" } do
		if player:GetAttribute(name) then
			return true
		end
	end
	return false
end

local function band(hygiene: number): number
	return if hygiene <= 0 then 3 elseif hygiene < FLIES then 2 elseif hygiene < LOW then 1 else 0
end

local lastIdleTip, shownBand = -math.huge, 0
task.spawn(function()
	while true do
		task.wait(1)
		local hygiene = num("Hygiene")
		local b = band(hygiene)
		shownBand = math.min(shownBand, b) -- after a bath, the next drop warns again right away
		if b == 0 or busy() or (b <= shownBand and os.clock() - lastIdleTip < IDLE_REPEAT) then
			continue
		end
		shownBand, lastIdleTip = b, os.clock()
		local p = percent(hygiene)
		if b == 3 then
			showTip(`<b>Hygiene is empty!</b> Begging and wiping pay only {p}%, people walk around you, and guards won't let you in. {REFILL}`)
		elseif b == 2 then
			showTip(`<b>Very low Hygiene ({hygiene}).</b> The langaw found you! Begging and wiping pay {p}%, and guards won't let you in. {REFILL}`)
		else
			showTip(`<b>Low Hygiene ({hygiene}).</b> Begging and wiping pay {p}%, and shop guards need {LOW}+ Hygiene to let you in. {REFILL}`)
		end
	end
end)
