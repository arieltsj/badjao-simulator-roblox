--!strict
-- The "bad" side of Honor: pickpocketing roaming NPCs, stealing coins from a fainted player, and spitting.
-- Coins taken always go to the thief and are never dropped on the ground (user ruling).
-- Pickpocketing and stealing unlock at Leveling.Unlocks.Pickpocket. Prompts are tagged "CrimePrompt";
-- the client hides them below that level, and hides the steal prompt on your own body.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage.Shared
local Jobs = require(Shared.GameData.Jobs)
local Stats = require(Shared.GameData.Stats)
local Leveling = require(Shared.GameData.Leveling)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Coins = require(script.Parent.Coins)
local NPCs = require(script.Parent.NPCs)
local Survival = require(script.Parent.Survival)
local Analytics = require(script.Parent.Analytics)

local Crime = {}

local cfg = Jobs.Crime
local HONOR = Stats.Honor.Changes
local FLAT = Vector3.new(1, 0, 1)

local pickCooldown: { [Player]: number } = {}
local spitCooldown: { [Player]: number } = {}
local stolenThisFaint: { [Player]: boolean } = {} -- one steal per fainting
local spitHonorAt: { [Model]: number } = {}

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function unlocked(player: Player): boolean
	local data = PlayerData.Get(player)
	return data ~= nil and data.Level >= Leveling.Unlocks.Pickpocket
end

