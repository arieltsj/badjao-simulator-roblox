--!strict
-- Inventory / collection window, hotbar (1-3), gacha box window, odds panel and pull reveal.
-- Bag opens with the on-screen button, B on keyboard, or D-pad up on gamepad.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage.Shared
local Boxes = require(Shared.GameData.Boxes)
local Items = require(Shared.GameData.Items)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local player = Players.LocalPlayer
local C = UIKit.Colors
local gui = UIKit.screen("Inventory", 4)

-- Our hotbar replaces the default backpack (and frees keys 1-3).
task.spawn(function()
	for _ = 1, 10 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
			break
		end
		task.wait(1)
	end
end)

type Snapshot = {
	Items: { { Id: string, TemplateId: string, Rarity: string, Locked: boolean } },
	Equipped: { [string]: string },
	Boxes: { [string]: number },
	Pity: { [string]: { SinceEpic: number, SinceLegendary: number } },
}
local inv: Snapshot = { Items = {}, Equipped = {}, Boxes = {}, Pity = {} }
local onChanged: { () -> () } = {}

local function ownedByTemplate(): { [string]: { Id: string, Locked: boolean } }
	local map = {}
	for _, item in inv.Items do
		map[item.TemplateId] = { Id = item.Id, Locked = item.Locked }
	end
	return map
end

local function equippedTemplate(slot: string): Items.ItemTemplate?
	local id = inv.Equipped[slot]
	if not id then
		return nil
	end
	for _, item in inv.Items do
		if item.Id == id then
			return Items.ById[item.TemplateId]
		end
	end
	return nil
end

local function rarityColor(rarity: string): Color3
	return Items.Rarities[rarity].Color
end

local function modal(name: string, width: number, order: number, icon: string?): (Frame, Frame, TextLabel)
	local frame, body, title = UIKit.modal(gui, name, width, icon)
	frame.ZIndex = order
	return frame, body, title
end

-- Empties a container, layouts included: every render adds the layout it needs (grid for
-- collections, list for boxes), and a leftover grid would squash the box rows into tiles.
local function clear(container: Instance)
	for _, child in container:GetChildren() do
		child:Destroy()
	end
end

------------------------------------------------------------------ Reveal

local reveal, revealBody, revealTitle = modal("Reveal", 340, 30, UIKit.Icons.Box)
local function showReveal(result)
	revealTitle.Text = "You got..."
	clear(revealBody)
	UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = revealBody })
	local template = Items.ById[result.TemplateId]
	local card = UIKit.new("Frame", {
		Size = UDim2.new(1, 0, 0, 190),
		BackgroundColor3 = rarityColor(result.Rarity),
		LayoutOrder = 1,
		Parent = revealBody,
	}, { UIKit.corner(14) })
	UIKit.icon(UIKit.itemIcon(template and template.Type or ""), {
		Size = UDim2.fromOffset(96, 96),
		Position = UDim2.new(0.5, 0, 0, 12),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = card,
	})
	UIKit.label({
		Size = UDim2.new(1, -16, 0, 30),
		Position = UDim2.fromOffset(8, 114),
		Text = result.Name,
		Font = UIKit.Fonts.Heavy,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		Parent = card,
	})
	UIKit.label({
		Size = UDim2.new(1, -16, 0, 20),
		Position = UDim2.fromOffset(8, 152),
		Text = result.Rarity:upper(),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		Parent = card,
	})
	UIKit.label({
		Size = UDim2.new(1, 0, 0, 20),
		Text = if result.New then "NEW! Added to your collection." else `Duplicate: +{result.Shards} Shards`,
		TextColor3 = if result.New then C.Good else C.Coin,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 2,
		Parent = revealBody,
	})
	reveal.Visible = true
end

------------------------------------------------------------------ Odds panel

