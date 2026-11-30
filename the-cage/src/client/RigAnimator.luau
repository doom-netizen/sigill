--!strict
--[[
	Procedural R6 animator.
	Drives the six R6 Motor6Ds (RootJoint, Neck, shoulders, hips) of every B3 rig by writing
	Motor6D.Transform in RunService.PreSimulation - after Roblox's own animation step, so
	nothing can fight it. Motor6D.Transform does not replicate, so every client animates every
	fighter locally from the same AnimationLibrary data; the server only sends "play X".

	Layers (each per joint, blended with shortest-path angle wrapping):
		1. base      looping stance idle (style idle when fighting, lobby idle otherwise)
		2. loco      walk / run / fight-step loops weighted by actual velocity & direction
		3. overlay   holding guard / riot shield up (while the Blocking attribute is set)
		4. action    one-shot strikes, reactions, KOs, taunts (crossfades from the current pose)
		5. springs   procedural hit flinch on torso & head + breathing + hitstop freeze
		6. looseness every joint channel follows the blended pose through an under-damped
		             spring, so limbs lag, overshoot and settle (follow-through) instead of
		             snapping rigidly; the head lags the torso, the torso lags the hips.
		             Plus noise micro-motion, weight shifts and random idle fidgets.
]]

local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AnimationLibrary = require(Shared.AnimationLibrary)
local MoveData = require(Shared.Moves)

type Pose = { [string]: { number } }

local JOINTS = { "T", "H", "RA", "LA", "RL", "LL" }
local CHANNELS = { T = 6, H = 3, RA = 3, LA = 3, RL = 3, LL = 3 }

local RigAnimator = {}

type Action = {
	anim: AnimationLibrary.Anim,
	t: number,
	speed: number,
	from: Pose?,
	fade: number,
	nextName: string?,
	hold: boolean,
}

type Rig = {
	model: Model,
	motors: { [string]: Motor6D },
	baseName: string?,
	baseT: number,
	locoT: number,
	locoW: number,
	overlayW: number,
	action: Action?,
	last: Pose,
	scratch: { Pose },
	flinch: Vector3, -- spring offsets (deg): x pitch, y yaw, z roll
	flinchV: Vector3,
	headFlinch: Vector3,
	headFlinchV: Vector3,
	freezeUntil: number,
	manual: boolean,
	manualBase: string?,
	lastPos: Vector3?,
	sp: Pose, -- spring positions (what is actually shown)
	sv: Pose, -- spring velocities
	spInit: boolean,
	nextFidget: number,
	seed: number,
}

