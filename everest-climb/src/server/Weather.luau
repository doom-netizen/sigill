-- Weather: every mountain runs its own weather cycle (Fuji is mild, K2 is
-- savage), plus a shared day/night clock. State goes out as workspace
-- attributes; each client draws the weather for wherever it's standing.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))

local Weather = {}

local state: { [string]: { name: string, ends: number } } = {}

local function pickNext(weights: { [string]: number }, prev: string): string
	local total = 0
	for _, name in Config.WEATHER_ORDER do
		if name ~= prev then
			total += weights[name] or 0
		end
	end
	local roll = math.random() * total
	for _, name in Config.WEATHER_ORDER do
		if name ~= prev then
			roll -= weights[name] or 0
			if roll <= 0 then
				return name
			end
		end
	end
	return "Clear"
end

function Weather.set(mid: string, name: string)
	local w = Config.WEATHER[name]
	if not w then
		return
	end
	state[mid] = { name = name, ends = os.clock() + math.random(w.min, w.max) }
	local angle = math.random() * math.pi * 2
	workspace:SetAttribute("Weather_" .. mid, name)
	workspace:SetAttribute("Wind_" .. mid, Vector3.new(math.cos(angle), 0, math.sin(angle)) * w.wind)
	workspace:SetAttribute("SnowRate_" .. mid, w.snow)
end

function Weather.current(mid: string): string
	local s = state[mid]
	return if s then s.name else "Clear"
end

function Weather.at(pos: Vector3): (string, Mountains.Spec)
	local m = Mountains.at(pos)
	return Weather.current(m.id), m
end

function Weather.isNight(): boolean
	local t = Lighting.ClockTime
	return t < 6.2 or t > 18.4
end

function Weather.isStorm(mid: string): boolean
	local n = Weather.current(mid)
	return n == "Blizzard" or n == "Whiteout" or n == "Tempest"
end

-- after a good night's sleep the storm on your mountain has blown over
function Weather.clearStorm(mid: string)
	if Weather.isStorm(mid) or Weather.current(mid) == "Fog" then
		Weather.set(mid, "Clear")
	end
end

function Weather.skipToMorning()
	if Weather.isNight() then
		Lighting.ClockTime = 7
	else
		Lighting.ClockTime = (Lighting.ClockTime + 8) % 24
	end
end

function Weather.start()
	Lighting.ClockTime = Config.START_CLOCK
	for _, m in Mountains.list do
		Weather.set(m.id, "Clear")
	end
	RunService.Heartbeat:Connect(function(dt)
		if Config.DAY_MINUTES > 0 then
			Lighting.ClockTime = (Lighting.ClockTime + dt * 24 / (Config.DAY_MINUTES * 60)) % 24
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for _, m in Mountains.list do
				local s = state[m.id]
				if s and now > s.ends then
					Weather.set(m.id, pickNext(m.weather, s.name))
				end
			end
			workspace:SetAttribute("Night", Weather.isNight())
		end
	end)
end

return Weather
