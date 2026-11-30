-- Mountains: the three peaks. Each is a rough, jagged heightmap built out of
-- studded stone columns: stacks of ledges and sheer cliffs. There is no trail.
-- You can't walk up - you climb with the ICE PICK (any rock face) and plant
-- your LADDER against any wall.
--
--   Fuji    : the "easy" one. Gentle at the bottom, brutal at the top.
--   Everest : the classic. Base camp is the hub (shop, monastery).
--   K2      : THE SAVAGE MOUNTAIN. Taller, steeper, rougher, nastier weather.
--
-- Checkpoints: four per mountain - base camp, low camp (~25%), halfway camp
-- (~50%) and high camp (~85%). That's it. (Game pass owners can plant their
-- own personal checkpoint flag anywhere.)

local Mountains = {}

export type Pad = { id: string, f: number, angle: number, wall: boolean? }
export type Zone = { f: number, name: string }

export type Spec = {
	id: string,
	name: string,
	center: Vector3,
	radius: number, -- base radius of the mountain in studs
	peak: number, -- summit height in studs
	power: number, -- profile curve: >1 concave (Fuji), ~1 straight cone
	noise: number, -- how rough/lumpy (studs)
	ridges: number, -- ridges and gullies (studs)
	band: number, -- ledge/cliff band height (bigger = taller cliffs)
	jitter: number, -- per-column random roughness (studs)
	seed: number,
	baseAlt: number,
	summitAlt: number,
	tempBase: number,
	tempTop: number,
	checkpoints: { Pad },
	pads: { Pad },
	zones: { Zone },
	baseName: string,
	weather: { [string]: number },
	reward: number,
	icefall: number,
	gate: string?,
	rockColor: Color3,
	rockTop: Color3,
	snowLine: number, -- fraction of height above which flat-ish tops are snowy
	SUMMIT_Y: number,
	altitude: (y: number) -> number,
	tempAt: (y: number) -> number,
	frac: (y: number) -> number,
	zoneAt: (y: number) -> string,
	baseCamp: Vector3,
}

local function make(def: any): Spec
	local spec = def
	spec.SUMMIT_Y = def.peak
	spec.frac = function(y: number): number
		return math.clamp(y / spec.peak, 0, 1)
	end
	spec.altitude = function(y: number): number
		return math.floor(spec.baseAlt + spec.frac(y) * (spec.summitAlt - spec.baseAlt))
	end
	spec.tempAt = function(y: number): number
		return spec.tempBase + (spec.tempTop - spec.tempBase) * spec.frac(y)
	end
	spec.zoneAt = function(y: number): string
		if y >= spec.peak - 6 then
			return string.upper(spec.id) .. " SUMMIT"
		end
		local f = spec.frac(y)
		local name = spec.baseName
		for _, z in spec.zones do
			if f >= z.f then
				name = z.name
			end
		end
		return name
	end
	-- base camp sits on the +X side of every mountain
	spec.baseCamp = spec.center + Vector3.new(spec.radius + 70, 0, -60)
	return spec
end

-- Four checkpoints. Index 0 (base camp) is in the valley; these are 1..3.
local function checkpoints(a1: number, a2: number, a3: number): { Pad }
	return {
		{ id = "CP1", f = 0.25, angle = a1 },
		{ id = "CP2", f = 0.5, angle = a2 },
		{ id = "CP3", f = 0.85, angle = a3 },
	}
end
Mountains.CHECKPOINT_NAMES = { [0] = "Base Camp", [1] = "Low Camp", [2] = "Halfway Camp", [3] = "High Camp" }

Mountains.Fuji = make({
	id = "Fuji",
	name = "Mount Fuji",
	center = Vector3.new(-1150, 0, 650),
	radius = 210,
	peak = 210,
	power = 1.7,
	noise = 18,
	ridges = 14,
	band = 12,
	jitter = 1,
	seed = 11,
	baseAlt = 2305,
	summitAlt = 3776,
	tempBase = 2,
	tempTop = -14,
	checkpoints = checkpoints(0.2, 0.3, 1.6),
	pads = {
		{ id = "Jizo", f = 0.3, angle = 3.1 },
		{ id = "Lanterns", f = 0.55, angle = 4.6, wall = true },
		{ id = "StagPhoto", f = 0.6, angle = 3.0 },
	},
	baseName = "Fuji Trailhead",
	zones = {
		{ f = 0.02, name = "Lava Fields" },
		{ f = 0.2, name = "6th Station" },
		{ f = 0.4, name = "7th Station" },
		{ f = 0.6, name = "8th Station" },
		{ f = 0.8, name = "9th Station" },
		{ f = 0.93, name = "Crater Rim" },
	},
	weather = { Clear = 6, Snow = 3, Fog = 3, Blizzard = 1 },
	reward = 150,
	icefall = 0,
	rockColor = Color3.fromRGB(78, 62, 60),
	rockTop = Color3.fromRGB(110, 86, 78),
	snowLine = 0.6,
})

