--!strict
--[[
	THE CAGE - main menu.
	The live 3D garage is the background (cinematic camera + blur/DOF), with a vignette and
	a darkened left column for the title and navigation.

	PLAY        Play Online (matchmaking queue) / Private Lobby (create or join by code) /
	            Training vs bots (4 levels) - each in Fight Club or Spartan, 1 round or Bo3
	STYLE       pick a fighting style, live 3D preview of your own avatar performing it
	MOVES       every combo string for your style + controls
	RECORD      rank, REP, progress to next rank, career stats, rank ladder
	LEADERBOARD top fighters by REP
	SETTINGS    blood, camera shake, southpaw stance
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local MoveData = require(Shared.Moves)
local Ranks = require(Shared.Ranks)
local Remotes = require(Shared.Remotes)
local AnimationLibrary = require(Shared.AnimationLibrary)

local UI = require(script.Parent.UIKit)
local ClientState = require(script.Parent.ClientState)
local RigAnimator = require(script.Parent.RigAnimator)

local LobbyRemote = Remotes.event("Lobby")
local C = UI.Colors
local F = UI.Fonts

local Menu = {}
Menu.onWalkAround = function() end
Menu.onSettings = function(_s: { [string]: any }) end

local player = Players.LocalPlayer
local gui: ScreenGui
local root: Frame
local content: Frame
local pages: { [string]: Frame } = {}
local navButtons: { [string]: TextButton } = {}
local currentPage = ""
local refreshers: { [string]: () -> () } = {}
local queueBar: Frame
local queueLabel: TextLabel
local playerCard: Frame

---------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------
local function heading(parent: Instance, text: string, sub: string?, order: number?)
	local h = UI.new("Frame", { Size = UDim2.new(1, 0, 0, if sub then 66 else 44), BackgroundTransparency = 1, LayoutOrder = order or 0, Parent = parent })
	UI.text({ Text = text, Font = F.Head, TextSize = 34, Size = UDim2.new(1, 0, 0, 40), Parent = h })
	if sub then
		UI.text({ Text = sub, TextColor3 = C.Muted, TextSize = 15, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 42), Parent = h })
	end
	-- chalk underline
	UI.new("Frame", { Size = UDim2.fromOffset(70, 3), Position = UDim2.new(0, 0, 0, 40), BackgroundColor3 = C.Accent, Parent = h })
	return h
end

local function card(parent: Instance, size: UDim2, order: number?): Frame
	return UI.new("Frame", {
		Size = size,
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.08,
		LayoutOrder = order or 0,
		Parent = parent,
		[UI.Children] = { UI.corner(6), UI.stroke(C.Line, 1, 0.2), UI.padding(18) },
	})
end

local function newPage(name: string): Frame
	local p = UI.new("Frame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = content })
	pages[name] = p
	return p
end

local function showPage(name: string)
	if currentPage == name then
		return
	end
	currentPage = name
	for n, p in pages do
		if n == name then
			p.Visible = true
			p.Position = UDim2.fromOffset(30, 0)
			UI.tween(p, 0.35, { Position = UDim2.fromOffset(0, 0) })
		else
			p.Visible = false
		end
	end
	for n, b in navButtons do
		local on = n == name
		local bar = b:FindFirstChild("Bar") :: Frame
		local label = b:FindFirstChild("Label") :: TextLabel
		UI.tween(bar, 0.2, { Size = UDim2.new(0, if on then 4 else 0, 0.7, 0) })
		UI.tween(label, 0.2, { TextColor3 = if on then C.Accent else C.Chalk, Position = UDim2.fromOffset(if on then 16 else 0, 0) })
	end
	local r = refreshers[name]
	if r then
		r()
	end
end

---------------------------------------------------------------------------
-- PLAY page
---------------------------------------------------------------------------
local MODE_IDS = { "fightclub", "spartan", "dogfight" }
local MODE_NAMES = { "FIGHT CLUB", "SPARTAN", "DOGFIGHT" }
local DIFFS = { "easy", "normal", "hard", "brutal" }
local DIFF_NAMES = { "ROOKIE", "REGULAR", "VETERAN", "KING OF B3" }

local lobbyPanel: Frame
local lobbyState: { [string]: any }? = nil
local renderLobby: () -> ()

local function buildPlay()
	local page = newPage("PLAY")
	UI.list(Enum.FillDirection.Vertical, 16).Parent = page
	heading(page, "STEP INTO THE CAGE", "FIGHT CLUB & SPARTAN: touch the chalk or stay down 7s and you lose.   DOGFIGHT: caged, brass knuckles, adrenaline - to the death.", 1)

	local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 330), BackgroundTransparency = 1, LayoutOrder = 2, Parent = page })
	UI.list(Enum.FillDirection.Horizontal, 16).Parent = row

	-- ONLINE ----------------------------------------------------------------
	local online = card(row, UDim2.new(1 / 3, -11, 1, 0), 1)
	UI.list(Enum.FillDirection.Vertical, 10).Parent = online
	UI.text({ Text = "PLAY ONLINE", Font = F.Head, TextSize = 26, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, Parent = online })
	UI.text({ Text = "Ranked matchmaking against real fighters on this server. Wins earn REP, losses cost it.", TextColor3 = C.Muted, TextSize = 14, TextWrapped = true, Size = UDim2.new(1, 0, 0, 54), TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Parent = online })
	local oMode, oRounds = 1, 2
	UI.text({ Text = "MODE", Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 14), LayoutOrder = 3, Parent = online })
	local s1 = UI.segmented(MODE_NAMES, oMode, function(i)
		oMode = i
	end, 250)
	s1.LayoutOrder = 4
	s1.Parent = online
	UI.text({ Text = "ROUNDS", Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 14), LayoutOrder = 5, Parent = online })
	local s2 = UI.segmented({ "1 ROUND", "BEST OF 3" }, oRounds, function(i)
		oRounds = i
	end, 250)
	s2.LayoutOrder = 6
	s2.Parent = online
	UI.new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, LayoutOrder = 7, Parent = online })
	UI.button({ Text = "FIND OPPONENT", Primary = true, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 8 }, function()
		LobbyRemote:FireServer("queue", { mode = MODE_IDS[oMode], rounds = if oRounds == 2 then 3 else 1 })
		ClientState.queued = { mode = MODE_NAMES[oMode], rounds = if oRounds == 2 then 3 else 1, t = os.clock(), kind = "online" }
		Menu.refreshQueue()
	end).Parent = online

	-- PRIVATE LOBBY ------------------------------------------------------------
	lobbyPanel = card(row, UDim2.new(1 / 3, -11, 1, 0), 2)
	renderLobby = function()
		for _, c in lobbyPanel:GetChildren() do
			if not (c:IsA("UICorner") or c:IsA("UIStroke") or c:IsA("UIPadding")) then
				c:Destroy()
			end
		end
		UI.list(Enum.FillDirection.Vertical, 10).Parent = lobbyPanel
		UI.text({ Text = "PRIVATE LOBBY", Font = F.Head, TextSize = 26, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, Parent = lobbyPanel })
		local l = lobbyState
		if not l then
			UI.text({ Text = "Settle it with a friend. Create a lobby and share the code, or enter theirs.", TextColor3 = C.Muted, TextSize = 14, TextWrapped = true, Size = UDim2.new(1, 0, 0, 54), TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Parent = lobbyPanel })
			UI.button({ Text = "CREATE LOBBY", Primary = true, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 3 }, function()
				LobbyRemote:FireServer("createLobby")
			end).Parent = lobbyPanel
			UI.text({ Text = "OR JOIN WITH A CODE", Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 4, Parent = lobbyPanel })
			local box = UI.new("TextBox", {
				Size = UDim2.new(1, 0, 0, 48),
				BackgroundColor3 = C.Bg,
				Text = "",
				PlaceholderText = "CODE",
				PlaceholderColor3 = C.Line,
				TextColor3 = C.Chalk,
				Font = F.Black,
				TextSize = 26,
				ClearTextOnFocus = false,
				LayoutOrder = 5,
				Parent = lobbyPanel,
				[UI.Children] = { UI.corner(4), UI.stroke(C.Line) },
			}) :: TextBox
			box:GetPropertyChangedSignal("Text"):Connect(function()
				local up = string.upper(string.gsub(box.Text, "[^%w]", ""))
				if #up > 6 then
					up = string.sub(up, 1, 6)
				end
				if up ~= box.Text then
					box.Text = up
				end
			end)
			UI.button({ Text = "JOIN", Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 6 }, function()
				if #box.Text > 0 then
					LobbyRemote:FireServer("joinLobby", box.Text)
				end
			end).Parent = lobbyPanel
			return
		end
		local isHost = l.hostId == player.UserId
		local codeRow = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = C.Bg, LayoutOrder = 2, Parent = lobbyPanel, [UI.Children] = { UI.corner(4), UI.stroke(C.AccentDim) } })
		UI.text({ Text = "CODE", Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(0, 60, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = codeRow })
		UI.text({ Text = l.code, Font = F.Black, TextSize = 32, TextColor3 = C.Accent, Size = UDim2.new(1, -80, 1, 0), Position = UDim2.fromOffset(70, 0), Parent = codeRow })
		for i = 1, 2 do
			local m = l.members[i]
			local slot = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.PanelLight, LayoutOrder = 2 + i, Parent = lobbyPanel, [UI.Children] = { UI.corner(4) } })
			UI.text({ Text = if m then ("<b>%s</b>  <font color=\"#8c8a84\">%s · %s</font>%s"):format(m.name, m.rank, m.style, if m.host then "  <font color=\"#ff9428\">HOST</font>" else "") else "<font color=\"#5a5a5e\">Waiting for opponent...</font>", TextSize = 14, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = slot })
		end
		local modeIdx = if l.mode == "spartan" then 2 elseif l.mode == "dogfight" then 3 else 1
		local seg = UI.segmented(MODE_NAMES, modeIdx, function(i)
			LobbyRemote:FireServer("lobbyConfig", { mode = MODE_IDS[i] })
		end, 250)
		seg.LayoutOrder = 5
		seg.Parent = lobbyPanel
		local seg2 = UI.segmented({ "1 ROUND", "BEST OF 3" }, if l.rounds == 3 then 2 else 1, function(i)
			LobbyRemote:FireServer("lobbyConfig", { rounds = if i == 2 then 3 else 1 })
		end, 250)
		seg2.LayoutOrder = 6
		seg2.Parent = lobbyPanel
		if not isHost then
			seg.Active = false
			seg2.Active = false
		end
		local btnRow = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = 7, Parent = lobbyPanel })
		UI.list(Enum.FillDirection.Horizontal, 8).Parent = btnRow
		if isHost then
			UI.button({ Text = "START FIGHT", Primary = true, Size = UDim2.new(0.62, -4, 1, 0), LayoutOrder = 1 }, function()
				LobbyRemote:FireServer("lobbyStart")
			end).Parent = btnRow
		else
			UI.text({ Text = "Host starts the fight", TextColor3 = C.Muted, TextSize = 13, Size = UDim2.new(0.62, -4, 1, 0), LayoutOrder = 1, Parent = btnRow })
		end
		UI.button({ Text = "LEAVE", Size = UDim2.new(0.38, -4, 1, 0), LayoutOrder = 2 }, function()
			LobbyRemote:FireServer("leaveLobby")
		end).Parent = btnRow
	end
	renderLobby()

	-- TRAINING -------------------------------------------------------------------
	local train = card(row, UDim2.new(1 / 3, -11, 1, 0), 3)
	UI.list(Enum.FillDirection.Vertical, 10).Parent = train
	UI.text({ Text = "TRAINING", Font = F.Head, TextSize = 26, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, Parent = train })
	UI.text({ Text = "Fight a bot in either mode. Learn your combos and parry timing. Small REP rewards.", TextColor3 = C.Muted, TextSize = 14, TextWrapped = true, Size = UDim2.new(1, 0, 0, 40), TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Parent = train })
	local tMode, tDiff, tRounds = 1, 2, 1
	local tm = UI.segmented(MODE_NAMES, tMode, function(i)
		tMode = i
	end, 250)
	tm.LayoutOrder = 3
	tm.Parent = train
	local tr = UI.segmented({ "1 ROUND", "BEST OF 3" }, tRounds, function(i)
		tRounds = i
	end, 250)
	tr.LayoutOrder = 4
	tr.Parent = train
	UI.text({ Text = "OPPONENT LEVEL", Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 14), LayoutOrder = 5, Parent = train })
	local dd = UI.segmented({ "1", "2", "3", "4" }, tDiff, function(i)
		tDiff = i
	end, 250)
	dd.LayoutOrder = 6
	dd.Parent = train
	local diffLabel = UI.text({ Text = DIFF_NAMES[tDiff], Font = F.Head, TextSize = 16, TextColor3 = C.Accent, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 7, Parent = train })
	task.spawn(function()
		while train.Parent do
			diffLabel.Text = "LEVEL " .. tDiff .. "  ·  " .. DIFF_NAMES[tDiff]
			task.wait(0.15)
		end
	end)
	UI.button({ Text = "FIGHT BOT", Primary = true, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 8 }, function()
		LobbyRemote:FireServer("queue", { mode = MODE_IDS[tMode], rounds = if tRounds == 2 then 3 else 1, bot = DIFFS[tDiff] })
		ClientState.queued = { mode = MODE_NAMES[tMode] .. " TRAINING", rounds = if tRounds == 2 then 3 else 1, t = os.clock(), kind = "bot" }
		Menu.refreshQueue()
	end).Parent = train

	-- bottom row: walk around / spectate
	local bottom = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, LayoutOrder = 3, Parent = page })
	UI.list(Enum.FillDirection.Horizontal, 12).Parent = bottom
	UI.button({ Text = "WALK THE GARAGE  [M]", Size = UDim2.fromOffset(260, 44), LayoutOrder = 1 }, function()
		Menu.onWalkAround()
	end).Parent = bottom
	UI.text({ Text = "Spectate fights in person, taunt with 1-8, press M to return here.", TextColor3 = C.Muted, TextSize = 13, Size = UDim2.new(1, -280, 1, 0), LayoutOrder = 2, Parent = bottom })
