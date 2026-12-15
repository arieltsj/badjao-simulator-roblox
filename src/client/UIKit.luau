--!strict
-- UI building blocks for the "clean minimal + illustrated icons" look: translucent dark panels,
-- Builder Sans text, a warm gold accent, and colourful icon images on buttons.
-- Icon sources live in tools/icons/make_icons.py (rendered to PNG and uploaded to Roblox).

local Players = game:GetService("Players")

local UIKit = {}

UIKit.Colors = {
	Panel = Color3.fromRGB(20, 18, 24),
	PanelLight = Color3.fromRGB(52, 48, 58),
	Tile = Color3.fromRGB(38, 35, 44),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(207, 200, 214),
	Dark = Color3.fromRGB(36, 28, 16),
	Accent = Color3.fromRGB(255, 210, 122),
	Coin = Color3.fromRGB(255, 210, 122),
	Hunger = Color3.fromRGB(255, 166, 92),
	Hygiene = Color3.fromRGB(108, 199, 255),
	XP = Color3.fromRGB(139, 224, 122),
	Good = Color3.fromRGB(110, 210, 120),
	Bad = Color3.fromRGB(240, 96, 90),
	Button = Color3.fromRGB(255, 210, 122),
}

UIKit.PanelTransparency = 0.38 -- HUD panels over the world
UIKit.ModalTransparency = 0.08 -- windows you read in

UIKit.Fonts = {
	Regular = Enum.Font.BuilderSans,
	Bold = Enum.Font.BuilderSansBold,
	Heavy = Enum.Font.BuilderSansExtraBold,
}

UIKit.Icons = {
	Alkansya = "rbxassetid://80613491943439",
	Bag = "rbxassetid://71698515932419",
	Beg = "rbxassetid://90918279113896",
	Box = "rbxassetid://93667110137234",
	Close = "rbxassetid://87674842571220",
	Coin = "rbxassetid://133894939481600",
	Crown = "rbxassetid://103223724504263",
	DoorIn = "rbxassetid://120777228773516",
	DoorOut = "rbxassetid://101188059024725",
	Drum = "rbxassetid://128127822264438",
	Food = "rbxassetid://75435498048053",
	Home = "rbxassetid://98943602524641",
	Hunger = "rbxassetid://131203836228928",
	Hygiene = "rbxassetid://106960236234010",
	Odds = "rbxassetid://77695511740244",
	Shard = "rbxassetid://90385323079941",
	Sign = "rbxassetid://135294514862829",
	Sprint = "rbxassetid://84603467228551",
	Star = "rbxassetid://126430481193745",
	Ticket = "rbxassetid://71629853753690",
	Trade = "rbxassetid://135507187277795",
	Wiper = "rbxassetid://140537180825122",
}

local C = UIKit.Colors

function UIKit.new(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function UIKit.corner(radius: number?): UICorner
	return UIKit.new("UICorner", { CornerRadius = UDim.new(0, radius or 10) })
end

function UIKit.padding(px: number, horizontal: number?): UIPadding
	local h = horizontal or px
	return UIKit.new("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, h),
		PaddingRight = UDim.new(0, h),
	})
end

