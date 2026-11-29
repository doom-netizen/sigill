-- Photo: renders a rough, grainy, analog-looking "photo" of a legend.
-- A tiny 3D scene in a ViewportFrame, then film grain, scanlines, a color
-- tint, a light leak, a vignette and an orange date stamp on top. Every
-- photo is a bit different (seeded), and none of them are any good.

local Photo = {}

type Opts = { grain: number?, caption: string?, stamp: boolean? }

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function figure(parent: Instance, cf: CFrame, scale: number, colors: { Color3 }, transparency: number?)
	local head, torso, legs = colors[1], colors[2], colors[3]
	local function piece(size: Vector3, off: Vector3, c: Color3)
		part(parent, size * scale, cf * CFrame.new(off * scale), c, nil, transparency)
	end
	piece(Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), legs)
	piece(Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), legs)
	piece(Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), torso)
	piece(Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), torso)
	piece(Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), torso)
	piece(Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0), head)
end

local SNOW = Color3.fromRGB(225, 228, 232)
local ROCK = Color3.fromRGB(70, 70, 76)

-- each scene returns: sky color, fog amount (0-1), tint color
local SCENES: { [string]: (vp: ViewportFrame, rng: Random) -> (Color3, number, Color3) } = {}

local function landscape(vp: ViewportFrame, rng: Random, snow: Color3?)
	part(vp, Vector3.new(400, 1, 400), CFrame.new(0, -0.5, 0), snow or SNOW)
	for _ = 1, 4 do
		local x = rng:NextNumber(-120, 120)
		local h = rng:NextNumber(40, 90)
		local w = rng:NextNumber(50, 90)
		part(vp, Vector3.new(w, h, 20), CFrame.new(x, h / 2 - 5, -170) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), ROCK:Lerp(SNOW, 0.35))
	end
end

SCENES.Yeti = function(vp, rng)
	landscape(vp, rng)
	local x = rng:NextNumber(-8, 8)
	figure(vp, CFrame.new(x, 0, -45) * CFrame.Angles(0, rng:NextNumber(1, 2), 0), 2.2, { SNOW, SNOW, SNOW }, 0.25)
	return Color3.fromRGB(200, 205, 212), 0.55, Color3.fromRGB(180, 190, 210)
end

SCENES.TallMan = function(vp, rng)
	landscape(vp, rng)
	-- a ridge with a tiny, wrong-shaped figure on top
	part(vp, Vector3.new(160, 30, 30), CFrame.new(0, 10, -90) * CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05)), ROCK:Lerp(SNOW, 0.5))
	local x = rng:NextNumber(-25, 25)
	local black = Color3.fromRGB(8, 8, 10)
	local base = CFrame.new(x, 25, -82)
	part(vp, Vector3.new(0.6, 8, 0.6), base * CFrame.new(-0.4, 4, 0), black)
	part(vp, Vector3.new(0.6, 8, 0.6), base * CFrame.new(0.4, 4, 0), black)
	part(vp, Vector3.new(1.6, 5, 0.8), base * CFrame.new(0, 10.5, 0), black)
	part(vp, Vector3.new(0.4, 8, 0.4), base * CFrame.new(-1.1, 9.5, 0), black)
	part(vp, Vector3.new(0.4, 8, 0.4), base * CFrame.new(1.1, 9.5, 0), black)
	part(vp, Vector3.new(1, 1.5, 1), base * CFrame.new(0, 13.8, 0), black)
	return Color3.fromRGB(150, 155, 160), 0.6, Color3.fromRGB(150, 170, 150)
end

SCENES.PaleClimber = function(vp, rng)
	landscape(vp, rng)
	part(vp, Vector3.new(14, 0.5, 120), CFrame.new(0, 0, -60), Color3.fromRGB(200, 200, 205))
	local red = Color3.fromRGB(150, 30, 25)
	figure(vp, CFrame.new(rng:NextNumber(-3, 3), 0.2, -38) * CFrame.Angles(0, math.pi, 0), 1, { Color3.fromRGB(210, 210, 215), red, Color3.fromRGB(50, 45, 40) }, 0.1)
	return Color3.fromRGB(185, 190, 198), 0.45, Color3.fromRGB(210, 180, 150)
end