end

---------------------------------------------------------------------------
-- STYLE page (with live 3D preview)
---------------------------------------------------------------------------
local previewModel: Model? = nil
local previewStyle = "boxing"
local previewInfo: { [string]: TextLabel } = {}
local statFills: { [string]: { Frame } } = {}
local styleButtons: { [string]: TextButton } = {}

local function selectPreview(id: string)
	previewStyle = id
	local s = MoveData.getStyle(id)
	previewInfo.Name.Text = s.name
	previewInfo.Tag.Text = "\"" .. s.tagline .. "\""
	previewInfo.Desc.Text = s.description
	for stat, pips in statFills do
		local v = (s.stats :: any)[stat] :: number
		for i, pip in pips do
			UI.tween(pip, 0.25, { BackgroundColor3 = if i <= v then C.Accent else C.Line })
		end
	end
	local prof = ClientState.profile
	for sid, b in styleButtons do
		local label = b:FindFirstChild("Label") :: TextLabel
		local chosen = prof and prof.style == sid
		label.Text = MoveData.getStyle(sid).name .. (if chosen then "  ✓" else "")
		b.BackgroundColor3 = if sid == id then C.Line else C.PanelLight
	end
	if previewModel then
		RigAnimator.setBase(previewModel, s.idle)
	end
