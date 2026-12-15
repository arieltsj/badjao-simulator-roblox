--!strict
-- Player save data on ProfileStore (session-locked, so an item can never exist on two servers at once).
--
-- In Studio, ProfileStore uses real DataStores when "Enable Studio Access to API Services" is on,
-- and falls back to a temporary in-memory store when it is off.
--
-- Other services read and change data through this module only. After changing data directly,
-- call PlayerData.Sync(player) so the client sees it (values are mirrored as Player attributes).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Parent.Vendor.ProfileStore)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CoinHolders = require(Shared.GameData.CoinHolders)
local Items = require(Shared.GameData.Items)
local Leveling = require(Shared.GameData.Leveling)
local Stats = require(Shared.GameData.Stats)
local Analytics = require(script.Parent.Analytics)

-- One record per owned item (GDD: Trade system plan). Trade-ready from day one.
export type ItemRecord = {
	TemplateId: string,
	Rarity: string,
	Source: string, -- "starter" | "earned" | "paid_box" | "battlepass" | "shard_shop"
	ObtainedAt: number,
	Serial: number?, -- limited Fiesta items only
	Locked: boolean,
}

export type Data = {
	Coins: number, -- carried, can be stolen, capped by the coin holder
	Bank: number, -- home alkansya, safe
	Tickets: number,
	Shards: number,
	Level: number,
	XP: number,
	Hunger: number,
	Hygiene: number,
	Honor: number,
	Mood: string,
	SadFoodStreak: number,
	CoinHolderTier: number,
	Items: { [string]: ItemRecord }, -- key = unique itemId (GUID)
	Equipped: { Drum: string?, Wiper: string?, Sign: string? },
	FoodBag: { [string]: number }, -- foodId -> count
	Pity: { [string]: { SinceEpic: number, SinceLegendary: number } }, -- per box id
	ShardsSpentOn: { [string]: number },
	StarterGranted: boolean,
	RecentReceipts: { string }, -- last purchase ids granted, newest last
	Boxes: { [string]: number }, -- unopened gacha boxes: box id -> count
	Onboarding: number, -- last onboarding step reached (Goals.luau)
	Firsts: { [string]: boolean }, -- one-time milestones for the goal tracker, e.g. Begged, Door
	PlaySeconds: number, -- total time played, for time-to-first-job analytics
	RespectAt: number, -- os.time() of the last Pay Respect (cooldown)
	Pass: PassData, -- Kalye Pass progress for PassSeason (reset when a new season starts)
	Quests: QuestData,
	VIPDailyDay: number, -- UTC day number of the last free VIP Basura Box
	XPBoostUntil: number, -- os.time() until which XP is doubled
	LifetimeCoins: number, -- all coins ever earned from jobs (Hall of Fame; never goes down)
	LifetimeHonor: number, -- all Honor ever gained (Hall of Fame; losses don't subtract)
}

export type PassData = {
	Season: number,
	Points: number,
	Premium: boolean,
	ClaimedFree: { [string]: boolean }, -- tier (as string) -> claimed
	ClaimedPremium: { [string]: boolean },
}

export type QuestState = { Id: string, Progress: number, Done: boolean }
export type QuestData = {
	Day: number,
	Week: number,
	Daily: { QuestState },
	Weekly: { QuestState },
}

local TEMPLATE: Data = {
	Coins = 0,
	Bank = 0,
	Tickets = 0,
	Shards = 0,
	Level = 1,
	XP = 0,
	Hunger = 100,
	Hygiene = 100,
	Honor = 0,
	Mood = "Neutral",
	SadFoodStreak = 0,
	CoinHolderTier = 1,
	Items = {},
	Equipped = {},
	FoodBag = {},
	Pity = {},
	ShardsSpentOn = {},
	StarterGranted = false,
	RecentReceipts = {},
	Boxes = {},
	Onboarding = 0,
	Firsts = {},
	PlaySeconds = 0,
	RespectAt = 0,
	Pass = { Season = 0, Points = 0, Premium = false, ClaimedFree = {}, ClaimedPremium = {} },
	Quests = { Day = 0, Week = 0, Daily = {}, Weekly = {} },
	VIPDailyDay = 0,
	XPBoostUntil = 0,
	LifetimeCoins = 0,
	LifetimeHonor = 0,
}

-- Values mirrored to Player attributes for the client UI.
local MIRRORED = {
	"Coins", "Bank", "Tickets", "Shards", "Level", "XP",
	"Hunger", "Hygiene", "Honor", "Mood", "CoinHolderTier", "XPBoostUntil",
}

local MAX_RECEIPTS = 100

local store = ProfileStore.New("PlayerProfiles_v1", TEMPLATE)
local profiles: { [Player]: any } = {}

local PlayerData = {}

local function keyFor(player: Player): string
	-- Fixed prefix + UserId so Roblox's automatic right-to-be-forgotten deletion can match it.
	return "User_" .. player.UserId
end

function PlayerData.Get(player: Player): Data?
	local profile = profiles[player]
	return profile and profile.Data
end

function PlayerData.CoinCap(player: Player): number
	local data = PlayerData.Get(player)
	local tier = data and CoinHolders.Tiers[data.CoinHolderTier] or CoinHolders.Tiers[1]
	return tier.Cap
end

function PlayerData.Sync(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local d = data :: any
	for _, key in MIRRORED do
		player:SetAttribute(key, d[key])
	end
	-- Hunger/Hygiene drain as decimals; send whole numbers (rounded up, so 0 means truly empty).
	player:SetAttribute("Hunger", math.ceil(data.Hunger))
	player:SetAttribute("Hygiene", math.ceil(data.Hygiene))
	player:SetAttribute("CoinCap", PlayerData.CoinCap(player))
	player:SetAttribute("XPToNext", Leveling.XPToNext(data.Level))

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats :: any).Level.Value = data.Level;
		(stats :: any).Coins.Value = data.Coins
	end
end

-- Adds carried coins up to the holder cap. Returns the overflow that did not fit
-- (callers drop it on the ground as pickups, per the GDD).
function PlayerData.AddCoins(player: Player, amount: number): number
	local data = PlayerData.Get(player)
	if not data then
		return amount
	end
	local space = math.max(0, PlayerData.CoinCap(player) - data.Coins)
	local added = math.min(space, amount)
	data.Coins += added
	PlayerData.Sync(player)
	return amount - added
end

-- Spends from carried coins. Returns false (and spends nothing) if there aren't enough.
-- sku names the purchase for analytics ("Food_Pandesal", "Box_Kalye").
function PlayerData.SpendCoins(player: Player, amount: number, sku: string): boolean
	local data = PlayerData.Get(player)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	PlayerData.Sync(player)
	Analytics.CoinSink(player, amount, data.Coins + data.Bank, sku)
	return true
end

-- Adds XP (VIP bonus and 2x XP boost applied) and handles level-ups (+1 Gacha Ticket per level).
-- Returns the number of levels gained.
function PlayerData.AddXP(player: Player, amount: number): number
	local data = PlayerData.Get(player)
	if not data or data.Level >= Leveling.MaxLevel then
		return 0
	end
	if player:GetAttribute("VIP") then
		amount = math.floor(amount * Config.VIP.XPMultiplier + 0.5)
	end
	if data.XPBoostUntil > os.time() then
		amount *= 2
	end
	data.XP += amount
	local gained = 0
	while data.Level < Leveling.MaxLevel and data.XP >= Leveling.XPToNext(data.Level) do
		data.XP -= Leveling.XPToNext(data.Level)
		data.Level += 1
		data.Tickets += 1
		gained += 1
	end
	if data.Level >= Leveling.MaxLevel then
		data.XP = 0
	end
	PlayerData.Sync(player)
	if gained > 0 then
		local unlocked = {}
		for feature, level in Leveling.Unlocks do
			if level > data.Level - gained and level <= data.Level then
				table.insert(unlocked, feature)
			end
		end
		local text = `Level up! You're now Lv {data.Level} (+{gained} Gacha Ticket)`
		if #unlocked > 0 then
			text ..= ". Unlocked: " .. table.concat(unlocked, ", ")
		end
		Remotes.Notify:FireClient(player, text, "good")
	end
	return gained
end

function PlayerData.AddHonor(player: Player, delta: number)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	data.Honor = math.clamp(data.Honor + delta, Stats.Honor.Min, Stats.Honor.Max)
	if delta > 0 then
		data.LifetimeHonor += delta
	end
	PlayerData.Sync(player)
end

function PlayerData.AddBox(player: Player, boxId: string, count: number?)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	data.Boxes[boxId] = (data.Boxes[boxId] or 0) + (count or 1)
	PlayerData.Sync(player)
end

-- Creates a new owned item record and returns its unique itemId.
function PlayerData.AddItem(player: Player, templateId: string, source: string): string?
	local data = PlayerData.Get(player)
	local template = Items.ById[templateId]
	if not data or not template then
		return nil
	end
	local itemId = HttpService:GenerateGUID(false)
	data.Items[itemId] = {
		TemplateId = templateId,
		Rarity = template.Rarity,
		Source = source,
		ObtainedAt = os.time(),
		Locked = false,
	}
	return itemId
end

function PlayerData.OwnsTemplate(player: Player, templateId: string): boolean
	local data = PlayerData.Get(player)
	if not data then
		return false
	end
	for _, record in data.Items do
		if record.TemplateId == templateId then
			return true
		end
	end
	return false
end

function PlayerData.HasReceipt(player: Player, purchaseId: string): boolean
	local data = PlayerData.Get(player)
	return data ~= nil and table.find(data.RecentReceipts, purchaseId) ~= nil
end

function PlayerData.AddReceipt(player: Player, purchaseId: string)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	table.insert(data.RecentReceipts, purchaseId)
	while #data.RecentReceipts > MAX_RECEIPTS do
		table.remove(data.RecentReceipts, 1)
	end
end

-- Waits until the profile's latest changes are written to the DataStore (used by purchases).
function PlayerData.SaveNow(player: Player): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return false
	end
	profile:Save()
	local saved = false
	local conn = profile.OnAfterSave:Connect(function()
		saved = true
	end)
	local deadline = os.clock() + 15
	while not saved and profile:IsActive() and os.clock() < deadline do
		task.wait()
	end
	conn:Disconnect()
	return saved
end

local function grantStarterKit(player: Player, data: Data)
	if data.StarterGranted then
		return
	end
	for _, templateId in Items.StarterItems do
		local itemId = PlayerData.AddItem(player, templateId, "starter")
		local template = Items.ById[templateId]
		if itemId and template then
			(data.Equipped :: any)[template.Type] = itemId
		end
	end
	data.StarterGranted = true
end

function PlayerData.Load(player: Player): boolean
	local profile = store:StartSessionAsync(keyFor(player), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		if player.Parent == Players then
			player:Kick("Couldn't load your data. Please rejoin.")
		end
		return false
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your data was opened on another server. Please rejoin.")
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return false
	end

	profiles[player] = profile
	grantStarterKit(player, profile.Data)

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Parent = stats
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = stats
	stats.Parent = player

	PlayerData.Sync(player)
	return true
end

function PlayerData.Release(player: Player)
	local profile = profiles[player]
	if profile then
		profile:EndSession()
	end
	profiles[player] = nil
end

return PlayerData
