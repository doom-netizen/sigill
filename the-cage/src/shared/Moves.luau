--!strict
--[[
	Moves & fighting styles.
	Inputs: L = light, H = heavy, K = kick, S = signature special.
	Each style maps input strings (the last few inputs typed within Config.COMBO_WINDOW)
	to moves, so "LLK" for Muay Thai is the classic 1-2-kick, "LLLK" for Kickboxing is the
	Dutch 1-2-3-low-kick, Boxing uses the 1-6 punch numbering (1-2, 1-2-3, 1-2-5, 1-1-2, 1-4...).
	The same data is read by the client (prediction / animation) and server (authority).
]]

local AnimationLibrary = require(script.Parent.AnimationLibrary)
local Config = require(script.Parent.Config)

export type Move = {
	id: string,
	name: string,
	anim: string,
	dmg: number,
	stamina: number,
	range: number,
	arc: number, -- degrees either side of facing
	hitstun: number,
	knockback: number,
	lift: number?,
	reaction: string,
	target: string, -- "head" | "body" | "legs"
	wound: string, -- "bruise" | "cut" | "blunt"
	lunge: number?, -- forward studs/sec burst for the attacker
	staminaDamage: number?, -- extra stamina drained from the victim
	guardDamage: number?, -- multiplier on stamina drained when blocked
	parryable: boolean,
	heavy: boolean,
	cooldown: number?, -- per-move cooldown (specials)
	iframesStart: number?, -- invulnerable for this long at startup (evasive specials)
	hitTime: number, -- filled in from the animation
	duration: number,
	recovery: number, -- seconds after the hit before you can act again
}

local Moves: { [string]: Move } = {}

local function M(id: string, name: string, def: { [string]: any })
	local anim = def.anim or id
	local hit = AnimationLibrary.hitTime(anim)
	local dur = AnimationLibrary.duration(anim)
	local dmg = def.dmg
	local m: Move = {
		id = id,
		name = name,
		anim = anim,
		dmg = dmg,
		stamina = math.max(1, math.floor((def.stamina or (dmg * 0.8 + 3)) * Config.STAMINA_COST_MULT + 0.5)),
		range = def.range or 4.2,
		arc = def.arc or 65,
		hitstun = def.hitstun or (0.25 + dmg * 0.025),
		knockback = def.knockback or (dmg * 0.9),
		lift = def.lift,
		reaction = def.reaction or "hit_head_back",
		target = def.target or "head",
		wound = def.wound or "bruise",
		lunge = def.lunge,
		staminaDamage = def.staminaDamage,
		guardDamage = def.guardDamage or 1,
		parryable = if def.parryable == nil then true else def.parryable,
		heavy = def.heavy or dmg >= 13,
		cooldown = def.cooldown,
		iframesStart = def.iframesStart,
		hitTime = hit,
		duration = dur,
		recovery = def.recovery or math.max(0.08, (dur - hit) * 0.55),
	}
	Moves[id] = m
end