local oddsWindow, oddsBody, oddsTitle = modal("Odds", 420, 25, UIKit.Icons.Odds)
local function showOdds(boxId: string)
	local box = Boxes.Boxes[boxId]
	oddsTitle.Text = box.Name .. " odds"
	clear(oddsBody)
	local scroll = UIKit.new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 320),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		BackgroundTransparency = 1,
		Parent = oddsBody,
	}, { UIKit.new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local n = 0
	local function line(text: string, color: Color3, bold: boolean?)
		n += 1
		UIKit.label({
			Size = UDim2.new(1, -10, 0, if bold then 22 else 18),
			Text = text,
			TextColor3 = color,
			Font = if bold then UIKit.Fonts.Bold else UIKit.Fonts.Regular,
			LayoutOrder = n,
			Parent = scroll,
		})
	end
	local pity = inv.Pity[boxId] or { SinceEpic = 0, SinceLegendary = 0 }
	local odds = Boxes.EffectiveOdds(box, pity)
	line("Odds for your next pull from this box:", C.Text, true)
	if Boxes.MinOrder(box, pity) > 1 then
		line("Pity reached: your next pull is guaranteed, odds below are updated.", C.Good, true)
	end
	if Boxes.HasRarityAtLeast(box, Items.Rarities.Epic.Order) then
		line(`Pity: {pity.SinceEpic}/{Boxes.Pity.EpicWithin} pulls to guaranteed Epic or better`, C.Coin, true)
	end
	if Boxes.HasRarityAtLeast(box, Items.Rarities.Legendary.Order) then
		line(`Pity: {pity.SinceLegendary}/{Boxes.Pity.LegendaryWithin} pulls to guaranteed Legendary or better`, C.Coin, true)
	end
	local current = ""
	for _, entry in Boxes.ItemOdds(box, pity) do
		if entry.Item.Rarity ~= current then
			current = entry.Item.Rarity
			line(`{current}: {string.format("%.4g", odds[current])}%`, rarityColor(current), true)
		end
		line(`   {entry.Item.Name} ({entry.Item.Type}) {string.format("%.4g", entry.Percent)}%`, C.Muted)
	end
	line("Probabilities are rounded; the total of the displayed odds may not equal exactly 100%.", C.Muted)
	line("Duplicates become Shards. Pity counts each pull, including every pull of a 10-pack.", C.Muted)
	oddsWindow.Visible = true
end

------------------------------------------------------------------ Box panel (vendor and Boxes tab)

local function open(boxId: string, payWith: string, status: TextLabel)
	local ok, message, result = Remotes.OpenBox:InvokeServer(boxId, payWith)
	status.Text = message
	status.TextColor3 = if ok then C.Good else C.Bad
	if ok and result then
		showReveal(result)
	end
end

local function renderBoxPanel(container: Frame, vendor: boolean)
	clear(container)
	UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = container })
	local status = UIKit.label({
		Size = UDim2.new(1, 0, 0, 22),
		Text = "",
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 99,
		Parent = container,
	})
	-- Rows scroll, so the window fits on small screens.
	local list = UIKit.new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 380),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Parent = container,
	}, { UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local order = 0
	local listHeight = 0
	local restricted = player:GetAttribute("PaidRandomRestricted") ~= false
	for _, boxId in Boxes.Shop do
		local box = Boxes.Boxes[boxId]
		if box.Phase then
			continue
		end
		local owned = inv.Boxes[boxId] or 0
		-- Robux boxes are sold only at the Sari-Sari counter (the vendor panel), like coin and ticket boxes
		local robux = vendor and box.Products ~= nil and not restricted and Store.available(box.Products.One)
		if not vendor and owned == 0 and not robux then
			continue
		end
		if vendor and box.FreeOnly and owned == 0 then
			continue
		end
		order += 1
		-- Top button row (Open / coins / ticket) only when one of those buttons exists.
		local topRow = owned > 0 or (vendor and (box.CoinPrice ~= nil or box.TicketCost ~= nil))
		local rowHeight = 58 + (if topRow then 44 else 0) + (if robux then 44 else 0)
		listHeight += rowHeight + 8
		local row = UIKit.new("Frame", {
			Size = UDim2.new(1, -10, 0, rowHeight),
			BackgroundColor3 = C.Tile,
			LayoutOrder = order,
			Parent = list,
		}, { UIKit.corner(12) })
		UIKit.icon(UIKit.Icons.Box, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(10, 8), Parent = row })
		UIKit.label({ Size = UDim2.new(0.6, -60, 0, 22), Position = UDim2.fromOffset(62, 10), Text = box.Name, Parent = row })
		UIKit.label({
			Size = UDim2.new(0.6, -60, 0, 16),
			Position = UDim2.fromOffset(62, 34),
			Text = if owned > 0 then `You have {owned}` else (box.Blurb or ""),
			TextColor3 = C.Muted,
			Font = UIKit.Fonts.Regular,
			Parent = row,
		})
		local odds = UIKit.new("ImageButton", {
			Size = UDim2.fromOffset(84, 30),
			Position = UDim2.new(1, -10, 0, 10),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = C.PanelLight,
			Image = "",
			Parent = row,
		}, { UIKit.corner(10) })
		UIKit.icon(UIKit.Icons.Odds, { Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = odds })
		UIKit.label({ Size = UDim2.new(1, -36, 0, 16), Position = UDim2.new(0, 32, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Text = "Odds", Parent = odds })
		odds.Activated:Connect(function()
			showOdds(boxId)
		end)
		local buttons = UIKit.new("Frame", {
			Size = UDim2.new(1, -20, 0, 36),
			Position = UDim2.fromOffset(10, 60),
			BackgroundTransparency = 1,
			Parent = row,
		}, { UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })
		local function action(text: string, payWith: string)
			local b = UIKit.button({ Size = UDim2.new(0.32, 0, 1, 0), Text = text, Parent = buttons })
			b.Activated:Connect(function()
				open(boxId, payWith, status)
			end)
		end
		if robux and box.Products then
			-- Robux row (vendor only). The Odds button above is there before any purchase (Roblox policy).
			local paid = UIKit.new("Frame", {
				Size = UDim2.new(1, -20, 0, 36),
				Position = UDim2.fromOffset(10, if topRow then 102 else 58),
				BackgroundTransparency = 1,
				Parent = row,
			}, { UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })
			for _, pack in { { box.Products.One, "1 box" }, { box.Products.Ten, "10 boxes" } } do
				local b = UIKit.button({
					Size = UDim2.new(0.49, 0, 1, 0),
					Text = `{pack[2]}  {Store.price(pack[1])}`,
					BackgroundColor3 = Color3.fromRGB(0, 176, 111),
					TextColor3 = C.Text,
					Parent = paid,
				})
				b.Activated:Connect(function()
					local ok, message = Store.buy(pack[1])
					if not ok then
						status.Text = message
						status.TextColor3 = C.Bad
					end
				end)
			end
		end
		if owned > 0 then
			action("Open", "owned")
		end
		if vendor and box.CoinPrice then
			action(`{box.CoinPrice} coins`, "coins")
		end
		if vendor and box.TicketCost and not box.FreeOnly then
			action(`{box.TicketCost} ticket ({(player:GetAttribute("Tickets") :: number?) or 0})`, "ticket")
		end
	end
	if order == 0 then
		UIKit.label({
			Size = UDim2.new(1, 0, 0, 40),
			Text = "No boxes. Buy them at the Sari-Sari Store (next to the Barangay Hall), or find a Basura Box in the trash.",
			TextColor3 = C.Muted,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			LayoutOrder = 1,
			Parent = list,
		})
		listHeight = 48
	end
	list.Size = UDim2.new(1, 0, 0, math.min(listHeight, 400))
end

local shopWindow, shopBody, shopTitle = modal("BoxShop", 460, 20, UIKit.Icons.Box)
shopTitle.Text = "Gacha Boxes"
local shopOpenedAt: Vector3? = nil
Remotes.OpenBoxShop.OnClientEvent:Connect(function()
	renderBoxPanel(shopBody, true)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	shopOpenedAt = root and root.Position
	local bag = gui:FindFirstChild("Bag") :: Frame?
	if bag then
		bag.Visible = false
	end
	shopWindow.Visible = true
end)
table.insert(onChanged, function()
	if shopWindow.Visible then
		renderBoxPanel(shopBody, true)
	end
end)
task.spawn(function()
	while true do
		task.wait(0.5)
		if shopWindow.Visible and shopOpenedAt then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (root.Position - shopOpenedAt).Magnitude > 16 then
				shopWindow.Visible = false
			end
		end
	end
end)

------------------------------------------------------------------ Inventory window

local invWindow, invBody, invTitle = modal("Bag", 580, 10, UIKit.Icons.Bag)
UIKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = invBody })
local currency = UIKit.new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = 1, Parent = invBody }, {
	UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
UIKit.icon(UIKit.Icons.Shard, { Size = UDim2.fromOffset(22, 22), LayoutOrder = 1, Parent = currency })
local shardsLabel = UIKit.label({ Size = UDim2.fromOffset(110, 16), TextColor3 = C.Muted, LayoutOrder = 2, Parent = currency })
UIKit.icon(UIKit.Icons.Ticket, { Size = UDim2.fromOffset(22, 22), LayoutOrder = 3, Parent = currency })
local ticketsLabel = UIKit.label({ Size = UDim2.fromOffset(150, 16), TextColor3 = C.Muted, LayoutOrder = 4, Parent = currency })
local tabs = UIKit.new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 2, Parent = invBody }, {
	UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }),
})
local content = UIKit.new("Frame", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = 3,
	Parent = invBody,
})
local invStatus = UIKit.label({
	Size = UDim2.new(1, 0, 0, 20),
	Text = "",
	TextColor3 = C.Muted,
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = 4,
	Parent = invBody,
})

