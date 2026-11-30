-- Build: tiny helpers for making retro studded parts, signs, figures and prompts.

local CollectionService = game:GetService("CollectionService")

local Build = {}

Build.Colors = {
	Snow = Color3.fromRGB(242, 245, 250),
	SnowShade = Color3.fromRGB(222, 230, 240),
	Rock = Color3.fromRGB(99, 95, 98),
	RockDark = Color3.fromRGB(70, 68, 74),
	RockLight = Color3.fromRGB(128, 124, 126),
	Yellow = Color3.fromRGB(196, 170, 104),
	Ice = Color3.fromRGB(150, 205, 240),
	IceDeep = Color3.fromRGB(90, 160, 215),
	Wood = Color3.fromRGB(124, 92, 70),
	WoodDark = Color3.fromRGB(86, 64, 50),
	Pine = Color3.fromRGB(40, 110, 60),
	Orange = Color3.fromRGB(255, 140, 0),
	Red = Color3.fromRGB(196, 40, 28),
	Gold = Color3.fromRGB(255, 200, 40),
	Black = Color3.fromRGB(27, 42, 53),
	White = Color3.fromRGB(255, 255, 255),
	Green = Color3.fromRGB(75, 151, 75),
	Alien = Color3.fromRGB(110, 230, 90),
	Abyss = Color3.fromRGB(16, 30, 60),
	Metal = Color3.fromRGB(160, 165, 175),
	Skin = Color3.fromRGB(245, 205, 48), -- classic noob yellow
	Blue = Color3.fromRGB(13, 105, 172),
	Navy = Color3.fromRGB(40, 60, 110),
}

export type PartOpts = {
	class: string?,
	shape: Enum.PartType?,
	material: Enum.Material?,
	transparency: number?,
	reflectance: number?,
	collide: boolean?,
	touch: boolean?,
	shadow: boolean?,
	name: string?,
	studSides: boolean?,
	smooth: boolean?,
	neon: boolean?,
	tag: string?,
}

local STUD = Enum.SurfaceType.Studs
local INLET = Enum.SurfaceType.Inlet
local SMOOTH = Enum.SurfaceType.Smooth

function Build.part(parent: Instance?, size: Vector3, cf: CFrame, color: Color3, opts: PartOpts?): BasePart
	local o: PartOpts = opts or {}
	local p = Instance.new(o.class or "Part") :: BasePart
	if o.shape and p:IsA("Part") then
		(p :: Part).Shape = o.shape
	end
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = if o.neon then Enum.Material.Neon else (o.material or Enum.Material.Plastic)
	if o.smooth then
		p.TopSurface = SMOOTH
		p.BottomSurface = SMOOTH
	else
		p.TopSurface = STUD
		p.BottomSurface = INLET
		if o.studSides then
			p.LeftSurface = STUD
			p.RightSurface = STUD
			p.FrontSurface = STUD
			p.BackSurface = STUD
		end
	end
	p.Transparency = o.transparency or 0
	p.Reflectance = o.reflectance or 0
	if o.collide == false then
		p.CanCollide = false
		p.CanTouch = o.touch == true
		p.CanQuery = o.touch == true
	end
	if o.shadow == false then
		p.CastShadow = false
	end
	p.Name = o.name or "Part"
	if o.tag then
		CollectionService:AddTag(p, o.tag)
	end
	p.Parent = parent
	return p
end

-- A box defined by its bottom-center position (handy for things sitting on the ground).
function Build.onGround(parent: Instance?, size: Vector3, bottom: Vector3, color: Color3, opts: PartOpts?, yaw: number?): BasePart
	local cf = CFrame.new(bottom + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, yaw or 0, 0)
	return Build.part(parent, size, cf, color, opts)
end

