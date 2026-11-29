-- Mountains: the three peaks. Each is a stepped pyramid of studded blocks.
-- Block k of a mountain is a square of half-size R[k]; the ring on top of
-- block k (between R[k+1] and R[k]) is terrace k, the walkable trail.
--
--   Fuji    : the friendly one. Ramps, a few ladders, mild weather.
--   Everest : the classic. Base camp here is the hub (shop, monastery).
--   K2      : THE SAVAGE MOUNTAIN. Huge, narrow ledges, sparse camps,
--             violent Tempests, falling ice. Needs an Everest summit permit.

local Mountains = {}

export type Spec = {
	id: string,
	name: string,
	center: Vector3,
	R: { [number]: number },
	SUMMIT: number,
	LAST: number,
	base: number,
	step: number,
	baseAlt: number,
	summitAlt: number,
	tempBase: number,
	tempTop: number,
	ascent: { [number]: string },
	crevasse: { [number]: string },
	camps: { [number]: string },
	pickups: { [number]: string },
	zones: { [number]: string },
	weather: { [string]: number },
	reward: number,
	narrows: boolean,
	icefall: number,
	gate: string?,
	rock: (k: number) -> Color3,
	slab: (k: number) -> Color3,
	H: (k: number) -> number,
	SUMMIT_Y: number,
	altitude: (y: number) -> number,
	tempAt: (y: number) -> number,
	terraceAt: (y: number) -> number,
	frac: (y: number) -> number,
	baseCamp: Vector3,
}

local SNOW = Color3.fromRGB(242, 245, 250)
local ROCK = Color3.fromRGB(99, 95, 98)
local ROCK_LIGHT = Color3.fromRGB(128, 124, 126)
local ROCK_DARK = Color3.fromRGB(70, 68, 74)
local YELLOW = Color3.fromRGB(196, 170, 104)
local BLACK_ROCK = Color3.fromRGB(44, 42, 48)
local VOLCANIC = Color3.fromRGB(78, 62, 60)
local CINDER = Color3.fromRGB(110, 86, 78)

local function make(def: any): Spec
	local spec = def
	local n = 0
	for k in def.R do
		n = math.max(n, k)
	end
	spec.SUMMIT = n
	spec.LAST = n - 1
	spec.H = function(k: number): number
		if k < 0 then
			return 0
		end
		return spec.base + spec.step * k
	end
	spec.SUMMIT_Y = spec.H(n)
	spec.frac = function(y: number): number
		return math.clamp(y / spec.SUMMIT_Y, 0, 1)
	end
	spec.altitude = function(y: number): number
		return math.floor(spec.baseAlt + spec.frac(y) * (spec.summitAlt - spec.baseAlt))
	end
	spec.tempAt = function(y: number): number
		return spec.tempBase + (spec.tempTop - spec.tempBase) * spec.frac(y)
	end
	spec.terraceAt = function(y: number): number
		local best = -1
		for k = 0, n do
			if y >= spec.H(k) - 3 then
				best = k
			end
		end
		return best
	end
	-- base camp sits on the +X side of every mountain, next to the first climb
	spec.baseCamp = spec.center + Vector3.new(spec.R[0] + 70, 0, -60)
	return spec
end

Mountains.Fuji = make({
	id = "Fuji",
	name = "Mount Fuji",
	center = Vector3.new(-1150, 0, 650),
	R = { [0] = 170, [1] = 140, [2] = 112, [3] = 86, [4] = 62, [5] = 40, [6] = 22 },
	base = 24,
	step = 26,
	baseAlt = 2305,
	summitAlt = 3776,
	tempBase = 2,
	tempTop = -14,
	ascent = { [-1] = "ramp", [0] = "ramp", [1] = "truss", [2] = "ladder", [3] = "ramp", [4] = "ramp", [5] = "truss" },
	crevasse = { [1] = "rope", [3] = "bridge" },
	camps = { [1] = "6th Station Hut", [3] = "8th Station Hut" },
	pickups = { [-1] = "Ladder", [1] = "Rope" },
	zones = {
		[-1] = "Fuji Trailhead",
		[0] = "Lava Fields",
		[1] = "6th Station",
		[2] = "7th Station",
		[3] = "8th Station",
		[4] = "9th Station",
		[5] = "Crater Rim",
		[6] = "FUJI SUMMIT",
	},
	weather = { Clear = 6, Snow = 3, Fog = 3, Blizzard = 1 },
	reward = 100,
	narrows = false,
	icefall = 0,
	rock = function(k: number): Color3
		return if k <= 2 then VOLCANIC else VOLCANIC:Lerp(ROCK, 0.4)
	end,
	slab = function(k: number): Color3
		return if k <= 1 then CINDER elseif k == 2 then CINDER:Lerp(SNOW, 0.5) else SNOW
	end,
})

