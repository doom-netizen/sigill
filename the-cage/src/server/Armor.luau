--!strict
--[[
	Spartan mode kit, built from parts and welded to the R6 rig:
		Baton  (Right Arm)  - black tonfa-style baton
		Shield (Left Arm)   - clear polycarbonate riot shield with a dark frame
		Vest   (Torso)      - padded tactical vest       (breaks after Config.VEST_DURABILITY)
		Helmet (Head)       - riot helmet with visor     (breaks after Config.HELMET_DURABILITY)
	Durability is stored as attributes on the character so the HUD can show it.
	When a piece breaks it is unwelded and flung off as debris.
]]

local Debris = game:GetService("Debris")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Armor = {}

local function weld(part0: BasePart, part1: BasePart, c0: CFrame)
	local w = Instance.new("Weld")
	w.Name = "ArmorWeld"
	w.Part0 = part0
	w.Part1 = part1
	w.C0 = c0
	w.Parent = part1
end

local function mk(name: string, size: Vector3, color: Color3, material: Enum.Material, props: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	return p
end

local function sphereMesh(p: BasePart, scale: Vector3)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Scale = scale
	m.Parent = p
end

function Armor.remove(model: Model)
	local kit = model:FindFirstChild("SpartanKit")
	if kit then
		kit:Destroy()
	end
	model:SetAttribute("Helmet", nil)
	model:SetAttribute("Vest", nil)
	model:SetAttribute("Armored", nil)
end

function Armor.equip(model: Model)
	Armor.remove(model)
	local torso = model:FindFirstChild("Torso") :: BasePart?
	local head = model:FindFirstChild("Head") :: BasePart?
	local rarm = model:FindFirstChild("Right Arm") :: BasePart?
	local larm = model:FindFirstChild("Left Arm") :: BasePart?
	if not (torso and head and rarm and larm) then
		return
	end
	local kit = Instance.new("Model")
	kit.Name = "SpartanKit"

	-- BATON: grip at the fist, angled 25 degrees forward off the arm axis
	local dir = Vector3.new(0, -math.cos(math.rad(25)), -math.sin(math.rad(25)))
	local gripCF = CFrame.new(0, -1.05, 0) * CFrame.lookAt(Vector3.zero, dir)
	local baton = mk("Baton", Vector3.new(0.28, 0.28, 3.4), Color3.fromRGB(18, 18, 20), Enum.Material.SmoothPlastic, { Reflectance = 0.05 })
	weld(rarm, baton, gripCF * CFrame.new(0, 0, -1.2))
	baton.Parent = kit
	local grip = mk("BatonGrip", Vector3.new(0.34, 0.34, 0.9), Color3.fromRGB(45, 45, 45), Enum.Material.Fabric)
	weld(rarm, grip, gripCF * CFrame.new(0, 0, 0.2))
	grip.Parent = kit
	local cap = mk("BatonCap", Vector3.new(0.34, 0.34, 0.2), Color3.fromRGB(120, 120, 125), Enum.Material.Metal)
	weld(rarm, cap, gripCF * CFrame.new(0, 0, -2.9))
	cap.Parent = kit
	local trail0 = Instance.new("Attachment")
	trail0.Name = "TrailA"
	trail0.Position = Vector3.new(0, 0, -1.6)
	trail0.Parent = baton
	local trail1 = Instance.new("Attachment")
	trail1.Name = "TrailB"
	trail1.Position = Vector3.new(0, 0, 1.0)
	trail1.Parent = baton
	local trail = Instance.new("Trail")
	trail.Attachment0 = trail0
	trail.Attachment1 = trail1
	trail.Lifetime = 0.12
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	trail.Transparency = NumberSequence.new(0.75, 1)
	trail.LightEmission = 0.3
	trail.Parent = baton

	-- SHIELD: perpendicular to the arm just past the fist, so it faces forward when raised
	local shieldCF = CFrame.new(0, -1.55, 0.9)
	local shield = mk("Shield", Vector3.new(3.8, 0.18, 5.4), Color3.fromRGB(190, 205, 215), Enum.Material.Glass, { Transparency = 0.45, Reflectance = 0.25 })
	weld(larm, shield, shieldCF)
	shield.Parent = kit
	for _, e in { { Vector3.new(3.95, 0.24, 0.2), Vector3.new(0, 0, 2.7) }, { Vector3.new(3.95, 0.24, 0.2), Vector3.new(0, 0, -2.7) }, { Vector3.new(0.2, 0.24, 5.6), Vector3.new(1.9, 0, 0) }, { Vector3.new(0.2, 0.24, 5.6), Vector3.new(-1.9, 0, 0) } } do
		local edge = mk("ShieldFrame", e[1], Color3.fromRGB(25, 25, 28), Enum.Material.SmoothPlastic)
		weld(larm, edge, shieldCF * CFrame.new(e[2]))
		edge.Parent = kit
	end
	local stripe = mk("ShieldStripe", Vector3.new(3.6, 0.2, 0.5), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic, { Transparency = 0.1 })
	weld(larm, stripe, shieldCF * CFrame.new(0, 0, -1.4))
	stripe.Parent = kit
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Bottom
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.Parent = stripe
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "RIOT"
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(20, 20, 20)
	lbl.Parent = sg

	-- VEST
	local vest = mk("Vest", Vector3.new(2.18, 1.7, 1.22), Color3.fromRGB(32, 36, 42), Enum.Material.Fabric)
	weld(torso, vest, CFrame.new(0, 0.12, 0))
	vest.Parent = kit
	for _, sx in { -0.7, 0.7 } do
		local strap = mk("VestStrap", Vector3.new(0.4, 0.35, 1.26), Color3.fromRGB(22, 24, 28), Enum.Material.Fabric)
		weld(torso, strap, CFrame.new(sx, 0.95, 0))
		strap.Parent = kit
	end
	for i = 0, 2 do
		local pouch = mk("VestPouch", Vector3.new(0.55, 0.5, 0.2), Color3.fromRGB(40, 44, 50), Enum.Material.Fabric)
		weld(torso, pouch, CFrame.new(-0.65 + i * 0.65, -0.35, -0.68))
		pouch.Parent = kit
	end
	vest:SetAttribute("ArmorPiece", "Vest")

	-- HELMET
	local helmet = mk("Helmet", Vector3.new(1.4, 1.2, 1.4), Color3.fromRGB(16, 17, 20), Enum.Material.SmoothPlastic, { Reflectance = 0.15 })
	sphereMesh(helmet, Vector3.new(1.0, 1.0, 1.05))
	weld(head, helmet, CFrame.new(0, 0.28, 0.05))
	helmet.Parent = kit
	local visor = mk("HelmetVisor", Vector3.new(1.3, 0.62, 0.1), Color3.fromRGB(120, 140, 150), Enum.Material.Glass, { Transparency = 0.55, Reflectance = 0.4 })
	weld(head, visor, CFrame.new(0, 0.05, -0.68) * CFrame.Angles(math.rad(-8), 0, 0))
	visor.Parent = kit
	helmet:SetAttribute("ArmorPiece", "Helmet")

	kit.Parent = model
	model:SetAttribute("Helmet", Config.HELMET_DURABILITY)
	model:SetAttribute("Vest", Config.VEST_DURABILITY)
	model:SetAttribute("Armored", true)
end

local function breakPiece(model: Model, pieceName: string, dir: Vector3)
	local kit = model:FindFirstChild("SpartanKit")
	if not kit then
		return
	end
	local related = if pieceName == "Helmet" then { "Helmet", "HelmetVisor" } else { "Vest", "VestStrap", "VestPouch" }
	local set = {}
	for _, n in related do
		set[n] = true
	end
	for _, p in kit:GetChildren() do
		if p:IsA("BasePart") and set[p.Name] then
			local w = p:FindFirstChild("ArmorWeld")
			if w then
				w:Destroy()
			end
			p.Parent = workspace
			p.CanCollide = true
			p.Massless = false
			p.AssemblyLinearVelocity = dir * 30 + Vector3.new(math.random(-8, 8), 22, math.random(-8, 8))
			p.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
			Debris:AddItem(p, 10)
		end
	end
end

-- Returns (damage absorbed, broke this hit?, name of the piece that was hit)
function Armor.absorb(model: Model, location: string, dmg: number, _hitPos: Vector3): (number, boolean, string?)
	local key, absorbFrac = nil, 0
	if location == "head" then
		key, absorbFrac = "Helmet", Config.HELMET_ABSORB
	elseif location == "body" then
		key, absorbFrac = "Vest", Config.VEST_ABSORB
	end
	if not key then
		return 0, false, nil
	end
	local dura = model:GetAttribute(key)
	if typeof(dura) ~= "number" or dura <= 0 then
		return 0, false, nil
	end
	local absorbed = dmg * absorbFrac
	local remaining = dura - dmg -- armour takes the full hit to its durability
	model:SetAttribute(key, math.max(0, remaining))
	if remaining <= 0 then
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		breakPiece(model, key, if root then -root.CFrame.LookVector else Vector3.zero)
		return absorbed, true, key
	end
	return absorbed, false, key
end

return Armor
