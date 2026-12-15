--!strict
-- Street drums (GDD: Jobs). Select the drum on the hotbar anywhere on the map to start playing; walk
-- or switch tools to stop. The rhythm game runs on the client, but every hit is checked here against
-- the shared clock: note n is due at DrumStart + DrumSongs.NoteTime(song, n).
--
-- Every ComboSize hits in a row, someone in the crowd tosses coins. Free NPCs nearby walk over and
-- form a ring around the drummer, up to a crowd size set by the drum's rarity.
--
-- Player attributes for the client: Drumming, DrumStart (server time), DrumSong, DrumCombo, DrumCrowd.
-- ActiveJob = "Drums" makes Survival drain Hunger faster.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Items = require(Shared.GameData.Items)
local Jobs = require(Shared.GameData.Jobs)
local Stats = require(Shared.GameData.Stats)
local DrumSongs = require(Shared.GameData.DrumSongs)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Coins = require(script.Parent.Coins)
local NPCs = require(script.Parent.NPCs)
local Goals = require(script.Parent.Goals)
local RarityGlow = require(Shared.RarityGlow)

local cfg = Jobs.StreetDrums

type Session = {
	Start: number,
	Song: string,
	Next: number, -- next note that can still be hit
	Combo: number,
	Multiplier: number,
	CrowdMax: number,
	Crowd: { NPCs.NPC },
	Arrived: { [NPCs.NPC]: boolean },
	Spots: { [NPCs.NPC]: Vector3 }, -- where each crowd member stands
	Prop: BasePart,
	Track: AnimationTrack?,
	Position: Vector3,
	JumpHeight: number,
	MovingSince: number?,
	LastRecruit: number,
}

local sessions: { [Player]: Session } = {}

local Drums = {}

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function equippedDrum(player: Player): Items.ItemTemplate?
	local data = PlayerData.Get(player)
	local itemId = data and data.Equipped.Drum
	local record = itemId and data and data.Items[itemId]
	return record and Items.ById[record.TemplateId]
end

local function makeProp(root: BasePart, template: Items.ItemTemplate): BasePart
	local rarity = Items.Rarities[template.Rarity]
	local drum = Instance.new("Part")
	drum.Name = "DrumProp"
	drum.Shape = Enum.PartType.Cylinder
	drum.Size = Vector3.new(1.3, 1.9, 1.9) -- a cylinder's axis is X; rotated upright below
	drum.Color = rarity.Color
	drum.Material = Enum.Material.SmoothPlastic
	drum.CanCollide = false
	drum.CanQuery = false
	drum.Massless = true
	drum.CFrame = root.CFrame * CFrame.new(0, -0.75, -1.6) * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = drum
	weld.Part1 = root
	weld.Parent = drum
	drum:SetAttribute("ItemName", template.Name)
	-- A rim on top: it turns Neon at Epic and above (RarityGlow).
	local rim = Instance.new("Part")
	rim.Name = "Rim"
	rim.Shape = Enum.PartType.Cylinder
	rim.Size = Vector3.new(0.15, 2.0, 2.0)
	rim.Color = Color3.fromRGB(235, 225, 200)
	rim.Material = Enum.Material.SmoothPlastic
	rim.CanCollide = false
	rim.CanQuery = false
	rim.Massless = true
	rim.CFrame = drum.CFrame * CFrame.new(0.65, 0, 0)
	local rimWeld = Instance.new("WeldConstraint")
	rimWeld.Part0 = rim
	rimWeld.Part1 = drum
	rimWeld.Parent = rim
	rim.Parent = drum
	RarityGlow.Apply(drum, template.Rarity, rim)
	drum.Parent = root.Parent
	return drum
end

local drumAnimation = Instance.new("Animation")
drumAnimation.AnimationId = cfg.AnimationId

local function playAnimation(humanoid: Humanoid): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator or cfg.AnimationId == "" then
		return nil
	end
	local ok, track = pcall(function()
		return animator:LoadAnimation(drumAnimation)
	end)
	if not ok or not track then
		return nil
	end
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track:Play(0.2)
	return track
end

local function releaseCrowd(s: Session)
	for _, npc in s.Crowd do
		if npc.Owner == "Drums" then
			NPCs.Release(npc)
		end
	end
	table.clear(s.Crowd)
	table.clear(s.Arrived)
	table.clear(s.Spots)
end

