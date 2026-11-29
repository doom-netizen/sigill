-- Effects: everything visual that only needs to happen on your screen.
--   * the weather where YOU are (each mountain has its own): fog, clouds,
--     light, and snow made of real 1x1 studded plates blown by the wind
--   * camera shake in storms, red rings where ice is about to fall
--   * unseen things: footsteps that follow you, lights on cliffs
--   * the statue on Fuji that turns to face you when you look away
--   * the Ice Worm, the Yeti's TV, seals and gates that open just for you
--   * the Watcher's eye, the photo wall and the rumor board
--   * summit confetti

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Photo = require(script.Parent.Photo)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Effects = {}
Effects.localWeather = "Clear"
Effects.localMountain = Mountains.Everest
Effects.onMountain = false

local rng = Random.new()
local folder = Instance.new("Folder")
folder.Name = "LocalEffects"
folder.Parent = workspace

local function rootPart(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------------
-- local weather: which mountain's sky are we under?
---------------------------------------------------------------------------
local appliedWeather = ""
local function updateLocalWeather()
	local pos = camera.CFrame.Position
	local root = rootPart()
	if root then
		pos = root.Position
	end
	local m, on = Mountains.at(pos)
	Effects.localMountain = m
	Effects.onMountain = on
	local name = (workspace:GetAttribute("Weather_" .. m.id) :: string?) or "Clear"
	Effects.localWeather = name
	if name == appliedWeather then
		return
	end
	appliedWeather = name
	local w = Config.WEATHER[name]
	local info = TweenInfo.new(6, Enum.EasingStyle.Sine)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		TweenService:Create(atmo, info, { Density = w.density, Haze = w.haze, Color = w.color }):Play()
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		TweenService:Create(clouds, info, { Cover = w.cover }):Play()
	end
	TweenService:Create(Lighting, info, { Brightness = w.brightness }):Play()
end

function Effects.wind(): Vector3
	local m = Effects.localMountain
	local wind = (workspace:GetAttribute("Wind_" .. m.id) :: Vector3?) or Vector3.zero
	return if Effects.onMountain then wind else wind * 0.6
end

---------------------------------------------------------------------------
-- stud snow
---------------------------------------------------------------------------
local MAX_FLAKES = 340
local BOX = Vector3.new(90, 60, 90)
type Flake = { part: BasePart, pos: Vector3, fall: number, spin: CFrame, rot: CFrame, active: boolean }
local flakes: { Flake } = {}

for i = 1, MAX_FLAKES do
	local p = Instance.new("Part")
	p.Name = "Snowflake"
	p.Size = Vector3.new(1, 0.4, 1) -- a classic 1x1 plate: exactly one stud on top
	p.Color = Color3.fromRGB(248, 250, 255)
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Inlet
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	flakes[i] = {
		part = p,
		pos = Vector3.zero,
		fall = 0,
		spin = CFrame.Angles(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-2, 2)),
		rot = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
		active = false,
	}
end

local function respawnFlake(f: Flake, center: Vector3, anywhere: boolean)
	local y = if anywhere then rng:NextNumber(-BOX.Y / 2, BOX.Y / 2) else BOX.Y / 2
	f.pos = center + Vector3.new(rng:NextNumber(-BOX.X / 2, BOX.X / 2), y, rng:NextNumber(-BOX.Z / 2, BOX.Z / 2))
	f.fall = rng:NextNumber(7, 13)
end

local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}

local function updateSnow(dt: number)
	local m = Effects.localMountain
	local rate = (workspace:GetAttribute("SnowRate_" .. m.id) :: number?) or 0
	if not Effects.onMountain then
		rate *= 0.6
	end
	local wind = Effects.wind()
	local want = math.clamp(math.floor(rate), 0, MAX_FLAKES)
	local center = camera.CFrame.Position
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	for i, f in flakes do
		if i <= want then
			if not f.active then
				f.active = true
				f.part.Parent = folder
				respawnFlake(f, center, true)
			end
			f.pos += (Vector3.new(0, -f.fall, 0) + wind) * dt
			local rel = f.pos - center
			if rel.Y < -BOX.Y / 2 or math.abs(rel.X) > BOX.X / 2 or math.abs(rel.Z) > BOX.Z / 2 then
				respawnFlake(f, center, false)
				if wind.Magnitude > 1 then
					f.pos -= wind.Unit * rng:NextNumber(0, BOX.X / 2)
				end
			end
			f.rot = f.rot * f.spin:Lerp(CFrame.identity, 1 - dt)
			table.insert(bulkParts, f.part)
			table.insert(bulkCFrames, CFrame.new(f.pos) * f.rot)
		elseif f.active then
			f.active = false
			f.part.Parent = nil
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function shake()
	local m = Effects.wind().Magnitude
	if m > 25 then
		local s = (m - 25) / 380
		camera.CFrame = camera.CFrame * CFrame.Angles(rng:NextNumber(-s, s), rng:NextNumber(-s, s), 0)
	end
