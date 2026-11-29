-- Movement: no jumping, ice-axe climbing, rope crossing, and wind that
-- slows you down when you walk into a blizzard.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("EverestRemotes")

local Movement = {}
Movement.climbing = false
Movement.traversing = false

local CLIMB_SPEED = 11
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function iceAt(origin: Vector3, dir: Vector3): RaycastResult?
	local hit = workspace:Raycast(origin, dir, rayParams)
	if hit and CollectionService:HasTag(hit.Instance, "IceWall") then
		return hit
	end
	return nil
end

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

		-- wind: walking into it is slower, walking with it is faster
		local wind = (workspace:GetAttribute("Wind") :: Vector3?) or Vector3.zero
		local speed = Config.WALK_SPEED
		local move = hum.MoveDirection
		if wind.Magnitude > 0.1 and move.Magnitude > 0.1 then
			local into = -move:Dot(wind.Unit) -- 1 = straight into the wind
			local strength = math.clamp(wind.Magnitude / 45, 0, 1)
			speed = Config.WALK_SPEED * (1 - 0.45 * strength * into)
		end
		if player:GetAttribute("Frozen") then
			speed = 0
		end
		hum.WalkSpeed = speed

		-- ice axe climbing
		local axe = char:FindFirstChild("Ice Axe")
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
		local mid = iceAt(root.Position, reach)
		local feet = iceAt(root.Position - Vector3.new(0, 2.6, 0), reach)
		local pushing = move.Magnitude > 0.1 and move:Dot(flat) > 0.3
		if mid then
			Movement.climbing = true
			local into = -mid.Normal
			if pushing then
				root.AssemblyLinearVelocity = Vector3.new(0, CLIMB_SPEED, 0) + into * 2
			else
				-- let go of W to hang on the axe
				root.AssemblyLinearVelocity = into * 0.5 + Vector3.new(0, workspace.Gravity * dt, 0)
			end
		elseif feet and pushing and os.clock() > popCooldown then
			-- top of the wall: haul yourself over the lip
			popCooldown = os.clock() + 0.35
			root.AssemblyLinearVelocity = flat * 14 + Vector3.new(0, 16, 0)
		end
	end)
end

-- Belt and braces: swallow the jump input entirely.
UserInputService.JumpRequest:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Jump = false
	end
end)

-- Hand-over-hand rope crossing, driven locally for smoothness.
local Traverse = Remotes:WaitForChild("Traverse") :: RemoteEvent
Traverse.OnClientEvent:Connect(function(from: Vector3, to: Vector3)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not root or Movement.traversing then
		return
	end
	Movement.traversing = true
	hum.PlatformStand = true
	local dist = (to - from).Magnitude
	local duration = math.max(1.5, dist / 7)
	local facing = CFrame.lookAt(from, to).Rotation
	local t0 = os.clock()
	while os.clock() - t0 < duration and char.Parent and hum.Health > 0 do
		local a = (os.clock() - t0) / duration
		-- sag in the middle like a real rope, and a little shimmy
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

function Movement.init()
	player.CharacterAdded:Connect(setupCharacter)
	if player.Character then
		task.spawn(setupCharacter, player.Character)
	end
end

return Movement
