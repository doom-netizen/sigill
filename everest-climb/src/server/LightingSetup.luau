-- LightingSetup: the look of the game, using the exact values from your
-- Studio screenshots (Lighting, Atmosphere, Clouds, Sky, Bloom,
-- ColorCorrection, SunRays).

local Lighting = game:GetService("Lighting")

local LightingSetup = {}

-- Your screenshot used a "Realistic Skybox" whose asset ids were cut off
-- (they start with http://www.roblox.com/asset/?id=9145...). Paste the full
-- ids here to use it; leave them empty for Roblox's default clear sky.
local SKYBOX = {
	SkyboxBk = "",
	SkyboxDn = "",
	SkyboxFt = "",
	SkyboxLf = "",
	SkyboxRt = "",
	SkyboxUp = "",
}

local function set(obj: Instance, props: { [string]: any })
	for k, v in props do
		local ok, err = pcall(function()
			(obj :: any)[k] = v
		end)
		if not ok then
			warn(("[Everest] couldn't set %s.%s: %s"):format(obj.ClassName, k, tostring(err)))
		end
	end
end

local function getOrMake(parent: Instance, class: string, name: string): Instance
	local existing = parent:FindFirstChildOfClass(class)
	if existing then
		return existing
	end
	local i = Instance.new(class)
	i.Name = name
	i.Parent = parent
	return i
end

function LightingSetup.apply()
	set(Lighting, {
		Ambient = Color3.fromRGB(0, 0, 0),
		Brightness = 3.2,
		ColorShift_Bottom = Color3.fromRGB(78, 88, 105),
		ColorShift_Top = Color3.fromRGB(255, 244, 224),
		EnvironmentDiffuseScale = 0.666,
		EnvironmentSpecularScale = 0.666,
		GlobalShadows = true,
		OutdoorAmbient = Color3.fromRGB(115, 125, 142),
		ShadowSoftness = 0.11,
		ClockTime = 9.3,
		GeographicLatitude = 92.048,
		ExposureCompensation = 0,
	})
	-- Newer properties; pcall'd inside set() in case your Studio version lacks them.
	pcall(function()
		(Lighting :: any).LightingStyle = (Enum :: any).LightingStyle.Realistic
	end)
	pcall(function()
		(Lighting :: any).PrioritizeLightingQuality = true
	end)

	set(getOrMake(Lighting, "Atmosphere", "Atmosphere"), {
		Density = 0.526,
		Offset = 0.25,
		Color = Color3.fromRGB(199, 212, 228),
		Decay = Color3.fromRGB(104, 124, 152),
		Glare = 0,
		Haze = 0,
	})

	set(getOrMake(workspace.Terrain, "Clouds", "Clouds"), {
		Cover = 0.711,
		Density = 0.137,
		Color = Color3.fromRGB(255, 255, 255),
		Enabled = true,
	})

	local sky = getOrMake(Lighting, "Sky", "Realistic Skybox")
	set(sky, {
		CelestialBodiesShown = true,
		MoonAngularSize = 5,
		StarCount = 1500,
		SunAngularSize = 1,
		SkyboxOrientation = Vector3.zero,
	})
	for prop, id in SKYBOX do
		if id ~= "" then
			set(sky, { [prop] = id })
		end
	end

	set(getOrMake(Lighting, "BloomEffect", "Bloom"), {
		Enabled = true,
		Intensity = 0.42,
		Size = 24,
		Threshold = 1.35,
	})

	set(getOrMake(Lighting, "ColorCorrectionEffect", "ColorCorrection"), {
		Enabled = true,
		Brightness = 0.02,
		Contrast = 0.14,
		Saturation = -0.06,
		TintColor = Color3.fromRGB(255, 250, 244),
	})

	set(getOrMake(Lighting, "SunRaysEffect", "SunRays"), {
		Enabled = true,
		Intensity = 0.08,
		Spread = 0.65,
	})
end

return LightingSetup
