-- Camping: pitch your Tent anywhere.
--   * On flat ground you get a normal tent.
--   * While hanging on a rock face (ice pick) or a ladder you get a
--     PORTALEDGE: a little platform bolted to the cliff with a tent on it,
--     like real big-wall climbers.
-- Sleep in it (you or your friends) to restore Warmth, Energy and your
-- Thermos. When EVERYONE on the server is asleep (or you're playing solo)
-- the night passes and the storm on your mountain blows over.
-- (Tents are NOT checkpoints. Only the camps are - or your game pass flag.)
--
-- Sometimes, at night or in a storm, something knocks. Three times.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Vitals = require(script.Parent.Vitals)
local Weather = require(script.Parent.Weather)
local Legends = require(script.Parent.Legends)

local C = Build.Colors
local Camping = {}

type Camp = { model: Model, heat: number, spawn: CFrame, center: Vector3, kind: string }
local camps: { [Player]: Camp } = {}
local folder: Folder

local TENT_COLORS = {
	Color3.fromRGB(255, 140, 0), Color3.fromRGB(196, 40, 28), Color3.fromRGB(13, 105, 172),
	Color3.fromRGB(75, 151, 75), Color3.fromRGB(245, 205, 48), Color3.fromRGB(170, 85, 255),
}

local DREAMS = {
	"You dreamed you could jump. It was beautiful. Then you woke up.",
	"You dreamed about a warm beach. A snowman was there. He said 'chillin''.",
	"You dreamed of hot cocoa. Rivers of it.",
	"You slept like a frozen log.",
	"You dreamed someone was standing outside the tent, perfectly still, all night.",
}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function closestWall(pos: Vector3): (BasePart?, Vector3?, Vector3?)
	local best: BasePart? = nil
	local bestPoint: Vector3? = nil
	local bestDist = 5
	for _, inst in CollectionService:GetTagged("ClimbWall") do
		local part = inst :: BasePart
		if part.Parent then
			local half = part.Size / 2
			local loc = part.CFrame:PointToObjectSpace(pos)
			local clamped = Vector3.new(math.clamp(loc.X, -half.X, half.X), math.clamp(loc.Y, -half.Y, half.Y), math.clamp(loc.Z, -half.Z, half.Z))
			local world = part.CFrame:PointToWorldSpace(clamped)
			local d = (world - pos).Magnitude
			if d < bestDist then
				best, bestPoint, bestDist = part, world, d
			end
		end
	end
	if not best then
		return nil, nil, nil
	end
	return best, bestPoint, (best :: BasePart):GetAttribute("Normal") :: Vector3?
end

local function removeCamp(player: Player)
	local c = camps[player]
	if c then
		c.model:Destroy()
		Vitals.removeHeat(c.heat)
		camps[player] = nil
	end
end

local function nameTag(parent: Instance, adornee: BasePart, text: string)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 30)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.MaxDistance = 80
	bb.Adornee = adornee
	bb.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Arcade
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = text
	t.Parent = bb
end

local sleepCamp: (Player, Camp) -> ()

local function addPrompts(owner: Player, camp: Camp, hitbox: BasePart)
	local sleep = Build.prompt(hitbox, "Sleep", owner.DisplayName .. "'s camp", 12, 0.4)
	sleep.Triggered:Connect(function(player)
		sleepCamp(player, camp)
	end)
	local pack = Build.prompt(hitbox, "Pack Up", owner.DisplayName .. "'s camp", 10, 0.8)
	pack.KeyboardKeyCode = Enum.KeyCode.F
	pack.UIOffset = Vector2.new(0, -60)
	pack.Triggered:Connect(function(player)
		if player == owner and camps[owner] == camp then
			removeCamp(owner)
			Net.notify(player, "toast", "Camp packed up", "Folded into a suspiciously small bag.")
		end
	end)
end

