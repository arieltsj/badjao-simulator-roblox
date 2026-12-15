--!strict
-- Windshield wiping, the Kotse job (Jobs.Wiping, unlocks at Lv 10). Select the Wiper slot on the hotbar
-- to hold your equipped wiper, walk up to a car waiting at a red light on the highway and hold the
-- "Wipe Windshield" prompt. The driver may tip; XP either way. One wipe per car per stop.
--
-- Every car's windshield has a WipePrompt, enabled on the server. Each client hides it locally unless it
-- can be used (Wiper in hand, Lv 10, car stopped, not wiped yet) and sets the hold time
-- for its own wiper. Everything is checked again here when the prompt fires, including the hold time.
--
-- Player attributes: WiperRarity (while holding a wiper, for the client's hold time).
-- ActiveJob = "Wiping" while holding the prompt (Survival drains Hunger faster).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Items = require(Shared.GameData.Items)
local Jobs = require(Shared.GameData.Jobs)
local Leveling = require(Shared.GameData.Leveling)
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local RarityGlow = require(Shared.RarityGlow)
local PlayerData = require(script.Parent.PlayerData)
local Coins = require(script.Parent.Coins)
local Traffic = require(script.Parent.Traffic)
local KalyePass = require(script.Parent.KalyePass)

local cfg = Jobs.Wiping
local MIN_LEVEL = Leveling.Unlocks.WindshieldWiping

local Wiping = {}

local props: { [Player]: BasePart } = {}
local holds: { [Player]: { Car: Model, Since: number, Ended: number? } } = {}

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind)
end

local function equippedWiper(player: Player): Items.ItemTemplate?
	local data = PlayerData.Get(player)
	local itemId = data and data.Equipped.Wiper
	local record = itemId and data and data.Items[itemId]
	return record and Items.ById[record.TemplateId]
end

local function holdSeconds(template: Items.ItemTemplate): number
	return cfg.HoldSeconds[template.Rarity] or cfg.HoldSeconds.Common
end

------------------------------------------------------------------ The wiper in hand

local function removeProp(player: Player)
	local prop = props[player]
	if prop then
		props[player] = nil
		prop:Destroy()
	end
	player:SetAttribute("WiperRarity", nil)
end

local function makeProp(player: Player, template: Items.ItemTemplate): BasePart?
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return nil
	end
	local rarity = Items.Rarities[template.Rarity]
	local stick = Instance.new("Part")
	stick.Name = "WiperProp"
	stick.Shape = Enum.PartType.Cylinder
	stick.Size = Vector3.new(2.2, 0.25, 0.25)
	stick.Color = Color3.fromRGB(120, 90, 60)
	stick.Material = Enum.Material.Wood
	stick.CanCollide = false
	stick.CanQuery = false
	stick.CanTouch = false
	stick.Massless = true
	-- the stick points forward and up out of the fist (local +X = forward after the turn), the blade
	-- across its far end
	stick.CFrame = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0) * CFrame.Angles(math.rad(35), 0, 0) * CFrame.new(0, 0, -0.9) * CFrame.Angles(0, math.rad(90), 0)
	local blade = Instance.new("Part")
	blade.Name = "Blade"
	blade.Size = Vector3.new(0.3, 0.35, 1.8)
	blade.Color = rarity.Color
	blade.Material = Enum.Material.SmoothPlastic
	blade.CanCollide = false
	blade.CanQuery = false
	blade.CanTouch = false
	blade.Massless = true
	blade.CFrame = stick.CFrame * CFrame.new(1.1, 0, 0)
	for _, pair in { { stick, hand }, { blade, stick } } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = pair[1]
		weld.Part1 = pair[2]
		weld.Parent = pair[1]
	end
	blade.Parent = stick
	stick:SetAttribute("ItemName", template.Name)
	RarityGlow.Apply(stick, template.Rarity, blade)
	stick.Parent = character
	return stick
end

local function onActiveTool(player: Player)
	if player:GetAttribute("ActiveTool") ~= "Wiper" then
		removeProp(player)
		return
	end
	if props[player] then
		return
	end
	local function refuse(text: string)
		player:SetAttribute("ActiveTool", nil)
		notify(player, text, "bad")
	end
	local data = PlayerData.Get(player)
	if not data then
		return refuse("You can't use a wiper right now.")
	end
	if data.Level < MIN_LEVEL then
		return refuse(`Windshield wiping unlocks at Lv {MIN_LEVEL}.`)
	end
	local template = equippedWiper(player)
	if not template then
		return refuse("Equip a wiper in your Bag first.")
	end
	local prop = makeProp(player, template)
	if not prop then
		return refuse("You can't use a wiper right now.")
	end
	props[player] = prop
	player:SetAttribute("WiperRarity", template.Rarity)
