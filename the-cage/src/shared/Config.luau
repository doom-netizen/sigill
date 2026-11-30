--!strict
-- Central tuning values. Everything gameplay-related that a designer might tweak lives here.

local Config = {}

Config.GAME_NAME = "THE CAGE"
Config.GAME_QUOTE = "A game on Combative Sport and Prize Fighting"
Config.GAME_SUBTITLE = "LEVEL B3  //  UNDERGROUND"

-- Arena -------------------------------------------------------------------
Config.ARENA_CENTER = Vector3.new(0, 0, 0) -- floor level at Y = 0
Config.RING_RADIUS = 20 -- studs; inner edge of the chalk line. Touch past it = ring out.
Config.CHALK_WIDTH = 0.9
Config.FIGHTER_START_OFFSET = 9 -- distance from centre each fighter starts at

-- Fighter -----------------------------------------------------------------
Config.MAX_HP = 100
Config.MAX_STAMINA = 100
Config.STAMINA_REGEN = 30 -- per second
Config.STAMINA_REGEN_DELAY = 0.35 -- seconds after spending before regen starts
Config.STAMINA_COST_MULT = 0.45 -- scales every move's stamina cost (lower = tire slower)
Config.DODGE_STAMINA = 5
Config.BLOCK_STAMINA_DRAIN = 1 -- per second while holding guard
Config.BLOCKED_HIT_STAMINA_MULT = 0.7 -- stamina lost per point of damage you block
Config.FIGHT_WALKSPEED = 11
Config.BLOCK_WALKSPEED = 6
Config.LOBBY_WALKSPEED = 13

Config.PARRY_WINDOW = 0.2 -- seconds after pressing block that a hit counts as a parry
Config.SHIELD_PARRY_WINDOW = 0.26
Config.PARRY_STUN = 1.15 -- attacker stun on a successful parry
Config.PARRY_COUNTER_WINDOW = 1.0 -- defender's next hit inside this window deals bonus damage
Config.PARRY_COUNTER_BONUS = 1.5
Config.PARRY_WHIFF_LOCK = 0.45 -- spamming block: lockout before the next parry window can open
Config.GUARD_BREAK_STUN = 1.0
Config.DODGE_IFRAMES = 0.28
Config.DODGE_COOLDOWN = 0.9

Config.COMBO_WINDOW = 0.65 -- max seconds between inputs to continue a combo string
Config.COMBO_DAMAGE_SCALING = 0.92 -- each extra hit in a string multiplies damage
Config.HIT_RANGE_GRACE = 0.9 -- server-side lag allowance for reach

-- Knockdown ---------------------------------------------------------------
Config.KO_COUNT_SECONDS = 7 -- stay down longer than this = you lose
Config.GETUP_BASE_PRESSES = 12
Config.GETUP_PRESSES_PER_KNOCKDOWN = 7
Config.GETUP_DECAY = 1.6 -- progress lost per second if you stop mashing
Config.GETUP_HP_FRACTION = { 0.45, 0.3, 0.2, 0.12 } -- HP restored after 1st, 2nd, 3rd... knockdown
Config.GETUP_INVULN = 1.4

-- Spartan mode armour ------------------------------------------------------
Config.HELMET_DURABILITY = 26
Config.VEST_DURABILITY = 38
Config.HELMET_ABSORB = 0.7 -- fraction of head damage absorbed while intact
Config.VEST_ABSORB = 0.6
Config.SHIELD_BLOCK_REDUCTION = 0.95
Config.GUARD_BLOCK_REDUCTION = 0.75

-- Match -------------------------------------------------------------------
Config.INTRO_SECONDS = 5
Config.COUNTDOWN_SECONDS = 3
Config.ROUND_END_SECONDS = 4.5
Config.MATCH_END_SECONDS = 7
Config.ROUND_TIME_LIMIT = 180 -- safety valve: after this the round is decided on damage dealt

-- DogFight mode --------------------------------------------------------------
-- A chain-link cage replaces the chalk circle. Both fighters wear brass knuckles and get
-- a shot of adrenaline. No ring-outs, no 7-second count: it ends by DEATH or SERIOUS INJURY.
Config.DOGFIGHT_HP = 140
Config.BRASS_KNUCKLE_MULT = 1.05 -- punches / elbows deal 5% more damage
Config.ADRENALINE_STAMINA_COST = 0.6 -- endurance: moves cost less
Config.ADRENALINE_REGEN = 1.4 -- stamina refills faster
Config.ADRENALINE_HITSTUN = 0.85 -- shrug hits off quicker
Config.FENCE_RADIUS_PAD = 0.6 -- fence sits just outside where the chalk line was
Config.FENCE_HEIGHT = 9
-- Accumulated damage per body region before a fighter is SERIOUSLY INJURED (DogFight loss).
-- In every mode, heavily injured regions also change how you stand and move.
Config.INJURY_LIMITS = { head = 75, body = 95, larm = 60, rarm = 60, lleg = 55, rleg = 55 }
Config.INJURY_NAMES = {
	head = "FRACTURED SKULL",
	body = "BROKEN RIBS",
	larm = "SHATTERED LEFT ARM",
	rarm = "SHATTERED RIGHT ARM",
	lleg = "BROKEN LEFT LEG",
	rleg = "BROKEN RIGHT LEG",
}

-- Ranking -----------------------------------------------------------------
Config.POINTS = {
	WIN = 30,
	WIN_BO3_BONUS = 12,
	KO_BONUS = 8,
	RINGOUT_BONUS = 5,
	PARRY_BONUS = 1, -- per successful parry, capped
	PARRY_BONUS_CAP = 6,
	FLAWLESS_BONUS = 10,
	LOSS = -12,
	BOT_WIN = 6, -- small so bots cannot be farmed for rank
	BOT_LOSS = 0,
}

-- Data --------------------------------------------------------------------
Config.DATASTORE_NAME = "TheCage_Profiles_v1"
Config.LEADERBOARD_NAME = "TheCage_Points_v1"
Config.LOBBY_CODE_LENGTH = 4
Config.AUTOSAVE_INTERVAL = 120

-- Optional sound ids. Leave "" to skip. Fill with your own uploaded / toolbox audio ids
-- ("rbxassetid://123") for punches, crowd etc. The rbxasset:// paths ship with every client.
Config.SOUNDS = {
	Swing = "rbxasset://sounds/swordslash.wav",
	HeavySwing = "rbxasset://sounds/swordlunge.wav",
	Hit = "",
	HeavyHit = "",
	Block = "",
	Parry = "rbxasset://sounds/electronicpingshort.wav",
	ArmorBreak = "",
	BodyFall = "",
	Click = "rbxasset://sounds/clickfast.wav",
	Hover = "rbxasset://sounds/button.wav",
	CrowdLoop = "",
	AmbientHum = "",
	Bell = "",
}

return Config
