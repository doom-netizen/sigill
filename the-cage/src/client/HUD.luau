--!strict
-- In-fight HUD + spectator bar + results screen + toasts.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Ranks = require(Shared.Ranks)

local UI = require(script.Parent.UIKit)
local ClientState = require(script.Parent.ClientState)
local FX = require(script.Parent.FX)
local InputController = require(script.Parent.InputController)

local C = UI.Colors
local F = UI.Fonts

local HUD = {}
HUD.onBackToMenu = function() end

local player = Players.LocalPlayer
local gui: ScreenGui
local fight: Frame
local spectate: Frame
local announcer: TextLabel
local announcerScale: UIScale
local koFrame: Frame
local koNumber: TextLabel
local koLabel: TextLabel
local mashFrame: Frame
local setMash: (number, boolean?) -> ()
local edge: Frame
local combo: TextLabel
local roundLabel: TextLabel
local timerLabel: TextLabel
local special: TextLabel
local toastHolder: Frame
local results: Frame
local adrenaline: Frame? = nil

type Side = {
	frame: Frame,
	name: TextLabel,
	sub: TextLabel,
	setHP: (number, boolean?) -> (),
	setST: (number, boolean?) -> (),
	pips: { Frame },
	armor: TextLabel,
	lastHP: number,
}
local sides: { Side } = {}
local specSides: { { name: TextLabel, set: (number, boolean?) -> () } } = {}

---------------------------------------------------------------------------
local function buildSide(parent: Instance, flip: boolean): Side
	local frame = UI.new("Frame", {
		Size = UDim2.new(0.4, 0, 0, 96),
		AnchorPoint = Vector2.new(if flip then 1 else 0, 0),
		Position = if flip then UDim2.new(1, -30, 0, 24) else UDim2.new(0, 30, 0, 24),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local align = if flip then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	local name = UI.text({ Text = "", Font = F.Head, TextSize = 26, TextXAlignment = align, Size = UDim2.new(1, 0, 0, 28), Parent = frame })
	UI.new("UIStroke", { Thickness = 1.5, Transparency = 0.3, Parent = name })
	local sub = UI.text({ Text = "", Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, TextXAlignment = align, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 28), Parent = frame })
	local hp, setHP = UI.bar({ Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 46), Color = Color3.fromRGB(214, 36, 36), Flip = flip, Corner = 2 })
	hp.Parent = frame
	local st, setST = UI.bar({ Size = UDim2.new(0.7, 0, 0, 7), Position = if flip then UDim2.new(0.3, 0, 0, 72) else UDim2.fromOffset(0, 72), Color = Color3.fromRGB(240, 190, 60), Flip = flip, Corner = 2 })
	st.Parent = frame
	local armor = UI.text({ Text = "", Font = F.Bold, TextSize = 12, TextColor3 = C.Steel, TextXAlignment = align, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 82), Parent = frame })
	local pips = {}
	for i = 1, 2 do
		local pip = UI.new("Frame", {
			Size = UDim2.fromOffset(14, 14),
			AnchorPoint = Vector2.new(if flip then 0 else 1, 0),
			Position = if flip then UDim2.new(0, (i - 1) * 20, 0, 8) else UDim2.new(1, -(i - 1) * 20, 0, 8),
			BackgroundColor3 = C.Line,
			Rotation = 45,
			Parent = frame,
			[UI.Children] = { UI.stroke(C.Chalk, 1, 0.4) },
		})
		table.insert(pips, pip)
	end
	return { frame = frame, name = name, sub = sub, setHP = setHP, setST = setST, pips = pips, armor = armor, lastHP = 1 }
end

function HUD.announce(text: string, color: Color3?, hold: number?)
	announcer.Text = text
	announcer.TextColor3 = color or C.Chalk
	announcer.TextTransparency = 0
	announcerScale.Scale = 1.6
	UI.tween(announcerScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	local token = {}
	HUD._announceToken = token
	task.delay(hold or 1.1, function()
		if HUD._announceToken == token then
			UI.tween(announcer, 0.3, { TextTransparency = 1 })
		end
	end)
end
HUD._announceToken = nil :: any

function HUD.toast(text: string, color: Color3?)
	local t = UI.new("Frame", {
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.1,
		Parent = toastHolder,
		[UI.Children] = {
			UI.corner(4),
			UI.stroke(color or C.Line, 1, 0.2),
			UI.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }),
			UI.text({ Text = text, Font = F.Head, TextSize = 17, TextColor3 = color or C.Chalk, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1) }),
		},
	})
	task.delay(3.2, function()
		t:Destroy()
	end)