end

---------------------------------------------------------------------------
-- local-only parts helper
---------------------------------------------------------------------------
local function localPart(size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	p.Parent = folder
	return p
end

---------------------------------------------------------------------------
-- icefall warning rings
---------------------------------------------------------------------------
function Effects.iceWarning(pos: Vector3, seconds: number)
	local ring = localPart(Vector3.new(0.2, 8, 8), CFrame.new(pos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 40, 30), {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Transparency = 0.5,
	})
	TweenService:Create(ring, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = Vector3.new(0.2, 4.5, 4.5), Transparency = 0.15 }):Play()
	task.delay(seconds + 0.6, function()
		ring:Destroy()
	end)
end

---------------------------------------------------------------------------
-- unseen things
---------------------------------------------------------------------------
function Effects.footsteps(onDone: (() -> ())?)
	local root = rootPart()
	if not root then
		return
	end
	local look = root.CFrame.LookVector
	local back = -Vector3.new(look.X, 0, look.Z).Unit
	local side = back:Cross(Vector3.yAxis)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, folder }
	local prints = {}
	task.spawn(function()
		for i = 0, 9 do
			local r = rootPart()
			if not r then
				break
			end
			local dist = 26 - i * 2.4
			local origin = r.Position + back * dist + side * (if i % 2 == 0 then 0.7 else -0.7) + Vector3.new(0, 4, 0)
			local hit = workspace:Raycast(origin, Vector3.new(0, -12, 0), params)
			if hit then
				local fp = localPart(Vector3.new(1, 0.12, 1.9), CFrame.lookAt(hit.Position + Vector3.new(0, 0.06, 0), hit.Position + Vector3.new(0, 0.06, 0) - back), Color3.fromRGB(170, 175, 185), {
					Material = Enum.Material.SmoothPlastic,
				})
				table.insert(prints, fp)
			end
			task.wait(0.45)
		end
		if onDone then
			onDone()
		end
		task.wait(5)
		for _, p in prints do
			TweenService:Create(p, TweenInfo.new(2), { Transparency = 1 }):Play()
		end
		task.wait(2.1)
		for _, p in prints do
			p:Destroy()
		end
	end)
end

function Effects.lights()
	local root = rootPart()
	if not root then
		return
	end
	local a = rng:NextNumber(0, math.pi * 2)
	local base = root.Position + Vector3.new(math.cos(a) * 140, rng:NextNumber(30, 90), math.sin(a) * 140)
	for i = 1, 3 do
		local l = localPart(Vector3.new(0.8, 0.8, 0.8), CFrame.new(base + Vector3.new(i * 3, rng:NextNumber(-2, 2), 0)), Color3.fromRGB(255, 220, 150), {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
		})
		local light = Instance.new("PointLight")
		light.Range = 12
		light.Color = l.Color
		light.Parent = l
		task.delay(rng:NextNumber(3, 6), function()
			l:Destroy()
		end)
	end
end

---------------------------------------------------------------------------
-- Lake Brr's Ice Worm
---------------------------------------------------------------------------
local function animateWorm(t: number)
	local segs = CollectionService:GetTagged("IceWorm")
	if #segs == 0 then
		return
	end
	local first = segs[1] :: BasePart
	local parent = first.Parent
	if not parent then
		return
	end
	local center = (parent:GetAttribute("Center") :: Vector3?) or first.Position
	local radius = (parent:GetAttribute("Radius") :: number?) or 20
	local function at(phase: number): Vector3
		local a = t * 0.25 - phase * 0.09
		return center + Vector3.new(math.sin(a) * radius, math.sin(a * 3) * 1.5, math.sin(a * 2) * radius * 0.6)
	end
	for _, s in segs do
		local i = (s:GetAttribute("Index") :: number?) or 1
		;(s :: BasePart).CFrame = CFrame.new(at(i))
	end
	local look = CFrame.lookAt(at(1), at(0.5))
	for _, e in CollectionService:GetTagged("IceWormEye") do
		local off = (e:GetAttribute("Offset") :: number?) or 0
		;(e :: BasePart).CFrame = look * CFrame.new(off, 0.7, -1.2)
	end
