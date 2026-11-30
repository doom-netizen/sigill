--!strict
--[[
	Persistent damage on fighters, built from SurfaceGui frames so it needs no texture assets
	and replicates to everyone automatically.
		bruise : layered soft purple/red blotches that darken with repeated hits to the same area
		cut    : jagged red gash with a dark core + blood trickles running down
		blunt  : baton welts (long bruise streak) with a chance to split into a cut
		dent   : (armour only) dark crater with a bright rim on helmets / vests
	Head shots also build up black eyes, a split lip and a bloodied nose.
		dent   : (skin) hollow impact craters from heavy blunt blows to body and limbs
	Bruises "develop": they start red and darken to purple over the following seconds.
	Blocking bruises the forearms, landing punches bloodies your own fists.
	Wounds stay for the whole match (across rounds) and are cleared when it ends.
]]

local Wounds = {}

local MAX_PER_FACE = 34
local rng = Random.new()

local function getPlate(model: Model, partName: string, face: Enum.NormalId): (SurfaceGui?, BasePart?)
	local part = model:FindFirstChild(partName) :: BasePart?
	if not part then
		return nil, nil
	end
	local target: BasePart = part
	-- The R6 head is a rounded mesh: SurfaceGuis on its box faces sit *inside* the mesh,
	-- so we weld a thin invisible "skin" plate just in front of the mesh surface instead.
	if partName == "Head" then
		local plateName = "WoundPlate_" .. face.Name
		local plate = part:FindFirstChild(plateName) :: BasePart?
		if not plate then
			local p = Instance.new("Part")
			p.Name = plateName
			p.Transparency = 1
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
			p.Size = Vector3.new(1.15, 1.1, 0.05)
			local offset = if face == Enum.NormalId.Front then CFrame.new(0, 0, -0.6)
				elseif face == Enum.NormalId.Left then CFrame.new(-0.62, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
				else CFrame.new(0.62, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
			p.CFrame = part.CFrame * offset
			local w = Instance.new("WeldConstraint")
			w.Part0 = part
			w.Part1 = p
			w.Parent = p
			p.Parent = part
			plate = p
		end
		target = plate :: BasePart
		face = Enum.NormalId.Front
	end
	local guiName = "Wounds_" .. face.Name
	local gui = target:FindFirstChild(guiName) :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = guiName
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 120
		g.LightInfluence = 1
		g.ClipsDescendants = true
		g.ZOffset = 1
		g.Parent = target
		gui = g
	end
	return gui, target
end

local function blob(parent: Instance, pos: Vector2, size: Vector2, color: Color3, transparency: number, rot: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(pos.X, pos.Y)
	f.Size = UDim2.fromScale(size.X, size.Y)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

-- soft edged blotch: 3 concentric layers fading outwards
local function softBlob(parent: Instance, pos: Vector2, radius: number, inner: Color3, outer: Color3, strength: number, stretch: number?)
	local s = stretch or rng:NextNumber(0.75, 1.3)
	local rot = rng:NextNumber(0, 180)
	local holder = Instance.new("Frame")
	holder.Name = "Wound"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = parent
	blob(holder, pos, Vector2.new(radius * 2.0 * s, radius * 2.0), outer, 1 - 0.18 * strength, rot)
	blob(holder, pos, Vector2.new(radius * 1.4 * s, radius * 1.4), outer:Lerp(inner, 0.5), 1 - 0.32 * strength, rot)
	local core = blob(holder, pos + Vector2.new(rng:NextNumber(-0.02, 0.02), rng:NextNumber(-0.02, 0.02)), Vector2.new(radius * 0.8 * s, radius * 0.8), inner, 1 - 0.5 * strength, rot)
	-- the bruise "develops" over the next ~12 seconds: deeper and darker
	task.spawn(function()
		for step = 1, 4 do
			task.wait(3)
			if not core.Parent then
				return
			end
			core.BackgroundTransparency = math.max(0.05, core.BackgroundTransparency - 0.07)
			core.BackgroundColor3 = core.BackgroundColor3:Lerp(Color3.fromRGB(55, 18, 45), 0.18 * step / 4)
		end
	end)
	return holder
end

local function cutMark(parent: Instance, pos: Vector2, length: number, strength: number)
	local holder = Instance.new("Frame")
	holder.Name = "Wound"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = parent
	local rot = rng:NextNumber(-50, 50)
	-- swollen red edge
	local edge = Instance.new("Frame")
	edge.AnchorPoint = Vector2.new(0.5, 0.5)
	edge.Position = UDim2.fromScale(pos.X, pos.Y)
	edge.Size = UDim2.fromScale(length, 0.05 + 0.02 * strength)
	edge.Rotation = rot
	edge.BorderSizePixel = 0
	edge.BackgroundColor3 = Color3.fromRGB(170, 40, 40)
	edge.BackgroundTransparency = 0.35
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = edge
	edge.Parent = holder
	-- dark wet core, jagged: 3 slightly offset segments
	for k = -1, 1 do
		local seg = Instance.new("Frame")
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		local along = Vector2.new(math.cos(math.rad(rot)), math.sin(math.rad(rot))) * (k * length * 0.3)
		seg.Position = UDim2.fromScale(pos.X + along.X, pos.Y + along.Y + rng:NextNumber(-0.006, 0.006))
		seg.Size = UDim2.fromScale(length * 0.38, 0.016 + 0.01 * strength)
		seg.Rotation = rot + rng:NextNumber(-12, 12)
		seg.BorderSizePixel = 0
		seg.BackgroundColor3 = Color3.fromRGB(70, 0, 4)
		seg.Parent = holder
	end
	-- blood trickles running downward
	local drips = math.clamp(math.floor(strength * 3), 1, 4)
	for _ = 1, drips do
		local d = Instance.new("Frame")
		d.AnchorPoint = Vector2.new(0.5, 0)
		local h = rng:NextNumber(0.08, 0.28) * strength
		d.Position = UDim2.fromScale(pos.X + rng:NextNumber(-length * 0.4, length * 0.4), pos.Y)
		d.Size = UDim2.fromScale(rng:NextNumber(0.012, 0.024), h)
		d.BorderSizePixel = 0
		d.BackgroundColor3 = Color3.fromRGB(120, 0, 6)
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = d
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(0.5, 0)
		cc.Parent = d
		d.Parent = holder
	end
	return holder
end

-- hollow impact crater on skin: dark core, shadowed lower lip, lit upper rim
local function skinDent(parent: Instance, pos: Vector2, size: number)
	local holder = Instance.new("Frame")
	holder.Name = "Wound"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = parent
	blob(holder, pos + Vector2.new(0, -size * 0.18), Vector2.new(size * 2.3, size * 1.6), Color3.fromRGB(235, 190, 170), 0.6) -- lit rim
	blob(holder, pos, Vector2.new(size * 2.0, size * 1.5), Color3.fromRGB(120, 50, 60), 0.3)
	blob(holder, pos + Vector2.new(0, size * 0.15), Vector2.new(size * 1.3, size * 0.9), Color3.fromRGB(45, 12, 25), 0.15) -- deepest shadow
	return holder
end

local function trim(gui: SurfaceGui)
	local list = {}
	for _, c in gui:GetChildren() do
		if c.Name == "Wound" then
			table.insert(list, c)
		end
	end
	while #list > MAX_PER_FACE do
		table.remove(list, 1):Destroy()
	end
end

local function faceFor(location: string, attackerPos: Vector3, part: BasePart): Enum.NormalId
	if location ~= "head" then
		return Enum.NormalId.Front
	end
	-- hooks land on the side of the head
	local rel = part.CFrame:PointToObjectSpace(attackerPos)
	if math.abs(rel.X) > math.abs(rel.Z) * 0.8 then
		return if rel.X < 0 then Enum.NormalId.Left else Enum.NormalId.Right
	end
	return Enum.NormalId.Front
end

local function headDamage(model: Model, gui: SurfaceGui, dmg: number)
	local total = (model:GetAttribute("HeadDamage") or 0) :: number
	total += dmg
	model:SetAttribute("HeadDamage", total)
	-- progressive facial damage on the front plate
	local function once(name: string, threshold: number, build: () -> ())
		if total >= threshold and not gui:FindFirstChild(name) then
			build()
		end
	end
	once("BlackEyeL", 25, function()
		local h = softBlob(gui, Vector2.new(0.33, 0.42), 0.11, Color3.fromRGB(50, 15, 40), Color3.fromRGB(110, 50, 90), 1.2, 1.4)
		h.Name = "BlackEyeL"
	end)
	once("SplitLip", 40, function()
		local h = cutMark(gui, Vector2.new(0.55, 0.74), 0.12, 0.8)
		h.Name = "SplitLip"
	end)
	once("BloodyNose", 50, function()
		local h = Instance.new("Frame")
		h.Name = "BloodyNose"
		h.BackgroundTransparency = 1
		h.Size = UDim2.fromScale(1, 1)
		h.Parent = gui
		for _, x in { 0.46, 0.54 } do
			local d = Instance.new("Frame")
			d.AnchorPoint = Vector2.new(0.5, 0)
			d.Position = UDim2.fromScale(x, 0.58)
			d.Size = UDim2.fromScale(0.035, 0.2)
			d.BorderSizePixel = 0
			d.BackgroundColor3 = Color3.fromRGB(125, 0, 6)
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.85) })
			g.Parent = d
			d.Parent = h
		end
	end)
	once("BlackEyeR", 65, function()
		local h = softBlob(gui, Vector2.new(0.67, 0.42), 0.12, Color3.fromRGB(45, 12, 38), Color3.fromRGB(110, 50, 90), 1.3, 1.4)
		h.Name = "BlackEyeR"
	end)
	once("Swollen", 90, function()
		local h = softBlob(gui, Vector2.new(0.3, 0.36), 0.16, Color3.fromRGB(150, 60, 80), Color3.fromRGB(170, 90, 100), 0.9, 1.5)
		h.Name = "Swollen"
	end)
	model:SetAttribute("Bleed", math.clamp(total / 40 + ((model:GetAttribute("Cuts") or 0) :: number) * 0.2, 0, 3))
