--!strict
--[[
	Builds the "Level B3" underground parking garage procedurally at server start:
	concrete slab, columns with hazard paint, T-beams, ducts & sprinkler pipes, parking
	stalls, parked cars, fluorescent tube fixtures (some flickering), a sodium-lit exit ramp,
	burning oil drums and the big white chalk circle under a hanging work lamp.

	MODEL / PLUGIN SUPPORT
	Built pieces are plain parts so the game works out of the box, but you can drop real
	models (from the Toolbox, or ones you build with plugins such as Archimedes, Building
	Tools, Model Reflect, etc.) into ServerStorage > MapOverrides and they will be used:
		MapOverrides/Cars/<any models>  -> used instead of the generated cars (random pick)
		MapOverrides/Props/<any models> -> each must contain an attribute PlaceAt (Vector3)
		MapOverrides/Garage (Model)      -> replaces the whole generated garage (the chalk
		                                    circle + lights are still generated on top)
]]

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local MapBuilder = {}

local rng = Random.new(3303)

local FLOOR_X = 112
local FLOOR_Z = 82
local CEILING = 15

local map: Model
local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = map
	return f
end

type PartProps = { [string]: any }
local function part(parent: Instance, props: PartProps): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Concrete
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local CONCRETE = Color3.fromRGB(118, 117, 112)
local CONCRETE_DARK = Color3.fromRGB(78, 78, 76)
local CONCRETE_FLOOR = Color3.fromRGB(92, 92, 90)
local PAINT_WHITE = Color3.fromRGB(226, 224, 214)
local PAINT_YELLOW = Color3.fromRGB(232, 182, 36)
local HAZARD_BLACK = Color3.fromRGB(28, 28, 28)

---------------------------------------------------------------------------
local function surfaceText(p: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font, ppu: number?, glow: boolean?)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppu or 40
	sg.LightInfluence = if glow then 0 else 1
	sg.Brightness = if glow then 2.5 else 1
	sg.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	t.Font = font
	t.Parent = sg
	return t
end