local function pick<T>(list: { T }): T
	return list[math.random(1, #list)]
end

-- True if pos is inside any part tagged SafeZone (homes, shops, the Plaza).
function Crime.InSafeZone(pos: Vector3): boolean
	for _, zone in CollectionService:GetTagged("SafeZone") do
		if zone:IsA("BasePart") and zone:IsDescendantOf(workspace) then
			local p = zone.CFrame:PointToObjectSpace(pos)
			local half = zone.Size / 2
			if math.abs(p.X) <= half.X and math.abs(p.Z) <= half.Z and p.Y >= -half.Y - 4 and p.Y <= half.Y + 8 then
				return true
			end
		end
	end
	return false
end

------------------------------------------------------------------ Wanted

-- Police chase Wanted players. Stolen = coins taken while Wanted (a catch takes them back).
type WantedState = { Until: number, Stolen: number }
local wanted: { [Player]: WantedState } = {}

local function setWantedTag(player: Player, on: boolean)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local existing = head and head:FindFirstChild("WantedTag")
	if not on then
		if existing then
			existing:Destroy()
		end
		return
	end
	if not head or existing then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "WantedTag"
	gui.Size = UDim2.fromOffset(110, 30)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(190, 30, 40)
	label.BackgroundTransparency = 0.1
	label.Text = "WANTED"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	gui.Parent = head
end

-- Makes (or keeps) a player Wanted for at least `seconds`, adding `stolen` coins to what a catch takes back.
function Crime.MakeWanted(player: Player, seconds: number, stolen: number?)
	local now = os.clock()
	local state = wanted[player]
	if not state then
		state = { Until = 0, Stolen = 0 }
		wanted[player] = state
		notify(player, "You're WANTED! The police are looking for you. Run, or hide at home.", "bad")
	end
	state.Until = math.max(state.Until, now + seconds)
	state.Stolen += stolen or 0
	player:SetAttribute("WantedUntil", workspace:GetServerTimeNow() + (state.Until - now))
	setWantedTag(player, true)
end

function Crime.IsWanted(player: Player): boolean
	local state = wanted[player]
	return state ~= nil and state.Until > os.clock()
end

-- Ends the Wanted state. Returns the coins stolen while Wanted.
function Crime.ClearWanted(player: Player, escaped: boolean?): number
	local state = wanted[player]
	if not state then
		return 0
	end
	wanted[player] = nil
	player:SetAttribute("WantedUntil", nil)
	setWantedTag(player, false)
	if escaped then
		notify(player, "The police lost your trail. You're not wanted anymore.", "good")
	end
	return state.Stolen
end

-- True if a police officer within the witness radius can see pos.
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
local function policeSees(pos: Vector3, ignore: { Instance }): boolean
	for _, npc in NPCs.GetAll() do
		if npc.Role == "Police" and npc.Model.Parent and (npc.Root.Position - pos).Magnitude <= cfg.Wanted.WitnessRadius then
			local filter = table.clone(ignore)
			table.insert(filter, npc.Model)
			sightParams.FilterDescendantsInstances = filter
			local eye = npc.Root.Position + Vector3.new(0, 1.5, 0)
			if not workspace:Raycast(eye, pos - eye, sightParams) then
				return true
			end
		end
	end
	return false
end

------------------------------------------------------------------ Pickpocketing NPCs

local function canBePicked(npc: NPCs.NPC): boolean
	return npc.Role == nil and npc.Owner == nil and not npc.Stashed and npc.Model.Parent ~= nil
end

local function onPickpocket(player: Player, npc: NPCs.NPC)
	local c = cfg.Pickpocket
	if not unlocked(player) then
		notify(player, `Pickpocketing unlocks at Lv {Leveling.Unlocks.Pickpocket}.`)
		return
	end
	if Survival.IsKnockedOut(player) or player:GetAttribute("Busy") then
		return
	end
	local now = os.clock()
	if (pickCooldown[player] or 0) > now then
		notify(player, "Lie low for a moment first.")
		return
	end
	local root = rootOf(player)
	if not root or not canBePicked(npc) then
		return
	end
	local offset = (root.Position - npc.Root.Position) * FLAT
	if offset.Magnitude > c.MaxDistance then
		return
	end
	local model = npc.Model
	if ((model:GetAttribute("PickedUntil") :: number?) or 0) > now then
		notify(player, "They're keeping an eye on their pockets now.")
		return
	end
	pickCooldown[player] = now + c.PlayerCooldown
	model:SetAttribute("PickedUntil", now + c.NPCCooldown)

	local look = npc.Root.CFrame.LookVector * FLAT
	local behind = offset.Magnitude > 0.1 and look.Magnitude > 0.1 and look.Unit:Dot(offset.Unit) < -0.2
	local chance = if behind then c.ChanceBehind else c.ChanceFront
	if math.random() < chance then
		local amount = math.random(c.CoinsMin, c.CoinsMax) * (if npc.Premium then c.PremiumMultiplier else 1)
		local paid = Coins.Pay(player, amount, "Pickpocket", false)
		PlayerData.AddHonor(player, HONOR.PickpocketSuccess)
		if paid > 0 then
			Remotes.CoinPopup:FireClient(player, npc.Root.Position, paid, npc.Premium)
		end
		notify(player, `You lifted {paid} coins. {HONOR.PickpocketSuccess} Honor`, "bad")
		Analytics.Custom(player, "Pickpocket", 1, Analytics.Fields("Result - Success"))
		local character = player.Character
		if character and policeSees(root.Position, { character, model }) then
			Crime.MakeWanted(player, cfg.Wanted.PickpocketSeen, paid)
		end
	else
		PlayerData.AddHonor(player, HONOR.PickpocketFail)
		NPCs.Face(npc, root.Position)
		Remotes.GuardSay:FireAllClients(model, pick(c.Lines))
		notify(player, `Caught! They felt your hand. {HONOR.PickpocketFail} Honor`, "bad")
		Crime.MakeWanted(player, cfg.Wanted.PickpocketCaught, 0)
		Analytics.Custom(player, "Pickpocket", 1, Analytics.Fields("Result - Caught"))
	end
end

local function addPickPrompt(npc: NPCs.NPC)
	local c = cfg.Pickpocket
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickpocketPrompt"
	prompt.ActionText = "Pickpocket"
	prompt.ObjectText = "Bad for Honor"
	prompt.HoldDuration = c.HoldSeconds
	prompt.MaxActivationDistance = c.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt:AddTag("CrimePrompt")
	prompt.Parent = npc.Root
	prompt.Triggered:Connect(function(player)
		onPickpocket(player, npc)
	end)
end

-- Adds or removes the prompt as NPCs come and go from their own errands.
local function refreshPickPrompts()
	for _, npc in NPCs.GetAll() do
		local prompt = npc.Root:FindFirstChild("PickpocketPrompt")
		local want = canBePicked(npc)
		if want and not prompt then
			addPickPrompt(npc)
		elseif not want and prompt then
			prompt:Destroy()
		end
	end
end

------------------------------------------------------------------ Stealing from a fainted player

local function onSteal(thief: Player, victim: Player, allowSelf: boolean?)
	local c = cfg.StealKnockedOut
	if (thief == victim and not allowSelf) or not victim:GetAttribute("KnockedOut") then
		return
	end
	if not unlocked(thief) then
		notify(thief, `Stealing unlocks at Lv {Leveling.Unlocks.Pickpocket}.`)
		return
	end
	if Survival.IsKnockedOut(thief) and thief ~= victim then
		return
	end
	if stolenThisFaint[victim] then
		notify(thief, "Someone already went through their pockets.")
		return
	end
	local a, b = rootOf(thief), rootOf(victim)
	if not a or not b or (a.Position - b.Position).Magnitude > c.MaxDistance + 2 then
		return
	end
	if Crime.InSafeZone(b.Position) then
		notify(thief, "Not here. This is a safe zone.")
		return
	end
	local victimData, thiefData = PlayerData.Get(victim), PlayerData.Get(thief)
	if not victimData or not thiefData then
		return
	end
	if victimData.Coins <= 0 then
		notify(thief, "Their pockets are empty.")
		return
	end
	local space = PlayerData.CoinCap(thief) - thiefData.Coins
	if thief == victim then
		space = victimData.Coins -- test only: the coins come straight back
	end
	if space <= 0 then
		notify(thief, "Your coin holder is full!", "bad")
		return
	end
	local amount = math.clamp(math.floor(victimData.Coins * c.Share), c.Min, c.Max)
	amount = math.min(amount, victimData.Coins, space)
	stolenThisFaint[victim] = true
	victimData.Coins -= amount
	PlayerData.Sync(victim)
	Analytics.CoinSink(victim, amount, victimData.Coins + victimData.Bank, "Stolen")
	Coins.Pay(thief, amount, "Stealing", false)
	PlayerData.AddHonor(thief, HONOR.StealKnockedOut)
	if thief ~= victim then
		Crime.MakeWanted(thief, cfg.Wanted.StealKnockedOut, amount)
	end
	notify(thief, `You stole {amount} coins from {victim.DisplayName}. {HONOR.StealKnockedOut} Honor`, "bad")
	notify(victim, `{thief.DisplayName} stole {amount} coins while you were fainted!`, "bad")
	local prompt = b:FindFirstChild("StealPrompt")
	if prompt then
		prompt:Destroy()
	end
end

local function setStealPrompt(victim: Player, on: boolean)
	local root = rootOf(victim)
	local existing = root and root:FindFirstChild("StealPrompt")
	if not on then
		stolenThisFaint[victim] = nil
		if existing then
			existing:Destroy()
		end
		return
	end
	if not root or existing then
		return
	end
	local c = cfg.StealKnockedOut
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StealPrompt"
	prompt.ActionText = "Steal coins"
	prompt.ObjectText = "Bad for Honor"
	prompt.HoldDuration = c.HoldSeconds
	prompt.MaxActivationDistance = c.MaxDistance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.UIOffset = Vector2.new(0, -80) -- sits above the "Feed (Revive)" prompt
	prompt:SetAttribute("Owner", victim.UserId)
	prompt:AddTag("CrimePrompt")
	prompt.Parent = root
	prompt.Triggered:Connect(function(thief)
		onSteal(thief, victim)
	end)
end

------------------------------------------------------------------ Spitting

local function spitBlob(head: BasePart)
	local blob = Instance.new("Part")
	blob.Name = "Spit"
	blob.Shape = Enum.PartType.Ball
	blob.Size = Vector3.new(0.35, 0.35, 0.35)
	blob.Material = Enum.Material.Glass
	blob.Color = Color3.fromRGB(225, 235, 215)
	blob.Transparency = 0.3
	blob.CanCollide = false
	blob.CanTouch = false
	blob.CanQuery = false
	blob.CastShadow = false
	local look = head.CFrame.LookVector
	blob.CFrame = CFrame.new(head.Position + look * 1 - Vector3.new(0, 0.3, 0))
	blob.AssemblyLinearVelocity = look * 28 + Vector3.new(0, 8, 0)
	blob.Parent = workspace
	blob:SetNetworkOwner(nil)
	Debris:AddItem(blob, 1.2)
end

local function onSpit(player: Player)
	local c = cfg.Spit
	local now = os.clock()
	if (spitCooldown[player] or 0) > now then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local root = rootOf(player)
	if not humanoid or not head or not root or humanoid.Health <= 0 then
		return
	end
	if Survival.IsKnockedOut(player) or player:GetAttribute("Busy") or player:GetAttribute("Drumming") then
		return
	end
	spitCooldown[player] = now + c.Cooldown
	spitBlob(head)
	Survival.ChangeHygiene(player, -Stats.Hygiene.SpitCost)

	-- The nearest roaming NPC in front of you reacts.
	local look = root.CFrame.LookVector * FLAT
	local best: NPCs.NPC? = nil
	local bestDist = c.Range
	for _, npc in NPCs.GetAll() do
		if npc.Stashed or npc.Model.Parent == nil then
			continue
		end
		local offset = (npc.Root.Position - root.Position) * FLAT
		local d = offset.Magnitude
		if d < bestDist and d > 0.1 and look.Unit:Dot(offset.Unit) > 0.6 and math.abs(npc.Root.Position.Y - root.Position.Y) < 6 then
			best, bestDist = npc, d
		end
	end
	if not best then
		return
	end
	local model = best.Model
	if best.Owner == nil then
		NPCs.Face(best, root.Position)
	end
	if best.Role == "Police" then
		Remotes.GuardSay:FireAllClients(model, pick(Jobs.Police.SpitLines))
		PlayerData.AddHonor(player, HONOR.SpitPolice)
		notify(player, `You spat at the police! {HONOR.SpitPolice} Honor`, "bad")
		Crime.MakeWanted(player, cfg.Wanted.SpitPolice, 0)
		return
	end
	Remotes.GuardSay:FireAllClients(model, pick(c.Lines))
	if now - (spitHonorAt[model] or -math.huge) >= c.NPCHonorCooldown then
		spitHonorAt[model] = now
		PlayerData.AddHonor(player, HONOR.SpitNPC)
		notify(player, `That was rude. {HONOR.SpitNPC} Honor`, "bad")
	end
end

------------------------------------------------------------------ Studio tests (DebugCommands)

-- Walks the player up behind the nearest pickable NPC and tries a pickpocket. Returns a description.
function Crime.DebugPickpocket(player: Player): string
	local root = rootOf(player)
	if not root then
		return "no character"
	end
	local best: NPCs.NPC? = nil
	local bestDist = math.huge
	for _, npc in NPCs.GetAll() do
		local d = (npc.Root.Position - root.Position).Magnitude
		if canBePicked(npc) and d < bestDist and ((npc.Model:GetAttribute("PickedUntil") :: number?) or 0) < os.clock() then
			best, bestDist = npc, d
		end
	end
	if not best then
		return "no NPC"
	end
	local back = best.Root.CFrame * CFrame.new(0, 0, 3)
	root.CFrame = CFrame.lookAt(back.Position, best.Root.Position * FLAT + Vector3.new(0, back.Position.Y, 0))
	pickCooldown[player] = nil
	local honor = PlayerData.Get(player) and (PlayerData.Get(player) :: any).Honor
	onPickpocket(player, best)
	local data = PlayerData.Get(player) :: any
	return `npc {best.Model.Name} premium={best.Premium} honor {honor} -> {data and data.Honor}`
end

-- Steals from yourself while fainted (the coins come back). Returns a description.
function Crime.DebugSteal(player: Player): string
	local before = (PlayerData.Get(player) :: any).Coins
	onSteal(player, player, true)
	return `coins {before} -> {(PlayerData.Get(player) :: any).Coins}, stolen flag {stolenThisFaint[player]}`
end

function Crime.DebugSpit(player: Player)
	spitCooldown[player] = nil
	onSpit(player)
end

------------------------------------------------------------------ Lifecycle

local function watch(player: Player)
	player:GetAttributeChangedSignal("KnockedOut"):Connect(function()
		setStealPrompt(player, player:GetAttribute("KnockedOut") == true)
	end)
	player.CharacterAdded:Connect(function()
		if wanted[player] then
			task.defer(setWantedTag, player, true)
		end
	end)
end

function Crime.OnPlayerRemoving(player: Player)
	wanted[player] = nil
	pickCooldown[player] = nil
	spitCooldown[player] = nil
	stolenThisFaint[player] = nil
end

function Crime.Init()
	Remotes.Spit.OnServerEvent:Connect(onSpit)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	task.spawn(function()
		while true do
			refreshPickPrompts()
			local now = os.clock()
			for player, state in wanted do
				if state.Until <= now then
					Crime.ClearWanted(player, true)
				end
			end
			for model in spitHonorAt do
				if model.Parent == nil then
					spitHonorAt[model] = nil
				end
			end
			task.wait(1)
		end
	end)
end

return Crime
