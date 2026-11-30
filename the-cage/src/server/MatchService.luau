--!strict
--[[
	Queue + match flow for the single chalk circle.
	Modes:
		fightclub  - 1 round or best of 3 (first to 2)
		dogfight   - chain-link cage instead of the chalk, brass knuckles (+5%), adrenaline;
		             one fight to DEATH or SERIOUS INJURY (no ring-outs, no 7 s count)
		spartan    - baton, riot shield, breakable vest + helmet (1 round or best of 3)
		training   - you vs a bot (any mode rules, reduced REP)
	A round ends when a fighter:
		- touches outside the chalk circle (RING OUT), or
		- is knocked down and does not get up within Config.KO_COUNT_SECONDS (KO).
	Safety valve: Config.ROUND_TIME_LIMIT -> decision on remaining HP.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Ranks = require(Shared.Ranks)
local MoveData = require(Shared.Moves)

local CombatService = require(script.Parent.CombatService)
local CharacterService = require(script.Parent.CharacterService)
local DataService = require(script.Parent.DataService)
local MapBuilder = require(script.Parent.MapBuilder)
local Wounds = require(script.Parent.Wounds)
local BotAI = require(script.Parent.BotAI)

local MatchRemote = Remotes.event("Match")
local NotifyRemote = Remotes.event("Notify")
local ProfileRemote = Remotes.event("Profile")
local AnimRemote = Remotes.event("Anim")

type QueueEntry = { player: Player, mode: string, rounds: number, bot: string?, partner: Player?, joinedAt: number }
type Lobby = { code: string, host: Player, members: { Player }, mode: string, rounds: number }
type Slot = { player: Player?, model: Model, fighter: CombatService.Fighter?, name: string, wins: number, style: string }
type Match = {
	mode: string,
	rounds: number,
	training: boolean,
	botDifficulty: string?,
	slots: { Slot },
	round: number,
	state: string, -- intro | countdown | fight | roundEnd | matchEnd
	stateEndsAt: number, -- server time
	roundStartedAt: number,
	lastResult: { winner: number, method: string }?,
	final: { [string]: any }?,
	injuryText: string?,
}

local MatchService = {}

local queue: { QueueEntry } = {}
local lobbies: { [string]: Lobby } = {}
local lobbyOf: { [Player]: Lobby } = {}
local LobbyRemote = Remotes.event("LobbyState")
local current: Match? = nil

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function winsNeeded(m: Match): number
	return if m.rounds >= 3 then 2 else 1
end

---------------------------------------------------------------------------
-- State broadcast
---------------------------------------------------------------------------
local function snapshot(): { [string]: any }
	local m = current
	local q = {}
	for i, e in queue do
		q[i] = { userId = e.player.UserId, mode = e.mode, rounds = e.rounds, bot = e.bot }
	end
	if not m then
		return { state = "idle", queue = q }
	end
	local slots = {}
	for i, s in m.slots do
		local rankName = "TRAINING BOT"
		if s.player then
			local prof = DataService.get(s.player)
			rankName = if prof then Ranks.forPoints(prof.points).name else "FRESH MEAT"
		end
		slots[i] = {
			name = s.name,
			userId = if s.player then s.player.UserId else 0,
			model = s.model,
			wins = s.wins,
			style = s.style,
			styleName = MoveData.getStyle(s.style).name,
			rank = rankName,
		}
	end
	return {
		state = m.state,
		mode = m.mode,
		rounds = m.rounds,
		round = m.round,
		training = m.training,
		slots = slots,
		endsAt = m.stateEndsAt,
		roundStartedAt = m.roundStartedAt,
		timeLimit = Config.ROUND_TIME_LIMIT,
		lastResult = m.lastResult,
		final = m.final,
		injuryText = m.injuryText,
		queue = q,
	}
end

local function broadcast()
	MatchRemote:FireAllClients(snapshot())
end
MatchService.snapshot = snapshot

local function notify(text: string, color: Color3?)
	NotifyRemote:FireAllClients(text, color)
end

local function anim(model: Model, name: string, opts: { [string]: any }?)
	AnimRemote:FireAllClients(model, name, 1, opts)
end

---------------------------------------------------------------------------
-- Match lifecycle
---------------------------------------------------------------------------
local function setState(m: Match, state: string, duration: number)
	m.state = state
	m.stateEndsAt = serverNow() + duration
	broadcast()
end

local function placeFighters(m: Match)
	for i, s in m.slots do
		local cf = MapBuilder.fighterSpawn(i)
		s.model:PivotTo(cf)
		local root = s.model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if s.fighter then
			CombatService.resetForRound(s.fighter)
		end
	end
end

local function cleanup(m: Match)
	for _, s in m.slots do
		if s.fighter then
			BotAI.remove(s.fighter)
			CombatService.unregister(s.model)
		end
		if s.player then
			s.model:SetAttribute("InMatch", nil)
			Wounds.clear(s.model)
			if s.model.Parent then
				CharacterService.setGroup(s.model, false)
				s.model:PivotTo(MapBuilder.lobbySpawn())
			end
		elseif s.model.Parent then
			s.model:Destroy()
		end
	end
	for _, s in m.slots do
		if s.player and s.model.Parent then
			AnimRemote:FireAllClients(s.model, "__stop", 1)
		end
	end
	MapBuilder.setArena("fightclub")
	current = nil
	broadcast()
end

local function award(m: Match, winnerIdx: number, method: string)
	local loserIdx = if winnerIdx == 1 then 2 else 1
	local w, l = m.slots[winnerIdx], m.slots[loserIdx]
	local P = Config.POINTS
	local results = {}
	local function give(slot: Slot, won: boolean)
		if not slot.player then
			return
		end
		local f = slot.fighter
		local parries = if f then f.stats.parries else 0
		local delta: number
		if m.training then
			delta = if won then P.BOT_WIN else P.BOT_LOSS
		elseif won then
			delta = P.WIN
			if m.rounds >= 3 then
				delta += P.WIN_BO3_BONUS
			end
			if method == "KO" then
				delta += P.KO_BONUS
			elseif method == "DEATH" or method == "SERIOUS INJURY" then
				delta += P.KO_BONUS + 4
			elseif method == "RING OUT" then
				delta += P.RINGOUT_BONUS
			end
			delta += math.min(P.PARRY_BONUS_CAP, parries * P.PARRY_BONUS)
			if f and f.stats.taken <= 0.01 then
				delta += P.FLAWLESS_BONUS
			end
		else
			delta = P.LOSS
		end
		local applied, rankedUp = DataService.applyResult(slot.player, won, delta, { ko = method == "KO", ringout = method == "RING OUT", parries = parries })
		local prof = DataService.get(slot.player)
		results[tostring(slot.player.UserId)] = {
			won = won,
			delta = applied,
			rankedUp = rankedUp,
			points = if prof then prof.points else 0,
			damage = if f then math.floor(f.stats.damage) else 0,
			hits = if f then f.stats.hits else 0,
			parries = parries,
		}
		if prof then
			ProfileRemote:FireClient(slot.player, prof)
		end
	end
	give(w, true)
	give(l, false)
	m.final = { winner = winnerIdx, winnerName = w.name, method = method, results = results }
end

local nextRound: (Match) -> ()

local function endRound(m: Match, loserIdx: number, method: string)
	if m.state ~= "fight" then
		return
	end
	local winnerIdx = if loserIdx == 1 then 2 else 1
	local winner, loser = m.slots[winnerIdx], m.slots[loserIdx]
	winner.wins += 1
	m.lastResult = { winner = winnerIdx, method = method }
	for _, s in m.slots do
		if s.fighter then
			CombatService.setActive(s.fighter, false)
		end
	end
	local matchOver = winner.wins >= winsNeeded(m)
	local victory = { "victory_arms_up", "victory_roar", "victory_point" }
	anim(winner.model, victory[math.random(1, #victory)])
	if method == "RING OUT" then
		anim(loser.model, "ringout_stumble")
	elseif method == "DECISION" or method == "FORFEIT" then
		anim(loser.model, "defeat_head_shake")
	end
	notify(("%s WINS BY %s"):format(string.upper(winner.name), method))

	if matchOver then
		award(m, winnerIdx, method)
		setState(m, "matchEnd", Config.MATCH_END_SECONDS)
		task.delay(Config.MATCH_END_SECONDS, function()
			if current == m then
				cleanup(m)
				MatchService.tryStart()
			end
		end)
	else
		setState(m, "roundEnd", Config.ROUND_END_SECONDS)
		task.delay(Config.ROUND_END_SECONDS, function()
			if current == m then
				nextRound(m)
			end
		end)
	end
end

local function beginFight(m: Match)
	setState(m, "countdown", Config.COUNTDOWN_SECONDS)
	task.delay(Config.COUNTDOWN_SECONDS, function()
		if current ~= m or m.state ~= "countdown" then
			return
		end
		m.roundStartedAt = serverNow()
		for _, s in m.slots do
			if s.fighter then
				CombatService.setActive(s.fighter, true)
			end
		end
		setState(m, "fight", Config.ROUND_TIME_LIMIT)
	end)
end

nextRound = function(m: Match)
	m.round += 1
	placeFighters(m)
	setState(m, "intro", 2.5)
	task.delay(2.5, function()
		if current == m then
			beginFight(m)
		end
	end)
end

local function buildSlot(player: Player?, model: Model, styleId: string, southpaw: boolean, armored: boolean, name: string, rules: string?): Slot
	local fighter = CombatService.register(model, player, styleId, southpaw, armored, rules)
	model:SetAttribute("InMatch", true)
	CharacterService.setGroup(model, true)
	Wounds.clear(model)
	return { player = player, model = model, fighter = fighter, name = name, wins = 0, style = fighter.style.id }
end

local function startMatch(mode: string, rounds: number, a: Player, b: Player?, botDifficulty: string?)
	local spartan = mode == "spartan"
	local rules = if mode == "dogfight" then "dogfight" else nil
	if rules then
		rounds = 1 -- it ends when someone can't go on
	end
	MapBuilder.setArena(mode)
	local slots: { Slot } = {}
	local function addPlayer(p: Player)
		local prof = DataService.get(p)
		local char = p.Character
		if not char then
			char = CharacterService.spawn(p)
		end
		local style = if spartan then "spartan" else (if prof then prof.style else "boxing")
		table.insert(slots, buildSlot(p, char :: Model, style, if prof then prof.southpaw else false, spartan, p.DisplayName, rules))
	end
	addPlayer(a)
	if b then
		addPlayer(b)
	else
		local bot = CharacterService.spawnBot(MapBuilder.fighterSpawn(2))
		local styles = MoveData.SELECTABLE_STYLES
		local style = if spartan then "spartan" else styles[math.random(1, #styles)]
		local slot = buildSlot(nil, bot, style, math.random() < 0.25, spartan, bot.Name, rules)
		table.insert(slots, slot)
		BotAI.add(slot.fighter :: CombatService.Fighter, botDifficulty or "normal")
	end
	local fa, fb = slots[1].fighter :: CombatService.Fighter, slots[2].fighter :: CombatService.Fighter
	fa.opponent = fb
	fb.opponent = fa

	local m: Match = {
		mode = mode,
		rounds = rounds,
		training = b == nil,
		botDifficulty = botDifficulty,
		slots = slots,
		round = 1,
		state = "intro",
		stateEndsAt = 0,
		roundStartedAt = 0,
		lastResult = nil,
		final = nil,
	}
	current = m
	placeFighters(m)
	local intros = { "intro_shoulder_roll", "intro_bounce", "intro_glove_tap", "intro_wrap_hands", "taunt_neck_crack" }
	for _, s in slots do
		if rules then
			anim(s.model, "adrenaline_shot")
			-- a syringe in the right hand for the shot
			local arm = s.model:FindFirstChild("Right Arm") :: BasePart?
			if arm then
				local syr = Instance.new("Part")
				syr.Name = "Syringe"
				syr.Size = Vector3.new(0.14, 0.14, 0.9)
				syr.Color = Color3.fromRGB(220, 230, 235)
				syr.Material = Enum.Material.Glass
				syr.Transparency = 0.2
				syr.CanCollide = false
				syr.CanQuery = false
				syr.Massless = true
				local fluid = syr:Clone()
				fluid.Name = "Adrenaline"
				fluid.Size = Vector3.new(0.1, 0.1, 0.5)
				fluid.Color = Color3.fromRGB(255, 60, 40)
				fluid.Material = Enum.Material.Neon
				fluid.Transparency = 0
				local needle = syr:Clone()
				needle.Name = "Needle"
				needle.Size = Vector3.new(0.03, 0.03, 0.45)
				needle.Color = Color3.fromRGB(200, 200, 205)
				needle.Material = Enum.Material.Metal
				needle.Transparency = 0
				for _, piece in { { syr, 0 }, { fluid, 0.05 }, { needle, -0.65 } } do
					local w = Instance.new("Weld")
					w.Part0 = arm
					w.Part1 = piece[1]
					w.C0 = CFrame.new(0, -1.15, piece[2] :: number) * CFrame.Angles(math.rad(90), 0, 0)
					w.Parent = piece[1]
					piece[1].Parent = s.model
				end
				task.delay(1.6, function()
					for _, n in { "Syringe", "Adrenaline", "Needle" } do
						local x = s.model:FindFirstChild(n)
						if x then
							x:Destroy()
						end
					end
				end)
			end
		else
			anim(s.model, intros[math.random(1, #intros)])
		end
	end
	setState(m, "intro", Config.INTRO_SECONDS)
	task.delay(Config.INTRO_SECONDS, function()
		if current == m then
			beginFight(m)
		end
	end)
end

function MatchService.tryStart()
	if current then
		return
	end
	-- drop stale entries
	for i = #queue, 1, -1 do
		if not queue[i].player.Parent then
			table.remove(queue, i)
		end
	end
	if #queue == 0 then
		broadcast()
		return
	end
	local first = queue[1]
	if first.partner then
		table.remove(queue, 1)
		if first.partner.Parent then
			startMatch(first.mode, first.rounds, first.player, first.partner, nil)
		end
		return
	end
	if first.bot then
		table.remove(queue, 1)
		startMatch(first.mode, first.rounds, first.player, nil, first.bot)
		return
	end
	for i = 2, #queue do
		local e = queue[i]
		if not e.bot and not e.partner and e.mode == first.mode and e.rounds == first.rounds then
			table.remove(queue, i)
			table.remove(queue, 1)
			startMatch(first.mode, first.rounds, first.player, e.player, nil)
			return
		end
	end
	broadcast()
end

---------------------------------------------------------------------------
-- Ring-out + fight checks
---------------------------------------------------------------------------
local function outsideRing(model: Model): boolean
	local center = Config.ARENA_CENTER
	local r = Config.RING_RADIUS
	for _, name in { "Left Leg", "Right Leg", "HumanoidRootPart" } do
		local p = model:FindFirstChild(name) :: BasePart?
		if p then
			-- bottom of the limb, i.e. the foot touching the floor
			local foot = if name == "HumanoidRootPart" then p.Position else (p.CFrame * Vector3.new(0, -p.Size.Y / 2, 0))
			local d = Vector2.new(foot.X - center.X, foot.Z - center.Z).Magnitude
			-- a foot only "touches" outside when it is actually on the floor (kicks in the air don't count)
			local grounded = name == "HumanoidRootPart" or foot.Y < center.Y + 0.7
			if d > r and grounded then
				return true
			end
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and root.Position.Y < -15
end

local function heartbeat()
	local m = current
	if not m then
		return
	end
	-- a fighter left / was destroyed
	for i, s in m.slots do
		if not s.model.Parent or (s.player and not s.player.Parent) then
			if m.state == "fight" or m.state == "countdown" or m.state == "intro" then
				m.state = "fight"
				-- forfeits end the whole match: endRound adds the final win
				local other = m.slots[if i == 1 then 2 else 1]
				other.wins = winsNeeded(m) - 1
				endRound(m, i, "FORFEIT")
			end
			return
		end
	end
	if m.state == "fight" then
		for i, s in m.slots do
			local f = s.fighter
			if f and m.mode ~= "dogfight" and not f.downed and outsideRing(s.model) then
				endRound(m, i, "RING OUT")
				return
			end
		end
		if serverNow() > m.stateEndsAt then
			-- decision on remaining health
			local a, b = m.slots[1].fighter, m.slots[2].fighter
			if a and b then
				endRound(m, if a.hp >= b.hp then 2 else 1, "DECISION")
			end
		end
	end
	-- keep the crowd out of the circle while a fight is on
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and not c:GetAttribute("InMatch") then
			local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local flatPos = Vector3.new(root.Position.X, 0, root.Position.Z)
				if flatPos.Magnitude < Config.RING_RADIUS + 2 then
					local out = if flatPos.Magnitude > 0.1 then flatPos.Unit else Vector3.xAxis
					root.CFrame = CFrame.new(out * (Config.RING_RADIUS + 5) + Vector3.new(0, root.Position.Y, 0)) * root.CFrame.Rotation
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Lobby remote
---------------------------------------------------------------------------
local function removeFromQueue(player: Player)
	for i = #queue, 1, -1 do
		if queue[i].player == player then
			table.remove(queue, i)
		end
	end
end


---------------------------------------------------------------------------
-- Private lobbies: create -> share the code -> friend joins -> host starts
---------------------------------------------------------------------------
local CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

local function newCode(): string
	for _ = 1, 50 do
		local c = ""
		for _ = 1, Config.LOBBY_CODE_LENGTH do
			local i = math.random(1, #CODE_CHARS)
			c ..= string.sub(CODE_CHARS, i, i)
		end
		if not lobbies[c] then
			return c
		end
	end
	return tostring(math.random(1000, 9999))
end

local function lobbyView(l: Lobby): { [string]: any }
	local members = {}
	for _, p in l.members do
		local prof = DataService.get(p)
		table.insert(members, {
			userId = p.UserId,
			name = p.DisplayName,
			rank = if prof then Ranks.forPoints(prof.points).name else "FRESH MEAT",
			style = if prof then MoveData.getStyle(prof.style).name else "BOXING",
			host = p == l.host,
		})
	end
	return { code = l.code, mode = l.mode, rounds = l.rounds, members = members, hostId = l.host.UserId }
end

local function pushLobby(l: Lobby)
	local view = lobbyView(l)
	for _, p in l.members do
		LobbyRemote:FireClient(p, view)
	end
end

local function leaveLobby(player: Player)
	local l = lobbyOf[player]
	if not l then
		return
	end
	lobbyOf[player] = nil
	local idx = table.find(l.members, player)
	if idx then
		table.remove(l.members, idx)
	end
	if player.Parent then
		LobbyRemote:FireClient(player, nil)
	end
	if #l.members == 0 then
		lobbies[l.code] = nil
		return
	end
	if l.host == player then
		l.host = l.members[1]
	end
	pushLobby(l)
end

local function handleLobby(player: Player, kind: string, payload: any): boolean
	if kind == "createLobby" then
		leaveLobby(player)
		local l: Lobby = { code = newCode(), host = player, members = { player }, mode = "fightclub", rounds = 3 }
		lobbies[l.code] = l
		lobbyOf[player] = l
		pushLobby(l)
	elseif kind == "joinLobby" then
		if typeof(payload) ~= "string" then
			return true
		end
		local code = string.upper(string.sub(payload, 1, 8))
		local l = lobbies[code]
		if not l then
			NotifyRemote:FireClient(player, "NO LOBBY WITH CODE " .. code, Color3.fromRGB(255, 80, 70))
			return true
		end
		if #l.members >= 2 and not table.find(l.members, player) then
			NotifyRemote:FireClient(player, "THAT LOBBY IS FULL", Color3.fromRGB(255, 80, 70))
			return true
		end
		leaveLobby(player)
		table.insert(l.members, player)
		lobbyOf[player] = l
		pushLobby(l)
	elseif kind == "leaveLobby" then
		leaveLobby(player)
	elseif kind == "lobbyConfig" then
		local l = lobbyOf[player]
		if l and l.host == player and typeof(payload) == "table" then
			if payload.mode == "fightclub" or payload.mode == "spartan" or payload.mode == "dogfight" then
				l.mode = payload.mode
			end
			if payload.rounds == 1 or payload.rounds == 3 then
				l.rounds = payload.rounds
			end
			pushLobby(l)
		end
	elseif kind == "lobbyStart" then
		local l = lobbyOf[player]
		if not l or l.host ~= player then
			return true
		end
		if #l.members < 2 then
			NotifyRemote:FireClient(player, "WAITING FOR AN OPPONENT TO JOIN", Color3.fromRGB(255, 160, 60))
			return true
		end
		local a, b = l.members[1], l.members[2]
		removeFromQueue(a)
		removeFromQueue(b)
		table.insert(queue, 1, { player = a, partner = b, mode = l.mode, rounds = l.rounds, joinedAt = os.clock() })
		for _, p in l.members do
			LobbyRemote:FireClient(p, nil)
			lobbyOf[p] = nil
		end
		lobbies[l.code] = nil
		if current then
			NotifyRemote:FireClient(a, "YOUR FIGHT IS NEXT IN THE CIRCLE", Color3.fromRGB(255, 160, 60))
			NotifyRemote:FireClient(b, "YOUR FIGHT IS NEXT IN THE CIRCLE", Color3.fromRGB(255, 160, 60))
		end
		MatchService.tryStart()
		broadcast()
	else
		return false
	end
	return true
end

local VALID_MODES = { fightclub = true, spartan = true, dogfight = true }

local function onLobby(player: Player, kind: any, payload: any)
	if typeof(kind) ~= "string" then
		return
	end
	if handleLobby(player, kind, payload) then
		return
	end
	if kind == "queue" then
		if typeof(payload) ~= "table" then
			return
		end
		local mode = payload.mode
		local rounds = payload.rounds
		local bot = payload.bot
		if typeof(mode) ~= "string" or not VALID_MODES[mode] then
			return
		end
		rounds = if rounds == 3 then 3 else 1
		if bot ~= nil and (typeof(bot) ~= "string" or not BotAI.Difficulties[bot]) then
			return
		end
		if current then
			for _, s in current.slots do
				if s.player == player then
					return
				end
			end
		end
		removeFromQueue(player)
		table.insert(queue, { player = player, mode = mode, rounds = rounds, bot = bot, joinedAt = os.clock() })
		MatchService.tryStart()
		broadcast()
	elseif kind == "leaveQueue" then
		removeFromQueue(player)
		broadcast()
	elseif kind == "style" then
		local prof = DataService.get(player)
		if prof and typeof(payload) == "string" and MoveData.Styles[payload] and not MoveData.Styles[payload].hidden then
			prof.style = payload
			DataService.markDirty(player)
			ProfileRemote:FireClient(player, prof)
		end
	elseif kind == "southpaw" then
		local prof = DataService.get(player)
		if prof and typeof(payload) == "boolean" then
			prof.southpaw = payload
			DataService.markDirty(player)
			ProfileRemote:FireClient(player, prof)
		end
	elseif kind == "settings" then
		local prof = DataService.get(player)
		if prof and typeof(payload) == "table" then
			if typeof(payload.blood) == "boolean" then
				prof.settings.blood = payload.blood
			end
			if typeof(payload.shake) == "number" then
				prof.settings.shake = math.clamp(payload.shake, 0, 1.5)
			end
			if typeof(payload.sensitivity) == "number" then
				prof.settings.sensitivity = math.clamp(payload.sensitivity, 0.2, 3)
			end
			DataService.markDirty(player)
		end
	elseif kind == "sync" then
		MatchRemote:FireClient(player, snapshot())
	end
end

function MatchService.init()
	Remotes.event("Lobby").OnServerEvent:Connect(onLobby)
	Remotes.func("GetProfile").OnServerInvoke = function(player: Player)
		local t = os.clock()
		while not DataService.get(player) and os.clock() - t < 10 do
			task.wait(0.1)
		end
		return DataService.get(player)
	end
	Remotes.func("GetLeaderboard").OnServerInvoke = function(_player: Player)
		return DataService.leaderboard()
	end

	table.insert(CombatService.onStayDown, function(f: CombatService.Fighter)
		local m = current
		if not m then
			return
		end
		for i, s in m.slots do
			if s.fighter == f then
				endRound(m, i, "KO")
				return
			end
		end
	end)
	local function slotOf(m: Match, f: CombatService.Fighter): number?
		for i, s in m.slots do
			if s.fighter == f then
				return i
			end
		end
		return nil
	end
	table.insert(CombatService.onDeath, function(f: CombatService.Fighter, _attacker)
		local m = current
		local i = m and slotOf(m, f)
		if m and i then
			notify(string.upper(f.model.Name) .. " IS DEAD", Color3.fromRGB(220, 30, 30))
			endRound(m, i, "DEATH")
		end
	end)
	table.insert(CombatService.onSeriousInjury, function(f: CombatService.Fighter, region: string)
		local m = current
		local i = m and slotOf(m, f)
		if m and i then
			notify(string.upper(f.model.Name) .. ": " .. ((Config.INJURY_NAMES :: any)[region] or "SERIOUS INJURY"), Color3.fromRGB(255, 120, 60))
			if m.lastResult == nil or m.state == "fight" then
				m.injuryText = (Config.INJURY_NAMES :: any)[region]
			end
			endRound(m, i, "SERIOUS INJURY")
		end
	end)
	table.insert(CombatService.onKnockdown, function(f: CombatService.Fighter, _attacker)
		local m = current
		if m then
			broadcast()
		end
		notify(string.upper(f.model.Name) .. " IS DOWN!", Color3.fromRGB(255, 70, 60))
	end)

	Players.PlayerRemoving:Connect(function(p)
		removeFromQueue(p)
		leaveLobby(p)
		task.defer(MatchService.tryStart)
	end)

	RunService.Heartbeat:Connect(heartbeat)
	task.spawn(function()
		while true do
			task.wait(2)
			MatchService.tryStart()
		end
	end)
end

return MatchService
