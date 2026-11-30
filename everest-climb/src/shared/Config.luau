-- Config: every tunable number and every joke lives here.
-- Mountain shapes live in Mountains.luau.

local Config = {}

Config.SLAB = 8 -- thickness of the walkable snow layer on every terrace
Config.CREVASSE_WIDTH = 14
Config.WORLD_MIN = Vector3.new(-1500, 0, -1700)
Config.WORLD_MAX = Vector3.new(1750, 0, 950)
Config.VALLEY_ALT = 4800 -- altitude shown when you're between mountains

Config.WALK_SPEED = 18
Config.LADDER_LENGTH = 14 -- studs (Extendable Ladder upgrade adds more)
Config.CLIMB_SPEED = 8 -- ice pick climbing speed (studs/s)

-- GAME PASS: Personal Checkpoint. Create a game pass in the Creator Dashboard
-- and paste its id here. While it's 0, everyone gets the flag in Studio
-- (so you can test it) and nobody gets it in a live game.
Config.CHECKPOINT_PASS_ID = 0

-- Day/night. A full day takes this many real minutes (0 = always 9:18 am).
Config.DAY_MINUTES = 24
Config.START_CLOCK = 9.3
Config.NIGHT_TEMP = -6

---------------------------------------------------------------------------
-- COLD & EXHAUSTION
---------------------------------------------------------------------------
Config.COLD_RATE = 0.0175 -- warmth lost per second per degree below zero
Config.HEAT_RATE = 14 -- warmth regained per second by a fire
Config.ENERGY_WALK = 0.075 -- energy per second while walking (x altitude)
Config.ENERGY_CLIMB = 0.45 -- energy per second while climbing (x altitude)
Config.ENERGY_REST = 0.5 -- energy per second standing still
Config.ENERGY_FIRE = 3 -- energy per second by a fire
Config.SLEEP_SECONDS = 7

---------------------------------------------------------------------------
-- WEATHER. Each mountain runs its own weather (see Mountains.weather).
---------------------------------------------------------------------------
Config.WEATHER = {
	Clear = {
		min = 70, max = 120, temp = 0, snow = 0, wind = 0,
		density = 0.526, haze = 0, cover = 0.711, brightness = 3.2,
		color = Color3.fromRGB(199, 212, 228),
		forecast = "Clear skies! Enjoy it. It won't last.",
	},
	Snow = {
		min = 50, max = 90, temp = -5, snow = 70, wind = 6,
		density = 0.6, haze = 1, cover = 0.85, brightness = 2.4,
		color = Color3.fromRGB(205, 214, 228),
		forecast = "Light snow. Every flake is a tiny 1x1 plate. Retro!",
	},
	Blizzard = {
		min = 35, max = 60, temp = -15, snow = 230, wind = 34,
		density = 0.76, haze = 3, cover = 0.95, brightness = 1.6,
		color = Color3.fromRGB(214, 222, 234),
		forecast = "BLIZZARD! Walking into the wind is slow. Find a fire or pitch your tent!",
	},
	Whiteout = {
		min = 20, max = 35, temp = -20, snow = 300, wind = 45,
		density = 0.88, haze = 6, cover = 1, brightness = 1.2,
		color = Color3.fromRGB(235, 238, 243),
		forecast = "WHITEOUT. You can't see. Neither can the Yeti. Probably.",
	},
	Fog = {
		min = 40, max = 70, temp = -8, snow = 12, wind = 2,
		density = 0.8, haze = 2, cover = 0.9, brightness = 2,
		color = Color3.fromRGB(180, 190, 205),
		forecast = "Freezing fog rolls in. Stay on the trail. Don't follow anyone you don't know.",
	},
	Tempest = {
		min = 30, max = 50, temp = -25, snow = 320, wind = 60,
		density = 0.84, haze = 5, cover = 1, brightness = 0.9,
		color = Color3.fromRGB(150, 160, 180),
		forecast = "!! TEMPEST !! Violent gusts and FALLING ICE. Stand still to brace. Get off the cliffs!",
		violent = true,
	},
}
Config.WEATHER_ORDER = { "Clear", "Snow", "Blizzard", "Whiteout", "Fog", "Tempest" }

