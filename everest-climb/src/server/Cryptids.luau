-- Cryptids: unexplained sightings during bad weather.
--   * Blizzard / Whiteout: a huge pale figure appears in the distance, walks
--     away, and vanishes if anyone gets close. Was it the Yeti? (Yes.)
--   * Fog: two glowing eyes watch you from the mist... then blink out.
-- Nobody ever gets a clear look. That's the point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Weather = require(script.Parent.Weather)

local Cryptids = {}

local SIGHTING_LINES = {
	"Did you see that?! ...nah. Probably just a big snowman. Walking. Away from you.",
	"Something HUGE just walked past in the snow. Dave says it was 'nothing'. Dave is lying.",
	"A giant shape in the storm. It waved? It definitely waved.",
}
local EYE_LINES = {
	"Two glowing eyes in the fog... and then nothing. You are NOT going to sleep tonight.",
	"Something is watching you from the mist. It blinked first. You win?",
}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function groundNear(origin: Vector3, minD: number, maxD: number): Vector3?
	local exclude = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	for _ = 1, 10 do
		local a = math.random() * math.pi * 2
		local d = minD + math.random() * (maxD - minD)
		local probe = origin + Vector3.new(math.cos(a) * d, 30, math.sin(a) * d)
		local hit = workspace:Raycast(probe, Vector3.new(0, -60, 0), params)
		if hit and math.abs(hit.Position.Y - origin.Y) < 5 and hit.Instance.Transparency < 0.5 then
			return hit.Position
		end
	end
	return nil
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

local function poof(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			TweenService:Create(d, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		end
	end
	task.delay(0.7, function()
		model:Destroy()
	end)
end

local function yetiSighting(player: Player, root: BasePart)
	local feet = groundNear(root.Position - Vector3.new(0, 3, 0), 55, 85)
	if not feet then
		return
	end
	local p = feet :: Vector3
	local away = Vector3.new(p.X - root.Position.X, 0, p.Z - root.Position.Z).Unit
	local model = Build.figure(workspace, "???", p, away, {
		head = Color3.fromRGB(225, 230, 240),
		torso = Color3.fromRGB(225, 230, 240),
		arms = Color3.fromRGB(225, 230, 240),
		legs = Color3.fromRGB(225, 230, 240),
		face = false,
		scale = 1.9,
	})
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Transparency = 0.25
		end
	end
	local lines = SIGHTING_LINES
	Net.notify(player, "toast", "...!?", lines[math.random(1, #lines)])

	local start = model:GetPivot()
	local t0 = os.clock()
	while model.Parent and os.clock() - t0 < 9 do
		local a = (os.clock() - t0) / 9
		-- the walk: a little bob each step
		local bob = math.abs(math.sin(a * 40)) * 0.4
		model:PivotTo(start + away * (a * 22) + Vector3.new(0, bob, 0))
		if anyoneWithin(model:GetPivot().Position, 28) then
			break
		end
		task.wait(0.1)
	end
	poof(model)
end

local function eyesSighting(player: Player, root: BasePart)
	local feet = groundNear(root.Position - Vector3.new(0, 3, 0), 35, 60)
	if not feet then
		return
	end
	local p = (feet :: Vector3) + Vector3.new(0, 4.5, 0)
	local model = Build.model(workspace, "???")
	local toward = Vector3.new(root.Position.X - p.X, 0, root.Position.Z - p.Z).Unit
	local side = toward:Cross(Vector3.yAxis)
	for _, s in { -0.6, 0.6 } do
		local e = Build.part(model, Vector3.new(0.5, 0.3, 0.2), CFrame.lookAt(p + side * s, p + side * s + toward), Color3.fromRGB(255, 60, 40), {
			neon = true,
			collide = false,
			smooth = true,
			shadow = false,
			name = "Eye",
		})
		Build.light(e, Color3.fromRGB(255, 60, 40), 6, 2)
	end
	local lines = EYE_LINES
	Net.notify(player, "toast", "...", lines[math.random(1, #lines)])
	local t0 = os.clock()
	while model.Parent and os.clock() - t0 < 7 do
		if anyoneWithin(p, 20) then
			break
		end
		task.wait(0.2)
	end
	model:Destroy()
end

function Cryptids.start()
	task.spawn(function()
		while true do
			task.wait(math.random(18, 30))
			local w = Weather.current
			if w ~= "Blizzard" and w ~= "Whiteout" and w ~= "Fog" then
				continue
			end
			local candidates = {}
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and Config.terraceAt(root.Position.Y) >= 0 then
					table.insert(candidates, { p, root })
				end
			end
			if #candidates == 0 then
				continue
			end
			local pick = candidates[math.random(1, #candidates)]
			if w == "Fog" then
				task.spawn(eyesSighting, pick[1], pick[2])
			else
				task.spawn(yetiSighting, pick[1], pick[2])
			end
		end
	end)
end

return Cryptids
