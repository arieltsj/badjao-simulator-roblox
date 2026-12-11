--!strict
-- Leveling from the GDD: XP for next level = 100 * level^1.5, cap 50.

local Leveling = {}

Leveling.MaxLevel = 50

function Leveling.XPToNext(level: number): number
	return math.floor(100 * level ^ 1.5)
end

-- Feature unlock levels. Code checks these by key, so renaming a key is a breaking change.
Leveling.Unlocks = {
	Begging = 1,
	StreetDrums = 1,
	Scavenging = 1,
	BukasPinto = 3,
	Pickpocket = 5,
	PalengkeBegging = 8,
	WindshieldWiping = 10,
	JeepneyDrums = 15,
	BusinessDistrict = 20,
	JeepneySobre = 25,
}

-- Cosmetic rewards at milestone levels (filled in later).
Leveling.Milestones = { 30, 40, 50 }

return Leveling
