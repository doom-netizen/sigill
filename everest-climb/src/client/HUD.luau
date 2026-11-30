-- HUD: altitude, temperature, warmth, energy, weather, clock, progress,
-- toasts, eerie subtitles, the camera flash for photos, gust warnings, the
-- sleep fade, frost/whiteout overlays and the summit certificate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Effects = require(script.Parent.Effects)
local Movement = require(script.Parent.Movement)
local Menus = require(script.Parent.Menus)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("EverestRemotes")

local HUD = {}
local new, text = UI.new, UI.text

local gui = new("ScreenGui", {
	Name = "PeaksHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}) :: ScreenGui

---------------------------------------------------------------------------
-- overlays
---------------------------------------------------------------------------
local whiteout = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(240, 244, 250),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = gui,
}) :: Frame

local frost = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui }) :: Frame
local frostEdges: { Frame } = {}
for _, spec in {
	{ UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0), 90 },
	{ UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0.78), -90 },
	{ UDim2.fromScale(0.18, 1), UDim2.fromScale(0, 0), 0 },
	{ UDim2.fromScale(0.18, 1), UDim2.fromScale(0.82, 0), 180 },
} do
	table.insert(frostEdges, new("Frame", {
		Size = spec[1],
		Position = spec[2],
		BackgroundColor3 = Color3.fromRGB(190, 225, 255),
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Parent = frost,
	}, { new("UIGradient", { Rotation = spec[3], Transparency = NumberSequence.new(0, 1) }) }))
end

---------------------------------------------------------------------------
-- left panel: you and the mountain
---------------------------------------------------------------------------
local left = new("Frame", {
	Position = UDim2.fromOffset(12, 52),
	Size = UDim2.fromOffset(260, 196),
	BackgroundColor3 = UI.PANEL,
	BackgroundTransparency = 0.25,
	Parent = gui,
}, { UI.corner(8), UI.stroke(Color3.fromRGB(150, 200, 255), 2) }) :: Frame

local altLabel = text({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 28), Text = "", TextColor3 = Color3.fromRGB(255, 220, 90), Parent = left })
local zoneLabel = text({ Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -20, 0, 16), Text = "", Parent = left })
local tempLabel = text({ Position = UDim2.fromOffset(10, 56), Size = UDim2.new(0.5, -10, 0, 16), Text = "", Parent = left })
local clockLabel = text({ Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.new(0.5, -10, 0, 16), Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = left })
local weatherLabel = text({ Position = UDim2.fromOffset(10, 76), Size = UDim2.new(1, -20, 0, 16), Text = "", Parent = left })

local function bar(y: number, label: string, color: Color3): (Frame, TextLabel)
	text({ Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(70, 16), Text = label, Parent = left })
	local back = new("Frame", { Position = UDim2.fromOffset(84, y), Size = UDim2.new(1, -96, 0, 16), BackgroundColor3 = Color3.fromRGB(40, 50, 70), Parent = left }, { UI.corner(4) })
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = back }, { UI.corner(4) })
	local num = text({ Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Text = "100", Font = UI.BODY, Parent = back })
	return fill, num
end
local warmBar, warmNum = bar(100, "WARMTH", Color3.fromRGB(255, 140, 60))
local energyBar, energyNum = bar(122, "ENERGY", Color3.fromRGB(120, 220, 120))
local thermosLabel = text({ Position = UDim2.fromOffset(10, 146), Size = UDim2.new(1, -20, 0, 16), Text = "", TextColor3 = Color3.fromRGB(255, 180, 140), Parent = left })
local statusLabel = text({ Position = UDim2.fromOffset(10, 168), Size = UDim2.new(1, -20, 0, 18), Text = "", TextColor3 = Color3.fromRGB(255, 180, 90), Parent = left })

---------------------------------------------------------------------------
-- right panel: progress
---------------------------------------------------------------------------
local right = new("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 52),
	Size = UDim2.fromOffset(230, 214),
	BackgroundColor3 = UI.PANEL,
	BackgroundTransparency = 0.25,
	Parent = gui,
}, { UI.corner(8), UI.stroke(Color3.fromRGB(255, 210, 90), 2) }) :: Frame
local rows = {}
for i, key in { "time", "bucks", "summits", "stones", "secrets", "clues", "legends" } do
	rows[key] = text({ Position = UDim2.fromOffset(10, 6 + (i - 1) * 22), Size = UDim2.new(1, -20, 0, 18), Text = "", Parent = right })