end

------------------------------------------------------------------ Wiping a car

local function endHold(player: Player)
	holds[player] = nil
	if player:GetAttribute("ActiveJob") == "Wiping" then
		player:SetAttribute("ActiveJob", nil)
	end
end

local function canWipeNow(player: Player): (boolean, string?)
	if player:GetAttribute("ActiveTool") ~= "Wiper" or not props[player] then
		return false, nil
	end
	if player:GetAttribute("KnockedOut") or player:GetAttribute("Begging") or player:GetAttribute("Busy") then
		return false, nil
	end
	local data = PlayerData.Get(player)
	if not data or data.Level < MIN_LEVEL then
		return false, `Windshield wiping unlocks at Lv {MIN_LEVEL}.`
	end
	return true, nil
end

local function carReady(model: Model): boolean
	local untilT = model:GetAttribute("StoppedUntil") :: number? or 0
	return not model:GetAttribute("Hidden") and not model:GetAttribute("Clean") and untilT > workspace:GetServerTimeNow()
end

local function onTriggered(player: Player, model: Model, windshield: BasePart)
	local hold = holds[player]
	endHold(player)
	local ok, why = canWipeNow(player)
	if not ok then
		if why then
			notify(player, why, "bad")
		end
		return
	end
	if not carReady(model) then
		return -- pulled away or already wiped
	end
	local template = equippedWiper(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not template or not root or (root.Position - windshield.Position).Magnitude > cfg.MaxDistance then
		return
	end
	-- HoldEnded may fire just before Triggered: accept a hold that ended a moment ago
	local held = if hold then (hold.Ended or os.clock()) - hold.Since else 0
	if not hold or hold.Car ~= model or (hold.Ended and os.clock() - hold.Ended > 0.5) or held < holdSeconds(template) * 0.8 then
		return -- held too briefly (or a different car)
	end

	model:SetAttribute("Clean", true)
	PlayerData.AddXP(player, cfg.XPPerWipe)
	KalyePass.Track(player, "Wipe")
	local driver = model:FindFirstChild("Driver") :: BasePart?
	local from = if driver then driver.Position else windshield.Position
	if math.random() < cfg.TipChance then
		local data = PlayerData.Get(player)
		local mult = Items.Rarities[template.Rarity].Multiplier * Stats.HygienePayout(data and data.Hygiene or 100)
		local amount = math.max(1, math.floor(math.random(cfg.CoinsMin, cfg.CoinsMax) * mult + 0.5))
		local paid = Coins.Pay(player, amount, "Wiping")
		Remotes.CoinPopup:FireClient(player, from + Vector3.new(0, 1.5, 0), paid, false)
	else
		notify(player, "The driver waved you off. Walang barya!")
	end
end

local function setupCar(model: Model)
	local windshield = model:FindFirstChild("Windshield") :: BasePart?
	if not windshield then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "WipePrompt"
	prompt.ActionText = "Wipe Windshield"
	prompt.ObjectText = "Kotse"
	prompt.HoldDuration = cfg.HoldSeconds.Common
	prompt.MaxActivationDistance = cfg.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Enabled = true -- each client hides it locally unless it can be used
	prompt.Parent = windshield
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if canWipeNow(player) and carReady(model) then
			holds[player] = { Car = model, Since = os.clock() }
			player:SetAttribute("ActiveJob", "Wiping")
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		local hold = holds[player]
		if hold and hold.Car == model and not hold.Ended then
			hold.Ended = os.clock()
			if player:GetAttribute("ActiveJob") == "Wiping" then
				player:SetAttribute("ActiveJob", nil)
			end
		end
	end)
	prompt.Triggered:Connect(function(player)
		onTriggered(player, model, windshield)
	end)
end

------------------------------------------------------------------ Setup

local function watch(player: Player)
	player:GetAttributeChangedSignal("ActiveTool"):Connect(function()
		onActiveTool(player)
	end)
	player.CharacterRemoving:Connect(function()
		removeProp(player)
		endHold(player)
		if player:GetAttribute("ActiveTool") == "Wiper" then
			player:SetAttribute("ActiveTool", nil)
		end
	end)
end

function Wiping.OnPlayerRemoving(player: Player)
	removeProp(player)
	holds[player] = nil
end

function Wiping.Init()
	for _, car in Traffic.Cars do
		setupCar(car.Model)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Wiping
