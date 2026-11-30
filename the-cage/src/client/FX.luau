--!strict
--[[
	Client-side visual effects (never replicated, so they cost the server nothing):
	- Blood: physically simulated droplets that arc, hit the concrete and leave splats
	  stretched along their travel direction; pooled and faded so it stays cheap.
	- Blood mist + impact flash particles, parry sparks with a light pop, block dust,
	  armour shards, chalk dust kicked up when someone is knocked over the line.
	- Wound bleeding: models with a "Bleed" attribute drip from the head.
	- Lighting moments: CombatGrade flash on hits, desaturation at low HP, KO grayscale.
	- Flickering fluorescent tubes, fire light flicker and the swinging lamp over the circle.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)

local FX = {}

FX.settings = { blood = true }

local fxFolder = Instance.new("Folder")
fxFolder.Name = "B3_FX"
fxFolder.Parent = workspace

local rng = Random.new()
local BLOOD_DARK = Color3.fromRGB(92, 0, 4)
local BLOOD = Color3.fromRGB(140, 6, 10)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function refreshFilter()
	local list: { Instance } = { fxFolder }
	for _, m in CollectionService:GetTagged("B3Rig") do
		table.insert(list, m)
	end
	rayParams.FilterDescendantsInstances = list
end

---------------------------------------------------------------------------
-- Sound helper
---------------------------------------------------------------------------
function FX.sound(key: string, at: Vector3?, volume: number?, pitch: number?)
	local id = (Config.SOUNDS :: any)[key]
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = (pitch or 1) * rng:NextNumber(0.92, 1.08)
	s.RollOffMaxDistance = 120
	if at then
		local a = Instance.new("Attachment")
		a.WorldPosition = at
		a.Parent = workspace.Terrain
		s.Parent = a
		s.Ended:Connect(function()
			a:Destroy()
		end)
		task.delay(6, function()
			a:Destroy()
		end)
	else
		s.Parent = SoundService
		s.Ended:Connect(function()
			s:Destroy()
		end)
	end
	s:Play()
end

---------------------------------------------------------------------------
-- Blood droplets + splats
---------------------------------------------------------------------------
type Drop = { part: BasePart, vel: Vector3, life: number }
local drops: { Drop } = {}
local pools: { [Instance]: BasePart } = {}
local splats: { BasePart } = {}
local MAX_DROPS = 420
local MAX_SPLATS = 750

local function splat(pos: Vector3, normal: Vector3, vel: Vector3, size: number)
	local p = Instance.new("Part")
	p.Name = "BloodSplat"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.18
	-- a sphere mesh on a flat block = an ellipse we can stretch along the splash direction
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.Color = BLOOD_DARK:Lerp(BLOOD, rng:NextNumber(0, 0.6))
	p.Transparency = rng:NextNumber(0.02, 0.18)
	local flatVel = vel - normal * vel:Dot(normal)
	local stretch = math.clamp(flatVel.Magnitude / 18, 1, 3.2)
	p.Size = Vector3.new(0.02, size, size * stretch)
	-- X = surface normal (thin axis), Z = travel direction (long axis)
	local fwd = if flatVel.Magnitude > 0.1 then flatVel.Unit else normal:Cross(Vector3.xAxis)
	if fwd.Magnitude < 0.1 then
		fwd = Vector3.zAxis
	end
	local right = normal:Cross(fwd)
	p.CFrame = CFrame.fromMatrix(pos + normal * (0.012 + rng:NextNumber(0, 0.008)), normal, right, -fwd.Unit)
	p.Parent = fxFolder
	table.insert(splats, p)
	if #splats > MAX_SPLATS then
		local old = table.remove(splats, 1) :: BasePart
		TweenService:Create(old, TweenInfo.new(1.5), { Transparency = 1 }):Play()
		task.delay(1.6, function()
			old:Destroy()
		end)
	end
end

local function spawnDrop(pos: Vector3, vel: Vector3, size: number)
	if #drops >= MAX_DROPS then
		local d = table.remove(drops, 1) :: Drop
		d.part:Destroy()
	end
	local p = Instance.new("Part")
	p.Name = "BloodDrop"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Glass
	p.Reflectance = 0.25
	p.Color = BLOOD
	p.Position = pos
	p.Parent = fxFolder
	table.insert(drops, { part = p, vel = vel, life = 2.5 })
end

function FX.blood(pos: Vector3, dir: Vector3, amount: number)
	if not FX.settings.blood then
		return
	end
	local n = math.clamp(math.floor(amount * 2.2), 2, 60)
	for _ = 1, n do
		local spread = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.2, 1), rng:NextNumber(-1, 1)) * 9
		local v = dir * rng:NextNumber(10, 26) + spread + Vector3.new(0, rng:NextNumber(4, 12), 0)
		spawnDrop(pos + Vector3.new(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.2, 0.2)), v, rng:NextNumber(0.08, 0.28))
	end
	-- big hits throw a stream: a tight arc of drops that paints a long streak on the floor
	if amount >= 10 then
		local streamDir = (dir + Vector3.new(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0.2, 0.6), rng:NextNumber(-0.4, 0.4))).Unit
		local speed = rng:NextNumber(18, 30)
		for k = 1, math.clamp(math.floor(amount), 8, 22) do
			spawnDrop(pos, streamDir * (speed * (0.55 + k * 0.025)) + Vector3.new(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6)), rng:NextNumber(0.1, 0.2))
		end
	end
	-- mist
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Color = ColorSequence.new(BLOOD, BLOOD_DARK)
	pe.LightEmission = 0
	pe.LightInfluence = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.4) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.25, 0.5)
	pe.Speed = NumberRange.new(4, 10)
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.EmissionDirection = Enum.NormalId.Front
	pe.Drag = 6
	pe.Enabled = false
	pe.Parent = a
	a.WorldCFrame = CFrame.lookAt(pos, pos + dir)
	pe:Emit(math.clamp(n, 4, 26))
	task.delay(1.2, function()
		a:Destroy()
	end)
