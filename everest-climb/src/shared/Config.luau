-- Config: every tunable number and every joke lives here.
-- Shared by server and client (ReplicatedStorage.Shared.Config).

local Config = {}

---------------------------------------------------------------------------
-- MOUNTAIN SHAPE
-- The mountain is a stepped pyramid of studded blocks. Block k is a square
-- of half-size R[k]. The ring left on top of block k (between R[k+1] and
-- R[k]) is "terrace k": the walkable trail. Cliffs between terraces can only
-- be crossed with tools (or the occasional ramp). Jumping is disabled.
---------------------------------------------------------------------------
Config.SLAB = 8 -- thickness of the walkable snow layer on every terrace
Config.R = { [0] = 250, [1] = 214, [2] = 180, [3] = 148, [4] = 118, [5] = 90, [6] = 66, [7] = 46, [8] = 30, [9] = 16 }
Config.LAST_TERRACE = 8 -- terraces 0..8, block 9 is the summit
Config.SUMMIT_BLOCK = 9
Config.GROUND_HALF = 700

function Config.H(k: number): number
	if k < 0 then
		return 0
	end
	return 30 + 32 * k
end

Config.SUMMIT_Y = Config.H(Config.SUMMIT_BLOCK)

-- Real-world altitude shown on the HUD (base camp -> summit).
Config.BASE_ALT = 5364
Config.SUMMIT_ALT = 8849

function Config.altitude(y: number): number
	local f = math.clamp(y / Config.SUMMIT_Y, 0, 1)
	return math.floor(Config.BASE_ALT + f * (Config.SUMMIT_ALT - Config.BASE_ALT))
end

-- Which terrace a height belongs to (-1 = base camp ground, 9 = summit).
function Config.terraceAt(y: number): number
	local best = -1
	for k = 0, Config.SUMMIT_BLOCK do
		if y >= Config.H(k) - 3 then
			best = k
		end
	end
	return best
end

Config.ZONE_NAMES = {
	[-1] = "Base Camp",
	[0] = "Khumbu Icefall",
	[1] = "Camp 1",
	[2] = "Western Cwm",
	[3] = "Camp 2",
	[4] = "Lhotse Face",
	[5] = "Yellow Band (Camp 3)",
	[6] = "South Col (Camp 4)",
	[7] = "The Balcony",
	[8] = "The Step",
	[9] = "THE SUMMIT",
}

-- How you get from terrace k up to terrace k+1 (k = -1 is the ground).
--   ramp   : walk up a snowy ramp
--   truss  : a fixed ladder that is always there
--   ladder : an orange ladder marker; equip the Ladder tool and click near it
--   ice    : a blue ice wall; equip the Ice Axe and walk into it
Config.ASCENT = {
	[-1] = "ramp",
	[0] = "truss",
	[1] = "ladder",
	[2] = "ramp",
	[3] = "ice",
	[4] = "ice",
	[5] = "ladder",
	[6] = "ramp",
	[7] = "ice",
	[8] = "truss",
}

-- Crevasses cut across the trail halfway around each terrace.
--   bridge : lay the Ladder across it (Khumbu-style)
--   rope   : equip the Rope, click a rope post, then cross hand-over-hand
Config.CREVASSE = {
	[0] = "bridge",
	[1] = "rope",
	[2] = "bridge",
	[4] = "rope",
	[5] = "bridge",
	[6] = "rope",
	[8] = "rope",
}
Config.CREVASSE_WIDTH = 14

-- Camps have a fire (warmth), hot cocoa and Dave the Sherpa.
Config.CAMPS = {
	[1] = "Camp 1",
	[3] = "Camp 2",
	[5] = "Camp 3",
	[6] = "Camp 4",
	[8] = "Last Snack Stop",
}

-- Tool pickups. Ground pickup is at base camp.
Config.PICKUPS = {
	[-1] = "Ladder",
	[1] = "Rope",
	[3] = "Ice Axe",
}

Config.WALK_SPEED = 18
Config.TOOL_RANGE = 16 -- how close you must be to a marker/post to use a tool on it
Config.DEPLOY_SECONDS = 150 -- ladders and ropes stay up this long

---------------------------------------------------------------------------
-- COLD
---------------------------------------------------------------------------
function Config.tempAt(y: number): number
	return -4 - 34 * math.clamp(y / Config.SUMMIT_Y, 0, 1)
