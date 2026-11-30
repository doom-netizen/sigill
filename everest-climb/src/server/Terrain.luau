-- Terrain: builds each mountain as a rough heightmap of studded stone
-- columns (8x8 studs each). Height comes from a cone profile, lumpy noise,
-- ridges and gullies, and "banding" that turns slopes into stacks of narrow
-- ledges and sheer cliffs. Almost nothing is walkable uphill: you climb.
--
-- A few flat "pads" are carved in for checkpoints and secrets. Wall pads get
-- a sheer cliff behind them (for things frozen into the mountain).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mountains = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mountains"))
local Build = require(script.Parent.Build)

type Spec = Mountains.Spec

local C = Build.Colors
local Terrain = {}

local CELL = 8
local PAD_HALF = 16 -- pads are 32x32 studs (4x4 cells)
local WALL_HEIGHT = 18
Terrain.CELL = CELL
Terrain.PAD_HALF = PAD_HALF
Terrain.WALL_HEIGHT = WALL_HEIGHT

export type PadInfo = { center: Vector3, n: Vector3, tan: Vector3, half: number, wallTop: number, wall: Vector3 }

local pads: { [string]: { [string]: PadInfo } } = {}
local grids: { [string]: { [number]: { [number]: number } } } = {}

---------------------------------------------------------------------------
-- deterministic noise
---------------------------------------------------------------------------
local function hash(ix: number, iz: number, seed: number): number
	local n = math.sin(ix * 127.1 + iz * 311.7 + seed * 74.7) * 43758.5453
	return n - math.floor(n)
end

local function vnoise(x: number, z: number, seed: number): number
	local ix, iz = math.floor(x), math.floor(z)
	local fx, fz = x - ix, z - iz
	local ux = fx * fx * (3 - 2 * fx)
	local uz = fz * fz * (3 - 2 * fz)
	local a = hash(ix, iz, seed)
	local b = hash(ix + 1, iz, seed)
	local c = hash(ix, iz + 1, seed)
	local d = hash(ix + 1, iz + 1, seed)
	return (a + (b - a) * ux) + ((c + (d - c) * ux) - (a + (b - a) * ux)) * uz
end

local function fbm(x: number, z: number, seed: number): number
	local v = vnoise(x, z, seed) * 0.5 + vnoise(x * 2.1, z * 2.1, seed + 1) * 0.3 + vnoise(x * 4.3, z * 4.3, seed + 2) * 0.2
	return v * 2 - 1
end

local function rawHeight(m: Spec, lx: number, lz: number, i: number, j: number): number
	local d = math.sqrt(lx * lx + lz * lz)
	if d >= m.radius then
		return 0
	end
	local t = 1 - d / m.radius
	local base = m.peak * t ^ m.power
	local shape = 4 * t * (1 - t)
	local n = fbm(lx / 70, lz / 70, m.seed)
	local r = 1 - math.abs(fbm(lx / 45 + 13, lz / 45 - 7, m.seed + 5))
	local h = base + m.noise * n * shape + m.ridges * (r * r - 0.4) * shape
	-- bands of ledges and cliffs
	local q = h / m.band
	local fl = math.floor(q)
	local fr = q - fl
	h = (fl + fr * fr * fr) * m.band
	h += (hash(i, j, m.seed + 9) - 0.5) * 2 * m.jitter
	return math.clamp(math.floor(h), 0, m.peak - 3)
end

---------------------------------------------------------------------------
-- pads
---------------------------------------------------------------------------
local function padPlace(m: Spec, f: number, angle: number): (Vector3, Vector3)
	local t = f ^ (1 / m.power)
	local d = math.clamp(m.radius * (1 - t), 44, m.radius - 28)
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local p = dir * d
	local snapped = Vector3.new(math.floor(p.X / CELL + 0.5) * CELL, 0, math.floor(p.Z / CELL + 0.5) * CELL)
	local n = if math.abs(dir.X) >= math.abs(dir.Z) then Vector3.new(math.sign(dir.X), 0, 0) else Vector3.new(0, 0, math.sign(dir.Z))
	return snapped, n
end

function Terrain.pad(m: Spec, id: string): PadInfo
	local p = pads[m.id] and pads[m.id][id]
	assert(p, "no pad " .. m.id .. "/" .. id)
	return p
end

function Terrain.summit(m: Spec): Vector3
	return Vector3.new(m.center.X, m.peak, m.center.Z)
end

-- height of the column under a world position (0 if off the mountain)
function Terrain.heightAt(m: Spec, pos: Vector3): number
	local g = grids[m.id]
	if not g then
		return 0
	end
	local i = math.floor((pos.X - m.center.X) / CELL)
	local j = math.floor((pos.Z - m.center.Z) / CELL)
	return g[i] and g[i][j] or 0
