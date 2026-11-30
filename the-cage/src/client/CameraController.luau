--!strict
--[[
	Three camera modes:
		menu   - slow cinematic dolly through the garage, orbiting the chalk circle
		fight  - side-on 2.5D framing of both fighters (you on the left), zooming with their
		         distance, with trauma-based shake and FOV punches on heavy hits
		lobby  - default Roblox follow camera (spectating / walking around)
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local ClientState = require(script.Parent.ClientState)

local CameraController = {}

local camera = workspace.CurrentCamera
local mode = "menu"
local trauma = 0
local fovKick = 0
local smoothCF: CFrame? = nil
local sideNormal: Vector3? = nil
CameraController.shakeScale = 1

function CameraController.setMode(m: string)
	if m == mode then
		return
	end
	mode = m
	smoothCF = nil
	sideNormal = nil
	camera = workspace.CurrentCamera
	if m == "lobby" then
		camera.CameraType = Enum.CameraType.Custom
		local char = Players.LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
		camera.FieldOfView = 70
	else
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local blur = Lighting:FindFirstChild("MenuBlur") :: BlurEffect?
	local dof = Lighting:FindFirstChild("DOF") :: DepthOfFieldEffect?
	if blur then
		TweenService:Create(blur, TweenInfo.new(0.6), { Size = if m == "menu" then 6 else 0 }):Play()
	end
	if dof then
		if m == "menu" then
			TweenService:Create(dof, TweenInfo.new(0.8), { FarIntensity = 0.55, FocusDistance = 18, InFocusRadius = 14, NearIntensity = 0.2 }):Play()
		else
			TweenService:Create(dof, TweenInfo.new(0.8), { FarIntensity = 0.12, FocusDistance = 26, InFocusRadius = 36, NearIntensity = 0 }):Play()
		end
	end
end

function CameraController.getMode(): string
	return mode
end

function CameraController.shake(amount: number)
	trauma = math.min(1, trauma + amount * CameraController.shakeScale)
end

function CameraController.punchFOV(amount: number)
	fovKick = math.max(fovKick, amount)
end

local function shakeOffset(t: number): CFrame
	local s = trauma * trauma
	if s < 0.0005 then
		return CFrame.identity
	end
	local yaw = math.noise(t * 22, 1.3) * 3.2 * s
	local pitch = math.noise(t * 22, 7.1) * 3.2 * s
	local roll = math.noise(t * 22, 13.7) * 2.4 * s
	local pos = Vector3.new(math.noise(t * 18, 3.3), math.noise(t * 18, 9.9), 0) * 0.35 * s
	return CFrame.new(pos) * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

local function menuCam(t: number): (CFrame, number)
	-- three slow shots blended in a loop: low orbit of the circle, pillar dolly, overhead
	local cycle = (t / 16) % 3
	local shot = math.floor(cycle)
	local k = cycle - shot
	local cf: CFrame
	if shot == 0 then
		local a = t * 0.05
		local pos = Vector3.new(math.cos(a) * 30, 3.2 + math.sin(t * 0.2) * 0.4, math.sin(a) * 30)
		cf = CFrame.lookAt(pos, Vector3.new(0, 1.5, 0))
	elseif shot == 1 then
		local x = -70 + k * 50
		cf = CFrame.lookAt(Vector3.new(x, 5.5, -30), Vector3.new(x + 22, 2, 0))
	else
		local a = t * 0.04
		local pos = Vector3.new(math.cos(a) * 14, 12.5, math.sin(a) * 14)
		cf = CFrame.lookAt(pos, Vector3.new(0, 0, 0))
	end
	return cf, 55
end

local function fightCam(dt: number): (CFrame?, number)
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local opp = ClientState.opponentModel()
	local oroot = opp and opp:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, 70
	end
	local me = root.Position
	local them = if oroot then oroot.Position else me + root.CFrame.LookVector * 8
	local state = ClientState.match.state
	local downed = char and char:GetAttribute("Downed")

	if state == "intro" then
		-- slow push-in from the side framing both fighters
		local mid = (me + them) / 2
		local axis = them - me
		local side = Vector3.new(-axis.Z, 0, axis.X)
		side = if side.Magnitude > 0 then side.Unit else Vector3.xAxis
		local t = os.clock()
		local pos = mid + side * (16 - math.sin(t * 0.3) * 2) + Vector3.new(0, 2.2, 0)
		return CFrame.lookAt(pos, mid + Vector3.new(0, 1.2, 0)), 50
	end
	if state == "matchEnd" or state == "roundEnd" then
		local winnerIdx = ClientState.match.lastResult and ClientState.match.lastResult.winner
		local slots = ClientState.match.slots
		local wm = slots and winnerIdx and slots[winnerIdx] and slots[winnerIdx].model
		local wr = wm and wm:FindFirstChild("HumanoidRootPart") :: BasePart?
		if wr then
			local t = os.clock() * 0.25
			local pos = wr.Position + Vector3.new(math.cos(t) * 9, -0.6, math.sin(t) * 9)
			return CFrame.lookAt(pos, wr.Position + Vector3.new(0, 1.2, 0)), 48
		end
	end
	-- SIDE VIEW (classic 2.5D fighting game framing):
	-- the camera sits perpendicular to the line between the fighters, far enough back to
	-- keep both in frame, and keeps you on the left of the screen. The side is locked with
	-- hysteresis so the camera glides around the circle instead of flipping when you cross.
	local axis = Vector3.new(them.X - me.X, 0, them.Z - me.Z)
	local dist = axis.Magnitude
	axis = if dist > 0.1 then axis.Unit else root.CFrame.LookVector
	local n = axis:Cross(Vector3.yAxis)
	if sideNormal and n:Dot(sideNormal) < 0 then
		n = -n
	end
	sideNormal = if sideNormal then sideNormal:Lerp(n, math.min(1, dt * 6)).Unit else n
	local mid = (me + them) / 2
	local back = math.clamp(10 + dist * 0.85, 12, 19)
	local height = if downed then 1.2 else 2.3
	local pos = mid + (sideNormal :: Vector3) * back + Vector3.new(0, height, 0)
	local focus = mid + Vector3.new(0, if downed then 0.2 else 0.9, 0)
	local cf = CFrame.lookAt(pos, focus)
	if downed then
		cf *= CFrame.Angles(0, 0, math.rad(6)) -- slight dutch tilt while you're on the floor
	end
	return cf, if downed then 46 else 50
end

function CameraController.init()
	RunService:BindToRenderStep("B3Camera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		camera = workspace.CurrentCamera
		local t = os.clock()
		trauma = math.max(0, trauma - dt * 1.6)
		fovKick = math.max(0, fovKick - dt * 30)
		if mode == "lobby" then
			if trauma > 0 then
				camera.CFrame *= shakeOffset(t)
			end
			return
		end
		local target: CFrame?, fov: number
		if mode == "menu" then
			target, fov = menuCam(t)
		else
			target, fov = fightCam(dt)
		end
		if not target then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		local alpha = 1 - math.exp(-dt * (if mode == "menu" then 2.5 else 9))
		if smoothCF then
			smoothCF = smoothCF:Lerp(target, alpha)
		else
			smoothCF = target
		end
		camera.CFrame = (smoothCF :: CFrame) * shakeOffset(t)
		camera.FieldOfView = camera.FieldOfView + ((fov + fovKick) - camera.FieldOfView) * math.min(1, dt * 8)
	end)
end

return CameraController