Mountains.Everest = make({
	id = "Everest",
	name = "Mount Everest",
	center = Vector3.new(0, 0, 0),
	R = { [0] = 250, [1] = 214, [2] = 180, [3] = 148, [4] = 118, [5] = 90, [6] = 66, [7] = 46, [8] = 30, [9] = 16 },
	base = 30,
	step = 32,
	baseAlt = 5364,
	summitAlt = 8849,
	tempBase = -4,
	tempTop = -38,
	ascent = {
		[-1] = "ramp", [0] = "truss", [1] = "ladder", [2] = "ramp", [3] = "ice",
		[4] = "ice", [5] = "ladder", [6] = "ramp", [7] = "ice", [8] = "truss",
	},
	crevasse = { [0] = "bridge", [1] = "rope", [2] = "bridge", [4] = "rope", [5] = "bridge", [6] = "rope", [8] = "rope" },
	camps = { [1] = "Camp 1", [3] = "Camp 2", [5] = "Camp 3", [6] = "Camp 4", [8] = "Last Snack Stop" },
	pickups = { [-1] = "Ladder", [1] = "Rope", [3] = "Ice Axe" },
	zones = {
		[-1] = "Everest Base Camp",
		[0] = "Khumbu Icefall",
		[1] = "Camp 1",
		[2] = "Western Cwm",
		[3] = "Camp 2",
		[4] = "Lhotse Face",
		[5] = "Yellow Band (Camp 3)",
		[6] = "South Col (Camp 4)",
		[7] = "The Balcony",
		[8] = "The Step",
		[9] = "EVEREST SUMMIT",
	},
	weather = { Clear = 4, Snow = 4, Blizzard = 2, Whiteout = 1, Fog = 2, Tempest = 0.6 },
	reward = 300,
	narrows = false,
	icefall = 0.5,
	rock = function(k: number): Color3
		if k <= 1 then
			return ROCK
		elseif k <= 4 then
			return ROCK_LIGHT
		elseif k <= 6 then
			return YELLOW
		end
		return ROCK_DARK
	end,
	slab = function(_k: number): Color3
		return SNOW
	end,
})

Mountains.K2 = make({
	id = "K2",
	name = "K2 - The Savage Mountain",
	center = Vector3.new(1200, 0, -1200),
	R = {
		[0] = 360, [1] = 330, [2] = 300, [3] = 272, [4] = 245, [5] = 220, [6] = 196, [7] = 173, [8] = 151,
		[9] = 130, [10] = 110, [11] = 91, [12] = 73, [13] = 56, [14] = 40, [15] = 26, [16] = 14,
	},
	base = 30,
	step = 34,
	baseAlt = 5150,
	summitAlt = 8611,
	tempBase = -8,
	tempTop = -48,
	ascent = {
		[-1] = "ladder", [0] = "ice", [1] = "truss", [2] = "ice", [3] = "ladder", [4] = "ice", [5] = "ramp",
		[6] = "ice", [7] = "ladder", [8] = "ice", [9] = "truss", [10] = "ice", [11] = "ladder", [12] = "ice",
		[13] = "ice", [14] = "truss", [15] = "ice",
	},
	crevasse = {
		[0] = "rope", [1] = "bridge", [3] = "rope", [4] = "bridge", [5] = "rope", [7] = "rope",
		[8] = "bridge", [9] = "rope", [11] = "rope", [12] = "bridge", [14] = "rope", [15] = "rope",
	},
	camps = { [2] = "K2 Camp 1", [6] = "K2 Camp 2", [10] = "K2 Camp 3", [13] = "K2 Camp 4" },
	pickups = {},
	zones = {
		[-1] = "K2 Base Camp",
		[0] = "Savage Glacier",
		[1] = "Advanced Base",
		[2] = "K2 Camp 1",
		[3] = "House's Chimney",
		[4] = "Lower Black Pyramid",
		[5] = "Upper Black Pyramid",
		[6] = "K2 Camp 2",
		[7] = "The Ice Slopes",
		[8] = "Windy Ledges",
		[9] = "The Shoulder",
		[10] = "K2 Camp 3",
		[11] = "Serac Alley",
		[12] = "The Bottleneck",
		[13] = "K2 Camp 4",
		[14] = "The Traverse",
		[15] = "Final Ridge",
		[16] = "K2 SUMMIT",
	},
	weather = { Clear = 2, Snow = 3, Blizzard = 3, Whiteout = 2, Fog = 2, Tempest = 3 },
	reward = 800,
	narrows = true,
	icefall = 1,
	gate = "Everest",
	rock = function(k: number): Color3
		if k == 4 or k == 5 then
			return BLACK_ROCK
		elseif k >= 11 then
			return ROCK_DARK
		end
		return ROCK
	end,
	slab = function(_k: number): Color3
		return SNOW
	end,
})

Mountains.list = { Mountains.Fuji, Mountains.Everest, Mountains.K2 }
Mountains.byId = {
	Fuji = Mountains.Fuji,
	Everest = Mountains.Everest,
	K2 = Mountains.K2,
}

-- Which mountain is this world position on (or nearest to)?
-- Returns the spec, whether you're actually ON it, and the terrace.
function Mountains.at(pos: Vector3): (Spec, boolean, number)
	local best: Spec = Mountains.Everest
	local bestD = math.huge
	for _, m in Mountains.list do
		local rel = pos - m.center
		local d = math.max(math.abs(rel.X), math.abs(rel.Z)) - m.R[0]
		if d < bestD then
			best, bestD = m, d
		end
	end
	local on = bestD < 2
	local k = if on then best.terraceAt(pos.Y) else -1
	return best, on, k
end

return Mountains
