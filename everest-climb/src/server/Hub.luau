-- Hub: the village around Everest Base Camp.
--   * Gary's Gear Shop      : spend Yak Bucks on upgrades
--   * The Radio Shack       : rumors come in over the radio; photos get pinned up
--   * The Old Monastery     : offer all three Summit Stones here (the goal!)
--   * The Door in the Ice   : opens only for true Legends of the Peaks
--   * A coin telescope pointed at K2's ridge...

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Build = require(script.Parent.Build)
local Features = require(script.Parent.Features)
local Models = require(script.Parent.Models)
local Mountain = require(script.Parent.Mountain)
local Progress = require(script.Parent.Progress)
local Legends = require(script.Parent.Legends)
local Net = require(script.Parent.Net)

local C = Build.Colors
local Hub = {}

local MONK_LINES = {
	"Three mountains. Three stones. Fuji, Everest, K2. Bring them here.",
	"The stones are not the treasure. The stones are the key.",
	"Behind the ice door, something has been watching every climber who ever lived. It is very patient.",
	"Have you heard the knocking yet? You will.",
	"The man in the red coat? He was my teacher. That was sixty years ago.",
}

local GARY_LINES = {
	"Gary's Gear! Everything's overpriced because we're at 5,000 meters.",
	"Yak Bucks only. No, I don't take actual yaks. Not anymore.",
	"Crampons for K2. Trust me. The wind up there has opinions.",
}

