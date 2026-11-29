-- HUD: altitude, temperature, warmth, weather, secrets, timer, popups,
-- frost overlay, whiteout overlay and the official summit certificate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Effects = require(script.Parent.Effects)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("EverestRemotes")

local HUD = {}

local FONT = Enum.Font.Arcade
local BODY = Enum.Font.GothamBold

local function new<T>(class: string, props: { [string]: any }, children: { Instance }?): T
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	for _, c in children or {} do
		c.Parent = i
	end
	return (i :: any) :: T
end

local function corner(r: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function stroke(color: Color3, th: number): UIStroke
	return new("UIStroke", { Color = color, Thickness = th, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function text(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 0.5,
	}
	for k, v in props do
		base[k] = v
	end
	return new("TextLabel", base)
end

local gui = new("ScreenGui", {
	Name = "EverestHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}) :: ScreenGui

---------------------------------------------------------------------------
-- overlays (frost + whiteout) sit behind everything else
---------------------------------------------------------------------------
local whiteout = new("Frame", {
	Name = "Whiteout",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(240, 244, 250),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 0,
	Parent = gui,
}) :: Frame

local frost = new("Frame", {
	Name = "Frost",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 0,
	Parent = gui,
}) :: Frame
local frostEdges: { Frame } = {}
for _, spec in {
	{ UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0), 90 },
	{ UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0.78), -90 },
	{ UDim2.fromScale(0.18, 1), UDim2.fromScale(0, 0), 0 },
	{ UDim2.fromScale(0.18, 1), UDim2.fromScale(0.82, 0), 180 },
} do
	local f = new("Frame", {
		Size = spec[1],
		Position = spec[2],
		BackgroundColor3 = Color3.fromRGB(190, 225, 255),
		BorderSizePixel = 0,
		BackgroundTransparency = 0,
		Parent = frost,
	}, {
		new("UIGradient", {
			Rotation = spec[3],
			Transparency = NumberSequence.new(0, 1),
		}),
	}) :: Frame
	table.insert(frostEdges, f)
end

---------------------------------------------------------------------------
-- left panel: where you are
---------------------------------------------------------------------------
local left = new("Frame", {
	Name = "Status",
	Position = UDim2.new(0, 12, 0, 52),
	Size = UDim2.new(0, 250, 0, 150),
	BackgroundColor3 = Color3.fromRGB(16, 22, 36),
	BackgroundTransparency = 0.25,
	Parent = gui,
}, { corner(8), stroke(Color3.fromRGB(150, 200, 255), 2) }) :: Frame

local altLabel = text({ Position = UDim2.new(0, 10, 0, 6), Size = UDim2.new(1, -20, 0, 30), Text = "5,364 m", TextColor3 = Color3.fromRGB(255, 220, 90), Parent = left })
local zoneLabel = text({ Position = UDim2.new(0, 10, 0, 38), Size = UDim2.new(1, -20, 0, 18), Text = "Base Camp", Parent = left })
local tempLabel = text({ Position = UDim2.new(0, 10, 0, 60), Size = UDim2.new(1, -20, 0, 18), Text = "TEMP -4C", Parent = left })
local weatherLabel = text({ Position = UDim2.new(0, 10, 0, 82), Size = UDim2.new(1, -20, 0, 18), Text = "WEATHER: Clear", Parent = left })
text({ Position = UDim2.new(0, 10, 0, 106), Size = UDim2.new(0, 70, 0, 16), Text = "WARMTH", Parent = left })
local barBack = new("Frame", {
	Position = UDim2.new(0, 84, 0, 106),
	Size = UDim2.new(1, -96, 0, 16),
	BackgroundColor3 = Color3.fromRGB(40, 50, 70),
	Parent = left,
}, { corner(4) }) :: Frame
local bar = new("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 140, 60),
	Parent = barBack,
}, { corner(4) }) :: Frame
local cozyLabel = text({ Position = UDim2.new(0, 10, 0, 126), Size = UDim2.new(1, -20, 0, 16), Text = "", TextColor3 = Color3.fromRGB(255, 180, 90), Parent = left })

---------------------------------------------------------------------------
-- right panel: progress
---------------------------------------------------------------------------
local right = new("Frame", {
	Name = "Progress",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 52),
	Size = UDim2.new(0, 220, 0, 112),
	BackgroundColor3 = Color3.fromRGB(16, 22, 36),
	BackgroundTransparency = 0.25,
	Parent = gui,
}, { corner(8), stroke(Color3.fromRGB(255, 210, 90), 2) }) :: Frame

local timeLabel = text({ Position = UDim2.new(0, 10, 0, 6), Size = UDim2.new(1, -20, 0, 22), Text = "TIME 00:00", Parent = right })
local summitLabel = text({ Position = UDim2.new(0, 10, 0, 32), Size = UDim2.new(1, -20, 0, 18), Text = "SUMMITS 0", Parent = right })
local secretLabel = text({ Position = UDim2.new(0, 10, 0, 56), Size = UDim2.new(1, -20, 0, 18), Text = "SECRETS 0/11", TextColor3 = Color3.fromRGB(255, 220, 90), Parent = right })
local clueLabel = text({ Position = UDim2.new(0, 10, 0, 80), Size = UDim2.new(1, -20, 0, 18), Text = "YETI CLUES 0/4", TextColor3 = Color3.fromRGB(190, 230, 255), Parent = right })

---------------------------------------------------------------------------
-- toasts (bottom) and the big secret popup (center)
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
}