end
rows.bucks.TextColor3 = Color3.fromRGB(255, 220, 90)
rows.stones.TextColor3 = Color3.fromRGB(200, 170, 255)
rows.legends.TextColor3 = Color3.fromRGB(200, 170, 255)
local journalBtn = UI.button({
	Position = UDim2.fromOffset(10, 166),
	Size = UDim2.new(1, -20, 0, 38),
	BackgroundColor3 = Color3.fromRGB(70, 50, 110),
	Text = "LEGENDS JOURNAL [J]",
	Parent = right,
})
journalBtn.Activated:Connect(Menus.toggleJournal)

---------------------------------------------------------------------------
-- toasts, subtitles, big warnings
---------------------------------------------------------------------------
local toastHolder = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -110),
	Size = UDim2.new(0, 520, 0, 300),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
	new("UISizeConstraint", { MaxSize = Vector2.new(520, 300) }),
}) :: Frame

local KIND_COLORS = {
	toast = Color3.fromRGB(150, 200, 255),
	danger = Color3.fromRGB(255, 90, 80),
	checkpoint = Color3.fromRGB(255, 210, 90),
	weather = Color3.fromRGB(200, 220, 240),
	dave = Color3.fromRGB(255, 140, 90),
	radio = Color3.fromRGB(120, 230, 140),
	coins = Color3.fromRGB(255, 220, 90),
	eerie = Color3.fromRGB(200, 170, 255),
}

local order = 0
local function toast(kind: string, title: string, body: string)
	order += 1
	local color = KIND_COLORS[kind] or KIND_COLORS.toast
	local eerie = kind == "eerie" or kind == "radio"
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, if body ~= "" then 70 else 34),
		BackgroundColor3 = if eerie then Color3.fromRGB(14, 12, 18) else UI.PANEL,
		BackgroundTransparency = 0.12,
		LayoutOrder = order,
		Parent = toastHolder,
	}, { UI.corner(8), UI.stroke(color, 2) }) :: Frame
	text({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 22), Text = title, TextColor3 = color, Font = if eerie then UI.EERIE else UI.FONT, Parent = f })
	if body ~= "" then
		text({ Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 36), Text = body, Font = if eerie then UI.EERIE else UI.BODY, TextWrapped = true, Parent = f })
	end
	local frames = {}
	for _, c in toastHolder:GetChildren() do
		if c:IsA("Frame") then
			table.insert(frames, c)
		end
	end
	if #frames > 4 then
		table.sort(frames, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		frames[1]:Destroy()
	end
	task.delay(if kind == "radio" then 11 else 7, function()
		if f.Parent then
			TweenService:Create(f, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			for _, d in f:GetDescendants() do
				if d:IsA("TextLabel") then
					TweenService:Create(d, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				elseif d:IsA("UIStroke") then
					TweenService:Create(d, TweenInfo.new(0.5), { Transparency = 1 }):Play()
				end
			end
			task.wait(0.55)
			f:Destroy()
		end
	end)
end
HUD.toast = toast

local subtitle = text({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -420),
	Size = UDim2.new(0.7, 0, 0, 34),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = UI.EERIE,
	TextColor3 = Color3.fromRGB(230, 225, 215),
	TextStrokeTransparency = 0.2,
	TextTransparency = 1,
	TextStrokeColor3 = Color3.new(0, 0, 0),
	ZIndex = 30,
	Parent = gui,
})
local subToken = 0
local function showSubtitle(t: string, seconds: number)
	subToken += 1
	local my = subToken
	subtitle.Text = t
	subtitle.TextTransparency = 0
	subtitle.TextStrokeTransparency = 0.2
	task.delay(seconds, function()
		if subToken == my then
			TweenService:Create(subtitle, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end
HUD.subtitle = showSubtitle

local warning = text({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.new(0.7, 0, 0, 46),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = Color3.fromRGB(255, 70, 60),
	TextStrokeTransparency = 0,
	Visible = false,
	ZIndex = 30,
	Parent = gui,
})
local function flashWarning(t: string, seconds: number)
	warning.Text = t
	warning.Visible = true
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			warning.TextTransparency = if math.floor((os.clock() - t0) * 6) % 2 == 0 then 0 else 0.5
			task.wait(0.05)
		end
		warning.Visible = false
	end)
end

---------------------------------------------------------------------------
-- secret popup
---------------------------------------------------------------------------
local popup = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.new(0.6, 0, 0, 230),
	BackgroundColor3 = Color3.fromRGB(28, 22, 10),
	BackgroundTransparency = 0.05,
	Visible = false,
	ZIndex = 15,
	Parent = gui,
}, {
	UI.corner(12),
	UI.stroke(Color3.fromRGB(255, 210, 60), 4),
	new("UISizeConstraint", { MaxSize = Vector2.new(660, 280), MinSize = Vector2.new(300, 190) }),
}) :: Frame
local popupTitle = text({ Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 38), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 16, Parent = popup })
local popupBody = text({
	Position = UDim2.fromOffset(20, 58),
	Size = UDim2.new(1, -40, 1, -100),
	Font = UI.BODY,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 16,
	Parent = popup,
})
local popupClose = UI.button({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.fromOffset(160, 30),
	BackgroundColor3 = Color3.fromRGB(255, 200, 40),
	TextColor3 = Color3.fromRGB(30, 20, 0),
	Text = "OK",
	ZIndex = 16,
	Parent = popup,
})
local popupToken = 0
local function showPopup(title: string, body: string, color: Color3?, eerie: boolean?)
	popupToken += 1
	local my = popupToken
	popupTitle.Text = title
	popupTitle.TextColor3 = color or Color3.fromRGB(255, 215, 70)
	popupTitle.Font = if eerie then UI.EERIE else UI.FONT
	popupBody.Font = if eerie then UI.EERIE else UI.BODY
	popupBody.Text = body
	popup.BackgroundColor3 = if eerie then Color3.fromRGB(12, 10, 16) else Color3.fromRGB(28, 22, 10)
	popup.Visible = true
	popup.Size = UDim2.new(0.5, 0, 0, 190)
	TweenService:Create(popup, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.new(0.6, 0, 0, 230) }):Play()
	task.delay(14, function()
		if popupToken == my then
			popup.Visible = false
		end
	end)
