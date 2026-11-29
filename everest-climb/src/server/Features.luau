-- Features: everything on the main trail of a mountain — its base camp, the
-- ascents (ramps, fixed ladders, ladder markers, ice walls), crevasses
-- (ladder bridges and rope crossings), checkpoints, camps, tool pickups,
-- funny signs, the Yak Express and the summit (with its Summit Stone).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Layout = require(script.Parent.Layout)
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

local function pickup(parent: Instance, base: Vector3, facing: Vector3, toolName: string, blurb: string)
	local m = Build.model(parent, "Pickup_" .. toolName)
	local ped = Build.onGround(m, Vector3.new(4, 3, 4), base, C.Wood, { name = "Rack" })
	local glow = Build.onGround(m, Vector3.new(3, 0.2, 3), base + Vector3.new(0, 3, 0), C.Gold, { neon = true, name = "Glow" })
	Build.light(glow, C.Gold, 10, 1)
	local disp = base + Vector3.new(0, 4.6, 0)
	if toolName == "Ladder" then
		for _, x in { -0.7, 0.7 } do
			Build.part(m, Vector3.new(0.3, 3, 0.3), CFrame.new(disp + Vector3.new(x, 0, 0)), C.Metal)
		end
		for y = -1, 1 do
			Build.part(m, Vector3.new(1.4, 0.2, 0.2), CFrame.new(disp + Vector3.new(0, y, 0)), C.Metal)
		end
	elseif toolName == "Rope" then
		Build.part(m, Vector3.new(0.7, 2, 2), CFrame.new(disp) * CFrame.Angles(0, 0, math.rad(90)), C.Orange, { shape = Enum.PartType.Cylinder })
	else
		Build.part(m, Vector3.new(0.4, 3, 0.4), CFrame.new(disp), C.WoodDark)
		Build.part(m, Vector3.new(0.3, 0.4, 2), CFrame.new(disp + Vector3.new(0, 1.4, -0.5)), C.Metal)
	end
	Build.sign(m, base + facing.Unit * 3.5 + facing:Cross(Vector3.yAxis).Unit * 4, facing, toolName:upper() .. "\n" .. blurb, 7, 3.4)
	local pp = Build.prompt(ped, "Take " .. toolName, toolName, 10)
	pp.Triggered:Connect(function(player)
		if Tools.give(player, toolName) then
			Net.notify(player, "toast", "GOT THE " .. toolName:upper() .. "!", blurb)
		end
	end)
	return m
end
Features.pickup = pickup

local function checkpointPad(parent: Instance, m: Spec, index: number, base: Vector3, facing: Vector3)
	local model = Build.model(parent, "Checkpoint" .. index)
	Build.onGround(model, Vector3.new(8, 0.4, 8), base, C.Gold, { name = "Pad" })
	local side = facing:Cross(Vector3.yAxis).Unit
	local a = base + side * 4.5
	local b = base - side * 4.5
	Build.onGround(model, Vector3.new(0.4, 7, 0.4), a, C.WoodDark)
	Build.onGround(model, Vector3.new(0.4, 7, 0.4), b, C.WoodDark)
	prayerFlags(model, a + Vector3.new(0, 7, 0), b + Vector3.new(0, 7, 0))
	local trigger = Build.onGround(model, Vector3.new(8, 6, 8), base, C.White, { transparency = 1, collide = false, touch = true, name = "Trigger" })
	Progress.registerCheckpoint(m.id, index, CFrame.lookAt(base, base + facing), trigger)
