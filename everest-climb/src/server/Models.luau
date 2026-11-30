-- Models: detailed, multi-part models for the gear.
--
-- Every builder works in a local space where +Z is UP the tool, +X points
-- FORWARD (away from the climber) and +Y is to the climber's right. The part
-- named "Handle" sits exactly where the hand holds it. That matches the grip
-- settings used by Tools (GripUp = Z, GripForward = -X), so the same builder
-- makes both the held tool and the display copies on racks.

local Build = require(script.Parent.Build)

local C = Build.Colors
local Models = {}

local METAL = Enum.Material.Metal
local WOOD = Enum.Material.Wood
local FABRIC = Enum.Material.Fabric
local PLASTIC = Enum.Material.SmoothPlastic

local STEEL = Color3.fromRGB(196, 202, 212)
local STEEL_DARK = Color3.fromRGB(120, 126, 138)
local ALU = Color3.fromRGB(214, 218, 224)
local RUBBER = Color3.fromRGB(32, 32, 38)
local ACCENT = Color3.fromRGB(255, 120, 20)

-- axis helpers for cylinders (a Cylinder's axis is its local X)
local ALONG_Z = CFrame.Angles(0, math.rad(90), 0)
local ALONG_Y = CFrame.Angles(0, 0, math.rad(90))

export type Add = (name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, extra: Build.PartOpts?) -> BasePart

-- Make an "add a part" function that places parts relative to `origin`.
function Models.maker(parent: Instance, origin: CFrame): (Add, { BasePart })
	local parts: { BasePart } = {}
	local function add(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, extra: Build.PartOpts?): BasePart
		local o: Build.PartOpts = {}
		for k, v in (extra or {}) :: any do
			(o :: any)[k] = v
		end
		o.name = name
		o.smooth = true
		o.material = material or PLASTIC
		local p = Build.part(parent, size, origin * at, color, o)
		table.insert(parts, p)
		return p
	end
	return add, parts
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

---------------------------------------------------------------------------
-- ICE PICK: rubber grip, oval steel shaft, spike, head with a toothed pick
-- pointing forward and an adze behind, and a wrist leash.
---------------------------------------------------------------------------
function Models.icePick(add: Add, golden: boolean?)
	local metal = if golden then C.Gold else STEEL
	local dark = if golden then Color3.fromRGB(200, 150, 20) else STEEL_DARK
	local accent = if golden then Color3.fromRGB(255, 240, 170) else ACCENT
	add("Handle", Vector3.new(0.34, 0.4, 1.3), at(0, 0, 0), RUBBER, FABRIC)
	for _, z in { -0.42, 0, 0.42 } do
		add("GripRidge", Vector3.new(0.38, 0.44, 0.08), at(0, 0, z), Color3.fromRGB(60, 60, 68), PLASTIC)
	end
	add("Ferrule", Vector3.new(0.32, 0.42, 0.14), at(0, 0, 0.72), accent, PLASTIC)
	add("Ferrule", Vector3.new(0.32, 0.42, 0.14), at(0, 0, -0.72), accent, PLASTIC)
	add("ShaftUpper", Vector3.new(0.24, 0.34, 1.9), at(0, 0, 1.7), metal, METAL, { reflectance = 0.15 })
	add("ShaftLower", Vector3.new(0.24, 0.34, 0.5), at(0, 0, -1.0), metal, METAL, { reflectance = 0.15 })
	add("Spike", Vector3.new(0.16, 0.22, 0.35), at(0, 0, -1.42), dark, METAL)
	add("SpikeTip", Vector3.new(0.08, 0.12, 0.2), at(0, 0, -1.68), dark, METAL)
	-- head
	local head = add("HeadBlock", Vector3.new(0.42, 0.42, 0.72), at(0, 0, 2.95), metal, METAL, { reflectance = 0.2 })
	add("HeadCap", Vector3.new(0.46, 0.46, 0.1), at(0, 0, 3.33), accent, PLASTIC)
	add("HeadRivet", Vector3.new(0.12, 0.5, 0.12), at(0, 0, 2.95), dark, METAL, { shape = Enum.PartType.Ball })
	-- the pick: a long blade pointing forward, drooping, with teeth underneath
	add("Pick", Vector3.new(1.0, 0.12, 0.3), at(0.68, 0, 2.9) * CFrame.Angles(0, math.rad(12), 0), metal, METAL, { reflectance = 0.2 })
	add("PickTip", Vector3.new(0.55, 0.1, 0.17), at(1.38, 0, 2.66) * CFrame.Angles(0, math.rad(28), 0), dark, METAL)
	for i, x in { 0.55, 0.8, 1.05 } do
		add("Tooth", Vector3.new(0.09, 0.12, 0.1), at(x, 0, 2.74 - i * 0.04) * CFrame.Angles(0, math.rad(45), 0), dark, METAL)
	end
	-- the adze: a flat blade behind
	add("Adze", Vector3.new(0.72, 0.4, 0.07), at(-0.55, 0, 3.0) * CFrame.Angles(0, math.rad(-12), 0), metal, METAL, { reflectance = 0.2 })
	add("AdzeEdge", Vector3.new(0.08, 0.5, 0.1), at(-0.92, 0, 2.92), dark, METAL)
	-- wrist leash
	add("Leash", Vector3.new(0.05, 0.05, 2.0), at(-0.2, 0.18, 1.6) * CFrame.Angles(math.rad(6), 0, 0), Color3.fromRGB(40, 90, 200), FABRIC)
	add("LeashLoop", Vector3.new(0.06, 0.5, 0.6), at(-0.24, 0.24, 0.45), Color3.fromRGB(40, 90, 200), FABRIC)
	if golden then
		local s = Instance.new("Sparkles")
		s.SparkleColor = Color3.fromRGB(255, 230, 120)
		s.Parent = head
	end
end

---------------------------------------------------------------------------
-- LADDER (folded, carried): aluminium rails with joints, rungs, rubber feet
---------------------------------------------------------------------------
function Models.ladderFolded(add: Add)
	-- the grip is an invisible block inside the middle rung (handles must not be rotated)
	add("Handle", Vector3.new(0.2, 0.6, 0.2), at(0.25, 0, 0), ALU, METAL, { transparency = 1 })
	for _, y in { -0.72, 0.72 } do
		add("Rail", Vector3.new(0.14, 0.26, 4.4), at(0.25, y, 0), ALU, METAL, { reflectance = 0.15 })
		add("Hinge", Vector3.new(0.24, 0.34, 0.3), at(0.25, y, 0.55), ACCENT, PLASTIC)
		add("Hinge", Vector3.new(0.24, 0.34, 0.3), at(0.25, y, -0.95), ACCENT, PLASTIC)
		add("Foot", Vector3.new(0.2, 0.34, 0.22), at(0.25, y, -2.28), RUBBER, PLASTIC)
		add("Cap", Vector3.new(0.18, 0.3, 0.16), at(0.25, y, 2.27), RUBBER, PLASTIC)
	end
	for _, z in { -1.65, -0.85, 0, 0.85, 1.65 } do
		add("Rung", Vector3.new(1.3, 0.14, 0.14), at(0.25, 0, z) * ALONG_Y, ALU, METAL, { shape = Enum.PartType.Cylinder })
	end
	add("Label", Vector3.new(0.05, 0.9, 0.3), at(0.33, 0, 1.25), Color3.fromRGB(255, 210, 40), PLASTIC)
end

---------------------------------------------------------------------------
-- TENT (packed): a stuff sack with compression straps and poles poking out
---------------------------------------------------------------------------
function Models.tentPack(add: Add)
	local bag = Color3.fromRGB(230, 110, 30)
	add("Handle", Vector3.new(0.2, 0.7, 0.2), at(0, 0, 0), RUBBER, FABRIC)
	add("Bag", Vector3.new(2.3, 1.1, 1.1), at(0.1, 0, -0.78) * ALONG_Y, bag, FABRIC, { shape = Enum.PartType.Cylinder })
	for _, y in { -1.16, 1.16 } do
		add("BagEnd", Vector3.new(0.08, 1.12, 1.12), at(0.1, y, -0.78) * ALONG_Y, Color3.fromRGB(150, 60, 15), FABRIC, { shape = Enum.PartType.Cylinder })
	end
	for _, y in { -0.6, 0.6 } do
		add("Strap", Vector3.new(0.14, 1.16, 1.16), at(0.1, y, -0.78) * ALONG_Y, RUBBER, FABRIC, { shape = Enum.PartType.Cylinder })
		add("Buckle", Vector3.new(0.1, 0.2, 0.16), at(0.68, y, -0.78), STEEL_DARK, METAL)
	end
	for _, z in { -0.55, -1.0 } do
		add("Pole", Vector3.new(0.08, 0.8, 0.08), at(0.25, 1.52, z), ALU, METAL)
	end
	add("Carry", Vector3.new(0.08, 0.08, 0.5), at(0, -0.3, -0.22), RUBBER, FABRIC)
	add("Carry", Vector3.new(0.08, 0.08, 0.5), at(0, 0.3, -0.22), RUBBER, FABRIC)
end

---------------------------------------------------------------------------
-- THERMOS: steel-and-red bottle with a cup lid and a label
---------------------------------------------------------------------------
function Models.thermos(add: Add)
	local red = Color3.fromRGB(190, 30, 35)
	add("Handle", Vector3.new(0.5, 0.5, 1.2), at(0, 0, 0), red, METAL, { transparency = 1 })
	add("Body", Vector3.new(1.4, 0.62, 0.62), at(0, 0, 0) * ALONG_Z, red, METAL, { shape = Enum.PartType.Cylinder, reflectance = 0.1 })
	add("Base", Vector3.new(0.14, 0.64, 0.64), at(0, 0, -0.74) * ALONG_Z, STEEL, METAL, { shape = Enum.PartType.Cylinder })
	add("Neck", Vector3.new(0.18, 0.56, 0.56), at(0, 0, 0.78) * ALONG_Z, STEEL, METAL, { shape = Enum.PartType.Cylinder })
	add("Cap", Vector3.new(0.36, 0.66, 0.66), at(0, 0, 1.02) * ALONG_Z, STEEL, METAL, { shape = Enum.PartType.Cylinder, reflectance = 0.25 })
	add("CupLip", Vector3.new(0.06, 0.68, 0.68), at(0, 0, 1.2) * ALONG_Z, RUBBER, PLASTIC, { shape = Enum.PartType.Cylinder })
	for _, z in { -0.45, 0.45 } do
		add("Band", Vector3.new(0.06, 0.64, 0.64), at(0, 0, z) * ALONG_Z, STEEL, METAL, { shape = Enum.PartType.Cylinder })
	end
	-- front face points forward (+X), text reads upward (+Z)
	local labelCf = at(0.31, 0, 0) * CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(0, 0, 1))
	local label = add("Label", Vector3.new(0.42, 0.55, 0.04), labelCf, Color3.fromRGB(250, 240, 220), PLASTIC)
	Build.label(label, "COCOA", Enum.NormalId.Front, { color = red })
