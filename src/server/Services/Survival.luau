--!strict
-- Survival stats (GDD: Player stats): Hunger and Hygiene drain, food buying and eating, Mood from food,
-- the Gutom knockout at 0 Hunger, the public poso, and the flies effect at low Hygiene.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Foods = require(Shared.GameData.Foods)
local Shops = require(Shared.GameData.Shops)
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Analytics = require(script.Parent.Analytics)
local KalyePass = require(script.Parent.KalyePass)

local Survival = {}

local TICK = 1
local HUNGER_PER_SEC = Stats.Hunger.Max / Stats.Hunger.SecondsToEmpty
local HYGIENE_PER_SEC = Stats.Hygiene.Max / Stats.Hygiene.SecondsToEmpty
local POSO_COOLDOWN = 10

type KnockoutState = { Token: number, Upright: CFrame? }
local knocked: { [Player]: KnockoutState } = {}
local knockoutTimes: { [Player]: { number } } = {} -- for the Gutom streak
local posoCooldown: { [Player]: number } = {}

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function pushFoodBag(player: Player)
	local data = PlayerData.Get(player)
	if data then
		Remotes.FoodBagChanged:FireClient(player, data.FoodBag)
	end
end

function Survival.IsKnockedOut(player: Player): boolean
	return knocked[player] ~= nil
end

------------------------------------------------------------------ Knockout

local function setGutomIcon(player: Player, on: boolean)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local existing = head:FindFirstChild("GutomIcon")
	if not on then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "GutomIcon"
	gui.Size = UDim2.fromOffset(120, 40)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "STARVING!"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 200, 60)
	label.TextStrokeTransparency = 0
	label.Parent = gui
	gui.Parent = head
end

