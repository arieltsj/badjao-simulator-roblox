--!strict
-- Food bag (tap a stack to eat) and the food shop window opened from shop counters.
-- The food bag opens with the Food menu button, F on keyboard, or X on gamepad (Input Action System).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Foods = require(Shared.GameData.Foods)
local Shops = require(Shared.GameData.Shops)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors
local gui = UIKit.screen("Food", 2)

local MOOD_COLORS = { Sad = C.Bad, Neutral = C.Muted, Happy = C.Good }

local bag: { [string]: number } = {}

------------------------------------------------------------------ Food bag

local foodButton = UIKit.iconButton({
	Name = "FoodButton",
	Icon = UIKit.Icons.Food,
	Label = "Food",
	Key = "F",
	Position = UDim2.new(1, -16, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = gui,
})

local bagPanel = UIKit.panel({
	Name = "FoodBag",
	Size = UDim2.fromOffset(0, 104),
	AutomaticSize = Enum.AutomaticSize.X,
	Position = UDim2.new(1, -92, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	BackgroundTransparency = 0.2,
	Visible = false,
	Parent = gui,
}, {
	UIKit.padding(10),
	UIKit.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}),
})

local function foodOrder(id: string): number
	return table.find(Foods.List, Foods.ById[id]) or 99
end

local function renderBag()
	for _, child in bagPanel:GetChildren() do
		if child:IsA("GuiButton") or child.Name == "Empty" then
			child:Destroy()
		end
	end
	local any = false
	for foodId, count in bag do
		local food = Foods.ById[foodId]
		if not food then
			continue
		end
		any = true
		local b = UIKit.new("TextButton", {
			Size = UDim2.fromOffset(92, 84),
			BackgroundColor3 = C.Tile,
			Text = "",
			AutoButtonColor = true,
			LayoutOrder = foodOrder(foodId),
			Parent = bagPanel,
		}, { UIKit.corner(12) })
		UIKit.icon(UIKit.Icons.Food, { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0.5, 0, 0, 6), AnchorPoint = Vector2.new(0.5, 0), Parent = b })
		UIKit.label({
			Size = UDim2.new(1, -8, 0, 16),
			Position = UDim2.fromOffset(4, 40),
			Text = food.Name,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = b,
		})
		UIKit.label({
			Size = UDim2.new(1, -8, 0, 14),
			Position = UDim2.fromOffset(4, 60),
			Text = `x{count}  ·  +{food.Hunger}`,
			TextColor3 = MOOD_COLORS[food.Mood] or C.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = b,
		})
		b.Activated:Connect(function()
			Remotes.EatFood:InvokeServer(foodId)
		end)
	end
	if not any then
		UIKit.label({
			Name = "Empty",
			Size = UDim2.fromOffset(260, 20),
			Text = "No food. Buy some at a store counter.",
			TextColor3 = C.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = bagPanel,
		})
	end
end

Remotes.FoodBagChanged.OnClientEvent:Connect(function(newBag)
	bag = newBag
	renderBag()
end)
task.spawn(function()
	bag = Remotes.GetFoodBag:InvokeServer()
	renderBag()
end)

local context = UIKit.new("InputContext", { Name = "FoodContext", Parent = script })
local toggleAction = UIKit.new("InputAction", { Name = "ToggleFoodBag", Parent = context })
UIKit.new("InputBinding", { Name = "Keyboard", KeyCode = Enum.KeyCode.F, Parent = toggleAction })
UIKit.new("InputBinding", { Name = "Gamepad", KeyCode = Enum.KeyCode.ButtonX, Parent = toggleAction })
UIKit.new("InputBinding", { Name = "Touch", UIButton = foodButton, Parent = toggleAction })
toggleAction.Pressed:Connect(function()
	bagPanel.Visible = not bagPanel.Visible
	UIKit.setActive(foodButton, bagPanel.Visible)
end)

------------------------------------------------------------------ Shop window

local shopWindow, shopBody, shopTitle, closeButton = UIKit.modal(gui, "Shop", 440, UIKit.Icons.Food)
UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = shopBody })
local list = UIKit.new("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = 1,
	Parent = shopBody,
}, { UIKit.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
local statusLabel = UIKit.label({
	Size = UDim2.new(1, 0, 0, 18),
	Text = "",
	TextColor3 = C.Muted,
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = 2,
	Parent = shopBody,
})

local openedAt: Vector3? = nil

local function closeShop()
	shopWindow.Visible = false
	openedAt = nil
end
closeButton.Activated:Connect(closeShop)

local function openShop(shopId: string)
	local shop = Shops.Shops[shopId]
	if not shop then
		return
	end
	shopTitle.Text = shop.Name
	statusLabel.Text = ""
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, foodId in shop.Foods do
		local food = Foods.ById[foodId]
		if not food or not food.Price then
			continue
		end
		local row = UIKit.new("Frame", {
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundColor3 = C.Tile,
			LayoutOrder = i,
			Parent = list,
		}, { UIKit.corner(12) })
		UIKit.icon(UIKit.Icons.Food, { Size = UDim2.fromOffset(36, 36), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
		UIKit.label({ Size = UDim2.new(0.55, -52, 0, 20), Position = UDim2.fromOffset(52, 7), Text = food.Name, Parent = row })
		UIKit.label({
			Size = UDim2.new(0.55, -52, 0, 15),
			Position = UDim2.fromOffset(52, 29),
			Text = `+{food.Hunger} hunger · {food.Mood}`,
			TextColor3 = MOOD_COLORS[food.Mood] or C.Muted,
			Font = UIKit.Fonts.Regular,
			Parent = row,
		})
		local buy = UIKit.button({
			Size = UDim2.new(0, 112, 1, -14),
			Position = UDim2.new(1, -8, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Text = `{food.Price}  coins`,
			Parent = row,
		})
		buy.Activated:Connect(function()
			local ok, message = Remotes.BuyFood:InvokeServer(shopId, foodId)
			statusLabel.Text = message
			statusLabel.TextColor3 = if ok then C.Good else C.Bad
		end)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	openedAt = root and root.Position
	shopWindow.Visible = true
end

Remotes.OpenShop.OnClientEvent:Connect(openShop)

-- Close the shop once the player walks away from the counter.
task.spawn(function()
	while true do
		task.wait(0.5)
		if openedAt then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (root.Position - openedAt).Magnitude > 16 then
				closeShop()
			end
		end
	end
end)
