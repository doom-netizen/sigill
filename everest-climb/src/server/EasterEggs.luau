-- EasterEggs: secrets and cryptid clues hidden OFF the main trail.
--
-- On every terrace the trail goes up at B(k). If you keep walking PAST the
-- ladder / ice wall / ramp and round the next corner, you reach a dead end
-- full of weird stuff. Two more secrets hide in the forest at base camp.
--
-- Every secret has a big "Inspect" prompt and a popup that explains exactly
-- what you found, so anyone gets the joke.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Layout = require(script.Parent.Layout)
local Mountain = require(script.Parent.Mountain)
local Progress = require(script.Parent.Progress)
local Net = require(script.Parent.Net)

local C = Build.Colors
local EasterEggs = {}

local world: Instance

-- A spot in terrace k's secret zone: dt past the ascent, `fromWall` studs
-- out from the cliff. Returns position, outward normal, path direction.
local function spot(k: number, dt: number, fromWall: number): (Vector3, Vector3, Vector3)
	return Layout.point(k, Layout.B(k) + dt, Layout.inner(k) + fromWall)
end

local function secretPrompt(part: Instance, id: string, name: string, distance: number?)
	local pp = Build.prompt(part, "Inspect", name, distance or 10)
	pp.Triggered:Connect(function(player)
		Progress.findSecret(player, id)
	end)
	return pp
end

local function cluePrompt(part: Instance, id: string, distance: number?)
	local pp = Build.prompt(part, "Inspect", "Yeti Clue?", distance or 10)
	pp.Triggered:Connect(function(player)
		Progress.findClue(player, id)
	end)
	return pp
end

---------------------------------------------------------------------------
-- Terrace 0: the Lost Penguin
---------------------------------------------------------------------------
local function penguin()
	local m = Build.model(world, "Secret_Penguin")
	local p, n, tan = spot(0, 0.17, 10)
	local face = -tan
	local cf = CFrame.lookAt(p, p + face)
	local body = Build.part(m, Vector3.new(2, 3, 1.8), cf * CFrame.new(0, 1.9, 0), C.Black, { name = "Body" })
	Build.part(m, Vector3.new(1.4, 2.2, 0.2), cf * CFrame.new(0, 1.8, -0.95), C.White, { name = "Belly" })
	Build.part(m, Vector3.new(1.6, 1.4, 1.5), cf * CFrame.new(0, 4.1, 0), C.Black, { name = "Head" })
	Build.part(m, Vector3.new(0.5, 0.3, 0.6), cf * CFrame.new(0, 4, -1), C.Orange, { name = "Beak" })
	for _, x in { -0.4, 0.4 } do
		Build.part(m, Vector3.new(0.3, 0.3, 0.1), cf * CFrame.new(x, 4.35, -0.76), C.White, { name = "Eye" })
		Build.part(m, Vector3.new(0.6, 0.3, 1), cf * CFrame.new(x, 0.15, -0.3), C.Orange, { name = "Foot" })
		Build.part(m, Vector3.new(0.3, 1.8, 1), cf * CFrame.new(x * 3, 2, 0) * CFrame.Angles(0, 0, x * 0.4), C.Black, { name = "Wing" })
	end
	-- a tiny suitcase and a map of the wrong pole
	Build.onGround(m, Vector3.new(1.6, 1.2, 0.6), p + tan * -2 + n * 1.5, C.Red, { name = "Suitcase" })
	Build.sign(m, p + n * 4 - tan * 2, face, "ANTARCTICA ->\n(??)", 5, 2.4)
	secretPrompt(body, "Penguin", "Lost Penguin")
end

