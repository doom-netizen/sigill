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

-- DogFight: brass knuckles on both fists (4 finger rings + palm bar, polished brass)
function Armor.equipKnuckles(model: Model)
	local old = model:FindFirstChild("BrassKnuckles")
	if old then
		old:Destroy()
	end
	local kit = Instance.new("Model")
	kit.Name = "BrassKnuckles"
	local BRASS = Color3.fromRGB(196, 152, 66)
	for _, armName in { "Left Arm", "Right Arm" } do
		local arm = model:FindFirstChild(armName) :: BasePart?
		if arm then
			for i = 0, 3 do
				local ring = mk("KnuckleRing", Vector3.new(0.2, 0.3, 0.3), BRASS, Enum.Material.Metal, { Reflectance = 0.35 })
				ring.Shape = Enum.PartType.Cylinder
				weld(arm, ring, CFrame.new(-0.36 + i * 0.24, -0.93, -0.36))
				ring.Parent = kit
			end
			local bar = mk("KnuckleBar", Vector3.new(0.95, 0.16, 0.18), BRASS, Enum.Material.Metal, { Reflectance = 0.35 })
			weld(arm, bar, CFrame.new(0, -0.98, -0.18))
			bar.Parent = kit
			local grip = mk("KnuckleGrip", Vector3.new(0.7, 0.1, 0.14), BRASS:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Metal, { Reflectance = 0.25 })
			weld(arm, grip, CFrame.new(0, -0.72, 0.1))
			grip.Parent = kit
		end
	end
	kit.Parent = model
end

function Armor.remove(model: Model)
	local kit = model:FindFirstChild("SpartanKit")
	if kit then
		kit:Destroy()
	end
	local knuckles = model:FindFirstChild("BrassKnuckles")
	if knuckles then
		knuckles:Destroy()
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

	-- HELMET: multi-piece riot helmet. Every piece is welded to the shell (and only the shell
	-- to the head), so when it breaks the whole helmet flies off as one object.
	local BLACK = Color3.fromRGB(16, 17, 20)
	local shellCF = CFrame.new(0, 0.26, 0.06)
	local helmet = mk("Helmet", Vector3.new(1.56, 1.36, 1.62), BLACK, Enum.Material.SmoothPlastic, { Reflectance = 0.22 })
	sphereMesh(helmet, Vector3.new(1, 1, 1))
	weld(head, helmet, shellCF)
	helmet.Parent = kit
	local function hp(name: string, size: Vector3, color: Color3, material: Enum.Material, headCF: CFrame, mesh: Enum.MeshType?, props: { [string]: any }?)
		local p = mk(name, size, color, material, props)
		if mesh then
			local m = Instance.new("SpecialMesh")
			m.MeshType = mesh
			m.Parent = p
		end
		weld(helmet, p, shellCF:Inverse() * headCF)
		p.Parent = kit
		return p
	end
	-- raised crown ridge running front to back
	hp("HelmetRidge", Vector3.new(0.2, 0.16, 1.45), Color3.fromRGB(28, 29, 33), Enum.Material.SmoothPlastic, CFrame.new(0, 0.93, 0.08), Enum.MeshType.Sphere)
	-- rubber brow rim / brim
	hp("HelmetRim", Vector3.new(1.62, 0.12, 1.7), Color3.fromRGB(10, 10, 12), Enum.Material.Rubber, CFrame.new(0, 0.18, 0.04), Enum.MeshType.Cylinder)
	-- ear guards
	for _, sx in { -1, 1 } do
		hp("HelmetEar", Vector3.new(0.28, 0.72, 0.74), BLACK, Enum.Material.SmoothPlastic, CFrame.new(sx * 0.74, -0.02, 0.08), Enum.MeshType.Sphere, { Reflectance = 0.15 })
		-- visor hinge bolt
		hp("HelmetBolt", Vector3.new(0.1, 0.16, 0.16), Color3.fromRGB(170, 172, 178), Enum.Material.Metal, CFrame.new(sx * 0.83, 0.12, -0.18) * CFrame.Angles(0, 0, 0), Enum.MeshType.Cylinder)
		-- side visor panel (angled to wrap round the face)
		hp("HelmetVisor", Vector3.new(0.5, 0.88, 0.05), Color3.fromRGB(110, 130, 145), Enum.Material.Glass, CFrame.new(sx * 0.56, -0.08, -0.6) * CFrame.Angles(math.rad(-5), math.rad(sx * -38), 0), nil, { Transparency = 0.55, Reflectance = 0.45 })
		-- chin strap
		hp("HelmetStrap", Vector3.new(0.06, 0.62, 0.07), Color3.fromRGB(20, 20, 22), Enum.Material.Fabric, CFrame.new(sx * 0.5, -0.5, -0.12) * CFrame.Angles(0, 0, math.rad(sx * 28)))
	end
	-- centre visor panel
	hp("HelmetVisor", Vector3.new(0.78, 0.9, 0.05), Color3.fromRGB(110, 130, 145), Enum.Material.Glass, CFrame.new(0, -0.08, -0.76) * CFrame.Angles(math.rad(-6), 0, 0), nil, { Transparency = 0.55, Reflectance = 0.45 })
	-- visor top frame
	hp("HelmetVisorFrame", Vector3.new(1.42, 0.11, 0.12), Color3.fromRGB(12, 12, 14), Enum.Material.Rubber, CFrame.new(0, 0.38, -0.7))
	-- chin cup
	hp("HelmetChin", Vector3.new(0.55, 0.08, 0.3), Color3.fromRGB(20, 20, 22), Enum.Material.Fabric, CFrame.new(0, -0.72, -0.36))
	-- padded rear neck guard (two layered flaps)
	hp("HelmetNeck", Vector3.new(1.3, 0.5, 0.12), Color3.fromRGB(26, 28, 32), Enum.Material.Fabric, CFrame.new(0, -0.32, 0.72) * CFrame.Angles(math.rad(16), 0, 0))
	hp("HelmetNeck", Vector3.new(1.2, 0.36, 0.1), Color3.fromRGB(34, 36, 40), Enum.Material.Fabric, CFrame.new(0, -0.62, 0.8) * CFrame.Angles(math.rad(22), 0, 0))
	-- vents on the crown
	for i = -1, 1 do
		hp("HelmetVent", Vector3.new(0.08, 0.04, 0.3), Color3.fromRGB(4, 4, 5), Enum.Material.SmoothPlastic, CFrame.new(i * 0.26, 0.86, -0.18) * CFrame.Angles(math.rad(-30), 0, 0))
	end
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
	local prefix = pieceName -- "Helmet" or "Vest": every part whose name starts with it
	local root: BasePart? = nil
	for _, p in kit:GetChildren() do
		if p:IsA("BasePart") and string.sub(p.Name, 1, #prefix) == prefix then
			local w = p:FindFirstChild("ArmorWeld") :: Weld?
			if pieceName == "Vest" or p.Name == "Helmet" then
				if w then
					w:Destroy() -- detach from the body (helmet sub-parts stay welded to the shell)
				end
				p.CanCollide = true
				p.Massless = false
				if p.Name == "Helmet" then
					root = p
				else
					p.AssemblyLinearVelocity = dir * 30 + Vector3.new(math.random(-8, 8), 22, math.random(-8, 8))
				end
			end
			p.Parent = workspace
			Debris:AddItem(p, 12)
		end
	end
	if root then
		root.AssemblyLinearVelocity = dir * 34 + Vector3.new(math.random(-6, 6), 26, math.random(-6, 6))
		root.AssemblyAngularVelocity = Vector3.new(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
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
