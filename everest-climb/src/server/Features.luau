-- Features: everything on the main trail — base camp, ascents (ramps,
-- fixed ladders, ladder markers, ice walls), crevasses (ladder bridges and
-- rope crossings), checkpoints, camps, tool pickups, funny signs and the summit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Layout = require(script.Parent.Layout)
local Mountain = require(script.Parent.Mountain)
local Progress = require(script.Parent.Progress)
local Tools = require(script.Parent.Tools)
local Cold = require(script.Parent.Cold)
local Net = require(script.Parent.Net)

local C = Build.Colors
local Features = {}

local world: Instance

local FLAG_COLORS = {
	Color3.fromRGB(13, 105, 172),
	Color3.fromRGB(242, 243, 243),
	Color3.fromRGB(196, 40, 28),
	Color3.fromRGB(75, 151, 75),
	Color3.fromRGB(245, 205, 48),
}

---------------------------------------------------------------------------
-- small builders
---------------------------------------------------------------------------
local function prayerFlags(parent: Instance, a: Vector3, b: Vector3)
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

local function flagPole(parent: Instance, base: Vector3, color: Color3, height: number?)
	local h = height or 8
	Build.onGround(parent, Vector3.new(0.4, h, 0.4), base, C.Metal, { name = "Pole" })
	Build.part(parent, Vector3.new(0.2, 2, 3), CFrame.new(base + Vector3.new(0, h - 1, 1.6)), color, { collide = false, name = "Flag", neon = true })
end

local function campfire(parent: Instance, base: Vector3, radius: number)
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
	Cold.registerHeat(base + Vector3.new(0, 2, 0), radius)
	return m
end

