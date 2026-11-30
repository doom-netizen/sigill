-- Movement: no jumping, ice-pick climbing on any rock face, wind that slows you
-- down, Tempest gusts, icefall knockback - all tuned by energy and upgrades.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Mountains = require(Shared:WaitForChild("Mountains"))

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("EverestRemotes")

local Movement = {}
Movement.climbing = false
Movement.traversing = false
Movement.onExhaustedClimb = nil :: (() -> ())?

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local UPGRADES: { [string]: any } = {}
for _, u in Config.UPGRADES do
	UPGRADES[u.id] = u
end

local function upgrade(id: string): number
	local lvl = (player:GetAttribute("Up_" .. id) :: number?) or 0
	return if lvl > 0 then UPGRADES[id].values[lvl] or 0 else 0
end
Movement.upgrade = upgrade

local function energyFactor(): number
	local e = (player:GetAttribute("Energy") :: number?) or 100
	if e <= 0 then
		return 0.55
	elseif e < 30 then
		return 0.75 + e / 30 * 0.25
	end
	return 1
end

-- the ice pick bites into any rock face of a mountain (or ice wall)
local function rockAt(origin: Vector3, dir: Vector3): RaycastResult?
	local hit = workspace:Raycast(origin, dir, rayParams)
	if not hit or math.abs(hit.Normal.Y) > 0.6 then
		return nil
	end
	local parent = hit.Instance.Parent
	if (parent and parent:GetAttribute("Climbable")) or CollectionService:HasTag(hit.Instance, "IceWall") then
		return hit
	end
	return nil
end

local function localWind(pos: Vector3): Vector3
	local m = Mountains.at(pos)
	return (workspace:GetAttribute("Wind_" .. m.id) :: Vector3?) or Vector3.zero
end
Movement.localWind = localWind

local exhaustedWarned = 0

local function setupCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	local root = char:WaitForChild("HumanoidRootPart") :: BasePart
	rayParams.FilterDescendantsInstances = { char }
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	hum.UseJumpPower = true
	hum.JumpPower = 0
	hum.AutoJumpEnabled = false
	Movement.climbing = false
	Movement.traversing = false

	local popCooldown = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not char.Parent or hum.Health <= 0 then
			conn:Disconnect()
			return
		end
		if Movement.traversing or root.Anchored then
			return
		end

		local wind = localWind(root.Position)
		local speed = (Config.WALK_SPEED + upgrade("Boots")) * energyFactor()
		local move = hum.MoveDirection
		if wind.Magnitude > 0.1 and move.Magnitude > 0.1 then
			local into = -move:Dot(wind.Unit)
			local strength = math.clamp(wind.Magnitude / 45, 0, 1.3) * (1 - upgrade("Crampons") * 0.5)
			speed *= math.max(0.35, 1 - 0.45 * strength * into)
		end
		if player:GetAttribute("Frozen") or player:GetAttribute("Sleeping") then
			speed = 0
		end
		hum.WalkSpeed = speed

		-- ice pick climbing
		local golden = char:FindFirstChild("Golden Ice Pick")
		local axe = golden or char:FindFirstChild("Ice Pick")
		Movement.climbing = false
		if not axe then
			return
		end
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.1 then
			return
		end
		flat = flat.Unit
		local reach = flat * 3.2
		local mid = rockAt(root.Position, reach)
		local feet = rockAt(root.Position - Vector3.new(0, 2.6, 0), reach)
		local pushing = move.Magnitude > 0.1 and move:Dot(flat) > 0.3
		local energy = (player:GetAttribute("Energy") :: number?) or 100
		if mid then
			Movement.climbing = true
			local into = -mid.Normal
			if energy <= 0 then
				-- too tired to hold on: slide down slowly
				root.AssemblyLinearVelocity = Vector3.new(0, -5, 0) + into * 0.5
				if os.clock() > exhaustedWarned and Movement.onExhaustedClimb then
					exhaustedWarned = os.clock() + 6
					Movement.onExhaustedClimb()
				end
			elseif pushing then
				local climb = Config.CLIMB_SPEED * (1 + upgrade("Gloves")) * (if golden then 2 else 1) * energyFactor()
				root.AssemblyLinearVelocity = Vector3.new(0, climb, 0) + into * 2
			else
				-- let go of W to hang on the axe
				root.AssemblyLinearVelocity = into * 0.5 + Vector3.new(0, workspace.Gravity * dt, 0)
			end
		elseif feet and pushing and os.clock() > popCooldown then
			popCooldown = os.clock() + 0.35
			root.AssemblyLinearVelocity = flat * 14 + Vector3.new(0, 16, 0)
		end
	end)
end

UserInputService.JumpRequest:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Jump = false
	end
end)

local function getChar(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, root
end

-- Hand-over-hand rope crossing, driven locally for smoothness.
local Traverse = Remotes:WaitForChild("Traverse") :: RemoteEvent
Traverse.OnClientEvent:Connect(function(from: Vector3, to: Vector3)
	local char, hum, root = getChar()
	if not char or not hum or not root or Movement.traversing then
		return
	end
	Movement.traversing = true
	hum.PlatformStand = true
	local dist = (to - from).Magnitude
	local duration = math.max(1.2, dist / (7 * (1 + upgrade("Gloves"))))
	local facing = CFrame.lookAt(from, to).Rotation
	local t0 = os.clock()
	while os.clock() - t0 < duration and char.Parent and hum.Health > 0 do
		local a = (os.clock() - t0) / duration
		local sag = math.sin(a * math.pi) * 1.2
		local shimmy = math.sin(a * duration * 9) * 0.15
		root.CFrame = facing + from:Lerp(to, a) - Vector3.new(0, sag - shimmy, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		RunService.Heartbeat:Wait()
	end
	if char.Parent then
		root.CFrame = facing + to + Vector3.new(0, 0.5, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		hum.PlatformStand = false
	end
	Movement.traversing = false
end)

local function tumble(hum: Humanoid)
	hum:ChangeState(Enum.HumanoidStateType.FallingDown)
	task.delay(1.2, function()
		if hum.Parent and hum.Health > 0 then
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

-- Icefall hits
local Knockback = Remotes:WaitForChild("Knockback") :: RemoteEvent
Knockback.OnClientEvent:Connect(function(velocity: Vector3, fall: boolean)
	local char, hum, root = getChar()
	if not char or not hum or not root or Movement.traversing or root.Anchored then
		return
	end
	root.AssemblyLinearVelocity = velocity
	if fall then
		tumble(hum)
	end
end)

-- Tempest gusts: a warning, then a shove. Standing still braces you.
Movement.gustWarning = nil :: ((number) -> ())?
local Gust = Remotes:WaitForChild("Gust") :: RemoteEvent
Gust.OnClientEvent:Connect(function(dir: Vector3, strength: number, warn: number)
	if Movement.gustWarning then
		Movement.gustWarning(warn)
	end
	task.delay(warn, function()
		local char, hum, root = getChar()
		if not char or not hum or not root or Movement.traversing or root.Anchored then
			return
		end
		local braced = hum.MoveDirection.Magnitude < 0.1
		local s = strength * (if braced then 0.35 else 1)
		root.AssemblyLinearVelocity += dir * s + Vector3.new(0, if braced then 2 else 9, 0)
		if not braced and s > 30 then
			tumble(hum)
		end
	end)
end)

function Movement.init()
	player.CharacterAdded:Connect(setupCharacter)
	if player.Character then
		task.spawn(setupCharacter, player.Character)
	end
end

return Movement