local order = 0
local function toast(kind: string, title: string, body: string)
	order += 1
	local color = KIND_COLORS[kind] or KIND_COLORS.toast
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, if body ~= "" then 64 else 34),
		BackgroundColor3 = Color3.fromRGB(16, 22, 36),
		BackgroundTransparency = 0.15,
		LayoutOrder = order,
		Parent = toastHolder,
	}, { corner(8), stroke(color, 2) }) :: Frame
	text({ Position = UDim2.new(0, 12, 0, 6), Size = UDim2.new(1, -24, 0, 22), Text = title, TextColor3 = color, Parent = f })
	if body ~= "" then
		text({
			Position = UDim2.new(0, 12, 0, 30),
			Size = UDim2.new(1, -24, 0, 30),
			Text = body,
			Font = BODY,
			TextWrapped = true,
			Parent = f,
		})
	end
	local kids = toastHolder:GetChildren()
	local frames = {}
	for _, c in kids do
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
	task.delay(6, function()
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

local popup = new("Frame", {
	Name = "SecretPopup",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.new(0.6, 0, 0, 220),
	BackgroundColor3 = Color3.fromRGB(28, 22, 10),
	BackgroundTransparency = 0.05,
	Visible = false,
	Parent = gui,
}, {
	corner(12),
	stroke(Color3.fromRGB(255, 210, 60), 4),
	new("UISizeConstraint", { MaxSize = Vector2.new(640, 260), MinSize = Vector2.new(300, 180) }),
}) :: Frame
local popupTitle = text({
	Position = UDim2.new(0, 16, 0, 12),
	Size = UDim2.new(1, -32, 0, 40),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = Color3.fromRGB(255, 215, 70),
	Parent = popup,
})
local popupBody = text({
	Position = UDim2.new(0, 20, 0, 60),
	Size = UDim2.new(1, -40, 1, -100),
	Font = BODY,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextScaled = true,
	Parent = popup,
})
local popupClose = new("TextButton", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.new(0, 160, 0, 30),
	BackgroundColor3 = Color3.fromRGB(255, 200, 40),
	Font = FONT,
	TextScaled = true,
	Text = "NICE",
	TextColor3 = Color3.fromRGB(30, 20, 0),
	Parent = popup,
}, { corner(6) }) :: TextButton