end
popupClose.Activated:Connect(function()
	popup.Visible = false
end)

---------------------------------------------------------------------------
-- camera flash + photo arrival
---------------------------------------------------------------------------
local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 40, Parent = gui }) :: Frame
local function cameraFlash()
	flash.BackgroundTransparency = 0
	TweenService:Create(flash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
end

local rumorCard = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -120),
	Size = UDim2.fromOffset(150, 170),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
}) :: Frame

local Photo = require(script.Parent.Photo)
local function onPhoto(id: string, seed: number, caption: string, kind: string)
	Menus.addPhoto(id, seed, caption, kind)
	if kind == "rumor" then
		Effects.addRumor(id, seed)
		rumorCard:ClearAllChildren()
		rumorCard.Visible = true
		local holder = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = rumorCard })
		Photo.render(holder, id, seed, { grain = 8 })
		local lbl = text({ Position = UDim2.new(0, 0, 0, -22), Size = UDim2.new(1, 0, 0, 20), Text = "RUMOR - click to view", Font = UI.EERIE, Parent = rumorCard })
		local btn = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 50, Parent = rumorCard })
		btn.Activated:Connect(function()
			Menus.viewPhoto({ id = id, seed = seed, caption = caption, kind = kind })
			rumorCard.Visible = false
		end)
		local _ = lbl
		task.delay(20, function()
			if rumorCard:IsAncestorOf(holder) then
				rumorCard.Visible = false
			end
		end)
	else
		cameraFlash()
		showSubtitle("*click*", 1.5)
		task.delay(0.8, function()
			Menus.viewPhoto({ id = id, seed = seed, caption = caption, kind = kind }, 9)
			if kind == "new" then
				toast("eerie", "LEGEND DOCUMENTED", "Your photo was added to the Legends Journal [J].")
			end
		end)
	end
end

