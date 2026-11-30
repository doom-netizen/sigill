--!strict
--[[
	Fight controls (keyboard / mouse, gamepad and touch):
		LMB / X / [L]      Light       - jabs, crosses, baton swings
		RMB / Y / [H]      Heavy       - hooks, uppercuts, elbows, knees
		E   / B / [K]      Kick        - kicks (body shots for Boxing, shield for Spartan)
		R   / RB / [S]     Signature   - style special (cooldown)
		F (hold) / LB      Guard       - tap right before a hit lands to PARRY
		Q / A + direction  Dodge       - A/D sidestep, S backstep, W dash, none = slip
		Space / A          Mash to get up when knocked down
		1-4                Taunts
	Inputs typed within Config.COMBO_WINDOW chain into the style's combo strings.
	Attacks are predicted locally (animation plays instantly) and confirmed by the server.
]]

local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local MoveData = require(Shared.Moves)
local Remotes = require(Shared.Remotes)

local ClientState = require(script.Parent.ClientState)
local RigAnimator = require(script.Parent.RigAnimator)

local ActionRemote = Remotes.event("Action")

local InputController = {}

local player = Players.LocalPlayer
local buffer = ""
local lastInputAt = 0
local busyUntil = 0
local dodgeReadyAt = 0
local cooldowns: { [string]: number } = {}
local blocking = false
local queued: string? = nil -- one buffered input pressed slightly early

InputController.onCombo = nil :: ((string, MoveData.Move) -> ())?

local function myChar(): Model?
	return player.Character
end

local function canFight(): boolean
	local c = myChar()
	if not c or not ClientState.isFighting() or ClientState.match.state ~= "fight" then
		return false
	end
	if c:GetAttribute("Downed") or c:GetAttribute("Stunned") then
		return false
	end
	return true
end

local function applySelfVelocity(vel: Vector3, duration: number)
	local c = myChar()
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local att = root:FindFirstChild("B3MoveAtt") :: Attachment?
	if not att then
		local a = Instance.new("Attachment")
		a.Name = "B3MoveAtt"
		a.Parent = root
		att = a
	end
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 1e6
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.VectorVelocity = Vector3.new(vel.X, math.max(vel.Y, 0), vel.Z)
	lv.Parent = root
	task.delay(duration, function()
		lv:Destroy()
	end)
end
InputController.applySelfVelocity = applySelfVelocity

local function styleInfo(): (MoveData.Style, boolean)
	local c = myChar()
	local style = MoveData.getStyle(c and c:GetAttribute("Style") :: string?)
	local southpaw = c ~= nil and c:GetAttribute("Southpaw") == true and style.id ~= "spartan"
	return style, southpaw
end

local function attack(input: string)
	if not canFight() then
		return
	end
	local t = os.clock()
	if t < busyUntil then
		-- buffer one press made during the last ~0.25s of recovery
		if busyUntil - t < 0.25 then
			queued = input
		end
		return
	end
	local c = myChar() :: Model
	local style, southpaw = styleInfo()
	if t - lastInputAt > Config.COMBO_WINDOW then
		buffer = ""
	end
	local id, newBuffer = MoveData.resolve(style, buffer, input, southpaw)
	if not id then
		return
	end
	local move = MoveData.getMove(id)
	if not move then
		return
	end
	local base = string.gsub(id, "_m$", "")
	if move.cooldown and (cooldowns[base] or 0) > t then
		-- special on cooldown: fall back to a single light
		return
	end
	local stamina = (c:GetAttribute("Stamina") or 100) :: number
	if stamina < move.stamina * 0.5 then
		InputController.flash("TOO TIRED")
		return
	end
	local speed = style.speedMult * (if stamina < 10 then 0.88 else 1)
	buffer = newBuffer
	lastInputAt = t
	busyUntil = t + (move.hitTime + move.recovery) / speed
	if move.cooldown then
		cooldowns[base] = t + move.cooldown
	end
	if blocking then
		blocking = false
		ActionRemote:FireServer("block", false)
	end
	RigAnimator.play(c, move.anim, speed)
	ActionRemote:FireServer("attack", id)
	if move.lunge then
		local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			task.delay(move.hitTime * 0.35 / speed, function()
				applySelfVelocity(root.CFrame.LookVector * move.lunge, 0.2)
			end)
		end
	end
	local cb = InputController.onCombo
	if cb then
		cb(newBuffer, move)
	end
