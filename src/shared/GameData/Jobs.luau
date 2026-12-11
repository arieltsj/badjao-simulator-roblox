--!strict
-- Job tuning (GDD: Jobs, NPCs). Playtest starting values.

local Jobs = {}

-- Raised from the GDD (8%, 1-5 coins, 10 XP) after a playtest measured ~3 coins/min and ~40 min to Lv 3.
-- These values target ~8 coins/min and Lv 3 in ~10 min (GDD session target).
-- Begging happens anywhere inside the BeggingZone (the Plaza). Passing NPCs that decide to give walk up
-- to the beggar, so players can see who is giving. Every beggar rolls on their own: begging in a group
-- never earns less.
Jobs.Begging = {
	NoticeRadius = 40, -- studs: a walking NPC this close to a beggar may decide to walk over and give
	DropChancePerPass = 0.45, -- per noticing NPC, before sign and mood modifiers (capped at 90%)
	RepassSeconds = 15, -- the same NPC can roll for the same player again after this
	GroupRadius = 8, -- after giving, the NPC also rolls for other beggars this close (group begging)
	MinSpacing = 2.5, -- studs between two beggars' seats
	CoinsMin = 2,
	CoinsMax = 6,
	XPPerDrop = 25, -- Step 7 gate: Lv 3 (382 XP) in about 16 drops, ~5 min of begging
}

-- Bukas Pinto: NPCs go in and out of every establishment on a timer, whether or not a player is nearby.
-- Each time one reaches a door (from outside or inside), the first player to open it is rewarded.
Jobs.BukasPinto = {
	CustomerIntervalMin = 12, -- seconds between door events (someone entering or leaving) at one door
	CustomerIntervalMax = 28,
	RecruitRadius = 160, -- an entering customer is the nearest free NPC within this range
	StartInside = 1, -- NPCs already inside each shop when the server starts
	MaxInside = 3,
	DwellMin = 15, -- seconds a customer stays inside
	DwellMax = 45,
	WindowOpensAt = 6, -- studs from the door when the prompt appears
	WindowSeconds = 3, -- how long the prompt stays up
	ExtendRadius = 40, -- a Lv 3+ player this close keeps the prompt up longer (they're on their way)
	ExtendMaxSeconds = 6, -- extra seconds at most
	LeaveNoticeSeconds = 4, -- a leaving customer's "coming out" marker shows this long before they reach the door
	AnnounceRadius = 30, -- an entering customer this close to the door shows the door's "coming in" marker
	TipChance = 0.40,
	TipMin = 2,
	TipMax = 10,
	XP = 15, -- per door opened, tip or not
	Honor = 1,
}

-- Street drums: playable anywhere on the map (the game's main draw). Tap on the beat; every ComboSize
-- hits in a row, someone in the crowd tosses coins. Nearby NPCs walk over and gather into a crowd,
-- bigger with better drums. Coins scale with how full the crowd is.
Jobs.StreetDrums = {
	ComboSize = 20, -- hits in a row per payout (~16 s at one note per 0.79 s)
	CoinsMin = 3,
	CoinsMax = 15,
	XPPerCombo = 20,
	EmptyCrowdShare = 0.4, -- share of the payout with one watcher; a full crowd pays 100%
	CrowdBase = 4, -- max crowd size with a Common drum; times the drum's rarity multiplier
	RecruitRadius = 90, -- studs: free NPCs this close may walk over to watch
	RecruitEvery = 3, -- seconds between recruiting attempts
	CrowdDistance = 10, -- studs from the drummer to the crowd ring
	HitWindow = 0.35, -- seconds either side of a note the server accepts (covers ping)
	LeadIn = 1.5, -- seconds from pressing play to the music starting
	MoveToStop = 0.4, -- seconds of walking input that stop the drums
	AnimationId = "rbxassetid://138536366328529", -- AI-generated drumming loop; "" = no animation
}

Jobs.Scavenging = {
	CooldownSeconds = 180, -- per can, per player
	XP = 5,
	-- Loot weights. Tambakan cans use TambakanLoot (better coins, higher box chance).
	Loot = {
		{ Kind = "Food", Id = "RottenBread", Weight = 45 },
		{ Kind = "Food", Id = "Pagpag", Weight = 15 },
		{ Kind = "Coins", Min = 1, Max = 6, Weight = 30 },
		{ Kind = "Box", Id = "Basura", Weight = 2 },
		{ Kind = "Nothing", Weight = 8 },
	},
	TambakanLoot = {
		{ Kind = "Food", Id = "RottenBread", Weight = 35 },
		{ Kind = "Food", Id = "Pagpag", Weight = 15 },
		{ Kind = "Coins", Min = 3, Max = 12, Weight = 38 },
		{ Kind = "Box", Id = "Basura", Weight = 4 },
		{ Kind = "Nothing", Weight = 8 },
	},
}

-- Roaming NPCs run errands: stroll to a spot in a nearby area, sit on a bench, look around, or go into a
-- shop (Bukas Pinto). Areas are XZ rectangles: { Min = Vector2, Max = Vector2 }.
Jobs.NPC = {
	WalkSpeed = 5.5, -- relaxed stroll (players walk at 16)
	WalkAnimSpeedPerStud = 1 / 12, -- walk animation speed per stud/s, so feet match the ground
	PremiumChance = 0.03,
	MaxPremium = 2, -- per server
	PremiumPayoutMultiplier = 5,
	NextAreaRange = 320, -- next errand is picked from areas whose centre is within this range
	BenchChance = 0.2,
	IdleChance = 0.35, -- after arriving: stand and look around for a few seconds
	Areas = {
		Plaza = { Min = Vector2.new(-160, -110), Max = Vector2.new(160, 160), Weight = 6, Spawn = 16 },
		PlazaSidewalks = { Min = Vector2.new(-178, -178), Max = Vector2.new(178, -172), Weight = 1, Spawn = 2 },
		CommercialFront = { Min = Vector2.new(-170, -248), Max = Vector2.new(170, -230), Weight = 3, Spawn = 5 },
		CommercialWest = { Min = Vector2.new(-176, -545), Max = Vector2.new(-170, -320), Weight = 1.5, Spawn = 3 },
		CommercialEast = { Min = Vector2.new(170, -545), Max = Vector2.new(176, -320), Weight = 1.5, Spawn = 3 },
		PalengkeNorth = { Min = Vector2.new(270, -80), Max = Vector2.new(530, -70), Weight = 2, Spawn = 4 },
		PalengkeSouth = { Min = Vector2.new(270, 60), Max = Vector2.new(530, 70), Weight = 2, Spawn = 4 },
	},
}

return Jobs