SCENES.Stag = function(vp, rng)
	landscape(vp, rng, Color3.fromRGB(110, 90, 85))
	local col = Color3.fromRGB(20, 18, 16)
	local cf = CFrame.new(rng:NextNumber(-6, 6), 0, -40) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0)
	part(vp, Vector3.new(2, 2.2, 5), cf * CFrame.new(0, 4.5, 0), col)
	for _, x in { -0.7, 0.7 } do
		for _, z in { -2, 2 } do
			part(vp, Vector3.new(0.4, 3.6, 0.4), cf * CFrame.new(x, 1.8, z), col)
		end
	end
	local head = cf * CFrame.new(0, 7.6, -3.2)
	part(vp, Vector3.new(0.9, 2.6, 0.9), cf * CFrame.new(0, 6.2, -2.4) * CFrame.Angles(math.rad(-25), 0, 0), col)
	part(vp, Vector3.new(1, 1, 1.8), head, col)
	for _, x in { -1, 1 } do
		part(vp, Vector3.new(0.2, 3, 0.2), head * CFrame.new(x * 0.5, 1.6, 0) * CFrame.Angles(0, 0, x * -0.5), col)
		part(vp, Vector3.new(0.18, 1.6, 0.18), head * CFrame.new(x * 1.3, 2.4, 0) * CFrame.Angles(0, 0, x * -1.2), col)
	end
	-- pink blossoms, out of focus in front
	for _ = 1, 6 do
		part(vp, Vector3.new(3, 3, 3), CFrame.new(rng:NextNumber(-14, 14), rng:NextNumber(6, 12), -14), Color3.fromRGB(255, 170, 200), Enum.PartType.Ball, 0.5)
	end
	return Color3.fromRGB(160, 150, 150), 0.6, Color3.fromRGB(200, 160, 160)
end

SCENES.Worm = function(vp, rng)
	part(vp, Vector3.new(200, 1, 200), CFrame.new(0, -0.5, 0), Color3.fromRGB(150, 200, 230), nil, 0.2)
	local dark = Color3.fromRGB(20, 20, 30)
	local a = rng:NextNumber(0, math.pi * 2)
	for i = 0, 12 do
		local t = i / 12
		local p = Vector3.new(math.sin(a + t * 3) * 14, -4 + math.sin(t * 6), (t - 0.5) * 40)
		part(vp, Vector3.new(4 - t * 2, 4 - t * 2, 4 - t * 2), CFrame.new(p), dark, Enum.PartType.Ball, 0.15)
	end
	part(vp, Vector3.new(200, 1, 200), CFrame.new(0, -12, 0), Color3.fromRGB(10, 20, 40))
	return Color3.fromRGB(120, 160, 190), 0.25, Color3.fromRGB(150, 190, 210)
end

SCENES.Knocker = function(vp, rng)
	-- the inside of a tent door at 3 a.m. Almost nothing. Almost.
	part(vp, Vector3.new(40, 40, 1), CFrame.new(0, 0, -20), Color3.fromRGB(12, 10, 8))
	part(vp, Vector3.new(1.6, 2.4, 0.3), CFrame.new(rng:NextNumber(-4, 4), rng:NextNumber(-2, 3), -18) * CFrame.Angles(0, 0, rng:NextNumber(-0.4, 0.4)), Color3.fromRGB(70, 66, 60), nil, 0.5)
	return Color3.fromRGB(5, 5, 5), 0.05, Color3.fromRGB(120, 100, 70)
end

SCENES.Watcher = function(vp, rng)
	part(vp, Vector3.new(80, 60, 1), CFrame.new(0, 0, -30), Color3.fromRGB(110, 170, 220))
	part(vp, Vector3.new(1, 18, 30), CFrame.new(0, 0, -29) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(230, 225, 200))
	part(vp, Vector3.new(0.6, 12, 12), CFrame.new(rng:NextNumber(-2, 2), 0, -28) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(200, 40, 30), Enum.PartType.Cylinder)
	part(vp, Vector3.new(2, 7, 1), CFrame.new(0, 0, -27), Color3.new(0, 0, 0))
	return Color3.fromRGB(110, 170, 220), 0.1, Color3.fromRGB(160, 200, 230)
end

local function stampFor(rng: Random): string
	return string.format("'%02d %2d %02d", rng:NextInteger(71, 99), rng:NextInteger(1, 12), rng:NextInteger(1, 28))
end