local popupToken = 0
local function showPopup(title: string, body: string, color: Color3?)
	popupToken += 1
	local my = popupToken
	popupTitle.Text = title
	popupTitle.TextColor3 = color or Color3.fromRGB(255, 215, 70)
	popupBody.Text = body
	popup.Visible = true
	popup.Size = UDim2.new(0.5, 0, 0, 180)
	TweenService:Create(popup, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.new(0.6, 0, 0, 220) }):Play()
	task.delay(12, function()
		if popupToken == my then
			popup.Visible = false
		end
	end)
end
popupClose.Activated:Connect(function()
	popup.Visible = false
end)

---------------------------------------------------------------------------
-- summit certificate
---------------------------------------------------------------------------
local cert = new("Frame", {
	Name = "Certificate",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.62, 0.62),
	BackgroundColor3 = Color3.fromRGB(250, 240, 210),
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, {
	corner(10),
	stroke(Color3.fromRGB(170, 120, 40), 6),
	new("UISizeConstraint", { MaxSize = Vector2.new(720, 460), MinSize = Vector2.new(320, 300) }),
}) :: Frame
local certTitle = text({
	Position = UDim2.new(0, 20, 0, 14),
	Size = UDim2.new(1, -40, 0.16, 0),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = Color3.fromRGB(150, 30, 20),
	TextStrokeTransparency = 1,
	Text = "OFFICIAL CERTIFICATE OF BEING VERY HIGH UP",
	ZIndex = 6,
	Parent = cert,
})
local certBody = text({
	Position = UDim2.new(0, 30, 0.2, 0),
	Size = UDim2.new(1, -60, 0.56, 0),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextColor3 = Color3.fromRGB(40, 30, 20),
	TextStrokeTransparency = 1,
	Font = BODY,
	TextWrapped = true,
	ZIndex = 6,
	Parent = cert,
})
local sledBtn = new("TextButton", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0.08, 0, 1, -18),
	Size = UDim2.new(0.4, 0, 0.13, 0),
	BackgroundColor3 = Color3.fromRGB(196, 40, 28),
	Font = FONT,
	TextScaled = true,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "SLED DOWN!",
	ZIndex = 6,
	Parent = cert,
}, { corner(8) }) :: TextButton
local stayBtn = new("TextButton", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(0.92, 0, 1, -18),
	Size = UDim2.new(0.4, 0, 0.13, 0),
	BackgroundColor3 = Color3.fromRGB(13, 105, 172),
	Font = FONT,
	TextScaled = true,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "ENJOY THE VIEW",
	ZIndex = 6,
	Parent = cert,
}, { corner(8) }) :: TextButton