function Build.model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Build.folder(parent: Instance?, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Text on a face of a part.
function Build.label(part: BasePart, text: string, face: Enum.NormalId?, opts: { color: Color3?, bg: Color3?, font: Enum.Font?, name: string? }?): TextLabel
	local o = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.Parent = part
	local t = Instance.new("TextLabel")
	t.Name = o.name or "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = if o.bg then 0 else 1
	if o.bg then
		t.BackgroundColor3 = o.bg
	end
	t.TextColor3 = o.color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.6
	t.Font = o.font or Enum.Font.Arcade
	t.TextScaled = true
	t.TextWrapped = true
	t.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.06, 0)
	pad.PaddingBottom = UDim.new(0.06, 0)
	pad.Parent = t
	t.Parent = gui
	return t
end

-- A wooden signpost. `facing` is the direction the readable side faces
-- (i.e. towards where the reader stands).
function Build.sign(parent: Instance?, base: Vector3, facing: Vector3, text: string, width: number?, height: number?, color: Color3?): Model
	local w = width or 8
	local h = height or 4
	local m = Build.model(parent, "Sign")
	local flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	flat = flat.Unit
	Build.onGround(m, Vector3.new(0.6, 4, 0.6), base, Build.Colors.WoodDark, { name = "Post" })
	local center = base + Vector3.new(0, 4 + h / 2, 0)
	local board = Build.part(m, Vector3.new(w, h, 0.4), CFrame.lookAt(center, center + flat), color or Build.Colors.Wood, { name = "Board" })
	Build.label(board, text, Enum.NormalId.Front)
	return m
end

export type FigureSpec = {
	head: Color3?,
	torso: Color3?,
	arms: Color3?,
	legs: Color3?,
	scale: number?,
	face: boolean?,
	material: Enum.Material?,
}

