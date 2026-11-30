-- Legends: the mountains' cryptids. They are mostly RUMOR.
--
--   * Rumors: every few minutes the expedition radio crackles with a sighting
--     ("a guy called Steve saw something tall on K2's Shoulder...") and
--     everyone gets the grainy analog photo they took. The thing is never
--     seen again.
--   * Glimpses: in fog, storms or at night, YOU might see one - for a second -
--     far away. Your camera goes off. The photo is terrible. It's gone.
--   * Unseen: sometimes you never see anything. A voice calls your name from
--     the fog. Footsteps crunch up behind you. Lights blink on a cliff where
--     nobody could be. Three knocks on your tent.
--
-- Documenting a legend (getting YOUR photo of it) fills in the Legends
-- journal and pays Yak Bucks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Weather = require(script.Parent.Weather)
local Progress = require(script.Parent.Progress)
local Vitals = require(script.Parent.Vitals)

local Legends = {}

local BY_ID: { [string]: any } = {}
for _, l in Config.LEGENDS do
	BY_ID[l.id] = l
end

local lastRumor: { id: string, seed: number, caption: string, text: string }? = nil
local nextGlimpse: { [Player]: number } = {}

local function year(): string
	return tostring(math.random(1971, 1999))
end

-- send a photo to a player and (maybe) document the legend
function Legends.document(player: Player, id: string, source: string)
	local l = BY_ID[id]
	if not l then
		return
	end
	local fresh = Progress.documentLegend(player, id)
	local caption = string.format("%s - taken by you, via %s", l.name, source)
	Net.Photo:FireClient(player, id, math.random(1, 1e6), caption, if fresh then "new" else "yours")
end

function Legends.knocked(player: Player)
	Net.notify(player, "clue", "...three knocks.",
		"Something knocked on your tent in the night. Three times. You unzipped the door and took a photo into the dark.\n\nIn the morning there were no footprints. Only yours.")
	Legends.document(player, "Knocker", "a photo out of your tent at 3 a.m.")
end

function Legends.replayRumor(player: Player)
	if not lastRumor then
		Net.notify(player, "radio", "[RADIO] ...static...", "Nothing on the radio right now. Something always comes in eventually.")
		return
	end
	local r = lastRumor :: any
	Net.notify(player, "radio", "[RADIO] Last report", r.text)
	Net.Photo:FireClient(player, r.id, r.seed, r.caption, "rumor")
end

---------------------------------------------------------------------------
-- rumors over the radio
---------------------------------------------------------------------------
local RUMOR_POOL = { "Yeti", "TallMan", "PaleClimber", "Stag", "Worm", "Knocker" }
local RUMOR_VERBS = {
	Yeti = "saw something huge and pale crossing the glacier in the storm",
	TallMan = "saw a very tall, very thin figure standing on the ridge. It didn't move. At all",
	PaleClimber = "saw a climber in an old red coat up ahead and tried to catch up. They never got any closer",
	Stag = "saw a stag on Fuji's slope. They say it didn't have a face",
	Worm = "saw something long move under the ice of Lake Brr",
	Knocker = "heard three knocks on their tent last night. There were no footprints",
}

