-- Tools: Ice Pick, Ladder, Tent, Thermos (+ Golden Ice Pick, Checkpoint Flag).
--
--  * Ice Pick : equip and walk into ANY rock face to climb it (client side).
--               Let go of W to hang. Costs energy.
--  * Ladder   : equip, face a wall and click: your ladder is planted right
--               there, going up from your feet. You only have ONE: click again
--               somewhere else to move it, or click it to pick it up. Click
--               while climbing it to leapfrog it higher.
--  * Tent     : equip and click to set up camp. On a rock face or ladder it
--               becomes a portaledge hanging off the cliff. Sleep in it.
--  * Thermos  : click to drink hot cocoa you carry with you.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)

local C = Build.Colors
local Tools = {}

local templates: { [string]: Tool } = {}


local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function makeTool(name: string, tip: string, build: (handle: BasePart, tool: Tool) -> ()): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.ToolTip = tip
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 2, 0.4)
	handle.TopSurface = Enum.SurfaceType.Studs
	handle.BottomSurface = Enum.SurfaceType.Inlet
	handle.Parent = tool
	build(handle, tool)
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

local function axe(name: string, shaft: Color3, head: Color3, tip: string)
	templates[name] = makeTool(name, tip, function(h, tool)
		h.Color = shaft
		h.Size = Vector3.new(0.4, 3, 0.4)
		local p1 = Build.part(tool, Vector3.new(0.3, 0.4, 2), h.CFrame * CFrame.new(0, 1.4, -0.5), head, { name = "Head", reflectance = 0.2 })
		weld(h, p1)
		local p2 = Build.part(tool, Vector3.new(0.3, 0.6, 0.3), h.CFrame * CFrame.new(0, 1.2, -1.4), head, { name = "Pick", reflectance = 0.2 })
		weld(h, p2)
		tool.GripPos = Vector3.new(0, -0.6, 0)
	end)
end

local function buildTemplates()
	axe("Ice Pick", C.WoodDark, C.Metal, "Walk into any rock face to climb. Let go of W to hang.")
	axe("Golden Ice Pick", C.Gold, C.Gold, "LEGEND GEAR: climbs twice as fast")

	templates["Ladder"] = makeTool("Ladder", "Face a wall and click to plant it. Click it again to pick it up.", function(h, tool)
		h.Color = C.Metal
		h.Size = Vector3.new(0.3, 4, 0.3)
		local rail = Build.part(tool, Vector3.new(0.3, 4, 0.3), h.CFrame * CFrame.new(1.2, 0, 0), C.Metal, { name = "Rail" })
		weld(h, rail)
		for i = -1, 1 do
			local rung = Build.part(tool, Vector3.new(1.2, 0.2, 0.2), h.CFrame * CFrame.new(0.6, i * 1.2, 0), C.Metal, { name = "Rung" })
			weld(h, rung)
		end
		tool.GripPos = Vector3.new(-0.6, 0, 0)
	end)

	templates["Checkpoint Flag"] = makeTool("Checkpoint Flag", "GAME PASS: click to plant your personal checkpoint. Click near it to pick it up.", function(h, tool)
		h.Color = C.Metal
		h.Size = Vector3.new(0.3, 4, 0.3)
		local flag = Build.part(tool, Vector3.new(0.15, 1.2, 1.8), h.CFrame * CFrame.new(0, 1.3, 0.9), C.Gold, { name = "Flag", neon = true })
		weld(h, flag)
	end)

	templates["Tent"] = makeTool("Tent", "Click to set up camp (works on ice walls and ladders too!)", function(h, tool)
		h.Color = C.Orange
		h.Size = Vector3.new(1.2, 2.4, 1.2)
		local strap = Build.part(tool, Vector3.new(1.3, 0.3, 1.3), h.CFrame * CFrame.new(0, 0.6, 0), C.Black, { name = "Strap" })
		weld(h, strap)
		local strap2 = Build.part(tool, Vector3.new(1.3, 0.3, 1.3), h.CFrame * CFrame.new(0, -0.6, 0), C.Black, { name = "Strap" })
		weld(h, strap2)
	end)

	templates["Thermos"] = makeTool("Thermos", "Click to drink hot cocoa (refills at camps and when you sleep)", function(h, tool)
		h.Color = C.Red
		h.Size = Vector3.new(0.7, 1.8, 0.7)
		local cap = Build.part(tool, Vector3.new(0.75, 0.4, 0.75), h.CFrame * CFrame.new(0, 1.1, 0), C.Metal, { name = "Cap" })
		weld(h, cap)
	end)
end

local function hasTool(player: Player, name: string): boolean
	local function check(c: Instance?)
		return c ~= nil and c:FindFirstChild(name) ~= nil
	end
	return check(player:FindFirstChild("Backpack")) or check(player.Character) or check(player:FindFirstChild("StarterGear"))
end
Tools.hasTool = hasTool