local function flagOf(i: number): Color3
	return Features.FLAG_COLORS[(i + 2) % #Features.FLAG_COLORS + 1]
end

-- simple box hut with a doorway facing `facing`
local function hut(parent: Instance, center: Vector3, facing: Vector3, w: number, d: number, h: number, wallCol: Color3, roofCol: Color3): Model
	local m = Build.model(parent, "Hut")
	local cf = CFrame.lookAt(center, center + facing)
	local function wall(size: Vector3, off: Vector3)
		Build.part(m, size, cf * CFrame.new(off), wallCol, { studSides = true, name = "Wall" })
	end
	Build.part(m, Vector3.new(w, 0.6, d), cf * CFrame.new(0, 0.3, 0), C.Wood, { name = "Floor" })
	wall(Vector3.new(w, h, 1), Vector3.new(0, h / 2, d / 2))
	wall(Vector3.new(1, h, d), Vector3.new(-w / 2, h / 2, 0))
	wall(Vector3.new(1, h, d), Vector3.new(w / 2, h / 2, 0))
	local doorW = 5
	local side = (w - doorW) / 2
	wall(Vector3.new(side, h, 1), Vector3.new(-(doorW / 2 + side / 2), h / 2, -d / 2))
	wall(Vector3.new(side, h, 1), Vector3.new(doorW / 2 + side / 2, h / 2, -d / 2))
	wall(Vector3.new(doorW, h - 7, 1), Vector3.new(0, 7 + (h - 7) / 2, -d / 2))
	Build.part(m, Vector3.new(w + 2, 1, d + 2), cf * CFrame.new(0, h + 0.5, 0), roofCol, { name = "Roof" })
	Build.part(m, Vector3.new(w + 2.2, 0.6, d + 2.2), cf * CFrame.new(0, h + 1.3, 0), C.Snow, { name = "RoofSnow" })
	return m
end

local function gearShop(parent: Instance)
	local c = Vector3.new(400, 0, -130)
	local facing = Vector3.new(-1, 0, 0)
	hut(parent, c, facing, 18, 14, 10, C.Wood, C.Red)
	local sign = Build.part(parent, Vector3.new(12, 3, 0.4), CFrame.lookAt(c + Vector3.new(-7.6, 11.5, 0), c + Vector3.new(-20, 11.5, 0)), C.Gold, { name = "ShopSign" })
	Build.label(sign, "GARY'S GEAR\nupgrades for Yak Bucks", Enum.NormalId.Front, { color = C.Black })
	local counter = Build.onGround(parent, Vector3.new(3, 3, 10), c + Vector3.new(1, 0.6, 0), C.WoodDark, { name = "Counter" })
	local _, parts = Features.dave(parent, c + Vector3.new(4, 0.6, 0), facing, "Gary (Gear Shop)", GARY_LINES)
	parts.Torso.Color = C.Green
	local pp = Build.prompt(counter, "Browse Upgrades", "Gary's Gear", 12)
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.Triggered:Connect(function(player)
		Net.OpenShop:FireClient(player)
	end)
	-- gear on display: real models on the counter, jackets on the back wall
	local counterTop = c + Vector3.new(1, 3.6, 0)
	local toCustomer = CFrame.Angles(0, math.pi, 0) -- model forward (+X) faces the customer (-X)
	Models.display("Thermos", parent, CFrame.new(counterTop + Vector3.new(0, 0.85, -3.4)) * toCustomer)
	Models.display("Golden Ice Pick", parent, CFrame.new(counterTop + Vector3.new(0, 1.8, 3.4)) * toCustomer)
	Models.display("Checkpoint Flag", parent, CFrame.new(counterTop + Vector3.new(0, 0.95, 1.2)) * toCustomer)
	for i = -1, 1 do
		Build.onGround(parent, Vector3.new(1.4, 2.4, 0.8), c + Vector3.new(7, 2.5, i * 3.5), flagOf(i), { name = "Jacket", material = Enum.Material.Fabric, smooth = true })
	end
end

local function radioShack(parent: Instance)
	local c = Vector3.new(405, 0, 25)
	local facing = Vector3.new(-1, 0, 0)
	hut(parent, c, facing, 16, 12, 9, Color3.fromRGB(90, 110, 90), C.RockDark)
	-- antenna
	Build.onGround(parent, Vector3.new(0.5, 24, 0.5), c + Vector3.new(4, 10, 3), C.Metal, { name = "Antenna" })
	local tip = Build.part(parent, Vector3.new(0.8, 0.8, 0.8), CFrame.new(c + Vector3.new(4, 34.5, 3)), C.Red, { neon = true, name = "AntennaLight", shape = Enum.PartType.Ball })
	CollectionService:AddTag(tip, "BlinkLED")
	-- the rumor board: clients pin the latest rumor photos here
	local board = Build.part(parent, Vector3.new(10, 6, 0.4), CFrame.lookAt(c + Vector3.new(-8.8, 4.5, 0), c + Vector3.new(-20, 4.5, 0)), C.Wood, { name = "RumorBoard" })
	CollectionService:AddTag(board, "RumorBoard")
	local title = Build.part(parent, Vector3.new(10, 1.2, 0.4), CFrame.lookAt(c + Vector3.new(-8.8, 8.2, 0), c + Vector3.new(-20, 8.2, 0)), C.Black, { name = "RumorTitle" })
	Build.label(title, "RUMOR BOARD", Enum.NormalId.Front, { color = C.Gold })
	local radio = Build.onGround(parent, Vector3.new(3, 2, 2), c + Vector3.new(3, 2.6, -2), C.WoodDark, { name = "Radio" })
	Build.onGround(parent, Vector3.new(3, 2, 3), c + Vector3.new(3, 0.6, -2), C.Wood, { name = "Table" })
	local pp = Build.prompt(radio, "Listen", "Expedition Radio", 12)
	pp.Triggered:Connect(function(player)
		Legends.replayRumor(player)
	end)
end

local function monastery(parent: Instance)
	local c = Vector3.new(480, 0, -60)
	local facing = Vector3.new(-1, 0, 0)
	local wallCol = Color3.fromRGB(235, 225, 205)
	local m = hut(parent, c, facing, 26, 20, 12, wallCol, Color3.fromRGB(150, 30, 30))
	m.Name = "Monastery"
	-- gold roof ornament and red stripe
	Build.part(parent, Vector3.new(2, 3, 2), CFrame.new(c + Vector3.new(0, 15.4, 0)), C.Gold, { name = "Finial", reflectance = 0.3 })
	Build.part(parent, Vector3.new(27, 1.2, 21), CFrame.new(c + Vector3.new(0, 10.6, 0)), C.Red, { name = "Stripe" })
	-- prayer wheels along the front
	for i = -2, 2 do
		local p = c + Vector3.new(-12, 0, i * 3)
		if math.abs(i) > 0 then
			Build.part(parent, Vector3.new(2.4, 1.6, 1.6), CFrame.new(p + Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), C.Gold, { name = "PrayerWheel", shape = Enum.PartType.Cylinder, reflectance = 0.2 })
			Build.onGround(parent, Vector3.new(0.3, 1.6, 0.3), p, C.WoodDark)
		end
	end
	Features.prayerFlags(parent, c + Vector3.new(0, 16, 0), c + Vector3.new(-26, 6, 18))
	Features.prayerFlags(parent, c + Vector3.new(0, 16, 0), c + Vector3.new(-26, 6, -18))
	Build.onGround(parent, Vector3.new(0.4, 6, 0.4), c + Vector3.new(-26, 0, 18), C.WoodDark)
	Build.onGround(parent, Vector3.new(0.4, 6, 0.4), c + Vector3.new(-26, 0, -18), C.WoodDark)

	-- the altar with three sockets
	local altar = Build.onGround(parent, Vector3.new(4, 3, 12), c + Vector3.new(8, 0.6, 0), C.RockDark, { name = "Altar", studSides = true })
	for i, mt in Mountains.list do
		local p = c + Vector3.new(8, 3.6, (i - 2) * 3.5)
		local socket = Build.part(parent, Vector3.new(1.6, 2.2, 1.6), CFrame.new(p + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, math.rad(45), 0), C.RockLight, {
			name = "StoneSocket",
			collide = false,
			transparency = 0.6,
		})
		socket:SetAttribute("Mountain", mt.id)
		socket:SetAttribute("StoneColor", Features.STONE_COLORS[mt.id])
		CollectionService:AddTag(socket, "StoneSocket")
		local label = Build.part(parent, Vector3.new(0.2, 0.8, 3), CFrame.new(p + Vector3.new(-2.1, -1.4, 0)), C.Black, { name = "SocketLabel", collide = false })
		Build.label(label, string.upper(mt.id), Enum.NormalId.Left, { color = C.Gold })
	end
	local pp = Build.prompt(altar, "Offer the Summit Stones", "The Altar", 12)
	pp.Triggered:Connect(function(player)
		Progress.offerStones(player)
	end)
	Features.dave(parent, c + Vector3.new(4, 0.6, 7), Vector3.new(-1, 0, 0), "The Old Monk", MONK_LINES)
	local candleRng = Random.new(3)
	for _ = 1, 8 do
		local p = c + Vector3.new(candleRng:NextNumber(5, 11), 0.6, candleRng:NextNumber(-9, 9))
		local candle = Build.onGround(parent, Vector3.new(0.4, 1, 0.4), p, C.White, { name = "Candle" })
		local flame = Build.part(parent, Vector3.new(0.25, 0.4, 0.25), CFrame.new(candle.Position + Vector3.new(0, 0.7, 0)), C.Orange, { neon = true, collide = false, name = "Flame" })
		Build.light(flame, Color3.fromRGB(255, 170, 90), 8, 0.8)
	end
end

local function doorInTheIce(parent: Instance)
	local f = Build.model(parent, "DoorInTheIce")
	local c = Vector3.new(492, 0, 85) -- room center at ground level
	local W, D, H = 26, 22, 12
	local ice = C.Ice
	local opts = { transparency = 0.15, reflectance = 0.15, studSides = true, name = "Glacier" }
	-- glacier shell (thick, irregular-looking)
	Build.onGround(f, Vector3.new(W + 8, 4, D + 8), c + Vector3.new(0, H, 0), ice, opts)
	Build.onGround(f, Vector3.new(W + 4, 3, D + 4), c + Vector3.new(2, H + 4, -1), ice, opts)
	Build.onGround(f, Vector3.new(4, H, D + 8), c + Vector3.new(W / 2 + 2, 0, 0), ice, opts)
	Build.onGround(f, Vector3.new(W + 8, H, 4), c + Vector3.new(0, 0, D / 2 + 2), ice, opts)
	Build.onGround(f, Vector3.new(W + 8, H, 4), c + Vector3.new(0, 0, -D / 2 - 2), ice, opts)
	-- front wall (-X) with a doorway
	local doorW, doorH = 5, 8
	local side = (D + 8 - doorW) / 2
	Build.onGround(f, Vector3.new(4, H, side), c + Vector3.new(-W / 2 - 2, 0, -(doorW / 2 + side / 2)), ice, opts)
	Build.onGround(f, Vector3.new(4, H, side), c + Vector3.new(-W / 2 - 2, 0, doorW / 2 + side / 2), ice, opts)
	Build.onGround(f, Vector3.new(4, H - doorH, doorW), c + Vector3.new(-W / 2 - 2, doorH, 0), ice, opts)
	-- the old door
	local door = Build.onGround(f, Vector3.new(1, doorH, doorW), c + Vector3.new(-W / 2 - 3.5, 0, 0), Color3.fromRGB(60, 45, 35), {
		name = "IceDoor",
		studSides = true,
		tag = "LegendSeal",
	})
	for y = 1.5, doorH - 1, 2.2 do
		Build.part(f, Vector3.new(1.2, 0.4, doorW + 0.2), CFrame.new(door.Position + Vector3.new(0, y - doorH / 2, 0)), C.Metal, { name = "Band", collide = false })
	end
	local pp = Build.prompt(door, "Knock", "The Door in the Ice", 10)
	pp.Triggered:Connect(function(player)
		if player:GetAttribute("Legend") then
			Net.notify(player, "clue", "The door is open.", "It was always going to open for you.")
		else
			Net.notify(player, "clue", "THE DOOR IN THE ICE",
				"You knock. Something on the other side knocks back. Three times.\n\nThe door won't open. The Old Monk at the monastery might know why.")
		end
	end)

	-- inside: the 1924 expedition's last camp
	Build.onGround(f, Vector3.new(W, 0.4, D), c, C.SnowShade, { name = "IceFloor" })
	Build.tent(f, CFrame.lookAt(c + Vector3.new(-4, 0.4, -7), c + Vector3.new(-4, 0.4, 0)), Color3.fromRGB(150, 120, 90))
	Build.onGround(f, Vector3.new(2.4, 2, 2.4), c + Vector3.new(-8, 0.4, 6), C.Wood, { name = "Crate" })
	local sign = Build.part(f, Vector3.new(0.3, 2, 6), CFrame.new(c + Vector3.new(-W / 2 + 0.4, 6, -6)), C.Wood, { name = "ExpeditionSign" })
	Build.label(sign, "EXPEDITION 1924\nWE SAW IT TOO", Enum.NormalId.Right, { color = C.White })
	local lantern = Build.onGround(f, Vector3.new(0.7, 1, 0.7), c + Vector3.new(-8, 2.4, 6), C.Gold, { neon = true, name = "Lantern" })
	Build.light(lantern, Color3.fromRGB(255, 190, 110), 16, 1.2)

	-- the photo wall: every legend, documented (clients render the photos)
	local slot = 0
	for _, legend in Config.LEGENDS do
		if legend.id ~= "Watcher" then
			local pos = c + Vector3.new(-W / 2 + 5 + slot * 3.6, 6.5, D / 2 - 0.4)
			slot += 1
			local frame = Build.part(f, Vector3.new(3, 2.6, 0.2), CFrame.lookAt(pos, pos - Vector3.zAxis), C.White, {
				name = "PhotoFrame",
				collide = false,
			})
			frame:SetAttribute("Legend", legend.id)
			CollectionService:AddTag(frame, "PhotoWall")
		end
	end

	-- THE WATCHER: a giant eye frozen into the back wall
	local eyeC = c + Vector3.new(W / 2 - 0.2, 6, 0)
	local eyeCf = CFrame.lookAt(eyeC, eyeC - Vector3.new(1, 0, 0))
	local white = Build.part(f, Vector3.new(1, 6, 10), CFrame.new(eyeC), Color3.fromRGB(230, 225, 200), { name = "EyeWhite", collide = false })
	local iris = Build.part(f, Vector3.new(0.6, 4, 4), eyeCf * CFrame.new(0, 0, -0.5) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(200, 40, 30), {
		name = "EyeIris",
		neon = true,
		collide = false,
		shape = Enum.PartType.Cylinder,
	})
	CollectionService:AddTag(iris, "WatcherIris")
	Build.part(f, Vector3.new(0.7, 2, 1), eyeCf * CFrame.new(0, 0, -0.85), C.Black, { name = "Pupil", collide = false })
	for _, dir in { 1, -1 } do
		local lid = Build.part(f, Vector3.new(1.6, 3.2, 10.6), CFrame.new(eyeC + Vector3.new(-0.3, dir * 1.6, 0)), C.IceDeep, {
			name = "EyeLid",
			collide = false,
		})
		lid:SetAttribute("Dir", dir)
		lid:SetAttribute("Closed", lid.CFrame)
		CollectionService:AddTag(lid, "WatcherLid")
	end
	local pp2 = Build.prompt(white, "Look into the eye", "???", 14)
	pp2.Triggered:Connect(function(player)
		if player:GetAttribute("Legend") then
			Legends.document(player, "Watcher", "face to face")
			Net.notify(player, "secret", "THE WATCHER IN THE ICE",
				"The eye has been open the whole time.\n\"Every climber. Every storm. Every knock on every tent. We were watching. You climbed all three. Now you get to watch too.\"\n\nYou are a LEGEND OF THE PEAKS.")
		end
	end)
end

local function telescope(parent: Instance)
	local m = Build.model(parent, "Telescope")
	local p = Vector3.new(360, 0, 70)
	local target = Mountains.K2.center + Vector3.new(0, 300, 0)
	Build.onGround(m, Vector3.new(0.6, 3.6, 0.6), p, C.Metal, { name = "Stand" })
	local scopeCf = CFrame.lookAt(p + Vector3.new(0, 4, 0), target)
	local scope = Build.part(m, Vector3.new(3.2, 0.9, 0.9), scopeCf * CFrame.Angles(0, math.rad(90), 0), C.Gold, { name = "Scope", shape = Enum.PartType.Cylinder, reflectance = 0.2 })
	Build.sign(m, p + Vector3.new(-3, 0, -2), Vector3.new(-1, 0, 0), "SCENIC TELESCOPE\n1 coin\n(Look at K2's ridge!)", 6, 2.6)
	local pp = Build.prompt(scope, "Insert Coin", "Scenic Telescope", 10)
	pp.Triggered:Connect(function(player)
		Progress.findSecret(player, "Telescope")
		Legends.document(player, "TallMan", "the telescope")
	end)
end

function Hub.build(world: Instance)
	local f = Build.folder(world, "Hub")
	gearShop(f)
	radioShack(f)
	monastery(f)
	doorInTheIce(f)
	telescope(f)
	Build.sign(f, Vector3.new(340, 0, 110), Vector3.new(-0.3, 0, -1), "LAKE BRR ->\n(totally normal lake)\n(please visit)", 8, 4)
	Build.sign(f, Vector3.new(370, 0, -30), Vector3.new(-1, 0, 0), "<- MOUNTAINS\nGEAR SHOP / RADIO / MONASTERY ->", 10, 3.4)
	local _ = Mountain
end

return Hub