end

function HUD.hideResults()
	results.Visible = false
end

local function hideResults()
	results.Visible = false
end

function HUD.showResults(final: { [string]: any }, mine: boolean)
	for _, c in results:GetChildren() do
		if c.Name ~= "Bg" then
			c:Destroy()
		end
	end
	results.Visible = true
	local me = final.results and final.results[tostring(player.UserId)]
	local won = me and me.won
	local headline = if not mine then (string.upper(final.winnerName) .. " WINS") elseif won then "VICTORY" else "DEFEAT"
	local box = UI.new("Frame", { Size = UDim2.fromOffset(560, 380), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = results })
	local h = UI.text({ Text = headline, Font = F.Chalk, TextSize = 96, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = if won then C.Accent elseif mine then C.Blood else C.Chalk, Size = UDim2.new(1, 0, 0, 110), Parent = box })
	local hs = UI.new("UIScale", { Scale = 1.4, Parent = h })
	UI.tween(hs, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	UI.text({ Text = "BY " .. tostring(final.method), Font = F.Head, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 110), Parent = box })
	if me then
		local sign = if me.delta >= 0 then "+" else ""
		UI.text({ Text = ("<b>%s%d REP</b>"):format(sign, me.delta), Font = F.Black, TextSize = 34, TextColor3 = if me.delta >= 0 then C.Good else C.Blood, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 156), Parent = box })
		local rank = Ranks.forPoints(me.points)
		UI.text({ Text = rank.name .. "  ·  " .. me.points .. " REP", Font = F.Head, TextSize = 18, TextColor3 = rank.color, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 200), Parent = box })
		local bar, set = UI.bar({ Size = UDim2.new(0.7, 0, 0, 8), Position = UDim2.new(0.15, 0, 0, 228), Color = rank.color })
		bar.Parent = box
		set(0, true)
		task.delay(0.4, function()
			set(Ranks.progress(me.points))
		end)
		if me.rankedUp then
			local ru = UI.text({ Text = "RANK UP!", Font = F.Chalk, TextSize = 30, TextColor3 = C.Accent, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 244), Parent = box })
			local rs = UI.new("UIScale", { Scale = 0.3, Parent = ru })
			task.delay(0.9, function()
				UI.tween(rs, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
		UI.text({ Text = ("DAMAGE %d   ·   HITS %d   ·   PARRIES %d"):format(me.damage, me.hits, me.parries), Font = F.Bold, TextSize = 13, TextColor3 = C.Muted, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 286), Parent = box })
	end
	if mine then
		UI.button({ Text = "BACK TO MENU", Primary = true, Size = UDim2.fromOffset(220, 46), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 320) }, function()
			hideResults()
			HUD.onBackToMenu()
		end).Parent = box
	end
	task.delay(Config.MATCH_END_SECONDS + 4, function()
		if results.Visible then
			hideResults()
			if mine then
				HUD.onBackToMenu()
			end
		end
	end)
end