function Drums.Stop(player: Player, reason: string?)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	releaseCrowd(s)
	s.Prop:Destroy()
	if s.Track then
		s.Track:Stop(0.2)
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.JumpHeight = s.JumpHeight
	end
	for _, name in { "Drumming", "DrumStart", "DrumSong", "DrumCombo", "DrumCrowd" } do
		player:SetAttribute(name, nil)
	end
	if player:GetAttribute("ActiveJob") == "Drums" then
		player:SetAttribute("ActiveJob", nil)
	end
	if player:GetAttribute("ActiveTool") == "Drum" then
		player:SetAttribute("ActiveTool", nil)
	end
	if reason then
		notify(player, reason)
	end
end

local function start(player: Player)
	if sessions[player] then
		return
	end
	local function refuse(text: string)
		player:SetAttribute("ActiveTool", nil)
		notify(player, text, "bad")
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 or not PlayerData.Get(player) then
		return refuse("You can't play drums right now.")
	end
	if player:GetAttribute("KnockedOut") or player:GetAttribute("Busy") then
		return refuse("You can't play drums right now.")
	end
	if humanoid.Sit or player:GetAttribute("Begging") then
		return refuse("Stand up first to play drums.")
	end
	if player:GetAttribute("Mood") == "Sad" and Stats.Mood.Sadjao.DrumsDisabled then
		return refuse(`You're too sad to drum ({Stats.Titles.Sad}). Eat happy food or nap at home.`)
	end
	local template = equippedDrum(player)
	if not template then
		return refuse("Equip a drum in your Bag first.")
	end

	local multiplier = Items.Rarities[template.Rarity].Multiplier
	local song = DrumSongs.ByRarity[template.Rarity] or "Kalye"
	local s: Session = {
		Start = now() + cfg.LeadIn,
		Song = song,
		Next = 0,
		Combo = 0,
		Multiplier = multiplier,
		CrowdMax = math.max(1, math.floor(cfg.CrowdBase * multiplier + 0.5)),
		Crowd = {},
		Arrived = {},
		Spots = {},
		Prop = makeProp(root, template),
		Track = playAnimation(humanoid),
		Position = root.Position,
		JumpHeight = humanoid.JumpHeight,
		MovingSince = nil,
		LastRecruit = 0,
	}
	sessions[player] = s
	humanoid.JumpHeight = 0 -- Space is the drum key while playing
	player:SetAttribute("ActiveJob", "Drums")
	player:SetAttribute("DrumSong", song)
	player:SetAttribute("DrumStart", s.Start)
	player:SetAttribute("DrumCombo", 0)
	player:SetAttribute("DrumCrowd", 0)
	player:SetAttribute("Drumming", true)
	Goals.Mark(player, "Drummed")
end

------------------------------------------------------------------ Crowd

