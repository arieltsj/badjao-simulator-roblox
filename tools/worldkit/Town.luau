-- Compact town (map rework, 2026-12-14, layout v3 from the user's "level-based zone progression" sketch).
-- Build-time only, like City.
--   local Town = require(game.ServerStorage.WorldKit.Town)
--   Town.shell()   -- ground, walls, rivers, roads with tunnels, bridges, footbridge, zone markers
--
-- Directions: North = -Z, East = +X (seen from above with north up, east is on the right, like a normal
-- map and the sketch; note City.luau used North = +Z). Ground top is y = 0.
--
--  ilog  Lv1 SLUMS     Lv5 HWY & TODA        Lv10 CHURCH & PLAZA      river  Lv20 BUSINESS
--  x-600 -560   -337   brgy rd  hwy(-194)  -158                 170 215    (avenue x 350)  480
--   |~~|  plots,      |  (A) Barangay  ||   | church, court,        |~~|  towers  |  |  tunnel
--   |~~|  eskinita    |  Hall of Fame, ||   | fountain, stalls      |==| footbridge (z -120) == street
--   |~~|             |  Sari-Sari     |==|== footbridge (z -20)  |~~|          |  |
--   |~~|=============|================|==+===|=== main road (z 80) =|==|== bridge =+==|== tunnel
--   |~~|  (B) FOOD PARK (cheap food)   ||   | Lv15 COMMERCIAL       |~~|  stage,  |  |
--   |~~|              TODA terminal -> ||   | + VIP parking         |~~|  parking |  |
--
-- Zone levels are labels only (no gates). Cars drive on the right: southbound (+Z) on the west half
-- of the highway, northbound (-Z) on the east half; eastbound on the south half of the main road.
-- Everything goes into workspace.Map.Infra and workspace.Map.Zones; rebuilding replaces them.

local B = require(script.Parent.BuildKit)
local K, C = B.K, B.C
local box = B.box

local Town = {}

local L = {
	Z0 = -250, Z1 = 250, X1 = 480,
	WestRiver = { X0 = -600, X1 = -560, FarBank = -624 },
	EastRiver = { X0 = 170, X1 = 215 },
	SlumsX1 = -337,
	-- Barangay road (the old TODA frontage road): north from the main road at x = -324, then a
	-- right-hand curve into the highway. Area A between it and the highway holds the Barangay Hall
	-- (Hall of Fame) and the Sari-Sari box shop; the TODA terminal is by the food park (area B).
	Toda = { X = -324, Road = 14, Walk = 6, TopZ = -190, R = 40 },
	Hwy = { X = -194, Road = 52, Walk = 10 },
	Main = { Z = 80, Road = 24, Walk = 10, Park = 8 }, -- the parking lane is on the commercial side only
	Biz = { AveX = 350, StreetZ = -120, Road = 24, Walk = 8 },
	Footbridge = { Z = -20, Deck = 20, Width = 12 }, -- widened from 9 (user, 2026-12-15)
	RiverWalk = { Z = -120, W = 12 }, -- flat footbridge over the east river, in line with the business street
	Bay = { Z0 = -120, Z1 = -60, W = 10 }, -- jeepney stop on the highway's east (Plaza) curb
	Wall = { H = 32, T = 4 },
	Tunnel = { H = 18, Depth = 44 },
}
Town.L = L

local hw, mr, bz = L.Hwy, L.Main, L.Biz
local HALF = hw.Road / 2 -- 26
local HWY_X0, HWY_X1 = hw.X - HALF, hw.X + HALF -- -220, -168
local WEST_EDGE, EAST_EDGE = HWY_X0 - hw.Walk, HWY_X1 + hw.Walk -- -230, -158
local MZ = mr.Z
local MAIN_Z0, MAIN_Z1 = MZ - mr.Road / 2, MZ + mr.Road / 2 -- 68, 92 (driving lanes)
local PARK_Z1 = MAIN_Z1 + mr.Park -- 100 (parking lane, Plaza/Commercial stretch only)
local RIV0, RIV1 = L.EastRiver.X0, L.EastRiver.X1
local AVE_X0, AVE_X1 = bz.AveX - bz.Road / 2, bz.AveX + bz.Road / 2 -- 338, 362
local ST_Z0, ST_Z1 = bz.StreetZ - bz.Road / 2, bz.StreetZ + bz.Road / 2 -- -132, -108
local TODA_X0, TODA_X1 = L.Toda.X - L.Toda.Road / 2, L.Toda.X + L.Toda.Road / 2 -- -331, -317
local MERGE_Z = L.Toda.TopZ - L.Toda.R -- -230: where the frontage road meets the highway

-- Zone rectangles { x0, x1, z0, z1 }, used for the DistrictZone markers. `Level` is a label only.
-- Rectangles may overlap: the smallest one containing a point wins (FoodPark inside Highway's row).
Town.Zones = {
	Slums = { L.WestRiver.X1, L.SlumsX1, L.Z0, MZ - mr.Road / 2 - mr.Walk, Level = 1, Title = "Slums & Player Plots" },
	Highway = { L.WestRiver.X1, EAST_EDGE, L.Z0, L.Z1, Level = 5, Title = "National Highway & Barangay Hall" },
	FoodPark = { L.WestRiver.X1, WEST_EDGE, MZ + mr.Road / 2 + mr.Walk, L.Z1, Level = 5, Title = "Food Park & TODA Terminal" },
	Plaza = { EAST_EDGE, RIV0, L.Z0, MZ, Level = 10, Title = "Church & Event Plaza" },
	Commercial = { EAST_EDGE, RIV0, MZ, L.Z1, Level = 15, Title = "Commercial Strip & VIP Parking" },
	Business = { RIV0, L.X1, L.Z0, L.Z1, Level = 20, Title = "Business District" },
}

local WHITE = Color3.fromRGB(245, 245, 245)
local YELLOW = Color3.fromRGB(240, 200, 60)
local WALL_COLOR = Color3.fromRGB(214, 200, 178)
local UP = Vector3.yAxis

------------------------------------------------------------------ helpers

local function folder(parent, name)
	local f = parent:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function fresh(parent, name)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Frame at `pos` whose local X runs along a street and whose -Z faces `toStreet` (BuildKit's
-- sidewalk/road convention).
local function frame(pos: Vector3, toStreet: Vector3)
	local z = -toStreet.Unit
	return CFrame.fromMatrix(pos, UP:Cross(z), UP, z)
end
Town.frame = frame

local function flat(parent, cf, size, color, name)
	return box(parent, cf, size, color, nil, { CanCollide = false, CastShadow = false, Name = name or "Paint" })
end

-- Zebra crossing centred at `c`; pedestrians walk along `across` for `len` studs; stripes are `w` long.
local function zebra(parent, c: Vector3, across: Vector3, len: number, w: number)
	local cf = CFrame.lookAt(c, c + across)
	local t = -len / 2 + 1.5
	while t <= len / 2 - 1 do
		flat(parent, cf * CFrame.new(0, 0, -t), Vector3.new(w, 0.05, 2), WHITE, "Zebra")
		t += 3.5
	end
end
Town.zebra = zebra

local function stopLine(parent, pos: Vector3, size: Vector3, dir: string)
	local p = box(parent, CFrame.new(pos.X, 0.13, pos.Z), size, WHITE, nil, { CanCollide = false, CastShadow = false, Name = "StopLine" })
	p:SetAttribute("Dir", dir)
	return p
end

local function invisibleWall(parent, cf, size, name)
	return box(parent, cf, size, Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanQuery = false, CanTouch = false, CastShadow = false, Name = name or "Barrier",
	})
end

-- Sub-intervals of [s0, s1] that avoid the `gaps` ({ {a, b}, ... }).
local function ranges(s0: number, s1: number, gaps)
	local cuts = {}
	for _, g in gaps or {} do
		table.insert(cuts, g)
	end
	table.sort(cuts, function(a, b)
		return a[1] < b[1]
	end)
	local out, cur = {}, s0
	for _, g in cuts do
		if g[1] > cur then
			table.insert(out, { cur, math.min(g[1], s1) })
		end
		cur = math.max(cur, g[2])
	end
	if cur < s1 then
		table.insert(out, { cur, s1 })
	end
	return out
end

-- Perimeter wall from a to b (XZ), with optional gaps measured along the wall.
local function perimeterWall(parent, a: Vector3, b: Vector3, gaps)
	local W = L.Wall
	local dir = (b - a).Unit
	for _, r in ranges(0, (b - a).Magnitude, gaps) do
		local s0, s1 = r[1], r[2]
		local mid = a + dir * ((s0 + s1) / 2)
		local cf = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.pi / 2, 0) -- local X along the wall
		box(parent, cf * CFrame.new(0, W.H / 2, 0), Vector3.new(s1 - s0, W.H, W.T), WALL_COLOR, Enum.Material.Concrete, { Name = "Wall" })
		box(parent, cf * CFrame.new(0, 1.5, 0), Vector3.new(s1 - s0, 3, W.T + 0.6), Color3.fromRGB(150, 140, 125), Enum.Material.Concrete, { Name = "WallBase" })
		box(parent, cf * CFrame.new(0, W.H + 0.5, 0), Vector3.new(s1 - s0, 1, W.T + 1), Color3.fromRGB(235, 225, 205), Enum.Material.Concrete, { Name = "WallCap" })
		invisibleWall(parent, cf * CFrame.new(0, W.H + 30, 0), Vector3.new(s1 - s0, 60, W.T), "WallCapBarrier")
		-- pilasters every 24 studs so the long wall doesn't read as one flat slab
		local s = s0 + 12
		while s < s1 - 6 do
			local p = a + dir * s
			local pcf = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, math.pi / 2, 0)
			box(parent, pcf * CFrame.new(0, W.H / 2, 0), Vector3.new(2.4, W.H, W.T + 1.4), Color3.fromRGB(200, 186, 164), Enum.Material.Concrete, { Name = "Pilaster" })
			s += 24
		end
	end
