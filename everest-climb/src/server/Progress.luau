-- Progress: checkpoints, respawning, crevasse hazards, secrets, Yeti clues,
-- legends, summits, Summit Stones, Yak Bucks, upgrades and saving.
--
-- THE GOAL: summit Fuji, Everest and K2, take each mountain's Summit Stone,
-- and offer all three at the Old Monastery at Everest Base Camp. That makes
-- you a Legend of the Peaks: 1,000 Yak Bucks, the Golden Ice Pick (climbs
-- twice as fast) and the Door in the Ice opens...

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Net = require(script.Parent.Net)
local Tools = require(script.Parent.Tools)

local Progress = {}

type Run = { checkpoint: number, start: number?, summited: boolean }
type Data = {
	coins: number,
	summitsBy: { [string]: number },
	bestTimes: { [string]: number },
	secrets: { [string]: boolean },
	clues: { [string]: boolean },
	legends: { [string]: boolean },
	stones: { [string]: boolean },
	upgrades: { [string]: number },
	legendComplete: boolean,
	runs: { [string]: Run },
	respawn: CFrame?,
	loaded: boolean,
}

local data: { [Player]: Data } = {}

-- hooks set by PersonalCheckpoint (the game pass flag)
Progress.respawnOverride = nil :: ((Player) -> CFrame?)?
Progress.extraGear = nil :: ((Player) -> ())?
local checkpoints: { [string]: { [number]: CFrame } } = {}
local summits: { [string]: { center: Vector3, arrive: CFrame } } = {}

local SECRET_IDS: { [string]: any } = {}
for _, s in Config.SECRETS do
	SECRET_IDS[s.id] = s
end
local CLUE_IDS: { [string]: any } = {}
for _, c in Config.YETI_CLUES do
	CLUE_IDS[c.id] = c
end
local LEGEND_IDS: { [string]: any } = {}
for _, l in Config.LEGENDS do
	LEGEND_IDS[l.id] = l
end
local UPGRADE_IDS: { [string]: any } = {}
for _, u in Config.UPGRADES do
	UPGRADE_IDS[u.id] = u
end

---------------------------------------------------------------------------
-- Saving (fails gracefully in Studio when API access is off)
---------------------------------------------------------------------------
local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("EverestClimb_v1")
	end)
	if ok then
		store = result
	else
		warn("[Everest] DataStore unavailable, progress won't save:", result)
	end
end

local function withRetry<T>(fn: () -> T): (boolean, T?)
	for attempt = 1, 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn("[Everest] DataStore attempt", attempt, "failed:", result)
		task.wait(attempt * 1.5)
	end
	return false, nil
end