end

local function buildPreviewRig(viewport: ViewportFrame)
	local wm = UI.new("WorldModel", { Parent = viewport })
	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	cam.Parent = viewport
	viewport.CurrentCamera = cam
	task.spawn(function()
		local char = player.Character or player.CharacterAdded:Wait()
		task.wait(1)
		char.Archivable = true
		local clone = char:Clone()
		if not clone then
			return
		end
		for _, d in clone:GetDescendants() do
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
				d:Destroy()
			end
		end
		local hrp = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, d in clone:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = d == hrp
			end
		end
		clone:PivotTo(CFrame.new(0, 3, 0))
		clone.Parent = wm
		previewModel = clone
		RigAnimator.addRig(clone, true)
		RigAnimator.setBase(clone, MoveData.getStyle(previewStyle).idle)
		cam.CFrame = CFrame.lookAt(Vector3.new(4.2, 4.2, -8.5), Vector3.new(0, 2.6, 0))
		-- cycle through the style's moves
		while clone.Parent do
			task.wait(1.6)
			if currentPage == "STYLE" then
				local s = MoveData.getStyle(previewStyle)
				local list = MoveData.comboList(s)
				local pick = list[math.random(1, #list)]
				if pick then
					RigAnimator.play(clone, pick.move.anim, s.speedMult)
				end
			end
		end
	end)
end

local function buildStyle()
	local page = newPage("STYLE")
	heading(page, "FIGHTING STYLE", "How you fight changes your stance, combos, speed, power and guard.")
	local body = UI.new("Frame", { Size = UDim2.new(1, 0, 1, -80), Position = UDim2.fromOffset(0, 80), BackgroundTransparency = 1, Parent = page })

	local list = UI.new("Frame", { Size = UDim2.new(0, 230, 1, 0), BackgroundTransparency = 1, Parent = body })
	UI.list(Enum.FillDirection.Vertical, 8).Parent = list
	for i, id in MoveData.SELECTABLE_STYLES do
		local b = UI.button({ Text = MoveData.getStyle(id).name, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = i }, function()
			selectPreview(id)
		end)
		b.Parent = list
		styleButtons[id] = b
	end
	UI.text({ Text = "SPARTAN style is used automatically in Spartan mode.", TextColor3 = C.Muted, TextSize = 12, TextWrapped = true, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 99, Parent = list })

	local view = UI.new("ViewportFrame", {
		Size = UDim2.new(0.42, -20, 1, 0),
		Position = UDim2.new(0, 250, 0, 0),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.25,
		Ambient = Color3.fromRGB(70, 70, 76),
		LightColor = Color3.fromRGB(255, 226, 190),
		LightDirection = Vector3.new(-0.6, -1, -0.4),
		Parent = body,
		[UI.Children] = { UI.corner(6), UI.stroke(C.Line) },
	}) :: ViewportFrame
	UI.new("Frame", { -- floor glow
		Size = UDim2.new(0.7, 0, 0, 3),
		Position = UDim2.new(0.15, 0, 0.9, 0),
		BackgroundColor3 = C.Chalk,
		BackgroundTransparency = 0.5,
		Parent = view,
	})
	buildPreviewRig(view)

	local info = card(body, UDim2.new(0.58, -270, 1, 0))
	info.Position = UDim2.new(0.42, 250, 0, 0)
	UI.list(Enum.FillDirection.Vertical, 10).Parent = info
	previewInfo.Name = UI.text({ Text = "", Font = F.Chalk, TextSize = 40, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 1, Parent = info })
	previewInfo.Tag = UI.text({ Text = "", Font = F.Head, TextSize = 17, TextColor3 = C.Accent, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 2, Parent = info })
	previewInfo.Desc = UI.text({ Text = "", TextSize = 14, TextColor3 = C.Muted, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, 0, 0, 74), LayoutOrder = 3, Parent = info })
	for i, stat in { "power", "speed", "defense", "reach" } do
		local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 3 + i, Parent = info })
		UI.text({ Text = string.upper(stat), Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(0, 90, 1, 0), Parent = row })
		local pips = {}
		for k = 1, 5 do
			table.insert(pips, UI.new("Frame", { Size = UDim2.new(0, 30, 0, 8), Position = UDim2.new(0, 90 + (k - 1) * 36, 0.5, -4), BackgroundColor3 = C.Line, Parent = row, [UI.Children] = { UI.corner(2) } }))
		end
		statFills[stat] = pips
	end
	UI.new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, LayoutOrder = 9, Parent = info })
	UI.button({ Text = "FIGHT WITH THIS STYLE", Primary = true, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 10 }, function()
		LobbyRemote:FireServer("style", previewStyle)
	end).Parent = info

	refreshers.STYLE = function()
		local prof = ClientState.profile
		selectPreview(if prof then prof.style else previewStyle)
	end