-- Ends a knockout. hunger = Hunger to wake up with (revives pass the food's value).
function Survival.Wake(player: Player, hunger: number?)
	local state = knocked[player]
	if not state then
		return
	end
	knocked[player] = nil
	local data = PlayerData.Get(player)
	if data then
		data.Hunger = math.clamp(hunger or Stats.Hunger.WakeUpHunger, 0, Stats.Hunger.Max)
		PlayerData.Sync(player)
	end
	local root = rootOf(player)
	if root and not player:GetAttribute("Busy") then -- a shower/sleep in progress unfreezes them itself
		if state.Upright then
			root.CFrame = state.Upright
		end
		root.Anchored = false
	end
	setGutomIcon(player, false)
	local prompt = root and root:FindFirstChild("RevivePrompt")
	if prompt then
		prompt:Destroy()
	end
	player:SetAttribute("KnockedOut", nil)
	player:SetAttribute("KnockoutEndsAt", nil)
end

local function knockoutDuration(player: Player): number
	local now = os.clock()
	local streak = Stats.Hunger.GutomStreak
	local times = knockoutTimes[player] or {}
	local recent = {}
	for _, t in times do
		if now - t < streak.WindowSeconds then
			table.insert(recent, t)
		end
	end
	table.insert(recent, now)
	knockoutTimes[player] = recent
	local inStreak = #recent >= streak.Count
	player:SetAttribute("GutomStreak", inStreak or nil) -- Phase 2: revives give no Honor during a streak
	return if inStreak then streak.KnockoutSeconds else Stats.Hunger.KnockoutSeconds
end

------------------------------------------------------------------ Revive

local reviveHonorAt: { [string]: number } = {} -- "helperId:faintedId" -> os.clock() of the last Honor reward

-- The cheapest food in the bag (scavenged-only food counts as free), or nil if the bag is empty.
local function cheapestFood(bag: { [string]: number }): Foods.Food?
	local best: Foods.Food? = nil
	for foodId, count in bag do
		local food = Foods.ById[foodId]
		if food and count > 0 and (not best or (food.Price or 0) < (best.Price or 0)) then
			best = food
		end
	end
	return best
end

-- helper feeds fainted from their own bag. Returns (ok, message for the helper).
function Survival.Revive(helper: Player, fainted: Player, allowSelf: boolean?): (boolean, string)
	if not knocked[fainted] then
		return false, "They're already awake."
	end
	if helper == fainted and not allowSelf then
		return false, "You can't feed yourself while fainted."
	end
	if knocked[helper] and helper ~= fainted then
		return false, "You're knocked out."
	end
	local helperData = PlayerData.Get(helper)
	if not helperData then
		return false, "Data not loaded."
	end
	local a, b = rootOf(helper), rootOf(fainted)
	if helper ~= fainted and (not a or not b or (a.Position - b.Position).Magnitude > Stats.Revive.MaxDistance + 2) then
		return false, "Walk closer."
	end
	local food = cheapestFood(helperData.FoodBag)
	if not food then
		return false, "You need food in your bag to revive someone. Buy some at a stall!"
	end
	local count = helperData.FoodBag[food.Id]
	helperData.FoodBag[food.Id] = if count > 1 then count - 1 else nil
	pushFoodBag(helper)

	Survival.Wake(fainted, math.max(Stats.Hunger.WakeUpHunger, food.Hunger))
	notify(fainted, `{helper.DisplayName} fed you {food.Name}. Salamat!`, "good")

	PlayerData.AddXP(helper, Stats.Revive.XP)
	local key = `{helper.UserId}:{fainted.UserId}`
	local now = os.clock()
	for k, t in reviveHonorAt do -- keyed by UserId, so leaving and rejoining doesn't reset it
		if now - t >= Stats.Revive.PairHonorCooldown then
			reviveHonorAt[k] = nil
		end
	end
	local message = `You fed {fainted.DisplayName} {food.Name}. +{Stats.Revive.XP} XP`
	if fainted:GetAttribute("GutomStreak") then
		message ..= " (no Honor: they keep fainting)"
	elseif reviveHonorAt[key] and now - reviveHonorAt[key] < Stats.Revive.PairHonorCooldown then
		message ..= " (no Honor: you revived them recently)"
	else
		reviveHonorAt[key] = now
		PlayerData.AddHonor(helper, Stats.Honor.Changes.Revive)
		if helper ~= fainted then
			KalyePass.Track(helper, "Revive") -- same anti-farm rules as the Honor
		end
		message ..= `, +{Stats.Honor.Changes.Revive} Honor`
	end
	Analytics.Custom(helper, "Revived", 1, Analytics.Fields("Food - " .. food.Id))
	return true, message
end

-- The "Feed" prompt lives on the fainted player's root part. The fainted player's own client hides it.
local function setRevivePrompt(player: Player, on: boolean)
	local root = rootOf(player)
	local existing = root and root:FindFirstChild("RevivePrompt")
	if not on then
		if existing then
			existing:Destroy()
		end
		return
	end
	if not root or existing then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RevivePrompt"
	prompt.ActionText = "Feed (Revive)"
	prompt.ObjectText = player.DisplayName .. " fainted"
	prompt.HoldDuration = Stats.Revive.HoldSeconds
	prompt.MaxActivationDistance = Stats.Revive.MaxDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Owner", player.UserId)
	prompt.Parent = root
	prompt.Triggered:Connect(function(helper)
		local ok, message = Survival.Revive(helper, player)
		notify(helper, message, if ok then "good" else nil)
	end)
end

function Survival.Knockout(player: Player, seconds: number?)
	if knocked[player] then
		return
	end
	local duration = seconds or knockoutDuration(player)
	local state: KnockoutState = { Token = math.random(1, 2 ^ 30) }
	knocked[player] = state

	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false -- fainting ends begging
	end
	local root = rootOf(player)
	if root then
		-- Freeze and lay the character down. Anchoring works with any movement controller.
		state.Upright = root.CFrame
		root.Anchored = true
		root.CFrame = root.CFrame * CFrame.new(0, -2, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	end
	setGutomIcon(player, true)
	setRevivePrompt(player, true)
	player:SetAttribute("KnockedOut", true)
	player:SetAttribute("KnockoutEndsAt", workspace:GetServerTimeNow() + duration)
	notify(player, "Starving! You fainted from hunger.", "bad")
	local data = PlayerData.Get(player)
	Analytics.Custom(player, "Fainted", 1, Analytics.Fields("Level - " .. (if data then data.Level else 0)))

	task.delay(duration, function()
		if knocked[player] == state then
			Survival.Wake(player)
		end
	end)
end

------------------------------------------------------------------ Food

local function bagSlots(player: Player): number
	return if player:GetAttribute("VIP") then Config.VIP.FoodBagSlots else Foods.FoodBagSlots
end

local function bagHasRoom(player: Player, bag: { [string]: number }, foodId: string): boolean
	local count = bag[foodId]
	if count then
		return count < Foods.StackSize
	end
	local stacks = 0
	for _ in bag do
		stacks += 1
	end
	return stacks < bagSlots(player)
end

-- Adds food to the bag (also used by scavenging later). Returns false if the bag is full.
function Survival.GiveFood(player: Player, foodId: string, count: number?): boolean
	local data = PlayerData.Get(player)
	if not data or not Foods.ById[foodId] then
		return false
	end
	for _ = 1, count or 1 do
		if not bagHasRoom(player, data.FoodBag, foodId) then
			pushFoodBag(player)
			return false
		end
		data.FoodBag[foodId] = (data.FoodBag[foodId] or 0) + 1
	end
	pushFoodBag(player)
	return true
end

local function nearShopCounter(player: Player, shopId: string): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		if counter:GetAttribute("ShopId") == shopId and counter:IsA("BasePart") then
			if (counter.Position - root.Position).Magnitude <= Shops.InteractDistance then
				return true
			end
		end
	end
	return false
end

function Survival.BuyFood(player: Player, shopId: unknown, foodId: unknown): (boolean, string)
	if type(shopId) ~= "string" or type(foodId) ~= "string" then
		return false, "Invalid request."
	end
	local shop = Shops.Shops[shopId]
	local food = Foods.ById[foodId]
	local data = PlayerData.Get(player)
	if not shop or not food or not food.Price or not data or not table.find(shop.Foods, foodId) then
		return false, "That isn't sold here."
	end
	if knocked[player] then
		return false, "You're knocked out."
	end
	if not nearShopCounter(player, shopId) then
		return false, "Walk closer to the counter."
	end
	if not bagHasRoom(player, data.FoodBag, foodId) then
		return false, "Your food bag is full."
	end
	if not PlayerData.SpendCoins(player, food.Price, "Food_" .. foodId) then
		return false, "Not enough coins."
	end
	data.FoodBag[foodId] = (data.FoodBag[foodId] or 0) + 1
	pushFoodBag(player)
	return true, "Bought " .. food.Name .. "."
end

local function applyMood(data: PlayerData.Data, mood: string)
	if mood == "Sad" then
		data.SadFoodStreak += 1
		if data.SadFoodStreak >= Stats.Mood.SadFoodsInARow then
			data.Mood = "Sad"
		end
	elseif mood == "Happy" then
		data.SadFoodStreak = 0
		data.Mood = "Happy"
	else
		data.SadFoodStreak = 0 -- breaks the Sad streak; current mood stays
	end
end

function Survival.Eat(player: Player, foodId: unknown): (boolean, string)
	if type(foodId) ~= "string" then
		return false, "Invalid request."
	end
	local data = PlayerData.Get(player)
	local food = Foods.ById[foodId]
	if not data or not food then
		return false, "Unknown food."
	end
	if knocked[player] then
		return false, "You're knocked out."
	end
	local count = data.FoodBag[foodId]
	if not count or count <= 0 then
		return false, "You don't have any."
	end
	data.FoodBag[foodId] = if count > 1 then count - 1 else nil
	data.Hunger = math.min(Stats.Hunger.Max, data.Hunger + food.Hunger)
	local moodBefore = data.Mood
	applyMood(data, food.Mood)
	PlayerData.Sync(player)
	pushFoodBag(player)
	if data.Mood == "Sad" and moodBefore ~= "Sad" then
		notify(player, `Too much sad food... you feel {Stats.Titles.Sad}. No drumming until you cheer up.`, "bad")
	end
	KalyePass.Track(player, "Eat")
	return true, "Ate " .. food.Name .. " (+" .. food.Hunger .. " hunger)."
end

------------------------------------------------------------------ Hygiene

function Survival.ChangeHygiene(player: Player, delta: number)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	data.Hygiene = math.clamp(data.Hygiene + delta, 0, Stats.Hygiene.Max)
	PlayerData.Sync(player)
end

local function updateFlies(player: Player, hygiene: number)
	local root = rootOf(player)
	if not root then
		return
	end
	local flies = root:FindFirstChild("Flies")
	local band = Stats.Hygiene.PayoutBands[1]
	local want = hygiene < Stats.Hygiene.PayoutBands[2].Min and band.Flies == true
	if want and not flies then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "Flies"
		emitter.Color = ColorSequence.new(Color3.fromRGB(20, 20, 20))
		emitter.Size = NumberSequence.new(0.15)
		emitter.Rate = 6
		emitter.Lifetime = NumberRange.new(1, 2)
		emitter.Speed = NumberRange.new(1, 3)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.LightEmission = 0
		emitter.Parent = root
	elseif not want and flies then
		flies:Destroy()
	end
end

local function setupPoso(poso: Instance)
	if not poso:IsA("BasePart") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Wash up"
	prompt.ObjectText = (poso:GetAttribute("DisplayName") :: string?) or "Poso"
	prompt.HoldDuration = 1.5
	prompt.MaxActivationDistance = 10
	prompt.Parent = poso
	prompt.Triggered:Connect(function(player)
		local data = PlayerData.Get(player)
		if not data or knocked[player] then
			return
		end
		local now = os.clock()
		if (posoCooldown[player] or 0) > now then
			notify(player, "Wait a moment before using the poso again.")
			return
		end
		posoCooldown[player] = now + POSO_COOLDOWN
		local max = (poso:GetAttribute("MaxHygiene") :: number?) or Stats.Hygiene.PosoMax
		if data.Hygiene >= max then
			notify(player, "The poso can't get you any cleaner. Shower at home!")
			return
		end
		data.Hygiene = max
		PlayerData.Sync(player)
		notify(player, "Refreshing! Hygiene is now " .. max .. ".", "good")
	end)
end

local function setupShopCounter(counter: Instance)
	local shopId = counter:GetAttribute("ShopId")
	local shop = type(shopId) == "string" and Shops.Shops[shopId]
	if not shop or not counter:IsA("BasePart") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buy food"
	prompt.ObjectText = shop.Name
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	prompt.Triggered:Connect(function(player)
		if not knocked[player] then
			Remotes.OpenShop:FireClient(player, shopId)
		end
	end)
end

------------------------------------------------------------------ Lifecycle

local function tick(dt: number)
	for _, player in Players:GetPlayers() do
		local data = PlayerData.Get(player)
		if not data then
			continue
		end
		if not knocked[player] then
			local mult = if player:GetAttribute("ActiveJob") then Stats.Hunger.ActiveJobMultiplier else 1
			if player:GetAttribute("Sprinting") then
				mult *= Stats.Sprint.HungerMultiplier
			end
			data.Hunger = math.max(0, data.Hunger - HUNGER_PER_SEC * mult * dt)
		end
		data.Hygiene = math.max(0, data.Hygiene - HYGIENE_PER_SEC * dt)
		PlayerData.Sync(player)
		updateFlies(player, data.Hygiene)
		if data.Hunger <= 0 and not knocked[player] and player.Character then
			Survival.Knockout(player)
		end
	end
end

function Survival.OnPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function()
		-- Respawning clears a knockout (Hunger is set as if they woke up normally).
		if knocked[player] then
			knocked[player].Upright = nil
			Survival.Wake(player)
		end
	end)
	pushFoodBag(player)
end

function Survival.OnPlayerRemoving(player: Player)
	knocked[player] = nil
	knockoutTimes[player] = nil
	posoCooldown[player] = nil
end

function Survival.Init()
	Remotes.BuyFood.OnServerInvoke = Survival.BuyFood
	Remotes.EatFood.OnServerInvoke = Survival.Eat
	Remotes.GetFoodBag.OnServerInvoke = function(player)
		local data = PlayerData.Get(player)
		return if data then data.FoodBag else {}
	end

	for _, poso in CollectionService:GetTagged("Poso") do
		setupPoso(poso)
	end
	CollectionService:GetInstanceAddedSignal("Poso"):Connect(setupPoso)
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		setupShopCounter(counter)
	end
	CollectionService:GetInstanceAddedSignal("ShopCounter"):Connect(setupShopCounter)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(TICK)
			local now = os.clock()
			tick(now - last)
			last = now
		end
	end)
end

return Survival