---------------------------------------------------------------------------
function HUD.build()
	gui = UI.new("ScreenGui", { Name = "TheCageHUD", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 5, Parent = player:WaitForChild("PlayerGui") })

	edge = UI.vignette(gui, Color3.fromRGB(200, 0, 0), 0.22, 0.2)
	edge.Visible = false
	local adr = UI.vignette(gui, Color3.fromRGB(150, 0, 10), 0.16, 0.3)
	adr.Visible = false
	adrenaline = adr

	fight = UI.new("Frame", { Name = "Fight", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	-- dark top band so the bars read over bright lights
	UI.new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = Color3.new(0, 0, 0), Parent = fight, [UI.Children] = { UI.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.35, 1) }) } })
	sides[1] = buildSide(fight, false)
	sides[2] = buildSide(fight, true)
	roundLabel = UI.text({ Text = "ROUND 1", Font = F.Head, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(160, 22), Parent = fight })
	timerLabel = UI.text({ Text = "3:00", Font = F.Black, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 44), Size = UDim2.fromOffset(160, 40), Parent = fight })
	combo = UI.text({ Text = "", Font = F.Chalk, TextSize = 40, TextColor3 = C.Accent, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 40, 0.42, 0), Size = UDim2.fromOffset(300, 50), Rotation = -4, Parent = fight })
	special = UI.text({ Text = "", Font = F.Bold, TextSize = 13, TextColor3 = C.Muted, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(700, 18), Parent = fight })

	announcer = UI.text({ Text = "", Font = F.Chalk, TextSize = 110, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.new(1, 0, 0, 140), TextTransparency = 1, Parent = gui })
	UI.new("UIStroke", { Thickness = 3, Transparency = 0.2, Parent = announcer })
	announcerScale = UI.new("UIScale", { Parent = announcer })

	koFrame = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	koNumber = UI.text({ Text = "7", Font = F.Chalk, TextSize = 150, TextColor3 = C.Blood, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(300, 170), Parent = koFrame })
	UI.new("UIStroke", { Thickness = 3, Parent = koNumber })
	koLabel = UI.text({ Text = "", Font = F.Head, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.74), Size = UDim2.fromOffset(600, 30), Parent = koFrame })
	mashFrame = UI.new("Frame", { Size = UDim2.fromOffset(420, 70), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.83), BackgroundTransparency = 1, Parent = koFrame })
	local mb, sm = UI.bar({ Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 40), Color = C.Accent })
	mb.Parent = mashFrame
	setMash = sm
	UI.text({ Text = "MASH  [SPACE]  /  (A)  TO GET UP", Font = F.Black, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30), Parent = mashFrame })

	spectate = UI.new("Frame", { Size = UDim2.fromOffset(520, 54), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.2, Visible = false, Parent = gui, [UI.Children] = { UI.corner(6), UI.stroke(C.Line) } })
	UI.text({ Text = "LIVE", Font = F.Black, TextSize = 12, TextColor3 = C.Blood, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(40, 54), Position = UDim2.fromOffset(240, 0), Parent = spectate })
	for i = 1, 2 do
		local x = if i == 1 then 12 else 288
		local n = UI.text({ Text = "", Font = F.Head, TextSize = 15, Size = UDim2.fromOffset(220, 20), Position = UDim2.fromOffset(x, 6), TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right, Parent = spectate })
		local b, s = UI.bar({ Size = UDim2.fromOffset(220, 10), Position = UDim2.fromOffset(x, 32), Color = Color3.fromRGB(214, 36, 36), Flip = i == 2 })
		b.Parent = spectate
		specSides[i] = { name = n, set = s }
	end

	toastHolder = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 200), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -60), BackgroundTransparency = 1, Parent = gui })
	local tl = UI.list(Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center)
	tl.VerticalAlignment = Enum.VerticalAlignment.Bottom
	tl.Parent = toastHolder

	results = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	UI.new("Frame", { Name = "Bg", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, Parent = results })

	-- combo counter + hit feedback
	local comboN, comboAt = 0, 0
	FX.onLocalHit = function(data, involved)
		if involved == "attacker" and data.dmg then
			if os.clock() - comboAt < Config.COMBO_WINDOW + 0.4 then
				comboN += 1
			else
				comboN = 1
			end
			comboAt = os.clock()
			if comboN >= 2 then
				combo.Text = comboN .. " HITS" .. (if data.counter then "  COUNTER!" else "")
				combo.TextTransparency = 0
				local s = combo:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = combo })
				s.Scale = 1.3
				UI.tween(s, 0.2, { Scale = 1 })
			elseif data.counter then
				HUD.announce("COUNTER!", C.Accent, 0.6)
			end
		end
	end
	task.spawn(function()
		while gui.Parent do
			if os.clock() - comboAt > 1.4 and combo.TextTransparency < 1 then
				UI.tween(combo, 0.3, { TextTransparency = 1 })
			end
			task.wait(0.2)
		end
	end)
	InputController.flash = function(text: string)
		HUD.toast(text, C.Muted)
	end
	InputController.onMash = function()
		local s = mashFrame:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = mashFrame })
		s.Scale = 1.06
		UI.tween(s, 0.1, { Scale = 1 })
	end

	RunService.RenderStepped:Connect(HUD.update)
end

---------------------------------------------------------------------------
local lastState = ""
local lastCountdown = -1

local function modelOf(i: number): Model?
	local slots = ClientState.match.slots
	return slots and slots[i] and slots[i].model
end