-- Tempest hazards
Config.GUST_SPEED = 55 -- how hard a gust shoves you (studs/s)
Config.ICEFALL_KNOCK = 70

---------------------------------------------------------------------------
-- ECONOMY: Yak Bucks
---------------------------------------------------------------------------
Config.CURRENCY = "Yak Bucks"
Config.REWARD_SECRET = 40
Config.REWARD_CLUE = 25
Config.REWARD_LEGEND = 60
Config.REWARD_CHECKPOINT = 5
Config.REWARD_FINAL = 1000

Config.UPGRADES = {
	{ id = "Jacket", name = "Insulated Jacket", desc = "Lose warmth slower.", costs = { 100, 250, 500 }, values = { 0.2, 0.35, 0.5 }, unit = "less cold" },
	{ id = "Oxygen", name = "Oxygen Tank", desc = "Get exhausted slower up high.", costs = { 150, 350, 700 }, values = { 0.25, 0.45, 0.65 }, unit = "less tiring" },
	{ id = "Gloves", name = "Climbing Gloves", desc = "Climb faster with the ice pick.", costs = { 80, 200, 400 }, values = { 0.25, 0.5, 0.75 }, unit = "faster" },
	{ id = "LadderExt", name = "Extendable Ladder", desc = "A longer ladder reaches taller cliffs.", costs = { 150, 400 }, values = { 6, 12 }, unit = "studs" },
	{ id = "Boots", name = "Snow Boots", desc = "Walk faster.", costs = { 100, 250, 500 }, values = { 1, 2, 3 }, unit = "speed" },
	{ id = "Crampons", name = "Crampons", desc = "Gusts and icefall shove you less.", costs = { 120, 400 }, values = { 0.4, 0.75 }, unit = "less shove" },
	{ id = "Helmet", name = "Climbing Helmet", desc = "Falling ice bonks off your head. Mostly.", costs = { 300 }, values = { 0.85 }, unit = "less bonk" },
	{ id = "Thermos", name = "Thermos", desc = "Carry hot cocoa with you. Refills at camps and when you sleep.", costs = { 100, 250, 450 }, values = { 1, 2, 3 }, unit = "cups" },
	{ id = "Headlamp", name = "Headlamp", desc = "See in the dark. See things IN the dark.", costs = { 150 }, values = { 1 }, unit = "" },
}