end

---------------------------------------------------------------------------
-- the statue that faces you when you're not looking
---------------------------------------------------------------------------
local function updateStatues()
	local root = rootPart()
	if not root then
		return
	end
	local camLook = camera.CFrame.LookVector
	for _, inst in CollectionService:GetTagged("WatchingStatue") do
		local model = inst :: Model
		local pivot = model:GetPivot()
		local toStatue = pivot.Position - camera.CFrame.Position
		if toStatue.Magnitude < 90 then
			local looking = camLook:Dot(toStatue.Unit) > 0.55
			if not looking then
				local base = Vector3.new(pivot.X, pivot.Y, pivot.Z)
				local target = Vector3.new(root.Position.X, pivot.Y, root.Position.Z)
				if (target - base).Magnitude > 0.5 then
					model:PivotTo(CFrame.lookAt(base, target))
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- seals & gates that open only for you
---------------------------------------------------------------------------
local function setOpen(p: BasePart, open: boolean, closedTransparency: number)
	p.CanCollide = not open
	p.Transparency = if open then 0.92 else closedTransparency
	local gui = p:FindFirstChildOfClass("SurfaceGui")
	if gui then
		gui.Enabled = not open
	end
	for _, pp in p:GetChildren() do
		if pp:IsA("ProximityPrompt") and p.Name == "PermitDoor" then
			pp.Enabled = not open
		end
	end
end

local sealState: { [Instance]: boolean } = {}
local function updateSeals()
	local clues = (player:GetAttribute("ClueCount") :: number?) or 0
	for _, s in CollectionService:GetTagged("YetiSeal") do
		local open = clues >= #Config.YETI_CLUES
		if sealState[s] ~= open then
			sealState[s] = open
			setOpen(s :: BasePart, open, 0.25)
		end
	end
	for _, g in CollectionService:GetTagged("PermitGate") do
		local needs = g:GetAttribute("Needs") :: string?
		local open = needs ~= nil and ((player:GetAttribute("Sum_" .. needs) :: number?) or 0) > 0
		if sealState[g] ~= open then
			sealState[g] = open
			setOpen(g :: BasePart, open, 0)
		end
	end
	local legend = player:GetAttribute("Legend") == true
	for _, d in CollectionService:GetTagged("LegendSeal") do
		if sealState[d] ~= legend then
			sealState[d] = legend
			setOpen(d :: BasePart, legend, 0)
		end
	end
	-- stone sockets glow for the stones you carry
	local stones = (player:GetAttribute("Stones") :: string?) or ""
	for _, sock in CollectionService:GetTagged("StoneSocket") do
		local p = sock :: BasePart
		local id = p:GetAttribute("Mountain") :: string
		local has = string.find("," .. stones .. ",", "," .. id .. ",", 1, true) ~= nil
		p.Transparency = if has then 0 else 0.6
		p.Material = if has then Enum.Material.Neon else Enum.Material.Plastic
		p.Color = if has then (p:GetAttribute("StoneColor") :: Color3? or p.Color) else Color3.fromRGB(128, 124, 126)
	end
end

local function updateWatcher(dt: number)
	local root = rootPart()
	local legend = player:GetAttribute("Legend") == true
	for _, iris in CollectionService:GetTagged("WatcherIris") do
		local near = root ~= nil and legend and ((iris :: BasePart).Position - root.Position).Magnitude < 22
		for _, lid in CollectionService:GetTagged("WatcherLid") do
			local p = lid :: BasePart
			local closed = p:GetAttribute("Closed") :: CFrame
			local dir = (p:GetAttribute("Dir") :: number?) or 1
			if closed then
				local target = if near then closed + Vector3.new(0, dir * 3, 0) else closed
				p.CFrame = p.CFrame:Lerp(target, math.min(1, dt * 1.5))
			end
		end
		-- the iris follows you
		if root then
			local ip = iris :: BasePart
			local base = ip:GetAttribute("Base") :: CFrame?
			if not base then
				ip:SetAttribute("Base", ip.CFrame)
				base = ip.CFrame
			end
			local b = base :: CFrame
			local rel = b:PointToObjectSpace(root.Position)
			local off = Vector3.new(0, math.clamp(rel.Y * 0.05, -0.8, 0.8), math.clamp(rel.Z * 0.05, -1.5, 1.5))
			ip.CFrame = b * CFrame.new(0, off.Y, off.Z)
		end
	end
end