end
Config.COLD_RATE = 0.0175 -- warmth lost per second per degree below zero
Config.HEAT_RATE = 14 -- warmth regained per second by a fire

---------------------------------------------------------------------------
-- WEATHER
---------------------------------------------------------------------------
Config.WEATHER = {
	Clear = {
		weight = 4, min = 70, max = 120, temp = 0, snow = 0, wind = 0,
		density = 0.526, haze = 0, cover = 0.711, brightness = 3.2,
		color = Color3.fromRGB(199, 212, 228),
		forecast = "Clear skies! Enjoy it. It won't last.",
	},
	Snow = {
		weight = 4, min = 50, max = 90, temp = -5, snow = 70, wind = 6,
		density = 0.6, haze = 1, cover = 0.85, brightness = 2.4,
		color = Color3.fromRGB(205, 214, 228),
		forecast = "Light snow. Every flake is a tiny 1x1 plate. Retro!",
	},
	Blizzard = {
		weight = 2, min = 35, max = 60, temp = -15, snow = 230, wind = 34,
		density = 0.76, haze = 3, cover = 0.95, brightness = 1.6,
		color = Color3.fromRGB(214, 222, 234),
		forecast = "BLIZZARD! Walking into the wind is slow. Find a fire!",
	},
	Whiteout = {
		weight = 1, min = 20, max = 35, temp = -20, snow = 300, wind = 45,
		density = 0.88, haze = 6, cover = 1, brightness = 1.2,
		color = Color3.fromRGB(235, 238, 243),
		forecast = "WHITEOUT. You can't see. Neither can the Yeti. Probably.",
	},
	Fog = {
		weight = 2, min = 40, max = 70, temp = -8, snow = 12, wind = 2,
		density = 0.8, haze = 2, cover = 0.9, brightness = 2,
		color = Color3.fromRGB(180, 190, 205),
		forecast = "Freezing fog rolls in. Something is watching. (It's fine.)",
	},
}
Config.WEATHER_ORDER = { "Clear", "Snow", "Blizzard", "Whiteout", "Fog" }

---------------------------------------------------------------------------
-- SECRETS (Easter eggs). They are all OFF the main trail: the trick is to
-- keep walking PAST the ladder / ice wall / ramp instead of going up it, or
-- to wander away from the path at base camp.
---------------------------------------------------------------------------
Config.SECRETS = {
	{ id = "Penguin", name = "Lost Penguin", title = "SECRET: The Lost Penguin",
		text = "A penguin. On Everest. It stares at you and says: \"Don't. I KNOW I'm on the wrong pole.\"" },
	{ id = "DevDoor", name = "Staff Only Door", title = "SECRET: Staff Only",
		text = "You open the door. Inside: a desk, a cold pizza and a sticky note that says \"TODO: finish mountain\". You close the door and pretend you saw nothing." },
	{ id = "Snowman", name = "Chillin' Snowman", title = "SECRET: The Chillin' Snowman",
		text = "A snowman in sunglasses, relaxing in a beach chair under an umbrella. He's living his best life. Chillin'. Literally." },
	{ id = "Alien", name = "Frozen Alien", title = "SECRET: ALIEN IN THE ICE!",
		text = "A little green ALIEN frozen solid in the mountain wall! The note says: \"Landed for one selfie. Got stuck. DO NOT THAW.\" ...Did it just wink at you?" },
	{ id = "Pizza", name = "Pizza Guy", title = "SECRET: Pizza Delivery",
		text = "A frozen pizza delivery guy. \"Large pepperoni for... 'The Summit'? I've been looking for six years. Is anyone going to tip me?\"" },
	{ id = "Toilet", name = "Golden Toilet", title = "SECRET: World's Highest Toilet",
		text = "A solid gold toilet at 8,000 meters. You flush it. You hear it go ALL the way down to base camp. Somebody down there just screamed." },
	{ id = "Vending", name = "Altitude Vending Machine", title = "SECRET: Altitude Vending",
		text = "AIR: $99.99 (SOLD OUT). SNACKS: $2.00 (frozen into one giant snack). You press every button anyway." },
	{ id = "WiFi", name = "Mountain Wi-Fi", title = "SECRET: FIVE BARS!",
		text = "A Wi-Fi router duct-taped to a rock. Full signal! 1 new message from Mom: \"are u wearing a jacket\"" },
	{ id = "IceWorm", name = "Lake Brr", title = "MYSTERY: The Thing Under Lake Brr",
		text = "Something long and dark swims under the ice. Scientists say it's \"just a shadow\". Shadows don't have that many teeth. UNSOLVED." },
	{ id = "Socks", name = "Lost Sock Dimension", title = "SECRET: The Lost Sock Dimension",
		text = "So THIS is where every sock your dryer ever ate ends up. You spot one of yours. You leave it. It has a new life now." },
	{ id = "YetiCave", name = "The Yeti's Cave", title = "CRYPTID FOUND: THE YETI",
		text = "THE YETI: \"Okay. You found me. Please don't tell the internet.\" He's watching TV... and the TV is showing YOU. Right now. Mystery solved?? (It is not.)" },
}

