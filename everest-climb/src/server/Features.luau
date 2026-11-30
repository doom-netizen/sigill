-- Features: what's built on and around each mountain - its base camp with
-- the Yak Express, the three camps that are its only checkpoints (low,
-- halfway, high), and the summit with its Summit Stone. There is no trail:
-- the rest of the mountain is climbed with the Ice Pick and the Ladder.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Terrain = require(script.Parent.Terrain)
local Models = require(script.Parent.Models)
local Progress = require(script.Parent.Progress)
local Tools = require(script.Parent.Tools)
local Vitals = require(script.Parent.Vitals)
local Net = require(script.Parent.Net)

type Spec = Mountains.Spec

local C = Build.Colors
local Features = {}

local FLAG_COLORS = {
	Color3.fromRGB(13, 105, 172),
	Color3.fromRGB(242, 243, 243),
	Color3.fromRGB(196, 40, 28),
	Color3.fromRGB(75, 151, 75),
	Color3.fromRGB(245, 205, 48),
}
Features.FLAG_COLORS = FLAG_COLORS

---------------------------------------------------------------------------
-- small builders (also used by Hub)
---------------------------------------------------------------------------
function Features.prayerFlags(parent: Instance, a: Vector3, b: Vector3)
	local dir = b - a
	local n = math.max(2, math.floor(dir.Magnitude / 1.6))
	Build.part(parent, Vector3.new(0.1, 0.1, dir.Magnitude), CFrame.lookAt((a + b) / 2, b), C.WoodDark, { collide = false, smooth = true, name = "String" })
	for i = 1, n - 1 do
		local p = a + dir * (i / n) - Vector3.new(0, 0.6 + math.sin(i / n * math.pi) * 0.4, 0)
		Build.part(parent, Vector3.new(0.9, 1.1, 0.1), CFrame.lookAt(p, p + dir:Cross(Vector3.yAxis)), FLAG_COLORS[(i % #FLAG_COLORS) + 1], {
			collide = false,
			smooth = true,
			shadow = false,
			name = "PrayerFlag",
		})
	end
end
local prayerFlags = Features.prayerFlags

local function flagPole(parent: Instance, base: Vector3, color: Color3, height: number?)
	local h = height or 8
	Build.onGround(parent, Vector3.new(0.4, h, 0.4), base, C.Metal, { name = "Pole" })
	Build.part(parent, Vector3.new(0.2, 2, 3), CFrame.new(base + Vector3.new(0, h - 1, 1.6)), color, { collide = false, name = "Flag", neon = true })
end

function Features.campfire(parent: Instance, base: Vector3, radius: number)
	local m = Build.model(parent, "Campfire")
	for i = 0, 3 do
		Build.onGround(m, Vector3.new(4, 0.6, 0.8), base, C.WoodDark, nil, i * math.pi / 4)
	end
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Build.onGround(m, Vector3.new(1, 0.8, 1), base + Vector3.new(math.cos(a) * 2.8, 0, math.sin(a) * 2.8), C.RockLight)
	end
	local core = Build.onGround(m, Vector3.new(1, 1, 1), base + Vector3.new(0, 0.4, 0), C.Orange, { neon = true, collide = false, name = "Embers" })
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 9
	fire.Parent = core
	Build.light(core, Color3.fromRGB(255, 170, 90), 22, 2)
	Vitals.registerHeat(base + Vector3.new(0, 2, 0), radius)
	return m
end
local campfire = Features.campfire

function Features.dave(parent: Instance, feet: Vector3, facing: Vector3, title: string?, lines: { string }?)
	local m, parts = Build.figure(parent, "Dave the Sherpa", feet, facing, {
		torso = C.Red,
		legs = C.Navy,
		arms = C.Red,
		head = Color3.fromRGB(204, 142, 105),
	})
	local head = parts.Head
	Build.part(m, Vector3.new(1.3, 0.5, 1.3), head.CFrame * CFrame.new(0, 0.6, 0), C.Gold, { name = "Beanie" })
	Build.part(m, Vector3.new(0.5, 0.5, 0.5), head.CFrame * CFrame.new(0, 1.05, 0), C.White, { name = "Pompom", shape = Enum.PartType.Ball })
	local pp = Build.prompt(parts.Torso, "Talk", title or "Dave the Sherpa", 10)
	pp.Triggered:Connect(function(player)
		local l = lines or Config.DAVE_LINES
		Net.notify(player, "dave", title or "Dave the Sherpa", l[math.random(1, #l)])
	end)
	return m, parts
end
local dave = Features.dave

function Features.cocoa(parent: Instance, base: Vector3)
	local m = Build.model(parent, "HotCocoa")
	local crate = Build.onGround(m, Vector3.new(3, 2, 3), base, C.Wood, { name = "Crate" })
	local mug = Build.part(m, Vector3.new(1, 0.9, 0.9), CFrame.new(base + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), C.Red, {
		name = "Mug",
		shape = Enum.PartType.Cylinder,
	})
	Build.part(m, Vector3.new(0.1, 0.7, 0.7), mug.CFrame * CFrame.new(0.46, 0, 0), Color3.fromRGB(105, 64, 40), { name = "Cocoa", shape = Enum.PartType.Cylinder, collide = false })
	local pp = Build.prompt(crate, "Drink", "Hot Cocoa (refills Thermos)", 9)
	pp.Triggered:Connect(function(player)
		Vitals.drinkCocoa(player, true)
	end)
	return m
end
local cocoa = Features.cocoa

---------------------------------------------------------------------------
-- Yak Express: travel between the three base camps
---------------------------------------------------------------------------
function Features.yakStation(parent: Instance, m: Spec, base: Vector3, facing: Vector3)
	local f = Build.model(parent, "YakExpress")
	local side = facing:Cross(Vector3.yAxis).Unit
	-- the yak
	local cf = CFrame.lookAt(base + side * 6, base + side * 6 + side)
	local fur = Color3.fromRGB(70, 52, 40)
	Build.part(f, Vector3.new(3, 3, 6), cf * CFrame.new(0, 3.5, 0), fur, { name = "YakBody" })
	Build.part(f, Vector3.new(2, 2, 2), cf * CFrame.new(0, 4.2, -3.6), fur, { name = "YakHead" })
	for _, x in { -1.3, 1.3 } do
		Build.part(f, Vector3.new(0.3, 0.3, 1.4), cf * CFrame.new(x, 5.3, -3.6) * CFrame.Angles(0, 0, x * 0.5), C.White, { name = "Horn" })
		for _, z in { -2, 2 } do
			Build.part(f, Vector3.new(0.8, 2, 0.8), cf * CFrame.new(x * 0.8, 1, z), fur, { name = "Leg" })
		end
	end
	Build.part(f, Vector3.new(3.2, 0.6, 3), cf * CFrame.new(0, 5.3, 0.4), C.Red, { name = "Saddle" })
	local board = Build.sign(f, base, facing, "YAK EXPRESS\nTravel between base camps.\n(The yak does not stop.)", 9, 4)
	local post = board:FindFirstChild("Board") :: BasePart
	local order = 0
	for _, dest in Mountains.list do
		if dest.id ~= m.id then
			order += 1
			local action = "Ride to " .. dest.name
			if dest.gate then
				action ..= " (needs " .. dest.gate .. " summit)"
			end
			local pp = Build.prompt(post, action, "Yak Express", 12)
			pp.UIOffset = Vector2.new(0, -60 * (order - 1))
			pp.KeyboardKeyCode = if order == 1 then Enum.KeyCode.E else Enum.KeyCode.F
			pp.Triggered:Connect(function(player)
				Progress.yakTravel(player, dest.id)
			end)
		end
	end
end

---------------------------------------------------------------------------
-- base camp (checkpoint 0)
---------------------------------------------------------------------------
local function buildBaseCamp(world: Instance, m: Spec)
	local f = Build.folder(world, "BaseCamp")
	local c = m.baseCamp
	local toMountain = Vector3.new(-1, 0, 0)
	Progress.registerCheckpoint(m.id, 0, CFrame.lookAt(c, c + toMountain), nil)

	if m.id == "Everest" then
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "BaseCampSpawn"
		spawn.Anchored = true
		spawn.Size = Vector3.new(10, 1, 10)
		spawn.CFrame = CFrame.lookAt(c + Vector3.new(0, 0.5, 0), c + Vector3.new(0, 0.5, 0) + toMountain)
		spawn.Color = C.Gold
		spawn.TopSurface = Enum.SurfaceType.Studs
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Parent = f
	else
		Build.onGround(f, Vector3.new(10, 0.6, 10), c, C.Gold, { name = "ArrivalPad" })
	end

	campfire(f, c + Vector3.new(-14, 0, 22), 18)
	for i, off in { Vector3.new(-4, 0, 34), Vector3.new(6, 0, 34), Vector3.new(16, 0, 30) } do
		Build.tent(f, CFrame.lookAt(c + off, c + Vector3.new(-14, 0, 22)), FLAG_COLORS[(i % #FLAG_COLORS) + 1])
	end
	dave(f, c + Vector3.new(-20, 0, 16), Vector3.new(1, 0, 0))
	cocoa(f, c + Vector3.new(-6, 0, 18))
	Features.yakStation(f, m, c + Vector3.new(14, 0, -30), Vector3.new(-1, 0, 0))

	-- a gear rack in case you somehow lost your kit
	local rack = Build.onGround(f, Vector3.new(4, 3, 8), c + Vector3.new(-18, 0, -16), C.Wood, { name = "GearRack" })
	local top = rack.Position + Vector3.new(0, 1.5, 0)
	Build.part(f, Vector3.new(0.4, 0.4, 8.4), CFrame.new(top + Vector3.new(-1.6, 5.2, 0)), C.WoodDark, { name = "RackBar" })
	for _, z in { -3.9, 3.9 } do
		Build.part(f, Vector3.new(0.4, 5.4, 0.4), CFrame.new(top + Vector3.new(-1.6, 2.5, z)), C.WoodDark, { name = "RackPost" })
	end
	Models.display("Ice Pick", f, CFrame.new(top + Vector3.new(0, 1.9, -2.6)))
	Models.display("Ladder", f, CFrame.new(top + Vector3.new(0, 2.4, -0.2)))
	Models.display("Tent", f, CFrame.new(top + Vector3.new(0, 1.45, 2.6)))
	local pp = Build.prompt(rack, "Restock Gear", "Gear Rack", 10)
	pp.Triggered:Connect(function(player)
		Progress.restockGear(player)
	end)

	local blurb = if m.id == "Fuji" then "The 'easy' one.\n(It is not easy.)"
		elseif m.id == "K2" then "THE SAVAGE MOUNTAIN.\nThree camps. That's it.\nGood luck."
		else "Population: you + 1 confused yak"
	Build.sign(f, c + Vector3.new(-12, 0, 0), Vector3.new(1, 0, 0), string.format("%s\n%d m\n%s", string.upper(m.baseName), m.baseAlt, blurb), 12, 5)
	Build.sign(f, c + Vector3.new(-6, 0, -10), Vector3.new(1, 0, 0), "NO JUMPING. NO TRAIL.\nICE PICK: walk into any rock face.\nLADDER: click facing a wall.", 11, 4.4)
	Build.sign(f, c + Vector3.new(-30, 0, -40), Vector3.new(1, 0, 0), "Checkpoints: Low Camp, Halfway Camp, High Camp.\nThat's all of them. Pace yourself.", 11, 3.6)
	Build.onGround(f, Vector3.new(0.5, 8, 0.5), c + Vector3.new(-24, 0, -20), C.WoodDark)
	Build.onGround(f, Vector3.new(0.5, 8, 0.5), c + Vector3.new(-24, 0, 40), C.WoodDark)
	prayerFlags(f, c + Vector3.new(-24, 8, -20), c + Vector3.new(-24, 8, 40))
	return f
end

---------------------------------------------------------------------------
-- the three camps (checkpoints 1-3), carved into the mountainside
---------------------------------------------------------------------------
local CAMP_JOKES = {
	[1] = "Your legs already hate you.\nThis is only the beginning.",
	[2] = "HALFWAY! Ish.\nThe top half is worse.",
	[3] = "Last stop before the top.\nNo refunds beyond this point.",
}

local function buildCamp(world: Instance, m: Spec, index: number)
	local pad = Terrain.pad(m, "CP" .. index)
	local f = Build.folder(world, "Camp" .. index)
	local c, n, tan = pad.center, pad.n, pad.tan
	local name = Mountains.CHECKPOINT_NAMES[index]
	-- checkpoint pad + prayer flags
	local base = c + n * 6
	Build.onGround(f, Vector3.new(8, 0.4, 8), base, C.Gold, { name = "CheckpointPad" })
	Build.onGround(f, Vector3.new(0.4, 7, 0.4), base + tan * 4.5, C.WoodDark)
	Build.onGround(f, Vector3.new(0.4, 7, 0.4), base - tan * 4.5, C.WoodDark)
	prayerFlags(f, base + tan * 4.5 + Vector3.new(0, 7, 0), base - tan * 4.5 + Vector3.new(0, 7, 0))
	local trigger = Build.part(f, Vector3.new(30, 8, 30), CFrame.new(c + Vector3.new(0, 4, 0)), C.White, { transparency = 1, collide = false, touch = true, name = "Trigger" })
	Progress.registerCheckpoint(m.id, index, CFrame.lookAt(base, base - n), trigger)
	-- camp
	campfire(f, c - n * 4 + tan * 5, 14)
	Build.tent(f, CFrame.lookAt(c - n * 8 - tan * 7, c - n * 4 + tan * 5), FLAG_COLORS[(index % #FLAG_COLORS) + 1])
	cocoa(f, c - n * 2 - tan * 9)
	if index == 2 then
		dave(f, c + tan * 9, -tan)
	end
	Build.sign(f, c + n * 12 + tan * 9, n, string.format("%s\n%s - %d m\n%s", string.upper(name), m.name, m.altitude(c.Y), CAMP_JOKES[index]), 9, 4)
end

---------------------------------------------------------------------------
-- summit
---------------------------------------------------------------------------
local STONE_COLORS = {
	Fuji = Color3.fromRGB(255, 120, 170),
	Everest = Color3.fromRGB(110, 200, 255),
	K2 = Color3.fromRGB(190, 120, 255),
}
Features.STONE_COLORS = STONE_COLORS

local function buildSummit(world: Instance, m: Spec)
	local f = Build.folder(world, "Summit")
	local c = Terrain.summit(m)
	local half = Terrain.PAD_HALF
	local n, tan = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
	Progress.registerSummit(m.id, c, CFrame.lookAt(c + n * (half - 4), c))

	if m.id == "Fuji" then
		local red = Color3.fromRGB(200, 40, 30)
		local g = c - tan * 6
		for _, s in { -4, 4 } do
			Build.onGround(f, Vector3.new(1.2, 10, 1.2), g + n * s, red, { name = "ToriiPost" })
		end
		Build.part(f, Vector3.new(12, 1, 1.4), CFrame.new(g + Vector3.new(0, 10.5, 0)), C.Black, { name = "ToriiTop" })
		Build.part(f, Vector3.new(10, 0.8, 1), CFrame.new(g + Vector3.new(0, 8.5, 0)), red, { name = "ToriiBeam" })
	else
		Build.onGround(f, Vector3.new(0.8, 18, 0.8), c, C.Metal, { name = "SummitPole" })
		local flagColor = if m.id == "K2" then C.Black else C.Red
		local flag = Build.part(f, Vector3.new(0.3, 4, 7), CFrame.new(c + Vector3.new(0, 16, 3.6)), flagColor, { name = "SummitFlag", neon = m.id ~= "K2" })
		Build.label(flag, if m.id == "K2" then "YOU SURVIVED" else "YOU MADE IT", Enum.NormalId.Right)
		Build.label(flag, if m.id == "K2" then "YOU SURVIVED" else "YOU MADE IT", Enum.NormalId.Left)
		local cr = half - 2
		for _, corner in { Vector3.new(cr, 0, cr), Vector3.new(-cr, 0, cr), Vector3.new(cr, 0, -cr), Vector3.new(-cr, 0, -cr) } do
			Build.onGround(f, Vector3.new(0.4, 4, 0.4), c + corner, C.WoodDark)
			prayerFlags(f, c + Vector3.new(0, 14, 0), c + corner + Vector3.new(0, 4, 0))
		end
	end

	Build.sign(f, c - n * 6 + tan * 6, n, string.format("TOP OF %s\n%s m\nPlease do not jump.\n(You can't.)", string.upper(m.name), tostring(m.summitAlt)), 10, 5)

	-- the Summit Stone: one of three keys to the final mystery
	local stoneCol = STONE_COLORS[m.id]
	local pedestal = Build.onGround(f, Vector3.new(3, 3, 3), c + tan * 5 + n * 3, C.RockDark, { name = "StonePedestal", studSides = true })
	local stone = Build.part(f, Vector3.new(1.6, 2.4, 1.6), CFrame.new(pedestal.Position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.rad(45), math.rad(15)), stoneCol, {
		name = "SummitStone",
		neon = true,
		collide = false,
	})
	Build.light(stone, stoneCol, 16, 3)
	local spp = Build.prompt(pedestal, "Take the Summit Stone", m.name .. " Summit Stone", 10)
	spp.Triggered:Connect(function(player)
		Progress.takeStone(player, m.id)
	end)

	local zone = Build.onGround(f, Vector3.new(half * 2 - 2, 12, half * 2 - 2), c, C.White, { name = "SummitZone", transparency = 1, collide = false, touch = true })
	zone.Touched:Connect(function(hit)
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if player then
			Progress.summit(player, m.id)
		end
	end)

	local sled = Build.model(f, "EmergencySled")
	local sp = c + tan * 9 - n * 2
	local deck = Build.onGround(sled, Vector3.new(3, 0.6, 6), sp, C.Red, { name = "Sled" })
	Build.onGround(sled, Vector3.new(0.3, 0.4, 6.6), sp + Vector3.new(1.4, -0.1, 0), C.Metal)
	Build.onGround(sled, Vector3.new(0.3, 0.4, 6.6), sp + Vector3.new(-1.4, -0.1, 0), C.Metal)
	local pp = Build.prompt(deck, "Sled Down!", "Emergency Sled", 10)
	pp.Triggered:Connect(function(player)
		Progress.sledDown(player)
	end)

	dave(f, c + n * 5 - tan * 8, -tan, "Summit Dave")
	campfire(f, c - tan * 9 + n * 6, 12)
end

---------------------------------------------------------------------------

function Features.build(parent: Instance, m: Spec)
	buildBaseCamp(parent, m)
	for i = 1, 3 do
		buildCamp(parent, m, i)
	end
	buildSummit(parent, m)
	local _ = CollectionService
	local _t = Tools
end

return Features