---------------------------------------------------------------------------
-- SECRETS (Easter eggs). All OFF the main trail: keep walking PAST the
-- ladder / ice wall / ramp instead of going up it, or wander the valley.
---------------------------------------------------------------------------
Config.SECRETS = {
	-- Everest
	{ id = "Penguin", name = "Lost Penguin", title = "SECRET: The Lost Penguin",
		text = "A penguin. On Everest. It stares at you and says: \"Don't. I KNOW I'm on the wrong pole.\"" },
	{ id = "DevDoor", name = "Staff Only Door", title = "SECRET: Staff Only",
		text = "You open the door. Inside: a desk, a cold pizza and a sticky note that says \"TODO: finish mountain\". You close the door and pretend you saw nothing." },
	{ id = "Snowman", name = "Chillin' Snowman", title = "SECRET: The Chillin' Snowman",
		text = "A snowman in sunglasses, relaxing in a beach chair under an umbrella. He's living his best life. Chillin'. Literally." },
	{ id = "Alien", name = "Frozen Alien", title = "SECRET: ALIEN IN THE ICE",
		text = "A little green alien, frozen solid inside the mountain wall. Arms out. Eyes open. Nobody knows how long it's been here, or how it got inside a mountain." },
	{ id = "Pizza", name = "Pizza Guy", title = "SECRET: Pizza Delivery",
		text = "A frozen pizza delivery guy. \"Large pepperoni for... 'The Summit'? I've been looking for six years. Is anyone going to tip me?\"" },
	{ id = "Toilet", name = "Golden Toilet", title = "SECRET: World's Highest Toilet",
		text = "A solid gold toilet at 8,000 meters. You flush it. You hear it go ALL the way down to base camp. Somebody down there just screamed." },
	{ id = "Vending", name = "Altitude Vending Machine", title = "SECRET: Altitude Vending",
		text = "AIR: $99.99 (SOLD OUT). SNACKS: $2.00 (frozen into one giant snack). You press every button anyway." },
	{ id = "WiFi", name = "Mountain Wi-Fi", title = "SECRET: FIVE BARS!",
		text = "A Wi-Fi router duct-taped to a rock. Full signal! 1 new message from Mom: \"are u wearing a jacket\"" },
	{ id = "YetiCave", name = "The Yeti's Cave", title = "CRYPTID FOUND: THE YETI",
		text = "THE YETI: \"Okay. You found me. Please don't tell the internet.\" He's watching TV... and the TV is showing YOU. Right now. Mystery solved?? (It is not.)" },
	-- Valley
	{ id = "IceWorm", name = "Lake Brr", title = "MYSTERY: The Thing Under Lake Brr",
		text = "Something long and dark swims under the ice. Scientists say it's \"just a shadow\". Shadows don't have that many teeth. UNSOLVED." },
	{ id = "Socks", name = "Lost Sock Dimension", title = "SECRET: The Lost Sock Dimension",
		text = "So THIS is where every sock your dryer ever ate ends up. You spot one of yours. You leave it. It has a new life now." },
	{ id = "Telescope", name = "Coin Telescope", title = "EERIE: The Telescope",
		text = "You drop a coin in and look at K2's ridge. There's a tall, thin figure standing perfectly still up there. You blink. It's gone. The telescope's photo slot spits out a picture anyway." },
	-- Fuji
	{ id = "Jizo", name = "Stone Statue", title = "EERIE: The Little Statue",
		text = "A little stone statue with a red bib. You're sure it was facing the cliff when you walked up. It's facing you now. It will always be facing you." },
	{ id = "Lanterns", name = "Lantern Path", title = "EERIE: The Lantern Path",
		text = "A line of paper lanterns, freshly lit, leading straight into solid rock. There are no footprints in the snow. Not even yours, behind you." },
	-- K2
	{ id = "AbandonedCamp", name = "Abandoned Camp", title = "EERIE: The Abandoned Camp",
		text = "A tent, cut open FROM THE INSIDE. Boots still here. A notebook: \"Day 4. It knocks. Three knocks. Always three. Tonight I'm not answering.\" The footprints lead to the edge... and stop." },
	{ id = "Radio", name = "Old Radio", title = "EERIE: The Numbers Station",
		text = "Static... then a flat voice: \"...seven... three... nine... it is under the ice... it is under the ice... seven... three...\" You switch it off. It keeps talking for a second." },
	{ id = "Shadow", name = "The Wrong Shadow", title = "EERIE: The Wrong Shadow",
		text = "A long shadow of a very tall person lies across the snow. Nobody is standing here. Nothing is standing here. The shadow points TOWARDS the sun." },
	{ id = "MirrorIce", name = "Mirror Ice", title = "EERIE: The Mirror Ice",
		text = "A sheet of ice polished like a mirror. You see yourself. You wave. Your reflection waves back... a second late. Then it smiles. You weren't smiling." },
}

-- The Yeti mystery: find all 4 clues to unseal the cave at Everest's Balcony.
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
-- LEGENDS: cryptids that are mostly rumor. You document one by getting a
-- (terrible, grainy) photo of it. Some you never see at all.
---------------------------------------------------------------------------
Config.LEGENDS = {
	{ id = "Yeti", name = "The Yeti", where = "Everest & K2, in blizzards",
		rumor = "Huge. Pale. Walks upright through storms and is gone before the snow settles." },
	{ id = "TallMan", name = "The Tall Man of the Ridge", where = "Any ridge, in fog or at night",
		rumor = "Twelve feet tall and thin as a ski pole. Stands on ridges, perfectly still. Never moves while you're looking. Never there when you look again." },
	{ id = "PaleClimber", name = "The Pale Climber", where = "Ahead of you on the trail, in snow and fog",
		rumor = "A climber in an old red coat, always a little way up the trail. Never gets closer. Leaves no footprints. Climbing since 1924, some say." },
	{ id = "Knocker", name = "The Knocker", where = "Outside your tent, at night",
		rumor = "Nobody has seen it. Everyone has heard it. Three knocks on your tent in the dark. Always three. Never any footprints in the morning." },
	{ id = "Stag", name = "The Hollow Stag", where = "Mount Fuji, in fog or at night",
		rumor = "A stag with antlers like dead branches and nothing where its face should be. Only ever seen on Fuji. Only ever seen once." },
	{ id = "Worm", name = "The Thing Under Lake Brr", where = "Lake Brr, in the valley",
		rumor = "Long. Dark. Under the ice. Some say it's a shadow. Shadows don't have that many teeth." },
	{ id = "Watcher", name = "The Watcher in the Ice", where = "???",
		rumor = "Every rumor ends the same way: 'it felt like something was watching.' Something was." },
}