---------------------------------------------------------------------------
-- Terrace 1: Yeti clue - blurry photo
---------------------------------------------------------------------------
local function blurryPhoto()
	local m = Build.model(world, "Clue_Photo")
	local p, n, tan = spot(1, 0.15, 6)
	local face = -tan
	-- easel
	Build.onGround(m, Vector3.new(0.3, 5, 0.3), p + n * 1.5, C.WoodDark)
	Build.onGround(m, Vector3.new(0.3, 5, 0.3), p - n * 1.5, C.WoodDark)
	local center = p + Vector3.new(0, 4.5, 0)
	local board = Build.part(m, Vector3.new(4.5, 3.4, 0.3), CFrame.lookAt(center, center + face), C.White, { name = "Photo" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(120, 130, 140)
	bg.Parent = gui
	local blob = Instance.new("Frame")
	blob.AnchorPoint = Vector2.new(0.5, 0.5)
	blob.Position = UDim2.fromScale(0.55, 0.55)
	blob.Size = UDim2.fromScale(0.35, 0.6)
	blob.BackgroundColor3 = Color3.fromRGB(235, 235, 235)
	blob.Parent = bg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = blob
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	grad.Parent = blob
	local cap = Instance.new("TextLabel")
	cap.BackgroundTransparency = 1
	cap.Size = UDim2.fromScale(1, 0.2)
	cap.Position = UDim2.fromScale(0, 0.8)
	cap.Text = "IS THIS HIM??"
	cap.Font = Enum.Font.Arcade
	cap.TextScaled = true
	cap.TextColor3 = Color3.new(1, 0.2, 0.2)
	cap.Parent = bg
	cluePrompt(board, "Photo")
end

---------------------------------------------------------------------------
-- Terrace 2: Staff Only door + footprints that go up the wall
---------------------------------------------------------------------------
local function devDoor()
	local m = Build.model(world, "Secret_DevDoor")
	local p, n = spot(2, 0.08, 0.2)
	local center = p + Vector3.new(0, 3.5, 0)
	local door = Build.part(m, Vector3.new(4, 7, 0.4), CFrame.lookAt(center, center + n), C.Wood, { name = "Door" })
	Build.label(door, "STAFF\nONLY", Enum.NormalId.Front, { color = C.Gold })
	Build.part(m, Vector3.new(0.4, 0.4, 0.4), door.CFrame * CFrame.new(1.4, -0.4, -0.3), C.Gold, { name = "Knob", shape = Enum.PartType.Ball })
	Build.part(m, Vector3.new(5, 0.6, 0.8), door.CFrame * CFrame.new(0, 3.8, -0.2), C.WoodDark, { name = "Frame" })
	secretPrompt(door, "DevDoor", "Staff Only Door")
end

local function footprints()
	local m = Build.model(world, "Clue_Footprints")
	local p, n, tan = spot(2, 0.17, 0)
	local y = Config.H(2)
	local top = Config.H(3)
	-- prints walking towards the cliff...
	for i = 0, 4 do
		local side = if i % 2 == 0 then 0.8 else -0.8
		local fp = p + n * (12 - i * 2.3) + tan * side
		Build.part(m, Vector3.new(1.4, 0.15, 2.4), CFrame.lookAt(fp + Vector3.new(0, 0.08, 0), fp + Vector3.new(0, 0.08, 0) - n), C.RockDark, { name = "Footprint", collide = false })
	end
	-- ...and then straight UP it
	local step = 0
	local h = y + 2
	while h < top - 1 do
		local side = if step % 2 == 0 then 0.8 else -0.8
		local fp = Vector3.new(p.X, h, p.Z) + n * 0.1 + tan * side
		Build.part(m, Vector3.new(1.4, 2.4, 0.15), CFrame.new(fp) * CFrame.Angles(0, if math.abs(n.X) > 0.5 then math.rad(90) else 0, 0), C.RockDark, { name = "WallPrint", collide = false })
		h += 2.6
		step += 1
	end
	local marker = Build.onGround(m, Vector3.new(2, 0.3, 2), p + n * 12, C.SnowShade, { name = "Start" })
	cluePrompt(marker, "Footprints", 12)
end

---------------------------------------------------------------------------
-- Terrace 3: the Chillin' Snowman
---------------------------------------------------------------------------
local function snowman()
	local m = Build.model(world, "Secret_Snowman")
	local p, n, tan = spot(3, 0.15, 12)
	local face = n
	local cf = CFrame.lookAt(p, p + face)
	-- towel + beach chair
	Build.part(m, Vector3.new(4, 0.1, 7), cf * CFrame.new(0, 0.05, 0), C.Red, { name = "Towel", collide = false })
	Build.part(m, Vector3.new(3.4, 0.4, 3), cf * CFrame.new(0, 1.2, 0), C.Blue, { name = "Seat" })
	Build.part(m, Vector3.new(3.4, 3, 0.4), cf * CFrame.new(0, 2.6, 1.6) * CFrame.Angles(math.rad(-20), 0, 0), C.Blue, { name = "Back" })
	for _, x in { -1.5, 1.5 } do
		Build.part(m, Vector3.new(0.3, 1.2, 0.3), cf * CFrame.new(x, 0.6, -1.2), C.Metal)
		Build.part(m, Vector3.new(0.3, 1.2, 0.3), cf * CFrame.new(x, 0.6, 1.2), C.Metal)
	end
	-- the snowman, lounging
	local bottom = Build.part(m, Vector3.new(3, 3, 3), cf * CFrame.new(0, 2.6, 0.2), C.Snow, { name = "SnowBottom", shape = Enum.PartType.Ball })
	Build.part(m, Vector3.new(2.3, 2.3, 2.3), cf * CFrame.new(0, 4.4, 0.6), C.Snow, { name = "SnowMiddle", shape = Enum.PartType.Ball })
	local head = Build.part(m, Vector3.new(1.7, 1.7, 1.7), cf * CFrame.new(0, 5.9, 0.9), C.Snow, { name = "SnowHead", shape = Enum.PartType.Ball })
	Build.part(m, Vector3.new(1.6, 0.4, 0.2), head.CFrame * CFrame.new(0, 0.15, -0.8), C.Black, { name = "Sunglasses" })
	Build.part(m, Vector3.new(0.25, 0.25, 0.9), head.CFrame * CFrame.new(0, -0.15, -1.1), C.Orange, { name = "CarrotNose" })
	-- drink with a tiny umbrella
	Build.part(m, Vector3.new(0.5, 0.8, 0.5), cf * CFrame.new(2.4, 1.8, -0.5), C.Orange, { name = "Drink" })
	-- beach umbrella
	Build.onGround(m, Vector3.new(0.3, 7, 0.3), p + tan * 3, C.White)
	for i = 0, 3 do
		local col = if i % 2 == 0 then C.Red else C.White
		Build.part(m, Vector3.new(6, 0.3, 1.5), CFrame.new(p + tan * 3 + Vector3.new(0, 7, 0)) * CFrame.Angles(0, i * math.pi / 4, 0), col, { name = "Umbrella" })
	end
	Build.sign(m, p - tan * 5, -tan, "PRIVATE BEACH\nNo tan lines allowed", 6, 2.6)
	secretPrompt(bottom, "Snowman", "Chillin' Snowman")
end

---------------------------------------------------------------------------
-- Terrace 4: the ALIEN frozen in the mountain wall (+ its crashed saucer)
---------------------------------------------------------------------------
local function alien()
	local m = Build.model(world, "Secret_Alien")
	local p, n, tan = spot(4, 0.1, 0)
	-- block of ice half sunk into the cliff
	local iceCenter = p + n * 1.5 + Vector3.new(0, 5.5, 0)
	local iceSize = if math.abs(n.X) > 0.5 then Vector3.new(5, 11, 9) else Vector3.new(9, 11, 5)
	local ice = Build.part(m, iceSize, CFrame.new(iceCenter), C.Ice, { name = "AlienIce", transparency = 0.45, reflectance = 0.2, studSides = true })

	local feet = p + n * 1.6 + Vector3.new(0, 1.5, 0)
	local fig, parts = Build.figure(m, "Alien", feet, n, {
		head = C.Alien,
		torso = C.Alien,
		arms = C.Alien,
		legs = C.Alien,
		face = false,
		scale = 0.95,
	})
	fig.Parent = m
	-- one hand waving (stuck that way since 1953)
	parts.RightArm.CFrame = parts.RightArm.CFrame * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.rad(150)) * CFrame.new(0, -0.9, 0)
	-- big alien head with huge black eyes and antennae
	local head = parts.Head
	head.Size = Vector3.new(2.2, 2, 1.8)
	head.CFrame = head.CFrame * CFrame.new(0, 0.5, 0)
	local eyes = {}
	for _, x in { -0.5, 0.5 } do
		local e = Build.part(m, Vector3.new(0.7, 0.9, 0.2), head.CFrame * CFrame.new(x, 0.1, -0.9), C.Black, { name = "Eye" })
		table.insert(eyes, e)
		Build.part(m, Vector3.new(0.15, 1.4, 0.15), head.CFrame * CFrame.new(x * 1.2, 1.5, 0), C.Alien, { name = "Antenna" })
		Build.part(m, Vector3.new(0.45, 0.45, 0.45), head.CFrame * CFrame.new(x * 1.2, 2.3, 0), C.Gold, { name = "AntennaTip", neon = true, shape = Enum.PartType.Ball })
	end
	CollectionService:AddTag(eyes[2], "AlienWink")
	-- note
	Build.sign(m, p + n * 6 - tan * 6, -tan, "DO NOT THAW\n(He's fine. Probably.)", 6, 2.6)
	secretPrompt(ice, "Alien", "Frozen Alien", 12)

	-- crashed flying saucer half buried in the snow nearby
	local u, un = spot(4, 0.18, Layout.width(4) - 9)
	local ufoCf = CFrame.new(u + Vector3.new(0, 1, 0)) * CFrame.Angles(math.rad(18), math.rad(30), math.rad(8))
	local disc = Build.part(m, Vector3.new(1.6, 12, 12), ufoCf * CFrame.Angles(0, 0, math.rad(90)), C.Metal, { name = "Saucer", shape = Enum.PartType.Cylinder, reflectance = 0.3 })
	Build.part(m, Vector3.new(5, 5, 5), ufoCf * CFrame.new(0, 1.4, 0), C.Ice, { name = "Dome", shape = Enum.PartType.Ball, transparency = 0.4 })
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Build.part(m, Vector3.new(0.6, 0.6, 0.6), ufoCf * CFrame.new(math.cos(a) * 5.4, 0, math.sin(a) * 5.4), if i % 2 == 0 then C.Red else C.Gold, { name = "Light", neon = true, collide = false })
	end
	local _ = un
	secretPrompt(disc, "Alien", "Crashed Saucer", 12)
end

---------------------------------------------------------------------------
-- Terrace 5: Pizza guy + Yeti clue (fur)
---------------------------------------------------------------------------
local function pizza()
	local m = Build.model(world, "Secret_Pizza")
	local p, n, tan = spot(5, 0.09, 8)
	local _, parts = Build.figure(m, "PizzaGuy", p, -tan, { torso = C.Red, legs = C.Black, arms = C.Red })
	local head = parts.Head
	Build.part(m, Vector3.new(1.3, 0.4, 1.3), head.CFrame * CFrame.new(0, 0.7, 0), C.Red, { name = "Cap" })
	Build.part(m, Vector3.new(1.3, 0.15, 0.8), head.CFrame * CFrame.new(0, 0.55, -0.9), C.Red, { name = "Brim" })
	-- holding the pizza box out
	local box = Build.part(m, Vector3.new(3, 0.5, 3), parts.Torso.CFrame * CFrame.new(0, -0.2, -1.8), C.White, { name = "PizzaBox" })
	Build.label(box, "PIZZA", Enum.NormalId.Top, { color = C.Red })
	-- icicles: he's been here a while
	for _, x in { -0.4, 0, 0.4 } do
		Build.part(m, Vector3.new(0.2, 0.7, 0.2), head.CFrame * CFrame.new(x, -0.2, -0.8), C.Ice, { name = "Icicle", collide = false, smooth = true })
	end
	-- his scooter
	local sp = p + tan * 4 + n * 3
	Build.onGround(m, Vector3.new(1.4, 1, 4), sp + Vector3.new(0, 0.6, 0), C.Red, { name = "Scooter" })
	Build.part(m, Vector3.new(0.4, 1.2, 1.2), CFrame.new(sp + Vector3.new(0, 0.6, 1.6)), C.Black, { shape = Enum.PartType.Cylinder })
	Build.part(m, Vector3.new(0.4, 1.2, 1.2), CFrame.new(sp + Vector3.new(0, 0.6, -1.6)), C.Black, { shape = Enum.PartType.Cylinder })
	Build.sign(m, p - tan * 4 + n * 3, -tan, "30 MINUTES\nOR IT'S FREE\n(it's been 6 years)", 6, 3)
	secretPrompt(parts.Torso, "Pizza", "Pizza Guy")
end

local function fur()
	local m = Build.model(world, "Clue_Fur")
	local p = spot(5, 0.17, 4)
	local rock = Build.onGround(m, Vector3.new(4, 3, 4), p, Mountain.rockColor(5), { studSides = true, name = "Rock" })
	local rng = Random.new(42)
	for _ = 1, 9 do
		local o = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0, 0.8), rng:NextNumber(-1, 1))
		Build.part(m, Vector3.new(0.6, 0.6, 0.6), CFrame.new(p + Vector3.new(0, 3.2, 0) + o) * CFrame.Angles(rng:NextNumber(), rng:NextNumber(), 0), C.White, { name = "Fur", collide = false, smooth = true })
	end
	cluePrompt(rock, "Fur")