end

---------------------------------------------------------------------------
-- MOVES page
---------------------------------------------------------------------------
local function buildMoves()
	local page = newPage("MOVES")
	local h = heading(page, "MOVE LIST", "L = Light (LMB)   H = Heavy (RMB)   K = Kick (E)   S = Signature (R)   Hold F = Guard / tap = Parry   Q = Dodge")
	h.Size = UDim2.new(1, 0, 0, 70)
	local scroll = UI.new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -84),
		Position = UDim2.fromOffset(0, 84),
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.Accent,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = page,
	})
	UI.list(Enum.FillDirection.Vertical, 6).Parent = scroll
	refreshers.MOVES = function()
		for _, c in scroll:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local prof = ClientState.profile
		local styles = { if prof then prof.style else "boxing", "spartan" }
		local order = 0
		for _, sid in styles do
			local s = MoveData.getStyle(sid)
			order += 1
			local title = UI.new("Frame", { Size = UDim2.new(1, -10, 0, 36), BackgroundTransparency = 1, LayoutOrder = order, Parent = scroll })
			UI.text({ Text = s.name .. (if sid == "spartan" then "  (SPARTAN MODE)" else ""), Font = F.Head, TextSize = 22, TextColor3 = C.Accent, Size = UDim2.fromScale(1, 1), Parent = title })
			for _, entry in MoveData.comboList(s) do
				order += 1
				local m = entry.move
				local row = UI.new("Frame", { Size = UDim2.new(1, -10, 0, 38), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.15, LayoutOrder = order, Parent = scroll, [UI.Children] = { UI.corner(4) } })
				local chips = UI.new("Frame", { Size = UDim2.new(0, 170, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Parent = row })
				local cl = UI.list(Enum.FillDirection.Horizontal, 4)
				cl.VerticalAlignment = Enum.VerticalAlignment.Center
				cl.Parent = chips
				for i = 1, #entry.input do
					local ch = string.sub(entry.input, i, i)
					local chip = UI.keyChip(ch, if ch == "S" then C.AccentDim else nil)
					chip.LayoutOrder = i
					chip.Parent = chips
				end
				UI.text({ Text = "<b>" .. m.name .. "</b>", TextSize = 15, Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromOffset(190, 0), Parent = row })
				local tags = {}
				table.insert(tags, ("%d DMG"):format(math.floor(m.dmg * s.damageMult + 0.5)))
				if m.target == "body" then
					table.insert(tags, "BODY")
				elseif m.target == "legs" then
					table.insert(tags, "LEGS")
				end
				if m.heavy then
					table.insert(tags, "HEAVY")
				end
				if m.knockback >= 40 then
					table.insert(tags, "<font color=\"#ff9428\">RING-OUT THREAT</font>")
				end
				if not m.parryable then
					table.insert(tags, "<font color=\"#c41c1c\">UNPARRYABLE</font>")
				end
				if m.cooldown then
					table.insert(tags, ("%ds CD"):format(m.cooldown))
				end
				UI.text({ Text = table.concat(tags, "   "), TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(0.45, 0, 1, 0), Position = UDim2.new(0.55, 0, 0, 0), Parent = row })
			end
		end
	end
end

---------------------------------------------------------------------------
-- RECORD page
---------------------------------------------------------------------------
local function buildRecord()
	local page = newPage("RECORD")
	heading(page, "YOUR RECORD", "Win fights to earn REP and climb the ranks of the garage.")
	local body = UI.new("Frame", { Size = UDim2.new(1, 0, 1, -80), Position = UDim2.fromOffset(0, 80), BackgroundTransparency = 1, Parent = page })
	local left = card(body, UDim2.new(0.55, -8, 1, 0))
	local right = card(body, UDim2.new(0.45, -8, 1, 0))
	right.Position = UDim2.new(0.55, 8, 0, 0)
	refreshers.RECORD = function()
		for _, f in { left, right } do
			for _, c in f:GetChildren() do
				if not (c:IsA("UICorner") or c:IsA("UIStroke") or c:IsA("UIPadding")) then
					c:Destroy()
				end
			end
		end
		local prof = ClientState.profile or { points = 0, wins = 0, losses = 0, kos = 0, ringouts = 0, parries = 0, bestStreak = 0, streak = 0 }
		local rank, idx, nxt = Ranks.forPoints(prof.points)
		UI.text({ Text = "CURRENT RANK", Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 16), Parent = left })
		UI.text({ Text = rank.name, Font = F.Chalk, TextSize = 54, TextColor3 = rank.color, Size = UDim2.new(1, 0, 0, 64), Position = UDim2.fromOffset(0, 18), Parent = left })
		UI.text({ Text = ("<b>%d</b> REP"):format(prof.points), Font = F.Head, TextSize = 26, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 86), Parent = left })
		local bar, setBar = UI.bar({ Size = UDim2.new(1, 0, 0, 10), Position = UDim2.fromOffset(0, 124), Color = rank.color })
		bar.Parent = left
		setBar(Ranks.progress(prof.points), true)
		UI.text({ Text = if nxt then ("%d REP to %s"):format(nxt.min - prof.points, nxt.name) else "TOP OF THE GARAGE", TextSize = 13, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 138), Parent = left })
		local stats = {
			{ "WINS", prof.wins }, { "LOSSES", prof.losses },
			{ "KNOCKOUTS", prof.kos }, { "RING OUTS", prof.ringouts },
			{ "PARRIES", prof.parries }, { "BEST STREAK", prof.bestStreak },
			{ "WIN RATE", if prof.wins + prof.losses > 0 then math.floor(prof.wins / (prof.wins + prof.losses) * 100) .. "%" else "-" }, { "STREAK", prof.streak },
		}
		for i, st in stats do
			local col = (i - 1) % 2
			local r = math.floor((i - 1) / 2)
			local cell = UI.new("Frame", { Size = UDim2.new(0.5, -6, 0, 54), Position = UDim2.new(col * 0.5, col * 6, 0, 176 + r * 62), BackgroundColor3 = C.PanelLight, Parent = left, [UI.Children] = { UI.corner(4) } })
			UI.text({ Text = st[1], Font = F.Bold, TextSize = 11, TextColor3 = C.Muted, Size = UDim2.new(1, -16, 0, 14), Position = UDim2.fromOffset(10, 8), Parent = cell })
			UI.text({ Text = tostring(st[2]), Font = F.Black, TextSize = 22, Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(10, 24), Parent = cell })
		end
		UI.list(Enum.FillDirection.Vertical, 4).Parent = right
		UI.text({ Text = "RANK LADDER", Font = F.Head, TextSize = 20, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 0, Parent = right })
		for i, r in Ranks.List do
			local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = if i == idx then C.Line else C.PanelLight, BackgroundTransparency = if i == idx then 0 else 0.4, LayoutOrder = i, Parent = right, [UI.Children] = { UI.corner(4) } })
			UI.new("Frame", { Size = UDim2.new(0, 4, 1, -10), Position = UDim2.fromOffset(6, 5), BackgroundColor3 = r.color, Parent = row })
			UI.text({ Text = r.name, Font = F.Head, TextSize = 16, TextColor3 = if i <= idx then C.Chalk else C.Muted, Size = UDim2.new(0.6, 0, 1, 0), Position = UDim2.fromOffset(18, 0), Parent = row })
			UI.text({ Text = r.min .. " REP", TextSize = 12, TextColor3 = C.Muted, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.4, -12, 1, 0), Position = UDim2.new(0.6, 0, 0, 0), Parent = row })
		end
	end