local TABS = { { "Drum", "Drums" }, { "Wiper", "Wipers" }, { "Sign", "Signs" }, { "Boxes", "Boxes" } }
local currentTab = "Sign"
local tabButtons: { [string]: TextButton } = {}

local function renderCollection(itemType: string)
	clear(content)
	UIKit.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(102, 112),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = content,
	})
	local owned = ownedByTemplate()
	local equippedId = inv.Equipped[itemType]
	local i = 0
	for _, info in Items.RarityList do
		for _, template in Items.List do
			if template.Type ~= itemType or template.Rarity ~= info.Name then
				continue
			end
			i += 1
			local mine = owned[template.Id]
			local color = rarityColor(template.Rarity)
			local tile = UIKit.new("TextButton", {
				Text = "",
				BackgroundColor3 = C.Tile,
				AutoButtonColor = mine ~= nil,
				LayoutOrder = i,
				Parent = content,
			}, { UIKit.corner(12) })
			UIKit.new("UIStroke", {
				Color = color,
				Thickness = if mine and mine.Id == equippedId then 3 else 1.5,
				Transparency = if mine then 0 else 0.6,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = tile,
			})
			UIKit.icon(UIKit.itemIcon(itemType), {
				Size = UDim2.fromOffset(48, 48),
				Position = UDim2.new(0.5, 0, 0, 8),
				AnchorPoint = Vector2.new(0.5, 0),
				ImageColor3 = if mine then Color3.new(1, 1, 1) else Color3.new(0, 0, 0),
				ImageTransparency = if mine then 0 else 0.55,
				Parent = tile,
			})
			UIKit.label({
				Size = UDim2.new(1, -8, 0, 26),
				Position = UDim2.fromOffset(4, 58),
				Text = if mine then template.Name else "???",
				TextColor3 = if mine then C.Text else C.Muted,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = tile,
			}, nil)
			UIKit.new("UITextSizeConstraint", { MaxTextSize = 14, Parent = tile:FindFirstChildOfClass("TextLabel") })
			UIKit.label({
				Size = UDim2.new(1, -8, 0, 13),
				Position = UDim2.new(0, 4, 1, -20),
				Text = if mine and mine.Id == equippedId then "EQUIPPED"
					elseif mine and mine.Locked then "LOCKED"
					elseif not mine and template.Exclusive then "Kalye Pass"
					else template.Rarity,
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = tile,
			})
			if mine then
				tile.Activated:Connect(function()
					local ok, message = Remotes.EquipItem:InvokeServer(mine.Id)
					invStatus.Text = message
					invStatus.TextColor3 = if ok then C.Good else C.Bad
				end)
				tile.MouseButton2Click:Connect(function()
					local _, message = Remotes.ToggleLock:InvokeServer(mine.Id)
					invStatus.Text = message
				end)
			end
		end
	end
