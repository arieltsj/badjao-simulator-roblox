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
	-- Cross-legged floor sit holding the sign up in both hands (Studio animation generator, dev account).
	SitAnimationId = "rbxassetid://93999897360192", -- tools/animations/make_beg_sit.py (seamless loop, level shoulders)
	SignMinWidth = 1.05, -- studs: narrowest board that keeps "Pa-limos po" readable
	SignMaxWidth = 1.6,
	SignTilt = 12, -- degrees the top of the sign leans back, toward people standing nearby
	CupDistance = 1.9, -- studs in front of the beggar for the paper cup
	SitHipClearance = 0.25, -- studs: the seat is raised until the lowest hip/leg/foot centre is this far above the ground
}

-- Bukas Pinto: NPCs go in and out of every establishment on a timer, whether or not a player is nearby.
-- Each time one reaches a door (from outside or inside), the first player to open it is rewarded.
Jobs.BukasPinto = {
	CustomerIntervalMin = 12, -- seconds between door events (someone entering or leaving) at one door
	CustomerIntervalMax = 28,
	RecruitRadius = 160, -- an entering customer is the nearest free NPC within this range
	StartInside = 1, -- NPCs already inside each shop when the server starts
	MaxInside = 5, -- shops now have seats, a queue and browse spots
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
	-- Tin-can drumming loop built with IK in Studio (tools/animations): 8 hits per 2 beats, made at
	-- 152.5 BPM and sped up or slowed down to each song's tempo. Its keyframes are named
	-- Hit_<can>_<hand>; the server reads them to put each can head where that hand lands on this avatar.
	AnimationId = "rbxassetid://88503264339827", -- "" = no animation
	AnimationBeat = 60 / 152.5, -- seconds per beat the animation was made at
	CanTilt = 35, -- degrees the can heads lean back toward the player
	-- Reference can heads, relative to the HumanoidRootPart (used if the keyframes can't be loaded).
	Cans = {
		{ Name = "A", Head = Vector3.new(0.30, -0.95, -1.20), Radius = 0.40, Height = 0.95 },
		{ Name = "B", Head = Vector3.new(-0.48, -0.90, -1.08), Radius = 0.32, Height = 0.80 },
		{ Name = "C", Head = Vector3.new(0.95, -1.00, -0.92), Radius = 0.28, Height = 0.70 },
		{ Name = "D", Head = Vector3.new(-0.12, -1.12, -1.42), Radius = 0.30, Height = 0.60 },
	},
}

-- Paying respect at a hero's memorial (parts tagged PayRespect, e.g. Rene's statue in the Plaza):
-- a small gift of coins and Honor, once per cooldown (saved, so rejoining doesn't reset it).
Jobs.PayRespect = {
	Coins = 5,
	CooldownSeconds = 600,
	OfferingSeconds = 180, -- the candle a player lights stays this long
	MaxOfferings = 12,
}

-- Highway traffic: cars loop along the four highway lanes and stop at the junction with the main road
-- (all lights on one cycle: green, yellow, red). Cars waiting at a red light are where windshield wiping
-- happens. Lights are parts tagged Stoplight in the map (facing the traffic they control); lamp heads are
-- added at runtime by Traffic. Stop lines are painted by the map.
Jobs.Traffic = {
	-- One cycle for every stoplight (seconds): green, yellow (the crosswalk ding plays), red.
	Green = 30,
	Yellow = 5,
	Red = 60,
	Speed = 32, -- studs/s cruising
	RoadY = 0.11, -- highway surface
	-- National highway (x = -194), right-hand traffic: southbound (+Z) on the west half, northbound (-Z)
	-- on the east half, two lanes each. Axis = the axis a lane runs along, C = its fixed coordinate on the
	-- other axis. Cars fade in and out inside the tunnels (From/To). Stops = stop lines (painted by the
	-- map, in front of the junction with the main road).
	Lanes = {
		{ Name = "South1", Axis = "Z", C = -213.5, Dir = 1, From = -290, To = 290, Stops = { 56 } },
		{ Name = "South2", Axis = "Z", C = -200.5, Dir = 1, From = -290, To = 290, Stops = { 56 } },
		{ Name = "North1", Axis = "Z", C = -187.5, Dir = -1, From = 290, To = -290, Stops = { 112 } },
		{ Name = "North2", Axis = "Z", C = -174.5, Dir = -1, From = 290, To = -290, Stops = { 112 } },
	},
	CarsPerLane = 4,
	QueueGap = 3, -- studs between the bumpers of cars waiting at a light
	BrakeDistance = 24, -- studs of slowing down before a stop
	PullAwayDistance = 24, -- studs of speeding up after a stop
	DepartStagger = 1.1, -- seconds between cars in a queue pulling away
	RespawnMin = 2, -- seconds a car waits off-screen before coming back
	RespawnMax = 8,
	SpawnClearance = 18, -- studs the lane start must be clear before a car appears
	FadeDistance = 12, -- studs over which cars fade in/out at the lane ends
	DingSound = "rbxassetid://79138466370636", -- crosswalk ding when the lights turn yellow ("ding", Creator Store)
}

-- Windshield wiping (Kotse job, Lv 10, Leveling.Unlocks.WindshieldWiping): hold the Wiper slot on the
-- hotbar, walk up to a car stopped at a red light and hold the prompt. Better wipers wipe faster and earn
-- bigger tips (rarity multiplier); hygiene scales the tip like begging. Each car can be wiped once per stop.
Jobs.Wiping = {
	HoldSeconds = { Common = 3, Uncommon = 2.6, Rare = 2.2, Epic = 1.8, Legendary = 1.5, Mythic = 1.2 },
	TipChance = 0.7,
	CoinsMin = 3,
	CoinsMax = 8,
	XPPerWipe = 30, -- tip or not
	MaxDistance = 12, -- studs from the windshield (server check)
	PromptDistance = 9,
	MinTimeLeft = 0.5, -- the prompt hides this many seconds before the car pulls away
}

-- Security guards at the door of guarded establishments (parts tagged GuardSpot: banks, marts, the mall,
-- the pawnshop, padala). Players below Stats.Hygiene.GuardBlockBelow can't get in: the doorway is solid
-- for them, and anyone that low found inside is walked back out.
Jobs.Guards = {
	WarnRadius = 6, -- studs from the door where a blocked player gets told why
	WarnCooldown = 10, -- seconds between warnings to the same player
	CheckEvery = 0.5,
	EscortDistance = 6, -- studs outside the door where an escorted player is put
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
	WalkSpeed = 7, -- relaxed stroll (players walk at 16)
	WalkAnimSpeedPerStud = 1 / 8, -- the R15 walk cycle matches the ground at about 8 studs/s
	PremiumChance = 0.03,
	MaxPremium = 2, -- per server
	PremiumPayoutMultiplier = 5,
	NextAreaRange = 320, -- next errand is picked from areas whose centre is within this range
	BenchChance = 0.2,
	IndoorChance = 0.2, -- walk into an enterable building (NPCIndoorSpot) and stay a while
	IndoorStay = { Min = 12, Max = 35 }, -- seconds inside before the next errand walks them out
	IdleChance = 0.35, -- after arriving: stand and look around for a few seconds
	-- Compact town (map rework, 2026-12-14; North = -Z, East = +X). About 90 roaming NPCs in all.
	Areas = {
		-- Lv 10 Church & Plaza: the paving (points under roofs and inside props are rejected), the main
		-- road walk and the jeepney stop.
		Plaza = { Min = Vector2.new(-150, -240), Max = Vector2.new(165, 50), Weight = 6, Spawn = 14 },
		PlazaMainWalk = { Min = Vector2.new(-150, 59), Max = Vector2.new(165, 67), Weight = 1.5, Spawn = 2 },
		JeepneyStop = { Min = Vector2.new(-157, -118), Max = Vector2.new(-149, -62), Weight = 1.5, Spawn = 2 },
		-- Lv 15 Commercial: the shop walk, the paseo, the shoppers' parking and JellyBig's terrace.
		CommercialFront = { Min = Vector2.new(-155, 101), Max = Vector2.new(168, 108), Weight = 3, Spawn = 5 },
		CommercialPaseo = { Min = Vector2.new(-150, 141), Max = Vector2.new(55, 152), Weight = 2.5, Spawn = 4 },
		CommercialParking = { Min = Vector2.new(-150, 180), Max = Vector2.new(55, 244), Weight = 1, Spawn = 2 },
		JellyTerrace = { Min = Vector2.new(100, 152), Max = Vector2.new(165, 175), Weight = 1, Spawn = 2 },
		-- Lv 5 Highway & TODA: area A (the barangay compound facing the highway, its parking lot, the
		-- Sari-Sari), the highway walk, the food park, the TODA terminal and the main road walks west of
		-- the junction.
		AreaA = { Min = Vector2.new(-312, -180), Max = Vector2.new(-236, 50), Weight = 2, Spawn = 3 },
		BarangayForecourt = { Min = Vector2.new(-256, -186), Max = Vector2.new(-233, -50), Weight = 1.5, Spawn = 2 },
		BarangayParking = { Min = Vector2.new(-314, -42), Max = Vector2.new(-266, 22), Weight = 0.5, Spawn = 1 },
		HighwayWestWalk = { Min = Vector2.new(-229, -200), Max = Vector2.new(-221, 230), Weight = 1, Spawn = 1 },
		FoodPark = { Min = Vector2.new(-545, 120), Max = Vector2.new(-315, 230), Weight = 4, Spawn = 10 },
		TodaShed = { Min = Vector2.new(-246, 140), Max = Vector2.new(-236, 162), Weight = 1, Spawn = 2 },
		TodaTerminal = { Min = Vector2.new(-300, 110), Max = Vector2.new(-234, 240), Weight = 1, Spawn = 2 },
		MainWalkWest = { Min = Vector2.new(-555, 59), Max = Vector2.new(-235, 67), Weight = 1.5, Spawn = 2 },
		MainWalkWestS = { Min = Vector2.new(-555, 93), Max = Vector2.new(-235, 101), Weight = 1, Spawn = 1 },
		-- Lv 1 Slums: the two eskinitas, the cross lanes, the starter corner and the dump. Points under a
		-- house roof are rejected, so NPCs stay outside homes.
		SlumsAlleyA = { Min = Vector2.new(-517, -160), Max = Vector2.new(-509, 55), Weight = 1, Spawn = 2 },
		SlumsAlleyB = { Min = Vector2.new(-441, -160), Max = Vector2.new(-433, 55), Weight = 1, Spawn = 2 },
		SlumsLaneN = { Min = Vector2.new(-555, -161), Max = Vector2.new(-340, -153), Weight = 1, Spawn = 1 },
		SlumsLaneS = { Min = Vector2.new(-555, -25), Max = Vector2.new(-340, -17), Weight = 1, Spawn = 1 },
		StarterCorner = { Min = Vector2.new(-555, -14), Max = Vector2.new(-345, 55), Weight = 2, Spawn = 3 },
		Tambakan = { Min = Vector2.new(-520, -240), Max = Vector2.new(-360, -175), Weight = 1, Spawn = 2 },
		-- Lv 20 Business District: the avenue walks, the stage plaza and park, the street walks, the tower
		-- fronts and gardens.
		BizAveWest = { Min = Vector2.new(331, -240), Max = Vector2.new(337, 240), Weight = 1.5, Spawn = 2 },
		BizAveEast = { Min = Vector2.new(363, -240), Max = Vector2.new(369, 240), Weight = 1.5, Spawn = 2 },
		BizStagePlaza = { Min = Vector2.new(250, -60), Max = Vector2.new(325, 55), Weight = 3, Spawn = 5 },
		BizPark = { Min = Vector2.new(220, -98), Max = Vector2.new(328, -66), Weight = 1.5, Spawn = 2 },
		BizSideStN = { Min = Vector2.new(240, -139), Max = Vector2.new(476, -133), Weight = 1, Spawn = 2 },
		BizSideStS = { Min = Vector2.new(240, -107), Max = Vector2.new(476, -101), Weight = 1, Spawn = 1 },
		BizMainN = { Min = Vector2.new(225, 59), Max = Vector2.new(476, 67), Weight = 1, Spawn = 2 },
		BizMainS = { Min = Vector2.new(225, 93), Max = Vector2.new(476, 101), Weight = 1, Spawn = 1 },
		BizSkyline = { Min = Vector2.new(400, -170), Max = Vector2.new(450, -150), Weight = 1, Spawn = 1 },
		BizHotelFront = { Min = Vector2.new(250, 104), Max = Vector2.new(300, 120), Weight = 1, Spawn = 2 },
		BizGardens = { Min = Vector2.new(375, 110), Max = Vector2.new(470, 138), Weight = 1, Spawn = 1 },
	},
	-- NPCs with a role keep to their own area, wear their own outfit (NPCAvatars models with a matching
	-- Role attribute) and are never borrowed by jobs or drum crowds.
	Roles = {
		-- priests: 3 at the Simbahan in the Plaza (the nave and the patio in front of it).
		Priest = {
			Count = 3,
			Areas = {
				{ Min = Vector2.new(-112, -220), Max = Vector2.new(-64, -140), Count = 3 },
			},
		},
	},
}

-- Crime: the "bad" side of Honor (Honor changes are in Stats.Honor.Changes). Stolen coins always go to the
-- thief, never onto the ground (user ruling). Pickpocketing and stealing unlock at Leveling.Unlocks.Pickpocket.
Jobs.Crime = {
	Pickpocket = {
		HoldSeconds = 1,
		PromptDistance = 5,
		MaxDistance = 8,
		ChanceBehind = 0.65, -- standing behind the NPC
		ChanceFront = 0.35,
		CoinsMin = 2,
		CoinsMax = 8,
		PremiumMultiplier = 2,
		PlayerCooldown = 8,
		NPCCooldown = 180, -- the same NPC can't be tried again for this long
		Lines = { "Magnanakaw! Thief!", "Hoy! My wallet!", "Saklolo! Pickpocket!" },
	},
	-- Stealing from a fainted (Gutom) player. Not inside a SafeZone (homes, shops, the Plaza).
	StealKnockedOut = {
		HoldSeconds = 3,
		MaxDistance = 10,
		Share = 0.2, -- of the victim's carried coins (the Bank at home is always safe)
		Min = 1,
		Max = 30,
	},
	-- Wanted: police chase you for this many seconds (see Jobs.Police). A successful pickpocket only makes
	-- you wanted if a police officer within WitnessRadius sees it.
	Wanted = { PickpocketCaught = 60, PickpocketSeen = 60, StealKnockedOut = 90, SpitPolice = 45, WitnessRadius = 35 },
	Spit = {
		Cooldown = 3,
		Range = 10, -- an NPC in front of you within this distance reacts
		Lines = { "Kadiri! Gross!", "Bastos! How rude!", "Yuck! Ano ba?!" },
		NPCHonorCooldown = 20, -- the same NPC only costs Honor once in this window
	},
}

-- Police officers patrol the busy districts and chase Wanted players (Jobs.Crime.Wanted). Players walk at 16
-- and sprint at 24, so sprinting gets away (at a Hunger cost). Police never enter SafeZones after you.
-- A catch takes back the coins stolen while Wanted (up to what you carry) and holds you for DetainSeconds.
Jobs.Police = {
	Count = 4,
	Areas = {
		"Plaza", "PlazaMainWalk", "JeepneyStop", "CommercialFront", "CommercialPaseo", "AreaA", "FoodPark",
		"BizAveWest", "BizStagePlaza", "BizMainN",
	},
	-- Police never patrol or chase in the slums (map rework ruling): a chase ends when the player crosses in,
	-- and nobody is sent after a Wanted player standing there. XZ rectangles like the NPC areas.
	NoChaseZones = {
		{ Min = Vector2.new(-560, -250), Max = Vector2.new(-337, 58) },
	},
	NoChaseLines = { "Tsk. Hindi na ako papasok diyan.", "Bahala ka na. Next time!" },
	PatrolSpeed = 9,
	ChaseSpeed = 19,
	SightRadius = 70, -- starts a chase when a Wanted player is this close
	GiveUpDistance = 110,
	ChaseMaxSeconds = 45,
	CatchDistance = 4.5,
	DetainSeconds = 10,
	ChaseLines = { "Hoy! Tigil! Stop right there!", "Pulis! Stop!", "Hindi ka makakatakas! You can't run!" },
	CatchLines = { "Huli ka! Gotcha!", "Akin na 'yan. Give it back.", "Tapos ang laro. Game over." },
	SpitLines = { "Bastos! You're coming with me!", "Spitting at police? Huli ka!" },
}

return Jobs