end

function Wounds.add(model: Model, location: string, kind: string, dmg: number, _hitPos: Vector3, attackerPos: Vector3, limb: string?)
	local partName = if location == "head" then "Head" elseif location == "legs" then (limb or (if rng:NextNumber() < 0.5 then "Left Leg" else "Right Leg")) elseif location == "arms" then (limb or "Left Arm") else "Torso"
	local part = model:FindFirstChild(partName) :: BasePart?
	if not part then
		return
	end
	local face = faceFor(location, attackerPos, part)
	local gui = getPlate(model, partName, face)
	if not gui then
		return
	end
	local strength = math.clamp(dmg / 12, 0.35, 1.6)
	local pos = Vector2.new(rng:NextNumber(0.2, 0.8), rng:NextNumber(0.2, 0.8))
	if location == "head" and face == Enum.NormalId.Front then
		pos = Vector2.new(rng:NextNumber(0.22, 0.78), rng:NextNumber(0.15, 0.7))
	end

	if kind == "cut" then
		cutMark(gui, pos, rng:NextNumber(0.14, 0.3), strength)
		softBlob(gui, pos, 0.06 + 0.03 * strength, Color3.fromRGB(140, 30, 40), Color3.fromRGB(150, 60, 70), strength * 0.8)
	elseif kind == "blunt" then
		local h = softBlob(gui, pos, 0.07 + 0.03 * strength, Color3.fromRGB(90, 20, 50), Color3.fromRGB(150, 60, 90), strength, 2.4)
		h.Name = "Wound"
		if rng:NextNumber() < 0.35 * strength then
			cutMark(gui, pos, 0.18, strength)
		end
	else
		softBlob(gui, pos, 0.07 + 0.04 * strength, Color3.fromRGB(95, 25, 55), Color3.fromRGB(165, 70, 95), strength)
		if dmg >= 14 and rng:NextNumber() < 0.4 then
			cutMark(gui, pos, 0.12, strength * 0.7)
		end
	end
	-- heavy blunt blows leave dents in the body
	if (kind == "blunt" and dmg >= 8) or (dmg >= 14 and location ~= "head") then
		skinDent(gui, pos + Vector2.new(rng:NextNumber(-0.1, 0.1), rng:NextNumber(-0.1, 0.1)), 0.05 + 0.02 * strength)
	end
	if kind == "cut" or (kind == "blunt" and dmg > 10) then
		model:SetAttribute("Cuts", ((model:GetAttribute("Cuts") or 0) :: number) + 1)
	end
	-- head blood runs down onto the shirt
	if location == "head" and dmg >= 8 then
		local tg = getPlate(model, "Torso", Enum.NormalId.Front)
		if tg then
			for _ = 1, math.floor(strength * 3) + 1 do
				blob(tg, Vector2.new(rng:NextNumber(0.3, 0.7), rng:NextNumber(0.02, 0.35)), Vector2.new(rng:NextNumber(0.03, 0.08), rng:NextNumber(0.04, 0.12)), Color3.fromRGB(105, 0, 5), 0.15).Name = "Wound"
			end
			trim(tg)
		end
	end
	-- blood spatter on clothes for body hits
	if location == "body" and (kind ~= "bruise" or dmg > 10) then
		for _ = 1, math.floor(strength * 3) do
			blob(gui, pos + Vector2.new(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.1, 0.3)), Vector2.new(rng:NextNumber(0.02, 0.06), rng:NextNumber(0.02, 0.06)), Color3.fromRGB(110, 0, 5), 0.2).Name = "Wound"
		end
	end
	trim(gui)
	if location == "head" then
		local front = getPlate(model, "Head", Enum.NormalId.Front)
		if front then
			headDamage(model, front, dmg)
		end
	end
	local headTotal = (model:GetAttribute("HeadDamage") or 0) :: number
	model:SetAttribute("Bleed", math.clamp(headTotal / 40 + ((model:GetAttribute("Cuts") or 0) :: number) * 0.2, 0, 3))