end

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
-- base camps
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

	if m.pickups[-1] then
		pickup(f, c + Vector3.new(-18, 0, -16), Vector3.new(1, 0, 0), m.pickups[-1], "Mike's Ladder Rental. FREE! (Mike is frozen.) Click near orange flags.")
	end

	local alt = m.baseAlt
	local title = string.upper(m.zones[-1])
	local blurb = if m.id == "Fuji" then "The friendly mountain.\nGreat for beginners!"
		elseif m.id == "K2" then "THE SAVAGE MOUNTAIN.\nFew camps. Bring a tent.\nGood luck."
		else "Population: you + 1 confused yak"
	Build.sign(f, c + Vector3.new(-12, 0, 0), Vector3.new(1, 0, 0), string.format("%s\n%d m\n%s", title, alt, blurb), 12, 5)
	Build.sign(f, c + Vector3.new(-6, 0, -10), Vector3.new(1, 0, 0), "NO JUMPING.\nNot even a little hop. We checked.\nUse your TOOLS!", 10, 4)
	Build.onGround(f, Vector3.new(0.5, 8, 0.5), c + Vector3.new(-24, 0, -20), C.WoodDark)
	Build.onGround(f, Vector3.new(0.5, 8, 0.5), c + Vector3.new(-24, 0, 40), C.WoodDark)
	prayerFlags(f, c + Vector3.new(-24, 8, -20), c + Vector3.new(-24, 8, 40))
	return f
end

---------------------------------------------------------------------------
-- ascents (terrace k -> k+1)
---------------------------------------------------------------------------
local function truss(parent: Instance, m: Spec, k: number, color: Color3?): TrussPart
	local _, _, n = Layout.frame(Layout.B(k))
	local Rw = Layout.inner(m, k)
	local dh = m.H(k + 1) - m.H(k)
	local h = dh + 2
	local p = m.center + n * (Rw + 1)
	local t = Instance.new("TrussPart")
	t.Name = "Ladder"
	t.Anchored = true
	t.Size = Vector3.new(2, h, 2)
	t.CFrame = CFrame.new(p.X, m.H(k) + h / 2, p.Z)
	t.Color = color or C.Metal
	t:SetAttribute("Normal", n)
	CollectionService:AddTag(t, "ClimbWall")
	t.Parent = parent
	return t
end