-- Fill `parent` with a polaroid. Returns the polaroid frame and a function
-- that re-rolls the grain (call it on a timer for a "live" analog shimmer).
function Photo.render(parent: GuiObject, legendId: string, seed: number, opts: Opts?): (Frame, () -> ())
	local o = opts or {}
	local rng = Random.new(seed)
	local polaroid = Instance.new("Frame")
	polaroid.Name = "Polaroid"
	polaroid.Size = UDim2.fromScale(1, 1)
	polaroid.BackgroundColor3 = Color3.fromRGB(238, 234, 222)
	polaroid.BorderSizePixel = 0
	polaroid.Rotation = rng:NextNumber(-3, 3)
	polaroid.Parent = parent

	local image = Instance.new("Frame")
	image.Name = "Image"
	image.Position = UDim2.fromScale(0.05, 0.05)
	image.Size = UDim2.fromScale(0.9, if o.caption then 0.72 else 0.82)
	image.BackgroundColor3 = Color3.new(0, 0, 0)
	image.BorderSizePixel = 0
	image.ClipsDescendants = true
	image.Parent = polaroid

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1.08, 1.08)
	vp.Position = UDim2.fromScale(-0.04 + rng:NextNumber(-0.02, 0.02), -0.04 + rng:NextNumber(-0.02, 0.02))
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(150, 150, 150)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-0.3, -1, -0.4)
	vp.Parent = image
	local cam = Instance.new("Camera")
	cam.FieldOfView = rng:NextNumber(40, 55)
	cam.CFrame = CFrame.new(rng:NextNumber(-2, 2), rng:NextNumber(4, 7), 0)
		* CFrame.Angles(math.rad(rng:NextNumber(-6, 1)), math.rad(rng:NextNumber(-6, 6)), math.rad(rng:NextNumber(-7, 7)))
	cam.Parent = vp
	vp.CurrentCamera = cam
	local scene = SCENES[legendId] or SCENES.TallMan
	local sky, fog, tint = scene(vp, rng)
	vp.BackgroundColor3 = sky
	if legendId == "Worm" then
		cam.CFrame = CFrame.new(0, 34, 6) * CFrame.Angles(math.rad(-80), 0, rng:NextNumber(-0.2, 0.2))
	elseif legendId == "Knocker" or legendId == "Watcher" then
		cam.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-10, 10)))
	end

	local function overlay(color: Color3, transparency: number, z: number): Frame
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = transparency
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = image
		return f
	end
	overlay(Color3.fromRGB(240, 240, 240), 1 - fog * rng:NextNumber(0.7, 1), 2) -- fog / overexposure
	overlay(tint, 0.72, 3) -- color cast

	-- light leak in a corner
	local leak = overlay(Color3.fromRGB(255, 120, 40), 0, 4)
	local g = Instance.new("UIGradient")
	g.Rotation = rng:NextNumber(0, 360)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.35, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = leak

	-- vignette
	for _, spec in {
		{ UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0.7), -90 },
		{ UDim2.fromScale(0.3, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.3, 1), UDim2.fromScale(0.7, 0), 180 },
	} do
		local f = Instance.new("Frame")
		f.Size = spec[1]
		f.Position = spec[2]
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.ZIndex = 5
		f.Parent = image
		local vg = Instance.new("UIGradient")
		vg.Rotation = spec[3]
		vg.Transparency = NumberSequence.new(0.35, 1)
		vg.Parent = f
	end

	-- scanlines
	for i = 0, 24 do
		local line = overlay(Color3.new(0, 0, 0), 0.85, 6)
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.fromScale(0, i / 25)
	end

	-- film grain
	local n = o.grain or 14
	local rows = math.floor(n * 0.75)
	local cells: { Frame } = {}
	for y = 0, rows - 1 do
		for x = 0, n - 1 do
			local c = overlay(Color3.new(1, 1, 1), 1, 7)
			c.Size = UDim2.fromScale(1 / n, 1 / rows)
			c.Position = UDim2.fromScale(x / n, y / rows)
			table.insert(cells, c)
		end
	end
	local grainRng = Random.new(seed + 1)
	local function regrain()
		for _, c in cells do
			local v = grainRng:NextNumber()
			c.BackgroundColor3 = Color3.new(v, v, v)
			c.BackgroundTransparency = grainRng:NextNumber(0.78, 0.97)
		end
	end
	regrain()

	if o.stamp ~= false then
		local stamp = Instance.new("TextLabel")
		stamp.BackgroundTransparency = 1
		stamp.AnchorPoint = Vector2.new(1, 1)
		stamp.Position = UDim2.fromScale(0.97, 0.97)
		stamp.Size = UDim2.fromScale(0.45, 0.12)
		stamp.Font = Enum.Font.Code
		stamp.TextScaled = true
		stamp.TextColor3 = Color3.fromRGB(255, 150, 40)
		stamp.TextTransparency = 0.15
		stamp.TextXAlignment = Enum.TextXAlignment.Right
		stamp.Text = stampFor(rng)
		stamp.ZIndex = 8
		stamp.Parent = image
	end

	if o.caption then
		local cap = Instance.new("TextLabel")
		cap.BackgroundTransparency = 1
		cap.Position = UDim2.fromScale(0.06, 0.79)
		cap.Size = UDim2.fromScale(0.88, 0.18)
		cap.Font = Enum.Font.PermanentMarker
		cap.TextScaled = true
		cap.TextWrapped = true
		cap.TextColor3 = Color3.fromRGB(40, 40, 60)
		cap.Text = o.caption :: string
		cap.Parent = polaroid
	end

	return polaroid, regrain
end

return Photo
