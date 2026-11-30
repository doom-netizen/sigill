--!strict
--[[
	Player profiles: points (REP), rank, record, chosen style and settings.
	- DataStore calls are wrapped in pcall with retry + exponential backoff.
	- Saves use UpdateAsync so a stale server never clobbers newer data (version counter).
	- Autosave every Config.AUTOSAVE_INTERVAL, save on leave, flush on BindToClose.
	- Works in unpublished Studio places (DataStore unavailable): profiles stay in memory.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Ranks = require(Shared.Ranks)
local Moves = require(Shared.Moves)

export type Profile = {
	version: number,
	points: number,
	wins: number,
	losses: number,
	kos: number,
	ringouts: number,
	parries: number,
	bestStreak: number,
	streak: number,
	style: string,
	southpaw: boolean,
	settings: { [string]: any },
}

local DataService = {}

local profiles: { [Player]: Profile } = {}
local dirty: { [Player]: boolean } = {}

local store: DataStore? = nil
local board: OrderedDataStore? = nil
do
	local ok = pcall(function()
		store = DataStoreService:GetDataStore(Config.DATASTORE_NAME)
		board = DataStoreService:GetOrderedDataStore(Config.LEADERBOARD_NAME)
	end)
	if not ok then
		warn("[B3] DataStores unavailable (publish the place and enable Studio API access to persist ranks)")
	end
end

local function default(): Profile
	return {
		version = 0,
		points = 0,
		wins = 0,
		losses = 0,
		kos = 0,
		ringouts = 0,
		parries = 0,
		bestStreak = 0,
		streak = 0,
		style = "boxing",
		southpaw = false,
		settings = { blood = true, shake = 1, sensitivity = 1, music = 0.5 },
	}
end

local function reconcile(data: any): Profile
	local p = default()
	if type(data) == "table" then
		for k, v in data do
			if (p :: any)[k] ~= nil and typeof((p :: any)[k]) == typeof(v) then
				(p :: any)[k] = v
			end
		end
	end
	if not Moves.Styles[p.style] or Moves.Styles[p.style].hidden then
		p.style = "boxing"
	end
	return p
end

local function retry<T>(fn: () -> T, attempts: number?): (boolean, T?)
	local n = attempts or 4
	for i = 1, n do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(("[B3] DataStore attempt %d failed: %s"):format(i, tostring(result)))
		task.wait(0.5 * 2 ^ (i - 1))
	end
	return false, nil
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

function DataService.load(player: Player): Profile
	local profile = default()
	local ds = store
	if ds and player.UserId > 0 then
		local ok, data = retry(function()
			return ds:GetAsync(key(player))
		end)
		if ok then
			profile = reconcile(data)
		end
	end
	profiles[player] = profile
	DataService.updateLeaderstats(player)
	return profile
end

function DataService.save(player: Player)
	local profile = profiles[player]
	local ds = store
	if not profile or not ds or player.UserId <= 0 then
		return
	end
	retry(function()
		ds:UpdateAsync(key(player), function(old)
			if type(old) == "table" and type(old.version) == "number" and old.version > profile.version then
				-- Someone saved a newer copy (another server). Keep theirs, merge nothing.
				return nil
			end
			profile.version += 1
			return profile
		end)
		return true
	end)
	local ob = board
	if ob then
		retry(function()
			ob:SetAsync(key(player), math.floor(profile.points))
			return true
		end, 2)
	end
	dirty[player] = nil
end

function DataService.get(player: Player): Profile?
	return profiles[player]
end

function DataService.markDirty(player: Player)
	dirty[player] = true
end

function DataService.updateLeaderstats(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	local function stat(name: string, className: string): ValueBase
		local v = (ls :: Instance):FindFirstChild(name)
		if not v then
			v = Instance.new(className)
			v.Name = name
			v.Parent = ls
		end
		return v :: ValueBase
	end
	local rank = Ranks.forPoints(profile.points);
	(stat("Rank", "StringValue") :: StringValue).Value = rank.name;
	(stat("REP", "IntValue") :: IntValue).Value = math.floor(profile.points);
	(stat("Wins", "IntValue") :: IntValue).Value = profile.wins
	player:SetAttribute("RankName", rank.name)
	player:SetAttribute("Points", profile.points)
end

-- Apply a match result. Returns (delta, rankedUp)
function DataService.applyResult(player: Player, won: boolean, delta: number, info: { ko: boolean?, ringout: boolean?, parries: number? }): (number, boolean)
	local profile = profiles[player]
	if not profile then
		return 0, false
	end
	local _, before = Ranks.forPoints(profile.points)
	profile.points = math.max(0, profile.points + delta)
	if won then
		profile.wins += 1
		profile.streak += 1
		profile.bestStreak = math.max(profile.bestStreak, profile.streak)
		if info.ko then
			profile.kos += 1
		end
		if info.ringout then
			profile.ringouts += 1
		end
	else
		profile.losses += 1
		profile.streak = 0
	end
	profile.parries += info.parries or 0
	local _, after = Ranks.forPoints(profile.points)
	dirty[player] = true
	DataService.updateLeaderstats(player)
	return delta, after > before
end

local cachedBoard: { { name: string, points: number } } = {}
local boardAt = 0
function DataService.leaderboard(): { { name: string, points: number } }
	if os.clock() - boardAt < 60 and #cachedBoard > 0 then
		return cachedBoard
	end
	boardAt = os.clock()
	local result = {}
	local ob = board
	if ob then
		local ok, pages = pcall(function()
			return ob:GetSortedAsync(false, 25)
		end)
		if ok and pages then
			for _, entry in (pages :: DataStorePages):GetCurrentPage() do
				local id = tonumber(string.sub(entry.key, 3))
				local name = "Fighter"
				if id then
					local okName, n = pcall(function()
						return Players:GetNameFromUserIdAsync(id)
					end)
					if okName and n then
						name = n
					end
				end
				table.insert(result, { name = name, points = entry.value })
			end
		end
	end
	if #result == 0 then
		-- fall back to live server players
		for p, prof in profiles do
			table.insert(result, { name = p.Name, points = prof.points })
		end
		table.sort(result, function(a, b)
			return a.points > b.points
		end)
	end
	cachedBoard = result
	return result
end

function DataService.init()
	Players.PlayerRemoving:Connect(function(player)
		DataService.save(player)
		profiles[player] = nil
		dirty[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.AUTOSAVE_INTERVAL)
			for player in dirty do
				task.spawn(DataService.save, player)
			end
		end
	end)
	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				DataService.save(player)
				pending -= 1
			end)
		end
		local t = os.clock()
		while pending > 0 and os.clock() - t < 25 do
			task.wait(0.1)
		end
	end)
end

return DataService
