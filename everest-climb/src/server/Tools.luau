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
local Models = require(script.Parent.Models)

local C = Build.Colors
local Tools = {}

local templates: { [string]: Tool } = {}


local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

-- Build a Tool from one of the Models builders. The part named "Handle" is
-- where the hand grips; everything else is welded to it. The grip is set up
-- so the model's +Z points up out of the fist and +X points forward.
local function makeTool(name: string, tip: string, build: (Models.Add) -> ()): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.ToolTip = tip
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local add, parts = Models.maker(tool, CFrame.identity)
	build(add)
	local handle: BasePart? = nil
	for _, p in parts do
		if p.Name == "Handle" then
			handle = p
		end
	end
	assert(handle, name .. " model has no Handle")
	for _, p in parts do
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		if p ~= handle then
			weld(handle :: BasePart, p)
		end
	end
	tool.GripPos = Vector3.zero
	tool.GripForward = Vector3.new(-1, 0, 0)
	tool.GripRight = Vector3.new(0, 1, 0)
	tool.GripUp = Vector3.new(0, 0, 1)
	tool.Parent = ServerStorage
	return tool
end

local function buildTemplates()
	templates["Ice Pick"] = makeTool("Ice Pick", "Walk into any rock face to climb. Let go of W to hang.", function(add)
		Models.icePick(add)
	end)
	templates["Golden Ice Pick"] = makeTool("Golden Ice Pick", "LEGEND GEAR: climbs twice as fast", function(add)
		Models.icePick(add, true)
	end)
	templates["Ladder"] = makeTool("Ladder", "Face a wall and click to plant it. Click it again to pick it up.", Models.ladderFolded)
	templates["Checkpoint Flag"] = makeTool("Checkpoint Flag", "GAME PASS: click to plant your personal checkpoint. Click near it to pick it up.", Models.flag)
	templates["Tent"] = makeTool("Tent", "Click to set up camp (works hanging on a cliff or ladder too!)", Models.tentPack)
	templates["Thermos"] = makeTool("Thermos", "Click to drink hot cocoa (refills at camps and when you sleep)", Models.thermos)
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
	t.Transparency = 1 -- the climbable truss is invisible; the model below is what you see
	t:SetAttribute("Normal", normal)
	t:SetAttribute("Owner", player.UserId)
	CollectionService:AddTag(t, "ClimbWall")
	t.Parent = ladderFolder or workspace
	Models.plantedLadder(t, normal)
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