end

local function stepDrops(dt: number)
	local g = Vector3.new(0, -workspace.Gravity * 0.55, 0)
	local i = 1
	while i <= #drops do
		local d = drops[i]
		d.life -= dt
		local p = d.part
		local from = p.Position
		d.vel += g * dt
		local delta = d.vel * dt
		local hit = workspace:Raycast(from, delta, rayParams)
		if hit then
			splat(hit.Position, hit.Normal, d.vel, p.Size.X * rng:NextNumber(3, 7))
			p:Destroy()
			table.remove(drops, i)
		elseif d.life <= 0 then
			p:Destroy()
			table.remove(drops, i)
		else
			p.Position = from + delta
			i += 1
		end
	end
end

---------------------------------------------------------------------------
-- Sparks / dust / flashes
---------------------------------------------------------------------------
local function burst(pos: Vector3, texture: string, color: ColorSequence, count: number, speed: NumberRange, size: NumberSequence, life: NumberRange, emission: number, lightColor: Color3?, lightBrightness: number?)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = texture
	pe.Color = color
	pe.Size = size
	pe.Lifetime = life
	pe.Speed = speed
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.LightEmission = emission
	pe.Drag = 4
	pe.Acceleration = Vector3.new(0, -30, 0)
	pe.Transparency = NumberSequence.new(0, 1)
	pe.Enabled = false
	pe.Parent = a
	pe:Emit(count)
	if lightColor then
		local l = Instance.new("PointLight")
		l.Color = lightColor
		l.Brightness = lightBrightness or 4
		l.Range = 12
		l.Parent = a
		TweenService:Create(l, TweenInfo.new(0.25), { Brightness = 0 }):Play()
	end
	task.delay(1.5, function()
		a:Destroy()
	end)
