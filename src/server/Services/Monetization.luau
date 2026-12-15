--!strict
-- Game passes (one-time) + developer products (repeatable).
-- ProcessReceipt only returns PurchaseGranted AFTER the reward is saved.
-- If it returns NotProcessedYet, Roblox retries later, so the player never pays for nothing.
--
-- Paid random items (Tambol/Kotse/Karatula boxes for Robux) follow Roblox policy:
--   * PolicyService is checked per player; ArePaidRandomItemsRestricted players can't buy them
--     (the client hides the buttons via the PaidRandomRestricted attribute, and the server refuses).
--     They still get the boxes for coins, tickets and from the Kalye Pass free track.
--   * Every purchase prompt starts on the server (Remotes.BuyProduct), so the check can't be skipped.
--   * Robux boxes are only sold at the Sari-Sari counter (the box shop), like coin and ticket boxes.
--   * The odds panel shows the exact odds of the next pull, pity included (Boxes.EffectiveOdds).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Boxes = require(Shared.GameData.Boxes)
local Pass = require(Shared.GameData.Pass)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Inventory = require(script.Parent.Inventory)
local KalyePass = require(script.Parent.KalyePass)
local Gacha = require(script.Parent.Gacha)

local Monetization = {}

local vipOwners: { [Player]: boolean } = {}

-- Product key -> box id and count, built from Boxes.Products.
local boxProducts: { [string]: { BoxId: string, Count: number } } = {}
for boxId, box in Boxes.Boxes do
	if box.Products then
		boxProducts[box.Products.One] = { BoxId = boxId, Count = 1 }
		boxProducts[box.Products.Ten] = { BoxId = boxId, Count = 10 }
	end
end

-- Product id -> what it gives. Handlers must not yield; the receipt is saved right after.
local productHandlers: { [number]: (Player) -> () } = {}

function Monetization.HasVIP(player: Player): boolean
	return vipOwners[player] == true
end

------------------------------------------------------------------ VIP perks

local function vipTag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head or head:FindFirstChild("VIPTag") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "VIPTag"
	gui.Size = UDim2.fromOffset(56, 22)
	gui.StudsOffset = Vector3.new(0, 4.4, 0) -- above the WANTED tag (3.2)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 196, 60)
	label.BackgroundTransparency = 0.05
	label.Text = "VIP"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(60, 36, 0)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = label
	label.Parent = gui
	gui.Parent = head
end

-- One free Basura Box per UTC day while VIP.
local function vipDaily(player: Player)
	local data = PlayerData.Get(player)
	if not data or not vipOwners[player] then
		return
	end
	local today = Pass.DayAt(os.time())
	if data.VIPDailyDay ~= today then
		data.VIPDailyDay = today
		PlayerData.AddBox(player, "Basura", 1)
		Inventory.Push(player)
		Remotes.Notify:FireClient(player, "VIP daily gift: a free Basura Box is in your Bag!", "good")
	end
end

local function setVIP(player: Player, owns: boolean)
	vipOwners[player] = owns
	player:SetAttribute("VIP", owns)
	if owns then
		vipTag(player)
		vipDaily(player)
	else
		local head = player.Character and player.Character:FindFirstChild("Head")
		local tag = head and head:FindFirstChild("VIPTag")
		if tag then
			tag:Destroy()
		end
	end
end

-- Studio testing only (DebugCommand "vip").
function Monetization.DebugSetVIP(player: Player, owns: boolean)
	setVIP(player, owns)
end

------------------------------------------------------------------ Policy

local function checkPolicy(player: Player)
	local restricted = true -- if PolicyService fails, assume restricted (safe default)
	for _ = 1, 3 do
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok and type(info) == "table" then
			restricted = info.ArePaidRandomItemsRestricted == true
			break
		end
		task.wait(2)
	end
	if player.Parent then
		player:SetAttribute("PaidRandomRestricted", restricted)
	end
end

function Monetization.PaidRandomRestricted(player: Player): boolean
	return player:GetAttribute("PaidRandomRestricted") ~= false
end

------------------------------------------------------------------ Purchases

