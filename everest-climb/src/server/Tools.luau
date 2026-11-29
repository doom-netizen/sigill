-- Tools: the Ladder, the Rope and the Ice Axe.
--
--  * Ladder  : equip, then click near an orange LADDER MARKER. A ladder
--              appears (up a cliff, or across a crevasse).
--  * Rope    : equip, then click near a ROPE POST. A rope is strung across the
--              gap; press E at a post to cross hand-over-hand.
--  * Ice Axe : equip and walk into BLUE ICE to climb it (handled on the client).
--
-- Deployed gear is shared by everyone on the server and lasts a few minutes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)

local C = Build.Colors
local Tools = {}

local templates: { [string]: Tool } = {}

type Marker = {
	pad: BasePart,
	deploy: () -> Instance,
	model: Instance?,
	expires: number,
}
type Rope = {
	a: BasePart,
	b: BasePart,
	aPos: Vector3,
	bPos: Vector3,
	model: Instance?,
	expires: number,
	prompts: { ProximityPrompt },
}

local ladders: { Marker } = {}
local ropes: { Rope } = {}

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function makeTool(name: string, tip: string, build: (handle: BasePart) -> ()): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.ToolTip = tip
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 2, 0.4)
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Studs
	handle.BottomSurface = Enum.SurfaceType.Inlet
	handle.Parent = tool
	build(handle)
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.Massless = true
		end
	end
	tool.Parent = ServerStorage
	return tool
end

local function buildTemplates()
	templates["Ice Axe"] = makeTool("Ice Axe", "Equip and walk into BLUE ICE to climb", function(h)
		h.Color = C.WoodDark
		h.Size = Vector3.new(0.4, 3, 0.4)
		local head = Build.part(h.Parent, Vector3.new(0.3, 0.4, 2), h.CFrame * CFrame.new(0, 1.4, -0.5), C.Metal, { name = "Head" })
		weld(h, head)
		local pick = Build.part(h.Parent, Vector3.new(0.3, 0.6, 0.3), h.CFrame * CFrame.new(0, 1.2, -1.4), C.Metal, { name = "Pick" })
		weld(h, pick)
		local tool = h.Parent :: Tool
		tool.GripPos = Vector3.new(0, -0.6, 0)
	end)

	templates["Rope"] = makeTool("Rope", "Equip and click near a ROPE POST", function(h)
		h.Color = C.Orange
		h.Size = Vector3.new(1, 1, 1)
		local coil = Build.part(h.Parent, Vector3.new(0.6, 1.8, 1.8), h.CFrame, C.Orange, { name = "Coil", shape = Enum.PartType.Cylinder })
		weld(h, coil)
	end)

	templates["Ladder"] = makeTool("Ladder", "Equip and click near an orange LADDER MARKER", function(h)
		h.Color = C.Metal
		h.Size = Vector3.new(0.3, 4, 0.3)
		local rail = Build.part(h.Parent, Vector3.new(0.3, 4, 0.3), h.CFrame * CFrame.new(1.2, 0, 0), C.Metal, { name = "Rail" })
		weld(h, rail)
		for i = -1, 1 do
			local rung = Build.part(h.Parent, Vector3.new(1.2, 0.2, 0.2), h.CFrame * CFrame.new(0.6, i * 1.2, 0), C.Metal, { name = "Rung" })
			weld(h, rung)
		end
		local tool = h.Parent :: Tool
		tool.GripPos = Vector3.new(-0.6, 0, 0)
	end)
end

local function hasTool(player: Player, name: string): boolean
	local function check(c: Instance?)
		return c ~= nil and c:FindFirstChild(name) ~= nil
	end
	return check(player:FindFirstChild("Backpack")) or check(player.Character) or check(player:FindFirstChild("StarterGear"))
end

-- Give a tool for keeps (StarterGear means it comes back after respawning).
function Tools.give(player: Player, name: string): boolean
	local tpl = templates[name]
	if not tpl then
		return false
	end
	if hasTool(player, name) then
		Net.notify(player, "toast", "You already have the " .. name, "One is plenty. Two would be greedy.")
		return false
	end
	local gear = player:FindFirstChild("StarterGear")
	if gear then
		tpl:Clone().Parent = gear
	end
	local pack = player:FindFirstChild("Backpack")
	if pack then
		tpl:Clone().Parent = pack
	end
	return true
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------------
-- Ladders
---------------------------------------------------------------------------
function Tools.registerLadderMarker(pad: BasePart, deploy: () -> Instance)
	table.insert(ladders, { pad = pad, deploy = deploy, model = nil, expires = 0 })
end

