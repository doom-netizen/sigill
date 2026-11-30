--!strict
--[[
	Forces every character to R6 regardless of the place's avatar settings: we build each
	character ourselves from the player's HumanoidDescription with HumanoidRigType.R6.
	Default Roblox animations are stripped - B3's procedural animator drives every joint.
	Also builds R6 bot fighters for training.
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local CollectionService = game:GetService("CollectionService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapBuilder = require(script.Parent.MapBuilder)

local CharacterService = {}

local descCache: { [number]: HumanoidDescription } = {}

local GROUP_FIGHTER = "Fighters"
local GROUP_CROWD = "Crowd"

local function setupCollisionGroups()
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP_FIGHTER)
		PhysicsService:RegisterCollisionGroup(GROUP_CROWD)
	end)
	PhysicsService:CollisionGroupSetCollidable(GROUP_FIGHTER, GROUP_CROWD, false)
	PhysicsService:CollisionGroupSetCollidable(GROUP_CROWD, GROUP_CROWD, false)
end

function CharacterService.setGroup(model: Model, fighter: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = if fighter then GROUP_FIGHTER else GROUP_CROWD
		end
	end
end

local function description(userId: number): HumanoidDescription
	local cached = descCache[userId]
	if cached then
		return cached:Clone()
	end
	local desc: HumanoidDescription? = nil
	if userId > 0 then
		local ok, result = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(userId)
		end)
		if ok then
			desc = result
		end
	end
	if not desc then
		local d = Instance.new("HumanoidDescription")
		local skin = Color3.fromRGB(204, 142, 105)
		d.HeadColor = skin
		d.LeftArmColor = skin
		d.RightArmColor = skin
		d.TorsoColor = Color3.fromRGB(40, 40, 44)
		d.LeftLegColor = Color3.fromRGB(30, 34, 50)
		d.RightLegColor = Color3.fromRGB(30, 34, 50)
		desc = d
	end
	descCache[userId] = desc :: HumanoidDescription
	return (desc :: HumanoidDescription):Clone()
end

local function prepare(model: Model)
	for _, name in { "Animate", "Health" } do
		local s = model:FindFirstChild(name)
		if s then
			s:Destroy()
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.BreakJointsOnDeath = false
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	humanoid.WalkSpeed = Config.LOBBY_WALKSPEED
	humanoid.MaxHealth = 1e6
	humanoid.Health = 1e6
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	-- Keep the Animator for compatibility but nothing ever loads tracks on it.
	CollectionService:AddTag(model, "B3Rig")
end

function CharacterService.spawn(player: Player, at: CFrame?)
	local old = player.Character
	local desc = description(player.UserId)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	end)
	if not ok or not model then
		warn("[B3] could not build R6 character for", player.Name, model)
		return
	end
	local m = model :: Model
	m.Name = player.Name
	prepare(m)
	m:PivotTo(at or MapBuilder.lobbySpawn())
	player.Character = m
	m.Parent = workspace
	if old and old ~= m then
		old:Destroy()
	end
	CharacterService.setGroup(m, false)
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
	-- Safety: if the character somehow dies or falls out of the world, rebuild it
	local humanoid = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		task.wait(2)
		if player.Parent and player.Character == m then
			CharacterService.spawn(player)
		end
	end)
	return m
end

local BOT_NAMES = { "Knuckles", "Grinder", "Lugnut", "Concrete", "Rebar", "Valet", "Muffler", "Tread", "Spark Plug", "Hubcap", "Torque", "Axle" }
local SKINS = { Color3.fromRGB(255, 204, 153), Color3.fromRGB(204, 142, 105), Color3.fromRGB(141, 85, 54), Color3.fromRGB(92, 58, 38), Color3.fromRGB(234, 184, 146) }
local SHIRTS = { Color3.fromRGB(20, 20, 22), Color3.fromRGB(230, 230, 230), Color3.fromRGB(110, 20, 20), Color3.fromRGB(40, 60, 40), Color3.fromRGB(60, 60, 70) }

function CharacterService.spawnBot(at: CFrame): Model
	local d = Instance.new("HumanoidDescription")
	local skin = SKINS[math.random(1, #SKINS)]
	d.HeadColor = skin
	d.LeftArmColor = skin
	d.RightArmColor = skin
	d.TorsoColor = SHIRTS[math.random(1, #SHIRTS)]
	local pants = Color3.fromRGB(math.random(20, 60), math.random(20, 60), math.random(30, 80))
	d.LeftLegColor = pants
	d.RightLegColor = pants
	local model = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R6)
	model.Name = BOT_NAMES[math.random(1, #BOT_NAMES)]
	prepare(model)
	model:SetAttribute("Bot", true)
	model:PivotTo(at)
	model.Parent = workspace
	CharacterService.setGroup(model, true)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root:SetNetworkOwner(nil)
	end
	return model
end

function CharacterService.init(onReady: (Player) -> ())
	setupCollisionGroups()
	local function added(player: Player)
		task.spawn(onReady, player)
		CharacterService.spawn(player)
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	-- out-of-world safety net
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				local c = p.Character
				local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and root.Position.Y < -30 and not c:GetAttribute("InMatch") then
					root.CFrame = MapBuilder.lobbySpawn()
				end
			end
		end
	end)
end

return CharacterService
