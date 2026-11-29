-- Weather: a server-wide cycle of Clear / Snow / Blizzard / Whiteout / Fog.
-- The state is published as workspace attributes so clients can draw snow,
-- slow players down in the wind and show forecasts.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Weather = {}
Weather.current = "Clear"

local function pickNext(prev: string): string
	local total = 0
	for _, name in Config.WEATHER_ORDER do
		if name ~= prev then
			total += Config.WEATHER[name].weight
		end
	end
	local roll = math.random() * total
	for _, name in Config.WEATHER_ORDER do
		if name ~= prev then
			roll -= Config.WEATHER[name].weight
			if roll <= 0 then
				return name
			end
		end
	end
	return "Clear"
end

local function apply(name: string, seconds: number)
	local w = Config.WEATHER[name]
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		TweenService:Create(atmo, info, { Density = w.density, Haze = w.haze, Color = w.color }):Play()
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		TweenService:Create(clouds, info, { Cover = w.cover }):Play()
	end
	TweenService:Create(Lighting, info, { Brightness = w.brightness }):Play()

	local angle = math.random() * math.pi * 2
	workspace:SetAttribute("Weather", name)
	workspace:SetAttribute("Wind", Vector3.new(math.cos(angle), 0, math.sin(angle)) * w.wind)
	workspace:SetAttribute("SnowRate", w.snow)
	workspace:SetAttribute("WeatherTemp", w.temp)
end

function Weather.set(name: string)
	if not Config.WEATHER[name] then
		return
	end
	Weather.current = name
	apply(name, 8)
end

function Weather.start()
	apply("Clear", 0.1)
	task.spawn(function()
		while true do
			local w = Config.WEATHER[Weather.current]
			task.wait(math.random(w.min, w.max))
			Weather.set(pickNext(Weather.current))
		end
	end)
end

return Weather