local function useLadder(player: Player)
	local root = rootOf(player)
	if not root then
		return
	end
	local best: Marker? = nil
	local bestDist = Config.TOOL_RANGE
	for _, m in ladders do
		local d = (m.pad.Position - root.Position).Magnitude
		if d < bestDist then
			best, bestDist = m, d
		end
	end
	if not best then
		Net.notify(player, "toast", "No ladder marker nearby", "Look for the orange flags and stand next to one!")
		return
	end
	local marker = best :: Marker
	marker.expires = os.clock() + Config.DEPLOY_SECONDS
	if marker.model then
		Net.notify(player, "toast", "Ladder already up!", "Somebody beat you to it. Climb with W.")
		return
	end
	marker.model = marker.deploy()
	Net.notify(player, "toast", "LADDER DEPLOYED!", "Walk into it and hold W to climb (or walk across it). It folds up in a few minutes.")
end

---------------------------------------------------------------------------
-- Ropes
---------------------------------------------------------------------------
local function buildRope(r: Rope): Instance
	local m = Build.model(workspace, "DeployedRope")
	local a = r.a.Position + Vector3.new(0, 2.2, 0)
	local b = r.b.Position + Vector3.new(0, 2.2, 0)
	local mid = (a + b) / 2 - Vector3.new(0, 0.8, 0)
	for _, seg in { { a, mid }, { mid, b } } do
		local p0, p1 = seg[1], seg[2]
		local len = (p1 - p0).Magnitude
		Build.part(m, Vector3.new(len, 0.35, 0.35), CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0), C.Orange, {
			name = "Rope",
			collide = false,
			shape = Enum.PartType.Cylinder,
			smooth = true,
		})
	end
	return m
end

function Tools.registerRope(a: BasePart, b: BasePart, aPos: Vector3, bPos: Vector3)
	local r: Rope = { a = a, b = b, aPos = aPos, bPos = bPos, model = nil, expires = 0, prompts = {} }
	for i, post in { a, b } do
		local pp = Build.prompt(post, "Cross Rope", "Rope Post", 9)
		pp.Enabled = false
		local from = if i == 1 then aPos else bPos
		local to = if i == 1 then bPos else aPos
		pp.Triggered:Connect(function(player)
			if not r.model then
				return
			end
			local root = rootOf(player)
			if root and (root.Position - from).Magnitude < 14 then
				Net.Traverse:FireClient(player, from, to)
			end
		end)
		table.insert(r.prompts, pp)
	end
	table.insert(ropes, r)
end

local function useRope(player: Player)
	local root = rootOf(player)
	if not root then
		return
	end
	local best: Rope? = nil
	local bestDist = Config.TOOL_RANGE
	for _, r in ropes do
		local d = math.min((r.a.Position - root.Position).Magnitude, (r.b.Position - root.Position).Magnitude)
		if d < bestDist then
			best, bestDist = r, d
		end
	end
	if not best then
		Net.notify(player, "toast", "No rope post nearby", "Rope posts are the wooden posts with orange tops at the edge of a gap.")
		return
	end
	local rope = best :: Rope
	rope.expires = os.clock() + Config.DEPLOY_SECONDS
	if not rope.model then
		rope.model = buildRope(rope)
		for _, pp in rope.prompts do
			pp.Enabled = true
		end
	end
	Net.notify(player, "toast", "ROPE STRUNG!", "Press E at the post to cross hand-over-hand. Don't look down.")
end

---------------------------------------------------------------------------

local handlers: { [string]: (Player) -> () } = {
	["Ladder"] = useLadder,
	["Rope"] = useRope,
	["Ice Axe"] = function() end,
}

local hooked: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function hookCharacter(player: Player, char: Model)
	local function try(child: Instance)
		if child:IsA("Tool") and handlers[child.Name] and not hooked[child] then
			hooked[child] = true
			local cooldown = 0
			child.Activated:Connect(function()
				local now = os.clock()
				if now < cooldown then
					return
				end
				cooldown = now + 0.5
				handlers[child.Name](player)
			end)
		end
	end
	char.ChildAdded:Connect(try)
	for _, c in char:GetChildren() do
		try(c)
	end
end

function Tools.init()
	buildTemplates()
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			hookCharacter(player, char)
		end)
	end)
	for _, p in Players:GetPlayers() do
		if p.Character then
			hookCharacter(p, p.Character)
		end
		p.CharacterAdded:Connect(function(char)
			hookCharacter(p, char)
		end)
	end

	-- fold up expired gear
	task.spawn(function()
		while true do
			task.wait(2)
			local now = os.clock()
			for _, m in ladders do
				if m.model and now > m.expires then
					m.model:Destroy()
					m.model = nil
				end
			end
			for _, r in ropes do
				if r.model and now > r.expires then
					r.model:Destroy()
					r.model = nil
					for _, pp in r.prompts do
						pp.Enabled = false
					end
				end
			end
		end
	end)
end

return Tools