-- How OFTEN scary stuff happens. It's meant to be rare - a story you tell
-- your friends, not something that happens every few minutes.
Config.RUMOR_FIRST_DELAY = 600 -- seconds before the first radio rumor + photo
Config.RUMOR_MIN = 900 -- then one every 15-25 minutes
Config.RUMOR_MAX = 1500
Config.EERIE_FIRST_DELAY = 480 -- no personal scares in your first 8 minutes
Config.EERIE_CHANCE = 0.12 -- checked every 30s, only in fog / storms / at night
Config.EERIE_COOLDOWN_MIN = 600 -- after something happens: 10-20 min of peace
Config.EERIE_COOLDOWN_MAX = 1200
Config.KNOCK_CHANCE = 0.12 -- chance of knocks when sleeping at night / in a storm

Config.RUMOR_SOURCES = {
	"a Sherpa named Pemba", "a guy called Steve", "a German climber", "two hikers from Ohio",
	"a weather researcher", "a lost tourist in flip-flops", "a very nervous yak herder", "an influencer (no followers)",
	"a retired ski instructor", "Dave the Sherpa's cousin Gary",
}

Config.RUMOR_ENDINGS = {
	"They took one photo. Then it was gone. Nobody's seen it since.",
	"The photo was developed this morning. It's pinned on the radio shack wall.",
	"They swear it's real. The photo is all that's left.",
	"Search parties found nothing. Not even tracks.",
	"Their camera only had one shot left. Lucky.",
}

---------------------------------------------------------------------------
-- JOKES
---------------------------------------------------------------------------
Config.CREVASSE_MESSAGES = {
	"You fell into a crevasse. A penguin saw. He's telling everyone.",
	"Crevasse: 1. You: 0.",
	"Gravity still works up here. Who knew?",
	"A very tired helicopter carried you back.",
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
	"Find a campfire, drink cocoa, or pitch your TENT and sleep!",
	"Brr. Your teeth are chattering in Morse code. It says 'HELP'.",
	"Hot cocoa would be really nice right about now. Hint hint.",
}

Config.TIRED_QUIPS = {
	"You're exhausted. Equip your TENT and set up camp. Even on a cliff face!",
	"Your legs have stopped taking your calls. Time to camp.",
	"So... tired... Pitch your tent and sleep it off.",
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
	"Cold or tired? Pitch your tent and sleep. You can even hang it off an ice wall. Real climbers do that.",
	"Weird stuff hides on the far side of the mountains. Nobody climbs that way. That's the point.",
	"There's something frozen in the wall up at Lhotse Face. Don't stare at it too long.",
	"The lake at base camp? I don't swim there. Nobody swims there. Don't ask.",
	"Ice pick for any rock. Ladder for the big walls. Plant the ladder, climb it, plant it again higher. Easy! (It is not easy.)",
	"Bring each Summit Stone to the old monastery. Fuji, Everest, K2. Then we'll talk.",
	"If you hear three knocks on your tent tonight... don't answer. Just don't.",
	"See someone in a red coat up ahead on the trail? Don't try to catch up.",
	"Gary at the gear shop sells upgrades for Yak Bucks. You get Bucks for summits and secrets.",
	"K2 eats Everest climbers for breakfast. Get every upgrade you can afford first.",
}

return Config
