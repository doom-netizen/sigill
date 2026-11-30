--!strict
--[[
	Training opponents. Runs entirely on the server through the same CombatService API that
	players use, so bots obey exactly the same rules (stamina, cooldowns, parry windows...).
	Difficulty changes reaction time, how often they guard / parry / dodge, combo length,
	how hard they mash off the floor and how well they keep away from the chalk line.
]]

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local MoveData = require(Shared.Moves)

local CombatService = require(script.Parent.CombatService)

export type Difficulty = {
	name: string,
	reaction: number,
	blockChance: number,
	parryChance: number,
	dodgeChance: number,
	aggression: number,
	comboMax: number,
	mashRate: number, -- presses per second while down
	edgeSense: number, -- 0..1
}

local BotAI = {}
BotAI.Difficulties = {
	easy = { name = "ROOKIE", reaction = 0.45, blockChance = 0.2, parryChance = 0.04, dodgeChance = 0.05, aggression = 0.35, comboMax = 2, mashRate = 3.0, edgeSense = 0.4 },
	normal = { name = "REGULAR", reaction = 0.3, blockChance = 0.38, parryChance = 0.14, dodgeChance = 0.1, aggression = 0.55, comboMax = 3, mashRate = 4.6, edgeSense = 0.7 },
	hard = { name = "VETERAN", reaction = 0.2, blockChance = 0.5, parryChance = 0.28, dodgeChance = 0.16, aggression = 0.7, comboMax = 4, mashRate = 6.5, edgeSense = 0.9 },
	brutal = { name = "KING OF B3", reaction = 0.13, blockChance = 0.55, parryChance = 0.45, dodgeChance = 0.2, aggression = 0.85, comboMax = 5, mashRate = 9.0, edgeSense = 1.0 },
} :: { [string]: Difficulty }

type BotState = {
	fighter: CombatService.Fighter,
	diff: Difficulty,
	buffer: string,
	lastInput: number,
	planned: { string },
	nextThink: number,
	strafeDir: number,
	strafeUntil: number,
	blockUntil: number,
	lastMash: number,
	tauntAt: number,
}

local bots: { [CombatService.Fighter]: BotState } = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function BotAI.add(fighter: CombatService.Fighter, difficulty: string)
	bots[fighter] = {
		fighter = fighter,
		diff = BotAI.Difficulties[difficulty] or BotAI.Difficulties.normal,
		buffer = "",
		lastInput = 0,
		planned = {},
		nextThink = 0,
		strafeDir = 1,
		strafeUntil = 0,
		blockUntil = 0,
		lastMash = 0,
		tauntAt = os.clock() + 8,
	}
end

function BotAI.remove(fighter: CombatService.Fighter)
	bots[fighter] = nil
end