local function buildAscent(world: Instance, m: Spec, k: number)
	local f = Build.folder(world, "Ascent" .. k)
	local kind = m.ascent[k]
	local B = Layout.B(k)
	local _, _, n, tan = Layout.frame(B)
	local Rw = Layout.inner(m, k)
	local y0, y1 = m.H(k), m.H(k + 1)
	local dh = y1 - y0
	local wall = Vector3.new(m.center.X + n.X * Rw, y0, m.center.Z + n.Z * Rw)
	local signSpot = wall + n * 9 - tan * 9

	if kind == "ramp" then
		local L = Layout.rampLength(m, k)
		local center = wall + n * 5 - tan * (L / 2) + Vector3.new(0, dh / 2, 0)
		Build.part(f, Vector3.new(10, dh, L), CFrame.lookAt(center, center - tan), m.slab(math.max(k, 0)), { class = "WedgePart", name = "Ramp", studSides = true })
		local landing = wall + n * 5 + tan * 3 + Vector3.new(0, dh / 2, 0)
		local size = if math.abs(n.X) > 0.5 then Vector3.new(10, dh, 6) else Vector3.new(6, dh, 10)
		Build.part(f, size, CFrame.new(landing), m.rock(k + 1), { name = "Landing", studSides = true })
		Build.part(f, Vector3.new(size.X, 0.6, size.Z), CFrame.new(landing + Vector3.new(0, dh / 2 + 0.3, 0)), C.Snow, { name = "LandingSnow" })
		signSpot = wall + n * 13 - tan * (L + 4)
		Build.sign(f, signSpot, -tan, "RAMP!\nWalk up. Yes, just walk.\nWhat a time to be alive.", 8, 3.4)
	elseif kind == "truss" then
		truss(f, m, k)
		Build.sign(f, signSpot, -tan, "FIXED LADDER\nWalk into it and hold W to climb.", 8, 3)
	elseif kind == "ladder" then
		local padPos = wall + n * 3
		local pad = Build.onGround(f, Vector3.new(5, 0.4, 5), padPos, C.Orange, { name = "LadderMarker", neon = true, tag = "LadderMarker" })
		flagPole(f, padPos + tan * 3, C.Orange, 9)
		flagPole(f, padPos - tan * 3, C.Orange, 9)
		Tools.registerLadderMarker(pad, function()
			return truss(world, m, k, C.Orange)
		end)
		Build.sign(f, signSpot, -tan, "LADDER MARKER\nEquip your LADDER and click here.", 9, 3.2)
	elseif kind == "ice" then
		local center = wall + n * 0.75 + Vector3.new(0, dh / 2, 0)
		local size = if math.abs(n.X) > 0.5 then Vector3.new(1.5, dh, 12) else Vector3.new(12, dh, 1.5)
		local ice = Build.part(f, size, CFrame.new(center), C.Ice, { name = "IceWall", tag = "IceWall", transparency = 0.1, reflectance = 0.15, studSides = true })
		ice:SetAttribute("Normal", n)
		CollectionService:AddTag(ice, "ClimbWall")
		for i = 1, 5 do
			local y = i * dh / 6
			local off = (if i % 2 == 0 then 3 else -3)
			Build.part(f, Vector3.new(0.6, 0.6, 0.6), CFrame.new(wall + n * 1.6 + tan * off + Vector3.new(0, y, 0)), C.IceDeep, { name = "Crack", collide = false, smooth = true })
		end
		Build.sign(f, signSpot, -tan, "BLUE ICE\nEquip your ICE AXE and walk into it.\nTired? Pitch your TENT on the wall!", 9, 3.8)
	end

	-- the K2 permit gate: a fence around the very first climb
	if k == -1 and m.gate then
		local gate = Build.model(f, "PermitGate")
		local col = Color3.fromRGB(120, 90, 60)
		local function fence(center: Vector3, alongTan: number, alongN: number)
			local size = if math.abs(n.X) > 0.5 then Vector3.new(alongN, 14, alongTan) else Vector3.new(alongTan, 14, alongN)
			return Build.onGround(gate, size, center, col, { name = "Fence", studSides = true })
		end
		fence(wall + n * 8 + tan * 8, 1, 16)
		fence(wall + n * 8 - tan * 8, 1, 16)
		local front = fence(wall + n * 16, 17, 1)
		front.Name = "PermitDoor"
		front.Color = C.Red
		CollectionService:AddTag(front, "PermitGate")
		front:SetAttribute("Needs", m.gate)
		local label = Build.part(gate, Vector3.new(10, 4, 0.3), CFrame.lookAt(wall + n * 16.8 + Vector3.new(0, 9, 0), wall + n * 30 + Vector3.new(0, 9, 0)), C.White, {
			name = "PermitSign",
			collide = false,
		})
		Build.label(label, "K2 CLIMBING PERMIT REQUIRED\nSummit Everest first.", Enum.NormalId.Front, { color = C.Red })
		local pp = Build.prompt(front, "Show Permit", "Ranger Gate", 10)
		pp.Triggered:Connect(function(player)
			if Progress.summitsOn(player, m.gate :: string) > 0 then
				Net.notify(player, "toast", "PERMIT ACCEPTED", "The gate opens for you. The ranger mutters 'nice knowing you'.")
			else
				Net.notify(player, "danger", "NO PERMIT", "The ranger says: 'Summit Everest first. K2 is not for tourists.'")
			end
		end)
	end

	local nextK = k + 1
	if nextK <= m.LAST then
		local arrive = Vector3.new(m.center.X + n.X * (Rw - 5), y1, m.center.Z + n.Z * (Rw - 5))
		checkpointPad(f, m, nextK + 1, arrive, tan)
	end
end

