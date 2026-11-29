-- Progress: checkpoints, crevasse hazards, secrets, Yeti clues, summits,
-- leaderstats and saving.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Net = require(script.Parent.Net)

local Progress = {}

type Data = {
	summits: number,
	bestTime: number?,
	secrets: { [string]: boolean },
	clues: { [string]: boolean },
	checkpoint: number,
	startTime: number,
	summitedThisRun: boolean,
	loaded: boolean,
}

local data: { [Player]: Data } = {}
local checkpoints: { [number]: CFrame } = {}
local summitCenter = Vector3.zero

local SECRET_IDS: { [string]: any } = {}
for _, s in Config.SECRETS do
	SECRET_IDS[s.id] = s
end
local CLUE_IDS: { [string]: any } = {}
for _, c in Config.YETI_CLUES do
	CLUE_IDS[c.id] = c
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

local function countKeys(t: { [string]: boolean }): number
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

local function publish(player: Player)
	local d = data[player]
	if not d then
		return
	end
	player:SetAttribute("Secrets", keysString(d.secrets))
	player:SetAttribute("Clues", keysString(d.clues))
	player:SetAttribute("SecretCount", countKeys(d.secrets))
	player:SetAttribute("ClueCount", countKeys(d.clues))
	player:SetAttribute("Summits", d.summits)
	player:SetAttribute("BestTime", d.bestTime or 0)
	player:SetAttribute("StartTime", d.startTime)
	player:SetAttribute("Checkpoint", d.checkpoint)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		(ls:FindFirstChild("Summits") :: IntValue).Value = d.summits;
		(ls:FindFirstChild("Secrets") :: IntValue).Value = countKeys(d.secrets)
	end
end

local function save(player: Player)
	local d = data[player]
	if not store or not d or not d.loaded then
		return
	end
	local payload = {
		v = 1,
		summits = d.summits,
		bestTime = d.bestTime,
		secrets = d.secrets,
		clues = d.clues,
	}
	local s = store :: DataStore
	withRetry(function()
		return s:UpdateAsync("p_" .. player.UserId, function()
			return payload
		end)
	end)
end

local function load(player: Player)
	local d = data[player]
	if store then
		local s = store :: DataStore
		local ok, saved = withRetry(function()
			return s:GetAsync("p_" .. player.UserId)
		end)
		if not ok then
			-- don't overwrite real data with an empty profile
			Net.notify(player, "danger", "Couldn't load your save", "Progress this session won't be saved. Sorry!")
			return
		end
		if type(saved) == "table" then
			d.summits = tonumber(saved.summits) or 0
			d.bestTime = tonumber(saved.bestTime)
			for id, v in (if type(saved.secrets) == "table" then saved.secrets else {}) do
				if SECRET_IDS[id] and v then
					d.secrets[id] = true
				end
			end
			for id, v in (if type(saved.clues) == "table" then saved.clues else {}) do
				if CLUE_IDS[id] and v then
					d.clues[id] = true
				end
			end
		end
	end
	d.loaded = true
	publish(player)
end

---------------------------------------------------------------------------
-- Checkpoints & hazards
---------------------------------------------------------------------------
local function playerFromPart(hit: BasePart): (Player?, Model?)
	local model = hit:FindFirstAncestorOfClass("Model")
	if not model then
		return nil, nil
	end
	local player = Players:GetPlayerFromCharacter(model)
	return player, model
end

function Progress.registerCheckpoint(index: number, cf: CFrame, pad: BasePart?)
	checkpoints[index] = cf
	if pad then
		pad.Touched:Connect(function(hit)
			local player = playerFromPart(hit)
			if player then
				Progress.setCheckpoint(player, index)
			end
		end)
	end
end

function Progress.setSummitCenter(p: Vector3)
	summitCenter = p
end

function Progress.setCheckpoint(player: Player, index: number)
	local d = data[player]
	if not d or index <= d.checkpoint then
		return
	end
	d.checkpoint = index
	player:SetAttribute("Checkpoint", index)
	local zone = Config.ZONE_NAMES[index - 1] or "?"
	local cf = checkpoints[index]
	local alt = if cf then Config.altitude(cf.Position.Y) else 0
	Net.notify(player, "checkpoint", "CHECKPOINT: " .. zone, string.format("%d m. If you freeze or fall, you'll come back here.", alt))
end

function Progress.teleportToCheckpoint(player: Player)
	local d = data[player]
	local char = player.Character
	if not d or not char then
		return
	end
	local cf = checkpoints[d.checkpoint] or checkpoints[0]
	if cf then
		char:PivotTo(cf + Vector3.new(0, 3.5, 0))
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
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
-- Secrets & clues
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
		then string.format("\n\n[NEW! Secrets found: %d/%d]", countKeys(d.secrets), #Config.SECRETS)
		else "\n\n[Already found]"
	Net.notify(player, "secret", s.title, s.text .. suffix)
end

function Progress.findClue(player: Player, id: string)
	local d = data[player]
	local c = CLUE_IDS[id]
	if not d or not c then
		return
	end
	d.clues[id] = true
	publish(player)
	local n = countKeys(d.clues)
	local extra = if n >= #Config.YETI_CLUES
		then "\n\nALL CLUES FOUND! The ice sealing the Yeti's cave at The Balcony has melted... for you."
		else string.format("\n\n[Yeti clues: %d/%d]", n, #Config.YETI_CLUES)
	Net.notify(player, "clue", c.title, c.text .. extra)
end

function Progress.clueCount(player: Player): number
	local d = data[player]
	return if d then countKeys(d.clues) else 0
end

---------------------------------------------------------------------------
-- Summit!
---------------------------------------------------------------------------
function Progress.summit(player: Player)
	local d = data[player]
	if not d or d.summitedThisRun then
		return
	end
	d.summitedThisRun = true
	d.summits += 1
	local seconds = os.time() - d.startTime
	if not d.bestTime or seconds < d.bestTime then
		d.bestTime = seconds
	end
	publish(player)
	Net.Summit:FireClient(player, seconds, d.summits, countKeys(d.secrets), d.bestTime)
	Net.notifyAll("toast", player.DisplayName .. " REACHED THE SUMMIT!", "Everybody act impressed.")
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
	if (root.Position - summitCenter).Magnitude > 90 then
		return -- only from the summit
	end
	local now = os.clock()
	if (sledDebounce[player] or 0) > now then
		return
	end
	sledDebounce[player] = now + 5
	d.checkpoint = 0
	d.summitedThisRun = false
	d.startTime = os.time()
	publish(player)
	Progress.teleportToCheckpoint(player)
	Net.notify(player, "toast", "WHEEEEEEEE!", "You sledded 3,485 meters in 4 seconds. Your butt is now a popsicle. Climb again for a faster time!")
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
	local d = data[player]
	if d and d.checkpoint > 0 then
		task.delay(0.15, function()
			if player.Character == char then
				Progress.teleportToCheckpoint(player)
			end
		end)
	end
end

local function onPlayer(player: Player)
	data[player] = {
		summits = 0,
		bestTime = nil,
		secrets = {},
		clues = {},
		checkpoint = 0,
		startTime = os.time(),
		summitedThisRun = false,
		loaded = false,
	}
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local s = Instance.new("IntValue")
	s.Name = "Summits"
	s.Parent = ls
	local sec = Instance.new("IntValue")
	sec.Name = "Secrets"
	sec.Parent = ls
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

	-- anyone who falls off the world goes back to their checkpoint
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and root.Position.Y < -40 then
					Progress.teleportToCheckpoint(p)
				end
			end
		end
	end)
end

return Progress
