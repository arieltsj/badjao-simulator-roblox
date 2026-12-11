--!strict
-- Street drums music and beat charts. Server and client build the same chart from these numbers, so
-- the server can check every hit against the shared clock.
--
-- Each song is a loop. Notes fall on the beat grid: FirstBeat + k * BeatInterval * NoteEvery.
-- To add a song: upload the audio, measure its first beat and tempo, add an entry, then point a rarity
-- at it in ByRarity. Until each rarity has its own music, they all use "Kalye".

local DrumSongs = {}

export type Song = {
	Asset: string, -- rbxassetid://...; "" plays no music (the rhythm game still works)
	Length: number, -- seconds; the loop restarts here
	FirstBeat: number, -- seconds into the loop of the first note
	BeatInterval: number, -- seconds per beat (60 / BPM)
	NoteEvery: number, -- a note every N beats
}

DrumSongs.Songs = {
	-- 152.5 BPM, 13.6 s loop. A note every 2 beats (~0.79 s) keeps it tappable on phones.
	Kalye = {
		Asset = "rbxassetid://135783221089898",
		Length = 13.607,
		FirstBeat = 0.279,
		BeatInterval = 0.3935,
		NoteEvery = 2,
	} :: Song,
}

-- Song played by each drum rarity.
DrumSongs.ByRarity = {
	Common = "Kalye",
	Uncommon = "Kalye",
	Rare = "Kalye",
	Epic = "Kalye",
	Legendary = "Kalye",
	Mythic = "Kalye",
}

local charts: { [string]: { number } } = {}

-- Note times (seconds into the loop) for one pass of the song.
function DrumSongs.Chart(songId: string): { number }
	local cached = charts[songId]
	if cached then
		return cached
	end
	local song = DrumSongs.Songs[songId]
	local chart = {}
	local step = song.BeatInterval * song.NoteEvery
	local t = song.FirstBeat
	while t < song.Length - 0.05 do
		table.insert(chart, t)
		t += step
	end
	charts[songId] = chart
	return chart
end

-- Absolute note n (0-based, counting across loops) → seconds after the session start.
function DrumSongs.NoteTime(songId: string, n: number): number
	local chart = DrumSongs.Chart(songId)
	local loop = n // #chart
	return loop * DrumSongs.Songs[songId].Length + chart[(n % #chart) + 1]
end

return DrumSongs