local function countKeys(t: { [string]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function keysString(t: { [string]: boolean }): string
	local list = {}
	for k in t do
		table.insert(list, k)
	end
	table.sort(list)
	return table.concat(list, ",")
end

local function totalSummits(d: Data): number
	local n = 0
	for _, v in d.summitsBy do
		n += v
	end
	return n
end

local function run(d: Data, mid: string): Run
	local r = d.runs[mid]
	if not r then
		r = { checkpoint = -1, start = nil, summited = false }
		d.runs[mid] = r
	end
	return r
end

local function publish(player: Player)
	local d = data[player]
	if not d then
		return
	end
	player:SetAttribute("Coins", d.coins)
	player:SetAttribute("Secrets", keysString(d.secrets))
	player:SetAttribute("Clues", keysString(d.clues))
	player:SetAttribute("SecretCount", countKeys(d.secrets))
	player:SetAttribute("ClueCount", countKeys(d.clues))
	player:SetAttribute("Legends", keysString(d.legends))
	player:SetAttribute("LegendCount", countKeys(d.legends))
	player:SetAttribute("Stones", keysString(d.stones))
	player:SetAttribute("StoneCount", countKeys(d.stones))
	player:SetAttribute("Legend", d.legendComplete)
	player:SetAttribute("Summits", totalSummits(d))
	for _, m in Mountains.list do
		player:SetAttribute("Sum_" .. m.id, d.summitsBy[m.id] or 0)
		player:SetAttribute("Best_" .. m.id, d.bestTimes[m.id] or 0)
		local r = d.runs[m.id]
		player:SetAttribute("Run_" .. m.id, if r and r.start then r.start else 0)
	end
	for _, u in Config.UPGRADES do
		player:SetAttribute("Up_" .. u.id, d.upgrades[u.id] or 0)
	end
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		(ls:FindFirstChild("Summits") :: IntValue).Value = totalSummits(d);
		(ls:FindFirstChild("Secrets") :: IntValue).Value = countKeys(d.secrets);
		(ls:FindFirstChild("Bucks") :: IntValue).Value = d.coins
	end
end
Progress.publish = publish

local function save(player: Player)
	local d = data[player]
	if not store or not d or not d.loaded then
		return
	end
	local payload = {
		v = 2,
		coins = d.coins,
		summitsBy = d.summitsBy,
		bestTimes = d.bestTimes,
		secrets = d.secrets,
		clues = d.clues,
		legends = d.legends,
		stones = d.stones,
		upgrades = d.upgrades,
		legendComplete = d.legendComplete,
	}
	local s = store :: DataStore
	withRetry(function()
		return s:UpdateAsync("p_" .. player.UserId, function()
			return payload
		end)
	end)
end

local function copyBools(src: any, valid: { [string]: any }, dst: { [string]: boolean })
	if type(src) ~= "table" then
		return
	end
	for id, v in src do
		if valid[id] and v then
			dst[id] = true
		end
	end
end

local function grantGear(player: Player)
	local d = data[player]
	if not d then
		return
	end
	Tools.give(player, "Ice Pick", true)
	Tools.give(player, "Ladder", true)
	Tools.give(player, "Tent", true)
	if Progress.extraGear then
		Progress.extraGear(player)
	end
	if (d.upgrades.Thermos or 0) > 0 then
		Tools.give(player, "Thermos", true)
	end
	if d.legendComplete then
		Tools.give(player, "Golden Ice Pick", true)
	end
end

function Progress.restockGear(player: Player)
	grantGear(player)
	Net.notify(player, "toast", "Gear restocked", "Ice pick, ladder and tent. Everything you need. Except courage.")
end

local function load(player: Player)
	local d = data[player]
	if store then
		local s = store :: DataStore
		local ok, saved = withRetry(function()
			return s:GetAsync("p_" .. player.UserId)
		end)
		if not ok then
			Net.notify(player, "danger", "Couldn't load your save", "Progress this session won't be saved. Sorry!")
			return
		end
		if type(saved) == "table" then
			d.coins = math.max(0, math.floor(tonumber(saved.coins) or 0))
			if type(saved.summitsBy) == "table" then
				for _, m in Mountains.list do
					d.summitsBy[m.id] = math.floor(tonumber(saved.summitsBy[m.id]) or 0)
				end
			elseif tonumber(saved.summits) then
				d.summitsBy.Everest = math.floor(tonumber(saved.summits) :: number) -- v1 save
			end
			if type(saved.bestTimes) == "table" then
				for _, m in Mountains.list do
					d.bestTimes[m.id] = tonumber(saved.bestTimes[m.id]) :: any
				end
			elseif tonumber(saved.bestTime) then
				d.bestTimes.Everest = tonumber(saved.bestTime) :: number
			end
			copyBools(saved.secrets, SECRET_IDS, d.secrets)
			copyBools(saved.clues, CLUE_IDS, d.clues)
			copyBools(saved.legends, LEGEND_IDS, d.legends)
			copyBools(saved.stones, Mountains.byId, d.stones)
			if type(saved.upgrades) == "table" then
				for id, lvl in saved.upgrades do
					local u = UPGRADE_IDS[id]
					if u then
						d.upgrades[id] = math.clamp(math.floor(tonumber(lvl) or 0), 0, #u.costs)
					end
				end
			end
			d.legendComplete = saved.legendComplete == true
		end
	end
	d.loaded = true
	publish(player)
	grantGear(player)
end

---------------------------------------------------------------------------
-- Coins
---------------------------------------------------------------------------
function Progress.addCoins(player: Player, amount: number, reason: string?)
	local d = data[player]
	if not d or amount == 0 then
		return
	end
	d.coins = math.max(0, d.coins + amount)
	publish(player)
	if reason then
		Net.notify(player, "coins", string.format("+%d %s", amount, Config.CURRENCY), reason)
	end
end

function Progress.getUpgrade(player: Player, id: string): number
	local d = data[player]
	return if d then d.upgrades[id] or 0 else 0
end

local buyCooldown: { [Player]: number } = {}
function Progress.buyUpgrade(player: Player, id: any)
	local d = data[player]
	if not d or type(id) ~= "string" then
		return
	end
	local u = UPGRADE_IDS[id]
	if not u then
		return
	end
	local now = os.clock()
	if (buyCooldown[player] or 0) > now then
		return
	end
	buyCooldown[player] = now + 0.3
	local lvl = d.upgrades[id] or 0
	if lvl >= #u.costs then
		Net.notify(player, "toast", u.name .. " is maxed out", "Gary has nothing better. Gary is sorry.")
		return
	end
	local cost = u.costs[lvl + 1]
	if d.coins < cost then
		Net.notify(player, "danger", "Not enough " .. Config.CURRENCY, string.format("You need %d. Summits and secrets pay well!", cost))
		return
	end
	d.coins -= cost
	d.upgrades[id] = lvl + 1
	publish(player)
	Net.notify(player, "coins", "BOUGHT: " .. u.name .. " (level " .. (lvl + 1) .. ")", u.desc)
	if id == "Thermos" then
		Tools.give(player, "Thermos", true)
		player:SetAttribute("ThermosCups", u.values[lvl + 1])
	elseif id == "Headlamp" then
		Progress.applyHeadlamp(player)
	end
	task.spawn(save, player)
end

function Progress.applyHeadlamp(player: Player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head or Progress.getUpgrade(player, "Headlamp") < 1 or head:FindFirstChild("Headlamp") then
		return
	end
	local light = Instance.new("SpotLight")
	light.Name = "Headlamp"
	light.Brightness = 3
	light.Range = 45
	light.Angle = 60
	light.Face = Enum.NormalId.Front
	light.Color = Color3.fromRGB(255, 244, 220)
	light.Parent = head
	local glow = Instance.new("PointLight")
	glow.Name = "HeadlampGlow"
	glow.Range = 10
	glow.Brightness = 0.6
	glow.Parent = head
end

---------------------------------------------------------------------------
-- Checkpoints, respawning & hazards
---------------------------------------------------------------------------
local function playerFromPart(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	return model and Players:GetPlayerFromCharacter(model)
end
Progress.playerFromPart = playerFromPart

function Progress.registerCheckpoint(mid: string, index: number, cf: CFrame, pad: BasePart?)
	checkpoints[mid] = checkpoints[mid] or {}
	checkpoints[mid][index] = cf
	if pad then
		pad.Touched:Connect(function(hit)
			local player = playerFromPart(hit)
			if player then
				Progress.setCheckpoint(player, mid, index)
			end
		end)
	end
end

function Progress.registerSummit(mid: string, center: Vector3, arrive: CFrame)
	summits[mid] = { center = center, arrive = arrive }
	checkpoints[mid] = checkpoints[mid] or {}
end

function Progress.baseCf(mid: string): CFrame
	local list = checkpoints[mid]
	return (list and list[0]) or CFrame.new(Mountains.byId[mid].baseCamp)
end

function Progress.setRespawn(player: Player, cf: CFrame)
	local d = data[player]
	if d then
		d.respawn = cf
	end
end

function Progress.setCheckpoint(player: Player, mid: string, index: number)
	local d = data[player]
	if not d then
		return
	end
	local r = run(d, mid)
	if index <= r.checkpoint then
		return
	end
	r.checkpoint = index
	local cf = checkpoints[mid] and checkpoints[mid][index]
	if cf then
		d.respawn = cf
	end
	if index == 1 and not r.start then
		r.start = os.time()
	end
	publish(player)
	if index > 0 then
		local m = Mountains.byId[mid]
		local zone = Mountains.CHECKPOINT_NAMES[index] or "?"
		local alt = if cf then m.altitude(cf.Position.Y) else 0
		Net.notify(player, "checkpoint", "CHECKPOINT: " .. string.upper(zone) .. " (" .. index .. "/3)", string.format("%s, %d m. If you freeze or fall, you'll come back here.", m.name, alt))
		Progress.addCoins(player, Config.REWARD_CHECKPOINT)
	end
end

function Progress.teleportTo(player: Player, cf: CFrame)
	local char = player.Character
	if not char then
		return
	end
	char:PivotTo(cf + Vector3.new(0, 3.5, 0))
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

function Progress.teleportToCheckpoint(player: Player)
	local d = data[player]
	local char = player.Character
	if not d or not char then
		return
	end
	local cf = (Progress.respawnOverride and Progress.respawnOverride(player)) or d.respawn or Progress.baseCf("Everest")
	char:PivotTo(cf + Vector3.new(0, 3.5, 0))
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local hazardDebounce: { [Player]: number } = {}
function Progress.registerHazard(part: BasePart)
	part.Touched:Connect(function(hit)
		local player = playerFromPart(hit)
		if not player then
			return
		end
		local now = os.clock()
		if (hazardDebounce[player] or 0) > now then
			return
		end
		hazardDebounce[player] = now + 2
		Progress.teleportToCheckpoint(player)
		local msgs = Config.CREVASSE_MESSAGES
		Net.notify(player, "danger", "WHOOPS!", msgs[math.random(1, #msgs)])
	end)
end

---------------------------------------------------------------------------
-- Secrets, clues, legends
---------------------------------------------------------------------------
function Progress.findSecret(player: Player, id: string)
	local d = data[player]
	local s = SECRET_IDS[id]
	if not d or not s then
		return
	end
	local fresh = not d.secrets[id]
	d.secrets[id] = true
	publish(player)
	local suffix = if fresh
		then string.format("\n\n[NEW! Secrets found: %d/%d   +%d %s]", countKeys(d.secrets), #Config.SECRETS, Config.REWARD_SECRET, Config.CURRENCY)
		else "\n\n[Already found]"
	Net.notify(player, "secret", s.title, s.text .. suffix)
	if fresh then
		Progress.addCoins(player, Config.REWARD_SECRET)
	end
end

function Progress.findClue(player: Player, id: string)
	local d = data[player]
	local c = CLUE_IDS[id]
	if not d or not c then
		return
	end
	local fresh = not d.clues[id]
	d.clues[id] = true
	publish(player)
	local n = countKeys(d.clues)
	local extra = if n >= #Config.YETI_CLUES
		then "\n\nALL CLUES FOUND! The ice sealing the Yeti's cave at Everest's Balcony has melted... for you."
		else string.format("\n\n[Yeti clues: %d/%d]", n, #Config.YETI_CLUES)
	Net.notify(player, "clue", c.title, c.text .. extra)
	if fresh then
		Progress.addCoins(player, Config.REWARD_CLUE)
	end
end

function Progress.clueCount(player: Player): number
	local d = data[player]
	return if d then countKeys(d.clues) else 0
end

-- returns true the first time this player documents this legend
function Progress.documentLegend(player: Player, id: string): boolean
	local d = data[player]
	if not d or not LEGEND_IDS[id] or d.legends[id] then
		return false
	end
	d.legends[id] = true
	publish(player)
	Progress.addCoins(player, Config.REWARD_LEGEND, "Legend documented: " .. LEGEND_IDS[id].name)
	task.spawn(save, player)
	return true
end

---------------------------------------------------------------------------
-- Summits, stones and the final offering
---------------------------------------------------------------------------
function Progress.summitsOn(player: Player, mid: string): number
	local d = data[player]
	return if d then d.summitsBy[mid] or 0 else 0
end

function Progress.summit(player: Player, mid: string)
	local d = data[player]
	local m = Mountains.byId[mid]
	if not d or not m then
		return
	end
	local r = run(d, mid)
	if r.summited then
		return
	end
	r.summited = true
	local s = summits[mid]
	if s then
		d.respawn = s.arrive
	end
	local first = (d.summitsBy[mid] or 0) == 0
	d.summitsBy[mid] = (d.summitsBy[mid] or 0) + 1
	local seconds = if r.start then os.time() - r.start else 0
	if r.start and (not d.bestTimes[mid] or seconds < d.bestTimes[mid]) then
		d.bestTimes[mid] = seconds
	end
	local reward = if first then m.reward * 2 else m.reward
	d.coins += reward
	publish(player)
	Net.Summit:FireClient(player, mid, seconds, d.summitsBy[mid], countKeys(d.secrets), d.bestTimes[mid] or 0, reward, d.stones[mid] == true)
	Net.notifyAll("toast", player.DisplayName .. " REACHED THE TOP OF " .. string.upper(m.name) .. "!", "Everybody act impressed.")
	task.spawn(save, player)
end

function Progress.takeStone(player: Player, mid: string)
	local d = data[player]
	if not d then
		return
	end
	if d.stones[mid] then
		Net.notify(player, "toast", "You already have this Summit Stone", "It hums in your backpack. Take it to the Old Monastery at Everest Base Camp.")
		return
	end
	d.stones[mid] = true
	publish(player)
	local n = countKeys(d.stones)
	Net.notify(player, "secret", "SUMMIT STONE: " .. string.upper(mid),
		string.format("A stone that glows like cold fire. It's warm in your hands. Nothing up here is warm.\n\nSummit Stones: %d/3. Offer all three at the Old Monastery at Everest Base Camp.", n))
	task.spawn(save, player)
end

function Progress.offerStones(player: Player)
	local d = data[player]
	if not d then
		return
	end
	if d.legendComplete then
		Net.notify(player, "clue", "The altar is quiet", "You already offered the stones. The Door in the Ice is open for you, behind the monastery.")
		return
	end
	local missing = {}
	for _, m in Mountains.list do
		if not d.stones[m.id] then
			table.insert(missing, m.name)
		end
	end
	if #missing > 0 then
		Net.notify(player, "clue", "THE ALTAR", "Three sockets. Three mountains. You're missing the stone from: " .. table.concat(missing, ", ") .. ".\nSummit it and take the stone from the top.")
		return
	end
	d.legendComplete = true
	d.coins += Config.REWARD_FINAL
	publish(player)
	Tools.give(player, "Golden Ice Pick", true)
	Net.notify(player, "secret", "LEGEND OF THE PEAKS",
		string.format("The three stones blaze. Every candle in the monastery goes out at once.\nBehind the monastery, deep in the glacier, something unlocks.\n\n+%d %s and the GOLDEN ICE PICK (climbs twice as fast).\nThe Door in the Ice is open. Go see what's been watching.", Config.REWARD_FINAL, Config.CURRENCY))
	Net.notifyAll("toast", player.DisplayName .. " IS A LEGEND OF THE PEAKS", "All three Summit Stones offered. The mountains noticed.")
	task.spawn(save, player)
end

local sledDebounce: { [Player]: number } = {}
function Progress.sledDown(player: Player)
	local d = data[player]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not d or not root then
		return
	end
	local mid: string? = nil
	for id, s in summits do
		if (root.Position - s.center).Magnitude < 90 then
			mid = id
		end
	end
	if not mid then
		return -- only from a summit
	end
	local now = os.clock()
	if (sledDebounce[player] or 0) > now then
		return
	end
	sledDebounce[player] = now + 5
	d.runs[mid :: string] = { checkpoint = 0, start = nil, summited = false }
	d.respawn = Progress.baseCf(mid :: string)
	publish(player)
	Progress.teleportTo(player, d.respawn :: CFrame)
	Net.notify(player, "toast", "WHEEEEEEEE!", "You sledded all the way down in 4 seconds. Your butt is now a popsicle. Climb again for a faster time!")
end

local yakDebounce: { [Player]: number } = {}
function Progress.yakTravel(player: Player, mid: string)
	local d = data[player]
	local dest = Mountains.byId[mid]
	if not d or not dest then
		return
	end
	local now = os.clock()
	if (yakDebounce[player] or 0) > now then
		return
	end
	yakDebounce[player] = now + 3
	if dest.gate and Progress.summitsOn(player, dest.gate) == 0 then
		Net.notify(player, "danger", "The yak refuses.", "No K2 permit! Summit " .. dest.gate .. " first. The yak has seen what K2 does to beginners.")
		return
	end
	local r = run(d, mid)
	if r.checkpoint < 0 then
		r.checkpoint = 0
	end
	d.respawn = Progress.baseCf(mid)
	Progress.teleportTo(player, d.respawn :: CFrame)
	Net.notify(player, "toast", "YAK EXPRESS: " .. string.upper(dest.baseName), "The yak galloped the whole way. You smell like yak now. Permanently.")
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local function onCharacter(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	hum.UseJumpPower = true
	hum.JumpPower = 0
	hum.JumpHeight = 0
	hum.WalkSpeed = Config.WALK_SPEED
	player:SetAttribute("Warmth", 100)
	player:SetAttribute("Energy", 100)
	player:SetAttribute("ThermosCups", Progress.thermosMax(player))
	char:WaitForChild("Head", 5)
	Progress.applyHeadlamp(player)
	grantGear(player)
	local d = data[player]
	if d and (d.respawn or (Progress.respawnOverride and Progress.respawnOverride(player))) then
		task.delay(0.15, function()
			if player.Character == char then
				Progress.teleportToCheckpoint(player)
			end
		end)
	end
end

function Progress.thermosMax(player: Player): number
	local lvl = Progress.getUpgrade(player, "Thermos")
	return if lvl > 0 then UPGRADE_IDS.Thermos.values[lvl] else 0
end

local function onPlayer(player: Player)
	data[player] = {
		coins = 0,
		summitsBy = {},
		bestTimes = {},
		secrets = {},
		clues = {},
		legends = {},
		stones = {},
		upgrades = {},
		legendComplete = false,
		runs = {},
		respawn = nil,
		loaded = false,
	}
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in { "Summits", "Secrets", "Bucks" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player
	publish(player)

	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	task.spawn(load, player)
end

function Progress.init()
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		data[player] = nil
		hazardDebounce[player] = nil
		sledDebounce[player] = nil
		yakDebounce[player] = nil
		buyCooldown[player] = nil
	end)
	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for _, p in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				save(p)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(120)
			for _, p in Players:GetPlayers() do
				task.spawn(save, p)
			end
		end
	end)

	Net.SledDown.OnServerEvent:Connect(function(player)
		Progress.sledDown(player)
	end)
	Net.BuyUpgrade.OnServerEvent:Connect(function(player, id)
		Progress.buyUpgrade(player, id)
	end)

	-- anyone who falls off the world goes back to their checkpoint
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and root.Position.Y < -40 then
					Progress.teleportToCheckpoint(p)
				elseif root then
					-- K2's rangers turn back anyone without an Everest summit
					local m, on = Mountains.at(root.Position)
					if on and m.gate and root.Position.Y > 25 and Progress.summitsOn(p, m.gate) == 0 then
						local d = data[p]
						if d then
							d.respawn = Progress.baseCf(m.id)
						end
						Progress.teleportTo(p, Progress.baseCf(m.id))
						Net.notify(p, "danger", "RANGER: NO PERMIT!", "K2 is closed to anyone who hasn't summited " .. m.gate .. ". The ranger walked you back down. He was not gentle.")
					end
				end
			end
		end
	end)
end

return Progress
