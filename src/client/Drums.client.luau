--!strict
-- Street drums, client side.
--  * Rhythm lane: notes slide toward the hit ring; tap Space / gamepad A / the Tap button on the beat.
--    Hits are judged here for feedback and sent to the server, which re-checks them on its own clock.
--  * Music: every drummer's loop plays in 3D from their character, started from their DrumStart, so
--    everyone hears it in time with the notes.
-- Start and stop are the hotbar's drum slot (key 1); walking also stops.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DrumSongs = require(ReplicatedStorage.Shared.GameData.DrumSongs)
local Jobs = require(ReplicatedStorage.Shared.GameData.Jobs)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors
local cfg = Jobs.StreetDrums

local LEAD = 1.6 -- seconds a note takes to cross the lane
local PERFECT = 0.08
local GOOD = 0.18
local STRAY = 0.25 -- a tap with no note this close spoils the next note (no free spamming)

------------------------------------------------------------------ UI

local gui = UIKit.screen("Drums", 3)

local root = UIKit.new("Frame", {
	Name = "Root",
	Size = UDim2.fromOffset(560, 120),
	Position = UDim2.new(0.5, 0, 1, -86),
	AnchorPoint = Vector2.new(0.5, 1),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
})

local status = UIKit.label({
	Name = "Status",
	Size = UDim2.new(1, -100, 0, 22),
	Position = UDim2.fromOffset(4, 0),
	Font = UIKit.Fonts.Heavy,
	TextColor3 = C.Accent,
	Text = "",
	Parent = root,
})
local crowdLabel = UIKit.label({
	Size = UDim2.new(0, 160, 0, 18),
	Position = UDim2.new(1, -100, 0, 2),
	AnchorPoint = Vector2.new(1, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = C.Muted,
	Text = "",
	Parent = root,
})

local lane = UIKit.panel({
	Name = "Lane",
	Size = UDim2.new(1, -100, 0, 70),
	Position = UDim2.fromOffset(0, 28),
	ClipsDescendants = true,
	Parent = root,
})
local HIT_X = 48
local LANE_WIDTH = 460 -- the lane's width in UI units (before UIScale)
local ring = UIKit.new("Frame", {
	Name = "HitRing",
	Size = UDim2.fromOffset(52, 52),
	Position = UDim2.new(0, HIT_X, 0.5, 0),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1,
	Parent = lane,
}, { UIKit.corner(26) })
local ringStroke = UIKit.new("UIStroke", { Color = C.Accent, Thickness = 3, Parent = ring })
local judgement = UIKit.label({
	Size = UDim2.fromOffset(140, 26),
	Position = UDim2.new(0, HIT_X + 40, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5),
	Font = UIKit.Fonts.Heavy,
	Text = "",
	TextTransparency = 1,
	ZIndex = 3,
	Parent = lane,
})

local comboBar = UIKit.new("Frame", {
	Size = UDim2.new(1, -100, 0, 6),
	Position = UDim2.fromOffset(0, 104),
	BackgroundColor3 = C.Tile,
	Parent = root,
}, { UIKit.corner(3) })
local comboFill = UIKit.new("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = C.Coin,
	Parent = comboBar,
}, { UIKit.corner(3) })

local tap = UIKit.button({
	Name = "Tap",
	Size = UDim2.fromOffset(88, 88),
	Position = UDim2.new(1, 0, 0, 22),
	AnchorPoint = Vector2.new(1, 0),
	Text = "TAP",
	Font = UIKit.Fonts.Heavy,
	Parent = root,
})
UIKit.label({
	Size = UDim2.new(1, -100, 0, 14),
	Position = UDim2.fromOffset(4, -16),
	TextColor3 = C.Muted,
	Font = UIKit.Fonts.Regular,
	Text = "Tap on the beat (Space)  ·  walk or press 1 to stop",
	Parent = root,
})

------------------------------------------------------------------ Rhythm

type Note = { Frame: Frame, Done: boolean }
local notes: { [number]: Note } = {}
local nextSpawn = 0 -- next note number to create a frame for

local function session(): (number?, string?)
	return player:GetAttribute("DrumStart") :: number?, player:GetAttribute("DrumSong") :: string?
end