end

---------------------------------------------------------------------------
-- LEADERBOARD page
---------------------------------------------------------------------------
local function buildLeaderboard()
	local page = newPage("LEADERBOARD")
	heading(page, "LEADERBOARD", "The most feared fighters in the garage.")
	local list = card(page, UDim2.new(1, 0, 1, -80))
	list.Position = UDim2.fromOffset(0, 80)
	local scroll = UI.new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = list })
	UI.list(Enum.FillDirection.Vertical, 4).Parent = scroll
	local loading = false
	refreshers.LEADERBOARD = function()
		if loading then
			return
		end
		loading = true
		task.spawn(function()
			local ok, rows = pcall(function()
				return Remotes.func("GetLeaderboard"):InvokeServer()
			end)
			loading = false
			for _, c in scroll:GetChildren() do
				if c:IsA("Frame") then
					c:Destroy()
				end
			end
			if not ok or type(rows) ~= "table" then
				return
			end
			for i, r in rows do
				local rank = Ranks.forPoints(r.points)
				local row = UI.new("Frame", { Size = UDim2.new(1, -8, 0, 36), BackgroundColor3 = if i <= 3 then C.Line else C.PanelLight, BackgroundTransparency = 0.2, LayoutOrder = i, Parent = scroll, [UI.Children] = { UI.corner(4) } })
				UI.text({ Text = "#" .. i, Font = F.Black, TextSize = 16, TextColor3 = if i == 1 then C.Accent else C.Muted, Size = UDim2.new(0, 50, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = row })
				UI.text({ Text = "<b>" .. tostring(r.name) .. "</b>", TextSize = 15, Size = UDim2.new(0.45, 0, 1, 0), Position = UDim2.fromOffset(64, 0), Parent = row })
				UI.text({ Text = rank.name, Font = F.Head, TextSize = 15, TextColor3 = rank.color, Size = UDim2.new(0.25, 0, 1, 0), Position = UDim2.new(0.5, 0, 0, 0), Parent = row })
				UI.text({ Text = tostring(r.points) .. " REP", Font = F.Bold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.22, -12, 1, 0), Position = UDim2.new(0.78, 0, 0, 0), Parent = row })
			end
		end)
	end
