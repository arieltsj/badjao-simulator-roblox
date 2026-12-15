--!strict
-- Begging (Limos), GDD: Jobs. Anywhere inside a BeggingZone (the Plaza), press Beg to sit down where
-- you stand, holding your sign. Fully AFK. Players can sit right next to each other.
--
-- A strolling NPC that comes within NoticeRadius rolls once per RepassSeconds per beggar. If it
-- decides to give, it walks up to the beggar, drops the coins, may also give to other beggars close
-- by (each rolls on its own), then goes back to its errand.
--
-- Drop chance = base x sign rarity multiplier x Sadjao sympathy bonus.
-- Coins      = random(min..max) x Hygiene payout band x Premium NPC multiplier.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local RarityGlow = require(ReplicatedStorage.Shared.RarityGlow)
local Items = require(Shared.GameData.Items)
local Jobs = require(Shared.GameData.Jobs)
local Stats = require(Shared.GameData.Stats)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Coins = require(script.Parent.Coins)
local NPCs = require(script.Parent.NPCs)
local Goals = require(script.Parent.Goals)

local Begging = {}

local cfg = Jobs.Begging
type Beggar = { Seat: Seat, Sign: BasePart?, Position: Vector3, Track: AnimationTrack? }
local beggars: { [Player]: Beggar } = {}
local allowedSit: { [Player]: Seat } = {} -- set by the Beg request, checked when the seat's occupant changes
local lastRoll: { [Model]: { [Player]: number } } = {}
local seatFolder: Folder

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function inZone(position: Vector3): boolean
	for _, zone in CollectionService:GetTagged("BeggingZone") do
		if zone:IsA("BasePart") then
			local p = zone.CFrame:PointToObjectSpace(position)
			local half = zone.Size / 2
			if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

local function equippedSign(player: Player): (string?, Items.ItemTemplate?)
	local data = PlayerData.Get(player)
	local itemId = data and data.Equipped.Sign
	local record = itemId and data and data.Items[itemId]
	local template = record and Items.ById[record.TemplateId]
	return itemId, template
end

local function propPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	return p
end

-- How far a box part reaches along a direction from its centre.
local function reach(part: BasePart, direction: Vector3): number
	local cf, half = part.CFrame, part.Size / 2
	return math.abs(cf.RightVector:Dot(direction)) * half.X
		+ math.abs(cf.UpVector:Dot(direction)) * half.Y
		+ math.abs(cf.LookVector:Dot(direction)) * half.Z
end

-- The sign, held up in both hands. Built after the sit pose has settled, from where this avatar's hands
-- really are: the board sits just in front of both hands (nothing pokes through the writing), about
-- as wide as the gap between them so each hand grips a side edge, and is welded to the right hand.
local function attachSign(player: Player, template: Items.ItemTemplate): BasePart?
	local character = player.Character
	local root = rootOf(player)
	local left = character and character:FindFirstChild("LeftHand")
	local right = character and character:FindFirstChild("RightHand")
	if not (character and root and left and right and left:IsA("BasePart") and right:IsA("BasePart")) then
		return nil
	end
	local facing = CFrame.lookAt(Vector3.zero, root.CFrame.LookVector) * CFrame.Angles(math.rad(cfg.SignTilt), 0, 0)
	local normal = facing.LookVector -- the board's front face (-Z) points this way
	local mid = (left.Position + right.Position) / 2
	local front = math.max(
		(left.Position - mid):Dot(normal) + reach(left, normal),
		(right.Position - mid):Dot(normal) + reach(right, normal)
	)
	local center = mid + normal * (front + 0.04)
	local spacing = math.abs((right.Position - left.Position):Dot(root.CFrame.RightVector))
	local width = math.clamp(spacing, cfg.SignMinWidth, cfg.SignMaxWidth) -- hand centres on the side edges
	local height = width * 0.62
	local rarity = Items.Rarities[template.Rarity]
	local sign = propPart(
		"BeggingSign",
		Vector3.new(width, height, 0.06),
		if template.Rarity == "Common" then Color3.fromRGB(190, 150, 100) else rarity.Color,
		Enum.Material.Cardboard
	)
	-- Facing out from the beggar, top tipped back so people standing nearby can read it.
	sign.CFrame = CFrame.new(center) * facing.Rotation
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 150
	gui.LightInfluence = 0.5
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.9, 0.84)
	label.Position = UDim2.fromScale(0.05, 0.08)
	label.BackgroundTransparency = 1
	label.Text = "PA-LIMOS PO"
	label.TextScaled = true
	label.TextWrapped = true
	label.Font = Enum.Font.PermanentMarker
	label.TextColor3 = Color3.fromRGB(25, 25, 25)
	label.Parent = gui
	gui.Parent = sign
	-- A thin frame behind the board: it turns Neon at Epic and above (RarityGlow).
	local frame = propPart("Frame", Vector3.new(width + 0.08, height + 0.08, 0.04), Color3.fromRGB(120, 90, 60), Enum.Material.Wood)
	frame.CFrame = sign.CFrame * CFrame.new(0, 0, 0.05)
	frame.Parent = sign
	for _, p in { sign, frame } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = right
		weld.Part1 = p
		weld.Parent = p
	end
	RarityGlow.Apply(sign, template.Rarity, frame)
	sign.Parent = character
	return sign