end

---------------------------------------------------------------------------
-- CHECKPOINT FLAG (carried): pole, gold finial and a little banner
---------------------------------------------------------------------------
function Models.flag(add: Add)
	add("Handle", Vector3.new(0.22, 0.22, 0.9), at(0, 0, 0), RUBBER, FABRIC)
	add("Pole", Vector3.new(0.12, 0.12, 4.6), at(0, 0, 1.4), ALU, METAL, { reflectance = 0.2 })
	add("Spike", Vector3.new(0.1, 0.1, 0.5), at(0, 0, -0.7), STEEL_DARK, METAL)
	add("Finial", Vector3.new(0.34, 0.34, 0.34), at(0, 0, 3.8), C.Gold, METAL, { shape = Enum.PartType.Ball, reflectance = 0.3 })
	add("Banner", Vector3.new(1.8, 0.05, 1.1), at(-0.95, 0, 3.05), C.Gold, FABRIC)
	add("BannerStripe", Vector3.new(1.8, 0.06, 0.22), at(-0.95, 0, 2.62), ACCENT, FABRIC)
	add("Grommet", Vector3.new(0.14, 0.08, 0.14), at(-0.08, 0, 3.5), STEEL_DARK, METAL)
	add("Grommet", Vector3.new(0.14, 0.08, 0.14), at(-0.08, 0, 2.6), STEEL_DARK, METAL)
