-- Menus: Gary's Gear Shop, the Legends Journal (with every grainy photo
-- you've collected or heard about), and the big photo viewer.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))
local Photo = require(script.Parent.Photo)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("EverestRemotes")

local Menus = {}

local gui: ScreenGui
type Pic = { id: string, seed: number, caption: string, kind: string }
local photos: { Pic } = {} -- newest first
local MAX_PHOTOS = 24

---------------------------------------------------------------------------
-- big photo viewer
---------------------------------------------------------------------------
local viewer: Frame
local viewerToken = 0
function Menus.viewPhoto(p: Pic, autoClose: number?)
	viewerToken += 1
	local my = viewerToken
	viewer:ClearAllChildren()
	viewer.Visible = true
	local holder = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = viewer })
	local _, regrain = Photo.render(holder, p.id, p.seed, { grain = 22, caption = p.caption })
	local close = UI.button({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 8),
		Size = UDim2.new(0.5, 0, 0, 30),
		BackgroundColor3 = Color3.fromRGB(40, 40, 50),
		Text = if p.kind == "rumor" then "JUST A RUMOR..." else "CLOSE",
		Parent = viewer,
	})
	close.Activated:Connect(function()
		viewer.Visible = false
	end)
	viewer.Position = UDim2.fromScale(0.5, 0.6)
	TweenService:Create(viewer, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.47) }):Play()
	task.spawn(function()
		local t0 = os.clock()
		while viewerToken == my and viewer.Visible do
			regrain()
			task.wait(0.12)
			if autoClose and os.clock() - t0 > autoClose then
				viewer.Visible = false
			end
		end
	end)
end

function Menus.addPhoto(id: string, seed: number, caption: string, kind: string)
	table.insert(photos, 1, { id = id, seed = seed, caption = caption, kind = kind })
	while #photos > MAX_PHOTOS do
		table.remove(photos)
	end
	if Menus.journalOpen then
		Menus.refreshJournal()
	end
end

---------------------------------------------------------------------------
-- the shop
---------------------------------------------------------------------------
local shop: Frame
local shopList: ScrollingFrame
local shopCoins: TextLabel

local passRow: () -> ()

local function refreshShop()
	for _, c in shopList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	shopCoins.Text = string.format("%d %s", (player:GetAttribute("Coins") :: number?) or 0, Config.CURRENCY)
	passRow()
	for i, u in Config.UPGRADES do
		local lvl = (player:GetAttribute("Up_" .. u.id) :: number?) or 0
		local maxed = lvl >= #u.costs
		local row = UI.new("Frame", {
			Size = UDim2.new(1, -8, 0, 62),
			BackgroundColor3 = Color3.fromRGB(30, 38, 56),
			LayoutOrder = i,
			Parent = shopList,
		}, { UI.corner(6) })
		UI.text({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(0.62, -10, 0, 22), Text = string.format("%s  [%d/%d]", u.name, lvl, #u.costs), TextColor3 = Color3.fromRGB(255, 220, 90), Parent = row })
		local nextVal = if maxed then u.values[lvl] else u.values[lvl + 1]
		local effect = if u.unit == "" then "" elseif u.id == "Boots" then string.format("  (+%d speed)", nextVal)
			elseif u.id == "LadderExt" then string.format("  (+%d studs)", nextVal)
			elseif u.id == "Thermos" then string.format("  (%d cups)", nextVal)
			else string.format("  (%d%% %s)", math.floor(nextVal * 100 + 0.5), u.unit)
		UI.text({ Position = UDim2.fromOffset(10, 32), Size = UDim2.new(0.62, -10, 0, 22), Text = u.desc .. effect, Font = UI.BODY, TextWrapped = true, Parent = row })
		local buy = UI.button({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.34, 0, 0, 40),
			BackgroundColor3 = if maxed then Color3.fromRGB(70, 70, 80) else Color3.fromRGB(60, 160, 80),
			Text = if maxed then "MAXED" else string.format("BUY %d", u.costs[lvl + 1]),
			Parent = row,
		})
		buy.Activated:Connect(function()
			if not maxed then
				(Remotes:WaitForChild("BuyUpgrade") :: RemoteEvent):FireServer(u.id)
			end
		end)
	end
end

passRow = function()
	local owns = player:GetAttribute("HasCheckpointPass") == true
	local row = UI.new("Frame", {
		Size = UDim2.new(1, -8, 0, 70),
		BackgroundColor3 = Color3.fromRGB(60, 45, 20),
		LayoutOrder = 0,
		Parent = shopList,
	}, { UI.corner(6), UI.stroke(Color3.fromRGB(255, 200, 60), 2) })
	UI.text({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(0.62, -10, 0, 22), Text = "GAME PASS: Personal Checkpoint", TextColor3 = Color3.fromRGB(255, 220, 90), Parent = row })
	UI.text({ Position = UDim2.fromOffset(10, 32), Size = UDim2.new(0.62, -10, 0, 32), Text = "One flag you can plant ANYWHERE and respawn at. Pick it up and move it whenever you like.", Font = UI.BODY, TextWrapped = true, Parent = row })
	local buy = UI.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(0.34, 0, 0, 40),
		BackgroundColor3 = if owns then Color3.fromRGB(70, 70, 80) else Color3.fromRGB(0, 140, 220),
		Text = if owns then "OWNED" else "GET PASS",
		Parent = row,
	})
	buy.Activated:Connect(function()
		if owns then
			return
		end
		local id = (workspace:GetAttribute("CheckpointPassId") :: number?) or 0
		if id == 0 then
			buy.Text = "NOT SET UP YET"
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, id)
	end)