-- A classic blocky figure standing with its feet at `feet`, facing `facing`.
function Build.figure(parent: Instance?, name: string, feet: Vector3, facing: Vector3, spec: FigureSpec?): (Model, { [string]: BasePart })
	local s = spec or {}
	local k = s.scale or 1
	local flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local cf = CFrame.lookAt(feet, feet + flat.Unit)
	local m = Build.model(parent, name)
	local parts: { [string]: BasePart } = {}
	local mat = s.material
	local function piece(n: string, size: Vector3, offset: Vector3, color: Color3)
		parts[n] = Build.part(m, size * k, cf * CFrame.new(offset * k), color, { name = n, material = mat })
	end
	local skin = s.head or Build.Colors.Skin
	piece("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), s.legs or Build.Colors.Green)
	piece("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), s.legs or Build.Colors.Green)
	piece("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), s.torso or Build.Colors.Blue)
	piece("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), s.arms or skin)
	piece("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), s.arms or skin)
	piece("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0), skin)
	if s.face ~= false then
		local d = Instance.new("Decal")
		d.Texture = "rbxasset://textures/face.png"
		d.Face = Enum.NormalId.Front
		d.Parent = parts.Head
	end
	m.PrimaryPart = parts.Torso
	return m, parts
end

function Build.prompt(part: Instance, action: string, object: string, distance: number?, hold: number?): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.MaxActivationDistance = distance or 10
	pp.HoldDuration = hold or 0
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.Parent = part
	return pp
end

function Build.light(part: BasePart, color: Color3, range: number, brightness: number?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness or 1.5
	l.Shadows = false
	l.Parent = part
	return l
end

-- Classic pine tree: trunk plus stacked studded green blocks with snow caps.
function Build.pine(parent: Instance?, base: Vector3, size: number, rng: Random)
	local m = Build.model(parent, "Pine")
	Build.onGround(m, Vector3.new(1.4 * size, 3 * size, 1.4 * size), base, Build.Colors.WoodDark)
	local y = 3 * size
	local w = 7 * size
	for _ = 1, 3 do
		local yaw = rng:NextNumber(0, math.pi / 2)
		Build.onGround(m, Vector3.new(w, 2.4 * size, w), base + Vector3.new(0, y, 0), Build.Colors.Pine, nil, yaw)
		Build.onGround(m, Vector3.new(w * 0.9, 0.4, w * 0.9), base + Vector3.new(0, y + 2.4 * size, 0), Build.Colors.Snow, nil, yaw)
		y += 2.6 * size
		w *= 0.68
	end
	return m
end

-- A two-wedge A-frame tent. `cf` is the bottom-center, facing the door.
function Build.tent(parent: Instance?, cf: CFrame, color: Color3, scale: number?): Model
	local s = scale or 1
	local m = Build.model(parent, "Tent")
	local fabric = Enum.Material.Fabric
	local trim = color:Lerp(Color3.new(0, 0, 0), 0.35)
	local metal = Color3.fromRGB(200, 205, 214)
	local function deco(name: string, size: Vector3, offset: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?)
		return Build.part(m, size * s, cf * offset, col, { name = name, smooth = true, collide = false, material = mat or Enum.Material.SmoothPlastic, shape = shape })
	end
	local function o(x: number, y: number, z: number): CFrame
		return CFrame.new(x * s, y * s, z * s)
	end
	-- groundsheet
	deco("Groundsheet", Vector3.new(6.8, 0.1, 6.8), o(0, 0.05, 0), Color3.fromRGB(60, 70, 60), fabric)
	-- the two fabric walls
	Build.part(m, Vector3.new(6, 4, 3) * s, cf * o(-1.5, 2, 0) * CFrame.Angles(0, math.rad(90), 0), color, { class = "WedgePart", name = "TentLeft", smooth = true, material = fabric })
	Build.part(m, Vector3.new(6, 4, 3) * s, cf * o(1.5, 2, 0) * CFrame.Angles(0, math.rad(-90), 0), color, { class = "WedgePart", name = "TentRight", smooth = true, material = fabric })
	-- darker trim along the bottom edges
	for _, x in { -2.95, 2.95 } do
		deco("Trim", Vector3.new(0.12, 0.35, 6.05), o(x, 0.2, 0), trim, fabric)
	end
	-- poles: ridge pole + an A at each end
	deco("RidgePole", Vector3.new(6.8, 0.14, 0.14), o(0, 4.02, 0) * CFrame.Angles(0, math.rad(90), 0), metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	for _, z in { -3.08, 3.08 } do
		for _, side in { -1, 1 } do
			local pole = cf * o(side * 1.5, 2, z) * CFrame.Angles(0, 0, side * math.atan2(3, 4))
			Build.part(m, Vector3.new(0.12, 5, 0.12) * s, pole, metal, { name = "Pole", smooth = true, collide = false, material = Enum.Material.Metal })
		end
	end
	-- door with a zip and a rolled-up flap
	deco("Door", Vector3.new(1.6, 2.6, 0.08), o(0, 1.3, -3.05), Color3.fromRGB(25, 25, 30), fabric)
	deco("Zip", Vector3.new(0.06, 2.6, 0.1), o(0, 1.3, -3.08), Color3.fromRGB(230, 230, 235))
	deco("Flap", Vector3.new(1.7, 0.35, 0.35), o(0, 2.75, -3.12), trim, fabric, Enum.PartType.Cylinder)
	-- guy lines and stakes
	for _, z in { -1, 1 } do
		local top = Vector3.new(0, 4, z * 3.1) * s
		local stake = Vector3.new(0, 0.1, z * 5.4) * s
		local mid = (top + stake) / 2
		local len = (top - stake).Magnitude
		Build.part(m, Vector3.new(0.05, 0.05, len), cf * CFrame.lookAt(mid, top), Color3.fromRGB(240, 220, 120), { name = "GuyLine", smooth = true, collide = false })
		deco("Stake", Vector3.new(0.14, 0.5, 0.14), o(0, 0.25, z * 5.4), Color3.fromRGB(80, 80, 90), Enum.Material.Metal)
	end
	return m
end

return Build