-- The Yeti mystery: find all 4 clues to unseal the cave at The Balcony.
Config.YETI_CLUES = {
	{ id = "Photo", title = "YETI CLUE 1/4: Blurry Photo",
		text = "A blurry photo of... something big and white. Could be a Yeti. Could be a guy in a coat. Could be a thumb." },
	{ id = "Footprints", title = "YETI CLUE 2/4: Giant Footprints",
		text = "Huge footprints in the snow... and they go STRAIGHT UP THE CLIFF. That is not how feet work." },
	{ id = "Fur", title = "YETI CLUE 3/4: Tuft of Fur",
		text = "A tuft of white fur caught on a rock. It smells like wet dog and... mint toothpaste?" },
	{ id = "Journal", title = "YETI CLUE 4/4: Expedition Journal",
		text = "Journal, 1987. Last entry: \"He knows my name. He borrowed my TV remote. His cave is at The Balcony, past the ice.\"" },
}

---------------------------------------------------------------------------
-- JOKES
---------------------------------------------------------------------------
Config.CREVASSE_MESSAGES = {
	"You fell into a crevasse. A penguin saw. He's telling everyone.",
	"Crevasse: 1. You: 0.",
	"Gravity still works up here. Who knew?",
	"A very tired helicopter carried you back to your checkpoint.",
	"That crevasse was 3,000 meters deep. You're fine. Somehow.",
}

Config.FREEZE_MESSAGES = {
	"You turned into a popsicle. Flavor: Blue Raspberry.",
	"FROZEN SOLID. Your toes have filed a formal complaint.",
	"You froze. A passing yak licked you. Twice.",
	"Ice ice baby. (You are the ice. And the baby.)",
}

Config.COLD_QUIPS = {
	"Your nose is no longer on speaking terms with you.",
	"Find a campfire! Your fingers are turning into fish sticks.",
	"Brr. Your teeth are chattering in Morse code. It says 'HELP'.",
	"Hot cocoa would be really nice right about now. Hint hint.",
}

Config.ALTITUDE_QUIPS = {
	{ alt = 6000, text = "6,000 m! Your snacks have frozen. RIP snacks." },
	{ alt = 6500, text = "6,500 m! Your phone says 'No Service'. Your legs say 'No Thanks'." },
	{ alt = 7000, text = "7,000 m! Planes fly around this high. Wave at them!" },
	{ alt = 7500, text = "7,500 m! The air is so thin you can hear it giggling." },
	{ alt = 8000, text = "8,000 m! The Death Zone. Mostly it's just the Mildly Inconvenient Zone." },
	{ alt = 8500, text = "8,500 m! You can SEE the top! Don't look down. OK, look down a little." },
}

Config.DAVE_LINES = {
	"I've climbed this mountain 47 times. Mostly by accident.",
	"Pro tip: don't lick the ice axe. Trust me.",
	"The Yeti? Doesn't exist. (He still owes me 20 bucks.)",
	"Jumping? Up here? In THIS economy?",
	"Cold? Stand by the fire. Or drink cocoa. Or both. I'm not your mom.",
	"Some say if you go PAST the ladders instead of up them, you find weird stuff.",
	"I heard something green is frozen in the wall up at Lhotse Face. Something... with antennae.",
	"The lake at base camp? I don't swim there. Nobody swims there. Don't ask.",
	"Orange flags = ladder spots. Rope posts = rope spots. Blue ice = axe spot. Easy!",
	"Fun fact: there are 1,500 stars up here and I've named all of them Dave.",
}

return Config