local function fmtTime(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%02d:%02d", s // 60, s % 60)
end

local OXYGEN = { "questionable", "mostly vibes", "47%", "what's oxygen?", "borrowed from Dave" }
local function showCertificate(seconds: number, summits: number, secrets: number, best: number)
	local nth = if summits == 1 then "1st" elseif summits == 2 then "2nd" elseif summits == 3 then "3rd" else summits .. "th"
	certBody.Text = string.format(
		"This certifies that\n%s\nclimbed MOUNT EVEREST (8,849 m) without jumping ONCE.\n\nTime: %s  (best %s)\nThis is your %s summit.\nSecrets found: %d/%d\nOxygen remaining: %s",
		string.upper(player.DisplayName),
		fmtTime(seconds),
		fmtTime(best),
		nth,
		secrets,
		#Config.SECRETS,
		OXYGEN[math.random(1, #OXYGEN)]
	)
	cert.Visible = true
	cert.Rotation = -8
	TweenService:Create(cert, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	Effects.confetti()
	task.delay(0.8, Effects.confetti)
	if secrets < #Config.SECRETS then
		task.delay(2, function()
			toast("toast", "Psst...", "You've only found " .. secrets .. " of " .. #Config.SECRETS .. " secrets. Try walking PAST the ladders on the way up!")
		end)
	end
end
sledBtn.Activated:Connect(function()
	cert.Visible = false;
	(Remotes:WaitForChild("SledDown") :: RemoteEvent):FireServer()
end)
stayBtn.Activated:Connect(function()
	cert.Visible = false
end)
local _ = certTitle

---------------------------------------------------------------------------
-- help card on first spawn
---------------------------------------------------------------------------
local function showHelp()
	showPopup(
		"EVEREST: NO JUMPING ALLOWED",
		"Climb to the summit! You CAN'T jump, so use your tools:\n"
			.. "LADDER (Base Camp): click near ORANGE FLAGS.\n"
			.. "ROPE (Camp 1): click a ROPE POST, then press E to cross.\n"
			.. "ICE AXE (Camp 2): walk into BLUE ICE to climb.\n"
			.. "Stay warm at campfires. Watch for storms. Secrets hide OFF the trail...",
		Color3.fromRGB(150, 210, 255)
	)
end

---------------------------------------------------------------------------
-- live update
---------------------------------------------------------------------------
local lastQuipAlt = 0
local function update()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local y = root.Position.Y
		local alt = Config.altitude(y)
		altLabel.Text = string.format("ALT %d,%03d m", alt // 1000, alt % 1000)
		zoneLabel.Text = Config.ZONE_NAMES[Config.terraceAt(y)] or ""
		if alt < 5600 then
			lastQuipAlt = 0 -- back at the bottom (sledded down): quips can play again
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
	local weather = (workspace:GetAttribute("Weather") :: string?) or "Clear"
	weatherLabel.Text = "WEATHER: " .. string.upper(weather)

	local warmth = (player:GetAttribute("Warmth") :: number?) or 100
	bar.Size = UDim2.fromScale(math.clamp(warmth / 100, 0, 1), 1)
	bar.BackgroundColor3 = Color3.fromRGB(80, 170, 255):Lerp(Color3.fromRGB(255, 140, 60), warmth / 100)
	cozyLabel.Text = if player:GetAttribute("Cozy") then "~ cozy by the fire ~" elseif warmth < 30 then "FIND A FIRE!" else ""

	local frostAmt = math.clamp((45 - warmth) / 45, 0, 1)
	for _, f in frostEdges do
		f.BackgroundTransparency = 1 - frostAmt * 0.85
	end
	local white = if weather == "Whiteout" then 0.55 elseif weather == "Blizzard" then 0.82 elseif weather == "Fog" then 0.85 else 1
	whiteout.BackgroundTransparency = whiteout.BackgroundTransparency + (white - whiteout.BackgroundTransparency) * 0.05

	local start = (player:GetAttribute("StartTime") :: number?) or os.time()
	timeLabel.Text = "TIME " .. fmtTime(workspace:GetServerTimeNow() - start)
	summitLabel.Text = "SUMMITS " .. tostring(player:GetAttribute("Summits") or 0)
	secretLabel.Text = string.format("SECRETS %d/%d", (player:GetAttribute("SecretCount") :: number?) or 0, #Config.SECRETS)
	clueLabel.Text = string.format("YETI CLUES %d/%d", (player:GetAttribute("ClueCount") :: number?) or 0, #Config.YETI_CLUES)
end

function HUD.init()
	gui.Parent = player:WaitForChild("PlayerGui")

	local Notify = Remotes:WaitForChild("Notify") :: RemoteEvent
	Notify.OnClientEvent:Connect(function(kind: string, title: string, body: string)
		if kind == "secret" then
			showPopup(title, body)
		elseif kind == "clue" then
			showPopup(title, body, Color3.fromRGB(170, 225, 255))
		else
			toast(kind, title, body)
		end
	end)
	local Summit = Remotes:WaitForChild("Summit") :: RemoteEvent
	Summit.OnClientEvent:Connect(showCertificate)

	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		local w = Config.WEATHER[workspace:GetAttribute("Weather") :: string]
		if w then
			toast(if w.temp <= -15 then "danger" else "weather", "WEATHER: " .. string.upper(workspace:GetAttribute("Weather") :: string), w.forecast)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			update()
		end
	end)
	task.delay(2, showHelp)
end

return HUD
