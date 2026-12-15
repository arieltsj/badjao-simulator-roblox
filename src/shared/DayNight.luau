--!strict
-- Day-night cycle (map rework step 9). The server sets the workspace attribute DayEpoch: the server
-- time (workspace:GetServerTimeNow()) at 06:00 of day 0. Everyone computes the same time of day from
-- it, so clients stay in sync with nothing sent per frame (the same idea as TrafficMath).
--
-- A day is 24 real minutes: 06:00-18:00 takes 16 minutes, 18:00-06:00 takes 8.
-- The look comes from keyframes (Lighting, its Atmosphere and the GoldenHour colour correction)
-- blended by time of day; 17:30 is the original fixed golden-hour look.

local DayNight = {}

DayNight.DaySeconds = 16 * 60 -- 06:00 -> 18:00
DayNight.NightSeconds = 8 * 60 -- 18:00 -> 06:00
DayNight.CycleSeconds = DayNight.DaySeconds + DayNight.NightSeconds
DayNight.StartClock = 9 -- time of day when a server starts
DayNight.LightsOn = 18.2 -- outdoor lights (street lamps, string lights, lit signs) switch on...
DayNight.LightsOff = 6.2 -- ...and off

-- Seconds since 06:00 -> time of day (0..24).
function DayNight.ClockFromPhase(phase: number): number
	phase %= DayNight.CycleSeconds
	if phase < DayNight.DaySeconds then
		return 6 + 12 * phase / DayNight.DaySeconds
	end
	return (18 + 12 * (phase - DayNight.DaySeconds) / DayNight.NightSeconds) % 24
end

-- Time of day -> seconds since 06:00.
function DayNight.PhaseFromClock(clock: number): number
	clock %= 24
	if clock >= 6 and clock < 18 then
		return (clock - 6) / 12 * DayNight.DaySeconds
	end
	local sinceDusk = (clock - 18) % 24
	return DayNight.DaySeconds + sinceDusk / 12 * DayNight.NightSeconds
end

-- The current time of day (0..24), or StartClock before the server has set the epoch.
function DayNight.Clock(now: number?): number
	local epoch = workspace:GetAttribute("DayEpoch")
	if type(epoch) ~= "number" then
		return DayNight.StartClock
	end
	return DayNight.ClockFromPhase((now or workspace:GetServerTimeNow()) - epoch)
end

function DayNight.IsNight(clock: number): boolean
	return clock >= DayNight.LightsOn or clock < DayNight.LightsOff
end

------------------------------------------------------------------ Look

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

export type Look = {
	Brightness: number,
	Exposure: number,
	Ambient: Color3,
	Outdoor: Color3,
	ShiftTop: Color3,
	ShiftBottom: Color3,
	AtmDensity: number,
	AtmHaze: number,
	AtmGlare: number,
	AtmColor: Color3,
	AtmDecay: Color3,
	CCBrightness: number,
	CCContrast: number,
	CCSaturation: number,
	CCTint: Color3,
}