-- Punches ------------------------------------------------------------------
M("jab", "Jab (1)", { dmg = 4, range = 4.3, hitstun = 0.22, knockback = 6, reaction = "hit_head_back", stamina = 4 })
M("double_jab", "Double Jab (1-1)", { dmg = 5, range = 4.4, knockback = 7, reaction = "hit_head_back", stamina = 5 })
M("cross", "Cross (2)", { dmg = 7, range = 4.5, knockback = 12, reaction = "hit_head_back" })
M("lead_hook", "Lead Hook (3)", { dmg = 9, range = 3.9, knockback = 10, reaction = "hit_head_right", arc = 80 })
M("rear_hook", "Rear Hook (4)", { dmg = 10, range = 3.9, knockback = 11, reaction = "hit_head_left", arc = 80 })
M("lead_uppercut", "Lead Uppercut (5)", { dmg = 10, range = 3.4, knockback = 8, lift = 18, reaction = "hit_uppercut" })
M("rear_uppercut", "Rear Uppercut (6)", { dmg = 12, range = 3.4, knockback = 9, lift = 22, reaction = "hit_uppercut" })
M("jab_body", "Body Jab (1b)", { dmg = 5, target = "body", reaction = "hit_body", staminaDamage = 8, knockback = 5 })
M("cross_body", "Body Cross (2b)", { dmg = 7, target = "body", reaction = "hit_body", staminaDamage = 12, knockback = 8 })
M("liver_hook", "Liver Shot (3b)", { dmg = 9, range = 3.8, target = "body", reaction = "hit_liver", staminaDamage = 22, hitstun = 0.7, knockback = 6 })
M("rear_body_hook", "Rear Body Hook (4b)", { dmg = 9, range = 3.8, target = "body", reaction = "hit_body", staminaDamage = 16 })
M("overhand", "Overhand Right", { dmg = 13, range = 4.6, knockback = 16, reaction = "hit_head_left" })
M("haymaker", "Haymaker", { dmg = 18, range = 4.0, knockback = 22, reaction = "stagger_spin", arc = 85, guardDamage = 1.6 })
M("superman_punch", "Superman Punch", { dmg = 13, range = 4.8, knockback = 16, lunge = 34, reaction = "hit_head_back", cooldown = 3 })
M("bolo_punch", "Bolo Punch", { dmg = 14, range = 3.5, knockback = 10, lift = 20, reaction = "hit_uppercut", cooldown = 4 })
M("spinning_backfist", "Spinning Backfist", { dmg = 12, range = 4.4, knockback = 18, reaction = "hit_head_right", arc = 90, cooldown = 2.5 })
M("hammerfist", "Hammerfist", { dmg = 11, range = 3.6, knockback = 6, reaction = "hit_head_back", guardDamage = 1.4 })
M("cuban_counter", "Slip & Counter", { dmg = 11, range = 4.5, knockback = 14, reaction = "hit_head_back", iframesStart = 0.16, cooldown = 3 })
M("check_hook", "Check Hook", { dmg = 10, range = 3.9, knockback = 14, reaction = "stagger_spin", arc = 85, iframesStart = 0.12, cooldown = 3.5 })

-- Kicks ----------------------------------------------------------------------
M("teep", "Teep (Push Kick)", { dmg = 6, range = 5.2, target = "body", knockback = 46, reaction = "stagger_back", staminaDamage = 8 })
M("front_kick", "Front Kick", { dmg = 9, range = 5.0, target = "body", knockback = 30, reaction = "hit_body", staminaDamage = 10 })
M("roundhouse_low", "Low Kick", { dmg = 7, range = 4.7, target = "legs", knockback = 5, reaction = "hit_leg", staminaDamage = 10 })
M("roundhouse_body", "Body Roundhouse", { dmg = 12, range = 5.0, target = "body", knockback = 18, reaction = "hit_body", staminaDamage = 14, arc = 80 })
M("roundhouse_head", "Head Kick", { dmg = 18, range = 5.2, knockback = 22, reaction = "stagger_spin", arc = 80 })
M("lead_roundhouse", "Switch Kick", { dmg = 9, range = 5.0, target = "body", knockback = 14, reaction = "hit_body", staminaDamage = 10 })
M("side_kick", "Side Kick", { dmg = 11, range = 5.6, target = "body", knockback = 52, reaction = "stagger_back" })
M("spinning_back_kick", "Spinning Back Kick", { dmg = 17, range = 5.4, target = "body", knockback = 62, reaction = "stagger_back", staminaDamage = 20, cooldown = 4 })
M("axe_kick", "Axe Kick", { dmg = 16, range = 4.8, knockback = 8, reaction = "hit_head_back", guardDamage = 1.5 })
M("crescent_kick", "Crescent Kick", { dmg = 12, range = 4.9, knockback = 16, reaction = "hit_head_left", arc = 85 })
M("oblique_kick", "Oblique Kick", { dmg = 6, range = 4.4, target = "legs", knockback = 10, reaction = "hit_leg", staminaDamage = 12 })
M("stomp", "Stomp Kick", { dmg = 9, range = 4.4, target = "body", knockback = 34, reaction = "stagger_back" })
M("tornado_kick", "Tornado Kick", { dmg = 19, range = 5.3, knockback = 30, lift = 15, reaction = "stagger_spin", arc = 90, cooldown = 5 })
M("question_mark_kick", "Question Mark Kick", { dmg = 16, range = 5.2, knockback = 20, reaction = "hit_head_left", parryable = false })