end

-- Tunnel mouth in a perimeter wall: `mouth` = road centre on the wall's centre line, `out` = the
-- way out of the map. Builds the wall above the opening, a dark tube and a player barrier.
local function tunnel(parent, mouth: Vector3, out: Vector3, span: number)
	local W, T = L.Wall, L.Tunnel
	local cf = CFrame.lookAt(mouth, mouth + out) -- local -Z = outward, +Z = into the map
	local grey = Color3.fromRGB(90, 90, 95)
	box(parent, cf * CFrame.new(0, (T.H + W.H) / 2, 0), Vector3.new(span, W.H - T.H, W.T), WALL_COLOR, Enum.Material.Concrete, { Name = "TunnelHead" })
	box(parent, cf * CFrame.new(0, T.H - 0.6, W.T / 2 + 0.3), Vector3.new(span + 2, 1.2, 0.8), Color3.fromRGB(240, 190, 40), nil, { Name = "TunnelStripe" })
	for _, sx in { -1, 1 } do
		box(parent, cf * CFrame.new(sx * (span / 2 + 1), T.H / 2, -T.Depth / 2), Vector3.new(2, T.H, T.Depth), grey, Enum.Material.Concrete, { Name = "TunnelWall" })
	end
	box(parent, cf * CFrame.new(0, T.H + 1, -T.Depth / 2), Vector3.new(span + 4, 2, T.Depth), grey, Enum.Material.Concrete, { Name = "TunnelRoof" })
	box(parent, cf * CFrame.new(0, T.H / 2, -T.Depth), Vector3.new(span, T.H, 1), Color3.fromRGB(12, 12, 14), nil, { Name = "TunnelDark" })
	invisibleWall(parent, cf * CFrame.new(0, T.H / 2, -2), Vector3.new(span, T.H, 1), "TunnelBarrier")
end

------------------------------------------------------------------ polyline roads