local function dave(parent: Instance, feet: Vector3, facing: Vector3, title: string?)
	local m, parts = Build.figure(parent, "Dave the Sherpa", feet, facing, {
		torso = C.Red,
		legs = C.Navy,
		arms = C.Red,
		head = Color3.fromRGB(204, 142, 105),
	})
	-- beanie with a pompom
	local head = parts.Head
	Build.part(m, Vector3.new(1.3, 0.5, 1.3), head.CFrame * CFrame.new(0, 0.6, 0), C.Gold, { name = "Beanie" })
	Build.part(m, Vector3.new(0.5, 0.5, 0.5), head.CFrame * CFrame.new(0, 1.05, 0), C.White, { name = "Pompom", shape = Enum.PartType.Ball })
	local pp = Build.prompt(parts.Torso, "Talk", title or "Dave the Sherpa", 10)
	pp.Triggered:Connect(function(player)
		local lines = Config.DAVE_LINES
		Net.notify(player, "dave", "Dave the Sherpa", lines[math.random(1, #lines)])
	end)
	return m
end

local function cocoa(parent: Instance, base: Vector3)
	local m = Build.model(parent, "HotCocoa")
	local crate = Build.onGround(m, Vector3.new(3, 2, 3), base, C.Wood, { name = "Crate" })
	local mug = Build.onGround(m, Vector3.new(0.9, 1, 0.9), base + Vector3.new(0, 2, 0), C.Red, { name = "Mug", shape = Enum.PartType.Cylinder })
	mug.CFrame = CFrame.new(base + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	Build.part(m, Vector3.new(0.1, 0.7, 0.7), mug.CFrame * CFrame.new(0.46, 0, 0), Color3.fromRGB(105, 64, 40), { name = "Cocoa", shape = Enum.PartType.Cylinder, collide = false })
	local pp = Build.prompt(crate, "Drink", "Hot Cocoa", 9)
	pp.Triggered:Connect(function(player)
		Cold.drinkCocoa(player)
	end)
	return m
end

local function pickup(parent: Instance, base: Vector3, facing: Vector3, toolName: string, blurb: string)
	local m = Build.model(parent, "Pickup_" .. toolName)
	local ped = Build.onGround(m, Vector3.new(4, 3, 4), base, C.Wood, { name = "Rack" })
	local glow = Build.onGround(m, Vector3.new(3, 0.2, 3), base + Vector3.new(0, 3, 0), C.Gold, { neon = true, name = "Glow" })
	Build.light(glow, C.Gold, 10, 1)
	local disp = base + Vector3.new(0, 4.6, 0)
	if toolName == "Ladder" then
		for x = -0.7, 0.7, 1.4 do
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

local function checkpointPad(parent: Instance, index: number, base: Vector3, facing: Vector3)
	local m = Build.model(parent, "Checkpoint" .. index)
	local pad = Build.onGround(m, Vector3.new(8, 0.4, 8), base, C.Gold, { name = "Pad" })
	local side = facing:Cross(Vector3.yAxis).Unit
	local a = base + side * 4.5
	local b = base - side * 4.5
	Build.onGround(m, Vector3.new(0.4, 7, 0.4), a, C.WoodDark)
	Build.onGround(m, Vector3.new(0.4, 7, 0.4), b, C.WoodDark)
	prayerFlags(m, a + Vector3.new(0, 7, 0), b + Vector3.new(0, 7, 0))
	-- the pad is low, so make a taller invisible trigger that's easy to touch
	local trigger = Build.onGround(m, Vector3.new(8, 6, 8), base, C.White, { transparency = 1, collide = false, touch = true, name = "Trigger" })
	Progress.registerCheckpoint(index, CFrame.lookAt(base, base + facing), trigger)
	return pad
end

---------------------------------------------------------------------------
-- base camp
---------------------------------------------------------------------------
local function buildBaseCamp()
	local f = Build.folder(world, "BaseCamp")
	local c = Mountain.BASE_CAMP
	local toMountain = Vector3.new(-1, 0, 0)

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
	Progress.registerCheckpoint(0, CFrame.lookAt(c, c + toMountain), nil)

	campfire(f, c + Vector3.new(-14, 0, 22), 18)
	for i, off in { Vector3.new(-4, 0, 34), Vector3.new(6, 0, 34), Vector3.new(16, 0, 30), Vector3.new(-14, 0, 38) } do
		local col = FLAG_COLORS[(i % #FLAG_COLORS) + 1]
		Build.tent(f, CFrame.lookAt(c + off, c + Vector3.new(-14, 0, 22)), col)
	end
	dave(f, c + Vector3.new(-20, 0, 16), Vector3.new(1, 0, 0))
	cocoa(f, c + Vector3.new(-6, 0, 18))
	pickup(f, c + Vector3.new(-18, 0, -16), Vector3.new(1, 0, 0), "Ladder", "Mike's Ladder Rental. FREE! (Mike is frozen.) Click near orange flags.")

	Build.sign(f, c + Vector3.new(-12, 0, 0), Vector3.new(1, 0, 0),
		"BASE CAMP\n5,364 m\nPopulation: you + 1 confused yak", 12, 5)
	Build.sign(f, c + Vector3.new(-6, 0, -10), Vector3.new(1, 0, 0),
		"NO JUMPING.\nNot even a little hop. We checked.\nUse your TOOLS!", 10, 4)
	Build.sign(f, c + Vector3.new(-40, 0, -44), Vector3.new(1, 0, 0),
		"THE EASY BIT ->\n(It does not stay easy)", 9, 3.4)
	Build.sign(f, c + Vector3.new(20, 0, 60), Vector3.new(-0.3, 0, -1),
		"LAKE BRR ->\n(totally normal lake)\n(please visit)", 8, 4)
	prayerFlags(f, c + Vector3.new(-24, 8, -20), c + Vector3.new(-24, 8, 40))

	-- prayer flag poles
	Build.onGround(f, Vector3.new(0.5, 8, 0.5), c + Vector3.new(-24, 0, -20), C.WoodDark)
	Build.onGround(f, Vector3.new(0.5, 8, 0.5), c + Vector3.new(-24, 0, 40), C.WoodDark)
end

---------------------------------------------------------------------------
-- ascents (terrace k -> k+1)
---------------------------------------------------------------------------
local function truss(parent: Instance, k: number, color: Color3?): TrussPart
	local _, _, n = Layout.frame(Layout.B(k))
	local Rw = Layout.inner(k)
	local dh = Config.H(k + 1) - Config.H(k)
	local h = dh + 2
	local p = n * (Rw + 1)
	local t = Instance.new("TrussPart")
	t.Name = "Ladder"
	t.Anchored = true
	t.Size = Vector3.new(2, h, 2)
	t.CFrame = CFrame.new(p.X, Config.H(k) + h / 2, p.Z)
	t.Color = color or C.Metal
	t.Parent = parent
	return t
end

local function buildAscent(k: number)
	local f = Build.folder(world, "Ascent" .. k)
	local kind = Config.ASCENT[k]
	local B = Layout.B(k)
	local _, _, n, tan = Layout.frame(B)
	local Rw = Layout.inner(k)
	local y0, y1 = Config.H(k), Config.H(k + 1)
	local dh = y1 - y0
	local wall = Vector3.new(n.X * Rw, y0, n.Z * Rw)
	local signSpot = wall + n * 9 - tan * 9

	if kind == "ramp" then
		local L = Layout.rampLength(k)
		local center = wall + n * 5 - tan * (L / 2) + Vector3.new(0, dh / 2, 0)
		Build.part(f, Vector3.new(10, dh, L), CFrame.lookAt(center, center - tan), C.Snow, { class = "WedgePart", name = "Ramp", studSides = true })
		local landing = wall + n * 5 + tan * 3 + Vector3.new(0, dh / 2, 0)
		local size = if math.abs(n.X) > 0.5 then Vector3.new(10, dh, 6) else Vector3.new(6, dh, 10)
		Build.part(f, size, CFrame.new(landing), Mountain.rockColor(k + 1), { name = "Landing", studSides = true })
		Build.part(f, Vector3.new(size.X, 0.6, size.Z), CFrame.new(landing + Vector3.new(0, dh / 2 + 0.3, 0)), C.Snow, { name = "LandingSnow" })
		signSpot = wall + n * 13 - tan * (L + 4)
		Build.sign(f, signSpot, -tan, "RAMP!\nWalk up. Yes, just walk.\nWhat a time to be alive.", 8, 3.4)
	elseif kind == "truss" then
		truss(f, k)
		Build.sign(f, signSpot, -tan, "FIXED LADDER\nWalk into it and hold W to climb.", 8, 3)
	elseif kind == "ladder" then
		local padPos = wall + n * 3
		local pad = Build.onGround(f, Vector3.new(5, 0.4, 5), padPos, C.Orange, { name = "LadderMarker", neon = true, tag = "LadderMarker" })
		flagPole(f, padPos + tan * 3, C.Orange, 9)
		flagPole(f, padPos - tan * 3, C.Orange, 9)
		Tools.registerLadderMarker(pad, function()
			return truss(world, k, C.Orange)
		end)
		Build.sign(f, signSpot, -tan, "LADDER MARKER\nEquip your LADDER and click here.\n(Free ladder at Base Camp!)", 9, 3.6)
	elseif kind == "ice" then
		local center = wall + n * 0.75 + Vector3.new(0, dh / 2, 0)
		local size = if math.abs(n.X) > 0.5 then Vector3.new(1.5, dh, 12) else Vector3.new(12, dh, 1.5)
		Build.part(f, size, CFrame.new(center), C.Ice, { name = "IceWall", tag = "IceWall", transparency = 0.1, reflectance = 0.15, studSides = true })
		for i = 1, 5 do
			local y = y0 + i * dh / 6
			local off = (if i % 2 == 0 then 3 else -3)
			Build.part(f, Vector3.new(0.6, 0.6, 0.6), CFrame.new(wall + n * 1.6 + tan * off + Vector3.new(0, y - y0, 0)), C.IceDeep, { name = "Crack", collide = false, smooth = true })
		end
		Build.sign(f, signSpot, -tan, "BLUE ICE\nEquip your ICE AXE and walk into the ice to climb.\nLet go of W to hang.", 9, 3.8)
	end

	-- arrival + checkpoint on the next terrace
	local nextK = k + 1
	if nextK <= Config.LAST_TERRACE then
		local arrive = Vector3.new(n.X * (Rw - 5), y1, n.Z * (Rw - 5))
		checkpointPad(f, nextK + 1, arrive, tan)
	end
end

---------------------------------------------------------------------------
-- crevasses
---------------------------------------------------------------------------
local function buildCrevasse(k: number)
	local kind = Config.CREVASSE[k]
	if not kind then
		return
	end
	local f = Build.folder(world, "Crevasse" .. k)
	local tc = Layout.A(k) + 0.5
	local _, _, n, tan = Layout.frame(tc)
	local mid = Layout.mid(k)
	local w = Layout.width(k)
	local W = Config.CREVASSE_WIDTH
	local y = Config.H(k)
	local center = Vector3.new(n.X * mid, y, n.Z * mid)

	local size = if math.abs(n.X) > 0.5 then Vector3.new(w, 4, W) else Vector3.new(W, 4, w)
	local abyss = Build.part(f, size, CFrame.new(center - Vector3.new(0, Config.SLAB - 2, 0)), C.Abyss, {
		name = "CrevasseBottom",
		collide = false,
		touch = true,
		neon = false,
	})
	Progress.registerHazard(abyss)
	-- icy blue rim so the gap is easy to see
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
			local m = Build.model(world, "LadderBridge")
			local len = W + 6
			local deck = if math.abs(n.X) > 0.5 then Vector3.new(4, 0.6, len) else Vector3.new(len, 0.6, 4)
			Build.part(m, deck, CFrame.new(center - Vector3.new(0, 0.3, 0)), C.Metal, { name = "Deck" })
			for _, side in { -2.2, 2.2 } do
				local rail = if math.abs(n.X) > 0.5 then Vector3.new(0.4, 0.4, len) else Vector3.new(len, 0.4, 0.4)
				Build.part(m, rail, CFrame.new(center + n * side + Vector3.new(0, 0.2, 0)), C.Orange, { name = "Rail" })
			end
			return m
		end)
		Build.sign(f, padPos - tan * 6 + n * (w / 2 - 3), -tan, "CREVASSE!\nEquip LADDER, click the orange marker, walk across.\nKhumbu style!", 9, 3.8)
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
-- barriers: stop you walking the short way round (and hide the secrets)
---------------------------------------------------------------------------
local function buildBarrier(k: number)
	local f = Build.folder(world, "Barrier" .. k)
	local rng = Random.new(77 + k)
	local t = Layout.A(k) - 0.045
	local j, u, n, tan = Layout.frame(t)
	local inner, outer = Layout.inner(k), Layout.outer(k)
	local s = u * Layout.mid(k)
	local y = Config.H(k)
	local depth = outer + 1 - inner
	local mid = (inner + outer + 1) / 2
	local base = Layout.strip(k, j, s, mid)
	local size = if math.abs(n.X) > 0.5 then Vector3.new(depth, 22, 6) else Vector3.new(6, 22, depth)
	local col = Mountain.rockColor(k + 1)
	Build.onGround(f, size, base, col, { name = "Barrier", studSides = true })
	for _ = 1, 5 do
		local r = rng:NextNumber(inner + 2, outer - 2)
		local chunk = Vector3.new(rng:NextNumber(3, 6), rng:NextNumber(2, 6), rng:NextNumber(3, 6))
		Build.onGround(f, chunk, Layout.strip(k, j, s + rng:NextNumber(-1, 1), r, 22), col:Lerp(C.RockDark, 0.3), { studSides = true })
	end
	Build.sign(f, Layout.strip(k, j, s + 6, inner + 3), tan, "NOPE.\nThe mountain is the OTHER way.", 7, 3)
	Build.sign(f, Layout.strip(k, j, s - 6, inner + 3), -tan, "You found the back of a rock.\nAchievement unlocked: CURIOSITY", 7, 3.4)
end

---------------------------------------------------------------------------
-- camps & pickups
---------------------------------------------------------------------------
local function buildCamp(k: number, name: string)
	local f = Build.folder(world, "Camp" .. k)
	local t = Layout.A(k) + 0.06
	local c, n, tan = Layout.point(k, t, Layout.mid(k))
	campfire(f, c, 16)
	Build.tent(f, CFrame.lookAt(c + tan * 9, c), FLAG_COLORS[(k % #FLAG_COLORS) + 1])
	dave(f, c - tan * 5 + n * 3, tan)
	cocoa(f, c - n * 4 + tan * 4)
	local alt = Config.altitude(Config.H(k))
	Build.sign(f, c - tan * 11 - n * 2, -tan, string.format("%s\n%d m\nFire = warm. Cocoa = warmer.", name:upper(), alt), 8, 3.6)
end

local function buildPickup(k: number, tool: string)
	local f = Build.folder(world, "Pickup" .. k)
	local t = Layout.A(k) + 0.1
	local c, n, tan = Layout.point(k, t, Layout.mid(k) - 1)
	local blurb = if tool == "Rope" then "Click near rope posts to string a rope over gaps."
		elseif tool == "Ice Axe" then "Walk into BLUE ICE while holding it to climb."
		else "Click near orange flags."
	pickup(f, c, -tan, tool, blurb)
	local _ = n
end

---------------------------------------------------------------------------
-- funny signs along the way
---------------------------------------------------------------------------
local TRAIL_SIGNS: { [number]: { string } } = {
	[0] = { "KHUMBU ICEFALL\nLadders go over crevasses. You go over ladders.", "Is it cold or is it just you?\n(It's cold.)" },
	[1] = { "Oxygen: not included.\nBatteries: not included.\nYou: included." },
	[2] = { "WESTERN CWM\nPronounced 'koom'.\nNobody knows why.", "Halfway! (Not really.)" },
	[3] = { "CAUTION: YETI CROSSING\n(allegedly)" },
	[4] = { "LHOTSE FACE\nIt's a face. It's very steep. It's not smiling." },
	[5] = { "YELLOW BAND\nThe rocks are yellow. Please don't ask why." },
	[6] = { "Almost there!\nYour legs have filed a complaint." },
	[7] = { "THE BALCONY\nGreat view. No railings. Good luck!" },
	[8] = { "THE STEP\nOne small step for man.\nOne big ladder for you." },
}

local function buildTrailSigns(k: number)
	local list = TRAIL_SIGNS[k]
	if not list then
		return
	end
	local f = Build.folder(world, "Signs" .. k)
	for i, text in list do
		local t = Layout.A(k) + 0.2 + (i - 1) * 0.4
		local p, _, tan = Layout.point(k, t, Layout.outer(k) - 3)
		Build.sign(f, p, -tan, text, 8, 3.6)
	end
end

---------------------------------------------------------------------------
-- summit
---------------------------------------------------------------------------
local function buildSummit()
	local f = Build.folder(world, "Summit")
	local y = Config.SUMMIT_Y
	local c = Vector3.new(0, y, 0)
	Progress.setSummitCenter(c)

	-- the arrival point from The Step ladder
	local B = Layout.B(Config.LAST_TERRACE)
	local _, _, n, tan = Layout.frame(B)
	local arrive = c + n * (Config.R[Config.SUMMIT_BLOCK] - 4)
	Progress.registerCheckpoint(10, CFrame.lookAt(arrive, c), nil)

	-- flag
	Build.onGround(f, Vector3.new(0.8, 18, 0.8), c, C.Metal, { name = "SummitPole" })
	local flag = Build.part(f, Vector3.new(0.3, 4, 7), CFrame.new(c + Vector3.new(0, 16, 3.6)), C.Red, { name = "SummitFlag", neon = true })
	Build.label(flag, "YOU MADE IT", Enum.NormalId.Right)
	Build.label(flag, "YOU MADE IT", Enum.NormalId.Left)
	for _, corner in { Vector3.new(14, 0, 14), Vector3.new(-14, 0, 14), Vector3.new(14, 0, -14), Vector3.new(-14, 0, -14) } do
		Build.onGround(f, Vector3.new(0.4, 4, 0.4), c + corner, C.WoodDark)
		prayerFlags(f, c + Vector3.new(0, 14, 0), c + corner + Vector3.new(0, 4, 0))
	end

	Build.sign(f, c - n * 6 + tan * 6, n, "TOP OF THE WORLD\n8,849 m\nPlease do not jump.\n(You can't.)", 10, 5)
	Build.sign(f, c - n * 6 - tan * 6, n, "Summit Selfie Spot\nSay 'Frostbite!'", 7, 3)

	-- tiny summit snowman for scale
	Build.part(f, Vector3.new(3, 3, 3), CFrame.new(c + Vector3.new(-9, 1.5, -9)), C.Snow, { shape = Enum.PartType.Ball })
	Build.part(f, Vector3.new(2.2, 2.2, 2.2), CFrame.new(c + Vector3.new(-9, 3.8, -9)), C.Snow, { shape = Enum.PartType.Ball })

	-- summit zone
	local zone = Build.onGround(f, Vector3.new(30, 12, 30), c, C.White, { name = "SummitZone", transparency = 1, collide = false, touch = true })
	zone.Touched:Connect(function(hit)
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and game:GetService("Players"):GetPlayerFromCharacter(model)
		if player then
			Progress.setCheckpoint(player, 10)
			Progress.summit(player)
		end
	end)

	-- the express sled back to base camp
	local sled = Build.model(f, "EmergencySled")
	local sp = c + tan * 9 - n * 2
	local deck = Build.onGround(sled, Vector3.new(3, 0.6, 6), sp, C.Red, { name = "Sled" })
	Build.onGround(sled, Vector3.new(0.3, 0.4, 6.6), sp + Vector3.new(1.4, -0.1, 0), C.Metal)
	Build.onGround(sled, Vector3.new(0.3, 0.4, 6.6), sp + Vector3.new(-1.4, -0.1, 0), C.Metal)
	Build.sign(sled, sp + Vector3.new(0, 0, 4.5), -n, "EMERGENCY SLED\nto Base Camp\n(brakes not included)", 6, 3)
	local pp = Build.prompt(deck, "Sled Down!", "Emergency Sled", 10)
	pp.Triggered:Connect(function(player)
		Progress.sledDown(player)
	end)

	-- Summit Dave has been waiting
	dave(f, c + n * 5 - tan * 8, -tan, "Summit Dave")

	-- a small heater: you've earned it
	campfire(f, c - tan * 9 + n * 6, 12)
end

---------------------------------------------------------------------------

function Features.build(parent: Instance)
	world = parent
	buildBaseCamp()
	for k = -1, Config.LAST_TERRACE do
		buildAscent(k)
	end
	for k = 0, Config.LAST_TERRACE do
		buildCrevasse(k)
		buildBarrier(k)
		buildTrailSigns(k)
		local camp = Config.CAMPS[k]
		if camp then
			buildCamp(k, camp)
		end
		local tool = Config.PICKUPS[k]
		if tool then
			buildPickup(k, tool)
		end
	end
	buildSummit()

	-- tag-based lookups used by the client (ice walls) need nothing else here
	local _ = CollectionService
end

return Features