---------------------------------------------------------------------------
-- crevasses
---------------------------------------------------------------------------
local function buildCrevasse(world: Instance, m: Spec, k: number)
	local kind = m.crevasse[k]
	if not kind then
		return
	end
	local f = Build.folder(world, "Crevasse" .. k)
	local tc = Layout.A(k) + 0.5
	local _, _, n, tan = Layout.frame(tc)
	local mid = Layout.mid(m, k)
	local w = Layout.width(m, k)
	local W = Config.CREVASSE_WIDTH
	local y = m.H(k)
	local center = Vector3.new(m.center.X + n.X * mid, y, m.center.Z + n.Z * mid)

	local size = if math.abs(n.X) > 0.5 then Vector3.new(w, 4, W) else Vector3.new(W, 4, w)
	local abyss = Build.part(f, size, CFrame.new(center - Vector3.new(0, Config.SLAB - 2, 0)), C.Abyss, {
		name = "CrevasseBottom",
		collide = false,
		touch = true,
	})
	Progress.registerHazard(abyss)
	for _, s in { -W / 2 - 0.5, W / 2 + 0.5 } do
		local rim = if math.abs(n.X) > 0.5 then Vector3.new(w, 0.2, 1) else Vector3.new(1, 0.2, w)
		Build.part(f, rim, CFrame.new(center + tan * s + Vector3.new(0, 0.1, 0)), C.Ice, { collide = false, smooth = true, name = "Rim" })
	end

	if kind == "bridge" then
		local padPos = center - tan * (W / 2 + 3)
		local pad = Build.onGround(f, Vector3.new(4, 0.4, 4), padPos, C.Orange, { name = "LadderMarker", neon = true, tag = "LadderMarker" })
		flagPole(f, padPos + n * 4, C.Orange, 7)
		flagPole(f, padPos - n * 4, C.Orange, 7)
		Tools.registerLadderMarker(pad, function()
			local model = Build.model(world, "LadderBridge")
			local len = W + 6
			local deck = if math.abs(n.X) > 0.5 then Vector3.new(4, 0.6, len) else Vector3.new(len, 0.6, 4)
			Build.part(model, deck, CFrame.new(center - Vector3.new(0, 0.3, 0)), C.Metal, { name = "Deck" })
			for _, sd in { -2.2, 2.2 } do
				local rail = if math.abs(n.X) > 0.5 then Vector3.new(0.4, 0.4, len) else Vector3.new(len, 0.4, 0.4)
				Build.part(model, rail, CFrame.new(center + n * sd + Vector3.new(0, 0.2, 0)), C.Orange, { name = "Rail" })
			end
			return model
		end)
		Build.sign(f, padPos - tan * 6 + n * (w / 2 - 3), -tan, "CREVASSE!\nEquip LADDER, click the orange marker, walk across.", 9, 3.4)
	else
		local postA = Build.onGround(f, Vector3.new(1, 5, 1), center - tan * (W / 2 + 2) + n * 2, C.WoodDark, { name = "RopePost", tag = "RopePost" })
		local postB = Build.onGround(f, Vector3.new(1, 5, 1), center + tan * (W / 2 + 2) + n * 2, C.WoodDark, { name = "RopePost", tag = "RopePost" })
		for _, post in { postA, postB } do
			Build.part(f, Vector3.new(1.2, 0.8, 1.2), CFrame.new(post.Position + Vector3.new(0, 2.9, 0)), C.Orange, { name = "PostTop", neon = true })
		end
		local hang = Vector3.new(0, 3, 0)
		Tools.registerRope(postA, postB, center - tan * (W / 2 + 1) + n * 2 + hang, center + tan * (W / 2 + 1) + n * 2 + hang)
		Build.sign(f, center - tan * (W / 2 + 7) - n * (w / 2 - 4), -tan, "ROPE CROSSING\nEquip ROPE, click the post, then press E to cross.", 9, 3.4)
	end
end

---------------------------------------------------------------------------
-- barriers stop you walking the short way round (and hide the secrets)
---------------------------------------------------------------------------
local function buildBarrier(world: Instance, m: Spec, k: number)
	local f = Build.folder(world, "Barrier" .. k)
	local rng = Random.new(77 + k)
	local t = Layout.A(k) - 0.045
	local j, u, n, tan = Layout.frame(t)
	local inner, outer = Layout.inner(m, k), Layout.outer(m, k)
	local s = u * Layout.mid(m, k)
	local depth = outer + 1 - inner
	local base = Layout.strip(m, k, j, s, (inner + outer + 1) / 2)
	local size = if math.abs(n.X) > 0.5 then Vector3.new(depth, 22, 6) else Vector3.new(6, 22, depth)
	local col = m.rock(k + 1)
	Build.onGround(f, size, base, col, { name = "Barrier", studSides = true })
	for _ = 1, 5 do
		local r = rng:NextNumber(inner + 2, outer - 2)
		local chunk = Vector3.new(rng:NextNumber(3, 6), rng:NextNumber(2, 6), rng:NextNumber(3, 6))
		Build.onGround(f, chunk, Layout.strip(m, k, j, s + rng:NextNumber(-1, 1), r, 22), col:Lerp(C.RockDark, 0.3), { studSides = true })
	end
	Build.sign(f, Layout.strip(m, k, j, s + 6, inner + 3), tan, "NOPE.\nThe mountain is the OTHER way.", 7, 3)
	Build.sign(f, Layout.strip(m, k, j, s - 6, inner + 3), -tan, "You found the back of a rock.\nAchievement unlocked: CURIOSITY", 7, 3.4)