end

-- A paper cup on the ground in front of the beggar, for the coins.
local function placeCup(seat: Seat, ground: Vector3, root: BasePart)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local forward = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local at = ground + forward * cfg.CupDistance
	local cup = propPart("BegCup", Vector3.new(0.5, 0.42, 0.42), Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic)
	cup.Shape = Enum.PartType.Cylinder -- axis X, stood upright below
	cup.Anchored = true
	cup.CFrame = CFrame.new(at + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local band = propPart("Band", Vector3.new(0.16, 0.44, 0.44), Color3.fromRGB(200, 50, 45), Enum.Material.SmoothPlastic)
	band.Shape = Enum.PartType.Cylinder
	band.Anchored = true
	band.CFrame = cup.CFrame * CFrame.new(0.05, 0, 0)
	band.Parent = cup
	cup.Parent = seat -- destroyed with the seat
end

local sitAnimation = Instance.new("Animation")
sitAnimation.AnimationId = cfg.SitAnimationId

-- Plays the cross-legged floor sit, lifts the seat so the hips rest on the ground instead of sinking
-- into it (how far depends on the avatar's scale), then calls onSettled once the pose is in place.
local function playSitPose(character: Model, humanoid: Humanoid, seat: Seat, ground: Vector3, onSettled: () -> ()): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local track = animator:LoadAnimation(sitAnimation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track:Play(0.25)
	task.spawn(function()
		local waited = 0
		while track.Length == 0 and waited < 5 do
			waited += task.wait(0.05)
		end
		task.wait(0.5) -- let the pose settle before measuring it
		if not seat.Parent or not track.IsPlaying then
			return
		end
		local lowest = math.huge
		for _, name in { "LowerTorso", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				lowest = math.min(lowest, part.Position.Y)
			end
		end
		if lowest < math.huge then
			seat.CFrame += Vector3.new(0, ground.Y + cfg.SitHipClearance - lowest, 0) -- the character moves with it
		end
		onSettled()
	end)
	return track
end

local function stopBegging(player: Player)
	local b = beggars[player]
	if not b then
		return
	end
	beggars[player] = nil
	if b.Sign then
		b.Sign:Destroy()
	end
	if b.Track then
		b.Track:Stop(0.2)
		b.Track:Destroy()
	end
	b.Seat:Destroy()
	player:SetAttribute("Begging", nil)
end

local function startBegging(player: Player)
	local data = PlayerData.Get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = rootOf(player)
	if not data or not humanoid or not root or beggars[player] or allowedSit[player] then
		return
	end
	if player:GetAttribute("KnockedOut") or player:GetAttribute("Busy") or humanoid.Sit or humanoid.Health <= 0 then
		return
	end
	if not inZone(root.Position) then
		notify(player, "You can only beg in the Plaza.", "bad")
		return
	end
	local _, sign = equippedSign(player)
	if not sign then
		notify(player, "You need a sign to beg. Equip one from your Bag.", "bad")
		return
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character, seatFolder }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
	if not hit then
		notify(player, "Stand on the ground to beg.", "bad")
		return
	end
	local ground = hit.Position
	for other, b in beggars do
		if other ~= player and ((b.Position - ground) * Vector3.new(1, 0, 1)).Magnitude < cfg.MinSpacing then
			notify(player, "Too close to another beggar. Scoot over a little.")
			return
		end
	end

	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	local seatPos = ground + Vector3.new(0, 0.45, 0)
	local seat = Instance.new("Seat")
	seat.Name = player.Name .. "_BegSeat"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.CanTouch = false -- only the Beg request seats players
	seat.CanQuery = false
	seat.Anchored = true
	seat.CFrame = CFrame.lookAt(seatPos, seatPos + look.Unit)
	seat.Parent = seatFolder

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		if not occupant then
			if beggars[player] and beggars[player].Seat == seat then
				stopBegging(player)
			elseif seat.Parent then
				seat:Destroy()
			end
			return
		end
		local who = Players:GetPlayerFromCharacter(occupant.Parent)
		if who ~= player or allowedSit[player] ~= seat then
			occupant.Sit = false
			return
		end
		allowedSit[player] = nil
		local beggar: Beggar = { Seat = seat, Sign = nil, Position = ground, Track = nil }
		beggars[player] = beggar
		beggar.Track = playSitPose(occupant.Parent :: Model, occupant, seat, ground, function()
			if beggars[player] ~= beggar then
				return
			end
			local _, currentSign = equippedSign(player)
			beggar.Sign = currentSign and attachSign(player, currentSign)
			local root = rootOf(player)
			if root then
				placeCup(seat, ground, root)
			end
		end)
		player:SetAttribute("Begging", true)
		Goals.Mark(player, "Begged")
		notify(player, "Begging... press Jump to stand up.")
	end)

	allowedSit[player] = seat
	seat:Sit(humanoid)
	task.delay(1, function()
		if allowedSit[player] == seat then -- the sit never happened
			allowedSit[player] = nil
			seat:Destroy()
		end
	end)
end

local function dropChance(player: Player): number
	local chance = cfg.DropChancePerPass
	local _, sign = equippedSign(player)
	if sign then
		chance *= Items.Rarities[sign.Rarity].Multiplier
	end
	if player:GetAttribute("Mood") == "Sad" then
		chance *= 1 + Stats.Mood.Sadjao.SympathyBonus
	end
	return math.min(chance, 0.9)
end

local function payout(player: Player, premium: boolean): number
	local data = PlayerData.Get(player)
	local base = math.random(cfg.CoinsMin, cfg.CoinsMax)
	local amount = base * Stats.HygienePayout(data and data.Hygiene or 100)
	if premium then
		amount *= Jobs.NPC.PremiumPayoutMultiplier
	end
	return math.max(1, math.floor(amount + 0.5))
end

-- One roll per NPC per beggar per RepassSeconds.
local function roll(npc: NPCs.NPC, player: Player, now: number): boolean
	local rolls = lastRoll[npc.Model]
	if not rolls then
		rolls = {}
		lastRoll[npc.Model] = rolls
	end
	local r = rolls :: { [Player]: number }
	if now - (r[player] or 0) < cfg.RepassSeconds then
		return false
	end
	r[player] = now
	return math.random() < dropChance(player)
end

local function give(npc: NPCs.NPC, player: Player)
	local paid = Coins.Pay(player, payout(player, npc.Premium), "Begging")
	Remotes.CoinPopup:FireClient(player, npc.Root.Position + Vector3.new(0, 1.5, 0), paid, npc.Premium)
	PlayerData.AddXP(player, cfg.XPPerDrop)
	Goals.Mark(player, "BegCoins")
end

-- The NPC walks up to the beggar, gives, then checks the beggars sitting close by.
local function approach(npc: NPCs.NPC, first: Player)
	NPCs.Claim(npc, "Begging")
	local queue = { first }
	local visited: { [Player]: boolean } = {}
	while #queue > 0 do
		local player = table.remove(queue, 1) :: Player
		visited[player] = true
		local b = beggars[player]
		if not b then
			continue
		end
		local away = (npc.Root.Position - b.Position) * Vector3.new(1, 0, 1)
		local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
		if NPCs.WalkTo(npc, b.Position + dir * 3) and beggars[player] then
			NPCs.Face(npc, b.Position)
			task.wait(0.5)
			if beggars[player] then
				give(npc, player)
			end
			task.wait(0.8)
		end
		local now = os.clock()
		for other, ob in beggars do
			if not visited[other] and ((ob.Position - b.Position) * Vector3.new(1, 0, 1)).Magnitude <= cfg.GroupRadius then
				visited[other] = true
				if roll(npc, other, now) then
					table.insert(queue, other)
				end
			end
		end
	end
	NPCs.Release(npc)
end

local function tick()
	if next(beggars) == nil then
		return
	end
	local now = os.clock()
	for _, npc in NPCs.GetAll() do
		if not npc.Walking or npc.Owner then
			continue
		end
		for player, b in beggars do
			if ((npc.Root.Position - b.Position) * Vector3.new(1, 0, 1)).Magnitude > cfg.NoticeRadius then
				continue
			end
			if roll(npc, player, now) then
				task.spawn(approach, npc, player)
				break
			end
		end
	end
end

function Begging.OnPlayerRemoving(player: Player)
	stopBegging(player)
	allowedSit[player] = nil
	for _, rolls in lastRoll do
		rolls[player] = nil
	end
end

function Begging.Init()
	seatFolder = Instance.new("Folder")
	seatFolder.Name = "BegSeats"
	seatFolder.Parent = workspace

	Remotes.Beg.OnServerEvent:Connect(function(player, start)
		if start == true then
			startBegging(player)
		elseif start == false then
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid and beggars[player] then
				humanoid.Sit = false
			end
		end
	end)

	-- InBegZone attribute drives the client's Beg button.
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				local inside = root ~= nil and inZone(root.Position)
				if player:GetAttribute("InBegZone") ~= inside then
					player:SetAttribute("InBegZone", inside)
				end
			end
			tick()
		end
	end)
end

return Begging
