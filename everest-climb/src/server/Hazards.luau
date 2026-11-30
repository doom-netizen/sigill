-- Hazards: what makes violent weather dangerous.
--   * GUSTS (Tempests anywhere, and K2 storms): a warning, then a shove in
--     the wind's direction. Stand still to brace. Crampons help.
--   * ICEFALL (Tempests, and K2 storms): on the mountain, chunks of ice break
--     loose from the slope above you and come down at you. A red ring shows where. Get
--     hit and you go flying - maybe right off the ledge. Helmets help.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Weather = require(script.Parent.Weather)
local Vitals = require(script.Parent.Vitals)

local C = Build.Colors
local Hazards = {}

local nextGust: { [Player]: number } = {}
local nextIce: { [Player]: number } = {}
local folder: Folder

local BONKS = {
	"BONK! A chunk of ice hit you square in the face.",
	"The mountain threw ice at you. Rude.",
	"Ice to the dome! Maybe buy a helmet?",
	"Incoming iceberg! (You were the target.)",
}

local function intensity(m: Mountains.Spec): (number, number)
	-- returns gust chance, icefall chance for the current weather there
	local w = Weather.current(m.id)
	if w == "Tempest" then
		return 1, m.icefall
	end
	if m.id == "K2" and (w == "Blizzard" or w == "Whiteout") then
		return 0.5, 0.5
	end
	return 0, 0
end

local function gust(player: Player, m: Mountains.Spec)
	local wind = (workspace:GetAttribute("Wind_" .. m.id) :: Vector3?) or Vector3.new(1, 0, 0)
	local dir = if wind.Magnitude > 0.1 then wind.Unit else Vector3.new(1, 0, 0)
	local strength = Config.GUST_SPEED * (1 - Vitals.upgradeValue(player, "Crampons"))
	Net.Gust:FireClient(player, dir, strength, 1.5)
end

local function shatter(chunk: BasePart)
	local pos = chunk.Position
	chunk:Destroy()
	for _ = 1, 6 do
		local bit = Build.part(folder, Vector3.new(1, 0.6, 1), CFrame.new(pos + Vector3.new(math.random() * 2 - 1, 1, math.random() * 2 - 1)), C.Ice, {
			name = "IceBit",
			transparency = 0.1,
		})
		bit.Anchored = false
		bit.CanCollide = false
		bit.AssemblyLinearVelocity = Vector3.new(math.random(-20, 20), math.random(10, 25), math.random(-20, 20))
		Debris:AddItem(bit, 2.5)
	end
end

local downParams = RaycastParams.new()
downParams.FilterType = Enum.RaycastFilterType.Exclude

local function icefall(player: Player, m: Mountains.Spec, root: BasePart)
	-- ice breaks loose from the slope above you and comes down
	local toCenter = Vector3.new(m.center.X - root.Position.X, 0, m.center.Z - root.Position.Z)
	local n = if toCenter.Magnitude > 1 then -toCenter.Unit else Vector3.new(1, 0, 0)
	downParams.FilterDescendantsInstances = { player.Character :: Instance, folder }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -20, 0), downParams)
	local floorY = if hit then hit.Position.Y else root.Position.Y - 3
	local landing = Vector3.new(root.Position.X + math.random(-2, 2), floorY, root.Position.Z + math.random(-2, 2))
	local source = root.Position - n * 2 + Vector3.new(0, 36, 0) -- the column above you is open air
	Net.IceWarning:FireAllClients(landing, 1.6)

	task.delay(1.6, function()
		local chunk = Build.part(folder, Vector3.new(4, 3, 4), CFrame.new(source) * CFrame.Angles(math.random(), math.random(), 0), C.Ice, {
			name = "FallingIce",
			studSides = true,
			reflectance = 0.15,
			transparency = 0.05,
		})
		chunk.Anchored = false
		local h = math.max(1, source.Y - landing.Y)
		local t = math.sqrt(2 * h / workspace.Gravity)
		local flat = Vector3.new(landing.X - source.X, 0, landing.Z - source.Z)
		chunk.AssemblyLinearVelocity = flat / t
		pcall(function()
			chunk:SetNetworkOwner(nil)
		end)
		local spawned = os.clock()
		local hit: { [Player]: boolean } = {}
		local done = false
		chunk.Touched:Connect(function(other)
			if done then
				return
			end
			local model = other:FindFirstAncestorOfClass("Model")
			local victim = model and Players:GetPlayerFromCharacter(model)
			if victim then
				if not hit[victim] then
					hit[victim] = true
					local helmet = Vitals.upgradeValue(victim, "Helmet")
					local crampons = Vitals.upgradeValue(victim, "Crampons")
					local power = Config.ICEFALL_KNOCK * (1 - helmet) * (1 - crampons * 0.5)
					local dir = if flat.Magnitude > 0.1 then flat.Unit else n
					Net.Knockback:FireClient(victim, dir * power + Vector3.new(0, power * 0.35, 0), helmet < 0.5)
					victim:SetAttribute("Energy", math.max(0, ((victim:GetAttribute("Energy") :: number?) or 100) - 10))
					local msg = if helmet > 0 then "Your helmet went DONK. You barely felt it." else BONKS[math.random(1, #BONKS)]
					Net.notify(victim, "danger", "ICEFALL!", msg)
				end
			elseif os.clock() - spawned > 0.25 and other.CanCollide and other.Anchored then
				done = true
				shatter(chunk)
			end
		end)
		Debris:AddItem(chunk, 6)
	end)
end

function Hazards.start(world: Instance)
	folder = Build.folder(world, "Hazards")
	Players.PlayerRemoving:Connect(function(p)
		nextGust[p] = nil
		nextIce[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for _, p in Players:GetPlayers() do
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root or Vitals.isSleeping(p) or p:GetAttribute("Frozen") then
					continue
				end
				local m, on = Mountains.at(root.Position)
				local gustChance, iceChance = intensity(m)
				if not on then
					gustChance *= 0.3
					iceChance = 0
				end
				if gustChance > 0 and now > (nextGust[p] or 0) then
					nextGust[p] = now + math.random(7, 14)
					if math.random() < gustChance then
						gust(p, m)
					end
				end
				if iceChance > 0 and root.Position.Y < m.peak - 10 and now > (nextIce[p] or 0) then
					nextIce[p] = now + math.random(8, 16)
					if math.random() < iceChance then
						icefall(p, m, root)
					end
				end
			end
		end
	end)
end

return Hazards
