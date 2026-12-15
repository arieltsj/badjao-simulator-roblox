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
local RigPose = require(script.Parent.Parent.RigPose)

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

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	return p
end

-- Where the palm meets a drum head for a posed hand (same point the animation was solved for).
local function palmPoint(hand: CFrame, size: Vector3, side: string): Vector3
	local inward = hand.RightVector * (if side == "Right" then -1 else 1)
	return hand.Position + inward * (size.X / 2) - hand.UpVector * (size.Y * 0.2)
end

-- Can head centres relative to the root: where this avatar's hands land in the animation's Hit_ keyframes,
-- so bigger or smaller bodies still hit the heads. Falls back to the reference layout.
-- Also returns the posed UpperTorso (root space) of the first hit, for the strap.
local function canHeads(character: Model): ({ [string]: Vector3 }, CFrame?)
	local heads: { [string]: Vector3 } = {}
	for _, can in cfg.Cans do
		heads[can.Name] = can.Head
	end
	local sequence = if cfg.AnimationId ~= "" then RigPose.Sequence(cfg.AnimationId) else nil
	if not sequence then
		return heads, nil
	end
	local posedTorso: CFrame? = nil
	local joints = RigPose.Joints(character)
	local sums: { [string]: Vector3 } = {}
	local counts: { [string]: number } = {}
	for _, keyframe in sequence:GetKeyframes() do
		local canName, side = string.match(keyframe.Name, "^Hit_(%w+)_(%a+)$")
		local hand = side and character:FindFirstChild(side .. "Hand")
		if canName and side and heads[canName] and hand and hand:IsA("BasePart") then
			local posed = RigPose.Solve(joints, keyframe)
			local handCF = posed[side .. "Hand"]
			posedTorso = posedTorso or posed.UpperTorso
			if handCF then
				sums[canName] = (sums[canName] or Vector3.zero) + palmPoint(handCF, hand.Size, side)
				counts[canName] = (counts[canName] or 0) + 1
			end
		end
	end
	for name, sum in sums do
		local head = sum / counts[name]
		if (head - heads[name]).Magnitude < 2.5 then -- ignore nonsense from an unusual rig
			heads[name] = head
		end
	end
	return heads, posedTorso
end

-- A cluster of tin cans hung at the waist on a strap (like real street can drummers). The cans are the
-- drum's rarity colour; the first can's head turns Neon at Epic and above (RarityGlow).
local function makeProp(character: Model, root: BasePart, template: Items.ItemTemplate): BasePart
	local rarity = Items.Rarities[template.Rarity]
	local heads, posedTorso = canHeads(character)
	local tilt = math.rad(cfg.CanTilt)
	local axis = root.CFrame:VectorToWorldSpace(Vector3.new(0, math.cos(tilt), math.sin(tilt)))
	local right = root.CFrame.RightVector
	local main: BasePart? = nil
	local trim: BasePart? = nil
	local parts: { BasePart } = {}
	for _, can in cfg.Cans do
		local head = root.CFrame:PointToWorldSpace(heads[can.Name])
		local body = part(
			if main then "Can" .. can.Name else "DrumProp",
			Vector3.new(can.Height, can.Radius * 2, can.Radius * 2), -- a cylinder's axis is X
			rarity.Color,
			Enum.Material.Metal
		)
		body.Shape = Enum.PartType.Cylinder
		body.CFrame = CFrame.fromMatrix(head - axis * (can.Height / 2 + 0.02), axis, right)
		local skin = part("Head", Vector3.new(0.04, can.Radius * 2 + 0.03, can.Radius * 2 + 0.03), Color3.fromRGB(235, 225, 200), Enum.Material.SmoothPlastic)
		skin.Shape = Enum.PartType.Cylinder
		skin.CFrame = CFrame.fromMatrix(head - axis * 0.02, axis, right)
		skin.Parent = body
		table.insert(parts, body)
		table.insert(parts, skin)
		if not main then
			main, trim = body, skin
		else
			body.Parent = main
		end
	end
	local prop = main :: BasePart
	-- Strap from the cans up across the chest to the left shoulder.
	local torso = character:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		local low = root.CFrame:PointToWorldSpace((heads.A + heads.B) / 2) - axis * 0.45
		local torsoCF = if posedTorso then root.CFrame * posedTorso else torso.CFrame
		local high = (torsoCF * CFrame.new(-torso.Size.X * 0.3, torso.Size.Y / 2, -torso.Size.Z / 2 - 0.03)).Position
		local strap = part("Strap", Vector3.new(0.14, 0.04, (high - low).Magnitude), Color3.fromRGB(45, 40, 35), Enum.Material.Fabric)
		strap.CFrame = CFrame.lookAt((low + high) / 2, high)
		strap.Parent = prop
		table.insert(parts, strap)
	end
	for _, p in parts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	prop:SetAttribute("ItemName", template.Name)
	RarityGlow.Apply(prop, template.Rarity, trim)
	prop.Parent = character
	return prop
end

local drumAnimation = Instance.new("Animation")
drumAnimation.AnimationId = cfg.AnimationId

-- Plays the can drumming loop at the song's tempo, lined up so the hits fall on the beat.
local function playAnimation(humanoid: Humanoid, s: { Start: number, Song: string }): AnimationTrack?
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
	local song = DrumSongs.Songs[s.Song]
	local speed = if song then cfg.AnimationBeat / song.BeatInterval else 1
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track:Play(0.2, 1, speed)
	task.spawn(function()
		local waited = 0
		while track.Length == 0 and waited < 5 do
			waited += task.wait(0.05)
		end
		if song and track.IsPlaying and track.Length > 0 then
			local sinceFirstBeat = now() - (s.Start + song.FirstBeat)
			track.TimePosition = (sinceFirstBeat * speed) % track.Length
		end
	end)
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

	local prop = makeProp(character :: Model, root, template) -- may yield once to load the keyframes
	if sessions[player] or not root.Parent then
		prop:Destroy()
		return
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
		Prop = prop,
		Track = nil,
		Position = root.Position,
		JumpHeight = humanoid.JumpHeight,
		MovingSince = nil,
		LastRecruit = 0,
	}
	s.Track = playAnimation(humanoid, s)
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
	if cfg.AnimationId ~= "" then
		task.spawn(RigPose.Sequence, cfg.AnimationId) -- preload, so the first drummer doesn't wait
	end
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