-- Normal to the left of travel direction d (for a road heading south, that's east).
local function leftOf(d: Vector3)
	return Vector3.new(d.Z, 0, -d.X)
end

local function vertexLeft(pts, i: number)
	local d0 = if i > 1 then (pts[i] - pts[i - 1]).Unit else (pts[2] - pts[1]).Unit
	local d1 = if i < #pts then (pts[i + 1] - pts[i]).Unit else d0
	local e = leftOf((d0 + d1).Unit)
	return e / e:Dot(leftOf(d1)) -- stretch so offset strips keep their width through a bend
end

local function polyRoad(parent, pts, width: number, name: string?)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		local extra = if len < 20 then 1.6 else 0 -- curve pieces overlap a little...
		local y = -0.4 + (i % 2) * 0.012 -- ...at staggered heights so the overlaps don't flicker
		box(parent, CFrame.lookAt((a + b) / 2 + UP * y, b + UP * y), Vector3.new(width, 1, len + extra), C.Asphalt, Enum.Material.Asphalt, { Name = name or "Road" })
	end
end

-- Solid line `offset` studs to the left of the centre, skipping pieces where skip(pos) is true.
local function polyLine(parent, pts, offset: number, color, width: number, name: string, skip)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		local d = (b - a) / len
		local e = leftOf(d)
		local extra = if len < 20 then 0.35 else 0
		local function run(s0, s1)
			if s1 - s0 > 0.5 then
				local p0 = a + d * s0 + e * offset + UP * 0.12
				local p1 = a + d * s1 + e * offset + UP * 0.12
				flat(parent, CFrame.lookAt((p0 + p1) / 2, p1), Vector3.new(width, 0.05, s1 - s0 + extra), color, name)
			end
		end
		local n = math.max(1, math.ceil(len / 4))
		local start = nil
		for k = 0, n - 1 do
			local s0, s1 = len * k / n, len * (k + 1) / n
			local ok = not (skip and skip(a + d * ((s0 + s1) / 2) + e * offset))
			if ok and not start then
				start = s0
			elseif not ok and start then
				run(start, s0)
				start = nil
			end
		end
		if start then
			run(start, len)
		end
	end
end

-- 6-stud dashes every 14 studs at each offset, skipping where skip(pos) is true.
local function polyDashes(parent, pts, offsets, color, skip)
	local total = 0
	for i = 2, #pts do
		total += (pts[i] - pts[i - 1]).Magnitude
	end
	local s = 6
	while s < total - 8 do
		-- find the point and direction at s + 3
		local t, acc = s + 3, 0
		local p, d = pts[#pts], (pts[#pts] - pts[#pts - 1]).Unit
		for i = 1, #pts - 1 do
			local seg = (pts[i + 1] - pts[i]).Magnitude
			if t <= acc + seg then
				d = (pts[i + 1] - pts[i]).Unit
				p = pts[i] + d * (t - acc)
				break
			end
			acc += seg
		end
		for _, off in offsets do
			local q = p + leftOf(d) * off + UP * 0.12
			if not (skip and skip(q)) then
				flat(parent, CFrame.lookAt(q, q + d), Vector3.new(0.45, 0.05, 6), color, "LaneDash")
			end
		end
		s += 14
	end
end

-- Sidewalk on one side of a polyline road (`side` 1 = left of travel, -1 = right), for the parts
-- whose z lies inside one of `zr` ({ {z0, z1}, ... }, nil = everywhere).
local function polyWalk(parent, pts, side: number, half: number, w: number, zr)
	local off = side * (half + w / 2)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local d = (b - a).Unit
		local spans = {}
		if math.abs(b.Z - a.Z) < 0.01 then
			-- constant-z segment: keep it whole when its z is inside a range
			for _, r in zr or { { -math.huge, math.huge } } do
				if a.Z >= r[1] and a.Z <= r[2] then
					table.insert(spans, { 0, 1 })
					break
				end
			end
		else
			for _, r in zr or { { -math.huge, math.huge } } do
				local t0 = math.clamp((r[1] - a.Z) / (b.Z - a.Z), 0, 1)
				local t1 = math.clamp((r[2] - a.Z) / (b.Z - a.Z), 0, 1)
				if t0 > t1 then
					t0, t1 = t1, t0
				end
				if t1 - t0 > 0.0001 then
					table.insert(spans, { t0, t1 })
				end
			end
		end
		for _, sp in spans do
			local ea = if sp[1] < 0.001 then vertexLeft(pts, i) else leftOf(d)
			local eb = if sp[2] > 0.999 then vertexLeft(pts, i + 1) else leftOf(d)
			local pa, pb = a:Lerp(b, sp[1]) + ea * off, a:Lerp(b, sp[2]) + eb * off
			local len = (pb - pa).Magnitude
			if len > 0.2 then
				local extra = if len < 20 then 0.4 else 0
				B.sidewalk(parent, frame((pa + pb) / 2, -leftOf((pb - pa).Unit) * side), len + extra, w)
			end
		end
	end
end

-- Straight sidewalk from a to b (centre line of the strip), curb on the `toStreet` side.
local function walk(parent, a: Vector3, b: Vector3, toStreet: Vector3, w: number)
	B.sidewalk(parent, frame((a + b) / 2, toStreet), (b - a).Magnitude, w)
end

------------------------------------------------------------------ paths

-- Highway centre line, north tunnel end to south tunnel end (straight).
local HWY_PATH = { Vector3.new(hw.X, 0, L.Z0 - L.Tunnel.Depth), Vector3.new(hw.X, 0, L.Z1 + L.Tunnel.Depth) }
Town.HighwayPath = HWY_PATH

-- TODA frontage road: from the main road north, then a right-hand curve into the highway.
local TODA_PATH = {}
do
	local t = L.Toda
	table.insert(TODA_PATH, Vector3.new(t.X, 0, MAIN_Z0))
	table.insert(TODA_PATH, Vector3.new(t.X, 0, t.TopZ))
	local c = Vector3.new(t.X + t.R, 0, t.TopZ) -- arc centre east of the bend
	for i = 1, 12 do
		local phi = (math.pi / 2) * i / 12
		table.insert(TODA_PATH, c + Vector3.new(-t.R * math.cos(phi), 0, -t.R * math.sin(phi)))
	end
	table.insert(TODA_PATH, Vector3.new(HWY_X0, 0, MERGE_Z))
end
Town.TodaPath = TODA_PATH

------------------------------------------------------------------ highway

local function inJunction(p: Vector3)
	return p.Z > MAIN_Z0 - 16 and p.Z < PARK_Z1 + 16
end

local function highway(infra)
	local f = fresh(infra, "Highway")
	polyRoad(f, HWY_PATH, hw.Road)
	-- markings: centre double yellow, lane dashes, edge lines; none in the junction, bay or TODA merge
	for _, off in { -0.7, 0.7 } do
		polyLine(f, HWY_PATH, off, YELLOW, 0.45, "CentreLine", inJunction)
	end
	polyDashes(f, HWY_PATH, { -hw.Road / 4, hw.Road / 4 }, WHITE, inJunction)
	polyLine(f, HWY_PATH, HALF - 1, WHITE, 0.4, "EdgeLine", function(p) -- east edge (left of southbound)
		return inJunction(p) or (p.Z > L.Bay.Z0 and p.Z < L.Bay.Z1)
	end)
	polyLine(f, HWY_PATH, -(HALF - 1), WHITE, 0.4, "EdgeLine", function(p)
		return inJunction(p) or math.abs(p.Z - MERGE_Z) < L.Toda.Road / 2 + 2
	end)

	-- 4-way junction with the main road: zebras on the highway, stop lines behind them
	zebra(f, Vector3.new(hw.X, 0.1, MAIN_Z0 - 6), Vector3.xAxis, hw.Road, 8)
	zebra(f, Vector3.new(hw.X, 0.1, PARK_Z1 + 6), Vector3.xAxis, hw.Road, 8)
	stopLine(f, Vector3.new(hw.X - hw.Road / 4, 0, MAIN_Z0 - 12), Vector3.new(hw.Road / 2 - 1, 0.05, 1.2), "S")
	stopLine(f, Vector3.new(hw.X + hw.Road / 4, 0, PARK_Z1 + 12), Vector3.new(hw.Road / 2 - 1, 0.05, 1.2), "N")

	-- sidewalks (west: open for the main road and the TODA merge; east: main road and the bay)
	polyWalk(f, HWY_PATH, -1, HALF, hw.Walk, { { L.Z0, MERGE_Z - L.Toda.Road / 2 }, { MERGE_Z + L.Toda.Road / 2, MAIN_Z0 }, { MAIN_Z1, L.Z1 } })
	polyWalk(f, HWY_PATH, 1, HALF, hw.Walk, { { L.Z0, L.Bay.Z0 }, { L.Bay.Z1, MAIN_Z0 }, { PARK_Z1, L.Z1 } })

	-- jeepney stop: a lay-by in place of the sidewalk, with the sidewalk pushed back behind it
	local bay = L.Bay
	local bzc, blen = (bay.Z0 + bay.Z1) / 2, bay.Z1 - bay.Z0
	box(f, CFrame.new(HWY_X1 + bay.W / 2, -0.4, bzc), Vector3.new(bay.W, 1, blen), C.Asphalt, Enum.Material.Asphalt, { Name = "JeepneyBay" })
	walk(f, Vector3.new(EAST_EDGE + hw.Walk / 2, 0, bay.Z0 - hw.Walk), Vector3.new(EAST_EDGE + hw.Walk / 2, 0, bay.Z1 + hw.Walk), -Vector3.xAxis, hw.Walk)
	flat(f, CFrame.new(EAST_EDGE - 0.8, 0.12, bzc), Vector3.new(0.4, 0.05, blen - 2), YELLOW, "BayLine")
	for _, z in { bay.Z0 + 1, bay.Z1 - 1 } do
		flat(f, CFrame.new(HWY_X1 + bay.W / 2, 0.12, z), Vector3.new(bay.W, 0.05, 0.4), YELLOW, "BayLine")
	end
	local marker = box(f, CFrame.new(HWY_X1 + bay.W / 2, 0.6, bzc), Vector3.new(bay.W - 2, 1, blen - 4), Color3.new(1, 1, 1), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "JeepneyStop",
	})
	marker:SetAttribute("Dir", "N")
	marker:AddTag("JeepneyStop")

	-- TODA frontage road (one-way, tricycles only), with a sidewalk on its outer (slum) side
	polyRoad(f, TODA_PATH, L.Toda.Road, "TodaRoad")
	polyLine(f, TODA_PATH, 0, WHITE, 0.35, "TodaLine", function(p)
		return p.Z > MAIN_Z0 - 10
	end)
	polyWalk(f, TODA_PATH, 1, L.Toda.Road / 2, L.Toda.Walk, { { L.Z0, MAIN_Z0 - mr.Walk } })
	return f
end

------------------------------------------------------------------ main road and business streets

local function streets(infra)
	local f = fresh(infra, "Streets")
	local W = mr.Walk
	local nWalkZ, sWalkZ = MAIN_Z0 - W / 2, MAIN_Z1 + W / 2 -- 63, 97

	-- West leg: from the ilog to the highway, crossing the TODA road
	local wx0, wx1 = L.WestRiver.X1, HWY_X0
	box(f, CFrame.new((wx0 + wx1) / 2, -0.4, MZ), Vector3.new(wx1 - wx0, 1, mr.Road), C.Asphalt, Enum.Material.Asphalt, { Name = "Road" })
	local function dashesX(x0, x1, z, gaps)
		for _, r in ranges(x0, x1, gaps) do
			local x = r[1] + 4
			while x + 6 < r[2] - 2 do
				flat(f, CFrame.new(x + 3, 0.12, z), Vector3.new(6, 0.05, 0.45), YELLOW, "LaneDash")
				x += 14
			end
		end
	end
	dashesX(wx0, WEST_EDGE - 12, MZ, { { TODA_X0 - 14, TODA_X1 + 14 } })
	for _, r in ranges(wx0, WEST_EDGE, { { TODA_X0, TODA_X1 } }) do
		walk(f, Vector3.new(r[1], 0, nWalkZ), Vector3.new(r[2], 0, nWalkZ), Vector3.zAxis, W)
	end
	walk(f, Vector3.new(wx0, 0, sWalkZ), Vector3.new(WEST_EDGE, 0, sWalkZ), -Vector3.zAxis, W)
	zebra(f, Vector3.new(L.Toda.X, 0.1, nWalkZ), Vector3.xAxis, L.Toda.Road, 8) -- across the TODA road mouth
	zebra(f, Vector3.new(WEST_EDGE + hw.Walk / 2, 0.1, MZ), Vector3.zAxis, mr.Road, 8)
	stopLine(f, Vector3.new(WEST_EDGE - 6, 0, MZ + mr.Road / 4), Vector3.new(1.2, 0.05, mr.Road / 2 - 1), "E")
	-- railing where the road ends at the ilog
	box(f, CFrame.new(wx0 + 0.6, 1.6, MZ), Vector3.new(0.4, 3.2, mr.Road + 2 * W), C.Grille, Enum.Material.Metal, { Name = "RoadEndRail" })

	-- East leg (Plaza / Commercial): lanes plus a curbside parking lane on the commercial side
	local ex0, ex1 = HWY_X1, RIV0
	box(f, CFrame.new((ex0 + ex1) / 2, -0.4, (MAIN_Z0 + PARK_Z1) / 2), Vector3.new(ex1 - ex0, 1, PARK_Z1 - MAIN_Z0), C.Asphalt, Enum.Material.Asphalt, { Name = "Road" })
	dashesX(EAST_EDGE + 12, ex1, MZ, nil)
	flat(f, CFrame.new((EAST_EDGE + 12 + ex1) / 2, 0.12, MAIN_Z1), Vector3.new(ex1 - EAST_EDGE - 12, 0.05, 0.4), WHITE, "ParkingEdge")
	walk(f, Vector3.new(EAST_EDGE, 0, nWalkZ), Vector3.new(RIV0, 0, nWalkZ), Vector3.zAxis, W)
	walk(f, Vector3.new(EAST_EDGE, 0, PARK_Z1 + W / 2), Vector3.new(RIV0, 0, PARK_Z1 + W / 2), -Vector3.zAxis, W)
	zebra(f, Vector3.new(EAST_EDGE - hw.Walk / 2, 0.1, (MAIN_Z0 + PARK_Z1) / 2), Vector3.zAxis, PARK_Z1 - MAIN_Z0, 8)
	stopLine(f, Vector3.new(EAST_EDGE + 6, 0, MZ - mr.Road / 4), Vector3.new(1.2, 0.05, mr.Road / 2 - 1), "W")

	-- Bridge over the east river, then the business leg into the east tunnel
	local bx1 = L.X1 + L.Tunnel.Depth
	box(f, CFrame.new((RIV0 + bx1) / 2, -0.4, MZ), Vector3.new(bx1 - RIV0, 1, mr.Road), C.Asphalt, Enum.Material.Asphalt, { Name = "Road" })
	dashesX(RIV0, bx1, MZ, { { AVE_X0 - 16, AVE_X1 + 16 } })
	box(f, CFrame.new((RIV0 + RIV1) / 2, -2, MZ), Vector3.new(RIV1 - RIV0, 3, mr.Road + 2 * W + 2), C.Concrete, Enum.Material.Concrete, { Name = "BridgeDeck" })
	for _, r in ranges(RIV0, L.X1, { { AVE_X0 - bz.Walk, AVE_X1 + bz.Walk } }) do
		walk(f, Vector3.new(r[1], 0, nWalkZ), Vector3.new(r[2], 0, nWalkZ), Vector3.zAxis, W)
		walk(f, Vector3.new(r[1], 0, sWalkZ), Vector3.new(r[2], 0, sWalkZ), -Vector3.zAxis, W)
	end
	for _, z in { MAIN_Z0 - W - 0.3, MAIN_Z1 + W + 0.3 } do
		box(f, CFrame.new((RIV0 + RIV1) / 2, 1.9, z), Vector3.new(RIV1 - RIV0, 2.6, 0.6), Color3.fromRGB(235, 225, 205), Enum.Material.Concrete, { Name = "BridgeParapet" })
		invisibleWall(f, CFrame.new((RIV0 + RIV1) / 2, 6, z), Vector3.new(RIV1 - RIV0, 12, 0.6), "BridgeBarrier")
	end

	-- Business district: avenue (north-south) and a side street (east-west) from the river walk
	local function bizRoad(a: Vector3, b: Vector3, along: Vector3, gaps)
		box(f, CFrame.lookAt((a + b) / 2 + UP * -0.4, b + UP * -0.4), Vector3.new(bz.Road, 1, (b - a).Magnitude), C.Asphalt, Enum.Material.Asphalt, { Name = "Road" })
		local len = (b - a).Magnitude
		for _, r in ranges(0, len, gaps) do
			local s = r[1] + 4
			while s + 6 < r[2] - 2 do
				local p = a + along * (s + 3) + UP * 0.12
				flat(f, CFrame.lookAt(p, p + along), Vector3.new(0.45, 0.05, 6), YELLOW, "LaneDash")
				s += 14
			end
		end
	end
	local az0, az1 = L.Z0 - L.Tunnel.Depth, L.Z1 + L.Tunnel.Depth
	bizRoad(Vector3.new(bz.AveX, 0, az0), Vector3.new(bz.AveX, 0, az1), Vector3.zAxis, {
		{ ST_Z0 - 16 - az0, ST_Z1 + 16 - az0 }, { MAIN_Z0 - 16 - az0, MAIN_Z1 + 16 - az0 },
	})
	local sx0 = RIV1 + 18 -- the river walk lands on a small paved square before the street starts
	bizRoad(Vector3.new(sx0, 0, bz.StreetZ), Vector3.new(L.X1 + L.Tunnel.Depth, 0, bz.StreetZ), Vector3.xAxis, {
		{ AVE_X0 - 16 - sx0, AVE_X1 + 16 - sx0 },
	})
	local BW = bz.Walk
	for _, side in { -1, 1 } do
		local x = bz.AveX + side * (bz.Road / 2 + BW / 2)
		for _, r in ranges(L.Z0, L.Z1, { { ST_Z0, ST_Z1 }, { MAIN_Z0 - W, MAIN_Z1 + W } }) do
			walk(f, Vector3.new(x, 0, r[1]), Vector3.new(x, 0, r[2]), Vector3.xAxis * -side, BW)
		end
		local z = bz.StreetZ + side * (bz.Road / 2 + BW / 2)
		for _, r in ranges(sx0, L.X1, { { AVE_X0 - BW, AVE_X1 + BW } }) do
			walk(f, Vector3.new(r[1], 0, z), Vector3.new(r[2], 0, z), Vector3.zAxis * -side, BW)
		end
	end
	box(f, CFrame.new((RIV1 + sx0) / 2, 0.3, bz.StreetZ), Vector3.new(sx0 - RIV1, 0.6, bz.Road + 2 * BW), C.Concrete, Enum.Material.Pavement, { Name = "RiverWalkSquare" })
	-- crosswalks around both avenue intersections
	for _, z in { bz.StreetZ, MZ } do
		local half = if z == MZ then mr.Road / 2 else bz.Road / 2
		zebra(f, Vector3.new(bz.AveX, 0.1, z - half - 6), Vector3.xAxis, bz.Road, 8)
		zebra(f, Vector3.new(bz.AveX, 0.1, z + half + 6), Vector3.xAxis, bz.Road, 8)
		zebra(f, Vector3.new(AVE_X0 - 6, 0.1, z), Vector3.zAxis, half * 2, 8)
		zebra(f, Vector3.new(AVE_X1 + 6, 0.1, z), Vector3.zAxis, half * 2, 8)
	end
	return f
end

------------------------------------------------------------------ rivers and edges

-- A river channel from x0 to x1 over the whole map depth: terrain water, a mud bed, embankments,
-- low railings and invisible barriers on the banks (players can't wade in), open at `bridges`
-- ({ {z0, z1} }). `banks` = which sides get a railing/barrier ("west", "east").
local function river(parent, name: string, x0: number, x1: number, bridges, banks)
	local f = fresh(parent, name)
	local zLen = L.Z1 - L.Z0
	local cx = (x0 + x1) / 2
	workspace.Terrain:FillBlock(CFrame.new(cx, -6.25, 0), Vector3.new(x1 - x0, 7.5, zLen), Enum.Material.Water)
	box(f, CFrame.new(cx, -11, 0), Vector3.new(x1 - x0, 2, zLen), Color3.fromRGB(80, 70, 55), Enum.Material.Mud, { Name = "RiverBed" })
	for _, bank in banks do
		local x = if bank == "west" then x0 else x1
		local inward = if bank == "west" then -1 else 1 -- toward the land side
		box(f, CFrame.new(x - inward * 0.75, -5, 0), Vector3.new(1.5, 12, zLen), Color3.fromRGB(165, 160, 150), Enum.Material.Concrete, { Name = "Embankment" })
		for _, r in ranges(L.Z0, L.Z1, bridges) do
			local len, mz = r[2] - r[1], (r[1] + r[2]) / 2
			if len > 1 then
				local rx = x - inward * 0.6
				box(f, CFrame.new(rx, 3.1, mz), Vector3.new(0.3, 0.3, len), C.Grille, Enum.Material.Metal, { Name = "Rail" })
				box(f, CFrame.new(rx, 1.8, mz), Vector3.new(0.2, 0.2, len), C.Grille, Enum.Material.Metal, { Name = "Rail" })
				for z = r[1] + 1, r[2] - 1, 8 do
					box(f, CFrame.new(rx, 1.6, z), Vector3.new(0.4, 3.2, 0.4), C.Grille, Enum.Material.Metal, { Name = "RailPost" })
				end
				invisibleWall(f, CFrame.new(rx, 8, mz), Vector3.new(0.6, 16, len), "RiverBarrier")
			end
		end
	end
	return f
end

local function edges(infra)
	local f = fresh(infra, "Edges")
	local W = L.Wall
	local wx0, wx1 = L.WestRiver.FarBank, L.X1 + W.T / 2
	local hspan, rspan = hw.Road + 4, bz.Road + 4
	local zN, zS, xE = L.Z0 - W.T / 2, L.Z1 + W.T / 2, L.X1 + W.T / 2
	-- clear old terrain water over the whole map before filling the rivers
	workspace.Terrain:FillBlock(CFrame.new((wx0 + wx1) / 2, -6, 0), Vector3.new(wx1 - wx0 + 40, 16, L.Z1 - L.Z0 + 120), Enum.Material.Air)
	local function gap(c, span, start)
		return { c - span / 2 - start, c + span / 2 - start }
	end
	perimeterWall(f, Vector3.new(wx0, 0, zN), Vector3.new(wx1, 0, zN), { gap(hw.X, hspan, wx0), gap(bz.AveX, rspan, wx0) })
	perimeterWall(f, Vector3.new(wx0, 0, zS), Vector3.new(wx1, 0, zS), { gap(hw.X, hspan, wx0), gap(bz.AveX, rspan, wx0) })
	perimeterWall(f, Vector3.new(xE, 0, L.Z0 - W.T), Vector3.new(xE, 0, L.Z1 + W.T), { gap(MZ, rspan, L.Z0 - W.T), gap(bz.StreetZ, rspan, L.Z0 - W.T) })
	tunnel(f, Vector3.new(hw.X, 0, zN), -Vector3.zAxis, hspan)
	tunnel(f, Vector3.new(hw.X, 0, zS), Vector3.zAxis, hspan)
	tunnel(f, Vector3.new(bz.AveX, 0, zN), -Vector3.zAxis, rspan)
	tunnel(f, Vector3.new(bz.AveX, 0, zS), Vector3.zAxis, rspan)
	tunnel(f, Vector3.new(xE, 0, MZ), Vector3.xAxis, rspan)
	tunnel(f, Vector3.new(xE, 0, bz.StreetZ), Vector3.xAxis, rspan)

	-- West ilog (the slums' edge): barrier on the slum bank and beyond the far bank
	local wr = L.WestRiver
	river(f, "WestIlog", wr.X0, wr.X1, nil, { "east" })
	box(f, CFrame.new((wr.FarBank + wr.X0) / 2, -1, 0), Vector3.new(wr.X0 - wr.FarBank, 2, L.Z1 - L.Z0 + 8), Color3.fromRGB(100, 150, 75), Enum.Material.Grass, { Name = "FarBank" })
	invisibleWall(f, CFrame.new(wr.X0 + 2, 30, 0), Vector3.new(1, 80, L.Z1 - L.Z0 + 8), "FarBarrier")

	-- East river between the Plaza/Commercial strip and the business district, open at the bridges
	local rw = L.RiverWalk
	river(f, "EastRiver", RIV0, RIV1, {
		{ MAIN_Z0 - mr.Walk, MAIN_Z1 + mr.Walk }, { rw.Z - rw.W / 2, rw.Z + rw.W / 2 },
	}, { "west", "east" })
	-- river walk: a flat footbridge in line with the business street
	local rb = folder(f, "RiverWalk")
	box(rb, CFrame.new((RIV0 + RIV1) / 2, 0.3, rw.Z), Vector3.new(RIV1 - RIV0 + 2, 0.6, rw.W), C.Concrete, Enum.Material.Pavement, { Name = "Deck" })
	box(rb, CFrame.new((RIV0 + RIV1) / 2, -2.2, rw.Z), Vector3.new(RIV1 - RIV0, 4, rw.W - 1), Color3.fromRGB(70, 130, 90), Enum.Material.Metal, { Name = "Girder" })
	for _, s in { -1, 1 } do
		local z = rw.Z + s * (rw.W / 2 - 0.3)
		box(rb, CFrame.new((RIV0 + RIV1) / 2, 3.6, z), Vector3.new(RIV1 - RIV0 + 2, 0.35, 0.35), Color3.fromRGB(70, 130, 90), Enum.Material.Metal, { Name = "Rail" })
		for x = RIV0, RIV1 + 1, 5 do
			box(rb, CFrame.new(x, 2.1, z), Vector3.new(0.35, 3, 0.35), Color3.fromRGB(70, 130, 90), Enum.Material.Metal, { Name = "RailPost" })
		end
		invisibleWall(rb, CFrame.new((RIV0 + RIV1) / 2, 6, z), Vector3.new(RIV1 - RIV0 + 2, 12, 0.6), "BridgeBarrier")
	end
	return f
end

------------------------------------------------------------------ footbridge over the highway

-- Straight stair run from `top` (deck level, landing edge) going down along `down` to the ground.
local function stairs(parent, top: Vector3, down: Vector3, width: number, rise: number)
	local steps = math.ceil(rise)
	local run = 1.4
	local cf = CFrame.lookAt(top, top + down)
	for i = 1, steps do
		local h = rise - i + 1 -- top of this step
		box(parent, cf * CFrame.new(0, h / 2, -(i - 0.5) * run), Vector3.new(width, h, run), C.Concrete, Enum.Material.Concrete, { Name = "Step" })
	end
	local len = steps * run
	for _, sx in { -1, 1 } do
		local a = (cf * CFrame.new(sx * (width / 2 - 0.2), rise + 3.2, 0)).Position
		local b = (cf * CFrame.new(sx * (width / 2 - 0.2), 3.2, -len)).Position
		K.cyl(parent, a, b, 0.35, { Color = C.Grille, Material = Enum.Material.Metal, Name = "Handrail" })
		box(parent, cf * CFrame.new(sx * (width / 2 + 0.25), rise / 2 + 1.5, -len / 2) * CFrame.Angles(-math.atan2(rise, len), 0, 0), Vector3.new(0.5, 2.4, math.sqrt(len * len + rise * rise)), Color3.fromRGB(70, 130, 90), Enum.Material.Metal, { Name = "StairSide" })
	end
	return len
end

local function overpass(infra)
	local f = fresh(infra, "Overpass")
	local o = L.Footbridge
	local y, w = o.Deck, o.Width
	-- west landing in the TODA strip, east landing in the Plaza (its stair clears the sidewalk)
	local x0, x1 = WEST_EDGE - 15, EAST_EDGE + 11
	local z = o.Z
	local GREEN = Color3.fromRGB(70, 130, 90)
	box(f, CFrame.new((x0 + x1) / 2, y - 0.75, z), Vector3.new(x1 - x0, 1.5, w), C.Concrete, Enum.Material.Concrete, { Name = "Deck" })
	box(f, CFrame.new((x0 + x1) / 2, y - 1.9, z), Vector3.new(x1 - x0, 0.8, w + 1), GREEN, Enum.Material.Metal, { Name = "Girder" })
	-- railings with a mesh panel; the south side stays open where the stairs start, the ends are closed
	local function railing(a: Vector3, b: Vector3)
		local mid, len = (a + b) / 2, (b - a).Magnitude
		local cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.pi / 2, 0)
		box(f, cf * CFrame.new(0, 3.6, 0), Vector3.new(len, 0.35, 0.35), GREEN, Enum.Material.Metal, { Name = "Rail" })
		box(f, cf * CFrame.new(0, 1.8, 0), Vector3.new(len, 3.4, 0.15), Color3.fromRGB(120, 125, 130), Enum.Material.DiamondPlate, { Name = "Mesh", Transparency = 0.35 })
		local n = math.max(1, math.floor(len / 6))
		for i = 0, n do
			box(f, cf * CFrame.new(-len / 2 + i * len / n, 1.8, 0), Vector3.new(0.4, 3.6, 0.4), GREEN, Enum.Material.Metal, { Name = "RailPost" })
		end
	end
	local zs, zn = z - (w / 2 - 0.2), z + (w / 2 - 0.2)
	railing(Vector3.new(x0, y, zs), Vector3.new(x1, y, zs))
	railing(Vector3.new(x0 + w - 0.5, y, zn), Vector3.new(x1 - w + 0.5, y, zn))
	railing(Vector3.new(x0 + 0.2, y, zs), Vector3.new(x0 + 0.2, y, zn))
	railing(Vector3.new(x1 - 0.2, y, zs), Vector3.new(x1 - 0.2, y, zn))
	-- roof (Filipino footbridges are usually covered)
	local bays = math.max(1, math.floor((x1 - x0 - 4) / 12 + 0.5))
	for _, sz in { -1, 1 } do
		for i = 0, bays do
			local px = x0 + 2 + i * (x1 - x0 - 4) / bays
			box(f, CFrame.new(px, y + 4.5, z + sz * (w / 2 - 0.2)), Vector3.new(0.4, 9, 0.4), GREEN, Enum.Material.Metal, { Name = "RoofPost" })
		end
	end
	box(f, CFrame.new((x0 + x1) / 2, y + 9.2, z), Vector3.new(x1 - x0 + 2, 0.4, w + 2), Color3.fromRGB(70, 150, 150), Enum.Material.Metal, { Name = "Roof", MaterialVariant = "CorrugatedRoof" })
	for _, px in { HWY_X0 - 3, hw.X, HWY_X1 + 3 } do
		box(f, CFrame.new(px, (y - 2.3) / 2, z), Vector3.new(2.4, y - 2.3, 2.4), C.Concrete, Enum.Material.Concrete, { Name = "Pier" })
	end
	-- banners so the crossing reads from the road (B.sign faces its CFrame's LookVector)
	B.sign(f, CFrame.new(hw.X, y - 4, z + w / 2 + 0.6) * CFrame.Angles(0, math.pi, 0), 34, 3.2, "MALIGAYA FOOTBRIDGE  •  TAWID DITO", Color3.fromRGB(40, 90, 160), Color3.new(1, 1, 1))
	B.sign(f, CFrame.new(hw.X, y - 4, z - w / 2 - 0.6), 34, 3.2, "MALIGAYA FOOTBRIDGE  •  TAWID DITO", Color3.fromRGB(40, 90, 160), Color3.new(1, 1, 1))
	-- stairs run south (+Z) from each landing
	stairs(f, Vector3.new(x0 + w / 2 - 0.5, 0, z + w / 2), Vector3.zAxis, w - 1, y)
	stairs(f, Vector3.new(x1 - w / 2 + 0.5, 0, z + w / 2), Vector3.zAxis, w - 1, y)
	-- the Blender footbridge (HighwayKit.luau), when the kit is loaded
	if game:GetService("ServerStorage"):FindFirstChild("HighwayKit") then
		require(script.Parent.HighwayKit).convertOverpass(f)
	end
	return f
end

-- Rebuild only the footbridge over the highway.
function Town.rebuildOverpass()
	local map = workspace:FindFirstChild("Map")
	return overpass(map and map:FindFirstChild("Infra") or folder(workspace, "Map"))
end

------------------------------------------------------------------ zones

local GROUND = {
	Slums = { Color3.fromRGB(150, 125, 95), Enum.Material.Ground },
	Highway = { Color3.fromRGB(196, 190, 178), Enum.Material.Concrete },
	Plaza = { Color3.fromRGB(110, 165, 80), Enum.Material.Grass },
	Commercial = { Color3.fromRGB(200, 195, 185), Enum.Material.Concrete },
	Business = { Color3.fromRGB(215, 215, 210), Enum.Material.Concrete },
}

local function zones(map)
	local root = Town.markZones(map)
	-- Ground: neighbouring zones meet under a road centre line, so roads and sidewalks hide the seams
	local function ground(name, x0, x1, z0, z1)
		local g = GROUND[name]
		box(root[name], CFrame.new((x0 + x1) / 2, -1, (z0 + z1) / 2), Vector3.new(x1 - x0, 2, z1 - z0), g[1], g[2], { Name = "Ground" })
	end
	for _, zf in root:GetChildren() do
		local g = zf:FindFirstChild("Ground")
		if g then
			g:Destroy()
		end
	end
	ground("Slums", L.WestRiver.X1, L.Toda.X, L.Z0, L.Z1)
	ground("Highway", L.Toda.X, hw.X, L.Z0, L.Z1)
	ground("Plaza", hw.X, RIV0, L.Z0, MZ)
	ground("Commercial", hw.X, RIV0, MZ, L.Z1)
	ground("Business", RIV1, L.X1, L.Z0, L.Z1)
	return root
end

-- The DistrictZone markers only (District, Level, Title), one per Town.Zones entry, in
-- workspace.Map.Zones.<name>.Zone. Safe to re-run on a built map.
function Town.markZones(map)
	map = map or workspace.Map
	local root = folder(map, "Zones")
	for name, r in Town.Zones do
		local zf = folder(root, name)
		local old = zf:FindFirstChild("Zone")
		if old then
			old:Destroy()
		end
		local x0, x1, z0, z1 = r[1], r[2], r[3], r[4]
		local zone = box(zf, CFrame.new((x0 + x1) / 2, 40, (z0 + z1) / 2), Vector3.new(x1 - x0, 80, z1 - z0), Color3.new(1, 1, 1), nil, {
			Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Name = "Zone",
		})
		zone:SetAttribute("District", name)
		zone:SetAttribute("Level", r.Level)
		zone:SetAttribute("Title", r.Title)
		zone:AddTag("DistrictZone")
	end
	return root
end

------------------------------------------------------------------ shell

function Town.shell()
	local map = workspace:FindFirstChild("Map") or Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace
	local infra = folder(map, "Infra")
	local under = infra:FindFirstChild("Underlay")
	if under then
		under:Destroy()
	end
	-- an underlay catches anything that would fall through seams between ground pieces
	box(infra, CFrame.new((L.WestRiver.FarBank + L.X1) / 2, -14, 0), Vector3.new(L.X1 - L.WestRiver.FarBank + 100, 1, L.Z1 - L.Z0 + 2 * L.Tunnel.Depth + 20), Color3.fromRGB(120, 110, 95), Enum.Material.Ground, { Name = "Underlay" })
	zones(map)
	task.wait()
	highway(infra)
	task.wait()
	streets(infra)
	task.wait()
	edges(infra)
	task.wait()
	overpass(infra)

	-- fallback spawn in the Plaza (players normally spawn at their home plot)
	local spawn = map:FindFirstChild("SpawnLocation")
	if spawn then
		spawn:Destroy()
	end
	spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(0, -0.45, -100)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Parent = map
	return map
end

return Town