-- Knees / elbows / head ----------------------------------------------------------
M("knee_rear", "Rear Knee", { dmg = 11, range = 3.4, target = "body", knockback = 14, lift = 10, reaction = "hit_body", staminaDamage = 14 })
M("knee_lead", "Lead Knee", { dmg = 9, range = 3.3, target = "body", knockback = 10, reaction = "hit_body", staminaDamage = 10 })
M("flying_knee", "Flying Knee", { dmg = 20, range = 4.2, knockback = 28, lift = 18, lunge = 40, reaction = "hit_uppercut", cooldown = 5 })
M("clinch_knee", "Clinch Knee", { dmg = 12, range = 3.2, target = "body", knockback = 8, reaction = "hit_body", staminaDamage = 16, parryable = false })
M("elbow_horizontal", "Horizontal Elbow", { dmg = 11, range = 3.1, wound = "cut", knockback = 9, reaction = "hit_head_left", arc = 85 })
M("elbow_lead", "Lead Elbow", { dmg = 9, range = 3.0, wound = "cut", knockback = 8, reaction = "hit_head_right", arc = 85 })
M("elbow_uppercut", "Uppercut Elbow", { dmg = 12, range = 3.0, wound = "cut", knockback = 8, lift = 14, reaction = "hit_uppercut" })
M("elbow_downward", "12-6 Elbow", { dmg = 14, range = 3.1, wound = "cut", knockback = 6, reaction = "hit_head_back", guardDamage = 1.5 })
M("spinning_elbow", "Spinning Elbow", { dmg = 16, range = 3.3, wound = "cut", knockback = 18, reaction = "stagger_spin", arc = 90, cooldown = 3 })
M("headbutt", "Headbutt", { dmg = 14, range = 2.9, wound = "cut", knockback = 14, reaction = "hit_head_back", parryable = false, cooldown = 4 })

-- Baton & shield ------------------------------------------------------------------
M("baton_swing", "Baton Swing", { dmg = 9, range = 5.0, wound = "blunt", knockback = 12, reaction = "hit_baton", arc = 80 })
M("baton_backhand", "Baton Backhand", { dmg = 9, range = 5.0, wound = "blunt", knockback = 12, reaction = "hit_head_right", arc = 80 })
M("baton_overhead", "Overhead Strike", { dmg = 15, range = 5.0, wound = "blunt", knockback = 8, reaction = "hit_head_back", guardDamage = 1.4 })
M("baton_thrust", "Baton Thrust", { dmg = 8, range = 5.6, target = "body", wound = "blunt", knockback = 28, reaction = "hit_body", staminaDamage = 12 })
M("baton_low_sweep", "Leg Sweep", { dmg = 8, range = 4.6, target = "legs", wound = "blunt", knockback = 8, reaction = "hit_leg", staminaDamage = 14, arc = 85 })
M("baton_flurry", "Baton Flurry", { dmg = 21, range = 5.0, wound = "blunt", knockback = 16, reaction = "stagger_spin", guardDamage = 1.3, cooldown = 3 })
M("shield_bash", "Shield Bash", { dmg = 6, range = 4.0, target = "body", wound = "bruise", knockback = 44, reaction = "stagger_back", guardDamage = 2.4, staminaDamage = 10 })
M("shield_charge", "Shield Charge", { dmg = 10, range = 5.5, target = "body", wound = "bruise", knockback = 75, lunge = 46, reaction = "stagger_back", guardDamage = 2.5, cooldown = 5 })
M("shield_uppercut", "Shield Uppercut", { dmg = 9, range = 3.8, wound = "bruise", knockback = 10, lift = 18, reaction = "hit_uppercut", guardDamage = 1.6 })

---------------------------------------------------------------------------
export type Style = {
	id: string,
	name: string,
	tagline: string,
	description: string,
	idle: string,
	stats: { power: number, speed: number, defense: number, reach: number },
	combos: { [string]: string },
	special: string,
	blockHold: string,
	parryAnim: string,
	speedMult: number,
	damageMult: number,
	blockReduction: number,
	hidden: boolean?,
}

local Styles: { [string]: Style } = {}
local StyleOrder: { string } = {}

local function S(def: Style)
	Styles[def.id] = def
	table.insert(StyleOrder, def.id)
end

S({
	id = "boxing",
	name = "BOXING",
	tagline = "Hands of stone. Feet of a dancer.",
	description = "The sweet science. Fastest hands in the garage, the best guard, numbered combos straight off the heavy bag. No kicks - K throws body shots instead.",
	idle = "idle_boxing",
	stats = { power = 3, speed = 5, defense = 5, reach = 3 },
	combos = {
		L = "jab", LL = "cross", LLL = "lead_hook", LLLL = "rear_uppercut",
		LLH = "lead_uppercut", LH = "rear_hook", LLLH = "overhand", H = "overhand", HL = "lead_hook",
		HH = "rear_uppercut", K = "jab_body", LK = "cross_body", LLK = "liver_hook", KK = "rear_body_hook",
		KL = "lead_hook", LLKL = "lead_hook", LLLLL = "double_jab",
	},
	special = "check_hook",
	blockHold = "block_high_hold",
	parryAnim = "parry_lead",
	speedMult = 1.12,
	damageMult = 0.95,
	blockReduction = 0.8,
})