local function planCombo(state: BotState)
	local style = state.fighter.style
	local keys = {}
	for input in style.combos do
		if #input <= state.diff.comboMax then
			table.insert(keys, input)
		end
	end
	if #keys == 0 then
		return
	end
	local pick = keys[math.random(1, #keys)]
	-- occasionally throw the signature
	if math.random() < 0.12 then
		pick = "S"
	end
	state.planned = {}
	for i = 1, #pick do
		table.insert(state.planned, string.sub(pick, i, i))
	end
	state.buffer = ""
end

local function think(state: BotState, t: number)
	local f = state.fighter
	local opp = f.opponent
	if not f.active or not opp then
		return
	end
	local humanoid = f.humanoid

	if f.downed then
		local interval = 1 / state.diff.mashRate
		if t - state.lastMash > interval * (0.7 + math.random() * 0.6) then
			state.lastMash = t
			CombatService.mash(f)
		end
		return
	end

	local toOpp = flat(opp.root.Position - f.root.Position)
	local dist = toOpp.Magnitude
	local fromCenter = flat(f.root.Position - Config.ARENA_CENTER)
	local edgeDist = Config.RING_RADIUS - fromCenter.Magnitude

	-- face the opponent (server owns bot physics)
	if dist > 0.1 and not f.downed then
		local pos = f.root.Position
		local goal = CFrame.lookAt(pos, pos + toOpp)
		f.root.CFrame = f.root.CFrame:Lerp(goal, if t < f.stunUntil then 0.08 else 0.35)
	end

	-- guard timing
	if f.blocking and t > state.blockUntil then
		CombatService.setBlock(f, false)
	end

	-- movement
	local move = Vector3.zero
	if edgeDist < 4 * state.diff.edgeSense + 1 then
		-- getting close to the chalk: move back towards the centre and around the opponent
		move = -fromCenter.Unit + (if dist > 0 then toOpp.Unit:Cross(Vector3.yAxis) * state.strafeDir * 0.6 else Vector3.zero)
	elseif dist > 4.2 then
		move = toOpp.Unit
	elseif dist < 2.6 then
		move = -toOpp.Unit * 0.6
	else
		if t > state.strafeUntil then
			state.strafeDir = if math.random() < 0.5 then -1 else 1
			state.strafeUntil = t + 0.8 + math.random() * 1.4
		end
		move = toOpp.Unit:Cross(Vector3.yAxis) * state.strafeDir * 0.7
	end
	if move.Magnitude > 0.01 then
		humanoid:Move(move.Unit, false)
	else
		humanoid:Move(Vector3.zero, false)
	end

	-- offence
	if t < f.busyUntil or t < f.stunUntil or f.blocking then
		return
	end
	if #state.planned > 0 then
		if dist < 6.2 then
			local input = table.remove(state.planned, 1) :: string
			local id, newBuf = MoveData.resolve(f.style, state.buffer, input, f.southpaw)
			state.buffer = newBuf
			if id then
				if not CombatService.attack(f, id) then
					state.planned = {}
				end
			end
		else
			state.planned = {}
		end
		return
	end
	if dist < 5.0 and math.random() < state.diff.aggression * 0.5 then
		planCombo(state)
	elseif dist > 7 and math.random() < 0.02 then
		CombatService.dodge(f, "forward")
	elseif t > state.tauntAt and opp.downed then
		state.tauntAt = t + 10
		local taunts = { "taunt_beckon", "taunt_chest_pound", "taunt_neck_crack", "taunt_flex" }
		CombatService.taunt(f, taunts[math.random(1, #taunts)])
	end
end

-- React to the opponent winding up an attack: guard, try to parry, or slip it.
local function onAttackStart(attacker: CombatService.Fighter, move: MoveData.Move, hitDelay: number)
	local victim = attacker.opponent
	if not victim then
		return
	end
	local state = bots[victim]
	if not state then
		return
	end
	local d = state.diff
	local t = os.clock()
	if victim.downed or t < victim.stunUntil or t < victim.busyUntil then
		return
	end
	local react = d.reaction * (0.7 + math.random() * 0.6)
	if react >= hitDelay + 0.05 then
		return -- too slow to see it coming
	end
	local roll = math.random()
	if roll < d.parryChance and move.parryable then
		-- time the press so the hit lands inside the parry window
		local pressAt = math.max(react, hitDelay - Config.PARRY_WINDOW * 0.6)
		task.delay(pressAt, function()
			CombatService.setBlock(victim, false)
			victim.lastParryTry = -math.huge
			CombatService.setBlock(victim, true)
			state.blockUntil = os.clock() + 0.5
		end)
	elseif roll < d.parryChance + d.blockChance then
		task.delay(react, function()
			CombatService.setBlock(victim, true)
			state.blockUntil = os.clock() + hitDelay + 0.35
		end)
	elseif roll < d.parryChance + d.blockChance + d.dodgeChance then
		task.delay(react, function()
			local opts = { "left", "right", "back", "slip", "duck" }
			CombatService.dodge(victim, opts[math.random(1, #opts)])
		end)
	end
end

function BotAI.init()
	table.insert(CombatService.onAttackStart, onAttackStart)
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for f, state in bots do
			if not f.model.Parent then
				bots[f] = nil
				continue
			end
			if t >= state.nextThink then
				state.nextThink = t + 0.05
				think(state, t)
			end
		end
	end)
end

return BotAI
