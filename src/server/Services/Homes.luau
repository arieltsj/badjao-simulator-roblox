--!strict
-- Home system (GDD: Home system): random plot on join, owner-only shower, alkansya (bank) and banig.
-- Every prompt checks ownership on the server. The door is opened client-side for the owner only.
--
-- Plots (tag HomePlot, PlotId) are permanent in the slums. The house is not: when a player joins,
-- one of ServerStorage.HomeTemplates is cloned onto their plot's HouseAnchor, and it is removed when
-- they leave (map rework, 2026-12-14). Template parts carry their tags in a SpawnTags attribute.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Homes = require(Shared.GameData.Homes)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Analytics = require(script.Parent.Analytics)
local Goals = require(script.Parent.Goals)
local KalyePass = require(script.Parent.KalyePass)

local HomeService = {}

local plots: { [number]: Model } = {}
local templates: { Model } = {}
local owners: { [number]: Player } = {}
local playerPlot: { [Player]: number } = {}
local cooldowns: { [Player]: { [string]: number } } = {}

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function HomeService.PlotOf(player: Player): Model?
	local id = playerPlot[player]
	return id and plots[id]
end

local function ownsPart(player: Player, part: Instance): boolean
	local id = part:GetAttribute("PlotId")
	return type(id) == "number" and owners[id] == player
end

local function onCooldown(player: Player, key: string, seconds: number): number?
	local now = os.clock()
	local list = cooldowns[player]
	if not list then
		list = {}
		cooldowns[player] = list
	end
	local readyAt = list[key] or 0
	if readyAt > now then
		return math.ceil(readyAt - now)
	end
	list[key] = now + seconds
	return nil
end

local function canAct(player: Player): boolean
	return PlayerData.Get(player) ~= nil
		and not player:GetAttribute("KnockedOut")
		and not player:GetAttribute("Busy")
end

-- Holds the player still at `cf` for `seconds`, then calls done(). Used by shower and sleep.
local function busyAt(player: Player, cf: CFrame, seconds: number, done: () -> ())
	local root = rootOf(player)
	if not root then
		return
	end
	local before = root.CFrame
	player:SetAttribute("Busy", true)
	root.Anchored = true
	root.CFrame = cf
	task.delay(seconds, function()
		player:SetAttribute("Busy", nil)
		if root.Parent and not player:GetAttribute("KnockedOut") then
			root.CFrame = before
			root.Anchored = false
		end
		if PlayerData.Get(player) then
			done()
		end
	end)
end

------------------------------------------------------------------ Prompts