S({
	id = "muaythai",
	name = "MUAY THAI",
	tagline = "The art of eight limbs.",
	description = "Elbows, knees, shins. Tall stance and a high guard. Punishing clinch knees and the classic 1-2-kick. Signature: the Flying Knee.",
	idle = "idle_muaythai",
	stats = { power = 5, speed = 3, defense = 4, reach = 4 },
	combos = {
		L = "jab", LL = "cross", LLK = "roundhouse_body", LLL = "elbow_horizontal", LLLH = "elbow_downward",
		H = "knee_rear", HH = "clinch_knee", HHH = "elbow_uppercut", LH = "elbow_horizontal",
		K = "teep", KK = "roundhouse_body", KKK = "roundhouse_head", LK = "roundhouse_low", KH = "knee_lead",
		LLH = "elbow_uppercut", HL = "elbow_lead",
	},
	special = "flying_knee",
	blockHold = "block_high_hold",
	parryAnim = "parry_rear",
	speedMult = 0.96,
	damageMult = 1.08,
	blockReduction = 0.75,
})

S({
	id = "kickboxing",
	name = "KICKBOXING",
	tagline = "Punch to set it up. Kick to finish it.",
	description = "Dutch-style pressure. Hands flow into low kicks, switch kicks and a devastating spinning back kick that can launch people out of the circle.",
	idle = "idle_kickbox",
	stats = { power = 4, speed = 4, defense = 3, reach = 5 },
	combos = {
		L = "jab", LL = "cross", LLL = "lead_hook", LLLK = "roundhouse_low", LLK = "roundhouse_body",
		K = "roundhouse_body", KK = "lead_roundhouse", KKK = "roundhouse_head", LK = "roundhouse_low",
		H = "rear_hook", HK = "roundhouse_head", HL = "lead_uppercut", LH = "rear_hook", KL = "cross",
		LLH = "question_mark_kick",
	},
	special = "spinning_back_kick",
	blockHold = "block_high_hold",
	parryAnim = "parry_lead",
	speedMult = 1.0,
	damageMult = 1.0,
	blockReduction = 0.72,
})

S({
	id = "brawler",
	name = "STREET BRAWLER",
	tagline = "No rules. No gloves. No mercy.",
	description = "Slow, wild and terrifying. Haymakers, hammerfists, stomps and the headbutt. Shrugs off hits but leaves itself wide open.",
	idle = "idle_brawler",
	stats = { power = 5, speed = 2, defense = 2, reach = 3 },
	combos = {
		L = "lead_hook", LL = "rear_hook", LLL = "hammerfist", LLLL = "haymaker",
		H = "haymaker", HH = "haymaker_m", LH = "overhand", K = "stomp", KK = "front_kick", LK = "front_kick",
		LLH = "headbutt", HL = "hammerfist", KL = "rear_hook",
	},
	special = "headbutt",
	blockHold = "block_high_hold",
	parryAnim = "parry_rear",
	speedMult = 0.86,
	damageMult = 1.22,
	blockReduction = 0.62,
})

S({
	id = "karate",
	name = "KARATE",
	tagline = "One strike. One finish.",
	description = "Long-range side-on stance, explosive in-and-out blitzes and spinning techniques. Owns the edge of the circle with side kicks and the Tornado Kick.",
	idle = "idle_karate",
	stats = { power = 4, speed = 4, defense = 3, reach = 5 },
	combos = {
		L = "jab", LL = "cross", K = "front_kick", KK = "side_kick", KKK = "axe_kick",
		LK = "roundhouse_body", H = "crescent_kick", LH = "spinning_backfist", HH = "axe_kick", KL = "cross",
		LLK = "side_kick", HK = "spinning_back_kick",
	},
	special = "tornado_kick",
	blockHold = "block_high_hold",
	parryAnim = "parry_lead",
	speedMult = 1.04,
	damageMult = 1.0,
	blockReduction = 0.7,
})

