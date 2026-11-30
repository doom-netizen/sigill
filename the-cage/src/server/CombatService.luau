--!strict
--[[
	Server-authoritative combat.
	Clients send *intent* ("I pressed light, I think that's a jab"). The server checks that the
	move belongs to the fighter's style, that they are free to act, have stamina, are off
	cooldown, then times the impact from the shared animation data and resolves it itself:
	range + facing arc, dodge i-frames, block (facing check), parry window, armour, wounds.

	Parry: press block within Config.PARRY_WINDOW of an incoming hit (and facing it).
	The attacker is stunned for Config.PARRY_STUN and the defender's next hit within
	Config.PARRY_COUNTER_WINDOW deals Config.PARRY_COUNTER_BONUS damage.
	Spamming block closes the parry window (Config.PARRY_WHIFF_LOCK).

	Knockdown: HP hits 0 -> you're down. Mash to fill the get-up meter. Still down after
	Config.KO_COUNT_SECONDS -> MatchService is told you lost by KO.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local MoveData = require(Shared.Moves)
local Remotes = require(Shared.Remotes)
local AnimationLibrary = require(Shared.AnimationLibrary)

local Wounds = require(script.Parent.Wounds)
local Armor = require(script.Parent.Armor)

local AnimRemote = Remotes.event("Anim")
local FXRemote = Remotes.event("FX")
local KnockRemote = Remotes.event("Knockback")
local CancelRemote = Remotes.event("Cancel")

export type Fighter = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	isBot: boolean,
	style: MoveData.Style,
	southpaw: boolean,
	allowed: { [string]: boolean },
	hp: number,
	stamina: number,
	lastStaminaUse: number,
	blocking: boolean,
	blockStart: number,
	lastParryTry: number,
	busyUntil: number,
	stunUntil: number,
	iframesUntil: number,
	counterUntil: number,
	dodgeReadyAt: number,
	comboCount: number,
	lastLandedAt: number,
	cooldowns: { [string]: number },
	attackToken: number,
	downed: boolean,
	downedAt: number,
	getup: number,
	getupNeeded: number,
	knockdowns: number,
	lastMash: number,
	stayDownFired: boolean,
	active: boolean,
	opponent: Fighter?,
	armored: boolean,
	stats: { damage: number, parries: number, hits: number, taken: number },
	lastAttrSync: number,
	currentMove: string?,
	rules: string, -- "standard" | "dogfight"
	maxHp: number,
	staminaCost: number,
	staminaRegen: number,
	hitstunMult: number,
	injury: { [string]: number },
	dead: boolean,
	out: boolean, -- seriously injured, can't continue
}

local INJURY_KEYS = { "head", "body", "larm", "rarm", "lleg", "rleg" }

local CombatService = {}

local fighters: { [Model]: Fighter } = {}

-- Callbacks other services subscribe to
CombatService.onKnockdown = {} :: { (Fighter, Fighter?) -> () }
CombatService.onStayDown = {} :: { (Fighter) -> () }
CombatService.onAttackStart = {} :: { (Fighter, MoveData.Move, number) -> () }
CombatService.onParried = {} :: { (Fighter, Fighter) -> () }
CombatService.onDeath = {} :: { (Fighter, Fighter?) -> () }
CombatService.onSeriousInjury = {} :: { (Fighter, string) -> () }

local function emit(list: { any }, ...)
	for _, fn in list do
		task.spawn(fn, ...)
	end
end

local function now(): number
	return os.clock()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

---------------------------------------------------------------------------
-- Animation + FX broadcasting
---------------------------------------------------------------------------
local function playAnim(f: Fighter, anim: string, speed: number?, opts: { [string]: any }?, skipOwner: boolean?)
	for _, p in Players:GetPlayers() do
		if not (skipOwner and p == f.player) then
			AnimRemote:FireClient(p, f.model, anim, speed or 1, opts)
		end
	end
end

local function fx(kind: string, data: { [string]: any })
	FXRemote:FireAllClients(kind, data)
end

local function applyKnockback(f: Fighter, velocity: Vector3, duration: number?)
	if f.player then
		KnockRemote:FireClient(f.player, velocity, duration or 0.16)
	else
		-- server-owned (bots): push with a short-lived LinearVelocity
		local att = f.root:FindFirstChild("KnockAtt") :: Attachment?
		if not att then
			local a = Instance.new("Attachment")
			a.Name = "KnockAtt"
			a.Parent = f.root
			att = a
		end
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.MaxForce = 1e6
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VectorVelocity = velocity
		lv.Parent = f.root
		task.delay(duration or 0.16, function()
			lv:Destroy()
		end)
	end
end
CombatService.applyKnockback = applyKnockback

local function syncAttributes(f: Fighter, force: boolean?)
	local t = now()
	if not force and t - f.lastAttrSync < 0.08 then
		return
	end
	f.lastAttrSync = t
	f.model:SetAttribute("HP", math.max(0, math.floor(f.hp * 10 + 0.5) / 10))
	f.model:SetAttribute("Stamina", math.floor(f.stamina))
	f.model:SetAttribute("Blocking", f.blocking)
	f.model:SetAttribute("Downed", f.downed)
	f.model:SetAttribute("Stunned", t < f.stunUntil)
end

local function spendStamina(f: Fighter, amount: number)
	f.stamina = math.max(0, f.stamina - amount)
	f.lastStaminaUse = now()
end

local function updateWalkSpeed(f: Fighter)
	local t = now()
	local speed = Config.FIGHT_WALKSPEED
	if not f.active then
		speed = if f.model:GetAttribute("InMatch") then 0 else Config.LOBBY_WALKSPEED
	elseif f.downed then
		speed = 0
	elseif t < f.stunUntil then
		speed = 2
	elseif f.blocking then
		speed = Config.BLOCK_WALKSPEED
	elseif t < f.busyUntil then
		speed = Config.FIGHT_WALKSPEED * 0.45
	end
	if f.active then
		-- a badly hurt leg makes you limp
		local leg = math.max(f.injury.lleg / Config.INJURY_LIMITS.lleg, f.injury.rleg / Config.INJURY_LIMITS.rleg)
		if leg > 0.45 then
			speed *= 1 - math.min(0.4, (leg - 0.45) * 0.8)
		end
	end
	if f.humanoid.WalkSpeed ~= speed then
		f.humanoid.WalkSpeed = speed
	end
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------
function CombatService.register(model: Model, player: Player?, styleId: string, southpaw: boolean, armored: boolean, rules: string?): Fighter
	local dogfight = rules == "dogfight"
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local style = MoveData.getStyle(styleId)
	if style.id == "spartan" then
		southpaw = false
	end
	local allowed: { [string]: boolean } = {}
	for _, id in style.combos do
		allowed[id] = true
		allowed[id .. "_m"] = true
	end
	allowed[style.special] = true
	allowed[style.special .. "_m"] = true

	local f: Fighter = {
		model = model,
		humanoid = humanoid,
		root = root,
		player = player,
		isBot = player == nil,
		style = style,
		southpaw = southpaw,
		allowed = allowed,
		hp = if dogfight then Config.DOGFIGHT_HP else Config.MAX_HP,
		stamina = Config.MAX_STAMINA,
		lastStaminaUse = 0,
		blocking = false,
		blockStart = -math.huge,
		lastParryTry = -math.huge,
		busyUntil = 0,
		stunUntil = 0,
		iframesUntil = 0,
		counterUntil = 0,
		dodgeReadyAt = 0,
		comboCount = 0,
		lastLandedAt = 0,
		cooldowns = {},
		attackToken = 0,
		downed = false,
		downedAt = 0,
		getup = 0,
		getupNeeded = Config.GETUP_BASE_PRESSES,
		knockdowns = 0,
		lastMash = 0,
		stayDownFired = false,
		active = false,
		opponent = nil,
		armored = armored,
		stats = { damage = 0, parries = 0, hits = 0, taken = 0 },
		lastAttrSync = 0,
		currentMove = nil,
		rules = if dogfight then "dogfight" else "standard",
		maxHp = if dogfight then Config.DOGFIGHT_HP else Config.MAX_HP,
		staminaCost = if dogfight then Config.ADRENALINE_STAMINA_COST else 1,
		staminaRegen = if dogfight then Config.ADRENALINE_REGEN else 1,
		hitstunMult = if dogfight then Config.ADRENALINE_HITSTUN else 1,
		injury = { head = 0, body = 0, larm = 0, rarm = 0, lleg = 0, rleg = 0 },
		dead = false,
		out = false,
	}
	fighters[model] = f
	humanoid.AutoRotate = false
	model:SetAttribute("Style", style.id)
	model:SetAttribute("Southpaw", f.southpaw)
	model:SetAttribute("MaxHP", f.maxHp)
	model:SetAttribute("InFight", true)
	model:SetAttribute("Rules", f.rules)
	if armored then
		Armor.equip(model)
	end
	if dogfight then
		Armor.equipKnuckles(model)
		model:SetAttribute("Adrenaline", true)
	end
	syncAttributes(f, true)
	return f
end

function CombatService.unregister(model: Model)
	local f = fighters[model]
	if not f then
		return
	end
	fighters[model] = nil
	f.active = false
	if model.Parent then
		model:SetAttribute("InFight", false)
		model:SetAttribute("Blocking", false)
		model:SetAttribute("Downed", false)
		model:SetAttribute("Stunned", false)
		model:SetAttribute("Dead", nil)
		model:SetAttribute("InjuryState", nil)
		model:SetAttribute("Adrenaline", nil)
		model:SetAttribute("Rules", nil)
		for _, k in INJURY_KEYS do
			model:SetAttribute("Inj_" .. k, nil)
		end
		f.humanoid.AutoRotate = true
		f.humanoid.WalkSpeed = Config.LOBBY_WALKSPEED
		Armor.remove(model)
	end
end

function CombatService.get(model: Model): Fighter?
	return fighters[model]
end

function CombatService.getByPlayer(player: Player): Fighter?
	local c = player.Character
	return if c then fighters[c] else nil
end

function CombatService.resetForRound(f: Fighter)
	f.hp = f.maxHp
	f.dead = false
	f.out = false
	for _, k in INJURY_KEYS do
		f.injury[k] = 0
		f.model:SetAttribute("Inj_" .. k, 0)
	end
	f.model:SetAttribute("InjuryState", nil)
	f.model:SetAttribute("Dead", nil)
	f.stamina = Config.MAX_STAMINA
	f.blocking = false
	f.busyUntil = 0
	f.stunUntil = 0
	f.iframesUntil = 0
	f.counterUntil = 0
	f.comboCount = 0
	f.cooldowns = {}
	f.attackToken += 1
	f.downed = false
	f.getup = 0
	f.knockdowns = 0
	f.stayDownFired = false
	f.humanoid.WalkSpeed = 0
	if f.armored then
		Armor.equip(f.model) -- fresh armour each round
	end
	f.model:SetAttribute("GetupProgress", 0)
	syncAttributes(f, true)
	playAnim(f, "__stop", 1)
end

function CombatService.setActive(f: Fighter, on: boolean)
	f.active = on
	if not on then
		f.blocking = false
		f.attackToken += 1
	end
	updateWalkSpeed(f)
	syncAttributes(f, true)
end

---------------------------------------------------------------------------
-- Attacking
---------------------------------------------------------------------------
local function canAct(f: Fighter, leniency: number?): boolean
	local t = now()
	if not f.active or f.downed then
		return false
	end
	if t < f.stunUntil then
		return false
	end
	if t < f.busyUntil - (leniency or 0) then
		return false
	end
	return true
end

local resolveHit: (Fighter, MoveData.Move, number, number) -> ()

function CombatService.attack(f: Fighter, moveId: string): boolean
	local move = MoveData.getMove(moveId)
	if not move or not f.allowed[moveId] then
		return false
	end
	-- 0.12s leniency for network jitter between client prediction and server timing
	if not canAct(f, if f.isBot then 0 else 0.12) then
		return false
	end
	local t = now()
	local base = string.gsub(moveId, "_m$", "")
	if move.cooldown and (f.cooldowns[base] or 0) > t then
		return false
	end
	local cost = move.stamina * f.staminaCost
	if f.stamina < cost * 0.5 then
		return false
	end

	local speed = f.style.speedMult * (if f.stamina < 10 then 0.88 else 1)
	f.blocking = false
	spendStamina(f, cost)
	if move.cooldown then
		f.cooldowns[base] = t + move.cooldown
	end
	if move.iframesStart then
		f.iframesUntil = t + move.iframesStart
	end
	local hitDelay = move.hitTime / speed
	f.busyUntil = t + hitDelay + move.recovery / speed
	f.attackToken += 1
	f.currentMove = move.id
	local token = f.attackToken

	-- Players animate themselves instantly (client prediction); everyone else is told now.
	playAnim(f, move.anim, speed, nil, true)
	fx("swing", { model = f.model, heavy = move.heavy })
	if move.lunge and f.isBot then
		applyKnockback(f, f.root.CFrame.LookVector * move.lunge, 0.18)
	end
	emit(CombatService.onAttackStart, f, move, hitDelay)

	task.delay(hitDelay, function()
		resolveHit(f, move, token, speed)
	end)
	syncAttributes(f, true)
	return true
end

local function hitPart(target: Fighter, location: string): BasePart
	local m = target.model
	local name = if location == "head" then "Head" elseif location == "legs" then (if math.random() < 0.5 then "Left Leg" else "Right Leg") else "Torso"
	return (m:FindFirstChild(name) or target.root) :: BasePart
end

local function injuryState(f: Fighter): string?
	local worst, worstK = 0.55, nil
	for _, k in INJURY_KEYS do
		local frac = f.injury[k] / (Config.INJURY_LIMITS :: any)[k]
		if frac > worst then
			worst, worstK = frac, k
		end
	end
	return worstK
end

-- Add damage to a body region. Returns the region name if it just became a serious injury.
local function injure(f: Fighter, region: string, amount: number): string?
	local before = f.injury[region]
	f.injury[region] = before + amount
	f.model:SetAttribute("Inj_" .. region, math.floor(f.injury[region]))
	f.model:SetAttribute("InjuryState", injuryState(f))
	local limit = (Config.INJURY_LIMITS :: any)[region] :: number
	if before < limit and f.injury[region] >= limit then
		return region
	end
	return nil
end

local function regionFor(location: string, side: string?): string
	if location == "head" then
		return "head"
	elseif location == "legs" then
		return side or (if math.random() < 0.5 then "lleg" else "rleg")
	end
	return "body"
end

local DEATH_ANIMS = { "death_collapse_back", "death_collapse_forward", "death_slump_knees", "death_spin" }

local function kill(target: Fighter, move: MoveData.Move, attacker: Fighter?)
	target.dead = true
	target.downed = true
	target.hp = 0
	target.blocking = false
	target.attackToken += 1
	target.iframesUntil = math.huge
	local anim = DEATH_ANIMS[math.random(1, #DEATH_ANIMS)]
	if move.reaction == "stagger_spin" then
		anim = "death_spin"
	elseif move.target == "body" then
		anim = "death_slump_knees"
	end
	local loop = if anim == "death_collapse_back" or anim == "death_spin" then "dead_back" else "dead_front"
	target.model:SetAttribute("Dead", true)
	target.model:SetAttribute("DownPose", loop)
	playAnim(target, anim, 1, { next = loop })
	fx("death", { model = target.model, attacker = attacker and attacker.model })
	updateWalkSpeed(target)
	syncAttributes(target, true)
	emit(CombatService.onDeath, target, attacker)
end

local SERIOUS_ANIMS = { head = "serious_injury_head", body = "serious_injury_body", larm = "serious_injury_arm", rarm = "serious_injury_arm", lleg = "serious_injury_leg", rleg = "serious_injury_leg" }

local function seriousInjury(target: Fighter, region: string)
	target.out = true
	target.downed = true
	target.blocking = false
	target.attackToken += 1
	target.iframesUntil = math.huge
	local loop = if region == "head" then "downed_back" else "injured_down_loop"
	target.model:SetAttribute("DownPose", loop)
	playAnim(target, SERIOUS_ANIMS[region] or "serious_injury_body", 1, { next = loop })
	fx("serious", { model = target.model, region = region })
	updateWalkSpeed(target)
	syncAttributes(target, true)
	emit(CombatService.onSeriousInjury, target, region)
end

local function knockdown(target: Fighter, move: MoveData.Move, attacker: Fighter?)
	local t = now()
	target.downed = true
	target.downedAt = t
	target.knockdowns += 1
	target.getup = 0
	target.getupNeeded = Config.GETUP_BASE_PRESSES + Config.GETUP_PRESSES_PER_KNOCKDOWN * (target.knockdowns - 1)
	target.blocking = false
	target.attackToken += 1
	target.iframesUntil = math.huge
	target.stayDownFired = false
	target.model:SetAttribute("DownedAt", workspace:GetServerTimeNow())
	target.model:SetAttribute("GetupNeeded", target.getupNeeded)
	target.model:SetAttribute("GetupProgress", 0)
	target.model:SetAttribute("Knockdowns", target.knockdowns)

	local anim, loop = "ko_fall_back", "downed_back"
	if move.reaction == "stagger_spin" then
		anim = "ko_spin_drop"
	elseif move.target == "body" and move.knockback < 30 then
		anim, loop = "ko_fall_forward", "downed_front"
	elseif move.dmg >= 17 then
		anim, loop = "ko_faceplant", "downed_front"
	end
	target.model:SetAttribute("DownPose", loop)
	playAnim(target, anim, 1, { next = loop })
	fx("knockdown", { model = target.model, attacker = attacker and attacker.model })
	updateWalkSpeed(target)
	syncAttributes(target, true)
	emit(CombatService.onKnockdown, target, attacker)
end

local function applyHit(f: Fighter, target: Fighter, move: MoveData.Move, blocked: boolean)
	local t = now()
	local dmg = move.dmg * f.style.damageMult
	local animData = AnimationLibrary.get(move.anim)
	local category = if animData then animData.category else ""
	local fistStrike = category == "punch" or category == "elbow"
	if f.rules == "dogfight" and fistStrike then
		dmg *= Config.BRASS_KNUCKLE_MULT
	end
	-- a wrecked arm can't hit as hard
	local armFrac = math.max(f.injury.larm / Config.INJURY_LIMITS.larm, f.injury.rarm / Config.INJURY_LIMITS.rarm)
	if armFrac > 0.5 then
		dmg *= 1 - math.min(0.3, (armFrac - 0.5) * 0.6)
	end

	-- combo scaling: each consecutive landed hit in a string is worth a little less
	if t - f.lastLandedAt < Config.COMBO_WINDOW + 0.35 then
		f.comboCount += 1
	else
		f.comboCount = 1
	end
	f.lastLandedAt = t
	dmg *= Config.COMBO_DAMAGE_SCALING ^ (f.comboCount - 1)

	-- parry counter bonus
	local counter = false
	if t < f.counterUntil then
		dmg *= Config.PARRY_COUNTER_BONUS
		f.counterUntil = 0
		counter = true
	end

	local dir = flat(target.root.Position - f.root.Position)
	dir = if dir.Magnitude > 0.01 then dir.Unit else f.root.CFrame.LookVector
	local part = hitPart(target, move.target)
	local hitPos = part.Position - dir * 0.5

	if blocked then
		local reduction = target.style.blockReduction
		local chip = dmg * (1 - reduction)
		target.hp = math.max(1, target.hp - chip)
		local drain = move.dmg * Config.BLOCKED_HIT_STAMINA_MULT * (move.guardDamage or 1)
		spendStamina(target, drain)
		local shield = target.style.id == "spartan"
		if target.stamina <= 0 then
			-- GUARD BREAK
			target.blocking = false
			target.stunUntil = t + Config.GUARD_BREAK_STUN
			target.busyUntil = target.stunUntil
			target.attackToken += 1
			target.stamina = 12
			playAnim(target, "guard_break", 1)
			fx("guardbreak", { model = target.model, pos = hitPos })
		else
			playAnim(target, if shield then "shield_impact" else "block_impact", 1)
			fx("block", { model = target.model, pos = hitPos, shield = shield, dmg = move.dmg, wound = move.wound })
		end
		applyKnockback(target, dir * move.knockback * 0.45, 0.12)
		-- blocking costs your forearms
		local armRegion = if math.random() < 0.6 then (if target.southpaw then "rarm" else "larm") else (if target.southpaw then "larm" else "rarm")
		local armHit = move.dmg * 0.35 * (move.guardDamage or 1) * (if shield then 0.2 else 1)
		Wounds.forearm(target.model, armHit)
		local brokeArm = injure(target, armRegion, armHit)
		if brokeArm and target.rules == "dogfight" then
			seriousInjury(target, brokeArm)
		end
		syncAttributes(target, true)
		return
	end

	-- armour (Spartan)
	local armorHit = false
	if target.armored then
		local absorbed, broke, piece = Armor.absorb(target.model, move.target, dmg, hitPos)
		if absorbed > 0 then
			armorHit = true
			dmg -= absorbed
			Wounds.dent(target.model, piece, absorbed, hitPos)
		end
		if broke then
			fx("armorbreak", { model = target.model, piece = piece, dir = dir })
		end
	end

	target.hp -= dmg
	target.stats.taken += dmg
	f.stats.damage += dmg
	f.stats.hits += 1

	-- hitstun + interrupt whatever they were throwing
	local stun = move.hitstun * (if counter then 1.4 else 1) * target.hitstunMult
	target.stunUntil = math.max(target.stunUntil, t + stun)
	target.busyUntil = math.max(target.busyUntil, target.stunUntil)
	target.attackToken += 1
	target.blocking = false
	if move.staminaDamage then
		spendStamina(target, move.staminaDamage)
	end

	local vel = dir * move.knockback * (if counter then 1.3 else 1) + Vector3.new(0, move.lift or 0, 0)
	applyKnockback(target, vel, if move.knockback > 30 then 0.22 else 0.14)

	-- wounds (persistent, replicated) + FX (blood, camera, hitstop)
	local legSide = if move.target == "legs" then (if math.random() < 0.5 then "lleg" else "rleg") else nil
	local region = regionFor(move.target, legSide)
	local brokeRegion = injure(target, region, dmg)
	if not armorHit or dmg > 2 then
		local wound = move.wound
		if f.rules == "dogfight" and fistStrike and math.random() < 0.55 then
			wound = "cut" -- brass splits skin
		end
		Wounds.add(target.model, move.target, wound, dmg, hitPos, f.root.Position, if legSide == "lleg" then "Left Leg" elseif legSide == "rleg" then "Right Leg" else nil)
	end
	if fistStrike and dmg >= 6 then
		Wounds.bloodyFist(f.model, dmg)
	end
	fx("hit", {
		model = target.model,
		attacker = f.model,
		pos = hitPos,
		dir = dir,
		dmg = dmg,
		wound = move.wound,
		location = move.target,
		heavy = move.heavy,
		counter = counter,
		combo = f.comboCount,
		armor = armorHit,
	})

	if target.rules == "dogfight" and target.hp <= 0 then
		kill(target, move, f)
	elseif target.rules == "dogfight" and brokeRegion then
		seriousInjury(target, brokeRegion)
	elseif target.hp <= 0 then
		target.hp = 0
		knockdown(target, move, f)
	else
		-- pick a reaction that fits how hard it landed
		local reaction = move.reaction
		local hpFrac = target.hp / target.maxHp
		if dmg >= 14 and reaction == "hit_head_left" then
			reaction = "hit_head_left_heavy"
		elseif dmg >= 14 and reaction == "hit_head_right" then
			reaction = "hit_head_right_heavy"
		elseif move.target == "body" and dmg >= 13 then
			reaction = "hit_double_over"
		elseif move.target == "legs" and target.injury[region] > (Config.INJURY_LIMITS :: any)[region] * 0.5 then
			reaction = "hit_knee_buckle"
		elseif move.target == "head" and hpFrac < 0.35 and math.random() < 0.35 then
			reaction = "hit_rocked"
		elseif move.wound == "cut" and math.random() < 0.3 then
			reaction = "hit_face_cover"
		end
		playAnim(target, reaction, 1)
	end
	syncAttributes(target, true)
	syncAttributes(f, true)
end

resolveHit = function(f: Fighter, move: MoveData.Move, token: number, _speed: number)
	f.currentMove = nil
	if f.attackToken ~= token or not f.active or f.downed then
		return
	end
	local target = f.opponent
	if not target or not target.active or target.downed or not target.model.Parent then
		return
	end
	local t = now()
	local delta = flat(target.root.Position - f.root.Position)
	local dist = delta.Magnitude
	-- 1.0 = rough body radius of the target
	if dist > move.range + Config.HIT_RANGE_GRACE + 1.0 then
		fx("whiff", { model = f.model })
		return
	end
	local look = flat(f.root.CFrame.LookVector)
	if dist > 0.5 and look.Magnitude > 0 then
		local dot = look.Unit:Dot(delta.Unit)
		if dot < math.cos(math.rad(move.arc)) then
			fx("whiff", { model = f.model })
			return
		end
	end
	if t < target.iframesUntil then
		fx("dodged", { model = target.model })
		return
	end

	-- is the target guarding *towards* the attacker?
	local tLook = flat(target.root.CFrame.LookVector)
	local facing = dist < 0.5 or (tLook.Magnitude > 0 and tLook.Unit:Dot(-delta.Unit) > 0.25)
	if target.blocking and facing then
		local window = if target.style.id == "spartan" then Config.SHIELD_PARRY_WINDOW else Config.PARRY_WINDOW
		if move.parryable and t - target.blockStart <= window then
			-- PARRY!
			f.stunUntil = t + Config.PARRY_STUN
			f.busyUntil = f.stunUntil
			f.attackToken += 1
			f.comboCount = 0
			target.counterUntil = t + Config.PARRY_COUNTER_WINDOW
			target.stamina = math.min(Config.MAX_STAMINA, target.stamina + 15)
			target.stats.parries += 1
			target.blockStart = -math.huge -- one parry per press
			playAnim(f, "parried_stagger", 1)
			playAnim(target, target.style.parryAnim, 1)
			fx("parry", { model = target.model, attacker = f.model, pos = (f.root.Position + target.root.Position) / 2 + Vector3.new(0, 1.4, 0), shield = target.style.id == "spartan" })
			applyKnockback(f, -delta.Unit * 10, 0.12)
			syncAttributes(f, true)
			syncAttributes(target, true)
			emit(CombatService.onParried, target, f)
			return
		end
		applyHit(f, target, move, true)
		return
	end
	applyHit(f, target, move, false)
end

---------------------------------------------------------------------------
-- Defence / movement
---------------------------------------------------------------------------
function CombatService.setBlock(f: Fighter, on: boolean)
	if not f.active or f.downed then
		return
	end
	local t = now()
	if on then
		if f.blocking then
			return
		end
		if t < f.stunUntil or t < f.busyUntil - 0.05 then
			return
		end
		f.blocking = true
		if t - f.lastParryTry < Config.PARRY_WHIFF_LOCK then
			f.blockStart = -math.huge -- spammed: no parry window this time
		else
			f.blockStart = t
		end
		f.lastParryTry = t
	else
		f.blocking = false
	end
	syncAttributes(f, true)
	updateWalkSpeed(f)
end

local DODGE_ANIMS = { left = "sidestep_left", right = "sidestep_right", back = "backstep", slip = "slip_left", slipr = "slip_right", duck = "duck", forward = "dash_forward", weave = "weave_left", weaver = "weave_right" }

function CombatService.dodge(f: Fighter, dir: string): boolean
	local anim = DODGE_ANIMS[dir]
	if not anim or not canAct(f) then
		return false
	end
	local t = now()
	if t < f.dodgeReadyAt or f.stamina < Config.DODGE_STAMINA then
		return false
	end
	f.dodgeReadyAt = t + Config.DODGE_COOLDOWN
	f.iframesUntil = t + Config.DODGE_IFRAMES
	f.busyUntil = t + 0.3
	f.blocking = false
	spendStamina(f, Config.DODGE_STAMINA)
	playAnim(f, anim, 1, nil, true)
	if f.isBot then
		local cf = f.root.CFrame
		local v = if dir == "left" then -cf.RightVector elseif dir == "right" then cf.RightVector elseif dir == "back" then -cf.LookVector elseif dir == "forward" then cf.LookVector else Vector3.zero
		if v.Magnitude > 0 then
			applyKnockback(f, v * 30, 0.15)
		end
	end
	syncAttributes(f, true)
	return true
end

function CombatService.taunt(f: Fighter, anim: string)
	if not canAct(f) and f.active then
		return
	end
	local t = now()
	f.busyUntil = t + 0.4
	playAnim(f, anim, 1, nil, true)
end

local function standUp(f: Fighter)
	local t = now()
	f.downed = false
	local idx = math.clamp(f.knockdowns, 1, #Config.GETUP_HP_FRACTION)
	f.hp = f.maxHp * Config.GETUP_HP_FRACTION[idx]
	f.stamina = math.max(f.stamina, 45)
	f.iframesUntil = t + Config.GETUP_INVULN
	f.busyUntil = t + 1.1
	f.stunUntil = 0
	local pose = f.model:GetAttribute("DownPose")
	playAnim(f, if pose == "downed_front" then "getup_front" else "getup_back", 1)
	fx("getup", { model = f.model })
	f.model:SetAttribute("GetupProgress", 0)
	updateWalkSpeed(f)
	syncAttributes(f, true)
end

function CombatService.mash(f: Fighter)
	if not f.downed or not f.active or f.dead or f.out then
		return
	end
	local t = now()
	if t - f.lastMash < 0.055 then
		return -- hard cap ~18 presses/sec (auto-clickers gain nothing)
	end
	if t - f.downedAt < 0.9 then
		return -- let the fall animation land
	end
	f.lastMash = t
	f.getup += 1
	f.model:SetAttribute("GetupProgress", f.getup / f.getupNeeded)
	if f.getup >= f.getupNeeded and t - f.downedAt <= Config.KO_COUNT_SECONDS then
		standUp(f)
	elseif math.floor(f.getup) % 3 == 0 then
		playAnim(f, "getup_struggle", 1.4, { next = f.model:GetAttribute("DownPose") or "downed_back" })
	end
end

---------------------------------------------------------------------------
-- Network
---------------------------------------------------------------------------
local rate: { [Player]: { count: number, window: number } } = {}
local TAUNTS = { taunt_beckon = true, taunt_chest_pound = true, taunt_neck_crack = true, taunt_shadowbox = true, taunt_bow = true, taunt_flex = true, taunt_shrug = true, taunt_slit = true }

local function allowRate(player: Player): boolean
	local r = rate[player]
	local t = now()
	if not r or t - r.window > 1 then
		rate[player] = { count = 1, window = t }
		return true
	end
	r.count += 1
	return r.count <= 30
end

function CombatService.handleAction(player: Player, kind: any, payload: any)
	if typeof(kind) ~= "string" or not allowRate(player) then
		return
	end
	local f = CombatService.getByPlayer(player)
	if not f then
		-- walking around the garage: taunts/emotes are still shown to everyone else
		local c = player.Character
		if kind == "taunt" and c and typeof(payload) == "string" and TAUNTS[payload] then
			for _, p in Players:GetPlayers() do
				if p ~= player then
					AnimRemote:FireClient(p, c, payload, 1)
				end
			end
		end
		return
	end
	if kind == "attack" then
		if typeof(payload) ~= "string" then
			return
		end
		if not CombatService.attack(f, payload) then
			CancelRemote:FireClient(player, "attack")
		end
	elseif kind == "block" then
		CombatService.setBlock(f, payload == true)
	elseif kind == "dodge" then
		if typeof(payload) == "string" and not CombatService.dodge(f, payload) then
			CancelRemote:FireClient(player, "dodge")
		end
	elseif kind == "mash" then
		CombatService.mash(f)
	elseif kind == "taunt" then
		if typeof(payload) == "string" and TAUNTS[payload] then
			CombatService.taunt(f, payload)
		end
	end
end

---------------------------------------------------------------------------
function CombatService.init()
	Remotes.event("Action").OnServerEvent:Connect(CombatService.handleAction)
	Players.PlayerRemoving:Connect(function(p)
		rate[p] = nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		local t = now()
		for model, f in fighters do
			if not model.Parent then
				fighters[model] = nil
				continue
			end
			if f.active then
				-- stamina
				if f.blocking then
					f.stamina = math.max(0, f.stamina - Config.BLOCK_STAMINA_DRAIN * dt)
				elseif t - f.lastStaminaUse > Config.STAMINA_REGEN_DELAY and not f.downed then
					f.stamina = math.min(Config.MAX_STAMINA, f.stamina + Config.STAMINA_REGEN * f.staminaRegen * dt)
				end
				-- knockdown count
				if f.downed and not f.dead and not f.out then
					f.getup = math.max(0, f.getup - Config.GETUP_DECAY * dt)
					f.model:SetAttribute("GetupProgress", f.getup / f.getupNeeded)
					if t - f.downedAt > Config.KO_COUNT_SECONDS and not f.stayDownFired then
						f.stayDownFired = true
						emit(CombatService.onStayDown, f)
					end
				end
			end
			updateWalkSpeed(f)
			syncAttributes(f)
		end
	end)
end

return CombatService