end

---------------------------------------------------------------------------
-- Terrace 6: Golden toilet + Yeti clue (journal)
---------------------------------------------------------------------------
local function toilet()
	local m = Build.model(world, "Secret_Toilet")
	local p, n, tan = spot(6, 0.08, 4)
	local cf = CFrame.lookAt(p, p + n)
	local gold = { reflectance = 0.4, studSides = true }
	Build.part(m, Vector3.new(3, 1, 3), cf * CFrame.new(0, 0.5, 0), C.Gold, gold)
	local bowl = Build.part(m, Vector3.new(2.6, 1.4, 3.2), cf * CFrame.new(0, 1.7, -0.2), C.Gold, { reflectance = 0.4, name = "Bowl" })
	Build.part(m, Vector3.new(2.8, 0.3, 3.4), cf * CFrame.new(0, 2.55, -0.2), C.Gold, { reflectance = 0.4, name = "Seat" })
	Build.part(m, Vector3.new(3, 3, 1.2), cf * CFrame.new(0, 3, 1.6), C.Gold, { reflectance = 0.4, name = "Tank" })
	Build.part(m, Vector3.new(0.6, 0.3, 0.3), cf * CFrame.new(1.1, 4.1, 1), C.Metal, { name = "Handle" })
	-- a little roll of toilet paper on a stick
	Build.onGround(m, Vector3.new(0.3, 2.6, 0.3), p + tan * 2.5, C.Metal)
	Build.part(m, Vector3.new(0.9, 0.9, 0.9), CFrame.new(p + tan * 2.5 + Vector3.new(0, 2.6, 0)), C.White, { shape = Enum.PartType.Cylinder })
	Build.sign(m, p - tan * 4 + n * 2, -tan, "WORLD'S HIGHEST TOILET\nPlease flush.\n(Base camp says please DON'T.)", 7, 3.4)
	secretPrompt(bowl, "Toilet", "Golden Toilet")