end

---------------------------------------------------------------------------
-- SETTINGS page
---------------------------------------------------------------------------
local function buildSettings()
	local page = newPage("SETTINGS")
	heading(page, "SETTINGS")
	local box = card(page, UDim2.new(0.6, 0, 0, 330))
	box.Position = UDim2.fromOffset(0, 70)
	UI.list(Enum.FillDirection.Vertical, 14).Parent = box
	local function row(label: string, desc: string, control: GuiObject, order: number)
		local r = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = order, Parent = box })
		UI.text({ Text = "<b>" .. label .. "</b>", TextSize = 16, Size = UDim2.new(0.55, 0, 0, 22), Parent = r })
		UI.text({ Text = desc, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(0.55, 0, 0, 18), Position = UDim2.fromOffset(0, 22), Parent = r })
		control.AnchorPoint = Vector2.new(1, 0.5)
		control.Position = UDim2.new(1, 0, 0.5, 0)
		control.Parent = r
	end
	local s = { blood = true, shake = 1 }
	local prof = ClientState.profile
	if prof and prof.settings then
		s.blood = prof.settings.blood ~= false
		s.shake = prof.settings.shake or 1
	end
	local blood = UI.segmented({ "ON", "OFF" }, if s.blood then 1 else 2, function(i)
		s.blood = i == 1
		Menu.onSettings(s)
	end, 200)
	row("BLOOD & GORE", "Blood spray, splatter and pooling", blood, 1)
	local shake = UI.segmented({ "OFF", "LOW", "FULL" }, if s.shake <= 0 then 1 elseif s.shake < 1 then 2 else 3, function(i)
		s.shake = ({ 0, 0.5, 1 })[i]
		Menu.onSettings(s)
	end, 200)
	row("CAMERA SHAKE", "Impact shake on hits", shake, 2)
	local sp = UI.segmented({ "ORTHODOX", "SOUTHPAW" }, if prof and prof.southpaw then 2 else 1, function(i)
		LobbyRemote:FireServer("southpaw", i == 2)
	end, 200)
	row("STANCE", "Southpaw mirrors every strike", sp, 3)
	UI.text({ Text = ("%d procedural R6 animations · Future lighting · %s"):format(AnimationLibrary.count(), Config.GAME_NAME), TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 10, Parent = box })