-- Give a tool for keeps (StarterGear means it comes back after respawning).
function Tools.give(player: Player, name: string, silent: boolean?): boolean
	local tpl = templates[name]
	if not tpl then
		return false
	end
	-- StarterGear is the source of truth: Roblox copies it into the Backpack
	-- on every respawn, so we only add to the Backpack the first time.
	local gear = player:FindFirstChild("StarterGear")
	if gear and gear:FindFirstChild(name) then
		if not silent then
			Net.notify(player, "toast", "You already have the " .. name, "One is plenty. Two would be greedy.")
		end
		return false
	end
	if gear then
		tpl:Clone().Parent = gear
	end
	local pack = player:FindFirstChild("Backpack")
	local inHand = (pack and pack:FindFirstChild(name)) or (player.Character and player.Character:FindFirstChild(name))
	if pack and not inHand then
		tpl:Clone().Parent = pack
	end
	return true
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------------
-- Ladders: one per player, planted against any wall
---------------------------------------------------------------------------
local ladders: { [Player]: TrussPart } = {}
local ladderFolder: Folder? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local UPGRADES: { [string]: any } = {}
for _, u in Config.UPGRADES do
	UPGRADES[u.id] = u
end

local function ladderLength(player: Player): number
	local lvl = (player:GetAttribute("Up_LadderExt") :: number?) or 0
	local extra = if lvl > 0 then UPGRADES.LadderExt.values[lvl] else 0
	return Config.LADDER_LENGTH + extra
end

local function removeLadder(player: Player)
	local l = ladders[player]
	if l then
		l:Destroy()
		ladders[player] = nil
	end
end
Tools.removeLadder = removeLadder

local function useLadder(player: Player)
	local root = rootOf(player)
	if not root or not player.Character then
		return
	end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then
		return
	end
	flat = flat.Unit
	rayParams.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(root.Position, flat * 6, rayParams)
		or workspace:Raycast(root.Position - Vector3.new(0, 2.4, 0), flat * 6, rayParams)
	local mine = ladders[player]

	if hit and mine and hit.Instance == mine then
		removeLadder(player)
		Net.notify(player, "toast", "Ladder picked up", "Face a wall and click to plant it again.")
		return
	end
	if hit and hit.Instance:IsA("TrussPart") and hit.Instance ~= mine then
		Net.notify(player, "toast", "That's someone else's ladder", "Get your own! (You have one. It's in your hand.)")
		return
	end
	if not hit or math.abs(hit.Normal.Y) > 0.5 then
		if mine and (mine.Position - root.Position).Magnitude < 14 then
			removeLadder(player)
			Net.notify(player, "toast", "Ladder picked up", "Face a wall and click to plant it again.")
		else
			Net.notify(player, "toast", "Face a wall!", "Stand right up against a cliff and click to plant your ladder.")
		end
		return
	end

	local normal = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
	normal = if normal.Magnitude > 0.1 then normal.Unit else -flat
	local feet = root.Position.Y - 3
	-- climbing your own ladder? plant the new one overlapping it (leapfrog)
	if mine and (Vector3.new(mine.Position.X, 0, mine.Position.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude < 4 then
		feet -= 2
	end
	local len = ladderLength(player)
	local base = Vector3.new(hit.Position.X, feet, hit.Position.Z) + normal * 1.05
	removeLadder(player)
	local t = Instance.new("TrussPart")
	t.Name = player.Name .. "'s Ladder"
	t.Anchored = true
	t.Size = Vector3.new(2, len, 2)
	t.CFrame = CFrame.lookAt(base + Vector3.new(0, len / 2, 0), base + Vector3.new(0, len / 2, 0) - normal)
	t.Color = C.Orange
	t:SetAttribute("Normal", normal)
	t:SetAttribute("Owner", player.UserId)
	CollectionService:AddTag(t, "ClimbWall")
	t.Parent = ladderFolder or workspace
	ladders[player] = t
end

---------------------------------------------------------------------------

local handlers: { [string]: (Player) -> () } = {
	["Ladder"] = useLadder,
}

function Tools.setHandler(name: string, fn: (Player) -> ())
	handlers[name] = fn
end

local hooked: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function hookCharacter(player: Player, char: Model)
	local function try(child: Instance)
		if child:IsA("Tool") and not hooked[child] then
			hooked[child] = true
			local cooldown = 0
			child.Activated:Connect(function()
				local fn = handlers[child.Name]
				local now = os.clock()
				if not fn or now < cooldown then
					return
				end
				cooldown = now + 0.6
				fn(player)
			end)
		end
	end
	char.ChildAdded:Connect(try)
	for _, c in char:GetChildren() do
		try(c)
	end
end

function Tools.init(world: Instance?)
	if world then
		ladderFolder = Build.folder(world, "Ladders")
	end
	buildTemplates()
	local function onPlayer(p: Player)
		p.CharacterAdded:Connect(function(char)
			hookCharacter(p, char)
		end)
		if p.Character then
			hookCharacter(p, p.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end

	Players.PlayerRemoving:Connect(removeLadder)
end

return Tools