end

---------------------------------------------------------------------------
-- build
---------------------------------------------------------------------------
local function columnColor(m: Spec, h: number, steep: number, i: number, j: number): (Color3, boolean)
	local f = h / m.peak
	local rnd = hash(i, j, m.seed + 3)
	local snowy = steep <= 5 and f >= m.snowLine
	if m.id == "Fuji" and f < m.snowLine then
		snowy = false
	end
	if snowy then
		return C.Snow:Lerp(C.SnowShade, rnd * 0.6), false
	end
	if steep >= 10 and f > 0.3 and rnd < 0.06 then
		return C.Ice:Lerp(C.IceDeep, rnd * 8), true
	end
	local rock = m.rockColor:Lerp(m.rockTop, rnd)
	if m.id == "Everest" and f > 0.45 and f < 0.58 then
		rock = rock:Lerp(C.Yellow, 0.7)
	elseif m.id == "K2" and f > 0.25 and f < 0.4 then
		rock = rock:Lerp(Color3.fromRGB(30, 28, 34), 0.7)
	end
	return rock, false
end

function Terrain.build(world: Instance, m: Spec): Folder
	local folder = Build.folder(world, m.id)
	local rockFolder = Build.folder(folder, "Rock")
	rockFolder:SetAttribute("Climbable", true)
	local N = math.ceil(m.radius / CELL) + 1
	local g: { [number]: { [number]: number } } = {}
	for i = -N, N - 1 do
		g[i] = {}
		for j = -N, N - 1 do
			g[i][j] = rawHeight(m, (i + 0.5) * CELL, (j + 0.5) * CELL, i, j)
		end
	end

	local function setCell(lx: number, lz: number, fn: (number) -> number)
		local i = math.floor(lx / CELL)
		local j = math.floor(lz / CELL)
		if g[i] and g[i][j] ~= nil then
			g[i][j] = fn(g[i][j])
		end
	end

	-- carve pads
	pads[m.id] = {}
	local all = {}
	for _, cp in m.checkpoints do
		table.insert(all, cp)
	end
	for _, p in m.pads do
		table.insert(all, p)
	end
	for _, pad in all do
		local c, n = padPlace(m, pad.f, pad.angle)
		local tan = Vector3.new(-n.Z, 0, n.X)
		local padH = math.max(4, rawHeight(m, c.X, c.Z, 0, 0))
		for dx = -PAD_HALF + 4, PAD_HALF - 4, CELL do
			for dz = -PAD_HALF + 4, PAD_HALF - 4, CELL do
				setCell(c.X + dx, c.Z + dz, function()
					return padH
				end)
			end
		end
		if pad.wall then
			-- a sheer cliff on the uphill side
			for a = PAD_HALF + 4, PAD_HALF + 20, CELL do
				for l = -PAD_HALF - 4, PAD_HALF + 4, CELL do
					local cell = c - n * a + tan * l
					setCell(cell.X, cell.Z, function(h)
						return math.max(h, padH + WALL_HEIGHT)
					end)
				end
			end
		end
		local world0 = m.center + c + Vector3.new(0, padH, 0)
		pads[m.id][pad.id] = {
			center = world0,
			n = n,
			tan = tan,
			half = PAD_HALF,
			wallTop = padH + WALL_HEIGHT,
			wall = world0 - n * PAD_HALF,
		}
	end
	-- the summit: a flat 32x32 top, higher than everything else
	for dx = -PAD_HALF + 4, PAD_HALF - 4, CELL do
		for dz = -PAD_HALF + 4, PAD_HALF - 4, CELL do
			setCell(dx, dz, function()
				return m.peak
			end)
		end
	end
	grids[m.id] = g

	-- columns
	for i = -N, N - 1 do
		for j = -N, N - 1 do
			local h = g[i][j]
			if h >= 1 then
				local steep = 0
				for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local nh = (g[i + o[1]] and g[i + o[1]][j + o[2]]) or 0
					steep = math.max(steep, math.abs(h - nh))
				end
				local color, ice = columnColor(m, h, steep, i, j)
				local x = m.center.X + (i + 0.5) * CELL
				local z = m.center.Z + (j + 0.5) * CELL
				Build.part(rockFolder, Vector3.new(CELL, h + 2, CELL), CFrame.new(x, (h - 2) / 2, z), color, {
					name = if ice then "Ice" else "Rock",
					studSides = true,
					reflectance = if ice then 0.12 else 0,
				})
			end
		end
	end
	return folder
end

return Terrain