local function buy(player: Player, key: unknown): (boolean, string)
	if type(key) ~= "string" then
		return false, "Invalid request."
	end
	if key == "VIP" then
		if Config.GamePasses.VIP == 0 then
			return false, "VIP isn't on sale yet."
		end
		if vipOwners[player] then
			return false, "You're already VIP!"
		end
		MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.VIP)
		return true, ""
	end
	local id = (Config.Products :: any)[key]
	if type(id) ~= "number" then
		return false, "Invalid product."
	end
	if id == 0 then
		return false, "That isn't on sale yet."
	end
	if boxProducts[key] and Monetization.PaidRandomRestricted(player) then
		return false, "Sorry, Robux boxes aren't available in your region. You can still open boxes with coins and tickets."
	end
	if boxProducts[key] and not Gacha.NearVendor(player) then
		return false, "Boxes are sold at the Sari-Sari Store counter."
	end
	if key == "KalyePass" and KalyePass.HasPremium(player) then
		return false, "You already have this season's Kalye Pass."
	end
	MarketplaceService:PromptProductPurchase(player, id)
	return true, ""
end

local function processReceipt(receipt): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or not PlayerData.Get(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- retried next time they join
	end

	local purchaseId = tostring(receipt.PurchaseId)
	if PlayerData.HasReceipt(player, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already given
	end

	local handler = productHandlers[receipt.ProductId]
	if not handler then
		warn("[Monetization] no handler for product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	handler(player)
	PlayerData.AddReceipt(player, purchaseId)

	-- The profile is session-locked, so the grant and the receipt id are saved together.
	if PlayerData.SaveNow(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function grantBoxes(player: Player, boxId: string, count: number)
	PlayerData.AddBox(player, boxId, count)
	Inventory.Push(player)
	local name = Boxes.Boxes[boxId].Name
	Remotes.Notify:FireClient(player, `Salamat! {count} {name}{if count > 1 then "es" else ""} added to your Bag.`, "good")
	Remotes.PurchaseGranted:FireClient(player, boxId, count)
end

-- Studio testing only (DebugCommand "receipt"): runs a fake receipt through the real handler,
-- including the save and the duplicate check. Returns the decision name.
function Monetization.DebugReceipt(player: Player, key: string, purchaseId: string?): string
	local id = (Config.Products :: any)[key]
	if type(id) ~= "number" or id == 0 then
		return "unknown product " .. tostring(key)
	end
	local decision = processReceipt({
		PlayerId = player.UserId,
		ProductId = id,
		PurchaseId = purchaseId or ("debug-" .. game:GetService("HttpService"):GenerateGUID(false)),
	})
	return decision.Name
end

function Monetization.OnPlayerAdded(player: Player)
	task.spawn(checkPolicy, player)
	player.CharacterAdded:Connect(function()
		if vipOwners[player] then
			task.wait(0.5)
			vipTag(player)
		end
	end)
	if Config.GamePasses.VIP == 0 then
		setVIP(player, player:GetAttribute("VIP") == true) -- keeps a debug VIP across respawns in Studio
		return
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Config.GamePasses.VIP)
	end)
	setVIP(player, ok and owns == true)
end

function Monetization.OnPlayerRemoving(player: Player)
	vipOwners[player] = nil
end

function Monetization.Init()
	for key, id in Config.Products do
		if id == 0 then
			continue
		end
		local box = boxProducts[key]
		if box then
			productHandlers[id] = function(player)
				grantBoxes(player, box.BoxId, box.Count)
			end
		elseif key == "KalyePass" then
			productHandlers[id] = KalyePass.GrantPremium
		end
	end
	MarketplaceService.ProcessReceipt = processReceipt
	Remotes.BuyProduct.OnServerInvoke = buy

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Config.GamePasses.VIP and Config.GamePasses.VIP ~= 0 then
			setVIP(player, true)
			Remotes.Notify:FireClient(player, "Welcome to VIP! 1.25x coins and XP are on.", "good")
		end
	end)

	-- VIP daily box rolls over at UTC midnight for players who stay online.
	task.spawn(function()
		while true do
			task.wait(60)
			for player in vipOwners do
				vipDaily(player)
			end
		end
	end)
end

return Monetization