end

---------------------------------------------------------------------------
-- frame: title, nav, player card, queue bar
---------------------------------------------------------------------------
local function buildTitle(parent: Instance)
	local title = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Parent = parent })
	local big = UI.text({
		Text = Config.GAME_NAME,
		Font = F.Chalk,
		TextSize = 92,
		Size = UDim2.new(1, 0, 0, 110),
		Rotation = -2,
		Parent = title,
	})
	UI.new("UIStroke", { Color = Color3.fromRGB(0, 0, 0), Thickness = 2, Transparency = 0.35, Parent = big })
	-- chalk smear under the title
	UI.new("Frame", { Size = UDim2.new(0, 340, 0, 5), Position = UDim2.fromOffset(4, 112), Rotation = -2, BackgroundColor3 = C.Chalk, BackgroundTransparency = 0.25, Parent = title, [UI.Children] = { UI.corner(3), UI.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }) }) } })
	UI.text({ Text = "\"" .. Config.GAME_QUOTE .. "\"", Font = F.Head, TextSize = 20, TextColor3 = C.Accent, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(4, 126), Parent = title })
	UI.text({ Text = Config.GAME_SUBTITLE, Font = F.Bold, TextSize = 12, TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(4, 156), Parent = title })
	-- fluorescent-tube flicker on the title
	task.spawn(function()
		while big.Parent do
			task.wait(math.random() * 5 + 2)
			for _ = 1, math.random(2, 4) do
				big.TextTransparency = 0.6
				task.wait(0.04 + math.random() * 0.05)
				big.TextTransparency = 0
				task.wait(0.05 + math.random() * 0.08)
			end
		end
	end)
	return title
end

local function buildNav(parent: Instance)
	local nav = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 330), Position = UDim2.fromOffset(0, 216), BackgroundTransparency = 1, Parent = parent })
	UI.list(Enum.FillDirection.Vertical, 2).Parent = nav
	for i, name in { "PLAY", "STYLE", "MOVES", "RECORD", "LEADERBOARD", "SETTINGS" } do
		local b = UI.new("TextButton", {
			Name = name,
			Size = UDim2.new(1, 0, 0, 48),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = i,
			Parent = nav,
			[UI.Children] = {
				UI.new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(0, 0, 0.7, 0), BackgroundColor3 = C.Accent }),
				UI.text({ Name = "Label", Text = name, Font = F.Head, TextSize = 30, Size = UDim2.fromScale(1, 1) }),
			},
		}) :: TextButton
		b.MouseEnter:Connect(function()
			if currentPage ~= name then
				UI.tween(b:FindFirstChild("Label") :: TextLabel, 0.15, { Position = UDim2.fromOffset(8, 0), TextColor3 = Color3.new(1, 1, 1) })
			end
		end)
		b.MouseLeave:Connect(function()
			if currentPage ~= name then
				UI.tween(b:FindFirstChild("Label") :: TextLabel, 0.2, { Position = UDim2.fromOffset(0, 0), TextColor3 = C.Chalk })
			end
		end)
		b.Activated:Connect(function()
			UI.click()
			showPage(name)
		end)
		navButtons[name] = b
	end
end

local function buildPlayerCard(parent: Instance)
	playerCard = UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 86),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -30),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.15,
		Parent = parent,
		[UI.Children] = { UI.corner(6), UI.stroke(C.Line, 1, 0.3) },
	})
	local avatar = UI.new("ImageLabel", { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = C.PanelLight, Parent = playerCard, [UI.Children] = { UI.corner(4) } }) :: ImageLabel
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			avatar.Image = img
		end
	end)
	UI.text({ Name = "PName", Text = "<b>" .. player.DisplayName .. "</b>", TextSize = 17, Size = UDim2.new(1, -96, 0, 22), Position = UDim2.fromOffset(86, 10), Parent = playerCard })
	UI.text({ Name = "PRank", Text = "FRESH MEAT", Font = F.Head, TextSize = 16, Size = UDim2.new(1, -96, 0, 20), Position = UDim2.fromOffset(86, 32), Parent = playerCard })
	local bar, set = UI.bar({ Size = UDim2.new(1, -100, 0, 6), Position = UDim2.fromOffset(86, 58), Color = C.Accent })
	bar.Name = "PBar"
	bar.Parent = playerCard
	UI.text({ Name = "PRep", Text = "0 REP", Font = F.Bold, TextSize = 11, TextColor3 = C.Muted, Size = UDim2.new(1, -100, 0, 12), Position = UDim2.fromOffset(86, 66), Parent = playerCard })
	refreshers.__card = function()
		local prof = ClientState.profile
		if not prof then
			return
		end
		local rank = Ranks.forPoints(prof.points)
		local pr = playerCard:FindFirstChild("PRank") :: TextLabel
		pr.Text = rank.name
		pr.TextColor3 = rank.color
		local style = MoveData.getStyle(prof.style);
		(playerCard:FindFirstChild("PRep") :: TextLabel).Text = ("%d REP  ·  %s%s"):format(prof.points, style.name, if prof.southpaw then " (SOUTHPAW)" else "")
		set(Ranks.progress(prof.points), true)
	end