---------------------------------------------------------------------------
-- sleep fade
---------------------------------------------------------------------------
local sleepFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 35, Parent = gui }) :: Frame
local zzz = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.new(0.5, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Center, Text = "Zzz...", ZIndex = 36, Parent = sleepFrame })
local dreamLabel = text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.new(0.6, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center, Font = UI.EERIE, TextTransparency = 1, ZIndex = 36, Parent = sleepFrame })
local function sleep(seconds: number, dream: string)
	sleepFrame.Visible = true
	sleepFrame.BackgroundTransparency = 1
	dreamLabel.Text = dream
	dreamLabel.TextTransparency = 1
	TweenService:Create(sleepFrame, TweenInfo.new(1.2), { BackgroundTransparency = 0 }):Play()
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			local n = math.floor((os.clock() - t0) * 1.5) % 4
			zzz.Text = "Z" .. string.rep("z", n) .. string.rep(".", 3 - n)
			if os.clock() - t0 > seconds * 0.5 then
				dreamLabel.TextTransparency = 0
			end
			task.wait(0.1)
		end
		TweenService:Create(sleepFrame, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
		dreamLabel.TextTransparency = 1
		zzz.Text = ""
		task.wait(1.5)
		sleepFrame.Visible = false
	end)
end

---------------------------------------------------------------------------
-- summit certificate
---------------------------------------------------------------------------
local cert = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.62, 0.64),
	BackgroundColor3 = Color3.fromRGB(250, 240, 210),
	Visible = false,
	ZIndex = 25,
	Parent = gui,
}, {
	UI.corner(10),
	UI.stroke(Color3.fromRGB(170, 120, 40), 6),
	new("UISizeConstraint", { MaxSize = Vector2.new(720, 480), MinSize = Vector2.new(320, 320) }),
}) :: Frame
local certTitle = text({ Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0.15, 0), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(150, 30, 20), TextStrokeTransparency = 1, ZIndex = 26, Parent = cert })
local certBody = text({
	Position = UDim2.new(0, 30, 0.19, 0),
	Size = UDim2.new(1, -60, 0.6, 0),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextColor3 = Color3.fromRGB(40, 30, 20),
	TextStrokeTransparency = 1,
	Font = UI.BODY,
	TextWrapped = true,
	ZIndex = 26,
	Parent = cert,
})
local sledBtn = UI.button({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.08, 0, 1, -18), Size = UDim2.new(0.4, 0, 0.12, 0), BackgroundColor3 = Color3.fromRGB(196, 40, 28), Text = "SLED DOWN!", ZIndex = 26, Parent = cert })
local stayBtn = UI.button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.92, 0, 1, -18), Size = UDim2.new(0.4, 0, 0.12, 0), BackgroundColor3 = Color3.fromRGB(13, 105, 172), Text = "ENJOY THE VIEW", ZIndex = 26, Parent = cert })