local function prompt(part: BasePart, action: string, object: string, key: Enum.KeyCode?, gamepadKey: Enum.KeyCode?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	if key then
		p.KeyboardKeyCode = key
	end
	if gamepadKey then
		p.GamepadKeyCode = gamepadKey
	end
	-- Prompts sit at their parent's position; anchor flat props' prompts at chest height so they stay on screen.
	local anchor = part:FindFirstChild("PromptAnchor") :: Attachment?
	if not anchor then
		local a = Instance.new("Attachment")
		a.Name = "PromptAnchor"
		a.Parent = part
		a.WorldPosition = part.Position + Vector3.new(0, math.max(0, 3 - part.Size.Y / 2), 0)
		anchor = a
	end
	p.Parent = anchor
	return p
end

local function payWater(player: Player, cost: number): boolean
	local data = PlayerData.Get(player)
	if not data then
		return false
	end
	if data.Coins >= cost then
		data.Coins -= cost
	elseif data.Bank >= cost then
		data.Bank -= cost
	else
		return false
	end
	PlayerData.Sync(player)
	Analytics.CoinSink(player, cost, data.Coins + data.Bank, "ShowerWater", Enum.AnalyticsEconomyTransactionType.Gameplay.Name)
	return true
end

local function setupShower(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	prompt(part, "Shower", "Shower").Triggered:Connect(function(player)
		if not ownsPart(player, part) then
			notify(player, "This isn't your home.", "bad")
			return
		end
		if not canAct(player) then
			return
		end
		local cooldown = Homes.Shower.CooldownSeconds
		if player:GetAttribute("VIP") then
			cooldown *= Config.VIP.ShowerCooldownMultiplier
		end
		local data = PlayerData.Get(player)
		if data and data.Coins < Homes.Shower.Cost and data.Bank < Homes.Shower.Cost then
			notify(player, `Water costs {Homes.Shower.Cost} coins.`, "bad")
			return
		end
		local wait = onCooldown(player, "Shower", cooldown)
		if wait then
			notify(player, `The water tank is refilling. Try again in {wait}s.`)
			return
		end
		if not payWater(player, Homes.Shower.Cost) then
			return
		end
		local water = Instance.new("ParticleEmitter")
		water.Color = ColorSequence.new(Color3.fromRGB(170, 220, 255))
		water.Size = NumberSequence.new(0.2)
		water.Rate = 60
		water.Speed = NumberRange.new(8, 12)
		water.EmissionDirection = Enum.NormalId.Bottom
		water.Lifetime = NumberRange.new(0.6)
		water.Parent = part
		busyAt(player, CFrame.new(part.Position - Vector3.new(0, 0.5, 0)), Homes.Shower.Seconds, function()
			water:Destroy()
			local d = PlayerData.Get(player)
			if d then
				d.Hygiene = 100
				PlayerData.Sync(player)
			end
			notify(player, "Fresh and clean! Hygiene is 100.", "good")
			KalyePass.Track(player, "Shower")
		end)
	end)
end

local function setupAlkansya(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	prompt(part, "Deposit coins", "Coin Bank").Triggered:Connect(function(player)
		local data = PlayerData.Get(player)
		if not data or not ownsPart(player, part) then
			notify(player, "This isn't your coin bank.", "bad")
			return
		end
		if not canAct(player) or data.Coins <= 0 then
			return
		end
		local amount = data.Coins
		data.Bank += amount
		data.Coins = 0
		PlayerData.Sync(player)
		Goals.Mark(player, "Banked")
		notify(player, `Saved {amount} coins in your coin bank.`, "good")
	end)

	local withdraw = prompt(part, "Withdraw coins", "Coin Bank", Enum.KeyCode.R, Enum.KeyCode.ButtonY)
	withdraw.UIOffset = Vector2.new(0, 70)
	withdraw.Triggered:Connect(function(player)
		local data = PlayerData.Get(player)
		if not data or not ownsPart(player, part) or not canAct(player) then
			return
		end
		local room = PlayerData.CoinCap(player) - data.Coins
		local amount = math.min(room, data.Bank)
		if amount <= 0 then
			notify(player, if data.Bank <= 0 then "Your coin bank is empty." else "Your coin holder is full.")
			return
		end
		data.Bank -= amount
		data.Coins += amount
		PlayerData.Sync(player)
		notify(player, `Took {amount} coins.`)
	end)
end

local MOOD_UP = { Sad = "Neutral", Neutral = "Happy", Happy = "Happy" }

local function setupBanig(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	prompt(part, "Sleep", "Banig").Triggered:Connect(function(player)
		if not ownsPart(player, part) then
			notify(player, "This isn't your banig.", "bad")
			return
		end
		if not canAct(player) then
			return
		end
		local wait = onCooldown(player, "Sleep", Homes.Banig.CooldownSeconds)
		if wait then
			notify(player, `You're not sleepy yet. Try again in {wait}s.`)
			return
		end
		local lying = part.CFrame * CFrame.new(0, 1.2, 0) * CFrame.Angles(math.rad(-90), 0, 0)
		notify(player, "Zzz...")
		busyAt(player, lying, Homes.Banig.SleepSeconds, function()
			local data = PlayerData.Get(player)
			if data then
				data.Mood = MOOD_UP[data.Mood] or data.Mood
				data.SadFoodStreak = 0
				PlayerData.Sync(player)
				notify(player, `Good nap! Mood: {data.Mood}.`, "good")
			end
		end)
	end)
end

------------------------------------------------------------------ Plots

-- Per-plot house colours (painted plywood walls, rusty or painted tin roofs, painted doors).
local PAINT = {
	Wall = { Color3.fromRGB(196, 160, 112), Color3.fromRGB(170, 130, 90), Color3.fromRGB(205, 180, 140), Color3.fromRGB(120, 170, 160), Color3.fromRGB(215, 150, 130), Color3.fromRGB(150, 175, 210), Color3.fromRGB(225, 205, 120) },
	Roof = { Color3.fromRGB(150, 90, 60), Color3.fromRGB(120, 120, 125), Color3.fromRGB(70, 120, 150), Color3.fromRGB(170, 70, 55), Color3.fromRGB(95, 130, 90) },
	Door = { Color3.fromRGB(60, 100, 160), Color3.fromRGB(150, 60, 50), Color3.fromRGB(60, 130, 90), Color3.fromRGB(200, 150, 50) },
}
local SETUPS: { [string]: (Instance) -> () } -- filled below (the prompt builders)

local function spawnHouse(id: number)
	local plot = plots[id]
	local anchor = plot and plot:FindFirstChild("HouseAnchor")
	if not plot or not anchor or not anchor:IsA("BasePart") or #templates == 0 or plot:FindFirstChild("House") then
		return
	end
	local house = templates[(id - 1) % #templates + 1]:Clone()
	house.Name = "House"
	local rng = Random.new(id * 7919)
	local colors = {}
	for kind, list in PAINT do
		colors[kind] = list[rng:NextInteger(1, #list)]
	end
	for _, d in house:GetDescendants() do
		local tags = d:GetAttribute("SpawnTags")
		if type(tags) == "string" then
			for _, tag in string.split(tags, ",") do
				d:AddTag(tag)
			end
			d:SetAttribute("SpawnTags", nil)
			d:SetAttribute("PlotId", id)
		end
		local paint = d:GetAttribute("Paint")
		if type(paint) == "string" and colors[paint] and d:IsA("BasePart") then
			d.Color = colors[paint]
		end
	end
	house:PivotTo(anchor.CFrame)
	house.Parent = plot -- attributes and tags are set first: the client's HomeDoor handler reads PlotId
	for tag, setup in SETUPS do
		for _, d in house:GetDescendants() do
			if d:HasTag(tag) then
				setup(d)
			end
		end
	end
end

local function removeHouse(id: number)
	local house = plots[id] and plots[id]:FindFirstChild("House")
	if house then
		house:Destroy()
	end
end

local function setSign(plot: Model, player: Player?)
	local door = plot:FindFirstChild("Door", true)
	if not door then
		return
	end
	local sign = door:FindFirstChild("OwnerSign") :: BillboardGui?
	if not player then
		if sign then
			sign:Destroy()
		end
		return
	end
	if not sign then
		local gui = Instance.new("BillboardGui")
		gui.Name = "OwnerSign"
		gui.Size = UDim2.fromOffset(200, 40)
		gui.StudsOffset = Vector3.new(0, 9, 0) -- above the roof (door centre is ~4 up, the roof ~11)
		gui.MaxDistance = 60
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.3
		label.Parent = gui
		gui.Parent = door
		sign = gui
	end
	((sign :: BillboardGui):FindFirstChild("Label") :: TextLabel).Text = player.DisplayName .. "'s Bahay"
end

local function spawnAtHome(player: Player)
	local plot = HomeService.PlotOf(player)
	local spawn = plot and plot:FindFirstChild("SpawnPoint")
	local character = player.Character
	if spawn and spawn:IsA("BasePart") and character then
		character:PivotTo(spawn.CFrame + Vector3.new(0, 3, 0))
	end
end

function HomeService.OnPlayerAdded(player: Player)
	local free = {}
	for id in plots do
		if not owners[id] then
			table.insert(free, id)
		end
	end
	if #free == 0 then
		warn("[Homes] no free plot for", player.Name)
		return
	end
	local id = free[math.random(1, #free)]
	owners[id] = player
	playerPlot[player] = id
	plots[id]:SetAttribute("OwnerUserId", player.UserId)
	spawnHouse(id)
	player:SetAttribute("HomePlotId", id)
	setSign(plots[id], player)

	-- First spawn is at the plaza; every respawn after that is at home (the banig).
	local spawns = 0
	local function onCharacter()
		spawns += 1
		if spawns > 1 then
			task.defer(spawnAtHome, player)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter()
	end
end

function HomeService.OnPlayerRemoving(player: Player)
	local id = playerPlot[player]
	if id then
		owners[id] = nil
		plots[id]:SetAttribute("OwnerUserId", nil)
		removeHouse(id)
	end
	playerPlot[player] = nil
	cooldowns[player] = nil
end

function HomeService.Init()
	for _, plot in CollectionService:GetTagged("HomePlot") do
		local id = plot:GetAttribute("PlotId")
		if plot:IsA("Model") and type(id) == "number" and plot:IsDescendantOf(workspace) then
			plots[id] = plot
			removeHouse(id) -- a house left in the map by a build preview
		end
	end
	local folder = ServerStorage:FindFirstChild("HomeTemplates")
	if folder then
		for _, t in folder:GetChildren() do
			if t:IsA("Model") then
				table.insert(templates, t)
			end
		end
		table.sort(templates, function(a, b)
			return a.Name < b.Name
		end)
	end
	if #templates == 0 then
		warn("[Homes] no house templates in ServerStorage.HomeTemplates")
	end
	SETUPS = { HomeShower = setupShower, HomeAlkansya = setupAlkansya, HomeBanig = setupBanig }
end

return HomeService
