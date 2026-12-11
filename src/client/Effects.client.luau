--!strict
-- Small visual effects: a coin flies from the NPC to you and a "+N" pops above your head.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer

local function popup(head: BasePart, text: string, color: Color3, withCoin: boolean)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 44)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = head
	local row = Instance.new("Frame")
	row.Size = UDim2.fromScale(1, 1)
	row.BackgroundTransparency = 1
	row.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = row
	local coin: ImageLabel? = nil
	if withCoin then
		coin = UIKit.icon(UIKit.Icons.Coin, { Size = UDim2.fromOffset(32, 32), Parent = row })
	end
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(0, 40)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextSize = 32
	label.Font = UIKit.Fonts.Heavy
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = row
	gui.Parent = player:WaitForChild("PlayerGui")
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	if coin then
		TweenService:Create(coin, info, { ImageTransparency = 1 }):Play()
	end
	Debris:AddItem(gui, 1.3)
end

Remotes.CoinPopup.OnClientEvent:Connect(function(from: Vector3, amount: number, premium: boolean)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local coin = Instance.new("Part")
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.2, 1, 1)
	coin.Color = Color3.fromRGB(255, 200, 50)
	coin.Material = Enum.Material.Neon
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanQuery = false
	coin.CanTouch = false
	coin.CFrame = CFrame.new(from + Vector3.new(0, 1.5, 0))
	coin.Parent = workspace
	local tween = TweenService:Create(coin, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { CFrame = head.CFrame })
	tween:Play()
	tween.Completed:Connect(function()
		coin:Destroy()
		if amount > 0 then
			popup(head, `+{amount}`, if premium then Color3.fromRGB(255, 236, 140) else Color3.fromRGB(255, 210, 122), true)
		else
			popup(head, "FULL!", Color3.fromRGB(240, 96, 90), false)
		end
	end)
end)

------------------------------------------------------------------ Mythic rainbow glow

-- Items tagged by RarityGlow cycle their light, sparkles and Neon parts through the rainbow.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local RarityGlow = require(ReplicatedStorage.Shared.RarityGlow)

local rainbow: { [BasePart]: boolean } = {}
local function track(part: Instance)
	if part:IsA("BasePart") then
		rainbow[part] = true
	end
end
CollectionService:GetInstanceAddedSignal(RarityGlow.RainbowTag):Connect(track)
CollectionService:GetInstanceRemovedSignal(RarityGlow.RainbowTag):Connect(function(part)
	rainbow[part :: BasePart] = nil
end)
for _, part in CollectionService:GetTagged(RarityGlow.RainbowTag) do
	track(part)
end

RunService.RenderStepped:Connect(function()
	if next(rainbow) == nil then
		return
	end
	local color = Color3.fromHSV((os.clock() * 0.25) % 1, 0.8, 1)
	for part in rainbow do
		local light = part:FindFirstChild("RarityLight")
		if light and light:IsA("PointLight") then
			light.Color = color
		end
		local sparkles = part:FindFirstChild("RaritySparkles")
		if sparkles and sparkles:IsA("ParticleEmitter") then
			sparkles.Color = ColorSequence.new(color)
		end
		for _, child in part:GetChildren() do
			if child:IsA("BasePart") and child.Material == Enum.Material.Neon then
				child.Color = color
			end
		end
		if part.Material == Enum.Material.Neon then
			part.Color = color
		end
	end
end)
