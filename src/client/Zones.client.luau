--!strict
-- Zone banner: when you walk into another district (parts tagged DistrictZone with District, Level and
-- Title attributes), its name and level show at the top of the screen for a few seconds. Levels are
-- labels only (no gates). Where zone rectangles overlap, the smallest one wins (the Food Park inside the
-- Highway's row). The current district is also kept in the player's "Zone" attribute on this client.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local player = Players.LocalPlayer
local SHOW_SECONDS = 3.5

local gui = UIKit.screen("ZoneBanner", 5)
local banner = UIKit.panel({
	Name = "Banner",
	Size = UDim2.fromOffset(420, 74),
	Position = UDim2.new(0.5, 0, 0, 70),
	AnchorPoint = Vector2.new(0.5, 0),
	Visible = false,
	Parent = gui,
})
local level = UIKit.label({
	Name = "Level",
	Size = UDim2.new(1, -24, 0, 22),
	Position = UDim2.fromOffset(12, 8),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = UIKit.Colors.Accent,
	Font = UIKit.Fonts.Bold,
	Parent = banner,
})
local title = UIKit.label({
	Name = "Title",
	Size = UDim2.new(1, -24, 0, 34),
	Position = UDim2.fromOffset(12, 30),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = UIKit.Fonts.Heavy,
	Parent = banner,
})

local function zoneAt(pos: Vector3): BasePart?
	local best: BasePart? = nil
	local bestArea = math.huge
	for _, zone in CollectionService:GetTagged("DistrictZone") do
		if zone:IsA("BasePart") then
			local p = zone.CFrame:PointToObjectSpace(pos)
			local half = zone.Size / 2
			if math.abs(p.X) <= half.X and math.abs(p.Z) <= half.Z then
				local area = zone.Size.X * zone.Size.Z
				if area < bestArea then
					best, bestArea = zone, area
				end
			end
		end
	end
	return best
end

local showId = 0
local function show(zone: BasePart)
	showId += 1
	local id = showId
	local lv = zone:GetAttribute("Level") :: number?
	level.Text = if lv then `Lv {lv} Zone` else ""
	title.Text = (zone:GetAttribute("Title") :: string?) or zone:GetAttribute("District") :: string? or ""
	banner.Visible = true
	banner.BackgroundTransparency = 1
	level.TextTransparency = 1
	title.TextTransparency = 1
	local info = TweenInfo.new(0.35)
	TweenService:Create(banner, info, { BackgroundTransparency = UIKit.PanelTransparency }):Play()
	TweenService:Create(level, info, { TextTransparency = 0 }):Play()
	TweenService:Create(title, info, { TextTransparency = 0 }):Play()
	task.delay(SHOW_SECONDS, function()
		if id ~= showId then
			return
		end
		local out = TweenInfo.new(0.6)
		TweenService:Create(banner, out, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(level, out, { TextTransparency = 1 }):Play()
		local t = TweenService:Create(title, out, { TextTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		if id == showId then
			banner.Visible = false
		end
	end)
end

local current: string? = nil
task.spawn(function()
	while true do
		task.wait(0.5)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local zone = zoneAt(root.Position)
			local name = zone and zone:GetAttribute("District") :: string?
			if zone and name and name ~= current then
				current = name
				player:SetAttribute("Zone", name)
				show(zone)
			end
		end
	end
end)