end

local function setBlock(on: boolean)
	if on and not canFight() then
		return
	end
	if on == blocking then
		return
	end
	blocking = on
	ActionRemote:FireServer("block", on)
end

local function dodge()
	if not canFight() then
		return
	end
	local t = os.clock()
	if t < dodgeReadyAt or t < busyUntil then
		return
	end
	local c = myChar() :: Model
	local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = c:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	local md = hum.MoveDirection
	local cf = root.CFrame
	local dir = "slip"
	local vel = Vector3.zero
	if md.Magnitude > 0.2 then
		local f = md:Dot(cf.LookVector)
		local r = md:Dot(cf.RightVector)
		if math.abs(r) > math.abs(f) then
			dir = if r > 0 then "right" else "left"
			vel = cf.RightVector * (if r > 0 then 32 else -32)
		elseif f < 0 then
			dir = "back"
			vel = -cf.LookVector * 30
		else
			dir = "forward"
			vel = cf.LookVector * 28
		end
	else
		local options = { "slip", "slipr", "duck", "weave", "weaver" }
		dir = options[math.random(1, #options)]
	end
	dodgeReadyAt = t + Config.DODGE_COOLDOWN
	busyUntil = t + 0.3
	local anims = { left = "sidestep_left", right = "sidestep_right", back = "backstep", forward = "dash_forward", slip = "slip_left", slipr = "slip_right", duck = "duck", weave = "weave_left", weaver = "weave_right" }
	RigAnimator.play(c, anims[dir], 1)
	if vel.Magnitude > 0 then
		applySelfVelocity(vel, 0.15)
	end
	ActionRemote:FireServer("dodge", dir)
end

local TAUNTS = { "taunt_beckon", "taunt_chest_pound", "taunt_neck_crack", "taunt_shadowbox", "taunt_flex", "taunt_shrug", "taunt_bow", "taunt_slit" }
local function taunt(i: number)
	local c = myChar()
	if not c then
		return
	end
	local name = TAUNTS[i]
	if not name then
		return
	end
	if ClientState.isFighting() and ClientState.match.state == "fight" then
		if os.clock() < busyUntil or c:GetAttribute("Downed") then
			return
		end
	end
	RigAnimator.play(c, name, 1)
	ActionRemote:FireServer("taunt", name)
end
InputController.taunt = taunt

local function mash()
	local c = myChar()
	if c and c:GetAttribute("Downed") then
		ActionRemote:FireServer("mash")
		InputController.onMash()
	end
end
InputController.onMash = function() end
InputController.flash = function(_text: string) end

---------------------------------------------------------------------------
local function handler(actionName: string, state: Enum.UserInputState, _obj: InputObject): Enum.ContextActionResult
	local fighting = ClientState.isFighting()
	if not fighting then
		return Enum.ContextActionResult.Pass
	end
	if actionName == "B3_Block" then
		setBlock(state == Enum.UserInputState.Begin)
		return Enum.ContextActionResult.Sink
	end
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	if actionName == "B3_Light" then
		attack("L")
	elseif actionName == "B3_Heavy" then
		attack("H")
	elseif actionName == "B3_Kick" then
		attack("K")
	elseif actionName == "B3_Special" then
		attack("S")
	elseif actionName == "B3_Dodge" then
		dodge()
	elseif actionName == "B3_Mash" then
		mash()
	end
	return Enum.ContextActionResult.Sink
end

local bound = false
function InputController.setEnabled(on: boolean)
	if on == bound then
		return
	end
	bound = on
	if on then
		ContextActionService:BindActionAtPriority("B3_Light", handler, true, 3000, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonX)
		ContextActionService:BindActionAtPriority("B3_Heavy", handler, true, 3000, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonY)
		ContextActionService:BindActionAtPriority("B3_Kick", handler, true, 3000, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
		ContextActionService:BindActionAtPriority("B3_Special", handler, true, 3000, Enum.KeyCode.R, Enum.KeyCode.ButtonR1)
		ContextActionService:BindActionAtPriority("B3_Block", handler, true, 3000, Enum.KeyCode.F, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonL2)
		ContextActionService:BindActionAtPriority("B3_Dodge", handler, true, 3000, Enum.KeyCode.Q, Enum.KeyCode.ButtonR2)
		ContextActionService:BindActionAtPriority("B3_Mash", handler, true, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		for name, title in { B3_Light = "L", B3_Heavy = "H", B3_Kick = "K", B3_Special = "S", B3_Block = "G", B3_Dodge = "D", B3_Mash = "UP" } do
			ContextActionService:SetTitle(name, title)
		end
		pcall(function()
			ContextActionService:SetPosition("B3_Light", UDim2.new(1, -95, 1, -95))
			ContextActionService:SetPosition("B3_Heavy", UDim2.new(1, -165, 1, -75))
			ContextActionService:SetPosition("B3_Kick", UDim2.new(1, -95, 1, -165))
			ContextActionService:SetPosition("B3_Special", UDim2.new(1, -165, 1, -145))
			ContextActionService:SetPosition("B3_Block", UDim2.new(1, -235, 1, -75))
			ContextActionService:SetPosition("B3_Dodge", UDim2.new(1, -235, 1, -145))
			ContextActionService:SetPosition("B3_Mash", UDim2.new(1, -165, 1, -215))
		end)
	else
		for _, n in { "B3_Light", "B3_Heavy", "B3_Kick", "B3_Special", "B3_Block", "B3_Dodge", "B3_Mash" } do
			ContextActionService:UnbindAction(n)
		end
		if blocking then
			setBlock(false)
		end
	end
end

function InputController.resetLocal()
	buffer = ""
	busyUntil = 0
	cooldowns = {}
	queued = nil
	blocking = false
end

function InputController.cooldownRemaining(): number
	local style = styleInfo()
	local t = os.clock()
	return math.max(0, (cooldowns[style.special] or 0) - t)
end

function InputController.init()
	-- taunts (always available, even in the lobby)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or ClientState.inMenu then
			return
		end
		local map = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6, [Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8 }
		local i = map[input.KeyCode]
		if i then
			taunt(i)
		end
	end)

	Remotes.event("Cancel").OnClientEvent:Connect(function(kind: string)
		local c = myChar()
		if c and kind == "attack" then
			RigAnimator.stop(c)
			busyUntil = 0
		end
	end)

	Remotes.event("Knockback").OnClientEvent:Connect(function(vel: Vector3, duration: number)
		applySelfVelocity(vel, duration)
	end)

	-- face the opponent every frame while fighting (we own our character's physics)
	RunService.RenderStepped:Connect(function()
		local c = myChar()
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not root or not hum then
			return
		end
		local fighting = ClientState.isFighting()
		InputController.setEnabled(fighting)
		if not fighting then
			if not hum.AutoRotate then
				hum.AutoRotate = true
			end
			return
		end
		hum.AutoRotate = false
		local opp = ClientState.opponentModel()
		local oroot = opp and opp:FindFirstChild("HumanoidRootPart") :: BasePart?
		if oroot and not c:GetAttribute("Downed") then
			local pos = root.Position
			local target = Vector3.new(oroot.Position.X, pos.Y, oroot.Position.Z)
			if (target - pos).Magnitude > 0.3 then
				local goal = CFrame.lookAt(pos, target)
				local rate = if c:GetAttribute("Stunned") then 0.08 else 0.4
				root.CFrame = root.CFrame:Lerp(goal, rate)
			end
		end
		-- fire a buffered input as soon as recovery ends
		if queued and os.clock() >= busyUntil then
			local q = queued
			queued = nil
			attack(q :: string)
		end
	end)
end

return InputController