local function broadcastRumor()
	local id = RUMOR_POOL[math.random(1, #RUMOR_POOL)]
	local who = Config.RUMOR_SOURCES[math.random(1, #Config.RUMOR_SOURCES)]
	local m = if id == "Stag" then Mountains.Fuji elseif id == "Worm" then Mountains.Everest else Mountains.list[math.random(1, #Mountains.list)]
	local zone = m.zones[math.random(1, #m.zones)]
	local where = if id == "Worm" then "Lake Brr" else zone.name
	local ending = Config.RUMOR_ENDINGS[math.random(1, #Config.RUMOR_ENDINGS)]
	local text = string.format("...kshhh... %s near %s %s. %s ...kshhh...", who, where, RUMOR_VERBS[id], ending)
	local seed = math.random(1, 1e6)
	local caption = string.format("%s - photo by %s, near %s, '%s", BY_ID[id].name, who, where, year():sub(3))
	lastRumor = { id = id, seed = seed, caption = caption, text = text }
	Net.notifyAll("radio", "[RADIO] Sighting reported", text)
	Net.Photo:FireAllClients(id, seed, caption, "rumor")
end

---------------------------------------------------------------------------
-- apparitions (seen for a moment, then gone)
---------------------------------------------------------------------------
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function groundNear(origin: Vector3, minD: number, maxD: number, yTolerance: number): Vector3?
	local exclude = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	for _ = 1, 12 do
		local a = math.random() * math.pi * 2
		local d = minD + math.random() * (maxD - minD)
		local probe = origin + Vector3.new(math.cos(a) * d, 40, math.sin(a) * d)
		local hit = workspace:Raycast(probe, Vector3.new(0, -90, 0), params)
		if hit and math.abs(hit.Position.Y - origin.Y) < yTolerance and hit.Instance.Transparency < 0.5 then
			return hit.Position
		end
	end
	return nil
end

local function ghostly(model: Model, transparency: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Transparency = transparency
		end
	end
end

local function anyoneWithin(p: Vector3, r: number): boolean
	for _, plr in Players:GetPlayers() do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - p).Magnitude < r then
			return true
		end
	end
	return false
end

local function vanish(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			TweenService:Create(d, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		end
	end
	task.delay(0.4, function()
		model:Destroy()
	end)
end

local function tallMan(feet: Vector3, facing: Vector3): Model
	local m = Build.model(workspace, "???")
	local cf = CFrame.lookAt(feet, feet + Vector3.new(facing.X, 0, facing.Z))
	local col = Color3.fromRGB(12, 12, 16)
	local function p(size: Vector3, off: Vector3)
		Build.part(m, size, cf * CFrame.new(off), col, { smooth = true })
	end
	p(Vector3.new(0.5, 7, 0.5), Vector3.new(-0.4, 3.5, 0))
	p(Vector3.new(0.5, 7, 0.5), Vector3.new(0.4, 3.5, 0))
	p(Vector3.new(1.5, 5, 0.7), Vector3.new(0, 9.5, 0))
	p(Vector3.new(0.4, 7.5, 0.4), Vector3.new(-1, 8.4, 0))
	p(Vector3.new(0.4, 7.5, 0.4), Vector3.new(1, 8.4, 0))
	p(Vector3.new(1, 1.5, 1), Vector3.new(0, 12.8, 0))
	return m
end

local function paleClimber(feet: Vector3, facing: Vector3): Model
	local m, parts = Build.figure(workspace, "???", feet, facing, {
		head = Color3.fromRGB(215, 215, 220),
		torso = Color3.fromRGB(150, 30, 25),
		arms = Color3.fromRGB(150, 30, 25),
		legs = Color3.fromRGB(50, 45, 40),
		face = false,
	})
	Build.part(m, Vector3.new(1.4, 0.5, 1.4), parts.Head.CFrame * CFrame.new(0, 0.7, 0), Color3.fromRGB(60, 50, 40), { smooth = true })
	Build.part(m, Vector3.new(1.4, 2, 0.6), parts.Torso.CFrame * CFrame.new(0, 0, 0.8), Color3.fromRGB(90, 70, 50), { smooth = true })
	return m
end

local function stag(feet: Vector3, facing: Vector3): Model
	local m = Build.model(workspace, "???")
	local cf = CFrame.lookAt(feet, feet + Vector3.new(facing.X, 0, facing.Z))
	local col = Color3.fromRGB(30, 26, 24)
	local function p(size: Vector3, c: CFrame, color: Color3?)
		Build.part(m, size, c, color or col, { smooth = true })
	end
	p(Vector3.new(2, 2.2, 5), cf * CFrame.new(0, 4.5, 0))
	for _, x in { -0.7, 0.7 } do
		for _, z in { -2, 2 } do
			p(Vector3.new(0.4, 3.6, 0.4), cf * CFrame.new(x, 1.8, z))
		end
	end
	p(Vector3.new(0.9, 2.6, 0.9), cf * CFrame.new(0, 6.2, -2.4) * CFrame.Angles(math.rad(-25), 0, 0))
	local head = cf * CFrame.new(0, 7.6, -3.2)
	p(Vector3.new(1, 1, 1.8), head)
	p(Vector3.new(0.7, 0.7, 0.1), head * CFrame.new(0, 0, -0.95), Color3.new(0, 0, 0))
	for _, x in { -1, 1 } do
		p(Vector3.new(0.2, 3, 0.2), head * CFrame.new(x * 0.5, 1.6, 0) * CFrame.Angles(0, 0, x * -0.5))
		p(Vector3.new(0.18, 1.6, 0.18), head * CFrame.new(x * 1.3, 2.4, 0) * CFrame.Angles(0, 0, x * -1.2))
		p(Vector3.new(0.18, 1.4, 0.18), head * CFrame.new(x * 0.9, 3.1, 0.2) * CFrame.Angles(0.4, 0, x * 0.3))
	end
	return m
end

local function yeti(feet: Vector3, facing: Vector3): Model
	local pale = Color3.fromRGB(225, 230, 240)
	return (Build.figure(workspace, "???", feet, facing, { head = pale, torso = pale, arms = pale, legs = pale, face = false, scale = 1.9 }))
end

type Glimpse = {
	id: string,
	build: (Vector3, Vector3) -> Model,
	minD: number,
	maxD: number,
	walk: number,
	vanishAt: number,
	life: number,
	line: string,
}

local GLIMPSES: { [string]: Glimpse } = {
	Yeti = { id = "Yeti", build = yeti, minD = 55, maxD = 85, walk = 22, vanishAt = 28, life = 8,
		line = "Something HUGE walked through the storm. Your camera went off by itself." },
	TallMan = { id = "TallMan", build = tallMan, minD = 70, maxD = 110, walk = 0, vanishAt = 50, life = 4,
		line = "There's someone very tall on the ridge. Perfectly still. *click* ...and it's gone." },
	PaleClimber = { id = "PaleClimber", build = paleClimber, minD = 40, maxD = 60, walk = 14, vanishAt = 30, life = 7,
		line = "A climber in a red coat, up ahead. You call out. They don't turn around. *click*" },
	Stag = { id = "Stag", build = stag, minD = 45, maxD = 75, walk = 0, vanishAt = 35, life = 4,
		line = "A stag stands in the fog. Where its face should be there's... nothing. *click*" },
}

local function glimpse(player: Player, root: BasePart, g: Glimpse)
	local feet = groundNear(root.Position - Vector3.new(0, 3, 0), g.minD, g.maxD, if g.id == "TallMan" then 40 else 6)
	if not feet then
		return
	end
	local p = feet :: Vector3
	local toPlayer = Vector3.new(root.Position.X - p.X, 0, root.Position.Z - p.Z).Unit
	local facing = if g.walk > 0 then -toPlayer else toPlayer
	local model = g.build(p, facing)
	ghostly(model, if g.id == "TallMan" then 0.05 else 0.2)
	task.delay(0.9, function()
		if model.Parent then
			Net.notify(player, "eerie", "...", g.line)
			Legends.document(player, g.id, "a panicked snapshot")
		end
	end)
	local start = model:GetPivot()
	local t0 = os.clock()
	while model.Parent and os.clock() - t0 < g.life do
		local a = (os.clock() - t0) / g.life
		if g.walk > 0 then
			local bob = math.abs(math.sin(a * 40)) * 0.3
			model:PivotTo(start + facing * (a * g.walk) + Vector3.new(0, bob, 0))
		end
		if anyoneWithin(model:GetPivot().Position, g.vanishAt) then
			break
		end
		task.wait(0.1)
	end
	vanish(model)
end

local function eyes(player: Player, root: BasePart)
	local feet = groundNear(root.Position - Vector3.new(0, 3, 0), 35, 60, 6)
	if not feet then
		return
	end
	local p = (feet :: Vector3) + Vector3.new(0, 4.5, 0)
	local model = Build.model(workspace, "???")
	local toward = Vector3.new(root.Position.X - p.X, 0, root.Position.Z - p.Z).Unit
	local side = toward:Cross(Vector3.yAxis)
	for _, s in { -0.6, 0.6 } do
		local e = Build.part(model, Vector3.new(0.5, 0.3, 0.2), CFrame.lookAt(p + side * s, p + side * s + toward), Color3.fromRGB(255, 60, 40), {
			neon = true, collide = false, smooth = true, shadow = false, name = "Eye",
		})
		Build.light(e, Color3.fromRGB(255, 60, 40), 6, 2)
	end
	Net.notify(player, "eerie", "...", "Two glowing eyes in the fog. Watching. Then they blink out.")
	local t0 = os.clock()
	while model.Parent and os.clock() - t0 < 6 do
		if anyoneWithin(p, 20) then
			break
		end
		task.wait(0.2)
	end
	model:Destroy()
end

local function aloneNear(player: Player, pos: Vector3): boolean
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local r = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r and (r.Position - pos).Magnitude < 70 then
				return false
			end
		end
	end
	return true
end

-- returns true if something actually happened
local function eerieTick(player: Player, root: BasePart): boolean
	local m, on = Mountains.at(root.Position)
	local w = Weather.current(m.id)
	local night = Weather.isNight()
	local foggy = w == "Fog" or w == "Whiteout"
	local stormy = w == "Blizzard" or w == "Whiteout" or w == "Tempest"
	local snowy = w == "Snow" or stormy
	local spooky = foggy or night or stormy
	if not spooky then
		return false
	end
	local roll = math.random()
	local alone = aloneNear(player, root.Position)

	if (m.id == "Everest" or m.id == "K2") and on and stormy and roll < 0.12 then
		task.spawn(glimpse, player, root, GLIMPSES.Yeti)
	elseif m.id == "Fuji" and (foggy or night) and roll < 0.14 then
		task.spawn(glimpse, player, root, GLIMPSES.Stag)
	elseif (foggy or night) and roll < 0.22 then
		task.spawn(glimpse, player, root, GLIMPSES.TallMan)
	elseif on and (snowy or foggy or night) and roll < 0.32 then
		task.spawn(glimpse, player, root, GLIMPSES.PaleClimber)
	elseif foggy and roll < 0.42 then
		task.spawn(eyes, player, root)
	elseif (foggy or night) and roll < 0.52 then
		Net.Subtitle:FireClient(player, string.format('[a voice in the fog]: "...%s... up here..."', player.DisplayName), 4)
	elseif alone and roll < 0.64 then
		Net.Eerie:FireClient(player, "footsteps")
	elseif night and roll < 0.72 then
		Net.Eerie:FireClient(player, "lights")
	else
		return false
	end
	return true
end

-- Scary stuff is RARE on purpose. See the EERIE_* / RUMOR_* knobs in Config.
function Legends.start()
	local function onPlayer(p: Player)
		-- nothing spooky for the first few minutes of a visit
		nextGlimpse[p] = os.clock() + Config.EERIE_FIRST_DELAY
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		nextGlimpse[p] = nil
	end)
	-- the radio: a rumor (and its photo) once in a long while
	task.spawn(function()
		task.wait(Config.RUMOR_FIRST_DELAY)
		while true do
			if #Players:GetPlayers() > 0 then
				broadcastRumor()
			end
			task.wait(math.random(Config.RUMOR_MIN, Config.RUMOR_MAX))
		end
	end)
	-- personal encounters: only in fog / storms / at night, and with a long
	-- cooldown after anything happens
	task.spawn(function()
		while true do
			task.wait(30)
			local now = os.clock()
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and not Vitals.isSleeping(p) and not p:GetAttribute("Frozen") and now > (nextGlimpse[p] or 0) then
					if math.random() < Config.EERIE_CHANCE and eerieTick(p, root) then
						nextGlimpse[p] = now + math.random(Config.EERIE_COOLDOWN_MIN, Config.EERIE_COOLDOWN_MAX)
					end
				end
			end
		end
	end)
end

return Legends