end

function Menus.openShop()
	shop.Visible = true
	refreshShop()
end

---------------------------------------------------------------------------
-- the legends journal
---------------------------------------------------------------------------
local journal: Frame
local journalList: ScrollingFrame
Menus.journalOpen = false

function Menus.refreshJournal()
	for _, c in journalList:GetChildren() do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	-- THE GOAL
	local stones = (player:GetAttribute("Stones") :: string?) or ""
	local goal = {}
	for _, m in Mountains.list do
		table.insert(goal, (if UI.has(stones, m.id) then "[X] " else "[ ] ") .. m.name)
	end
	local legend = player:GetAttribute("Legend") == true
	UI.text({
		Size = UDim2.new(1, -8, 0, 92),
		LayoutOrder = nextOrder(),
		TextWrapped = true,
		Font = UI.BODY,
		TextColor3 = Color3.fromRGB(255, 220, 90),
		Text = if legend then "THE GOAL: COMPLETE. You are a Legend of the Peaks. The Door in the Ice is open behind the monastery."
			else "THE GOAL: summit all three mountains, take each Summit Stone, and offer them at the Old Monastery (Everest Base Camp).\n" .. table.concat(goal, "   "),
		Parent = journalList,
	})
	local documented = (player:GetAttribute("Legends") :: string?) or ""
	for _, l in Config.LEGENDS do
		local has = UI.has(documented, l.id)
		local heard = has
		for _, p in photos do
			if p.id == l.id then
				heard = true
			end
		end
		local row = UI.new("Frame", {
			Size = UDim2.new(1, -8, 0, 110),
			BackgroundColor3 = Color3.fromRGB(26, 24, 30),
			LayoutOrder = nextOrder(),
			Parent = journalList,
		}, { UI.corner(6) })
		local thumb = UI.new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(110, 94), BackgroundTransparency = 1, Parent = row })
		if has then
			Photo.render(thumb, l.id, #l.id * 997, { grain = 7 })
			thumb.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
					Menus.viewPhoto({ id = l.id, seed = #l.id * 997, caption = l.name .. " - your photo", kind = "yours" })
				end
			end)
		else
			UI.text({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(10, 10, 12), Text = "?", TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.PermanentMarker, Parent = thumb })
		end
		local status = if has then "DOCUMENTED" elseif heard then "RUMORED" else "UNKNOWN"
		local statusColor = if has then Color3.fromRGB(120, 230, 120) elseif heard then Color3.fromRGB(255, 200, 90) else Color3.fromRGB(150, 150, 160)
		UI.text({ Position = UDim2.fromOffset(128, 6), Size = UDim2.new(1, -136, 0, 22), Text = if heard or l.id ~= "Watcher" then l.name else "???", Font = UI.EERIE, TextColor3 = Color3.fromRGB(235, 230, 220), Parent = row })
		UI.text({ Position = UDim2.fromOffset(128, 28), Size = UDim2.new(1, -136, 0, 16), Text = status .. "   |   " .. l.where, Font = UI.BODY, TextColor3 = statusColor, Parent = row })
		UI.text({ Position = UDim2.fromOffset(128, 48), Size = UDim2.new(1, -136, 0, 56), Text = l.rumor, Font = UI.EERIE, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(200, 195, 185), Parent = row })
	end
	-- the pile of photos (rumors + yours)
	UI.text({ Size = UDim2.new(1, -8, 0, 26), LayoutOrder = nextOrder(), Text = "PHOTOS (click to look closer)", TextColor3 = Color3.fromRGB(255, 220, 90), Parent = journalList })
	local grid = UI.new("Frame", {
		Size = UDim2.new(1, -8, 0, math.max(1, math.ceil(#photos / 4)) * 128),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		Parent = journalList,
	}, {
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(120, 120), CellPadding = UDim2.fromOffset(8, 8) }),
	})
	for _, p in photos do
		local cell = UI.new("Frame", { BackgroundTransparency = 1, Parent = grid })
		Photo.render(cell, p.id, p.seed, { grain = 7 })
		cell.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				Menus.viewPhoto(p)
			end
		end)
	end
	if #photos == 0 then
		UI.text({ Size = UDim2.new(1, 0, 0, 24), Text = "No photos yet. Listen to the radio. Go out in the fog.", Font = UI.EERIE, Parent = grid })
	end
end

function Menus.toggleJournal()
	Menus.journalOpen = not Menus.journalOpen
	journal.Visible = Menus.journalOpen
	if Menus.journalOpen then
		Menus.refreshJournal()
	end
end

---------------------------------------------------------------------------

local function window(title: string, accent: Color3): (Frame, ScrollingFrame)
	local f = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.6, 0.75),
		BackgroundColor3 = UI.PANEL,
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	}, {
		UI.corner(10),
		UI.stroke(accent, 3),
		UI.new("UISizeConstraint", { MaxSize = Vector2.new(700, 620), MinSize = Vector2.new(320, 320) }),
	})
	UI.text({ Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -80, 0, 32), Text = title, TextColor3 = accent, Parent = f })
	local close = UI.button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(36, 32), BackgroundColor3 = Color3.fromRGB(150, 40, 40), Text = "X", Parent = f })
	close.Activated:Connect(function()
		f.Visible = false
		if f == journal then
			Menus.journalOpen = false
		end
	end)
	local list = UI.new("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 54),
		Size = UDim2.new(1, -24, 1, -66),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = f,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	return f, list
end

function Menus.init(screen: ScreenGui)
	gui = screen
	shop, shopList = window("GARY'S GEAR  -  upgrades", Color3.fromRGB(255, 210, 90))
	shopCoins = UI.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -56, 0, 14), Size = UDim2.fromOffset(200, 24), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(255, 220, 90), Parent = shop })
	journal, journalList = window("LEGENDS JOURNAL", Color3.fromRGB(200, 170, 255))

	viewer = UI.new("Frame", {
		Name = "PhotoViewer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromOffset(360, 380),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})

	player:GetAttributeChangedSignal("Coins"):Connect(function()
		if shop.Visible then
			refreshShop()
		end
	end)
	for _, u in Config.UPGRADES do
		player:GetAttributeChangedSignal("Up_" .. u.id):Connect(function()
			if shop.Visible then
				refreshShop()
			end
		end)
	end
	player:GetAttributeChangedSignal("HasCheckpointPass"):Connect(function()
		if shop.Visible then
			refreshShop()
		end
	end)
	player:GetAttributeChangedSignal("Legends"):Connect(function()
		if Menus.journalOpen then
			Menus.refreshJournal()
		end
	end)
	;(Remotes:WaitForChild("OpenShop") :: RemoteEvent).OnClientEvent:Connect(Menus.openShop)
end

return Menus
