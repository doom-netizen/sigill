-- Vitals: Warmth and Energy (0-100 each).
--   Warmth drains faster the higher you are, the worse the weather, and at
--   night. Fires, cocoa, your Thermos and sleeping warm you up. At 0 you
--   become a popsicle and thaw out at your last checkpoint (or your tent).
--   Energy drains as you walk and climb (much faster up high). Resting
--   restores a little; sleeping in a tent restores it all. Low energy makes
--   you slow, and at 0 you can't climb at all - time to make camp.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Weather = require(script.Parent.Weather)

local Vitals = {}

type Heat = { center: Vector3, radius: number }
local heats: { [number]: Heat } = {}
local nextHeat = 0
local frozen: { [Player]: boolean } = {}
local sleeping: { [Player]: boolean } = {}
local lastQuip: { [Player]: number } = {}
local lastTired: { [Player]: number } = {}
local cocoaCooldown: { [Player]: number } = {}

local UPGRADES: { [string]: any } = {}
for _, u in Config.UPGRADES do
	UPGRADES[u.id] = u
end

local function upgradeValue(player: Player, id: string): number
	local lvl = (player:GetAttribute("Up_" .. id) :: number?) or 0
	if lvl <= 0 then
		return 0
	end
	return UPGRADES[id].values[lvl] or 0
end
Vitals.upgradeValue = upgradeValue

function Vitals.registerHeat(center: Vector3, radius: number): number
	nextHeat += 1
	heats[nextHeat] = { center = center, radius = radius }
	return nextHeat
end

function Vitals.removeHeat(id: number)
	heats[id] = nil
end

local function nearHeat(p: Vector3): boolean
	for _, h in heats do
		if (p - h.center).Magnitude <= h.radius then
			return true
		end
	end
	return false
end

function Vitals.setSleeping(player: Player, on: boolean)
	sleeping[player] = if on then true else nil
	player:SetAttribute("Sleeping", on)
end

function Vitals.isSleeping(player: Player): boolean
	return sleeping[player] == true
end

function Vitals.restore(player: Player)
	player:SetAttribute("Warmth", 100)
	player:SetAttribute("Energy", 100)
end

function Vitals.refillThermos(player: Player)
	player:SetAttribute("ThermosCups", upgradeValue(player, "Thermos"))
end

function Vitals.drinkCocoa(player: Player, refill: boolean?)
	local now = os.clock()
	if (cocoaCooldown[player] or 0) > now then
		Net.notify(player, "toast", "Still drinking...", "Give your tongue a second. It's hot.")
		return
	end
	cocoaCooldown[player] = now + 8
	player:SetAttribute("Warmth", 100)
	player:SetAttribute("Energy", math.min(100, ((player:GetAttribute("Energy") :: number?) or 100) + 25))
	local extra = ""
	if refill and upgradeValue(player, "Thermos") > 0 then
		Vitals.refillThermos(player)
		extra = " Thermos refilled!"
	end
	Net.notify(player, "toast", "HOT COCOA!", "Ahh. Tiny marshmallows. Warm again, and a bit less tired." .. extra)
end

function Vitals.drinkThermos(player: Player)
	local cups = (player:GetAttribute("ThermosCups") :: number?) or 0
	if cups <= 0 then
		Net.notify(player, "toast", "Thermos is empty", "Refill it at any camp's cocoa crate, or by sleeping.")
		return
	end
	player:SetAttribute("ThermosCups", cups - 1)
	player:SetAttribute("Warmth", 100)
	player:SetAttribute("Energy", math.min(100, ((player:GetAttribute("Energy") :: number?) or 100) + 25))
	Net.notify(player, "toast", "GLUG GLUG GLUG", string.format("Thermos cocoa! Warm again. %d cup(s) left.", cups - 1))
end