end

local function buildQueueBar(parent: Instance)
	queueBar = UI.new("Frame", {
		Size = UDim2.fromOffset(440, 56),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -30, 1, -30),
		BackgroundColor3 = C.Panel,
		Visible = false,
		Parent = parent,
		[UI.Children] = { UI.corner(6), UI.stroke(C.Accent, 1, 0.2) },
	})
	local dot = UI.new("Frame", { Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0, 18, 0.5, -5), BackgroundColor3 = C.Accent, Parent = queueBar, [UI.Children] = { UI.corner(5) } })
	queueLabel = UI.text({ Text = "", TextSize = 14, Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(40, 0), Parent = queueBar })
	UI.button({ Text = "CANCEL", Size = UDim2.fromOffset(90, 34), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -11, 0.5, 0), TextSize = 16 }, function()
		LobbyRemote:FireServer("leaveQueue")
		ClientState.queued = nil
		Menu.refreshQueue()
	end).Parent = queueBar
	task.spawn(function()
		while queueBar.Parent do
			local q = ClientState.queued
			if q and queueBar.Visible then
				local secs = math.floor(os.clock() - q.t)
				local busy = ClientState.match.state ~= "idle"
				local position = 0
				for i, e in ClientState.match.queue or {} do
					if e.userId == player.UserId then
						position = i
					end
				end
				queueLabel.Text = ("<b>%s</b> · %s   <font color=\"#8c8a84\">%02d:%02d%s</font>"):format(
					if q.kind == "bot" then "STARTING" else "SEARCHING",
					q.mode .. (if q.rounds == 3 then " · BO3" else ""),
					secs // 60, secs % 60,
					if busy and position > 0 then "  ·  circle busy, #" .. position .. " in line" else ""
				)
				dot.BackgroundTransparency = 0.5 + math.sin(os.clock() * 6) * 0.5
			end
			task.wait(0.1)
		end
	end)
end

function Menu.refreshQueue()
	if queueBar then
		queueBar.Visible = ClientState.queued ~= nil
	end
end

function Menu.refreshProfile()
	for _, r in refreshers do
		r()
	end
end

function Menu.setLobby(state: { [string]: any }?)
	lobbyState = state
	if renderLobby then
		renderLobby()
	end
end

---------------------------------------------------------------------------
function Menu.build()
	gui = UI.new("ScreenGui", { Name = "TheCageMenu", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 10, Parent = player:WaitForChild("PlayerGui") })
	root = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	UI.vignette(root, Color3.new(0, 0, 0), 0.32, 0.05)
	-- dark left column for readability
	UI.new("Frame", {
		Size = UDim2.fromScale(0.62, 1),
		BackgroundColor3 = C.Bg,
		Parent = root,
		[UI.Children] = { UI.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.55, 0.35), NumberSequenceKeypoint.new(1, 1) }) }) },
	})
	local left = UI.new("Frame", { Size = UDim2.new(0, 360, 1, -80), Position = UDim2.fromOffset(56, 50), BackgroundTransparency = 1, Parent = root })
	buildTitle(left)
	buildNav(left)
	buildPlayerCard(left)
	content = UI.new("Frame", { Size = UDim2.new(1, -520, 1, -190), Position = UDim2.fromOffset(470, 90), BackgroundTransparency = 1, Parent = root })
	UI.new("UISizeConstraint", { MaxSize = Vector2.new(1180, 720), Parent = content })
	buildPlay()
	buildStyle()
	buildMoves()
	buildRecord()
	buildLeaderboard()
	buildSettings()
	buildQueueBar(root)
	-- version / hint
	UI.text({ Text = "Press M any time to open this menu", TextSize = 12, TextColor3 = C.Muted, Size = UDim2.fromOffset(300, 16), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 24), TextXAlignment = Enum.TextXAlignment.Right, Parent = root })
	-- small screens: scale the whole menu down
	local scale = UI.new("UIScale", { Parent = root })
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min(vp.X / 1600, vp.Y / 900), 0.55, 1.15)
		root.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()
	showPage("PLAY")
	RunService.Heartbeat:Wait()
	Menu.refreshProfile()
end

function Menu.setVisible(on: boolean)
	if not gui then
		return
	end
	if on then
		gui.Enabled = true
		root.Position = UDim2.fromOffset(-40, 0)
		UI.tween(root, 0.5, { Position = UDim2.fromOffset(0, 0) })
		Menu.refreshProfile()
	else
		gui.Enabled = false
	end
end

return Menu