end

local function journal()
	local m = Build.model(world, "Clue_Journal")
	local p, _, tan = spot(6, 0.17, 7)
	local crate = Build.onGround(m, Vector3.new(3, 2.4, 3), p, C.Wood, { name = "Crate" })
	Build.part(m, Vector3.new(1.6, 0.3, 2), CFrame.new(p + Vector3.new(0, 2.55, 0)) * CFrame.Angles(0, 0.3, 0), C.Red, { name = "Journal" })
	local lantern = Build.part(m, Vector3.new(0.6, 0.9, 0.6), CFrame.new(p + Vector3.new(0.9, 2.85, 0.9)), C.Gold, { name = "Lantern", neon = true })
	Build.light(lantern, Color3.fromRGB(255, 200, 120), 10, 1)
	Build.onGround(m, Vector3.new(3, 0.3, 2), p - tan * 3, C.Navy, { name = "SleepingBag" })
	cluePrompt(crate, "Journal")
end

---------------------------------------------------------------------------
-- Terrace 7: Vending machine + THE YETI'S CAVE (sealed until 4 clues)
---------------------------------------------------------------------------
local function vending()
	local m = Build.model(world, "Secret_Vending")
	local p, n, tan = spot(7, 0.07, 2.5)
	local cf = CFrame.lookAt(p, p + n)
	local body = Build.part(m, Vector3.new(4, 7, 3), cf * CFrame.new(0, 3.5, 0), C.Red, { name = "VendingMachine", studSides = true })
	local glass = Build.part(m, Vector3.new(2.6, 4.6, 0.2), cf * CFrame.new(-0.4, 4, -1.55), C.Ice, { name = "Glass", neon = true, transparency = 0.2 })
	Build.label(glass, "AIR\n$99.99\nSOLD OUT", Enum.NormalId.Front, { color = C.Red })
	Build.part(m, Vector3.new(0.8, 2, 0.2), cf * CFrame.new(1.5, 4.4, -1.55), C.Black, { name = "Buttons" })
	Build.light(glass, Color3.fromRGB(180, 220, 255), 10, 1)
	local _ = tan
	secretPrompt(body, "Vending", "Altitude Vending Machine")