Mountains.Everest = make({
	id = "Everest",
	name = "Mount Everest",
	center = Vector3.new(0, 0, 0),
	radius = 270,
	peak = 340,
	power = 1.15,
	noise = 40,
	ridges = 34,
	band = 15,
	jitter = 2,
	seed = 23,
	baseAlt = 5364,
	summitAlt = 8849,
	tempBase = -4,
	tempTop = -38,
	checkpoints = checkpoints(0.25, 0.8, 1.5),
	pads = {
		{ id = "Penguin", f = 0.12, angle = 3.3 },
		{ id = "Photo", f = 0.22, angle = 4.4 },
		{ id = "DevDoor", f = 0.33, angle = 2.4, wall = true },
		{ id = "Snowman", f = 0.4, angle = 5.3 },
		{ id = "Alien", f = 0.47, angle = 3.6, wall = true },
		{ id = "Pizza", f = 0.58, angle = 4.8 },
		{ id = "Toilet", f = 0.68, angle = 2.9 },
		{ id = "YetiCave", f = 0.76, angle = 4.1, wall = true },
		{ id = "WiFi", f = 0.82, angle = 5.8 },
	},
	baseName = "Everest Base Camp",
	zones = {
		{ f = 0.02, name = "Khumbu Icefall" },
		{ f = 0.15, name = "Western Cwm" },
		{ f = 0.3, name = "Lhotse Face" },
		{ f = 0.45, name = "Yellow Band" },
		{ f = 0.6, name = "South Col" },
		{ f = 0.75, name = "The Balcony" },
		{ f = 0.88, name = "The Step" },
	},
	weather = { Clear = 4, Snow = 4, Blizzard = 2, Whiteout = 1, Fog = 2, Tempest = 0.8 },
	reward = 400,
	icefall = 0.5,
	rockColor = Color3.fromRGB(99, 95, 98),
	rockTop = Color3.fromRGB(128, 124, 126),
	snowLine = 0.0,
})

Mountains.K2 = make({
	id = "K2",
	name = "K2 - The Savage Mountain",
	center = Vector3.new(1200, 0, -1200),
	radius = 380,
	peak = 560,
	power = 1.0,
	noise = 55,
	ridges = 50,
	band = 19,
	jitter = 3,
	seed = 37,
	baseAlt = 5150,
	summitAlt = 8611,
	tempBase = -8,
	tempTop = -48,
	checkpoints = checkpoints(0.3, 1.0, 1.8),
	pads = {
		{ id = "AbandonedCamp", f = 0.2, angle = 3.0 },
		{ id = "Radio", f = 0.42, angle = 4.3 },
		{ id = "PaleClimberPhoto", f = 0.55, angle = 2.4 },
		{ id = "Shadow", f = 0.66, angle = 5.2 },
		{ id = "MirrorIce", f = 0.8, angle = 3.6, wall = true },
	},
	baseName = "K2 Base Camp",
	zones = {
		{ f = 0.02, name = "Savage Glacier" },
		{ f = 0.12, name = "House's Chimney" },
		{ f = 0.25, name = "Black Pyramid" },
		{ f = 0.4, name = "The Ice Slopes" },
		{ f = 0.52, name = "The Shoulder" },
		{ f = 0.65, name = "Serac Alley" },
		{ f = 0.75, name = "The Bottleneck" },
		{ f = 0.85, name = "The Traverse" },
		{ f = 0.93, name = "Final Ridge" },
	},
	weather = { Clear = 2, Snow = 3, Blizzard = 3, Whiteout = 2, Fog = 2, Tempest = 3 },
	reward = 1000,
	icefall = 1,
	gate = "Everest",
	rockColor = Color3.fromRGB(64, 62, 68),
	rockTop = Color3.fromRGB(90, 88, 94),
	snowLine = 0.0,
})

Mountains.list = { Mountains.Fuji, Mountains.Everest, Mountains.K2 }
Mountains.byId = {
	Fuji = Mountains.Fuji,
	Everest = Mountains.Everest,
	K2 = Mountains.K2,
}

-- Which mountain is this position on (or nearest to)? Returns the spec,
-- whether you're actually on its slopes, and how far up you are (0-1).
function Mountains.at(pos: Vector3): (Spec, boolean, number)
	local best: Spec = Mountains.Everest
	local bestD = math.huge
	for _, m in Mountains.list do
		local rel = pos - m.center
		local d = Vector3.new(rel.X, 0, rel.Z).Magnitude - m.radius
		if d < bestD then
			best, bestD = m, d
		end
	end
	local on = bestD < 4 and pos.Y > 1.5
	return best, on, if on then best.frac(pos.Y) else 0
end

return Mountains