end

function FX.sparks(pos: Vector3, big: boolean?)
	burst(pos, "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(Color3.fromRGB(255, 240, 180), Color3.fromRGB(255, 150, 40)), if big then 40 else 16, NumberRange.new(12, 30), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }), NumberRange.new(0.15, 0.4), 1, Color3.fromRGB(255, 210, 140), if big then 7 else 3)
end

function FX.dust(pos: Vector3, color: Color3?, count: number?)
	burst(pos, "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(color or Color3.fromRGB(180, 178, 170)), count or 10, NumberRange.new(2, 7), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.6) }), NumberRange.new(0.5, 1.1), 0)
end

function FX.impactFlash(pos: Vector3)
	burst(pos, "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(Color3.fromRGB(255, 255, 255)), 4, NumberRange.new(0, 1), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) }), NumberRange.new(0.06, 0.1), 1)
end

---------------------------------------------------------------------------
-- Colour grading moments
---------------------------------------------------------------------------
local grade = Lighting:WaitForChild("CombatGrade", 10) :: ColorCorrectionEffect?
local gradeTween: Tween? = nil
function FX.gradePulse(contrast: number, saturation: number, tint: Color3, time: number)
	if not grade then
		return
	end
	if gradeTween then
		gradeTween:Cancel()
	end
	grade.Contrast = contrast
	grade.Saturation = saturation
	grade.TintColor = tint
	local t = TweenService:Create(grade, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Contrast = 0, Saturation = FX.baseSaturation, TintColor = FX.baseTint })
	gradeTween = t
	t:Play()
end
FX.baseSaturation = 0
FX.baseTint = Color3.new(1, 1, 1)

-- persistent grading for low health / downed (called by HUD every frame-ish)
function FX.setHealthGrade(hpFrac: number, downed: boolean)
	local sat = 0
	local tint = Color3.new(1, 1, 1)
	if downed then
		sat = -0.85
		tint = Color3.fromRGB(255, 225, 225)
	elseif hpFrac < 0.35 then
		local k = 1 - hpFrac / 0.35
		sat = -0.45 * k
		tint = Color3.new(1, 1 - 0.18 * k, 1 - 0.2 * k)
	end
	FX.baseSaturation = sat
	FX.baseTint = tint
	if grade and not (gradeTween and gradeTween.PlaybackState == Enum.PlaybackState.Playing) then
		grade.Saturation += (sat - grade.Saturation) * 0.1
		grade.TintColor = grade.TintColor:Lerp(tint, 0.1)
	end
end

---------------------------------------------------------------------------
-- Ambient: flicker tubes, fire, swinging lamp, bleeding wounds
---------------------------------------------------------------------------
local flickerState: { [BasePart]: { next: number, on: boolean } } = {}
local function stepAmbient(t: number, dt: number)
	for _, tube in CollectionService:GetTagged("FlickerLight") do
		local p = tube :: BasePart
		local st = flickerState[p]
		if not st then
			st = { next = t + rng:NextNumber(0.5, 4), on = true }
			flickerState[p] = st
		end
		if t >= st.next then
			st.on = not st.on
			-- mostly on, with bursts of rapid stutter
			st.next = t + (if st.on then rng:NextNumber(0.05, 3.5) else rng:NextNumber(0.03, 0.18))
			local light = p:FindFirstChildOfClass("SurfaceLight")
			if light then
				light.Enabled = st.on
			end
			p.Material = if st.on then Enum.Material.Neon else Enum.Material.Glass
			p.Color = if st.on then Color3.fromRGB(235, 245, 255) else Color3.fromRGB(120, 125, 130)
		end
	end
	for _, l in CollectionService:GetTagged("FireLight") do
		local pl = l :: PointLight
		pl.Brightness = 2 + math.noise(t * 3, pl.Range) * 1.2 + math.sin(t * 17) * 0.15
	end
	-- the work lamp sways gently, so the pool of light and shadows over the circle breathe
	local sway = Vector3.new(math.sin(t * 0.7) * 0.35, 0, math.cos(t * 0.53) * 0.3)
	for _, p in CollectionService:GetTagged("SwingLamp") do
		local bp = p :: BasePart
		local base = bp:GetAttribute("Base")
		if typeof(base) == "Vector3" then
			local hang = 15 - base.Y -- distance below ceiling
			bp.Position = base + sway * (hang / 6.5)
		end
	end
	-- bleeding drips
	if FX.settings.blood then
		for _, m in CollectionService:GetTagged("B3Rig") do
			local bleed = m:GetAttribute("Bleed")
			if typeof(bleed) == "number" and bleed > 0.15 and rng:NextNumber() < bleed * dt * 4 then
				local src = (if rng:NextNumber() < 0.65 then m:FindFirstChild("Head") else m:FindFirstChild("Torso")) :: BasePart?
				if src then
					local pos = src.CFrame * Vector3.new(rng:NextNumber(-0.3, 0.3), -0.4, -0.55)
					spawnDrop(pos, Vector3.new(rng:NextNumber(-1, 1), -2, rng:NextNumber(-1, 1)), rng:NextNumber(0.06, 0.14))
				end
			end
			-- a pool spreads out under anyone lying on the floor who is bleeding
			local torso = m:FindFirstChild("Torso") :: BasePart?
			if torso and m:GetAttribute("Downed") and typeof(bleed) == "number" and bleed > 0 then
				local pool = pools[m]
				if not pool then
					local p = Instance.new("Part")
					p.Name = "BloodPool"
					p.Anchored = true
					p.CanCollide = false
					p.CanQuery = false
					p.CanTouch = false
					p.CastShadow = false
					p.Material = Enum.Material.SmoothPlastic
					p.Reflectance = 0.3
					p.Color = BLOOD_DARK
					p.Transparency = 0.05
					local mesh = Instance.new("SpecialMesh")
					mesh.MeshType = Enum.MeshType.Sphere
					mesh.Parent = p
					p.Size = Vector3.new(0.02, 0.4, 0.5)
					local hit = workspace:Raycast(torso.Position + Vector3.new(0, 1, 0), Vector3.new(0, -8, 0), rayParams)
					local ground = if hit then hit.Position else torso.Position - Vector3.new(0, 0.5, 0)
					p.CFrame = CFrame.new(ground + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.pi / 2)
					p.Parent = fxFolder
					pools[m] = p
					table.insert(splats, p)
					pool = p
				end
				local maxSize = 3 + math.min(bleed, 3) * 2.2
				local sz = (pool :: BasePart).Size
				if sz.Y < maxSize then
					(pool :: BasePart).Size = Vector3.new(0.02, math.min(maxSize, sz.Y + dt * 0.5), math.min(maxSize * 1.25, sz.Z + dt * 0.6))
				end
			elseif pools[m] then
				pools[m] = nil -- stopped growing; it stays on the floor
			end
		end
	end
end

---------------------------------------------------------------------------
-- Server FX events
---------------------------------------------------------------------------
FX.onLocalHit = nil :: ((data: { [string]: any }, involved: string) -> ())?
FX.onAnyHit = nil :: ((string, { [string]: any }) -> ())?

function FX.handle(kind: string, data: { [string]: any })
	local lp = Players.LocalPlayer
	local myChar = lp.Character
	local target = data.model :: Model?
	local involved = if target == myChar then "victim" elseif data.attacker == myChar then "attacker" else "none"
	if kind == "hit" then
		local pos = data.pos :: Vector3
		local dir = data.dir :: Vector3
		local dmg = data.dmg :: number
		local wound = data.wound :: string
		FX.impactFlash(pos)
		local bloodAmount = dmg * (if wound == "cut" then 1.4 elseif wound == "blunt" then 1.0 else 0.55)
		if data.location == "legs" then
			bloodAmount *= 0.3
		end
		if data.armor then
			FX.sparks(pos, false)
			bloodAmount *= 0.25
		end
		FX.blood(pos, dir, bloodAmount)
		if data.location == "head" and dmg > 9 then
			FX.dust(pos, Color3.fromRGB(200, 190, 180), 3) -- sweat spray
		end
		FX.sound(if data.heavy then "HeavyHit" else "Hit", pos, if data.heavy then 0.9 else 0.6)
		if involved == "victim" then
			FX.gradePulse(0.35, -0.5, Color3.fromRGB(255, 200, 200), 0.35)
		elseif involved == "attacker" and data.counter then
			FX.gradePulse(0.4, 0.2, Color3.fromRGB(255, 240, 210), 0.3)
		end
	elseif kind == "block" then
		local pos = data.pos :: Vector3
		if data.shield then
			FX.sparks(pos, false)
		else
			FX.dust(pos, Color3.fromRGB(220, 220, 220), 4)
		end
		FX.sound("Block", pos, 0.5)
	elseif kind == "parry" then
		local pos = data.pos :: Vector3
		FX.sparks(pos, true)
		FX.sound("Parry", pos, 0.8, 0.8)
		FX.gradePulse(0.5, -0.6, Color3.fromRGB(220, 235, 255), 0.45)
	elseif kind == "guardbreak" then
		FX.sparks(data.pos :: Vector3, true)
		FX.gradePulse(0.5, -0.3, Color3.fromRGB(255, 220, 180), 0.4)
	elseif kind == "armorbreak" then
		local m = data.model :: Model
		local part = m and m:FindFirstChild(if data.piece == "Helmet" then "Head" else "Torso") :: BasePart?
		if part then
			FX.sparks(part.Position, true)
			FX.dust(part.Position, Color3.fromRGB(60, 60, 65), 14)
		end
		FX.sound("ArmorBreak", part and part.Position, 1)
	elseif kind == "knockdown" then
		local m = data.model :: Model
		local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			task.delay(0.6, function()
				FX.dust(root.Position - Vector3.new(0, 2.6, 0), Color3.fromRGB(150, 148, 140), 18)
				FX.sound("BodyFall", root.Position, 1)
			end)
		end
	elseif kind == "death" or kind == "serious" then
		local m = data.model :: Model
		local head = m and m:FindFirstChild(if kind == "death" then "Head" else "Torso") :: BasePart?
		if head then
			FX.blood(head.Position, Vector3.new(rng:NextNumber(-1, 1), 0.3, rng:NextNumber(-1, 1)).Unit, 22)
			task.delay(0.8, function()
				FX.dust(head.Position - Vector3.new(0, 2.4, 0), Color3.fromRGB(120, 110, 100), 16)
				FX.sound("BodyFall", head.Position, 1)
			end)
		end
		if involved == "victim" then
			FX.gradePulse(0.6, -1, Color3.fromRGB(255, 150, 150), 2.5)
		end
	elseif kind == "swing" then
		local m = data.model :: Model
		local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		FX.sound(if data.heavy then "HeavySwing" else "Swing", root and root.Position, 0.35, if data.heavy then 0.8 else 1.15)
	end
	local cb = FX.onLocalHit
	if cb and involved ~= "none" then
		cb(data, involved)
	end
	if kind == "hit" or kind == "parry" then
		local cb2 = FX.onAnyHit
		if cb2 then
			cb2(kind, data)
		end
	end
end

function FX.init()
	refreshFilter()
	CollectionService:GetInstanceAddedSignal("B3Rig"):Connect(refreshFilter)
	CollectionService:GetInstanceRemovedSignal("B3Rig"):Connect(refreshFilter)
	RunService.Heartbeat:Connect(function(dt)
		stepDrops(dt)
		stepAmbient(os.clock(), dt)
	end)
end

return FX