local function clearNotes()
	for _, note in notes do
		note.Frame:Destroy()
	end
	table.clear(notes)
	nextSpawn = 0
end

local function showJudgement(text: string, color: Color3)
	judgement.Text = text
	judgement.TextColor3 = color
	judgement.TextTransparency = 0
	TweenService:Create(judgement, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
end

local function pulseRing(color: Color3)
	ringStroke.Color = color
	ring.Size = UDim2.fromOffset(62, 62)
	TweenService:Create(ring, TweenInfo.new(0.15), { Size = UDim2.fromOffset(52, 52) }):Play()
	TweenService:Create(ringStroke, TweenInfo.new(0.3), { Color = C.Accent }):Play()
end

local function finish(n: number, color: Color3)
	local note = notes[n]
	if not note or note.Done then
		return
	end
	note.Done = true
	note.Frame.BackgroundColor3 = color
	TweenService:Create(note.Frame, TweenInfo.new(0.2), { BackgroundTransparency = 1, Size = UDim2.fromOffset(60, 60) }):Play()
	task.delay(0.25, function()
		note.Frame:Destroy()
		notes[n] = nil
	end)
end

local function onTap()
	local start, song = session()
	if not start or not song then
		return
	end
	local t = workspace:GetServerTimeNow() - start
	local best, bestDiff = nil, math.huge
	for n, note in notes do
		if not note.Done then
			local diff = math.abs(DrumSongs.NoteTime(song, n) - t)
			if diff < bestDiff then
				best, bestDiff = n, diff
			end
		end
	end
	if best and bestDiff <= GOOD then
		local perfect = bestDiff <= PERFECT
		finish(best, if perfect then C.Coin else C.Good)
		pulseRing(if perfect then C.Coin else C.Good)
		showJudgement(if perfect then "Perfect!" else "Good", if perfect then C.Coin else C.Good)
		Remotes.DrumHit:FireServer(best)
	elseif best and bestDiff <= STRAY then
		finish(best, C.Bad)
		showJudgement("Miss", C.Bad)
	else
		-- no note close: spoil the next one so mashing doesn't work
		local nextN = nil
		for n, note in notes do
			if not note.Done and (nextN == nil or n < nextN) then
				nextN = n
			end
		end
		if nextN then
			finish(nextN, C.Bad)
		end
		showJudgement("Miss", C.Bad)
	end
end

RunService.RenderStepped:Connect(function()
	local start, song = session()
	if not start or not song or not root.Visible then
		return
	end
	local t = workspace:GetServerTimeNow() - start
	local travel = LANE_WIDTH - HIT_X - 24
	-- spawn notes entering the lane
	while DrumSongs.NoteTime(song, nextSpawn) - t < LEAD do
		if DrumSongs.NoteTime(song, nextSpawn) - t > -GOOD then
			notes[nextSpawn] = {
				Frame = UIKit.new("Frame", {
					Size = UDim2.fromOffset(40, 40),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = C.Accent,
					ZIndex = 2,
					Parent = lane,
				}, { UIKit.corner(20), UIKit.new("UIStroke", { Color = C.Dark, Thickness = 2 }) }),
				Done = false,
			}
		end
		nextSpawn += 1
	end
	for n, note in notes do
		local dt = DrumSongs.NoteTime(song, n) - t
		if not note.Done then
			note.Frame.Position = UDim2.new(0, HIT_X + dt / LEAD * travel, 0.5, 0)
			if dt < -GOOD then
				finish(n, C.Bad)
			end
		end
	end
	if t < 0 then
		status.Text = `Get ready... {math.ceil(-t)}`
	else
		local combo = (player:GetAttribute("DrumCombo") :: number?) or 0
		status.Text = if combo > 0 then `Combo {combo}` else "Keep the beat!"
	end
end)

local function refreshCombo()
	local combo = (player:GetAttribute("DrumCombo") :: number?) or 0
	local progress = (combo % cfg.ComboSize) / cfg.ComboSize
	if combo > 0 and combo % cfg.ComboSize == 0 then
		progress = 1
		TweenService:Create(comboFill, TweenInfo.new(0.6), { Size = UDim2.fromScale(0, 1) }):Play()
		comboFill.Size = UDim2.fromScale(1, 1)
	else
		TweenService:Create(comboFill, TweenInfo.new(0.1), { Size = UDim2.fromScale(progress, 1) }):Play()
	end
	local crowd = (player:GetAttribute("DrumCrowd") :: number?) or 0
	crowdLabel.Text = if crowd > 0 then `Crowd: {crowd}` else "Waiting for a crowd..."
end
player:GetAttributeChangedSignal("DrumCombo"):Connect(refreshCombo)
player:GetAttributeChangedSignal("DrumCrowd"):Connect(refreshCombo)

-- Input: only active while drumming.
local context = UIKit.new("InputContext", { Name = "DrumContext", Enabled = false, Parent = script })
local tapAction = UIKit.new("InputAction", { Name = "DrumTap", Parent = context })
UIKit.new("InputBinding", { Name = "Keyboard", KeyCode = Enum.KeyCode.Space, Parent = tapAction })
UIKit.new("InputBinding", { Name = "Gamepad", KeyCode = Enum.KeyCode.ButtonA, Parent = tapAction })
UIKit.new("InputBinding", { Name = "Touch", UIButton = tap, Parent = tapAction })
tapAction.Pressed:Connect(onTap)

local function refreshDrumming()
	local on = player:GetAttribute("Drumming") == true
	clearNotes()
	root.Visible = on
	context.Enabled = on
	if on then
		status.Text = "Get ready..."
		refreshCombo()
	end
end
player:GetAttributeChangedSignal("Drumming"):Connect(refreshDrumming)
refreshDrumming()

------------------------------------------------------------------ Music for every drummer

type Speaker = { Player: AudioPlayer, Folder: Folder, Emitter: AudioEmitter, Start: number, Length: number }
local speakers: { [Player]: Speaker } = {}

local function stopMusic(who: Player)
	local s = speakers[who]
	if s then
		speakers[who] = nil
		s.Folder:Destroy()
		s.Emitter:Destroy()
	end
end

local function startMusic(who: Player)
	stopMusic(who)
	local start = who:GetAttribute("DrumStart") :: number?
	local songId = who:GetAttribute("DrumSong") :: string?
	local song = songId and DrumSongs.Songs[songId]
	local hrp = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	if not start or not song or song.Asset == "" or not hrp then
		return
	end
	local folder = UIKit.new("Folder", { Name = "DrumMusic" })
	local audio = UIKit.new("AudioPlayer", { Asset = song.Asset, Looping = true, Volume = 0.9, Parent = folder })
	-- The emitter must sit directly on a part to have a position; inside a Folder it is silent.
	local emitter = UIKit.new("AudioEmitter", { Name = "DrumMusicEmitter", Parent = hrp })
	emitter:SetDistanceAttenuation({ [0] = 1, [30] = 0.6, [70] = 0.15, [100] = 0 })
	UIKit.new("Wire", { SourceInstance = audio, TargetInstance = emitter, Parent = folder })
	folder.Parent = hrp
	speakers[who] = { Player = audio, Folder = folder, Emitter = emitter, Start = start, Length = song.Length }
	task.spawn(function()
		local wait = start - workspace:GetServerTimeNow()
		if wait > 0 then
			task.wait(wait)
		end
		if speakers[who] and speakers[who].Player == audio then
			audio.TimePosition = (workspace:GetServerTimeNow() - start) % song.Length
			audio:Play()
		end
	end)
end

-- Keep each loop on the shared clock (players join late, audio drifts a little).
task.spawn(function()
	while true do
		task.wait(2)
		for _, s in speakers do
			local t = workspace:GetServerTimeNow() - s.Start
			if t > 0 and s.Player.IsPlaying then
				local expected = t % s.Length
				local diff = math.abs(s.Player.TimePosition - expected)
				if diff > 0.08 and diff < s.Length - 0.08 then
					s.Player.TimePosition = expected
				end
			end
		end
	end
end)

local function watch(who: Player)
	who:GetAttributeChangedSignal("DrumStart"):Connect(function()
		if who:GetAttribute("DrumStart") then
			startMusic(who)
		else
			stopMusic(who)
		end
	end)
	if who:GetAttribute("DrumStart") then
		startMusic(who)
	end
end
Players.PlayerAdded:Connect(watch)
Players.PlayerRemoving:Connect(stopMusic)
for _, who in Players:GetPlayers() do
	watch(who)
end