local function blinkLEDs(t: number)
	for i, led in CollectionService:GetTagged("BlinkLED") do
		local on = math.sin(t * (4 + i) + i) > -0.2
		;(led :: BasePart).Transparency = if on then 0 else 0.8
	end
end

local function updateTV(t: number)
	for _, tv in CollectionService:GetTagged("YetiTV") do
		local label = tv:FindFirstChild("TVText", true) :: TextLabel?
		if label then
			local blink = math.floor(t * 2) % 2 == 0
			label.Text = (if blink then "* LIVE *\n" else "  LIVE  \n") .. string.upper(player.DisplayName) .. "\nIS IN MY CAVE"
		end
	end
end

---------------------------------------------------------------------------
-- photos on walls
---------------------------------------------------------------------------
local wallRendered: { [Instance]: string } = {}
local function photoGui(part: BasePart): SurfaceGui
	local gui = part:FindFirstChild("PhotoGui") :: SurfaceGui?
	if gui then
		gui:ClearAllChildren()
		return gui
	end
	local g = Instance.new("SurfaceGui")
	g.Name = "PhotoGui"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.LightInfluence = 0.4
	g.Parent = part
	return g
end

local function updatePhotoWall()
	local legends = (player:GetAttribute("Legends") :: string?) or ""
	for _, inst in CollectionService:GetTagged("PhotoWall") do
		local part = inst :: BasePart
		local id = part:GetAttribute("Legend") :: string
		local has = string.find("," .. legends .. ",", "," .. id .. ",", 1, true) ~= nil
		local key = if has then "yes" else "no"
		if wallRendered[part] ~= key then
			wallRendered[part] = key
			local gui = photoGui(part)
			if has then
				Photo.render(gui :: any, id, #id * 997, { grain = 8 })
			else
				local q = Instance.new("TextLabel")
				q.Size = UDim2.fromScale(1, 1)
				q.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
				q.TextColor3 = Color3.fromRGB(200, 200, 200)
				q.Font = Enum.Font.PermanentMarker
				q.TextScaled = true
				q.Text = "?"
				q.Parent = gui
			end
		end
	end
end

local rumors: { { id: string, seed: number } } = {}
function Effects.addRumor(id: string, seed: number)
	table.insert(rumors, 1, { id = id, seed = seed })
	while #rumors > 3 do
		table.remove(rumors)
	end
	for _, inst in CollectionService:GetTagged("RumorBoard") do
		local gui = photoGui(inst :: BasePart)
		for i, r in rumors do
			local slot = Instance.new("Frame")
			slot.BackgroundTransparency = 1
			slot.Size = UDim2.fromScale(0.3, 0.85)
			slot.Position = UDim2.fromScale(0.025 + (i - 1) * 0.325, 0.07)
			slot.Parent = gui
			Photo.render(slot, r.id, r.seed, { grain = 8 })
		end
	end
end

---------------------------------------------------------------------------
-- summit confetti
---------------------------------------------------------------------------
function Effects.confetti()
	local root = rootPart()
	if not root then
		return
	end
	local colors = {
		Color3.fromRGB(196, 40, 28), Color3.fromRGB(13, 105, 172), Color3.fromRGB(245, 205, 48),
		Color3.fromRGB(75, 151, 75), Color3.fromRGB(255, 102, 204), Color3.fromRGB(255, 255, 255),
	}
	local base = root.Position
	for _ = 1, 90 do
		local p = Instance.new("Part")
		p.Size = Vector3.new(1, 0.4, 1)
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Inlet
		p.Color = colors[rng:NextInteger(1, #colors)]
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = CFrame.new(base + Vector3.new(rng:NextNumber(-3, 3), 4, rng:NextNumber(-3, 3)))
		p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-25, 25), rng:NextNumber(30, 60), rng:NextNumber(-25, 25))
		p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-10, 10), rng:NextNumber(-10, 10), rng:NextNumber(-10, 10))
		p.Parent = folder
		task.delay(6, function()
			p:Destroy()
		end)
	end
end

function Effects.init()
	RunService:BindToRenderStep("EverestEffects", Enum.RenderPriority.Camera.Value + 1, function(dt)
		updateSnow(math.min(dt, 0.1))
		shake()
	end)
	local slow = 0
	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		animateWorm(t)
		updateStatues()
		updateWatcher(dt)
		slow += dt
		if slow > 0.25 then
			slow = 0
			updateLocalWeather()
			updateTV(t)
			updateSeals()
			blinkLEDs(t)
			updatePhotoWall()
		end
	end)
end

return Effects
