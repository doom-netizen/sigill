-- PersonalCheckpoint: the "Personal Checkpoint" GAME PASS.
--
-- Owners get a Checkpoint Flag tool. Click to plant it on the ground under
-- you; from then on you respawn at your flag. You only get ONE: click again
-- near it to pick it up, or click somewhere else and it flies back to you
-- (then click again to plant it in the new spot). There's also a "Pick Up"
-- prompt on the flag itself.
--
-- Set Config.CHECKPOINT_PASS_ID to your game pass id. While it's 0 the flag
-- is free in Studio (for testing) and unavailable in live games.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Progress = require(script.Parent.Progress)
local Tools = require(script.Parent.Tools)

local C = Build.Colors
local PersonalCheckpoint = {}

type Flag = { model: Model, cf: CFrame }
local owners: { [Player]: boolean } = {}
local flags: { [Player]: Flag } = {}
local folder: Folder

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function passId(): number
	return Config.CHECKPOINT_PASS_ID
end

local function checkOwnership(player: Player): boolean
	if passId() == 0 then
		return RunService:IsStudio()
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId())
	end)
	return ok and owns == true
end

local function grant(player: Player)
	owners[player] = true
	player:SetAttribute("HasCheckpointPass", true)
	Tools.give(player, "Checkpoint Flag", true)
end

local function removeFlag(player: Player)
	local f = flags[player]
	if f then
		f.model:Destroy()
		flags[player] = nil
	end
	player:SetAttribute("FlagPlanted", false)
end

local function plant(player: Player, root: BasePart)
	rayParams.FilterDescendantsInstances = { player.Character :: Instance, folder }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), rayParams)
	if not hit or hit.Normal.Y < 0.6 then
		Net.notify(player, "toast", "Can't plant it here", "Stand on solid, flat-ish ground (a ledge works).")
		return
	end
	local ground = hit.Position
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
	local m = Build.model(folder, player.Name .. "_Flag")
	local base = Build.onGround(m, Vector3.new(3, 0.4, 3), ground, C.Gold, { name = "Base", neon = true, collide = false })
	Build.onGround(m, Vector3.new(0.35, 8, 0.35), ground, C.Metal, { name = "Pole", collide = false })
	local color = Color3.fromHSV((player.UserId % 360) / 360, 0.7, 1)
	local cloth = Build.part(m, Vector3.new(0.15, 2.2, 3.2), CFrame.lookAt(ground + Vector3.new(0, 6.8, 0), ground + Vector3.new(0, 6.8, 0) + flat) * CFrame.new(0, 0, -1.6) * CFrame.Angles(0, math.rad(90), 0), color, {
		name = "Cloth",
		collide = false,
	})
	Build.light(cloth, color, 14, 1.5)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 32)
	bb.StudsOffset = Vector3.new(0, 9.5, 0)
	bb.MaxDistance = 150
	bb.Adornee = base
	bb.Parent = m
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Arcade
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = player.DisplayName .. "'s checkpoint"
	t.Parent = bb
	local pp = Build.prompt(base, "Pick Up", player.DisplayName .. "'s Flag", 10, 0.5)
	pp.Triggered:Connect(function(who)
		if who == player and flags[player] and flags[player].model == m then
			removeFlag(player)
			Net.notify(player, "toast", "Flag picked up", "Your respawn is back to your last camp checkpoint until you plant it again.")
		end
	end)
	flags[player] = { model = m, cf = CFrame.lookAt(ground + flat * 2.5, ground + flat * 5) }
	player:SetAttribute("FlagPlanted", true)
	Net.notify(player, "checkpoint", "PERSONAL CHECKPOINT PLANTED", "You'll respawn right here. You only get one: click near it (or press E on it) to pick it up.")
end

local function useFlag(player: Player)
	if not owners[player] then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local f = flags[player]
	if f then
		local near = (f.cf.Position - root.Position).Magnitude < 14
		removeFlag(player)
		if near then
			Net.notify(player, "toast", "Flag picked up", "Click again wherever you want to plant it.")
		else
			Net.notify(player, "toast", "Your flag flew back to you", "You only get one! Click again to plant it here.")
		end
		return
	end
	plant(player, root)
end

function PersonalCheckpoint.init(world: Instance)
	folder = Build.folder(world, "PersonalCheckpoints")
	Tools.setHandler("Checkpoint Flag", useFlag)
	Progress.respawnOverride = function(player: Player): CFrame?
		local f = flags[player]
		return f and f.cf
	end
	Progress.extraGear = function(player: Player)
		if owners[player] then
			Tools.give(player, "Checkpoint Flag", true)
		end
	end

	local function onPlayer(player: Player)
		player:SetAttribute("HasCheckpointPass", false)
		task.spawn(function()
			if checkOwnership(player) then
				grant(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		removeFlag(p)
		owners[p] = nil
	end)

	-- bought it in-game? hand it over right away
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, purchased)
		if purchased and id == passId() and passId() ~= 0 then
			grant(player)
			Net.notify(player, "coins", "GAME PASS: PERSONAL CHECKPOINT!", "Thanks! Equip the Checkpoint Flag and click to plant it anywhere.")
		end
	end)
	workspace:SetAttribute("CheckpointPassId", passId())
end

return PersonalCheckpoint
