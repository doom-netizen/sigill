-- Effects: everything visual that only needs to happen on your screen.
--   * snow made of real 1x1 studded plates (retro!), blown by the wind
--   * camera shake in storms
--   * the Ice Worm swimming under Lake Brr
--   * the Yeti's TV showing YOUR name
--   * the Yeti cave seal melting once you have all 4 clues
--   * blinking Wi-Fi LEDs and summit confetti

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Effects = {}

---------------------------------------------------------------------------
-- stud snow
---------------------------------------------------------------------------
local MAX_FLAKES = 320
local BOX = Vector3.new(90, 60, 90)
local folder = Instance.new("Folder")
folder.Name = "LocalSnow"
folder.Parent = workspace

type Flake = { part: BasePart, pos: Vector3, fall: number, spin: CFrame, rot: CFrame, active: boolean }
local flakes: { Flake } = {}
local rng = Random.new()

local function newFlake(): Flake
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
	p.Parent = nil
	return {
		part = p,
		pos = Vector3.zero,
		fall = 0,
		spin = CFrame.Angles(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-2, 2)),
		rot = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
		active = false,
	}
end

for i = 1, MAX_FLAKES do
	flakes[i] = newFlake()
end

local function respawn(f: Flake, center: Vector3, anywhere: boolean)
	local y = if anywhere then rng:NextNumber(-BOX.Y / 2, BOX.Y / 2) else BOX.Y / 2
	f.pos = center + Vector3.new(rng:NextNumber(-BOX.X / 2, BOX.X / 2), y, rng:NextNumber(-BOX.Z / 2, BOX.Z / 2))
	f.fall = rng:NextNumber(7, 13)
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function updateSnow(dt: number)
	local rate = (workspace:GetAttribute("SnowRate") :: number?) or 0
	local wind = (workspace:GetAttribute("Wind") :: Vector3?) or Vector3.zero
	local want = math.clamp(math.floor(rate), 0, MAX_FLAKES)
	local center = camera.CFrame.Position
	table.clear(parts)
	table.clear(cframes)
	for i, f in flakes do
		if i <= want then
			if not f.active then
				f.active = true
				f.part.Parent = folder
				respawn(f, center, true)
			end
			f.pos += (Vector3.new(0, -f.fall, 0) + wind) * dt
			local rel = f.pos - center
			if rel.Y < -BOX.Y / 2 or math.abs(rel.X) > BOX.X / 2 or math.abs(rel.Z) > BOX.Z / 2 then
				respawn(f, center, false)
				-- re-enter from the upwind side so storms look continuous
				if wind.Magnitude > 1 then
					f.pos -= wind.Unit * rng:NextNumber(0, BOX.X / 2)
				end
			end
			f.rot = f.rot * f.spin:Lerp(CFrame.identity, 1 - dt)
			table.insert(parts, f.part)
			table.insert(cframes, CFrame.new(f.pos) * f.rot)
		elseif f.active then
			f.active = false
			f.part.Parent = nil
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------------------
-- storm camera shake
---------------------------------------------------------------------------
local function shake()
	local wind = (workspace:GetAttribute("Wind") :: Vector3?) or Vector3.zero
	local m = wind.Magnitude
	if m > 25 then
		local s = (m - 25) / 400
		camera.CFrame = camera.CFrame * CFrame.Angles(rng:NextNumber(-s, s), rng:NextNumber(-s, s), 0)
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
	local folderW = first.Parent
	if not folderW then
		return
	end
	local center = (folderW:GetAttribute("Center") :: Vector3?) or first.Position
	local radius = (folderW:GetAttribute("Radius") :: number?) or 20
	local function at(phase: number): Vector3
		-- a lazy figure-eight under the ice
		local a = t * 0.25 - phase * 0.09
		return center + Vector3.new(math.sin(a) * radius, math.sin(a * 3) * 1.5, math.sin(a * 2) * radius * 0.6)
	end
	local headPos, headNext = at(1), at(0.5)
	for _, s in segs do
		local i = (s:GetAttribute("Index") :: number?) or 1
		;(s :: BasePart).CFrame = CFrame.new(at(i))
	end
	local look = CFrame.lookAt(headPos, headNext)
	for _, e in CollectionService:GetTagged("IceWormEye") do
		local off = (e:GetAttribute("Offset") :: number?) or 0
		;(e :: BasePart).CFrame = look * CFrame.new(off, 0.7, -1.2)
	end
end

---------------------------------------------------------------------------
-- Yeti stuff
---------------------------------------------------------------------------
local function updateTV(t: number)
	for _, tv in CollectionService:GetTagged("YetiTV") do
		local label = tv:FindFirstChild("TVText", true) :: TextLabel?
		if label then
			local blink = math.floor(t * 2) % 2 == 0
			label.Text = (if blink then "* LIVE *\n" else "  LIVE  \n") .. string.upper(player.DisplayName) .. "\nIS IN MY CAVE"
		end
	end
end

local sealOpen = false
local function updateSeal()
	local clues = (player:GetAttribute("ClueCount") :: number?) or 0
	local open = clues >= #Config.YETI_CLUES
	if open == sealOpen then
		return
	end
	sealOpen = open
	for _, s in CollectionService:GetTagged("YetiSeal") do
		local p = s :: BasePart
		p.CanCollide = not open
		p.Transparency = if open then 0.92 else 0.25
		local gui = p:FindFirstChildOfClass("SurfaceGui")
		if gui then
			gui.Enabled = not open
		end
	end
end

local function blinkLEDs(t: number)
	for i, led in CollectionService:GetTagged("BlinkLED") do
		local on = math.sin(t * (4 + i) + i) > -0.2
		;(led :: BasePart).Transparency = if on then 0 else 0.8
	end
end

---------------------------------------------------------------------------
-- summit confetti
---------------------------------------------------------------------------
function Effects.confetti()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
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
		slow += dt
		if slow > 0.25 then
			slow = 0
			updateTV(t)
			updateSeal()
			blinkLEDs(t)
		end
	end)
end

return Effects