function HUD.update()
	local m = ClientState.match
	local mySlot = ClientState.mySlot()
	local inMatch = m.state ~= "idle" and m.slots ~= nil
	fight.Visible = inMatch and mySlot ~= nil and not ClientState.inMenu
	spectate.Visible = inMatch and mySlot == nil and not ClientState.inMenu and m.state ~= "matchEnd"

	if not inMatch then
		koFrame.Visible = false
		edge.Visible = false
		FX.setHealthGrade(1, false)
		return
	end

	-- order sides so you are always on the left (matches the side-view camera)
	local order = if mySlot == 2 then { 2, 1 } else { 1, 2 }
	for sideIdx, slotIdx in order do
		local slot = m.slots[slotIdx]
		local model = slot.model :: Model?
		local maxHp = if model then (model:GetAttribute("MaxHP") or Config.MAX_HP) :: number else Config.MAX_HP
		local hp = if model then (model:GetAttribute("HP") or maxHp) :: number else 0
		local st = if model then (model:GetAttribute("Stamina") or Config.MAX_STAMINA) :: number else 0
		if fight.Visible then
			local s = sides[sideIdx]
			s.name.Text = string.upper(slot.name)
			s.sub.Text = slot.rank .. "  ·  " .. slot.styleName
			local frac = hp / maxHp
			if math.abs(frac - s.lastHP) > 0.001 then
				s.setHP(frac)
				s.lastHP = frac
			end
			s.setST(st / Config.MAX_STAMINA, true)
			for i, pip in s.pips do
				pip.Visible = m.rounds >= 3 or i == 1
				pip.BackgroundColor3 = if slot.wins >= i then C.Accent else C.Line
			end
			if model and model:GetAttribute("Armored") then
				local helm = model:GetAttribute("Helmet") or 0
				local vest = model:GetAttribute("Vest") or 0
				s.armor.Text = ("HELMET %s   VEST %s"):format(if helm > 0 then tostring(math.ceil(helm)) else "<font color=\"#c41c1c\">BROKEN</font>", if vest > 0 then tostring(math.ceil(vest)) else "<font color=\"#c41c1c\">BROKEN</font>")
				s.armor.RichText = true
			elseif model and model:GetAttribute("Rules") == "dogfight" then
				-- injury readout: each region turns from white to red as it nears SERIOUS
				local parts = {}
				for _, k in { "head", "body", "larm", "rarm", "lleg", "rleg" } do
					local v = (model:GetAttribute("Inj_" .. k) or 0) :: number
					local frac = math.clamp(v / (Config.INJURY_LIMITS :: any)[k], 0, 1)
					local c = Color3.fromRGB(230, 230, 225):Lerp(Color3.fromRGB(230, 30, 30), frac)
					local label = ({ head = "HEAD", body = "RIBS", larm = "L.ARM", rarm = "R.ARM", lleg = "L.LEG", rleg = "R.LEG" })[k]
					table.insert(parts, ("<font color=\"#%s\">%s %d%%</font>"):format(c:ToHex(), label, math.floor(frac * 100)))
				end
				s.armor.Text = table.concat(parts, "  ")
				s.armor.RichText = true
			else
				s.armor.Text = ""
			end
		end
		if spectate.Visible then
			specSides[sideIdx].name.Text = string.upper(slot.name)
			specSides[sideIdx].set(hp / maxHp, true)
		end
	end

	-- round + timer
	roundLabel.Text = if m.mode == "dogfight" then "DOGFIGHT · TO THE DEATH" else (if m.mode == "spartan" then "SPARTAN · " else "") .. "ROUND " .. tostring(m.round)
	local now = workspace:GetServerTimeNow()
	if m.state == "fight" then
		local left = math.max(0, m.endsAt - now)
		timerLabel.Text = ("%d:%02d"):format(left // 60, math.floor(left % 60))
	else
		timerLabel.Text = "-:--"
	end

	-- state changes -> announcer
	if m.state ~= lastState then
		local prev = lastState
		lastState = m.state
		if m.state == "intro" then
			HUD.announce(if m.round == 1 then (if m.mode == "spartan" then "SPARTAN" elseif m.mode == "dogfight" then "DOGFIGHT" else "FIGHT CLUB") else "ROUND " .. m.round, if m.mode == "dogfight" then C.Blood else C.Chalk, 2)
			InputController.resetLocal()
		elseif m.state == "fight" and prev == "countdown" then
			HUD.announce("FIGHT!", C.Accent, 0.8)
		elseif m.state == "roundEnd" or m.state == "matchEnd" then
			local r = m.lastResult
			if r then
				local txt = if r.method == "KO" then "K.O." elseif r.method == "RING OUT" then "RING OUT!" elseif r.method == "FORFEIT" then "FORFEIT" elseif r.method == "DEATH" then "DEAD" elseif r.method == "SERIOUS INJURY" then (m.injuryText or "CAN'T CONTINUE") else "DECISION"
				HUD.announce(txt, if r.method == "KO" or r.method == "DEATH" or r.method == "SERIOUS INJURY" then C.Blood else C.Accent, 2.6)
			end
			if m.state == "matchEnd" and m.final then
				task.delay(2.4, function()
					HUD.showResults(m.final, mySlot ~= nil)
				end)
			end
		end
	end
	if m.state == "countdown" then
		local n = math.ceil(m.endsAt - now)
		if n ~= lastCountdown and n > 0 then
			lastCountdown = n
			HUD.announce(tostring(n), C.Chalk, 0.7)
		end
	else
		lastCountdown = -1
	end

	-- DogFight adrenaline: a red heartbeat pulse at the screen edges
	if adrenaline then
		local on = fight.Visible and m.mode == "dogfight" and m.state == "fight"
		adrenaline.Visible = on
		if on then
			local beat = os.clock() % 0.8
			local pulse = math.max(0, 1 - beat / 0.18) + math.max(0, 1 - math.abs(beat - 0.26) / 0.12) * 0.6
			for _, f in adrenaline:GetChildren() do
				if f:IsA("Frame") then
					f.BackgroundTransparency = 1 - math.clamp(pulse, 0, 1) * 0.35
				end
			end
		end
	end

	-- knockdown count + get-up meter
	local anyDown = false
	for i = 1, 2 do
		local model = modelOf(i)
		if model and model:GetAttribute("Downed") and m.state == "fight" and model:GetAttribute("Rules") ~= "dogfight" then
			anyDown = true
			local at = (model:GetAttribute("DownedAt") or now) :: number
			local remain = Config.KO_COUNT_SECONDS - (now - at)
			local count = math.clamp(math.ceil(remain), 0, Config.KO_COUNT_SECONDS)
			if koNumber.Text ~= tostring(count) then
				koNumber.Text = tostring(count)
				local s = koNumber:FindFirstChildOfClass("UIScale") or UI.new("UIScale", { Parent = koNumber })
				s.Scale = 1.5
				UI.tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			local mine = model == player.Character
			koLabel.Text = if mine then "YOU'RE DOWN - GET UP!" else string.upper(model.Name) .. " IS DOWN"
			mashFrame.Visible = mine
			if mine then
				setMash((model:GetAttribute("GetupProgress") or 0) :: number, true)
			end
		end
	end
	koFrame.Visible = anyDown and not ClientState.inMenu

	-- edge warning + health grading for my fighter
	local myChar = player.Character
	local root = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if fight.Visible and root and m.state == "fight" then
		local d = Vector2.new(root.Position.X - Config.ARENA_CENTER.X, root.Position.Z - Config.ARENA_CENTER.Z).Magnitude
		local gap = Config.RING_RADIUS - d
		edge.Visible = gap < 4.5 and m.mode ~= "dogfight"
		if edge.Visible then
			local k = math.clamp(1 - gap / 4.5, 0, 1)
			for _, f in edge:GetChildren() do
				if f:IsA("Frame") then
					f.BackgroundTransparency = 1 - k * (0.55 + math.sin(os.clock() * 10) * 0.15)
				end
			end
		end
		local myMax = ((myChar :: Model):GetAttribute("MaxHP") or Config.MAX_HP) :: number
		local hp = ((myChar :: Model):GetAttribute("HP") or myMax) :: number
		FX.setHealthGrade(hp / myMax, (myChar :: Model):GetAttribute("Downed") == true)
		local cd = InputController.cooldownRemaining()
		special.Text = "LMB light · RMB heavy · E kick · R signature" .. (if cd > 0 then (" (%.1fs)"):format(cd) else " READY") .. " · hold F guard (tap to PARRY) · Q dodge · A/D move · W/S circle"
	else
		edge.Visible = false
		FX.setHealthGrade(1, false)
	end
end

return HUD