local function placeWall(player: Player, root: BasePart, wallPoint: Vector3, normal: Vector3): boolean
	local flatN = Vector3.new(normal.X, 0, normal.Z).Unit
	local y = root.Position.Y - 3.1
	local center = Vector3.new(wallPoint.X, y, wallPoint.Z) + flatN * 2.8
	local cf = CFrame.lookAt(center, center + flatN)
	local m = Build.model(folder, "Portaledge")
	local deck = Build.part(m, Vector3.new(7, 0.5, 5), cf, C.Metal, { name = "Portaledge" })
	-- frame + straps bolted to the wall above
	for _, x in { -3.4, 3.4 } do
		Build.part(m, Vector3.new(0.3, 0.6, 5.2), cf * CFrame.new(x, 0.3, 0), C.Orange, { name = "Frame" })
		local top = Vector3.new(wallPoint.X, y + 7, wallPoint.Z) + cf.RightVector * x * 0.6
		local bottom = (cf * CFrame.new(x, 0.3, -2.4)).Position
		local len = (top - bottom).Magnitude
		Build.part(m, Vector3.new(0.15, 0.15, len), CFrame.lookAt((top + bottom) / 2, top), C.Black, { name = "Strap", collide = false })
	end
	local color = TENT_COLORS[(player.UserId % #TENT_COLORS) + 1]
	local tentCf = cf * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, math.rad(90), 0)
	Build.tent(m, tentCf, color, 0.75)
	local hitbox = Build.part(m, Vector3.new(7, 4, 5), cf * CFrame.new(0, 2.2, 0), C.White, { transparency = 1, collide = false, name = "CampHitbox" })
	hitbox.CanQuery = false
	nameTag(m, hitbox, player.DisplayName .. "'s portaledge")
	local spawnCf = CFrame.lookAt(center + Vector3.new(0, 0.3, 0), center + Vector3.new(0, 0.3, 0) - flatN)
	local heat = Vitals.registerHeat(center, 6)
	local camp: Camp = { model = m, heat = heat, spawn = spawnCf, center = center, kind = "wall" }
	camps[player] = camp
	addPrompts(player, camp, hitbox)
	-- put the climber on the ledge
	local char = player.Character
	if char then
		char:PivotTo(spawnCf + Vector3.new(0, 3.2, 0))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local _ = deck
	Net.notify(player, "toast", "PORTALEDGE UP!", "You bolted a tent to the cliff. Very brave. Very silly. Press E to sleep in it.")
	return true
end

local function placeGround(player: Player, root: BasePart): boolean
	local char = player.Character
	rayParams.FilterDescendantsInstances = { char :: Instance, folder }
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
	local below = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), rayParams)
	if not below then
		Net.notify(player, "toast", "Can't camp here", "You need to be standing on something. Or hanging on an ice wall / ladder.")
		return false
	end
	local ground = below.Position
	local cf = CFrame.lookAt(ground, ground - flat)
	local m = Build.model(folder, "PlayerTent")
	local color = TENT_COLORS[(player.UserId % #TENT_COLORS) + 1]
	local tent = Build.tent(m, cf, color, 0.85)
	for _, d in tent:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false -- you camp right where you stand
		end
	end
	-- a little lantern out front
	local lantern = Build.part(m, Vector3.new(0.6, 0.8, 0.6), cf * CFrame.new(2.6, 0.4, -3.6), C.Gold, { neon = true, collide = false, name = "Lantern" })
	Build.light(lantern, Color3.fromRGB(255, 200, 120), 12, 1)
	local hitbox = Build.part(m, Vector3.new(6, 4, 6), cf * CFrame.new(0, 2, 0), C.White, { transparency = 1, collide = false, name = "CampHitbox" })
	hitbox.CanQuery = false
	nameTag(m, hitbox, player.DisplayName .. "'s tent")
	local spawnCf = CFrame.lookAt(ground, ground + flat)
	local heat = Vitals.registerHeat(ground + Vector3.new(0, 2, 0), 7)
	local camp: Camp = { model = m, heat = heat, spawn = spawnCf, center = ground + Vector3.new(0, 1, 0), kind = "ground" }
	camps[player] = camp
	addPrompts(player, camp, hitbox)
	Net.notify(player, "toast", "CAMP SET UP!", "Press E at your tent to sleep. Sleeping restores warmth, energy and your Thermos.")
	return true
end

function Camping.place(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or Vitals.isSleeping(player) then
		return
	end
	removeCamp(player)
	rayParams.FilterDescendantsInstances = { char :: Instance, folder }
	local grounded = workspace:Raycast(root.Position, Vector3.new(0, -4.5, 0), rayParams) ~= nil
	if grounded then
		placeGround(player, root)
		return
	end
	-- hanging on something: a ladder, or a rock face in front of you
	local wall, point, normal = closestWall(root.Position)
	if wall and point and normal then
		placeWall(player, root, point, normal)
		return
	end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.1 then
		local hit = workspace:Raycast(root.Position, flat.Unit * 4, rayParams)
		if hit and math.abs(hit.Normal.Y) < 0.5 then
			placeWall(player, root, hit.Position, Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit)
			return
		end
	end
	Net.notify(player, "toast", "Can't camp here", "Stand on a ledge, or hang on a rock face / ladder, then click.")
end

local function everyoneAsleep(): boolean
	for _, p in Players:GetPlayers() do
		if not Vitals.isSleeping(p) then
			return false
		end
	end
	return true
end

sleepCamp = function(player: Player, camp: Camp)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or Vitals.isSleeping(player) or player:GetAttribute("Frozen") then
		return
	end
	if (root.Position - camp.center).Magnitude > 14 then
		return
	end
	local m = Mountains.at(camp.center)
	local spooky = Weather.isNight() or Weather.isStorm(m.id) or Weather.current(m.id) == "Fog"
	local knock = spooky and math.random() < Config.KNOCK_CHANCE

	Vitals.setSleeping(player, true)
	root.Anchored = true
	char:PivotTo(CFrame.new(camp.center + Vector3.new(0, 0.6, 0)) * CFrame.Angles(math.rad(-90), 0, 0))
	local dream = DREAMS[math.random(1, #DREAMS)]
	Net.Sleep:FireClient(player, Config.SLEEP_SECONDS, dream)
	if knock then
		task.delay(2, function()
			Net.Subtitle:FireClient(player, "*knock*", 1.2)
		end)
		task.delay(3, function()
			Net.Subtitle:FireClient(player, "*knock*", 1.2)
		end)
		task.delay(4, function()
			Net.Subtitle:FireClient(player, "*knock*", 2)
		end)
	end

	task.delay(Config.SLEEP_SECONDS, function()
		if not player.Parent then
			return
		end
		local allAsleep = everyoneAsleep()
		Vitals.restore(player)
		Vitals.refillThermos(player)
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c and r and c == char then
			c:PivotTo(camp.spawn + Vector3.new(0, 3.2, 0))
			r.Anchored = false
			r.AssemblyLinearVelocity = Vector3.zero
		end
		Vitals.setSleeping(player, false)
		if allAsleep then
			Weather.skipToMorning()
			for _, p in Players:GetPlayers() do
				local pr = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if pr then
					Weather.clearStorm(Mountains.at(pr.Position).id)
				end
			end
			Weather.clearStorm(m.id)
			Net.notifyAll("toast", "GOOD MORNING!", "Everyone slept. Hours passed and the storm blew over. Warmth, energy and Thermos restored.")
		else
			Net.notify(player, "toast", "You feel rested", "Warmth, energy and Thermos restored. (Time only skips when EVERYONE sleeps.)")
		end
		if knock then
			Legends.knocked(player)
		end
	end)
end

function Camping.init(world: Instance)
	folder = Build.folder(world, "Camps")
	Players.PlayerRemoving:Connect(removeCamp)
end

return Camping