---------------------------------------------------------------------------
-- Shell: floor, ceiling, walls
---------------------------------------------------------------------------
local function buildShell(parent: Instance)
	part(parent, {
		Name = "Floor",
		Size = Vector3.new(FLOOR_X * 2, 2, FLOOR_Z * 2),
		Position = Vector3.new(0, -1, 0),
		Color = CONCRETE_FLOOR,
		Material = Enum.Material.Concrete,
	})
	part(parent, {
		Name = "Ceiling",
		Size = Vector3.new(FLOOR_X * 2, 2, FLOOR_Z * 2),
		Position = Vector3.new(0, CEILING + 1, 0),
		Color = CONCRETE_DARK,
	})
	-- walls (leave a gap on +X for the ramp)
	part(parent, { Name = "WallN", Size = Vector3.new(FLOOR_X * 2, CEILING, 2), Position = Vector3.new(0, CEILING / 2, -FLOOR_Z - 1), Color = CONCRETE })
	part(parent, { Name = "WallS", Size = Vector3.new(FLOOR_X * 2, CEILING, 2), Position = Vector3.new(0, CEILING / 2, FLOOR_Z + 1), Color = CONCRETE })
	part(parent, { Name = "WallW", Size = Vector3.new(2, CEILING, FLOOR_Z * 2), Position = Vector3.new(-FLOOR_X - 1, CEILING / 2, 0), Color = CONCRETE })
	part(parent, { Name = "WallE1", Size = Vector3.new(2, CEILING, FLOOR_Z * 2 - 31), Position = Vector3.new(FLOOR_X + 1, CEILING / 2, -15.5), Color = CONCRETE })
	part(parent, { Name = "WallE2", Size = Vector3.new(2, CEILING, 3), Position = Vector3.new(FLOOR_X + 1, CEILING / 2, FLOOR_Z - 1.5), Color = CONCRETE })

	-- painted wall bands (lower grey, yellow stripe) like a real garage
	for _, w in { { Vector3.new(0, 1.6, -FLOOR_Z + 0.05), Vector3.new(FLOOR_X * 2, 3.2, 0.1) }, { Vector3.new(0, 1.6, FLOOR_Z - 0.05), Vector3.new(FLOOR_X * 2, 3.2, 0.1) } } do
		part(parent, { Name = "WallBand", Size = w[2], Position = w[1], Color = Color3.fromRGB(62, 66, 72), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		part(parent, { Name = "WallStripe", Size = Vector3.new(w[2].X, 0.5, 0.12), Position = w[1] + Vector3.new(0, 1.85, 0), Color = PAINT_YELLOW, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end
	for _, x in { -FLOOR_X + 0.05 } do
		part(parent, { Name = "WallBand", Size = Vector3.new(0.1, 3.2, FLOOR_Z * 2), Position = Vector3.new(x, 1.6, 0), Color = Color3.fromRGB(62, 66, 72), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		part(parent, { Name = "WallStripe", Size = Vector3.new(0.12, 0.5, FLOOR_Z * 2), Position = Vector3.new(x, 3.45, 0), Color = PAINT_YELLOW, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end

	-- big level signage on walls
	local sign = part(parent, { Name = "LevelSign", Size = Vector3.new(26, 7, 0.2), Position = Vector3.new(0, 8.5, -FLOOR_Z + 0.15), Color = CONCRETE, CanCollide = false, Transparency = 1 })
	surfaceText(sign, Enum.NormalId.Back, "B3", PAINT_YELLOW, Enum.Font.Oswald, 30)
	local sign2 = part(parent, { Name = "LevelSign", Size = Vector3.new(26, 7, 0.2), Position = Vector3.new(0, 8.5, FLOOR_Z - 0.15), Color = CONCRETE, CanCollide = false, Transparency = 1 })
	surfaceText(sign2, Enum.NormalId.Front, "B3", PAINT_YELLOW, Enum.Font.Oswald, 30)
	local sign3 = part(parent, { Name = "LevelSign", Size = Vector3.new(0.2, 4, 30), Position = Vector3.new(-FLOOR_X + 0.15, 9, 0), Color = CONCRETE, CanCollide = false, Transparency = 1 })
	surfaceText(sign3, Enum.NormalId.Right, "LEVEL B3  -  NO EXIT", PAINT_WHITE, Enum.Font.Oswald, 30)
end

---------------------------------------------------------------------------
-- Ramp + closed shutter on the east side, lit by sodium lamps
---------------------------------------------------------------------------
local function buildRamp(parent: Instance)
	local z = FLOOR_Z - 17
	local ramp = part(parent, {
		ClassName = "WedgePart",
		Name = "Ramp",
		Size = Vector3.new(26, CEILING - 1, 40),
		CFrame = CFrame.new(FLOOR_X + 21, (CEILING - 1) / 2, z) * CFrame.Angles(0, math.pi / 2, 0),
		Color = CONCRETE_FLOOR,
	})
	ramp.Name = "Ramp"
	part(parent, { Name = "RampCeil", Size = Vector3.new(44, 2, 30), Position = Vector3.new(FLOOR_X + 22, CEILING + 1, z), Color = CONCRETE_DARK })
	part(parent, { Name = "RampWallA", Size = Vector3.new(44, CEILING, 2), Position = Vector3.new(FLOOR_X + 22, CEILING / 2, z - 14), Color = CONCRETE })
	part(parent, { Name = "RampWallB", Size = Vector3.new(44, CEILING, 2), Position = Vector3.new(FLOOR_X + 22, CEILING / 2, z + 14), Color = CONCRETE })
	local shutter = part(parent, { Name = "Shutter", Size = Vector3.new(1, 10, 26), Position = Vector3.new(FLOOR_X + 12, 5, z), Color = Color3.fromRGB(120, 124, 128), Material = Enum.Material.CorrodedMetal })
	surfaceText(shutter, Enum.NormalId.Left, "CLOSED", Color3.fromRGB(200, 40, 40), Enum.Font.Oswald, 20)
	for i = -2, 2 do
		local lamp = part(parent, { Name = "SodiumLamp", Size = Vector3.new(1.4, 0.4, 1.4), Position = Vector3.new(FLOOR_X + 5, CEILING - 0.3, z + i * 5), Color = Color3.fromRGB(255, 170, 80), Material = Enum.Material.Neon, CanCollide = false })
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 160, 70)
		l.Brightness = 1.4
		l.Range = 16
		l.Shadows = false
		l.Parent = lamp
	end
	-- green EXIT sign
	local exitSign = part(parent, { Name = "ExitSign", Size = Vector3.new(0.4, 1.2, 4), Position = Vector3.new(FLOOR_X - 0.2, 11, z), Color = Color3.fromRGB(20, 120, 50), Material = Enum.Material.Neon, CanCollide = false })
	surfaceText(exitSign, Enum.NormalId.Left, "EXIT  >", Color3.fromRGB(230, 255, 230), Enum.Font.GothamBlack, 30, true)
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Left
	glow.Color = Color3.fromRGB(60, 255, 110)
	glow.Brightness = 1.2
	glow.Range = 10
	glow.Parent = exitSign
end

---------------------------------------------------------------------------
-- Structure: columns + beams + services
---------------------------------------------------------------------------
local COLUMN_X = { -84, -56, -28, 0, 28, 56, 84 }
local COLUMN_Z = { -50, -25, 0, 25, 50 }

local function buildColumn(parent: Instance, pos: Vector3, label: string)
	local col = part(parent, { Name = "Column", Size = Vector3.new(2.6, CEILING, 2.6), Position = pos + Vector3.new(0, CEILING / 2, 0), Color = CONCRETE })
	-- hazard stripes at the base
	for i = 0, 5 do
		part(parent, {
			Name = "Hazard",
			Size = Vector3.new(2.72, 0.42, 2.72),
			Position = pos + Vector3.new(0, 0.21 + i * 0.42, 0),
			Color = if i % 2 == 0 then PAINT_YELLOW else HAZARD_BLACK,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
	-- painted bay label on every face
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local t = surfaceText(col, face, label, PAINT_WHITE, Enum.Font.Oswald, 25)
		t.Size = UDim2.fromScale(1, 0.12)
		t.Position = UDim2.fromScale(0, 0.32)
		t.TextColor3 = PAINT_WHITE
		local band = Instance.new("Frame")
		band.BackgroundColor3 = Color3.fromRGB(30, 90, 160)
		band.BorderSizePixel = 0
		band.Size = UDim2.fromScale(1, 0.14)
		band.Position = UDim2.fromScale(0, 0.31)
		band.ZIndex = 0
		band.Parent = t.Parent
	end
	return col
end

local function buildStructure(parent: Instance)
	local letters = { "A", "B", "C", "D", "E", "F", "G" }
	for xi, x in COLUMN_X do
		for zi, z in COLUMN_Z do
			if Vector2.new(x, z).Magnitude > 34 then
				buildColumn(parent, Vector3.new(x, 0, z), letters[xi] .. zi)
			end
		end
		-- deep beam running the length of the garage on each column line
		part(parent, { Name = "Beam", Size = Vector3.new(2.2, 1.8, FLOOR_Z * 2), Position = Vector3.new(x, CEILING - 0.9, 0), Color = CONCRETE_DARK })
	end
	-- cross beams
	for _, z in COLUMN_Z do
		part(parent, { Name = "CrossBeam", Size = Vector3.new(FLOOR_X * 2, 1.0, 1.6), Position = Vector3.new(0, CEILING - 0.5, z), Color = CONCRETE_DARK })
	end
	-- sprinkler main + drops
	for _, z in { -38, 12, 38 } do
		local pipe = part(parent, { ClassName = "Part", Name = "SprinklerPipe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(FLOOR_X * 2, 0.5, 0.5), Position = Vector3.new(0, CEILING - 2.3, z), Color = Color3.fromRGB(150, 30, 28), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		pipe.CastShadow = true
		for x = -100, 100, 14 do
			part(parent, { Name = "SprinklerHead", Size = Vector3.new(0.3, 0.6, 0.3), Position = Vector3.new(x, CEILING - 2.7, z), Color = Color3.fromRGB(200, 200, 190), Material = Enum.Material.Metal, CanCollide = false })
		end
	end
	-- ventilation ducts
	for _, z in { -64, 64 } do
		part(parent, { Name = "Duct", Size = Vector3.new(FLOOR_X * 2 - 6, 2.2, 3.4), Position = Vector3.new(0, CEILING - 2.6, z), Color = Color3.fromRGB(150, 152, 154), Material = Enum.Material.DiamondPlate, CanCollide = false })
		for x = -98, 98, 24 do
			part(parent, { Name = "DuctBand", Size = Vector3.new(0.3, 2.35, 3.55), Position = Vector3.new(x, CEILING - 2.6, z), Color = Color3.fromRGB(110, 112, 114), Material = Enum.Material.Metal, CanCollide = false })
		end
	end
	-- electrical conduits along walls
	for _, z in { -FLOOR_Z + 0.4, FLOOR_Z - 0.4 } do
		part(parent, { Name = "Conduit", Shape = Enum.PartType.Cylinder, Size = Vector3.new(FLOOR_X * 2, 0.25, 0.25), Position = Vector3.new(0, CEILING - 3.2, z), Color = Color3.fromRGB(160, 160, 160), Material = Enum.Material.Metal, CanCollide = false })
	end
end

---------------------------------------------------------------------------
-- Lighting fixtures
---------------------------------------------------------------------------
local function fluorescent(parent: Instance, pos: Vector3, shadows: boolean, flicker: boolean, dead: boolean?)
	local housing = part(parent, { Name = "TubeHousing", Size = Vector3.new(1.2, 0.35, 5), Position = pos, Color = Color3.fromRGB(205, 205, 200), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	local tube = part(parent, {
		Name = "Tube",
		Size = Vector3.new(0.45, 0.2, 4.6),
		Position = pos - Vector3.new(0, 0.24, 0),
		Color = if dead then Color3.fromRGB(110, 110, 110) else Color3.fromRGB(235, 245, 255),
		Material = if dead then Enum.Material.Glass else Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	if dead then
		return
	end
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 120
	light.Range = 20
	light.Brightness = 1.6
	light.Color = Color3.fromRGB(222, 234, 255)
	light.Shadows = shadows
	light.Parent = tube
	if flicker then
		CollectionService:AddTag(tube, "FlickerLight")
	end
	-- chains
	for _, dz in { -2, 2 } do
		part(parent, { Name = "Chain", Size = Vector3.new(0.08, CEILING - pos.Y, 0.08), Position = Vector3.new(pos.X, (CEILING + pos.Y) / 2, pos.Z + dz), Color = Color3.fromRGB(60, 60, 60), Material = Enum.Material.Metal, CanCollide = false, CastShadow = false })
	end
end

local function buildLights(parent: Instance)
	for _, x in { -98, -70, -42, -14, 14, 42, 70, 98 } do
		for _, z in { -62, -37, -12, 12, 37, 62 } do
			local d = Vector2.new(x, z).Magnitude
			if d > 22 then
				local roll = rng:NextNumber()
				fluorescent(parent, Vector3.new(x, CEILING - 1.6, z), d < 50, roll < 0.12, roll > 0.95)
			end
		end
	end

	-- Hanging caged work lamp right over the circle - the "key light" of the fight
	local cord = part(parent, { Name = "LampCord", Size = Vector3.new(0.1, 5, 0.1), Position = Vector3.new(0, CEILING - 2.5, 0), Color = Color3.fromRGB(20, 20, 20), Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false })
	local shade = part(parent, { Name = "LampShade", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.6, 2.6), Position = Vector3.new(0, CEILING - 5.4, 0), Color = Color3.fromRGB(50, 52, 50), Material = Enum.Material.Metal, CanCollide = false })
	local bulb = part(parent, { Name = "LampBulb", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), Position = Vector3.new(0, CEILING - 6.5, 0), Color = Color3.fromRGB(255, 226, 180), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 95
	spot.Range = 40
	spot.Brightness = 7
	spot.Color = Color3.fromRGB(255, 222, 180)
	spot.Shadows = true
	spot.Parent = bulb
	local fill = Instance.new("PointLight")
	fill.Range = 12
	fill.Brightness = 0.6
	fill.Color = Color3.fromRGB(255, 210, 160)
	fill.Shadows = false
	fill.Parent = bulb
	CollectionService:AddTag(bulb, "SwingLamp")
	bulb:SetAttribute("Base", bulb.Position)
	shade:SetAttribute("Base", shade.Position)
	cord:SetAttribute("Base", cord.Position)
	CollectionService:AddTag(shade, "SwingLamp")
	CollectionService:AddTag(cord, "SwingLamp")
	-- four portable floodlights on tripods aimed at the circle (rim light)
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local pos = Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30)
		local look = CFrame.lookAt(pos + Vector3.new(0, 6, 0), Vector3.new(0, 1.5, 0))
		for leg = 0, 2 do
			local la = math.rad(leg * 120)
			local foot = pos + Vector3.new(math.cos(la) * 1.4, 0, math.sin(la) * 1.4)
			local top = pos + Vector3.new(0, 5.6, 0)
			part(parent, { Name = "TripodLeg", Size = Vector3.new(0.15, (top - foot).Magnitude, 0.15), CFrame = CFrame.lookAt((foot + top) / 2, top) * CFrame.Angles(math.pi / 2, 0, 0), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.Metal, CanCollide = false })
		end
		local head = part(parent, { Name = "Flood", Size = Vector3.new(1.8, 1.4, 0.8), CFrame = look, Color = Color3.fromRGB(240, 190, 30), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		local lens = part(parent, { Name = "FloodLens", Size = Vector3.new(1.5, 1.1, 0.1), CFrame = look * CFrame.new(0, 0, -0.45), Color = Color3.fromRGB(255, 250, 235), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		local sl = Instance.new("SpotLight")
		sl.Face = Enum.NormalId.Front
		sl.Angle = 45
		sl.Range = 40
		sl.Brightness = 1.6
		sl.Color = Color3.fromRGB(255, 244, 228)
		sl.Shadows = i % 2 == 0 -- two shadow casters keep it cheap
		sl.Parent = lens
		head.Name = "Flood"
	end
end

---------------------------------------------------------------------------
-- Parking stalls, cars and props
---------------------------------------------------------------------------
local CAR_COLORS = {
	Color3.fromRGB(20, 20, 22), Color3.fromRGB(180, 180, 185), Color3.fromRGB(120, 18, 22),
	Color3.fromRGB(28, 44, 80), Color3.fromRGB(230, 230, 228), Color3.fromRGB(70, 74, 70),
	Color3.fromRGB(150, 120, 80), Color3.fromRGB(40, 70, 50), Color3.fromRGB(200, 120, 20),
}

local function buildCar(parent: Instance, cf: CFrame)
	local overrides = ServerStorage:FindFirstChild("MapOverrides")
	local cars = overrides and overrides:FindFirstChild("Cars")
	if cars and #cars:GetChildren() > 0 then
		local list = cars:GetChildren()
		local m = list[rng:NextInteger(1, #list)]:Clone() :: Model
		m:PivotTo(cf)
		m.Parent = parent
		return
	end
	local model = Instance.new("Model")
	model.Name = "Car"
	local paint = CAR_COLORS[rng:NextInteger(1, #CAR_COLORS)]
	local style = rng:NextInteger(1, 3) -- 1 sedan, 2 hatch, 3 van
	local length = if style == 3 then 14 else 12.5
	local roofH = if style == 3 then 3.4 else 1.7
	local cabinLen = if style == 1 then 6 elseif style == 2 then 7.5 else 10.5
	local cabinOff = if style == 1 then -0.4 elseif style == 2 then -1.6 else -1.2

	local body = part(model, { Name = "Body", Size = Vector3.new(6.2, 1.9, length), CFrame = cf * CFrame.new(0, 2.0, 0), Color = paint, Material = Enum.Material.SmoothPlastic, Reflectance = 0.12 })
	part(model, { Name = "Cabin", Size = Vector3.new(5.6, roofH, cabinLen), CFrame = cf * CFrame.new(0, 2.95 + roofH / 2, cabinOff), Color = paint, Material = Enum.Material.SmoothPlastic, Reflectance = 0.12 })
	-- glass
	part(model, { Name = "Glass", Size = Vector3.new(5.7, roofH * 0.7, cabinLen - 1.2), CFrame = cf * CFrame.new(0, 2.95 + roofH * 0.45, cabinOff), Color = Color3.fromRGB(20, 26, 30), Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.3, CanCollide = false })
	part(model, { Name = "Windshield", Size = Vector3.new(5.3, roofH * 0.75, 0.15), CFrame = cf * CFrame.new(0, 2.95 + roofH * 0.42, cabinOff - cabinLen / 2 - 0.02), Color = Color3.fromRGB(20, 26, 30), Material = Enum.Material.Glass, Transparency = 0.2, Reflectance = 0.35, CanCollide = false })
	-- bumpers, lights
	part(model, { Name = "BumperF", Size = Vector3.new(6.3, 0.6, 0.4), CFrame = cf * CFrame.new(0, 1.3, -length / 2 - 0.1), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.SmoothPlastic })
	part(model, { Name = "BumperR", Size = Vector3.new(6.3, 0.6, 0.4), CFrame = cf * CFrame.new(0, 1.3, length / 2 + 0.1), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.SmoothPlastic })
	for _, sx in { -2.3, 2.3 } do
		part(model, { Name = "Headlight", Size = Vector3.new(1.3, 0.45, 0.1), CFrame = cf * CFrame.new(sx, 2.3, -length / 2 - 0.02), Color = Color3.fromRGB(235, 235, 220), Material = Enum.Material.Glass, CanCollide = false })
		part(model, { Name = "Taillight", Size = Vector3.new(1.3, 0.45, 0.1), CFrame = cf * CFrame.new(sx, 2.3, length / 2 + 0.02), Color = Color3.fromRGB(140, 10, 10), Material = Enum.Material.Neon, Transparency = 0.55, CanCollide = false, CastShadow = false })
	end
	for _, w in { { -3.0, -length / 2 + 2.4 }, { 3.0, -length / 2 + 2.4 }, { -3.0, length / 2 - 2.4 }, { 3.0, length / 2 - 2.4 } } do
		part(model, { Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 2.3, 2.3), CFrame = cf * CFrame.new(w[1], 1.15, w[2]), Color = Color3.fromRGB(18, 18, 18), Material = Enum.Material.SmoothPlastic })
		part(model, { Name = "Rim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.95, 1.2, 1.2), CFrame = cf * CFrame.new(w[1], 1.15, w[2]), Color = Color3.fromRGB(150, 150, 155), Material = Enum.Material.Metal, CanCollide = false })
	end
	model.PrimaryPart = body
	model.Parent = parent
end

local function stallLines(parent: Instance, origin: Vector3, count: number, along: Vector3, facing: Vector3)
	-- origin is the first divider line's mid point; along = direction stalls repeat; facing = depth dir
	local depth = 18
	for i = 0, count do
		local p = origin + along * (i * 10)
		part(parent, {
			Name = "StallLine",
			Size = Vector3.new(0.35, 0.04, depth),
			CFrame = CFrame.lookAt(p + Vector3.new(0, 0.02, 0), p + Vector3.new(0, 0.02, 0) + facing),
			Color = PAINT_WHITE,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.12,
			CanCollide = false,
			CastShadow = false,
		})
	end
end

local function buildParking(parent: Instance, cars: Instance)
	-- rows along the north and south walls (cars nose-in to the wall)
	for _, side in { -1, 1 } do
		local wallZ = side * FLOOR_Z
		local rowZ = wallZ - side * 9
		stallLines(parent, Vector3.new(-100, 0, rowZ), 20, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1))
		for i = 0, 19 do
			local x = -95 + i * 10
			if rng:NextNumber() < 0.72 then
				local cf = CFrame.lookAt(Vector3.new(x, 0, rowZ + rng:NextNumber(-0.6, 0.6)), Vector3.new(x, 0, wallZ)) * CFrame.Angles(0, math.rad(rng:NextNumber(-3, 3)), 0)
				buildCar(cars, cf)
			else
				-- empty stall: oil stain + wheel stop
				local stain = part(parent, { Name = "OilStain", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.03, rng:NextNumber(2.5, 4.5), rng:NextNumber(2.5, 4.5)), CFrame = CFrame.new(x + rng:NextNumber(-1, 1), 0.015, rowZ + rng:NextNumber(-2, 2)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(22, 20, 18), Material = Enum.Material.SmoothPlastic, Transparency = 0.45, Reflectance = 0.15, CanCollide = false, CastShadow = false })
				stain.Name = "OilStain"
			end
			part(parent, { Name = "WheelStop", Size = Vector3.new(6, 0.5, 0.8), Position = Vector3.new(x, 0.25, wallZ - side * 2.2), Color = Color3.fromRGB(170, 168, 160) })
		end
	end
	-- rows along the west wall
	stallLines(parent, Vector3.new(-FLOOR_X + 9, 0, -55), 11, Vector3.new(0, 0, 1), Vector3.new(1, 0, 0))
	for i = 0, 10 do
		local z = -50 + i * 10
		if rng:NextNumber() < 0.65 then
			buildCar(cars, CFrame.lookAt(Vector3.new(-FLOOR_X + 9, 0, z), Vector3.new(-FLOOR_X, 0, z)))
		end
	end
	-- a loose ring of parked/abandoned cars framing the fight area like a crowd barrier
	for i = 0, 9 do
		local a = math.rad(i * 36 + 18)
		if i ~= 2 and i ~= 7 then -- gaps for people to walk in
			local pos = Vector3.new(math.cos(a) * 41, 0, math.sin(a) * 41)
			buildCar(cars, CFrame.lookAt(pos, Vector3.zero) * CFrame.Angles(0, math.pi / 2 + math.rad(rng:NextNumber(-12, 12)), 0))
		end
	end
	-- lane arrows painted on the driving aisle
	for _, x in { -80, -50, 50, 80 } do
		for _, z in { -38, 38 } do
			local arrow = part(parent, { Name = "LaneArrow", Size = Vector3.new(4, 0.03, 8), Position = Vector3.new(x, 0.015, z), Transparency = 1, CanCollide = false })
			local t = surfaceText(arrow, Enum.NormalId.Top, if z < 0 then "<" else ">", PAINT_WHITE, Enum.Font.GothamBlack, 20)
			t.TextTransparency = 0.25
			t.Rotation = 90
		end
	end
end


-- A car parked in the gap of the car ring with its headlights ON, aimed at the chalk
-- circle so the fight area is properly lit (and throws long dramatic shadows).
local function buildHeadlightCar(parent: Instance, angleDeg: number, radius: number, beamAngle: number?)
	local a = math.rad(angleDeg)
	local pos = Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
	local cf = CFrame.lookAt(pos, Vector3.zero)
	local model = Instance.new("Model")
	model.Name = "HeadlightCar"
	local paint = Color3.fromRGB(26, 28, 32)
	local length = 12.5
	part(model, { Name = "Body", Size = Vector3.new(6.2, 1.9, length), CFrame = cf * CFrame.new(0, 2.0, 0), Color = paint, Material = Enum.Material.SmoothPlastic, Reflectance = 0.15 })
	part(model, { Name = "Cabin", Size = Vector3.new(5.6, 1.7, 6), CFrame = cf * CFrame.new(0, 3.8, 0.4), Color = paint, Material = Enum.Material.SmoothPlastic, Reflectance = 0.15 })
	part(model, { Name = "Glass", Size = Vector3.new(5.7, 1.2, 4.8), CFrame = cf * CFrame.new(0, 3.75, 0.4), Color = Color3.fromRGB(20, 26, 30), Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.3, CanCollide = false })
	part(model, { Name = "BumperF", Size = Vector3.new(6.3, 0.6, 0.4), CFrame = cf * CFrame.new(0, 1.3, -length / 2 - 0.1), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.SmoothPlastic })
	for _, w in { { -3.0, -length / 2 + 2.4 }, { 3.0, -length / 2 + 2.4 }, { -3.0, length / 2 - 2.4 }, { 3.0, length / 2 - 2.4 } } do
		part(model, { Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 2.3, 2.3), CFrame = cf * CFrame.new(w[1], 1.15, w[2]), Color = Color3.fromRGB(18, 18, 18), Material = Enum.Material.SmoothPlastic })
	end
	for _, sx in { -2.3, 2.3 } do
		local lamp = part(model, {
			Name = "HeadlightOn",
			Size = Vector3.new(1.3, 0.5, 0.15),
			-- aimed slightly down so the beams pool on the floor of the circle
			CFrame = cf * CFrame.new(sx, 2.3, -length / 2 - 0.05) * CFrame.Angles(math.rad(-7), 0, 0),
			Color = Color3.fromRGB(255, 248, 225),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
		})
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Front
		beam.Angle = beamAngle or 50
		beam.Range = 60
		beam.Brightness = 7
		beam.Color = Color3.fromRGB(255, 244, 220)
		beam.Shadows = true
		beam.Parent = lamp
		local glow = Instance.new("PointLight")
		glow.Range = 6
		glow.Brightness = 1.5
		glow.Color = Color3.fromRGB(255, 240, 210)
		glow.Parent = lamp
	end
	for _, sx in { -2.3, 2.3 } do
		part(model, { Name = "Taillight", Size = Vector3.new(1.3, 0.45, 0.1), CFrame = cf * CFrame.new(sx, 2.3, length / 2 + 0.02), Color = Color3.fromRGB(200, 10, 10), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	end
	model.Parent = parent
end

local function buildProps(parent: Instance)
	-- burning oil drums near the crowd
	for i, a in { 200, 340 } do
		local r = math.rad(a)
		local pos = Vector3.new(math.cos(r) * 31, 0, math.sin(r) * 31)
		part(parent, { Name = "Drum", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.6, 2.4, 2.4), CFrame = CFrame.new(pos + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = if i == 1 then Color3.fromRGB(40, 70, 120) else Color3.fromRGB(120, 40, 30), Material = Enum.Material.CorrodedMetal })
		local ember = part(parent, { Name = "Embers", Size = Vector3.new(1.8, 0.2, 1.8), Position = pos + Vector3.new(0, 3.5, 0), Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		local fire = Instance.new("Fire")
		fire.Heat = 9
		fire.Size = 5
		fire.Color = Color3.fromRGB(255, 140, 50)
		fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
		fire.Parent = ember
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 130, 50)
		light.Brightness = 2.2
		light.Range = 20
		light.Shadows = true
		light.Parent = ember
		CollectionService:AddTag(light, "FireLight")
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(40, 40, 40)
		smoke.Opacity = 0.06
		smoke.RiseVelocity = 2
		smoke.Size = 2
		smoke.Parent = ember
	end
	-- traffic cones and a pallet of crates
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(46, 70)
		local pos = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r * 0.75)
		part(parent, { Name = "ConeBase", Size = Vector3.new(1.4, 0.2, 1.4), Position = pos + Vector3.new(0, 0.1, 0), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.SmoothPlastic })
		-- stacked tapering cylinders read as a traffic cone without needing a mesh asset
		for k = 0, 3 do
			local d = 1.0 - k * 0.2
			part(parent, { Name = "Cone", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, d, d), CFrame = CFrame.new(pos + Vector3.new(0, 0.42 + k * 0.42, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = if k == 2 then PAINT_WHITE else Color3.fromRGB(255, 110, 20), Material = Enum.Material.SmoothPlastic })
		end
	end
	for i = 0, 2 do
		part(parent, { Name = "Crate", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(-60 + i * 3.2, 1.5, -30) * CFrame.Angles(0, math.rad(rng:NextNumber(-8, 8)), 0), Color = Color3.fromRGB(140, 105, 60), Material = Enum.Material.WoodPlanks })
	end
	part(parent, { Name = "Crate", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(-58.4, 4.5, -30) * CFrame.Angles(0, math.rad(14), 0), Color = Color3.fromRGB(140, 105, 60), Material = Enum.Material.WoodPlanks })
	-- puddles that catch the light (glass reflections under Future lighting)
	for _ = 1, 9 do
		local pos = Vector3.new(rng:NextNumber(-95, 95), 0.012, rng:NextNumber(-60, 60))
		if pos.Magnitude > 26 then
			local p = part(parent, { Name = "Puddle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.02, rng:NextNumber(3, 7), rng:NextNumber(3, 9)), CFrame = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 3), math.pi / 2), Color = Color3.fromRGB(40, 44, 48), Material = Enum.Material.Glass, Transparency = 0.35, Reflectance = 0.45, CanCollide = false, CastShadow = false })
			p.Name = "Puddle"
		end
	end
	-- prop overrides
	local overrides = ServerStorage:FindFirstChild("MapOverrides")
	local props = overrides and overrides:FindFirstChild("Props")
	if props then
		for _, m in props:GetChildren() do
			local at = m:GetAttribute("PlaceAt")
			if typeof(at) == "Vector3" and m:IsA("PVInstance") then
				local c = m:Clone()
				c:PivotTo(CFrame.new(at))
				c.Parent = parent
			end
		end
	end
end

---------------------------------------------------------------------------
-- The chalk circle
---------------------------------------------------------------------------
local function buildChalkCircle(parent: Instance)
	local circle = Instance.new("Model")
	circle.Name = "ChalkCircle"
	local R = Config.RING_RADIUS + Config.CHALK_WIDTH / 2
	local segments = 160
	local chalk = Color3.fromRGB(240, 240, 234)
	for i = 0, segments - 1 do
		local a0 = (i / segments) * math.pi * 2
		local a1 = ((i + 1) / segments) * math.pi * 2
		local r = R + rng:NextNumber(-0.12, 0.12)
		local p0 = Vector3.new(math.cos(a0) * r, 0.03, math.sin(a0) * r)
		local p1 = Vector3.new(math.cos(a1) * r, 0.03, math.sin(a1) * r)
		local mid = (p0 + p1) / 2
		local len = (p1 - p0).Magnitude + 0.25
		local w = Config.CHALK_WIDTH * rng:NextNumber(0.75, 1.05)
		part(circle, {
			Name = "Chalk",
			Size = Vector3.new(w, 0.04, len),
			CFrame = CFrame.lookAt(mid, mid + (p1 - p0)),
			Color = chalk,
			Material = Enum.Material.Sand, -- grainy, matte = chalk
			Transparency = rng:NextNumber(0.02, 0.22),
			CanCollide = false,
			CastShadow = false,
		})
		-- dusty overspray
		if rng:NextNumber() < 0.35 then
			part(circle, {
				Name = "ChalkDust",
				Size = Vector3.new(w * rng:NextNumber(1.4, 2.6), 0.02, len * rng:NextNumber(0.6, 1.6)),
				CFrame = CFrame.lookAt(mid + Vector3.new(0, -0.01, 0), mid + (p1 - p0)) * CFrame.new(rng:NextNumber(-0.4, 0.4), 0, 0),
				Color = chalk,
				Material = Enum.Material.Sand,
				Transparency = rng:NextNumber(0.72, 0.88),
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	-- scuffed starting marks for both fighters
	for _, sx in { -1, 1 } do
		local base = Vector3.new(sx * Config.FIGHTER_START_OFFSET, 0.03, 0)
		for k = 0, 1 do
			part(circle, { Name = "StartMark", Size = Vector3.new(0.35, 0.04, 2.6), CFrame = CFrame.new(base + Vector3.new(0, 0, (k - 0.5) * 1.6)) * CFrame.Angles(0, math.rad(rng:NextNumber(-6, 6)), 0), Color = chalk, Material = Enum.Material.Sand, Transparency = 0.15, CanCollide = false, CastShadow = false })
		end
	end
	-- chalk writing on the floor just outside the circle
	local writing = part(circle, { Name = "ChalkWriting", Size = Vector3.new(14, 0.04, 4), CFrame = CFrame.new(0, 0.03, R + 4.5), Transparency = 1, CanCollide = false })
	local t = surfaceText(writing, Enum.NormalId.Top, "STAY INSIDE", chalk, Enum.Font.PermanentMarker, 30)
	t.TextTransparency = 0.15
	t.Rotation = 180
	local writing2 = part(circle, { Name = "ChalkWriting", Size = Vector3.new(10, 0.04, 4), CFrame = CFrame.new(0, 0.03, -R - 4.5), Transparency = 1, CanCollide = false })
	local t2 = surfaceText(writing2, Enum.NormalId.Top, "7 SECONDS", chalk, Enum.Font.PermanentMarker, 30)
	t2.TextTransparency = 0.2
	-- invisible sensor used by RingService for line touches (non-colliding, query only)
	local sensor = part(circle, { Name = "RingCenter", Size = Vector3.new(1, 1, 1), Position = Vector3.new(0, 0.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	sensor.Name = "RingCenter"
	circle.Parent = parent
end


---------------------------------------------------------------------------
-- DogFight cage: chain-link fence standing where the chalk line is
---------------------------------------------------------------------------
local function buildFence(): Model
	local cage = Instance.new("Model")
	cage.Name = "DogFightCage"
	local R = Config.RING_RADIUS + Config.FENCE_RADIUS_PAD
	local H = Config.FENCE_HEIGHT
	local POSTS = 20
	local STEEL = Color3.fromRGB(118, 122, 126)
	local WIRE = Color3.fromRGB(150, 154, 158)
	local function cyl(a: Vector3, b: Vector3, d: number, color: Color3, name: string, mat: Enum.Material?)
		local len = (b - a).Magnitude
		-- cylinders run along X, so aim X from a to b
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
		return part(cage, { Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, d, d), CFrame = cf, Color = color, Material = mat or Enum.Material.Metal, CanCollide = false, CanQuery = false })
	end
	local corners = {}
	for i = 0, POSTS - 1 do
		local a = (i / POSTS) * math.pi * 2
		corners[i] = Vector3.new(math.cos(a) * R, 0, math.sin(a) * R)
	end
	for i = 0, POSTS - 1 do
		local p0 = corners[i]
		local p1 = corners[(i + 1) % POSTS]
		-- post with a cap, slightly cranked inward at the top for the barbed wire arm
		cyl(p0, p0 + Vector3.new(0, H, 0), 0.38, STEEL, "Post")
		local inward = -Vector3.new(p0.X, 0, p0.Z).Unit
		cyl(p0 + Vector3.new(0, H, 0), p0 + Vector3.new(0, H + 1.1, 0) + inward * 0.9, 0.16, STEEL, "BarbArm")
		part(cage, { Name = "PostCap", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), Position = p0 + Vector3.new(0, H, 0), Color = STEEL, Material = Enum.Material.Metal, CanCollide = false, CanQuery = false })
		-- rails
		for _, y in { 0.3, H * 0.5, H - 0.1 } do
			cyl(p0 + Vector3.new(0, y, 0), p1 + Vector3.new(0, y, 0), 0.18, STEEL, "Rail")
		end
		-- barbed wire strands along the top arms
		local inward1 = -Vector3.new(p1.X, 0, p1.Z).Unit
		for k = 1, 3 do
			local f = k / 3
			cyl(p0 + Vector3.new(0, H + 1.1 * f, 0) + inward * 0.9 * f, p1 + Vector3.new(0, H + 1.1 * f, 0) + inward1 * 0.9 * f, 0.05, Color3.fromRGB(90, 92, 95), "Barbed")
		end
		-- chain link: two families of diagonal wires clipped to the panel rectangle
		local along = p1 - p0
		local W = along.Magnitude
		local u = along.Unit
		local spacing = 0.85
		for _, slope in { 1, -1 } do
			local c = -H
			while c < W do
				-- line: x = c + slope*y  (slope 1) or x = c + (H - y) (slope -1), clipped to 0..W, 0..H
				local y0, y1 = 0, H
				local function xAt(y: number): number
					return if slope == 1 then c + y else c + (H - y)
				end
				-- clip y so x stays in [0, W]
				local ya, yb = y0, y1
				if slope == 1 then
					ya = math.max(y0, -c)
					yb = math.min(y1, W - c)
				else
					ya = math.max(y0, H - (W - c))
					yb = math.min(y1, H + c)
				end
				if yb - ya > 0.2 then
					local a3 = p0 + u * xAt(ya) + Vector3.new(0, ya, 0)
					local b3 = p0 + u * xAt(yb) + Vector3.new(0, yb, 0)
					local w = cyl(a3, b3, 0.045, WIRE, "ChainLink", Enum.Material.Metal)
					w.CastShadow = true -- diamond shadows across the floor under the lamp
				end
				c += spacing
			end
		end
		-- invisible solid wall for this panel (non-queryable so blood rays/camera ignore it)
		part(cage, { Name = "CageWall", Size = Vector3.new(W + 0.2, H + 1.5, 0.6), CFrame = CFrame.lookAt((p0 + p1) / 2 + Vector3.new(0, (H + 1.5) / 2, 0), (p0 + p1) / 2 + Vector3.new(0, (H + 1.5) / 2, 0) + u:Cross(Vector3.yAxis)) , Transparency = 1, CanCollide = true, CanQuery = false, CastShadow = false })
	end
	-- dark scuffed mat of grime where the chalk used to be
	part(cage, { Name = "Grime", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.02, R * 2 - 1, R * 2 - 1), CFrame = CFrame.new(0, 0.012, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(40, 38, 36), Material = Enum.Material.Concrete, Transparency = 0.55, CanCollide = false, CanQuery = false, CastShadow = false })
	return cage
end

local stash: Folder? = nil
-- Swap the arena between the chalk circle (fightclub / spartan) and the cage (dogfight)
function MapBuilder.setArena(mode: string)
	if not map or not stash then
		return
	end
	local circle = map:FindFirstChild("ChalkCircle") or stash:FindFirstChild("ChalkCircle")
	local cage = map:FindFirstChild("DogFightCage") or stash:FindFirstChild("DogFightCage")
	if mode == "dogfight" then
		if circle then
			circle.Parent = stash
		end
		if cage then
			cage.Parent = map
		end
	else
		if cage then
			cage.Parent = stash
		end
		if circle then
			circle.Parent = map
		end
	end
	workspace:SetAttribute("Arena", if mode == "dogfight" then "cage" else "circle")
end
---------------------------------------------------------------------------
function MapBuilder.build(): Model
	map = Instance.new("Model")
	map.Name = "GarageB3"

	local overrides = ServerStorage:FindFirstChild("MapOverrides")
	local customGarage = overrides and overrides:FindFirstChild("Garage")
	if customGarage then
		local g = customGarage:Clone()
		g.Parent = map
	else
		local shell = folder("Shell")
		buildShell(shell)
		buildRamp(shell)
		buildStructure(folder("Structure"))
		buildParking(folder("Markings"), folder("Cars"))
		buildProps(folder("Props"))
		buildHeadlightCar(map, 90, 34) -- parked in the gap of the car ring, nose to the circle
	end
	buildLights(folder("Lights"))
	buildChalkCircle(map)
	local st = Instance.new("Folder")
	st.Name = "ArenaStash"
	st.Parent = ServerStorage
	stash = st
	buildFence().Parent = st

	map.Parent = workspace
	return map
end

-- Spectator / lobby spawn points around the fight area
function MapBuilder.lobbySpawn(): CFrame
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(28, 34)
	local pos = Vector3.new(math.cos(a) * r, 3.2, math.sin(a) * r)
	return CFrame.lookAt(pos, Vector3.new(0, 3.2, 0))
end

function MapBuilder.fighterSpawn(index: number): CFrame
	local sx = if index == 1 then -1 else 1
	local pos = Config.ARENA_CENTER + Vector3.new(sx * Config.FIGHTER_START_OFFSET, 3.2, 0)
	return CFrame.lookAt(pos, Config.ARENA_CENTER + Vector3.new(0, 3.2, 0))
end

return MapBuilder