local OXYGEN = { "questionable", "mostly vibes", "47%", "what's oxygen?", "borrowed from Dave" }
local function showCertificate(mid: string, seconds: number, summits: number, secrets: number, best: number, reward: number, hasStone: boolean)
	local m = Mountains.byId[mid]
	local nth = if summits == 1 then "1st" elseif summits == 2 then "2nd" elseif summits == 3 then "3rd" else summits .. "th"
	certTitle.Text = "OFFICIAL CERTIFICATE OF BEING VERY HIGH UP"
	certBody.Text = string.format(
		"This certifies that\n%s\nclimbed %s (%s m) without jumping ONCE.\n\nTime: %s  (best %s)   -   your %s summit here\nReward: +%d %s%s\nSecrets found: %d/%d   |   Oxygen remaining: %s\n\n%s",
		string.upper(player.DisplayName),
		string.upper(m.name),
		tostring(m.summitAlt),
		if seconds > 0 then UI.fmtTime(seconds) else "--:--",
		if best > 0 then UI.fmtTime(best) else "--:--",
		nth,
		reward,
		Config.CURRENCY,
		if summits == 1 then " (first summit bonus x2!)" else "",
		secrets,
		#Config.SECRETS,
		OXYGEN[math.random(1, #OXYGEN)],
		if hasStone then "You already carry this mountain's Summit Stone." else ">> Take the glowing SUMMIT STONE from its pedestal up here! <<"
	)
	cert.Visible = true
	cert.Rotation = -8
	TweenService:Create(cert, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	Effects.confetti()
	task.delay(0.8, Effects.confetti)
end
sledBtn.Activated:Connect(function()
	cert.Visible = false;
	(Remotes:WaitForChild("SledDown") :: RemoteEvent):FireServer()
end)
stayBtn.Activated:Connect(function()
	cert.Visible = false
end)

---------------------------------------------------------------------------
-- help
---------------------------------------------------------------------------
local function showHelp()
	showPopup(
		"PEAKS: NO JUMPING ALLOWED",
		"THE GOAL: summit FUJI, EVEREST and K2, grab each SUMMIT STONE, and offer all three at the Old Monastery here at Everest Base Camp. Something is waiting.\n\n"
			.. "No jumping, no trail. ICE PICK: walk into any rock face to climb (let go of W to hang). LADDER: face a wall and click to plant it, click it to pick it up, click while on it to move it higher. TENT: camp anywhere, even on a cliff. Only 3 camps per mountain are checkpoints.\n"
			.. "YAK EXPRESS between mountains. GARY'S GEAR for upgrades. [J] Legends Journal  [H] help.",
		Color3.fromRGB(150, 210, 255)
	)
end

---------------------------------------------------------------------------
-- live update
---------------------------------------------------------------------------
local lastQuipAlt = 0
local function clockText(): string
	local t = Lighting.ClockTime
	local h = math.floor(t)
	local mins = math.floor((t - h) * 60)
	local night = workspace:GetAttribute("Night") == true
	return string.format("%s %02d:%02d", if night then "NIGHT" else "DAY", h, mins)
end

local function update()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local m = Effects.localMountain
	if root then
		local y = root.Position.Y
		local alt = if Effects.onMountain then m.altitude(y) else Config.VALLEY_ALT
		altLabel.Text = string.format("ALT %d,%03d m", alt // 1000, alt % 1000)
		zoneLabel.Text = if Effects.onMountain then m.zoneAt(y)
			elseif (root.Position - m.baseCamp).Magnitude < 120 then m.baseName
			else "The Valley (near " .. m.name .. ")"
		if alt < 5600 then
			lastQuipAlt = 0
		end
		for _, q in Config.ALTITUDE_QUIPS do
			if alt >= q.alt and lastQuipAlt < q.alt then
				lastQuipAlt = q.alt
				toast("toast", string.format("%d m!", q.alt), q.text)
			end
		end
	end
	local temp = (player:GetAttribute("Temp") :: number?) or -4
	tempLabel.Text = string.format("TEMP %dC", temp)
	tempLabel.TextColor3 = if temp > 0 then Color3.fromRGB(255, 180, 90) elseif temp > -20 then Color3.new(1, 1, 1) else Color3.fromRGB(150, 210, 255)
	clockLabel.Text = clockText()
	local weather = Effects.localWeather
	weatherLabel.Text = "WEATHER: " .. string.upper(weather)
	weatherLabel.TextColor3 = if weather == "Tempest" then Color3.fromRGB(255, 80, 70) else Color3.new(1, 1, 1)

	local warmth = (player:GetAttribute("Warmth") :: number?) or 100
	local energy = (player:GetAttribute("Energy") :: number?) or 100
	warmBar.Size = UDim2.fromScale(math.clamp(warmth / 100, 0, 1), 1)
	warmBar.BackgroundColor3 = Color3.fromRGB(80, 170, 255):Lerp(Color3.fromRGB(255, 140, 60), warmth / 100)
	warmNum.Text = tostring(math.floor(warmth))
	energyBar.Size = UDim2.fromScale(math.clamp(energy / 100, 0, 1), 1)
	energyBar.BackgroundColor3 = Color3.fromRGB(200, 80, 80):Lerp(Color3.fromRGB(120, 220, 120), energy / 100)
	energyNum.Text = tostring(math.floor(energy))
	local cups = (player:GetAttribute("ThermosCups") :: number?) or 0
	thermosLabel.Text = if (player:GetAttribute("Up_Thermos") :: number? or 0) > 0 then string.format("THERMOS: %d cup(s)", cups) else ""
	statusLabel.Text = if player:GetAttribute("Sleeping") then "sleeping..."
		elseif player:GetAttribute("Cozy") then "~ cozy by the fire ~"
		elseif warmth < 30 then "FIND A FIRE!"
		elseif energy < 20 then "EXHAUSTED - PITCH YOUR TENT"
		elseif player:GetAttribute("FlagPlanted") then "flag planted: you respawn there"
		elseif Movement.climbing then "climbing..."
		else ""

	local frostAmt = math.clamp((45 - warmth) / 45, 0, 1)
	for _, f in frostEdges do
		f.BackgroundTransparency = 1 - frostAmt * 0.85
	end
	local white = if weather == "Whiteout" then 0.55 elseif weather == "Tempest" then 0.65 elseif weather == "Blizzard" then 0.82 elseif weather == "Fog" then 0.85 else 1
	if not Effects.onMountain then
		white = 1 - (1 - white) * 0.5
	end
	whiteout.BackgroundTransparency += (white - whiteout.BackgroundTransparency) * 0.05

	local runStart = (player:GetAttribute("Run_" .. m.id) :: number?) or 0
	rows.time.Text = if runStart > 0 then "TIME " .. UI.fmtTime(workspace:GetServerTimeNow() - runStart) else "TIME --:--"
	rows.bucks.Text = string.format("%s %d", string.upper(Config.CURRENCY), (player:GetAttribute("Coins") :: number?) or 0)
	rows.summits.Text = string.format("SUMMITS F%d E%d K%d", (player:GetAttribute("Sum_Fuji") :: number?) or 0, (player:GetAttribute("Sum_Everest") :: number?) or 0, (player:GetAttribute("Sum_K2") :: number?) or 0)
	rows.stones.Text = string.format("SUMMIT STONES %d/3", (player:GetAttribute("StoneCount") :: number?) or 0)
	rows.secrets.Text = string.format("SECRETS %d/%d", (player:GetAttribute("SecretCount") :: number?) or 0, #Config.SECRETS)
	rows.clues.Text = string.format("YETI CLUES %d/%d", (player:GetAttribute("ClueCount") :: number?) or 0, #Config.YETI_CLUES)
	rows.legends.Text = string.format("LEGENDS %d/%d", (player:GetAttribute("LegendCount") :: number?) or 0, #Config.LEGENDS)
end

function HUD.init()
	gui.Parent = player:WaitForChild("PlayerGui")
	Menus.init(gui)

	;(Remotes:WaitForChild("Notify") :: RemoteEvent).OnClientEvent:Connect(function(kind: string, title: string, body: string)
		if kind == "secret" then
			local eerie = string.sub(title, 1, 5) == "EERIE" or string.sub(title, 1, 7) == "MYSTERY" or string.find(title, "WATCHER") ~= nil
			showPopup(title, body, if eerie then Color3.fromRGB(200, 170, 255) else nil, eerie)
		elseif kind == "clue" then
			showPopup(title, body, Color3.fromRGB(170, 225, 255), true)
		else
			toast(kind, title, body)
		end
	end)
	;(Remotes:WaitForChild("Summit") :: RemoteEvent).OnClientEvent:Connect(showCertificate)
	;(Remotes:WaitForChild("Photo") :: RemoteEvent).OnClientEvent:Connect(onPhoto)
	;(Remotes:WaitForChild("Subtitle") :: RemoteEvent).OnClientEvent:Connect(showSubtitle)
	;(Remotes:WaitForChild("Sleep") :: RemoteEvent).OnClientEvent:Connect(sleep)
	;(Remotes:WaitForChild("IceWarning") :: RemoteEvent).OnClientEvent:Connect(function(pos: Vector3, seconds: number)
		Effects.iceWarning(pos, seconds)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude < 30 then
			flashWarning("*CRACK* ICE FALLING! MOVE!", seconds)
		end
	end)
	;(Remotes:WaitForChild("Eerie") :: RemoteEvent).OnClientEvent:Connect(function(kind: string)
		if kind == "footsteps" then
			showSubtitle("[crunch... crunch... crunch...]", 4)
			Effects.footsteps(function()
				showSubtitle("[the footsteps stop. right behind you.]", 3.5)
			end)
		elseif kind == "lights" then
			Effects.lights()
			showSubtitle("[lights on the cliff. nobody could be up there.]", 4)
		end
	end)
	Movement.gustWarning = function(seconds: number)
		flashWarning("!! GUST INCOMING - STAND STILL TO BRACE !!", seconds)
	end
	Movement.onExhaustedClimb = function()
		toast("danger", "TOO TIRED TO CLIMB", "You're sliding down! Pitch your TENT right here on the wall and sleep.")
	end

	local lastWeather = ""
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			update()
			if Effects.localWeather ~= lastWeather then
				if lastWeather ~= "" then
					local w = Config.WEATHER[Effects.localWeather]
					toast(if w.violent or w.temp <= -15 then "danger" else "weather", "WEATHER: " .. string.upper(Effects.localWeather), w.forecast)
				end
				lastWeather = Effects.localWeather
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.J then
			Menus.toggleJournal()
		elseif input.KeyCode == Enum.KeyCode.H then
			showHelp()
		end
	end)
	task.delay(2, showHelp)
end

return HUD
