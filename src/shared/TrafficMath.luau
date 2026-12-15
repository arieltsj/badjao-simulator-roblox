--!strict
-- Shared traffic timing, so the server (car planning, wipe checks) and the client (lamp colours, car
-- animation) agree without sending per-frame updates.
--
-- Lights: every stoplight runs the same cycle from the Traffic folder's Epoch attribute (server time):
-- [0, Green) green, [Green, Green + Yellow) yellow, then red until the cycle ends.
-- Cars: each car's current motion is one segment, X0 -> X1 between server times T0 and T1, with an
-- easing kind (0 = steady, 1 = slowing to a stop, 2 = speeding up from a stop).

local Jobs = require(script.Parent.GameData.Jobs)

local cfg = Jobs.Traffic

local TrafficMath = {}

TrafficMath.Cycle = cfg.Green + cfg.Yellow + cfg.Red

export type LightState = "Green" | "Yellow" | "Red"

-- State of the lights at server time t, and the index of the cycle t falls in.
function TrafficMath.Light(t: number, epoch: number): (LightState, number)
	local rel = t - epoch
	local index = math.floor(rel / TrafficMath.Cycle)
	local u = rel - index * TrafficMath.Cycle
	if u < cfg.Green then
		return "Green", index
	elseif u < cfg.Green + cfg.Yellow then
		return "Yellow", index
	end
	return "Red", index
end

-- Server time when cycle `index` turns green.
function TrafficMath.GreenStart(index: number, epoch: number): number
	return epoch + index * TrafficMath.Cycle
end

TrafficMath.Ease = { Steady = 0, Stop = 1, Start = 2 }

-- Fraction of the distance covered at fraction u of the time.
function TrafficMath.Progress(u: number, ease: number): number
	u = math.clamp(u, 0, 1)
	if ease == 1 then
		return 1 - (1 - u) * (1 - u) -- full speed at the start, zero at the end
	elseif ease == 2 then
		return u * u -- zero speed at the start, full speed at the end
	end
	return u
end

-- How long a segment of `distance` studs takes at cruising speed `speed` (eased segments take twice as
-- long, so the speed where they join a steady segment matches).
function TrafficMath.Duration(distance: number, speed: number, ease: number): number
	local d = math.abs(distance) / speed
	return if ease == 0 then d else 2 * d
end

function TrafficMath.X(x0: number, x1: number, t0: number, t1: number, ease: number, t: number): number
	if t1 <= t0 then
		return x1
	end
	return x0 + (x1 - x0) * TrafficMath.Progress((t - t0) / (t1 - t0), ease)
end

return TrafficMath