end

---------------------------------------------------------------------------
-- display copies (anchored, standing upright at `cf`)
---------------------------------------------------------------------------
local UPRIGHT = CFrame.Angles(math.rad(-90), 0, 0) -- local +Z -> world up

function Models.display(kind: string, parent: Instance, base: CFrame): Model
	local m = Build.model(parent, kind)
	local origin = base * UPRIGHT
	local add, parts = Models.maker(m, origin)
	if kind == "Ice Pick" then
		Models.icePick(add)
	elseif kind == "Golden Ice Pick" then
		Models.icePick(add, true)
	elseif kind == "Ladder" then
		Models.ladderFolded(add)
	elseif kind == "Tent" then
		Models.tentPack(add)
	elseif kind == "Thermos" then
		Models.thermos(add)
	elseif kind == "Checkpoint Flag" then
		Models.flag(add)
	end
	for _, p in parts do
		p.CanCollide = false
		p.CanTouch = false
	end
	return m
end

---------------------------------------------------------------------------
-- a planted ladder: real-looking aluminium ladder around the (invisible)
-- climbable TrussPart. `truss` is vertical; `normal` points away from the wall.
---------------------------------------------------------------------------
function Models.plantedLadder(truss: BasePart, normal: Vector3)
	local len = truss.Size.Y
	local center = truss.Position
	local frame = CFrame.lookAt(center, center + normal) -- -Z (look) points away from wall
	local side = frame.RightVector
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Build.part(truss, size, cf, color, { name = name, smooth = true, material = mat, collide = false, shape = shape, reflectance = 0.12 })
		p.CanQuery = false
		return p
	end
	for _, s in { -0.9, 0.9 } do
		part("Rail", Vector3.new(0.22, len, 0.45), CFrame.new(center + side * s) * frame.Rotation, ALU, METAL)
		part("Foot", Vector3.new(0.4, 0.3, 0.7), CFrame.new(center + side * s - Vector3.new(0, len / 2 - 0.15, 0)) * frame.Rotation, RUBBER, PLASTIC)
		part("Hook", Vector3.new(0.25, 0.25, 0.9), CFrame.new(center + side * s + Vector3.new(0, len / 2 - 0.1, 0) - normal * 0.4) * frame.Rotation, STEEL_DARK, METAL)
		for y = -len / 2 + 3, len / 2 - 1, 4 do
			part("Joint", Vector3.new(0.3, 0.3, 0.52), CFrame.new(center + side * s + Vector3.new(0, y, 0)) * frame.Rotation, ACCENT, PLASTIC)
		end
	end
	for y = -len / 2 + 1, len / 2 - 0.5, 1 do
		part("Rung", Vector3.new(1.8, 0.16, 0.16), CFrame.new(center + Vector3.new(0, y, 0)) * CFrame.fromMatrix(Vector3.zero, side, Vector3.yAxis), ALU, METAL, Enum.PartType.Cylinder)
	end
end

return Models