end

local function renderInventory()
	invTitle.Text = "Bag"
	shardsLabel.Text = `{(player:GetAttribute("Shards") :: number?) or 0} Shards`
	ticketsLabel.Text = `{(player:GetAttribute("Tickets") :: number?) or 0} Gacha Tickets`
	for key, b in tabButtons do
		b.BackgroundColor3 = if key == currentTab then C.Button else C.PanelLight
		b.TextColor3 = if key == currentTab then C.Dark else C.Text
	end
	if currentTab == "Boxes" then
		renderBoxPanel(content, false)
	else
		renderCollection(currentTab)
	end
end

for _, tab in TABS do
	local b = UIKit.button({ Size = UDim2.new(0.24, 0, 1, 0), Text = tab[2], BackgroundColor3 = C.PanelLight, TextColor3 = C.Text, Parent = tabs })
	tabButtons[tab[1]] = b
	b.Activated:Connect(function()
		currentTab = tab[1]
		invStatus.Text = if tab[1] == "Boxes" then "" else "Tap to equip. Right-click to lock."
		renderInventory()
	end)
end
table.insert(onChanged, function()
	if invWindow.Visible then
		renderInventory()
	end
end)

------------------------------------------------------------------ Hotbar (bottom center) + Bag menu button

local hotbar = UIKit.panel({
	Name = "Hotbar",
	Size = UDim2.fromOffset(0, 68),
	AutomaticSize = Enum.AutomaticSize.X,
	Position = UDim2.new(0.5, 0, 1, -16),
	AnchorPoint = Vector2.new(0.5, 1),
	Parent = gui,
}, {
	UIKit.padding(8),
	UIKit.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local SLOTS = { "Drum", "Wiper", "Sign" }
local slotButtons: { [string]: TextButton } = {}
local slotParts: { [string]: { Name: TextLabel, Icon: ImageLabel, Bar: Frame } } = {}
local activeTool: string? = nil

local function renderHotbar()
	for _, slot in SLOTS do
		local b = slotButtons[slot]
		local parts = slotParts[slot]
		local template = equippedTemplate(slot)
		parts.Name.Text = if template then template.Name else `No {slot:lower()}`
		parts.Name.TextColor3 = if template then C.Text else C.Muted
		parts.Icon.ImageTransparency = if template then 0 else 0.6
		parts.Bar.BackgroundColor3 = if template then rarityColor(template.Rarity) else C.PanelLight
		UIKit.setActive(b, activeTool == slot)
	end
end

local function selectSlot(slot: string)
	activeTool = if activeTool == slot then nil else slot
	Remotes.SetActiveTool:InvokeServer(activeTool)
	renderHotbar()
	-- A refused tool (no item equipped, level too low) is set and cleared on the server in one go, so
	-- the attribute may never change here: check what the server ended up with.
	task.delay(0.5, function()
		activeTool = player:GetAttribute("ActiveTool") :: string?
		renderHotbar()
	end)
end

-- The server can clear the tool too (e.g. drums stop when you walk away), so follow its attribute.
player:GetAttributeChangedSignal("ActiveTool"):Connect(function()
	activeTool = player:GetAttribute("ActiveTool") :: string?
	renderHotbar()
end)

for i, slot in SLOTS do
	local b = UIKit.new("TextButton", {
		Name = slot,
		Size = UDim2.fromOffset(150, 52),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.92,
		Text = "",
		AutoButtonColor = true,
		LayoutOrder = i,
		Parent = hotbar,
	}, { UIKit.corner(10) })
	UIKit.new("UIStroke", {
		Name = "Active",
		Color = C.Accent,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Enabled = false,
		Parent = b,
	})
	local icon = UIKit.icon(UIKit.itemIcon(slot), { Size = UDim2.fromOffset(36, 36), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = b })
	UIKit.label({
		Size = UDim2.new(1, -56, 0, 13),
		Position = UDim2.fromOffset(50, 9),
		Text = `{i}  {slot}`,
		TextColor3 = C.Muted,
		Font = UIKit.Fonts.Regular,
		Parent = b,
	})
	local name = UIKit.label({
		Size = UDim2.new(1, -56, 0, 26),
		Position = UDim2.fromOffset(50, 22),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = b,
	})
	UIKit.new("UITextSizeConstraint", { MaxTextSize = 14, Parent = name })
	local bar = UIKit.new("Frame", {
		Size = UDim2.new(1, -20, 0, 3),
		Position = UDim2.new(0.5, 0, 1, -3),
		AnchorPoint = Vector2.new(0.5, 1),
		BorderSizePixel = 0,
		Parent = b,
	}, { UIKit.corner(2) })
	slotButtons[slot] = b
	slotParts[slot] = { Name = name, Icon = icon, Bar = bar }
end
table.insert(onChanged, renderHotbar)

local bagButton = UIKit.iconButton({
	Name = "BagButton",
	Icon = UIKit.Icons.Bag,
	Label = "Bag",
	Key = "B",
	Position = UDim2.new(1, -16, 0.5, -74),
	AnchorPoint = Vector2.new(1, 0.5),
	Parent = gui,
})
invWindow:GetPropertyChangedSignal("Visible"):Connect(function()
	UIKit.setActive(bagButton, invWindow.Visible)
end)

-- Input: Bag toggle and hotbar slots, one binding per device.
local context = UIKit.new("InputContext", { Name = "InventoryContext", Parent = script })
local function action(name: string, key: Enum.KeyCode, pad: Enum.KeyCode, button: GuiButton, fn: () -> ())
	local a = UIKit.new("InputAction", { Name = name, Parent = context })
	UIKit.new("InputBinding", { Name = "Keyboard", KeyCode = key, Parent = a })
	UIKit.new("InputBinding", { Name = "Gamepad", KeyCode = pad, Parent = a })
	UIKit.new("InputBinding", { Name = "Touch", UIButton = button, Parent = a })
	a.Pressed:Connect(fn)
end
action("ToggleBag", Enum.KeyCode.B, Enum.KeyCode.DPadUp, bagButton, function()
	invWindow.Visible = not invWindow.Visible
	if invWindow.Visible then
		shopWindow.Visible = false
		renderInventory()
	end
end)
action("Slot1", Enum.KeyCode.One, Enum.KeyCode.DPadLeft, slotButtons.Drum, function()
	selectSlot("Drum")
end)
action("Slot2", Enum.KeyCode.Two, Enum.KeyCode.DPadDown, slotButtons.Wiper, function()
	selectSlot("Wiper")
end)
action("Slot3", Enum.KeyCode.Three, Enum.KeyCode.DPadRight, slotButtons.Sign, function()
	selectSlot("Sign")
end)

Store.Open.Event:Connect(function(what: string)
	if what == "Boxes" then
		currentTab = "Boxes"
		invStatus.Text = ""
		shopWindow.Visible = false
		invWindow.Visible = true
		renderInventory()
	end
end)

------------------------------------------------------------------ Data

local function apply(snap: Snapshot?)
	if not snap then
		return
	end
	inv = snap
	for _, fn in onChanged do
		fn()
	end
end

Remotes.InventoryChanged.OnClientEvent:Connect(apply)
player:GetAttributeChangedSignal("Tickets"):Connect(function()
	apply(inv)
end)
player:GetAttributeChangedSignal("Shards"):Connect(function()
	apply(inv)
end)
player:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(function()
	apply(inv)
end)
Store.PricesLoaded.Event:Connect(function()
	apply(inv)
end)
task.spawn(function()
	-- data may still be loading right after joining
	for _ = 1, 20 do
		local snap = Remotes.GetInventory:InvokeServer()
		if snap then
			apply(snap)
			return
		end
		task.wait(1)
	end
end)