end

-- Blocking hurts: bruises build up on the forearm that took it
function Wounds.forearm(model: Model, dmg: number)
	local arm = if rng:NextNumber() < 0.6 then "Left Arm" else "Right Arm"
	local gui = getPlate(model, arm, Enum.NormalId.Front)
	if gui then
		local strength = math.clamp(dmg / 10, 0.3, 1.2)
		softBlob(gui, Vector2.new(rng:NextNumber(0.25, 0.75), rng:NextNumber(0.4, 0.85)), 0.09 + 0.04 * strength, Color3.fromRGB(95, 25, 55), Color3.fromRGB(165, 70, 95), strength, 0.6)
		trim(gui)
	end
end

-- The attacker's knuckles get their opponent's blood on them
function Wounds.bloodyFist(model: Model, dmg: number)
	local arm = if rng:NextNumber() < 0.5 then "Left Arm" else "Right Arm"
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Bottom } do
		local gui = getPlate(model, arm, face)
		if gui then
			for _ = 1, math.clamp(math.floor(dmg / 5), 1, 4) do
				local y = if face == Enum.NormalId.Bottom then rng:NextNumber(0.2, 0.8) else rng:NextNumber(0.78, 0.98)
				blob(gui, Vector2.new(rng:NextNumber(0.15, 0.85), y), Vector2.new(rng:NextNumber(0.05, 0.14), rng:NextNumber(0.04, 0.1)), Color3.fromRGB(110, 0, 6), rng:NextNumber(0.05, 0.3)).Name = "Wound"
			end
			trim(gui)
		end
	end