end

local function yetiCave()
	local m = Build.model(world, "Secret_YetiCave")
	local k = 7
	local p, n, tan = spot(k, 0.16, 0)
	local y = Config.H(k)
	local col = Mountain.rockColor(k)
	local D, W, H = 10, 14, 10 -- depth (out from wall), width, height
	local function at(out: number, side: number, up: number): Vector3
		return Vector3.new(p.X, y, p.Z) + n * out + tan * side + Vector3.new(0, up, 0)
	end
	local function sz(out: number, side: number, up: number): Vector3
		if math.abs(n.X) > 0.5 then
			return Vector3.new(out, up, side)
		end
		return Vector3.new(side, up, out)
	end
	-- shell
	Build.part(m, sz(D, 1.5, H), CFrame.new(at(D / 2, -W / 2, H / 2)), col, { studSides = true, name = "CaveWall" })
	Build.part(m, sz(D, 1.5, H), CFrame.new(at(D / 2, W / 2, H / 2)), col, { studSides = true, name = "CaveWall" })
	Build.part(m, sz(D + 1, W + 1.5, 1.5), CFrame.new(at(D / 2, 0, H + 0.75)), col, { studSides = true, name = "CaveRoof" })
	Build.part(m, sz(D + 1.2, W + 1.8, 0.6), CFrame.new(at(D / 2, 0, H + 1.8)), C.Snow, { name = "RoofSnow" })
	-- front wall with a doorway
	local doorW, doorH = 6, 7
	local sideW = (W - doorW) / 2
	Build.part(m, sz(1.5, sideW, H), CFrame.new(at(D, -(doorW / 2 + sideW / 2), H / 2)), col, { studSides = true, name = "CaveFront" })
	Build.part(m, sz(1.5, sideW, H), CFrame.new(at(D, doorW / 2 + sideW / 2, H / 2)), col, { studSides = true, name = "CaveFront" })
	Build.part(m, sz(1.5, doorW, H - doorH), CFrame.new(at(D, 0, doorH + (H - doorH) / 2)), col, { studSides = true, name = "CaveFront" })
	-- the seal: clients with all 4 clues make it vanish locally
	local seal = Build.part(m, sz(1.2, doorW, doorH), CFrame.new(at(D, 0, doorH / 2)), C.IceDeep, {
		name = "YetiSeal",
		transparency = 0.25,
		reflectance = 0.2,
		studSides = true,
		tag = "YetiSeal",
	})
	Build.label(seal, "SEALED BY A\nMYSTERIOUS FORCE", Enum.NormalId.Front, { color = C.White })
	seal.CFrame = CFrame.lookAt(seal.Position, seal.Position + n)
	seal.Size = Vector3.new(doorW, doorH, 1.2)
	local sealPrompt = Build.prompt(seal, "Inspect", "Mysterious Ice", 10)
	sealPrompt.Triggered:Connect(function(player)
		local count = Progress.clueCount(player)
		if count >= #Config.YETI_CLUES then
			Net.notify(player, "clue", "The ice melts... for you.", "Walk on in. Something big lives here. Be polite.")
		else
			Net.notify(player, "clue", "SEALED BY A MYSTERIOUS FORCE",
				string.format("Find all the Yeti clues to get in. You have %d/%d.\nHint: they're hidden past the ladders on the lower terraces.", count, #Config.YETI_CLUES))
		end
	end)
	-- the sign outside
	Build.sign(m, at(D + 3, -W / 2 - 3, 0), n, "KEEP OUT\n(this means you)\n- management", 6, 3)

	-- inside: the Yeti, his couch and his TV
	local yetiFeet = at(2.5, 2, 0)
	local yeti, yp = Build.figure(m, "Yeti", yetiFeet, -tan, {
		head = C.White,
		torso = C.White,
		arms = C.White,
		legs = C.White,
		face = false,
		scale = 1.45,
	})
	Build.part(m, Vector3.new(1.2, 0.6, 0.2), yp.Head.CFrame * CFrame.new(0, -0.1, -0.9), Color3.fromRGB(90, 120, 180), { name = "YetiFace" })
	for _, x in { -0.35, 0.35 } do
		Build.part(m, Vector3.new(0.25, 0.25, 0.2), yp.Head.CFrame * CFrame.new(x, 0.1, -1), C.Black, { name = "YetiEye" })
	end
	-- couch behind him
	Build.part(m, sz(3, 6, 1.6), CFrame.new(at(2.2, 4.5, 0.8)), Color3.fromRGB(120, 70, 60), { name = "Couch" })
	Build.part(m, sz(1, 6, 3), CFrame.new(at(2.2, 7.2, 1.5)), Color3.fromRGB(110, 60, 50), { name = "CouchBack" })
	-- TV on the other wall, facing the Yeti
	local tvPos = at(3, -W / 2 + 1.5, 3.5)
	local tv = Build.part(m, Vector3.new(4, 3, 0.8), CFrame.lookAt(tvPos, tvPos + tan), C.Black, { name = "TV" })
	Build.label(tv, "LIVE", Enum.NormalId.Front, { color = C.Red, bg = Color3.fromRGB(20, 20, 30), name = "TVText" })
	CollectionService:AddTag(tv, "YetiTV")
	Build.light(tv, Color3.fromRGB(150, 180, 255), 12, 1.2)
	-- fridge, because of course
	Build.part(m, sz(2, 2.4, 5), CFrame.new(at(1.4, -W / 2 + 2, 2.5)), C.White, { name = "Fridge" })
	-- a sneaky stash of TV remotes (see: the journal)
	for i = 0, 2 do
		Build.part(m, Vector3.new(0.4, 0.2, 1), CFrame.new(at(1.5, 5 + i * 0.6, 1.7)), C.Black, { name = "Remote" })
	end

	local yetiPrompt = Build.prompt(yp.Torso, "Say Hi", "The Yeti", 7)
	yetiPrompt.Triggered:Connect(function(player)
		if Progress.clueCount(player) >= #Config.YETI_CLUES then
			Progress.findSecret(player, "YetiCave")
		end
	end)
	local _ = yeti
end

---------------------------------------------------------------------------
-- Terrace 8: Mountain Wi-Fi
---------------------------------------------------------------------------
local function wifi()
	local m = Build.model(world, "Secret_WiFi")
	local p, n, tan = spot(8, 0.15, 3)
	local rock = Build.onGround(m, Vector3.new(3, 2, 3), p, Mountain.rockColor(8), { studSides = true, name = "Rock" })
	local cf = CFrame.lookAt(p + Vector3.new(0, 2.4, 0), p + Vector3.new(0, 2.4, 0) - tan)
	local router = Build.part(m, Vector3.new(2, 0.8, 1.4), cf, C.Black, { name = "Router" })
	for _, x in { -0.7, 0.7 } do
		Build.part(m, Vector3.new(0.15, 1.6, 0.15), cf * CFrame.new(x, 1, 0.5), C.Black, { name = "Antenna" })
	end
	for i = 0, 3 do
		local led = Build.part(m, Vector3.new(0.2, 0.2, 0.1), cf * CFrame.new(-0.6 + i * 0.4, 0, -0.72), C.Green, { name = "LED", neon = true })
		CollectionService:AddTag(led, "BlinkLED")
	end
	-- the duct tape
	Build.part(m, Vector3.new(2.2, 0.3, 1.6), cf * CFrame.new(0, -0.2, 0), C.Metal, { name = "DuctTape" })
	Build.sign(m, p + tan * 4 + n * 2, -tan, "FREE WI-FI\nPassword: 'password'", 6, 2.6)
	secretPrompt(rock, "WiFi", "Mountain Wi-Fi")
end

---------------------------------------------------------------------------
-- Base camp forest: Lake Brr (the Ice Worm) and the Lost Sock Dimension
---------------------------------------------------------------------------
local function lakeBrr()
	local m = Build.model(world, "Secret_LakeBrr")
	local lo, hi = Mountain.LAKE_MIN, Mountain.LAKE_MAX
	local size = hi - lo
	local center = (lo + hi) / 2
	-- clear ice you can walk on
	Build.part(m, Vector3.new(size.X, 1, size.Z), CFrame.new(center - Vector3.new(0, 0.5, 0)), C.Ice, {
		name = "LakeIce",
		transparency = 0.45,
		reflectance = 0.25,
		smooth = true,
	})
	-- dark water below
	Build.part(m, Vector3.new(size.X, 0.4, size.Z), CFrame.new(center - Vector3.new(0, 11, 0)), C.Abyss, { name = "DeepWater", collide = false, smooth = true })
	-- the worm: segments animated on each client
	local worm = Build.folder(m, "IceWorm")
	for i = 1, 14 do
		local s = 3.2 - i * 0.12
		local seg = Build.part(worm, Vector3.new(s, s, s), CFrame.new(center - Vector3.new(0, 6, 0)), Color3.fromRGB(30, 28, 40), {
			name = "Segment",
			collide = false,
			shape = Enum.PartType.Ball,
			smooth = true,
		})
		seg:SetAttribute("Index", i)
		CollectionService:AddTag(seg, "IceWorm")
		if i == 1 then
			for _, x in { -0.8, 0.8 } do
				local eye = Build.part(worm, Vector3.new(0.6, 0.6, 0.6), seg.CFrame, C.Gold, { name = "WormEye", collide = false, neon = true, shape = Enum.PartType.Ball })
				eye:SetAttribute("Offset", x)
				CollectionService:AddTag(eye, "IceWormEye")
			end
		end
	end
	worm:SetAttribute("Center", center - Vector3.new(0, 6, 0))
	worm:SetAttribute("Radius", math.min(size.X, size.Z) / 2 - 8)
	-- the sign is the thing you inspect
	local signPos = Vector3.new(lo.X - 4, 0, center.Z)
	local sign = Build.sign(m, signPos, Vector3.new(-1, 0, 0), "LAKE BRR\nDo not tap on the glass.\nDo not feed the shadow.", 9, 4)
	secretPrompt(sign:FindFirstChild("Board") :: BasePart, "IceWorm", "Lake Brr", 12)
	-- a hole in the ice with a fishing rod... and a very bent rod
	local hole = center + Vector3.new(size.X / 2 - 8, 0, 0)
	Build.part(m, Vector3.new(0.2, 6, 0.2), CFrame.new(hole + Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(40)), C.WoodDark, { name = "FishingRod", collide = false })
	Build.onGround(m, Vector3.new(1.5, 1.4, 1.5), hole + Vector3.new(2.5, 0, 1), C.Blue, { name = "Bucket" })
end

local function lostSocks()
	local m = Build.model(world, "Secret_Socks")
	local c = Mountain.SOCKS
	local rng = Random.new(99)
	-- ring of boulders with one narrow way in
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2
		if i ~= 3 then
			local p = c + Vector3.new(math.cos(a) * 16, 0, math.sin(a) * 16)
			local h = rng:NextNumber(8, 12)
			Build.onGround(m, Vector3.new(8, h, 8), p, C.Rock:Lerp(C.RockDark, rng:NextNumber()), { studSides = true, name = "Boulder" }, a)
			Build.onGround(m, Vector3.new(8.2, 0.6, 8.2), p + Vector3.new(0, h, 0), C.Snow, { name = "SnowCap" }, a)
		end
	end
	-- a big pile of mismatched socks
	local colors = { C.Red, C.Blue, C.Gold, C.Green, C.White, Color3.fromRGB(255, 102, 204), Color3.fromRGB(170, 85, 255), C.Orange }
	local pile: BasePart? = nil
	for i = 1, 40 do
		local r = rng:NextNumber(0, 7)
		local a = rng:NextNumber(0, math.pi * 2)
		local p = c + Vector3.new(math.cos(a) * r, rng:NextNumber(0.3, 3.5) * (1 - r / 8), math.sin(a) * r)
		local cf = CFrame.new(p) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6), rng:NextNumber(-0.5, 0.5))
		local col = colors[rng:NextInteger(1, #colors)]
		local leg = Build.part(m, Vector3.new(0.8, 2.4, 0.8), cf, col, { name = "Sock" })
		Build.part(m, Vector3.new(0.8, 0.8, 1.6), cf * CFrame.new(0, -1.2, -0.4), col, { name = "SockFoot" })
		if i == 1 then
			pile = leg
		end
	end
	local entry = c + Vector3.new(math.cos(3 / 14 * math.pi * 2) * 10, 0, math.sin(3 / 14 * math.pi * 2) * 10)
	Build.sign(m, entry, entry - c, "THE LOST SOCK\nDIMENSION", 7, 2.6)
	local inspect = Build.onGround(m, Vector3.new(4, 0.4, 4), c + Vector3.new(0, 0, 0), C.SnowShade, { name = "PileBase" })
	secretPrompt(inspect, "Socks", "Lost Sock Dimension", 14)
	local _ = pile
end

function EasterEggs.build(parent: Instance)
	world = Build.folder(parent, "Secrets")
	penguin()
	blurryPhoto()
	devDoor()
	footprints()
	snowman()
	alien()
	pizza()
	fur()
	toilet()
	journal()
	vending()
	yetiCave()
	wifi()
	lakeBrr()
	lostSocks()

	-- the alien winks every so often
	task.spawn(function()
		local eyes = CollectionService:GetTagged("AlienWink")
		while true do
			task.wait(math.random(5, 11))
			for _, e in eyes do
				local b = e :: BasePart
				local size = b.Size
				b.Size = Vector3.new(size.X, 0.12, size.Z)
				task.delay(0.25, function()
					b.Size = size
				end)
			end
		end
	end)
end

return EasterEggs
