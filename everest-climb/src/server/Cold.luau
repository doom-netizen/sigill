-- Cold: every player has Warmth (0-100). It drains faster the higher you
-- climb and the worse the weather. Campfires and hot cocoa warm you up.
-- At 0 you become a popsicle and thaw out at your last checkpoint.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Weather = require(script.Parent.Weather)

local Cold = {}

type Heat = { center: Vector3, radius: number }
local heats: { Heat } = {}
local frozen: { [Player]: boolean } = {}
local lastQuip: { [Player]: number } = {}
local cocoaCooldown: { [Player]: number } = {}

function Cold.registerHeat(center: Vector3, radius: number)
	table.insert(heats, { center = center, radius = radius })
end

local function nearHeat(p: Vector3): boolean
	for _, h in heats do
		if (p - h.center).Magnitude <= h.radius then
			return true
		end
	end
	return false
end

function Cold.drinkCocoa(player: Player)
	local now = os.clock()
	if (cocoaCooldown[player] or 0) > now then
		Net.notify(player, "toast", "Still drinking...", "Give your tongue a second. It's hot.")
		return
	end
	cocoaCooldown[player] = now + 12
	player:SetAttribute("Warmth", 100)
	Net.notify(player, "toast", "HOT COCOA!", "Ahh. Tiny marshmallows. Warmth fully restored!")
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
			player:SetAttribute("Warmth", 100)
			player:LoadCharacter()
		end
	end)
end

local TICK = 0.25

local function step(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum or hum.Health <= 0 or frozen[player] then
		return
	end
	local pos = root.Position
	local w = Config.WEATHER[Weather.current]
	local temp = Config.tempAt(pos.Y) + w.temp
	local warmth = (player:GetAttribute("Warmth") :: number?) or 100
	local cozy = nearHeat(pos)
	if cozy then
		warmth = math.min(100, warmth + Config.HEAT_RATE * TICK)
		temp = 21
	elseif temp < 0 then
		warmth -= -temp * Config.COLD_RATE * TICK
	end
	warmth = math.max(0, warmth)
	player:SetAttribute("Warmth", warmth)
	player:SetAttribute("Temp", math.floor(temp))
	player:SetAttribute("Cozy", cozy)

	if warmth < 30 and not cozy then
		local now = os.clock()
		if (lastQuip[player] or 0) < now then
			lastQuip[player] = now + 25
			local q = Config.COLD_QUIPS
			Net.notify(player, "danger", "You're freezing!", q[math.random(1, #q)])
		end
	end
	if warmth <= 0 then
		freeze(player, char)
	end
end

function Cold.start()
	Players.PlayerRemoving:Connect(function(p)
		frozen[p] = nil
		lastQuip[p] = nil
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

return Cold
