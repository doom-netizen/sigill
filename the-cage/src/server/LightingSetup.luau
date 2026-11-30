--!strict
--[[
	Cinematic lighting for an enclosed concrete space.
	- Future lighting: real-time shadows from every fluorescent, flood and fire light.
	- No sun (it's underground) - ambient is kept very low so the practical lights do the work.
	- Atmosphere gives dusty, hazy air so light pools read in depth.
	- Bloom makes neon tubes / bulbs / fire bleed like a camera lens.
	- ColorCorrection grades it: slightly desaturated, high contrast, warm highlights.
	The client adds per-moment grading on top (hit flashes, low-HP desaturation, menu DOF).
]]

local Lighting = game:GetService("Lighting")

local LightingSetup = {}

local function ensure<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return (existing :: any) :: T
	end
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return (inst :: any) :: T
end

function LightingSetup.apply()
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(14, 15, 18)
	Lighting.OutdoorAmbient = Color3.fromRGB(18, 19, 22)
	Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.ExposureCompensation = 0.35
	Lighting.ShadowSoftness = 0.18
	Lighting.FogEnd = 100000

	for _, c in Lighting:GetChildren() do
		if c:IsA("Sky") then
			c:Destroy()
		end
	end
	local sky = Instance.new("Sky")
	sky.Name = "Void"
	sky.CelestialBodiesShown = false
	sky.StarCount = 0
	sky.Parent = Lighting

	local atmos = ensure("Atmosphere", "Atmosphere") :: Atmosphere
	atmos.Density = 0.32
	atmos.Offset = 0.05
	atmos.Color = Color3.fromRGB(150, 150, 155)
	atmos.Decay = Color3.fromRGB(70, 72, 80)
	atmos.Glare = 0
	atmos.Haze = 1.4

	local bloom = ensure("BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = 1.15
	bloom.Size = 36
	bloom.Threshold = 1.35

	local cc = ensure("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	cc.Brightness = 0.02
	cc.Contrast = 0.2
	cc.Saturation = -0.18
	cc.TintColor = Color3.fromRGB(255, 246, 236)

	-- second grading layer the client animates (hits, low HP, KO) - neutral by default
	local fx = ensure("ColorCorrectionEffect", "CombatGrade") :: ColorCorrectionEffect
	fx.Brightness = 0
	fx.Contrast = 0
	fx.Saturation = 0
	fx.TintColor = Color3.new(1, 1, 1)

	local dof = ensure("DepthOfFieldEffect", "DOF") :: DepthOfFieldEffect
	dof.FarIntensity = 0.12
	dof.NearIntensity = 0
	dof.FocusDistance = 26
	dof.InFocusRadius = 36

	local rays = ensure("SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Intensity = 0.0 -- no sun underground; kept for completeness
	rays.Spread = 0.6

	local blur = ensure("BlurEffect", "MenuBlur") :: BlurEffect
	blur.Size = 0
end

return LightingSetup