local NIGHT: Look = {
	Brightness = 1, Exposure = 0.35,
	Ambient = rgb(70, 75, 105), Outdoor = rgb(85, 95, 135), ShiftTop = rgb(130, 150, 210), ShiftBottom = rgb(30, 30, 55),
	AtmDensity = 0.3, AtmHaze = 0.8, AtmGlare = 0, AtmColor = rgb(80, 95, 140), AtmDecay = rgb(35, 40, 80),
	CCBrightness = 0.03, CCContrast = 0.08, CCSaturation = 0, CCTint = rgb(215, 225, 255),
}
local SUNRISE: Look = {
	Brightness = 1.8, Exposure = 0.1,
	Ambient = rgb(90, 80, 95), Outdoor = rgb(130, 115, 130), ShiftTop = rgb(255, 180, 160), ShiftBottom = rgb(50, 40, 60),
	AtmDensity = 0.33, AtmHaze = 2, AtmGlare = 0.3, AtmColor = rgb(245, 175, 170), AtmDecay = rgb(130, 100, 160),
	CCBrightness = 0.02, CCContrast = 0.05, CCSaturation = 0.1, CCTint = rgb(255, 228, 225),
}
local DAY: Look = {
	Brightness = 3, Exposure = 0,
	Ambient = rgb(110, 108, 105), Outdoor = rgb(150, 148, 145), ShiftTop = rgb(255, 245, 230), ShiftBottom = rgb(70, 60, 55),
	AtmDensity = 0.28, AtmHaze = 1.2, AtmGlare = 0.1, AtmColor = rgb(205, 220, 240), AtmDecay = rgb(110, 135, 175),
	CCBrightness = 0.02, CCContrast = 0.06, CCSaturation = 0.15, CCTint = rgb(255, 252, 248),
}
-- the original fixed golden-hour settings (2026-12-11)
local GOLDEN: Look = {
	Brightness = 2.6, Exposure = 0.05,
	Ambient = rgb(95, 75, 70), Outdoor = rgb(135, 110, 105), ShiftTop = rgb(255, 190, 130), ShiftBottom = rgb(60, 40, 50),
	AtmDensity = 0.3, AtmHaze = 2.3, AtmGlare = 0.35, AtmColor = rgb(250, 180, 135), AtmDecay = rgb(120, 95, 140),
	CCBrightness = 0.02, CCContrast = 0.05, CCSaturation = 0.12, CCTint = rgb(255, 236, 215),
}
local DUSK: Look = {
	Brightness = 1.2, Exposure = 0.2,
	Ambient = rgb(80, 70, 100), Outdoor = rgb(110, 95, 130), ShiftTop = rgb(200, 140, 170), ShiftBottom = rgb(40, 30, 60),
	AtmDensity = 0.32, AtmHaze = 1.8, AtmGlare = 0.15, AtmColor = rgb(170, 130, 170), AtmDecay = rgb(70, 60, 120),
	CCBrightness = 0.02, CCContrast = 0.06, CCSaturation = 0.08, CCTint = rgb(235, 220, 245),
}

-- { time of day, look }, in order; the cycle wraps from the last back to the first.
DayNight.Keyframes = {
	{ 4.6, NIGHT },
	{ 6.3, SUNRISE },
	{ 8.5, DAY },
	{ 15.5, DAY },
	{ 17.5, GOLDEN },
	{ 18.6, DUSK },
	{ 20, NIGHT },
}

local function blend(a: Look, b: Look, t: number): Look
	local out = {}
	for key, va in a :: any do
		local vb = (b :: any)[key]
		out[key] = if typeof(va) == "Color3" then va:Lerp(vb, t) else va + (vb - va) * t
	end
	return out :: any
end

function DayNight.LookAt(clock: number): Look
	local keys = DayNight.Keyframes
	clock %= 24
	for i = 1, #keys do
		local a, b = keys[i], keys[i % #keys + 1]
		local t0, t1 = a[1], b[1]
		if t1 <= t0 then
			t1 += 24
		end
		local c = if clock < t0 then clock + 24 else clock
		if c >= t0 and c <= t1 then
			-- smoothstep, so the changes ease in and out
			local t = (c - t0) / (t1 - t0)
			return blend(a[2], b[2], t * t * (3 - 2 * t))
		end
	end
	return keys[1][2]
end

-- Applies the look and the sun position for `clock` to Lighting (client side; also works in Edit
-- mode for previews).
function DayNight.Apply(lighting: Lighting, clock: number)
	local look = DayNight.LookAt(clock)
	lighting.ClockTime = clock
	lighting.Brightness = look.Brightness
	lighting.ExposureCompensation = look.Exposure
	lighting.Ambient = look.Ambient
	lighting.OutdoorAmbient = look.Outdoor
	lighting.ColorShift_Top = look.ShiftTop
	lighting.ColorShift_Bottom = look.ShiftBottom
	local atm = lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		atm.Density = look.AtmDensity
		atm.Haze = look.AtmHaze
		atm.Glare = look.AtmGlare
		atm.Color = look.AtmColor
		atm.Decay = look.AtmDecay
	end
	local cc = lighting:FindFirstChild("GoldenHour")
	if cc and cc:IsA("ColorCorrectionEffect") then
		cc.Brightness = look.CCBrightness
		cc.Contrast = look.CCContrast
		cc.Saturation = look.CCSaturation
		cc.TintColor = look.CCTint
	end
end

return DayNight