-- Points on two rings in front of and around the drummer, front first.
local ANGLES = { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 }
local function ringPoint(s: Session, root: BasePart, index: number): Vector3
	local angle = math.rad(ANGLES[((index - 1) % #ANGLES) + 1])
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local forward = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local dir = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(forward)
	local ring = cfg.CrowdDistance + if index > #ANGLES then 3 else 0
	return s.Position + dir * ring
end

-- The next free crowd place on open ground (not inside a shop or stall, on a counter or in a wall),
-- so every watcher really walks over and stands around the drummer.
local function crowdSpot(s: Session, root: BasePart): Vector3?
	for index = 1, #ANGLES * 2 do
		local p = NPCs.OpenGround(ringPoint(s, root, index))
		if p then
			local free = true
			for _, q in s.Spots do
				if (q - p).Magnitude < 2.5 then
					free = false
					break
				end
			end
			if free then
				return p
			end
		end
	end
	return nil
end

local function recruit(player: Player, s: Session, root: BasePart)
	if #s.Crowd >= s.CrowdMax then
		return
	end
	local spot = crowdSpot(s, root)
	if not spot then
		return
	end
	local npc = NPCs.FindFree(s.Position, cfg.RecruitRadius)
	if not npc then
		return
	end
	NPCs.Claim(npc, "Drums")
	table.insert(s.Crowd, npc)
	s.Spots[npc] = spot
	task.spawn(function()
		if NPCs.WalkTo(npc, spot) and sessions[player] == s and npc.Owner == "Drums" then
			NPCs.Face(npc, s.Position)
			s.Arrived[npc] = true
			local count = 0
			for _ in s.Arrived do
				count += 1
			end
			player:SetAttribute("DrumCrowd", count)
		elseif npc.Owner == "Drums" and sessions[player] == s then
			-- couldn't reach the spot: let it go and try someone else later
			local i = table.find(s.Crowd, npc)
			if i then
				table.remove(s.Crowd, i)
			end
			s.Spots[npc] = nil
			NPCs.Release(npc)
		end
	end)
end

local function watchers(s: Session): { NPCs.NPC }
	local list = {}
	for npc in s.Arrived do
		if npc.Owner == "Drums" then
			table.insert(list, npc)
		end
	end
	return list
end

------------------------------------------------------------------ Hits and combos

local function payout(player: Player, s: Session)
	local list = watchers(s)
	PlayerData.AddXP(player, cfg.XPPerCombo)
	if #list == 0 then
		notify(player, "Nobody's watching yet. Keep the beat going!")
		return
	end
	local fill = math.min(1, #list / s.CrowdMax)
	local share = cfg.EmptyCrowdShare + (1 - cfg.EmptyCrowdShare) * fill
	local amount = math.max(1, math.floor(math.random(cfg.CoinsMin, cfg.CoinsMax) * s.Multiplier * share + 0.5))
	local tosser = list[math.random(1, #list)]
	local paid = Coins.Pay(player, amount, "StreetDrums")
	Remotes.CoinPopup:FireClient(player, tosser.Root.Position + Vector3.new(0, 1.5, 0), paid, false)
	for _, npc in list do
		npc.Humanoid.Jump = true -- the crowd cheers
	end
end

local function onHit(player: Player, n: unknown)
	local s = sessions[player]
	if not s or type(n) ~= "number" or n ~= math.floor(n) or n < s.Next then
		return
	end
	local due = s.Start + DrumSongs.NoteTime(s.Song, n)
	if math.abs(now() - due) > cfg.HitWindow then
		return -- too early or too late: the sweep below counts it as a miss
	end
	if n > s.Next then
		s.Combo = 0 -- skipped notes in between
	end
	s.Next = n + 1
	s.Combo += 1
	player:SetAttribute("DrumCombo", s.Combo)
	if s.Combo % cfg.ComboSize == 0 then
		payout(player, s)
	end
end

local function tick()
	local t = now()
	for player, s in sessions do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or humanoid.Health <= 0 or not s.Prop.Parent then
			Drums.Stop(player)
			continue
		end
		if player:GetAttribute("KnockedOut") or humanoid.Sit or player:GetAttribute("Busy") then
			Drums.Stop(player)
			continue
		end
		-- Walking away stops the drums.
		if humanoid.MoveDirection.Magnitude > 0.5 then
			s.MovingSince = s.MovingSince or os.clock()
			if os.clock() - (s.MovingSince :: number) >= cfg.MoveToStop then
				Drums.Stop(player)
				continue
			end
		else
			s.MovingSince = nil
		end
		-- Missed notes break the combo.
		while t > s.Start + DrumSongs.NoteTime(s.Song, s.Next) + cfg.HitWindow do
			s.Next += 1
			if s.Combo ~= 0 then
				s.Combo = 0
				player:SetAttribute("DrumCombo", 0)
			end
		end
		if os.clock() - s.LastRecruit >= cfg.RecruitEvery then
			s.LastRecruit = os.clock()
			recruit(player, s, root)
		end
	end
end

------------------------------------------------------------------ Setup

function Drums.OnPlayerRemoving(player: Player)
	Drums.Stop(player)
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("ActiveTool"):Connect(function()
		if player:GetAttribute("ActiveTool") == "Drum" then
			start(player)
		elseif sessions[player] then
			Drums.Stop(player)
		end
	end)
	player.CharacterRemoving:Connect(function()
		Drums.Stop(player)
	end)
	player:GetAttributeChangedSignal("Mood"):Connect(function()
		if player:GetAttribute("Mood") == "Sad" and sessions[player] and Stats.Mood.Sadjao.DrumsDisabled then
			Drums.Stop(player, `You're too sad to keep drumming ({Stats.Titles.Sad}).`)
		end
	end)
end

function Drums.Init()
	Remotes.DrumHit.OnServerEvent:Connect(onHit)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	task.spawn(function()
		while true do
			task.wait(0.1)
			tick()
		end
	end)
end

return Drums