-- A faint light edge that keeps dark panels readable over dark scenery.
function UIKit.edge(): UIStroke
	return UIKit.new("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Transparency = 0.88,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function merge(defaults: { [string]: any }, props: { [string]: any }): { [string]: any }
	for k, v in props do
		defaults[k] = v
	end
	return defaults
end

function UIKit.label(props: { [string]: any }): TextLabel
	return UIKit.new("TextLabel", merge({
		BackgroundTransparency = 1,
		TextColor3 = C.Text,
		Font = UIKit.Fonts.Bold,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, props))
end

function UIKit.icon(image: string, props: { [string]: any }?): ImageLabel
	return UIKit.new("ImageLabel", merge({
		Image = image,
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(28, 28),
	}, props or {}))
end

-- Text button. Default is the gold accent; pass BackgroundColor3 / TextColor3 for other looks.
function UIKit.button(props: { [string]: any }): TextButton
	local b = UIKit.new("TextButton", merge({
		BackgroundColor3 = C.Button,
		TextColor3 = C.Dark,
		Font = UIKit.Fonts.Bold,
		TextScaled = true,
		AutoButtonColor = true,
	}, props))
	UIKit.corner(10).Parent = b
	UIKit.new("UITextSizeConstraint", { MaxTextSize = 20, Parent = b })
	UIKit.padding(4, 8).Parent = b
	return b
end

-- Square menu button: illustrated icon with a small caption and an optional key hint.
-- props: Icon, Label, Key?, Size?, plus any ImageButton property.
function UIKit.iconButton(props: { [string]: any }): ImageButton
	local icon, caption, key = props.Icon, props.Label, props.Key
	props.Icon, props.Label, props.Key = nil, nil, nil
	local size = props.Size or UDim2.fromOffset(64, 64)
	props.Size = size
	local b = UIKit.new("ImageButton", merge({
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = UIKit.PanelTransparency,
		AutoButtonColor = true,
		Image = "",
	}, props), {
		UIKit.corner(16),
		UIKit.edge(),
	})
	UIKit.new("UIStroke", {
		Name = "Active",
		Color = C.Accent,
		Thickness = 2.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Enabled = false,
		Parent = b,
	})
	UIKit.icon(icon, {
		Name = "Icon",
		Size = UDim2.new(0.62, 0, 0.62, 0),
		Position = UDim2.new(0.5, 0, 0.06, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = b,
	})
	if caption then
		UIKit.label({
			Name = "Caption",
			Size = UDim2.new(1, -4, 0.22, 0),
			Position = UDim2.new(0.5, 0, 1, -3),
			AnchorPoint = Vector2.new(0.5, 1),
			Text = caption,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = b,
		})
	end
	if key then
		UIKit.label({
			Name = "Key",
			Size = UDim2.fromOffset(18, 16),
			Position = UDim2.fromOffset(4, 3),
			Text = key,
			TextColor3 = C.Muted,
			Font = UIKit.Fonts.Regular,
			Parent = b,
		})
	end
	return b
end

function UIKit.setActive(button: GuiObject, on: boolean)
	local stroke = button:FindFirstChild("Active")
	if stroke and stroke:IsA("UIStroke") then
		stroke.Enabled = on
	end
end

-- Translucent HUD panel.
function UIKit.panel(props: { [string]: any }, children: { Instance }?): Frame
	local frame = UIKit.new("Frame", merge({
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = UIKit.PanelTransparency,
	}, props), children)
	UIKit.corner(14).Parent = frame
	UIKit.edge().Parent = frame
	return frame
end

-- A ScreenGui with a UIScale that keeps sizes readable from small phones to large monitors.
function UIKit.screen(name: string, displayOrder: number?): ScreenGui
	local gui = UIKit.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = displayOrder or 0,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	local scale = UIKit.new("UIScale", { Parent = gui })
	local camera = workspace.CurrentCamera
	local function update()
		local size = camera.ViewportSize
		scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.65, 1.25)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Centered window: icon + title header with a close button, and a body frame for content.
-- Returns (window, body, title, closeButton).
function UIKit.modal(parent: Instance, name: string, width: number, icon: string?): (Frame, Frame, TextLabel, ImageButton)
	local frame = UIKit.new("Frame", {
		Name = name,
		Size = UDim2.fromOffset(width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = UIKit.ModalTransparency,
		Visible = false,
		Parent = parent,
	}, {
		UIKit.corner(18),
		UIKit.edge(),
		UIKit.padding(16),
		UIKit.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local header = UIKit.new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 0, Parent = frame })
	local titleX = 0
	if icon then
		UIKit.icon(icon, { Name = "Icon", Size = UDim2.fromOffset(40, 40), Parent = header })
		titleX = 50
	end
	local title = UIKit.label({
		Name = "Title",
		Size = UDim2.new(1, -titleX - 48, 0, 28),
		Position = UDim2.new(0, titleX, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Font = UIKit.Fonts.Heavy,
		Parent = header,
	})
	local close = UIKit.new("ImageButton", {
		Name = "Close",
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Image = UIKit.Icons.Close,
		Parent = header,
	})
	close.Activated:Connect(function()
		frame.Visible = false
	end)
	local body = UIKit.new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = frame,
	})
	return frame, body, title, close
end

-- Thin stat bar with an icon on the left and the value on the right.
-- Returns the row frame and a setter (fraction 0..1, label text, value text).
function UIKit.statRow(parent: Instance, icon: string, color: Color3, order: number): (Frame, (number, string, string) -> ())
	local row = UIKit.new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	UIKit.icon(icon, { Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
	local name = UIKit.label({
		Size = UDim2.new(0.6, -36, 0, 14),
		Position = UDim2.fromOffset(36, 0),
		TextColor3 = C.Muted,
		Font = UIKit.Fonts.Bold,
		Parent = row,
	})
	local value = UIKit.label({
		Size = UDim2.new(0.4, 0, 0, 14),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
	local track = UIKit.new("Frame", {
		Size = UDim2.new(1, -36, 0, 7),
		Position = UDim2.new(0, 36, 1, -4),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.85,
		Parent = row,
	}, { UIKit.corner(4) })
	local fill = UIKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = track }, { UIKit.corner(4) })
	return row, function(fraction: number, label: string, valueText: string)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		fill.Visible = fraction > 0
		name.Text = label
		value.Text = valueText
	end
end

-- Item type -> icon (Drum, Wiper, Sign).
function UIKit.itemIcon(itemType: string): string
	return (UIKit.Icons :: any)[itemType] or UIKit.Icons.Box
end

return UIKit