S({
	id = "mma",
	name = "MMA",
	tagline = "Everything works. Nothing is wasted.",
	description = "A bit of everything: boxing combos, oblique and low kicks, elbows in close and the Superman Punch to close distance from anywhere.",
	idle = "idle_mma",
	stats = { power = 4, speed = 4, defense = 4, reach = 4 },
	combos = {
		L = "jab", LL = "cross", LLL = "lead_hook", LLK = "roundhouse_body", LLLK = "roundhouse_low",
		K = "oblique_kick", KK = "roundhouse_low", KKK = "roundhouse_body", H = "overhand", LH = "elbow_horizontal",
		HH = "knee_rear", HHH = "elbow_downward", KH = "superman_punch", HL = "lead_hook", LK = "roundhouse_low",
	},
	special = "superman_punch",
	blockHold = "block_high_hold",
	parryAnim = "parry_rear",
	speedMult = 1.0,
	damageMult = 1.0,
	blockReduction = 0.74,
})

S({
	id = "spartan",
	name = "SPARTAN",
	tagline = "Baton. Riot shield. Vest. Helmet.",
	description = "Spartan mode kit. Your shield blocks almost everything from the front and parries with a longer window. Armour soaks damage - until it breaks.",
	idle = "idle_spartan",
	stats = { power = 4, speed = 3, defense = 5, reach = 5 },
	combos = {
		L = "baton_swing", LL = "baton_backhand", LLL = "baton_overhead", LLLH = "baton_flurry",
		H = "baton_overhead", HH = "baton_thrust", K = "shield_bash", KK = "baton_low_sweep", KL = "baton_thrust",
		LK = "shield_bash", LLK = "shield_uppercut", HK = "shield_uppercut",
	},
	special = "shield_charge",
	blockHold = "block_shield_hold",
	parryAnim = "parry_shield",
	speedMult = 0.95,
	damageMult = 1.0,
	blockReduction = Config.SHIELD_BLOCK_REDUCTION,
	hidden = true, -- forced by Spartan mode, not selectable
})

-- Mirrored move aliases (for "haymaker_m" etc. and southpaw fighters)
for id, m in table.clone(Moves) do
	local mirrored = m.anim .. "_m"
	if AnimationLibrary.get(mirrored) then
		local copy = table.clone(m)
		copy.id = id .. "_m"
		copy.anim = mirrored
		-- Mirrored hooks hit the other side of the head
		if copy.reaction == "hit_head_left" then
			copy.reaction = "hit_head_right"
		elseif copy.reaction == "hit_head_right" then
			copy.reaction = "hit_head_left"
		end
		Moves[copy.id] = copy
	end
end

---------------------------------------------------------------------------
local MoveData = {}
MoveData.Moves = Moves
MoveData.Styles = Styles
MoveData.StyleOrder = StyleOrder

MoveData.SELECTABLE_STYLES = {} :: { string }
for _, id in StyleOrder do
	if not Styles[id].hidden then
		table.insert(MoveData.SELECTABLE_STYLES, id)
	end
end

function MoveData.getStyle(id: string?): Style
	return Styles[id or ""] or Styles.boxing
end

function MoveData.getMove(id: string): Move?
	return Moves[id]
end

-- Resolve the move for a new input given the combo buffer. Returns move id and new buffer.
-- Tries the longest suffix of (buffer .. input) that exists in the style's combo table,
-- so combos chain naturally and a broken string restarts from the single input.
function MoveData.resolve(style: Style, buffer: string, input: string, southpaw: boolean?): (string?, string)
	local seq = buffer .. input
	if #seq > 5 then
		seq = string.sub(seq, -5)
	end
	for start = 1, #seq do
		local sub = string.sub(seq, start)
		local id = if input == "S" and #sub == 1 then style.special else style.combos[sub]
		if id then
			if southpaw and Moves[id .. "_m"] then
				id = id .. "_m"
			end
			return id, sub
		end
	end
	return nil, ""
end

-- Flatten a style's combo table into a sorted list for the Moves menu.
function MoveData.comboList(style: Style): { { input: string, move: Move } }
	local list = {}
	for input, id in style.combos do
		local m = Moves[id]
		if m then
			table.insert(list, { input = input, move = m })
		end
	end
	table.sort(list, function(a, b)
		if #a.input ~= #b.input then
			return #a.input < #b.input
		end
		return a.input < b.input
	end)
	local sp = Moves[style.special]
	if sp then
		table.insert(list, { input = "S", move = sp })
	end
	return list
end

return MoveData
