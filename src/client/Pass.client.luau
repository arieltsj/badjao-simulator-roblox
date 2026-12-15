--!strict
-- Kalye Pass window (right rail "Pass" button, P on keyboard): season progress, daily and weekly
-- quests, and the 50 tiers with free and premium rewards to claim. Data: Remotes.PassChanged.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Pass = require(Shared.GameData.Pass)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local player = Players.LocalPlayer
local C = UIKit.Colors
local gui = UIKit.screen("KalyePass", 5)
local PREMIUM = Color3.fromRGB(255, 196, 60)

local snap: any = nil

local window, body, title = UIKit.modal(gui, "Pass", 640, UIKit.Icons.Star)
title.Text = "Kalye Pass"
UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })

local function duration(seconds: number): string
	seconds = math.max(0, seconds)
	local d = math.floor(seconds / 86400)
	local h = math.floor(seconds % 86400 / 3600)
	local m = math.floor(seconds % 3600 / 60)
	if d > 0 then
		return `{d}d {h}h`
	elseif h > 0 then
		return `{h}h {m}m`
	end
	return `{m}m`
end

------------------------------------------------------------------ Header: season, tier, points bar, premium

local header = UIKit.new("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, LayoutOrder = 1, Parent = body })
local seasonLabel = UIKit.label({ Size = UDim2.new(1, -190, 0, 20), Parent = header })
local tierLabel = UIKit.label({ Size = UDim2.new(1, -190, 0, 16), Position = UDim2.fromOffset(0, 22), TextColor3 = C.Muted, Font = UIKit.Fonts.Regular, Parent = header })
local barBack = UIKit.new("Frame", {
	Size = UDim2.new(1, -190, 0, 10),
	Position = UDim2.fromOffset(0, 44),
	BackgroundColor3 = C.PanelLight,
	Parent = header,
}, { UIKit.corner(5) })
local barFill = UIKit.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.XP, Parent = barBack }, { UIKit.corner(5) })
local premiumButton = UIKit.button({
	Size = UDim2.fromOffset(176, 44),
	Position = UDim2.new(1, 0, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	Text = "",
	Parent = header,
})
local status = UIKit.label({
	Size = UDim2.new(1, 0, 0, 18),
	Text = "",
	TextColor3 = C.Muted,
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = 99,
	Parent = body,
})

premiumButton.Activated:Connect(function()
	if not snap or snap.Premium or not Store.available("KalyePass") then
		return
	end
	local ok, message = Store.buy("KalyePass")
	if not ok then
		status.Text = message
		status.TextColor3 = C.Bad
	end
end)

------------------------------------------------------------------ Quests

local quests = UIKit.new("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Tile,
	LayoutOrder = 2,
	Parent = body,
}, {
	UIKit.corner(12),
	UIKit.padding(8, 12),
	UIKit.new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local function renderQuests()
	for _, child in quests:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local n = 0
	local function line(text: string, color: Color3, bold: boolean?, right: string?)
		n += 1
		local row = UIKit.new("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = n, Parent = quests })
		UIKit.label({
			Size = UDim2.new(1, -110, 1, 0),
			Text = text,
			TextColor3 = color,
			Font = if bold then UIKit.Fonts.Bold else UIKit.Fonts.Regular,
			Parent = row,
		})
		if right then
			UIKit.label({
				Size = UDim2.new(0, 110, 1, 0),
				Position = UDim2.new(1, 0, 0, 0),
				AnchorPoint = Vector2.new(1, 0),
				Text = right,
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Right,
				Font = if bold then UIKit.Fonts.Regular else UIKit.Fonts.Bold,
				Parent = row,
			})
		end
	end
	local now = workspace:GetServerTimeNow()
	for _, group in {
		{ "Daily quests", snap.Daily, snap.DailyResets, Pass.DailyPoints },
		{ "Weekly quests", snap.Weekly, snap.WeeklyResets, Pass.WeeklyPoints },
	} do
		line(`{group[1]}  (+{group[4]} Pass Points each)`, C.Accent, true, `new in {duration(group[3] - now)}`)
		for _, state in group[2] do
			local def = Pass.QuestById[state.Id]
			if def then
				if state.Done then
					line(`  ✓ {Pass.QuestText(def)}`, C.Good, false, "Done")
				else
					line(`  {Pass.QuestText(def)}`, C.Text, false, `{state.Progress} / {def.Goal}`)
				end
			end
		end
	end
end

------------------------------------------------------------------ Tiers

local tiers = UIKit.new("ScrollingFrame", {
	Size = UDim2.new(1, 0, 0, 230),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	LayoutOrder = 3,
	Parent = body,
}, { UIKit.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })

local columns = UIKit.new("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, LayoutOrder = 0, Parent = tiers })
UIKit.label({ Size = UDim2.new(0.42, -30, 1, 0), Position = UDim2.fromOffset(64, 0), Text = "FREE", TextColor3 = C.Muted, Parent = columns })
UIKit.label({ Size = UDim2.new(0.42, -30, 1, 0), Position = UDim2.new(0.5, 32, 0, 0), Text = "PREMIUM", TextColor3 = PREMIUM, Parent = columns })

local rowParts: { [number]: any } = {}

local function claim(tier: number, track: string)
	local ok, message = Remotes.ClaimPassReward:InvokeServer(tier, track)
	status.Text = message
	status.TextColor3 = if ok then C.Good else C.Bad
end

local function cell(row: Frame, x: UDim, tier: number, track: string)
	local box = UIKit.new("Frame", {
		Size = UDim2.new(0.5, -40, 1, -6),
		Position = UDim2.new(x.Scale, x.Offset, 0, 3),
		BackgroundColor3 = C.PanelLight,
		Parent = row,
	}, { UIKit.corner(8) })
	local text = UIKit.label({
		Size = UDim2.new(1, -92, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		TextWrapped = true,
		Font = UIKit.Fonts.Regular,
		Parent = box,
	})
	UIKit.new("UITextSizeConstraint", { MaxTextSize = 17, Parent = text })
	local button = UIKit.button({
		Size = UDim2.fromOffset(78, 26),
		Position = UDim2.new(1, -5, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Text = "",
		Parent = box,
	})
	button.Activated:Connect(function()
		if button:GetAttribute("CanClaim") then
			claim(tier, track)
		end
	end)
	return { Box = box, Text = text, Button = button }
end

for tier = 1, Pass.Tiers do
	local row = UIKit.new("Frame", { Size = UDim2.new(1, -10, 0, 40), BackgroundColor3 = C.Tile, LayoutOrder = tier, Parent = tiers }, { UIKit.corner(10) })
	local label = UIKit.label({ Size = UDim2.fromOffset(56, 40), Text = tostring(tier), Font = UIKit.Fonts.Heavy, TextXAlignment = Enum.TextXAlignment.Center, Parent = row })
	rowParts[tier] = {
		Row = row,
		Label = label,
		Free = cell(row, UDim.new(0, 60), tier, "Free"),
		Premium = cell(row, UDim.new(0.5, 30), tier, "Premium"),
	}
end

local function setCell(parts, reward: Pass.Reward?, reached: boolean, claimed: boolean, locked: boolean, premium: boolean)
	parts.Text.Text = Pass.Describe(reward)
	parts.Text.TextColor3 = if reward and reward.Kind == "Item" then PREMIUM else C.Text
	local b: TextButton = parts.Button
	local can = reward ~= nil and reached and not claimed and not locked
	b:SetAttribute("CanClaim", can)
	b.Visible = reward ~= nil
	if claimed then
		b.Text, b.BackgroundColor3, b.TextColor3 = "Claimed", C.Tile, C.Good
	elseif locked then
		b.Text, b.BackgroundColor3, b.TextColor3 = "Premium", C.Tile, PREMIUM
	elseif can then
		b.Text, b.BackgroundColor3, b.TextColor3 = "Claim", if premium then PREMIUM else C.Button, C.Dark
	else
		b.Text, b.BackgroundColor3, b.TextColor3 = "Locked", C.Tile, C.Muted
	end
end

local function renderTiers()
	for tier = 1, Pass.Tiers do
		local parts = rowParts[tier]
		local reached = tier <= snap.Tier
		local key = tostring(tier)
		parts.Label.TextColor3 = if reached then C.XP else C.Muted
		setCell(parts.Free, Pass.RewardFor(snap.Season, tier, "Free"), reached, snap.ClaimedFree[key] == true, false, false)
		setCell(parts.Premium, Pass.RewardFor(snap.Season, tier, "Premium"), reached, snap.ClaimedPremium[key] == true, not snap.Premium, true)
	end
end

------------------------------------------------------------------ Render

local function renderHeader()
	local now = workspace:GetServerTimeNow()
	seasonLabel.Text = `Season {snap.Season}: {snap.SeasonName}   ·   ends in {duration(snap.SeasonEnds - now)}`
	local intoTier = snap.Points - snap.Tier * Pass.PointsPerTier
	if snap.Tier >= Pass.Tiers then
		tierLabel.Text = `Tier {snap.Tier} / {Pass.Tiers}: pass complete!`
		barFill.Size = UDim2.fromScale(1, 1)
	else
		tierLabel.Text = `Tier {snap.Tier} / {Pass.Tiers}   ·   {intoTier} / {Pass.PointsPerTier} points to the next tier`
		barFill.Size = UDim2.fromScale(intoTier / Pass.PointsPerTier, 1)
	end
	if snap.Premium then
		premiumButton.Text, premiumButton.BackgroundColor3, premiumButton.TextColor3 = "Premium active", C.PanelLight, PREMIUM
	elseif Store.available("KalyePass") then
		premiumButton.Text = `Get Premium  {Store.price("KalyePass")}`
		premiumButton.BackgroundColor3, premiumButton.TextColor3 = Color3.fromRGB(0, 176, 111), C.Text
	else
		premiumButton.Text, premiumButton.BackgroundColor3, premiumButton.TextColor3 = "Premium: soon", C.PanelLight, C.Muted
	end
end

local function render()
	if not snap then
		return
	end
	renderHeader()
	renderQuests()
	renderTiers()
end

------------------------------------------------------------------ Button, input, data

local passButton = UIKit.iconButton({
	Name = "PassButton",
	Icon = UIKit.Icons.Star,
	Label = "Pass",
	Key = "P",
	Position = UDim2.new(1, -16, 0.5, -222),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = gui,
})
local dot = UIKit.new("Frame", {
	Name = "Dot",
	Size = UDim2.fromOffset(14, 14),
	Position = UDim2.new(1, -4, 0, 4),
	AnchorPoint = Vector2.new(1, 0),
	BackgroundColor3 = C.Bad,
	Visible = false,
	Parent = passButton,
}, { UIKit.corner(7) })
local function updateDot()
	dot.Visible = player:GetAttribute("PassClaimable") == true
end
player:GetAttributeChangedSignal("PassClaimable"):Connect(updateDot)
updateDot()

local function setOpen(open: boolean)
	window.Visible = open
	if open then
		status.Text = ""
		render()
	end
end
window:GetPropertyChangedSignal("Visible"):Connect(function()
	UIKit.setActive(passButton, window.Visible)
end)

local context = UIKit.new("InputContext", { Name = "PassContext", Parent = script })
local action = UIKit.new("InputAction", { Name = "TogglePass", Parent = context })
UIKit.new("InputBinding", { Name = "Keyboard", KeyCode = Enum.KeyCode.P, Parent = action })
UIKit.new("InputBinding", { Name = "Touch", UIButton = passButton, Parent = action })
action.Pressed:Connect(function()
	setOpen(not window.Visible)
end)
Store.Open.Event:Connect(function(what: string)
	if what == "Pass" then
		setOpen(true)
	end
end)

Remotes.PassChanged.OnClientEvent:Connect(function(newSnap)
	snap = newSnap
	if window.Visible then
		render()
	end
end)
Store.PricesLoaded.Event:Connect(function()
	if window.Visible then
		render()
	end
end)
task.spawn(function()
	for _ = 1, 20 do
		local s = Remotes.GetPass:InvokeServer()
		if s then
			snap = snap or s
			return
		end
		task.wait(1)
	end
end)
task.spawn(function()
	while true do
		task.wait(1)
		if window.Visible and snap then
			renderHeader()
		end
	end
end)