end

-- a warning sign + crumbled rubble at K2's narrow ledges
local function buildNarrow(world: Instance, m: Spec, k: number)
	if not Layout.hasNarrow(m, k) then
		return
	end
	local f = Build.folder(world, "Narrow" .. k)
	local t = Layout.A(k) + Layout.NARROW_T
	local j, u, n, tan = Layout.frame(t)
	local s = u * Layout.mid(m, k)
	local inner = Layout.inner(m, k)
	Build.sign(f, Layout.strip(m, k, j, s - Layout.NARROW_LEN / 2 - 6, inner + 3), -tan, "NARROW LEDGE\nHug the wall. Stand still in gusts.", 8, 3)
	local rng = Random.new(k * 13)
	for _ = 1, 4 do
		local rr = inner + Layout.NARROW_KEEP + rng:NextNumber(-0.5, 0.5)
		Build.part(f, Vector3.new(1.5, 1, 1.5), CFrame.new(Layout.strip(m, k, j, s + rng:NextNumber(-12, 12), rr, -0.5)) * CFrame.Angles(rng:NextNumber(), rng:NextNumber(), 0), m.rock(k), {
			name = "Crumble",
			collide = false,
		})
	end
	local _ = n
end

---------------------------------------------------------------------------
-- camps & pickups
---------------------------------------------------------------------------
local function buildCamp(world: Instance, m: Spec, k: number, name: string)
	local f = Build.folder(world, "Camp" .. k)
	local t = Layout.A(k) + 0.06
	local c, n, tan = Layout.point(m, k, t, Layout.mid(m, k))
	campfire(f, c, 16)
	Build.tent(f, CFrame.lookAt(c + tan * 9, c), FLAG_COLORS[(k % #FLAG_COLORS) + 1])
	dave(f, c - tan * 5 + n * 3, tan)
	cocoa(f, c - n * 4 + tan * 4)
	Build.sign(f, c - tan * 11 - n * 2, -tan, string.format("%s\n%d m\nFire = warm. Cocoa = warmer.", name:upper(), m.altitude(m.H(k))), 8, 3.6)
end

local function buildPickup(world: Instance, m: Spec, k: number, tool: string)
	local f = Build.folder(world, "Pickup" .. k)
	local t = Layout.A(k) + 0.1
	local c, _, tan = Layout.point(m, k, t, Layout.mid(m, k) - 1)
	local blurb = if tool == "Rope" then "Click near rope posts to string a rope over gaps."
		elseif tool == "Ice Axe" then "Walk into BLUE ICE while holding it to climb."
		else "Click near orange flags."
	pickup(f, c, -tan, tool, blurb)
end

local TRAIL_SIGNS: { [string]: { [number]: { string } } } = {
	Everest = {
		[0] = { "KHUMBU ICEFALL\nLadders go over crevasses. You go over ladders.", "Is it cold or is it just you?\n(It's cold.)" },
		[1] = { "Oxygen: not included.\nBatteries: not included.\nYou: included." },
		[2] = { "WESTERN CWM\nPronounced 'koom'.\nNobody knows why.", "Halfway! (Not really.)" },
		[3] = { "CAUTION: YETI CROSSING\n(allegedly)" },
		[4] = { "LHOTSE FACE\nIt's a face. It's very steep. It's not smiling." },
		[5] = { "YELLOW BAND\nThe rocks are yellow. Please don't ask why." },
		[6] = { "Almost there!\nYour legs have filed a complaint." },
		[7] = { "THE BALCONY\nGreat view. No railings. Good luck!" },
		[8] = { "THE STEP\nOne small step for man.\nOne big ladder for you." },
	},
	Fuji = {
		[0] = { "LAVA FIELDS\nThe lava is cold. Probably.", "Fuji tip: the view is better\nfrom the top. Go figure." },
		[2] = { "7TH STATION\nVending machines: 0\nDisappointment: 1" },
		[4] = { "9TH STATION\nOne more! You got this!" },
	},
	K2 = {
		[0] = { "K2: THE SAVAGE MOUNTAIN\nNo refunds.", "Falling ice ahead.\nThe ice does not apologize." },
		[3] = { "HOUSE'S CHIMNEY\nNo Santa. We checked." },
		[5] = { "BLACK PYRAMID\nIt's black. It's a pyramid.\nIt hates you." },
		[8] = { "WINDY LEDGES\nStand still in gusts\nor go for a little flight." },
		[12] = { "THE BOTTLENECK\nDon't look up.\nThe seracs are looking down." },
		[15] = { "FINAL RIDGE\nYou are insane.\nKeep going." },
	},
}

local function buildTrailSigns(world: Instance, m: Spec, k: number)
	local list = TRAIL_SIGNS[m.id] and TRAIL_SIGNS[m.id][k]
	if not list then
		return
	end
	local f = Build.folder(world, "Signs" .. k)
	for i, text in list do
		local t = Layout.A(k) + 0.2 + (i - 1) * 0.4
		local p, _, tan = Layout.point(m, k, t, Layout.outer(m, k) - 3)
		Build.sign(f, p, -tan, text, 8, 3.6)
	end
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
	local y = m.SUMMIT_Y
	local c = Vector3.new(m.center.X, y, m.center.Z)
	local half = m.R[m.SUMMIT]
	local B = Layout.B(m.LAST)
	local _, _, n, tan = Layout.frame(B)
	Progress.registerSummit(m.id, c, CFrame.lookAt(c + n * (half - 4), c))

	if m.id == "Fuji" then
		-- torii gate and a tiny shrine on the crater rim
		local red = Color3.fromRGB(200, 40, 30)
		local g = c - tan * 6
		for _, s in { -4, 4 } do
			Build.onGround(f, Vector3.new(1.2, 10, 1.2), g + n * s, red, { name = "ToriiPost" })
		end
		local beam = if math.abs(n.X) > 0.5 then Vector3.new(12, 1, 1.4) else Vector3.new(1.4, 1, 12)
		Build.part(f, beam, CFrame.new(g + Vector3.new(0, 10.5, 0)), C.Black, { name = "ToriiTop" })
		local beam2 = if math.abs(n.X) > 0.5 then Vector3.new(10, 0.8, 1) else Vector3.new(1, 0.8, 10)
		Build.part(f, beam2, CFrame.new(g + Vector3.new(0, 8.5, 0)), red, { name = "ToriiBeam" })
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

	-- summit zone
	local zone = Build.onGround(f, Vector3.new(half * 2 - 2, 12, half * 2 - 2), c, C.White, { name = "SummitZone", transparency = 1, collide = false, touch = true })
	zone.Touched:Connect(function(hit)
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if player then
			Progress.summit(player, m.id)
		end
	end)

	-- the express sled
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
	local world = parent
	buildBaseCamp(world, m)
	for k = -1, m.LAST do
		buildAscent(world, m, k)
	end
	for k = 0, m.LAST do
		buildCrevasse(world, m, k)
		buildBarrier(world, m, k)
		buildNarrow(world, m, k)
		buildTrailSigns(world, m, k)
		local camp = m.camps[k]
		if camp then
			buildCamp(world, m, k, camp)
		end
		local tool = m.pickups[k]
		if tool then
			buildPickup(world, m, k, tool)
		end
	end
	buildSummit(world, m)
end

return Features