-- Looseness springs per joint: { angular frequency, damping ratio }. Lower damping = more
-- overshoot / wobble. Limbs are loosest, the torso a bit firmer, the head lags most.
local SPRING = {
	T = { 21, 0.62 },
	H = { 15, 0.45 },
	RA = { 23, 0.5 },
	LA = { 23, 0.5 },
	RL = { 25, 0.62 },
	LL = { 25, 0.62 },
}
local SPRING_POS = { 30, 0.82 } -- torso translation (kept firmer so bodies don't sink into the floor)
local FIDGETS = { "fidget_shake_arms", "fidget_neck_roll", "fidget_bounce", "fidget_glove_adjust", "fidget_shoulder_roll" }
local INJURY_IDLES = { head = "injured_head_idle", body = "injured_ribs_idle", larm = "injured_arm_idle", rarm = "injured_arm_idle", lleg = "injured_limp_idle", rleg = "injured_limp_idle" }

local rigs: { [Model]: Rig } = {}

---------------------------------------------------------------------------
-- pose helpers (allocation-free where it matters)
---------------------------------------------------------------------------
local function newPose(): Pose
	local p: Pose = {}
	for _, j in JOINTS do
		local c = {}
		for i = 1, CHANNELS[j] do
			c[i] = 0
		end
		p[j] = c
	end
	return p
end

local function copyInto(dst: Pose, src: Pose)
	for _, j in JOINTS do
		local d, s = dst[j], src[j]
		for i = 1, CHANNELS[j] do
			d[i] = s[i] or 0
		end
	end
end

local function wrap(d: number): number
	d = (d + 180) % 360 - 180
	return d
end

-- out = a + (b - a) * w   (angles take the short way round)
local function blendInto(out: Pose, a: Pose, b: Pose, w: number)
	for _, j in JOINTS do
		local o, ca, cb = out[j], a[j], b[j]
		for i = 1, CHANNELS[j] do
			local va, vb = ca[i] or 0, cb[i] or 0
			if j == "T" and i >= 4 then
				o[i] = va + (vb - va) * w
			else
				o[i] = va + wrap(vb - va) * w
			end
		end
	end
end

local function ease(kind: string?, x: number): number
	if kind == "in" then
		return x * x * x
	elseif kind == "out" then
		local y = 1 - x
		return 1 - y * y * y
	elseif kind == "inout" then
		return if x < 0.5 then 4 * x * x * x else 1 - ((-2 * x + 2) ^ 3) / 2
	end
	return x
end

-- Sample anim at time t into `out`; joints the keyframes don't mention come from `base`.
local function sample(anim: AnimationLibrary.Anim, t: number, base: Pose, out: Pose)
	local keys = anim.keys
	local n = #keys
	if anim.loop then
		t = t % anim.duration
	else
		t = math.clamp(t, 0, anim.duration)
	end
	local k0, k1 = keys[1], keys[n]
	for i = 1, n - 1 do
		if t >= keys[i].t and t <= keys[i + 1].t then
			k0, k1 = keys[i], keys[i + 1]
			break
		end
	end
	local span = k1.t - k0.t
	local x = if span > 0 then math.clamp((t - k0.t) / span, 0, 1) else 1
	x = ease(k1.ease, x)
	for _, j in JOINTS do
		local o = out[j]
		local a = k0.pose[j] or base[j]
		local b = k1.pose[j] or base[j]
		for i = 1, CHANNELS[j] do
			local va, vb = a[i] or 0, b[i] or 0
			o[i] = va + (vb - va) * x -- raw (no wrap) so spins animate fully
		end
	end
end

---------------------------------------------------------------------------
-- joint application (anatomical channels -> real R6 joint axes)
---------------------------------------------------------------------------
local rad = math.rad
local function torsoCF(c: { number }): CFrame
	return CFrame.new(-c[4], -c[6], c[5]) * CFrame.Angles(0, 0, rad(c[1])) * CFrame.Angles(rad(c[2]), 0, 0) * CFrame.Angles(0, -rad(c[3]), 0)
end
local function headCF(c: { number }): CFrame
	return CFrame.Angles(0, 0, rad(c[1])) * CFrame.Angles(rad(c[2]), 0, 0) * CFrame.Angles(0, -rad(c[3]), 0)
end
local function rightLimbCF(c: { number }): CFrame
	return CFrame.Angles(0, 0, rad(c[1])) * CFrame.Angles(-rad(c[2]), 0, 0) * CFrame.Angles(0, rad(c[3]), 0)
end
local function leftLimbCF(c: { number }): CFrame
	return CFrame.Angles(0, 0, -rad(c[1])) * CFrame.Angles(-rad(c[2]), 0, 0) * CFrame.Angles(0, rad(c[3]), 0)
end

local MOTOR_NAMES = { T = "RootJoint", H = "Neck", RA = "Right Shoulder", LA = "Left Shoulder", RL = "Right Hip", LL = "Left Hip" }

local function findMotors(model: Model): { [string]: Motor6D }?
	local root = model:FindFirstChild("HumanoidRootPart")
	local torso = model:FindFirstChild("Torso")
	if not root or not torso then
		return nil
	end
	local motors: { [string]: Motor6D } = {}
	for j, name in MOTOR_NAMES do
		local parent = if j == "T" then root else torso
		local m = parent:FindFirstChild(name)
		if not m or not m:IsA("Motor6D") then
			return nil
		end
		motors[j] = m
	end
	return motors
end

---------------------------------------------------------------------------
-- rig registry
---------------------------------------------------------------------------
function RigAnimator.addRig(model: Model, manual: boolean?): boolean
	if rigs[model] then
		return true
	end
	local motors = findMotors(model)
	if not motors then
		return false
	end
	rigs[model] = {
		model = model,
		motors = motors,
		baseName = nil,
		baseT = math.random() * 3,
		locoT = 0,
		locoW = 0,
		overlayW = 0,
		action = nil,
		last = newPose(),
		scratch = { newPose(), newPose(), newPose(), newPose(), newPose() },
		flinch = Vector3.zero,
		flinchV = Vector3.zero,
		headFlinch = Vector3.zero,
		headFlinchV = Vector3.zero,
		freezeUntil = 0,
		manual = manual == true,
		manualBase = nil,
		lastPos = nil,
		sp = newPose(),
		sv = newPose(),
		spInit = false,
		nextFidget = os.clock() + 3 + math.random() * 5,
		seed = math.random() * 100,
	}
	model.Destroying:Connect(function()
		rigs[model] = nil
	end)
	return true
end

function RigAnimator.removeRig(model: Model)
	rigs[model] = nil
end

function RigAnimator.play(model: Model, name: string, speed: number?, opts: { [string]: any }?)
	local rig = rigs[model]
	if not rig then
		if not RigAnimator.addRig(model) then
			return
		end
		rig = rigs[model]
	end
	if name == "__stop" then
		rig.action = nil
		return
	end
	local anim = AnimationLibrary.get(name)
	if not anim then
		return
	end
	-- don't let low-priority anims (taunts) cut off a KO / stagger in progress
	local cur = rig.action
	if cur and not cur.hold and cur.t < cur.anim.duration and cur.anim.priority > anim.priority + 2 then
		return
	end
	local from = rig.scratch[5]
	copyInto(from, rig.last)
	rig.action = {
		anim = anim,
		t = 0,
		speed = speed or 1,
		from = from,
		fade = if anim.category == "ko" then 0.12 else 0.07,
		nextName = if opts then opts.next else nil,
		hold = if opts and opts.hold then true else (anim.loop or anim.category == "result" and anim.name == "defeat_kneel"),
	}
end

function RigAnimator.stop(model: Model)
	local rig = rigs[model]
	if rig then
		rig.action = nil
	end
end

function RigAnimator.isPlaying(model: Model): string?
	local rig = rigs[model]
	local a = rig and rig.action
	if a and (a.hold or a.t < a.anim.duration) then
		return a.anim.name
	end
	return nil
end

function RigAnimator.setBase(model: Model, name: string?)
	local rig = rigs[model]
	if rig then
		rig.manualBase = name
	end
end

-- Procedural flinch. dir is world-space direction the hit travels.
function RigAnimator.flinch(model: Model, dir: Vector3, strength: number)
	local rig = rigs[model]
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not rig or not root then
		return
	end
	local rel = root.CFrame:VectorToObjectSpace(dir)
	-- pushed back => lean back (negative pitch), pushed sideways => roll
	rig.flinchV += Vector3.new(rel.Z * 260, -rel.X * 120, rel.X * 200) * strength
	rig.headFlinchV += Vector3.new(rel.Z * 420, -rel.X * 380, rel.X * 300) * strength
end

-- Hitstop: freeze the rig for a few frames on impact
function RigAnimator.hitStop(model: Model, duration: number)
	local rig = rigs[model]
	if rig then
		rig.freezeUntil = os.clock() + duration
	end
end

---------------------------------------------------------------------------
-- per-frame
---------------------------------------------------------------------------
local function chooseBase(rig: Rig): string
	if rig.manualBase then
		return rig.manualBase
	end
	local m = rig.model
	if m:GetAttribute("InFight") then
		local style = MoveData.getStyle(m:GetAttribute("Style") :: string?)
		if m:GetAttribute("Stunned") then
			return "stunned_loop"
		end
		local injury = m:GetAttribute("InjuryState")
		if typeof(injury) == "string" and INJURY_IDLES[injury] then
			return INJURY_IDLES[injury]
		end
		if style.id ~= "spartan" and m:GetAttribute("Southpaw") then
			return "idle_southpaw"
		end
		return style.idle
	end
	return if m:GetAttribute("Spectating") then "idle_spectate" else "idle_lobby"
end

local function step(rig: Rig, dt: number)
	local model = rig.model
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local clock = os.clock()
	local frozen = clock < rig.freezeUntil
	local adt = if frozen then 0 else dt

	local base, loco, over, act = rig.scratch[1], rig.scratch[2], rig.scratch[3], rig.scratch[4]
	local out = rig.last

	-- 1. base
	local baseName = chooseBase(rig)
	if baseName ~= rig.baseName then
		rig.baseName = baseName
	end
	rig.baseT += adt
	local baseAnim = AnimationLibrary.get(baseName) or (AnimationLibrary.get("idle_lobby") :: AnimationLibrary.Anim)
	sample(baseAnim, rig.baseT, base, base) -- idles define every joint

	-- 2. locomotion from real velocity (works for remote players and bots alike)
	local pos = root.Position
	local vel: Vector3
	if rig.lastPos and dt > 0 then
		vel = (pos - rig.lastPos) / dt
	else
		vel = root.AssemblyLinearVelocity
	end
	rig.lastPos = pos
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local speed = flatVel.Magnitude
	if speed > 60 then
		speed = 0 -- teleports
	end
	local inFight = model:GetAttribute("InFight") == true
	local downed = model:GetAttribute("Downed") == true
	local targetW = if downed then 0 else math.clamp((speed - 0.6) / 6, 0, 1)
	rig.locoW += (targetW - rig.locoW) * math.min(1, dt * 10)
	local blended = base
	if rig.locoW > 0.01 then
		local locoName: string
		local rate: number
		if inFight then
			local cf = root.CFrame
			local fwd = flatVel:Dot(cf.LookVector)
			local side = flatVel:Dot(cf.RightVector)
			if math.abs(fwd) >= math.abs(side) then
				locoName = if fwd >= 0 then "fight_step_forward" else "fight_step_back"
			else
				locoName = if side >= 0 then "fight_strafe_right" else "fight_strafe_left"
			end
			rate = math.clamp(speed / 9, 0.5, 1.6)
		else
			locoName = if speed > 15 then "run_lobby" else "walk_lobby"
			rate = math.clamp(speed / (if speed > 15 then 18 else 11), 0.6, 1.6)
		end
		rig.locoT += adt * rate
		local la = AnimationLibrary.get(locoName)
		if la then
			sample(la, rig.locoT, base, loco)
			blendInto(loco, base, loco, rig.locoW)
			blended = loco
		end
	end

	-- 3. guard overlay
	local blocking = model:GetAttribute("Blocking") == true and inFight and not downed
	local ow = if blocking then 1 else 0
	rig.overlayW += (ow - rig.overlayW) * math.min(1, dt * 22)
	if rig.overlayW > 0.01 then
		local style = MoveData.getStyle(model:GetAttribute("Style") :: string?)
		local oa = AnimationLibrary.get(style.blockHold)
		if oa then
			sample(oa, rig.baseT, blended, over)
			blendInto(over, blended, over, rig.overlayW)
			blended = over
		end
	end

	-- 4. action
	local a = rig.action
	if a then
		a.t += adt * a.speed
		local finished = a.t >= a.anim.duration
		if finished and not a.hold then
			if a.nextName then
				local nxt = AnimationLibrary.get(a.nextName)
				if nxt then
					rig.action = { anim = nxt, t = 0, speed = 1, from = nil, fade = 0, nextName = nil, hold = true }
					a = rig.action
				else
					rig.action = nil
					a = nil
				end
			else
				rig.action = nil
				a = nil
			end
		end
		if a then
			sample(a.anim, a.t, blended, act)
			if a.from and a.t < a.fade then
				blendInto(act, a.from, act, a.t / a.fade)
			end
			blended = act
		end
	end
	-- a downed rig with no action should stay on the floor (e.g. joined mid-KO)
	if not rig.action and downed then
		local pose = AnimationLibrary.get((model:GetAttribute("DownPose") :: string?) or "downed_back")
		if pose then
			rig.action = { anim = pose, t = 0, speed = 1, from = nil, fade = 0, nextName = nil, hold = true }
		end
	elseif rig.action and rig.action.hold and not downed and (string.sub(rig.action.anim.name, 1, 7) == "downed_" or string.sub(rig.action.anim.name, 1, 5) == "dead_" or rig.action.anim.name == "injured_down_loop") then
		rig.action = nil -- got up (server will also send the getup anim)
	end

	copyInto(out, blended)

	-- 5. springs (critically damped-ish)
	local k, d = 180, 18
	rig.flinchV += (-rig.flinch * k - rig.flinchV * d) * dt
	rig.flinch += rig.flinchV * dt
	rig.headFlinchV += (-rig.headFlinch * 220 - rig.headFlinchV * 16) * dt
	rig.headFlinch += rig.headFlinchV * dt
	local T, H = out.T, out.H
	T[1] += rig.flinch.Y
	T[2] += rig.flinch.X
	T[3] += rig.flinch.Z
	H[1] += rig.headFlinch.Y
	H[2] += rig.headFlinch.X
	H[3] += rig.headFlinch.Z
	if not downed then
		-- life: breathing, weight shifting from foot to foot and noise micro-motion
		local sd = rig.seed
		local br = math.sin(clock * 2.4 + sd)
		local amp = if inFight then 1 else 0.6
		T[5] += br * 0.025 * amp
		H[2] += br * 0.8 * amp
		local shift = math.sin(clock * 0.9 + sd) * amp
		T[3] += shift * 2.2
		T[4] += shift * 0.06
		T[1] += math.noise(clock * 0.6, sd) * 3 * amp
		H[1] += math.noise(clock * 0.5, sd + 7) * 6 * amp
		H[3] += math.noise(clock * 0.5, sd + 9) * 3 * amp
		for _, j in { "RA", "LA" } do
			local c = out[j]
			c[1] += math.noise(clock * 0.8, sd + (if j == "RA" then 3 else 5)) * 4 * amp
			c[2] += math.noise(clock * 0.7, sd + (if j == "RA" then 11 else 13)) * 3 * amp
		end
		-- counter-rotate the torso against the legs while moving (hips lead, shoulders follow)
		if rig.locoW > 0.05 then
			T[1] += math.sin(rig.locoT * math.pi * 2) * 6 * rig.locoW
		end
		-- random idle fidgets when standing still with nothing else going on
		if not rig.manual and not rig.action and speed < 1 and not blocking and clock > rig.nextFidget then
			rig.nextFidget = clock + 5 + math.random() * 7
			if not model:GetAttribute("Stunned") then
				RigAnimator.play(model, FIDGETS[math.random(1, #FIDGETS)], 1)
			end
		end
	end

	-- 6. looseness springs: show a spring-smoothed version of the target pose
	local sp, sv = rig.sp, rig.sv
	if not rig.spInit then
		copyInto(sp, out)
		rig.spInit = true
	elseif not frozen then
		local steps = math.clamp(math.ceil(dt / (1 / 120)), 1, 6)
		local h = math.min(dt, 0.1) / steps
		for _ = 1, steps do
			for _, j in JOINTS do
				local tc, pc, vc = out[j], sp[j], sv[j]
				local cfg = SPRING[j]
				for i = 1, CHANNELS[j] do
					local w, z = cfg[1], cfg[2]
					local err: number
					if j == "T" and i >= 4 then
						w, z = SPRING_POS[1], SPRING_POS[2]
						err = tc[i] - pc[i]
					else
						err = wrap(tc[i] - pc[i])
					end
					local acc = w * w * err - 2 * z * w * vc[i]
					vc[i] += acc * h
					pc[i] += vc[i] * h
				end
			end
		end
	end

	-- apply
	local m = rig.motors
	m.T.Transform = torsoCF(sp.T)
	m.H.Transform = headCF(sp.H)
	m.RA.Transform = rightLimbCF(sp.RA)
	m.LA.Transform = leftLimbCF(sp.LA)
	m.RL.Transform = rightLimbCF(sp.RL)
	m.LL.Transform = leftLimbCF(sp.LL)
end

function RigAnimator.init()
	local function tryAdd(inst: Instance)
		if inst:IsA("Model") then
			task.spawn(function()
				-- wait for joints to replicate
				for _ = 1, 50 do
					if RigAnimator.addRig(inst) then
						return
					end
					task.wait(0.1)
				end
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal("B3Rig"):Connect(tryAdd)
	for _, m in CollectionService:GetTagged("B3Rig") do
		tryAdd(m)
	end
	Players.LocalPlayer.CharacterAdded:Connect(tryAdd)

	RunService.PreSimulation:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero
		for model, rig in rigs do
			if not model.Parent then
				rigs[model] = nil
				continue
			end
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			-- far-away crowd members animate at a lower rate
			if root and not rig.manual and (root.Position - camPos).Magnitude > 160 then
				continue
			end
			step(rig, dt)
		end
	end)
end

return RigAnimator