end

-- Dents / scuffs on armour pieces (helmet, vest, shield)
function Wounds.dent(model: Model, pieceName: string?, amount: number, _hitPos: Vector3)
	if not pieceName then
		return
	end
	local piece = model:FindFirstChild(pieceName, true) :: BasePart?
	if not piece then
		return
	end
	if pieceName == "Helmet" then
		-- the shell is a curved mesh, so dents are real little craters welded onto its surface
		local s = math.clamp(amount / 8, 0.5, 1.4)
		local dir = Vector3.new(rng:NextNumber(-0.9, 0.9), rng:NextNumber(0.1, 0.95), rng:NextNumber(-0.4, 0.9)).Unit
		local radii = piece.Size / 2
		local surface = Vector3.new(dir.X * radii.X, dir.Y * radii.Y, dir.Z * radii.Z) * 0.97
		for k, spec in { { 0.3, Color3.fromRGB(70, 72, 78), 0.0 }, { 0.22, Color3.fromRGB(6, 6, 8), 0.02 } } do
			local d = Instance.new("Part")
			d.Name = "HelmetDent"
			d.Size = Vector3.new(spec[1] * s, spec[1] * s, 0.08)
			d.Color = spec[2]
			d.Material = Enum.Material.Metal
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = d
			d.CFrame = CFrame.lookAt(piece.CFrame:PointToWorldSpace(surface + dir * spec[3] * k), piece.CFrame:PointToWorldSpace(surface + dir * 2))
			local w = Instance.new("WeldConstraint")
			w.Part0 = piece
			w.Part1 = d
			w.Parent = d
			d.Parent = piece.Parent
		end
		return
	end
	local face = Enum.NormalId.Front
	local gui = piece:FindFirstChild("Dents") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Dents"
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 100
		g.LightInfluence = 1
		g.ClipsDescendants = true
		g.Parent = piece
		gui = g
	end
	local s = math.clamp(amount / 8, 0.4, 1.4)
	local pos = Vector2.new(rng:NextNumber(0.15, 0.85), rng:NextNumber(0.15, 0.85))
	local holder = Instance.new("Frame")
	holder.Name = "Wound"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = gui
	local r = 0.06 * s
	blob(holder, pos + Vector2.new(-r * 0.15, -r * 0.15), Vector2.new(r * 2.3, r * 2.0), Color3.fromRGB(200, 200, 205), 0.55) -- bright rim (light catching the lip)
	blob(holder, pos, Vector2.new(r * 2, r * 1.75), Color3.fromRGB(15, 15, 18), 0.25) -- crater
	blob(holder, pos + Vector2.new(r * 0.2, r * 0.2), Vector2.new(r * 1.1, r), Color3.fromRGB(5, 5, 6), 0.1)
	for _ = 1, 2 do -- scratches
		local sc = Instance.new("Frame")
		sc.AnchorPoint = Vector2.new(0.5, 0.5)
		sc.Position = UDim2.fromScale(pos.X + rng:NextNumber(-0.05, 0.05), pos.Y + rng:NextNumber(-0.05, 0.05))
		sc.Size = UDim2.fromScale(rng:NextNumber(0.1, 0.25) * s, 0.006)
		sc.Rotation = rng:NextNumber(0, 180)
		sc.BorderSizePixel = 0
		sc.BackgroundColor3 = Color3.fromRGB(220, 220, 225)
		sc.BackgroundTransparency = 0.4
		sc.Parent = holder
	end
	trim(gui)
end

function Wounds.clear(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceGui") and (string.sub(d.Name, 1, 7) == "Wounds_" or d.Name == "Dents") then
			d:Destroy()
		elseif d:IsA("BasePart") and string.sub(d.Name, 1, 11) == "WoundPlate_" then
			d:Destroy()
		end
	end
	model:SetAttribute("HeadDamage", 0)
	model:SetAttribute("Bleed", 0)
	model:SetAttribute("Cuts", 0)
end

return Wounds