local function freeze(player: Player, char: Model)
	if frozen[player] then
		return
	end
	frozen[player] = true
	player:SetAttribute("Frozen", true)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.Color = Color3.fromRGB(160, 215, 255)
			d.Material = Enum.Material.Ice
		end
	end
	if root then
		root.Anchored = true
		local cube = Build.part(char, Vector3.new(5, 7, 5), root.CFrame * CFrame.new(0, -0.5, 0), Build.Colors.Ice, {
			name = "IceCube",
			transparency = 0.55,
			collide = false,
			reflectance = 0.2,
		})
		cube.Anchored = true
	end
	local msgs = Config.FREEZE_MESSAGES
	Net.notify(player, "danger", "YOU FROZE!", msgs[math.random(1, #msgs)])
	task.delay(3.5, function()
		frozen[player] = nil
		if player.Parent then
			player:SetAttribute("Frozen", false)
			player:LoadCharacter()
		end
	end)
end

local TICK = 0.25

-- temperature where this player stands, and the mountain they're near
function Vitals.temperatureAt(pos: Vector3): (number, Mountains.Spec, boolean)
	local m, on = Mountains.at(pos)
	local base = if on then m.tempAt(pos.Y) else -3
	local w = Config.WEATHER[Weather.current(m.id)]
	local t = base + w.temp
	if Weather.isNight() then
		t += Config.NIGHT_TEMP
	end
	return t, m, on
end

local function step(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum or hum.Health <= 0 or frozen[player] then
		return
	end
	if sleeping[player] then
		player:SetAttribute("Cozy", true)
		return
	end
	local pos = root.Position
	local temp, m, on = Vitals.temperatureAt(pos)
	local warmth = (player:GetAttribute("Warmth") :: number?) or 100
	local energy = (player:GetAttribute("Energy") :: number?) or 100
	local cozy = nearHeat(pos)

	-- warmth
	if cozy then
		warmth = math.min(100, warmth + Config.HEAT_RATE * TICK)
		temp = 21
	elseif temp < 0 then
		local jacket = upgradeValue(player, "Jacket")
		warmth -= -temp * Config.COLD_RATE * TICK * (1 - jacket)
	end
	warmth = math.max(0, warmth)

	-- energy
	local v = root.AssemblyLinearVelocity
	local horiz = Vector3.new(v.X, 0, v.Z).Magnitude
	local altFactor = 1
	if on then
		altFactor = 1 + 1.6 * m.frac(pos.Y) * (1 - upgradeValue(player, "Oxygen"))
	end
	if warmth < 30 then
		altFactor *= 1.4
	end
	if v.Y > 3 then
		energy -= Config.ENERGY_CLIMB * altFactor * TICK
	elseif horiz > 2 then
		energy -= Config.ENERGY_WALK * altFactor * TICK
	else
		energy += (if cozy then Config.ENERGY_FIRE else Config.ENERGY_REST) * TICK
	end
	if cozy and horiz > 2 then
		energy += 1 * TICK
	end
	energy = math.clamp(energy, 0, 100)

	player:SetAttribute("Warmth", warmth)
	player:SetAttribute("Energy", energy)
	player:SetAttribute("Temp", math.floor(temp))
	player:SetAttribute("Cozy", cozy)

	local now = os.clock()
	if warmth < 30 and not cozy and (lastQuip[player] or 0) < now then
		lastQuip[player] = now + 25
		local q = Config.COLD_QUIPS
		Net.notify(player, "danger", "You're freezing!", q[math.random(1, #q)])
	end
	if energy < 20 and (lastTired[player] or 0) < now then
		lastTired[player] = now + 30
		local q = Config.TIRED_QUIPS
		Net.notify(player, "danger", "You're exhausted!", q[math.random(1, #q)])
	end
	if warmth <= 0 then
		freeze(player, char)
	end
end

function Vitals.start()
	Players.PlayerRemoving:Connect(function(p)
		frozen[p] = nil
		sleeping[p] = nil
		lastQuip[p] = nil
		lastTired[p] = nil
		cocoaCooldown[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			for _, p in Players:GetPlayers() do
				step(p)
			end
		end
	end)
end

return Vitals
