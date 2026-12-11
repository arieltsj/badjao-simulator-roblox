--!strict
-- Opens your own home door (only on your screen), shows a "Home" marker so you can find your plot,
-- and the coin holder upgrade window at the Bangko ng Bayan counter.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CoinHolders = require(Shared.GameData.CoinHolders)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors

------------------------------------------------------------------ Own door + marker

local marker: BillboardGui? = nil

local function myPlotId(): number?
	return player:GetAttribute("HomePlotId") :: number?
end

local function applyDoor(door: Instance)
	if not door:IsA("BasePart") then
		return
	end
	local mine = door:GetAttribute("PlotId") == myPlotId()
	door.CanCollide = not mine
	door.Transparency = if mine then 0.75 else 0
	if mine then
		if marker then
			marker:Destroy()
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "HomeMarker"
		gui.Size = UDim2.fromOffset(130, 40)
		gui.StudsOffset = Vector3.new(0, 12, 0)
		gui.AlwaysOnTop = true
		gui.Adornee = door
		local pill = UIKit.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.Panel,
			BackgroundTransparency = 0.3,
			Parent = gui,
		}, { UIKit.corner(20) })
		UIKit.icon(UIKit.Icons.Home, { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = pill })
		local label = UIKit.label({
			Size = UDim2.new(1, -46, 0, 20),
			Position = UDim2.new(0, 40, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Text = "Home",
			TextColor3 = C.Accent,
			Font = UIKit.Fonts.Heavy,
			Parent = pill,
		})
		label.Name = "Label"
		gui.Parent = player:WaitForChild("PlayerGui")
		marker = gui
	end
end

local function refreshDoors()
	for _, door in CollectionService:GetTagged("HomeDoor") do
		applyDoor(door)
	end
end

CollectionService:GetInstanceAddedSignal("HomeDoor"):Connect(applyDoor)
player:GetAttributeChangedSignal("HomePlotId"):Connect(refreshDoors)
refreshDoors()

-- Show distance on the marker, hide it when you're there.
task.spawn(function()
	while true do
		task.wait(0.5)
		local m = marker
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if m and m.Adornee and root then
			local dist = ((m.Adornee :: BasePart).Position - root.Position).Magnitude
			m.Enabled = dist > 25
			local label = m:FindFirstChild("Label", true) :: TextLabel?
			if label then
				label.Text = `Home  {math.floor(dist)}m`
			end
		end
	end
end)

------------------------------------------------------------------ Coin holder shop

local gui = UIKit.screen("CoinHolders", 3)
local window, body, title, close = UIKit.modal(gui, "CoinHolders", 400, UIKit.Icons.Coin)
title.Text = "Coin Holders"
UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })
local current = UIKit.label({ Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, Parent = body })
local nextLabel = UIKit.label({ Size = UDim2.new(1, 0, 0, 20), TextColor3 = C.Coin, LayoutOrder = 2, Parent = body })
local buy = UIKit.button({ Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 3, Parent = body })
local status = UIKit.label({
	Size = UDim2.new(1, 0, 0, 22),
	Text = "",
	TextColor3 = C.Muted,
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = 4,
	Parent = body,
})

local function render()
	local tier = (player:GetAttribute("CoinHolderTier") :: number?) or 1
	local cur = CoinHolders.Tiers[tier]
	local nxt = CoinHolders.Tiers[tier + 1]
	current.Text = `Current: {cur.Name} (holds {cur.Cap})`
	if nxt then
		nextLabel.Text = `Next: {nxt.Name} (holds {nxt.Cap})`
		buy.Text = `Upgrade for {nxt.Price} coins`
		buy.Visible = true
	else
		nextLabel.Text = "You have the best coin holder!"
		buy.Visible = false
	end
end

local openedAt: Vector3? = nil
close.Activated:Connect(function()
	window.Visible = false
	openedAt = nil
end)
buy.Activated:Connect(function()
	local ok, message = Remotes.BuyCoinHolder:InvokeServer()
	status.Text = message
	status.TextColor3 = if ok then C.Good else C.Bad
	render()
end)
Remotes.OpenHolderShop.OnClientEvent:Connect(function()
	status.Text = ""
	render()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	openedAt = root and root.Position
	window.Visible = true
end)
task.spawn(function()
	while true do
		task.wait(0.5)
		if openedAt then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (root.Position - openedAt).Magnitude > 16 then
				window.Visible = false
				openedAt = nil
			end
		end
	end
end)
