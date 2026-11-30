--!strict
--[[
	AnimationLibrary
	================
	Every animation in B3 is data: keyframed R6 poses that the client-side procedural
	animator (client/RigAnimator) plays by writing Motor6D.Transform directly. No uploaded
	animation assets are needed, so the whole game works the moment the place is opened,
	and the server can read the exact same timing data (e.g. `hit`) for authoritative hit
	detection.

	Pose channels (degrees / studs), authored in "anatomical" space - RigAnimator converts
	them to each R6 joint's real axes:
		T  (torso / RootJoint) = { yaw(+left), pitch(+lean forward), roll(+lean right), x(+right), y(+up), z(+forward) }
		H  (head / Neck)       = { yaw(+left), pitch(+look down), roll(+tilt right) }
		RA / LA (arms)         = { pitch(+raise forward), abd(+out to the side), twist(+yaw left) }
		RL / LL (legs)         = { pitch(+swing forward), abd(+out to the side), twist(+yaw left) }

	A joint missing from a keyframe means "whatever the base stance is doing", so strikes
	blend naturally out of and back into any fighting style's guard.

	Stances are orthodox (left foot forward). Every strike also gets an automatic mirrored
	"<name>_m" version (southpaw / opposite side), used by bots, southpaw stance and some
	combo strings.
]]

export type Channel = { number }
export type Pose = { [string]: Channel }
export type Key = { t: number, pose: Pose, ease: string? }
export type Anim = {
	name: string,
	duration: number,
	loop: boolean,
	hit: number?, -- seconds into the anim the strike connects
	category: string,
	keys: { Key },
	priority: number,
}

local Library: { [string]: Anim } = {}
local Order: { string } = {}

local function add(name: string, category: string, duration: number, keys: { Key }, opts: { [string]: any }?)
	local a: Anim = {
		name = name,
		duration = duration,
		loop = if opts and opts.loop then true else false,
		hit = if opts then opts.hit else nil,
		category = category,
		keys = keys,
		priority = if opts and opts.priority then opts.priority else 1,
	}
	Library[name] = a
	table.insert(Order, name)
	return a
end

local function K(t: number, pose: Pose, ease: string?): Key
	return { t = t, pose = pose, ease = ease }
end

---------------------------------------------------------------------------
-- Mirroring (left <-> right)
---------------------------------------------------------------------------
local function mirrorChannel(joint: string, c: Channel): Channel
	if joint == "T" then
		return { -(c[1] or 0), c[2] or 0, -(c[3] or 0), -(c[4] or 0), c[5] or 0, c[6] or 0 }
	elseif joint == "H" then
		return { -(c[1] or 0), c[2] or 0, -(c[3] or 0) }
	else
		return { c[1] or 0, c[2] or 0, -(c[3] or 0) }
	end
end

local SWAP = { RA = "LA", LA = "RA", RL = "LL", LL = "RL", T = "T", H = "H" }

local function mirrorPose(p: Pose): Pose
	local out: Pose = {}
	for joint, c in p do
		out[SWAP[joint]] = mirrorChannel(joint, c)
	end
	return out
end

local function mirrorAnim(src: Anim, newName: string)
	local keys: { Key } = {}
	for _, k in src.keys do
		table.insert(keys, K(k.t, mirrorPose(k.pose), k.ease))
	end
	add(newName, src.category, src.duration, keys, { loop = src.loop, hit = src.hit, priority = src.priority })
end

---------------------------------------------------------------------------
-- Reference guard (generic orthodox), used inside strike recoveries
---------------------------------------------------------------------------
local GUARD: Pose = {
	T = { -20, 6, 0, 0, -0.12, 0 },
	H = { 18, -4, 0 },
	LA = { 96, -28, 0 },
	RA = { 84, -40, 0 },
	LL = { 18, 6, 20 },
	RL = { -16, 8, 20 },
}

-- strike(): standard 5-key strike shape: base -> windup -> IMPACT -> hold -> base
local function strike(name: string, category: string, dur: number, hit: number, wind: Pose, impact: Pose, hold: number?)
	local windT = hit * 0.55
	local holdT = math.min(dur - 0.05, hit + (hold or 0.08))
	return add(name, category, dur, {
		K(0, {}),
		K(windT, wind, "out"),
		K(hit, impact, "in"),
		K(holdT, impact, "linear"),
		K(dur, {}, "inout"),
	}, { hit = hit, priority = 3 })
end

---------------------------------------------------------------------------
-- 1. STANCES (looping idles) ----------------------------------------------
---------------------------------------------------------------------------
local function idle(name: string, a: Pose, b: Pose, period: number)
	add(name, "stance", period, {
		K(0, a),
		K(period * 0.5, b, "inout"),
		K(period, a, "inout"),
	}, { loop = true, priority = 0 })
end

idle("idle_lobby", {
	T = { 0, 2, 0, 0, 0, 0 },
	H = { 0, 2, 0 },
	LA = { 4, 6, 0 },
	RA = { 4, 6, 0 },
	LL = { 2, 4, 0 },
	RL = { -2, 4, 0 },
}, {
	T = { 0, 3, 0, 0, -0.03, 0 },
	H = { 2, 4, 0 },
	LA = { 6, 7, 0 },
	RA = { 6, 7, 0 },
	LL = { 2, 4, 0 },
	RL = { -2, 4, 0 },
}, 3.2)

idle("idle_spectate", { -- arms crossed, weight on one leg
	T = { 0, 0, 3, 0, 0, 0 },
	H = { 0, 6, -3 },
	LA = { 70, -55, 20 },
	RA = { 60, -60, -20 },
	LL = { 0, 8, 0 },
	RL = { 4, 2, 0 },
}, {
	T = { 0, 1, 4, 0, -0.03, 0 },
	H = { 4, 8, -3 },
	LA = { 72, -55, 20 },
	RA = { 62, -60, -20 },
	LL = { 0, 8, 0 },
	RL = { 4, 2, 0 },
}, 4)

idle("idle_boxing", GUARD, {
	T = { -22, 9, 0, 0, -0.2, 0.04 },
	H = { 20, -2, 0 },
	LA = { 98, -26, 0 },
	RA = { 86, -38, 0 },
	LL = { 20, 6, 20 },
	RL = { -18, 8, 20 },
}, 0.72)

idle("idle_muaythai", { -- tall, square, high guard, lead leg light
	T = { -10, -2, 0, 0, 0, 0 },
	H = { 10, 2, 0 },
	LA = { 118, -32, 10 },
	RA = { 112, -36, -10 },
	LL = { 14, 8, 10 },
	RL = { -10, 8, 10 },
}, {
	T = { -12, -3, 0, 0, 0.05, 0 },
	H = { 12, 3, 0 },
	LA = { 120, -32, 10 },
	RA = { 114, -36, -10 },
	LL = { 26, 8, 10 },
	RL = { -10, 8, 10 },
}, 1.1)

idle("idle_kickbox", {
	T = { -25, 4, 0, 0, -0.1, 0 },
	H = { 22, -2, 0 },
	LA = { 100, -22, 0 },
	RA = { 92, -36, 0 },
	LL = { 22, 6, 24 },
	RL = { -20, 8, 24 },
}, {
	T = { -27, 6, 0, 0, -0.18, 0 },
	H = { 24, 0, 0 },
	LA = { 102, -20, 0 },
	RA = { 94, -34, 0 },
	LL = { 24, 6, 24 },
	RL = { -22, 8, 24 },
}, 0.55)

idle("idle_brawler", { -- low hands, chin up, rolling shoulders
	T = { -8, 10, 0, 0, -0.15, 0 },
	H = { 6, -10, 0 },
	LA = { 55, -15, 0 },
	RA = { 45, -10, 0 },
	LL = { 14, 12, 8 },
	RL = { -12, 12, 8 },
}, {
	T = { 8, 12, 0, 0, -0.2, 0 },
	H = { -6, -8, 0 },
	LA = { 60, -18, 0 },
	RA = { 52, -14, 0 },
	LL = { 14, 12, 8 },
	RL = { -12, 12, 8 },
}, 1.6)

idle("idle_karate", { -- side-on, lead hand extended
	T = { -45, 0, 0, 0, -0.1, 0 },
	H = { 42, 0, 0 },
	LA = { 80, 0, 0 },
	RA = { 70, -45, 0 },
	LL = { 26, 4, 45 },
	RL = { -24, 6, 45 },
}, {
	T = { -45, 1, 0, 0, -0.14, 0 },
	H = { 42, 1, 0 },
	LA = { 82, 0, 0 },
	RA = { 72, -45, 0 },
	LL = { 26, 4, 45 },
	RL = { -24, 6, 45 },
}, 2.0)

idle("idle_mma", { -- low wide stance, hands open, ready to level change
	T = { -15, 14, 0, 0, -0.3, 0 },
	H = { 14, -12, 0 },
	LA = { 88, -18, 0 },
	RA = { 76, -30, 0 },
	LL = { 22, 14, 15 },
	RL = { -20, 14, 15 },
}, {
	T = { -18, 16, 0, 0, -0.36, 0 },
	H = { 16, -14, 0 },
	LA = { 90, -16, 0 },
	RA = { 78, -28, 0 },
	LL = { 22, 14, 15 },
	RL = { -20, 14, 15 },
}, 0.9)

idle("idle_spartan", { -- shield up in front (left), baton cocked on the right
	T = { -12, 4, 0, 0, -0.1, 0 },
	H = { 10, 0, 0 },
	LA = { 80, -40, 0 },
	RA = { 40, 10, 0 },
	LL = { 18, 8, 12 },
	RL = { -16, 8, 12 },
}, {
	T = { -12, 6, 0, 0, -0.16, 0 },
	H = { 10, 1, 0 },
	LA = { 82, -40, 0 },
	RA = { 44, 10, 0 },
	LL = { 18, 8, 12 },
	RL = { -16, 8, 12 },
}, 1.3)

idle("idle_southpaw", mirrorPose(GUARD), mirrorPose({
	T = { -22, 9, 0, 0, -0.2, 0.04 },
	H = { 20, -2, 0 },
	LA = { 98, -26, 0 },
	RA = { 86, -38, 0 },
	LL = { 20, 6, 20 },
	RL = { -18, 8, 20 },
}), 0.72)

idle("stunned_loop", {
	T = { 0, -8, 6, 0, -0.1, 0 },
	H = { 10, -15, 12 },
	LA = { 15, 15, 0 },
	RA = { 10, 20, 0 },
	LL = { 6, 8, 0 },
	RL = { -6, 6, 0 },
}, {
	T = { 0, -4, -8, 0, -0.2, 0 },
	H = { -10, -10, -14 },
	LA = { 20, 18, 0 },
	RA = { 18, 14, 0 },
	LL = { 4, 6, 0 },
	RL = { -4, 8, 0 },
}, 0.9)

idle("downed_back", {
	T = { 0, -90, 0, 0, -2.5, -1.6 },
	H = { 0, 10, 0 },
	LA = { 120, 40, 0 },
	RA = { 100, 50, 0 },
	LL = { 10, 8, 0 },
	RL = { 4, 14, 0 },
}, {
	T = { 0, -88, 2, 0, -2.48, -1.6 },
	H = { 8, 4, 0 },
	LA = { 124, 42, 0 },
	RA = { 104, 48, 0 },
	LL = { 12, 8, 0 },
	RL = { 6, 14, 0 },
}, 2.4)

idle("downed_front", {
	T = { 0, 90, 0, 0, -2.5, 1.6 },
	H = { 40, -20, 0 },
	LA = { 170, 20, 0 },
	RA = { 20, 30, 0 },
	LL = { 0, 6, 0 },
	RL = { 0, 10, 0 },
}, {
	T = { 0, 88, 0, 0, -2.45, 1.6 },
	H = { 40, -24, 0 },
	LA = { 168, 22, 0 },
	RA = { 24, 30, 0 },
	LL = { 0, 6, 0 },
	RL = { 0, 10, 0 },
}, 2.2)

idle("block_high_hold", { -- shell: both forearms over the face (overlay layer)
	T = { -10, 14, 0, 0, -0.25, 0 },
	H = { 8, 12, 0 },
	LA = { 130, -48, 20 },
	RA = { 128, -50, -20 },
}, {
	T = { -10, 15, 0, 0, -0.27, 0 },
	H = { 8, 13, 0 },
	LA = { 131, -48, 20 },
	RA = { 129, -50, -20 },
}, 0.6)

idle("block_shield_hold", {
	T = { -25, 10, 0, 0, -0.2, 0 },
	H = { 20, 8, 0 },
	LA = { 92, -55, 0 },
	RA = { 60, 0, 0 },
}, {
	T = { -25, 11, 0, 0, -0.22, 0 },
	H = { 20, 9, 0 },
	LA = { 93, -55, 0 },
	RA = { 62, 0, 0 },
}, 0.6)

---------------------------------------------------------------------------
-- 2. LOCOMOTION (looping; legs + torso only so arms keep the stance) -------
---------------------------------------------------------------------------
local function gait(name: string, period: number, legAmp: number, armAmp: number, bob: number, abd: number, extra: Pose?)
	local function at(s: number): Pose
		local p: Pose = {
			T = { 0, 0, 0, 0, -math.abs(s) * bob, 0 },
			LL = { legAmp * s, abd, 0 },
			RL = { -legAmp * s, abd, 0 },
		}
		if armAmp ~= 0 then
			p.LA = { -armAmp * s, 6, 0 }
			p.RA = { armAmp * s, 6, 0 }
		end
		if extra then
			for j, c in extra do
				p[j] = c
			end
		end
		return p
	end
	add(name, "locomotion", period, {
		K(0, at(1)),
		K(period * 0.25, at(0), "inout"),
		K(period * 0.5, at(-1), "inout"),
		K(period * 0.75, at(0), "inout"),
		K(period, at(1), "inout"),
	}, { loop = true, priority = 0 })
end

gait("walk_lobby", 1.0, 32, 28, 0.08, 3)
gait("run_lobby", 0.62, 55, 50, 0.16, 3, nil)
gait("fight_step_forward", 0.7, 22, 0, 0.1, 8)
gait("fight_step_back", 0.75, -20, 0, 0.1, 8)

local function shuffle(name: string, dir: number)
	add(name, "locomotion", 0.6, {
		K(0, { LL = { 10, 6 + 14 * dir, 0 }, RL = { -10, 6 - 14 * dir, 0 }, T = { 0, 0, -4 * dir, 0, -0.12, 0 } }),
		K(0.3, { LL = { 10, 14, 0 }, RL = { -10, 14, 0 }, T = { 0, 0, 4 * dir, 0, -0.2, 0 } }, "inout"),
		K(0.6, { LL = { 10, 6 + 14 * dir, 0 }, RL = { -10, 6 - 14 * dir, 0 }, T = { 0, 0, -4 * dir, 0, -0.12, 0 } }, "inout"),
	}, { loop = true, priority = 0 })
end
shuffle("fight_strafe_left", -1)
shuffle("fight_strafe_right", 1)

---------------------------------------------------------------------------
-- 3. PUNCHES -------------------------------------------------------------
---------------------------------------------------------------------------
strike("jab", "punch", 0.36, 0.11,
	{ T = { -22, 6, 0, 0, -0.14, 0.05 }, LA = { 90, -20, 0 } },
	{ T = { -38, 9, 0, 0, -0.15, 0.45 }, H = { 30, -2, 0 }, LA = { 92, -6, 0 }, RA = { 86, -42, 0 } }, 0.05)

strike("double_jab", "punch", 0.5, 0.26,
	{ T = { -34, 8, 0, 0, -0.14, 0.3 }, LA = { 92, -6, 0 } },
	{ T = { -40, 10, 0, 0, -0.16, 0.6 }, H = { 32, -2, 0 }, LA = { 93, -4, 0 }, RA = { 86, -42, 0 } }, 0.05)

strike("cross", "punch", 0.46, 0.15,
	{ T = { -28, 6, 0, 0, -0.16, -0.05 }, RA = { 82, -36, 0 } },
	{ T = { 30, 12, 0, 0, -0.2, 0.6 }, H = { -22, -2, 0 }, RA = { 93, -4, 0 }, LA = { 104, -40, 0 }, RL = { -22, 8, -10 }, LL = { 22, 6, -8 } })

strike("lead_hook", "punch", 0.5, 0.19,
	{ T = { -45, 8, 0, 0, -0.2, 0 }, LA = { 88, 58, 0 }, H = { 30, 0, 0 } },
	{ T = { 32, 10, 0, 0, -0.22, 0.25 }, H = { -10, 0, 0 }, LA = { 92, 12, 0 }, RA = { 90, -44, 0 }, LL = { 18, 6, -12 } })

strike("rear_hook", "punch", 0.56, 0.21,
	{ T = { 30, 8, 0, 0, -0.2, 0 }, RA = { 86, 60, 0 } },
	{ T = { -45, 12, 0, 0, -0.24, 0.3 }, H = { 30, 0, 0 }, RA = { 92, 10, 0 }, LA = { 100, -38, 0 }, RL = { -18, 8, 30 } })

strike("lead_uppercut", "punch", 0.5, 0.2,
	{ T = { -30, 18, -6, 0, -0.5, 0.05 }, LA = { 25, -12, 0 }, H = { 20, 8, 0 } },
	{ T = { 5, -8, 0, 0, 0.05, 0.3 }, H = { 0, -15, 0 }, LA = { 150, -18, 0 } })

strike("rear_uppercut", "punch", 0.55, 0.22,
	{ T = { 10, 18, 6, 0, -0.5, 0.05 }, RA = { 20, -15, 0 } },
	{ T = { 30, -8, 0, 0, 0.05, 0.4 }, H = { -15, -15, 0 }, RA = { 152, -20, 0 }, LA = { 104, -40, 0 } })

strike("jab_body", "punch", 0.42, 0.14,
	{ T = { -25, 20, 0, 0, -0.5, 0 }, LA = { 60, -18, 0 } },
	{ T = { -38, 24, 0, 0, -0.62, 0.5 }, H = { 28, -10, 0 }, LA = { 64, -4, 0 } })

strike("cross_body", "punch", 0.5, 0.17,
	{ T = { -25, 20, 0, 0, -0.5, 0 }, RA = { 50, -30, 0 } },
	{ T = { 28, 26, 0, 0, -0.65, 0.6 }, H = { -18, -10, 0 }, RA = { 62, -2, 0 }, LA = { 104, -40, 0 } })

strike("liver_hook", "punch", 0.55, 0.2,
	{ T = { -48, 22, 8, 0, -0.55, 0 }, LA = { 55, 60, 0 } },
	{ T = { 30, 26, -4, 0, -0.65, 0.25 }, H = { -5, -10, 0 }, LA = { 62, 10, 0 } })

strike("rear_body_hook", "punch", 0.6, 0.22,
	{ T = { 32, 22, -8, 0, -0.55, 0 }, RA = { 52, 60, 0 } },
	{ T = { -42, 26, 4, 0, -0.65, 0.3 }, H = { 25, -10, 0 }, RA = { 64, 12, 0 } })

strike("overhand", "punch", 0.62, 0.25,
	{ T = { -20, -8, 10, 0, -0.1, -0.1 }, RA = { 140, 40, 0 } },
	{ T = { 40, 25, -10, 0, -0.4, 0.65 }, H = { -20, 10, 0 }, RA = { 100, -10, 0 }, RL = { -30, 8, -20 } })

strike("haymaker", "punch", 0.8, 0.34,
	{ T = { 70, -6, 0, 0, -0.1, -0.2 }, H = { -30, 0, 0 }, RA = { 80, 95, 0 }, LA = { 60, -30, 0 } },
	{ T = { -60, 18, 0, 0, -0.3, 0.5 }, H = { 40, 0, 0 }, RA = { 92, 0, 0 }, LA = { 30, 10, 0 }, RL = { -10, 10, 40 } }, 0.12)

add("superman_punch", "punch", 0.75, {
	K(0, {}),
	K(0.14, { T = { -10, -10, 0, 0, 0.4, 0 }, RL = { 70, 6, 0 }, RA = { 30, 10, 0 } }, "out"),
	K(0.3, { T = { 35, 15, 0, 0, 0.6, 1.4 }, RL = { -60, 6, 0 }, LL = { 10, 6, 0 }, RA = { 98, -6, 0 }, LA = { -10, 20, 0 }, H = { -25, -5, 0 } }, "in"),
	K(0.42, { T = { 30, 12, 0, 0, 0.1, 1.2 }, RA = { 95, -6, 0 } }, "linear"),
	K(0.75, {}, "inout"),
}, { hit = 0.3, priority = 3 })

add("bolo_punch", "punch", 0.8, {
	K(0, {}),
	K(0.25, { T = { -40, 0, 0, 0, -0.1, -0.1 }, RA = { -40, 30, 0 } }, "out"),
	K(0.33, { T = { -20, 10, 0, 0, -0.25, 0 }, RA = { -10, 10, 0 } }, "linear"),
	K(0.44, { T = { 25, -4, 0, 0, 0, 0.4 }, RA = { 150, -20, 0 }, H = { -10, -15, 0 } }, "in"),
	K(0.56, { T = { 25, -4, 0, 0, 0, 0.4 }, RA = { 150, -20, 0 } }, "linear"),
	K(0.8, {}, "inout"),
}, { hit = 0.44, priority = 3 })

add("spinning_backfist", "punch", 0.75, {
	K(0, {}),
	K(0.16, { T = { -150, 5, 0, 0, -0.1, 0 }, H = { -60, 0, 0 } }, "out"),
	K(0.32, { T = { -300, 5, 0, 0, -0.1, 0.4 }, H = { 20, 0, 0 }, RA = { 90, 70, 0 } }, "in"),
	K(0.42, { T = { -340, 5, 0, 0, -0.1, 0.4 }, RA = { 90, 40, 0 } }, "linear"),
	K(0.75, { T = { -380, 6, 0, 0, -0.12, 0 } }, "inout"),
}, { hit = 0.32, priority = 3 })

strike("hammerfist", "punch", 0.6, 0.24,
	{ T = { 0, -10, 0, 0, 0.05, 0 }, RA = { 175, -10, 0 }, H = { 0, -10, 0 } },
	{ T = { 10, 30, 0, 0, -0.45, 0.3 }, RA = { 70, -10, 0 }, H = { 0, 15, 0 } })

strike("cuban_counter", "punch", 0.52, 0.18, -- slip then cross
	{ T = { -10, 10, -20, 0.4, -0.3, 0 }, H = { 10, 0, -15 } },
	{ T = { 32, 12, 0, 0, -0.2, 0.6 }, RA = { 94, -4, 0 }, H = { -20, -2, 0 } })

strike("check_hook", "punch", 0.6, 0.2,
	{ T = { -40, 6, 0, 0, -0.15, 0 }, LA = { 90, 55, 0 } },
	{ T = { 40, 8, 0, 0, -0.2, -0.3 }, LA = { 92, 14, 0 }, LL = { 40, 6, -40 }, RL = { -30, 8, -40 } })

---------------------------------------------------------------------------
-- 4. KICKS ---------------------------------------------------------------
---------------------------------------------------------------------------
strike("teep", "kick", 0.62, 0.24,
	{ T = { -10, -6, 0, 0, 0, 0 }, LL = { 90, 4, 0 } },
	{ T = { -15, -18, 0, 0, 0.1, 0.35 }, LL = { 92, 2, 0 }, RL = { -6, 8, 0 }, LA = { 60, -20, 0 }, RA = { 90, -40, 0 } }, 0.08)

strike("front_kick", "kick", 0.68, 0.27,
	{ T = { 10, -4, 0, 0, 0, 0 }, RL = { 70, 4, 0 } },
	{ T = { 20, -14, 0, 0, 0.12, 0.4 }, RL = { 96, 2, 0 }, LL = { -4, 6, 0 }, RA = { 20, 20, 0 } }, 0.08)

strike("roundhouse_low", "kick", 0.62, 0.25,
	{ T = { 20, 0, -6, 0, 0, 0 }, RL = { 10, 30, 0 } },
	{ T = { 55, 4, -12, 0, 0.05, 0.25 }, RL = { 30, 55, 0 }, RA = { -25, 20, 0 }, LA = { 100, -30, 0 }, H = { -40, 0, 0 } })

strike("roundhouse_body", "kick", 0.72, 0.29,
	{ T = { 25, 0, -10, 0, 0, 0 }, RL = { 30, 35, 0 } },
	{ T = { 70, -4, -28, 0, 0.18, 0.3 }, RL = { 70, 68, 0 }, RA = { -35, 30, 0 }, LA = { 104, -32, 0 }, H = { -55, 0, 18 } })

strike("roundhouse_head", "kick", 0.85, 0.35,
	{ T = { 30, 0, -14, 0, 0, 0 }, RL = { 45, 45, 0 } },
	{ T = { 80, -8, -42, 0, 0.3, 0.3 }, RL = { 85, 85, 0 }, RA = { -40, 35, 0 }, LA = { 110, -32, 0 }, H = { -65, 0, 30 } }, 0.1)

strike("lead_roundhouse", "kick", 0.62, 0.25,
	{ T = { -35, 0, 8, 0, 0, 0 }, LL = { 30, 35, 0 } },
	{ T = { -70, -4, 24, 0, 0.15, 0.2 }, LL = { 68, 66, 0 }, LA = { -30, 25, 0 }, H = { 55, 0, -15 } })

strike("side_kick", "kick", 0.72, 0.28,
	{ T = { -70, 0, 15, 0, 0.05, 0 }, LL = { 60, 30, 70 } },
	{ T = { -85, -4, 38, 0, 0.12, 0.6 }, LL = { 85, 70, 80 }, H = { 75, 0, -20 }, LA = { 30, 20, 0 } }, 0.1)

add("spinning_back_kick", "kick", 0.9, {
	K(0, {}),
	K(0.2, { T = { -150, 10, 0, 0, 0, 0 }, H = { -150 + 180, 0, 0 } }, "out"),
	K(0.36, { T = { -180, 30, 0, 0, 0.1, 0.4 }, H = { 160, -20, 0 }, RL = { -88, 4, 0 }, LA = { 60, 20, 0 }, RA = { 60, 20, 0 } }, "in"),
	K(0.5, { T = { -185, 28, 0, 0, 0.1, 0.4 }, RL = { -85, 4, 0 } }, "linear"),
	K(0.9, { T = { -340, 6, 0, 0, -0.1, 0 } }, "inout"),
}, { hit = 0.36, priority = 3 })

strike("axe_kick", "kick", 0.85, 0.36,
	{ T = { 0, -18, 0, 0, 0.1, 0 }, RL = { 150, 10, 0 }, LA = { 40, 30, 0 }, RA = { 40, 30, 0 } },
	{ T = { 5, 15, 0, 0, -0.15, 0.4 }, RL = { 45, 4, 0 }, H = { 0, 15, 0 } }, 0.1)

strike("crescent_kick", "kick", 0.78, 0.32,
	{ T = { 0, -10, 0, 0, 0.05, 0 }, RL = { 110, -30, 0 } },
	{ T = { 40, -8, -10, 0, 0.1, 0.2 }, RL = { 110, 60, 0 }, H = { -20, 0, 0 } })

strike("oblique_kick", "kick", 0.55, 0.22,
	{ T = { -20, 0, 0, 0, 0, 0 }, LL = { 40, 10, 40 } },
	{ T = { -30, -6, 10, 0, 0, 0.3 }, LL = { 45, 25, 70 } })

strike("stomp", "kick", 0.7, 0.3,
	{ T = { 0, -8, 0, 0, 0.15, 0 }, RL = { 85, 4, 0 } },
	{ T = { 5, 20, 0, 0, -0.35, 0.3 }, RL = { 20, 2, 0 }, LA = { 40, 25, 0 }, RA = { 40, 25, 0 } })

add("tornado_kick", "kick", 1.0, {
	K(0, {}),
	K(0.18, { T = { -120, 6, 0, 0, 0.2, 0 }, LL = { 40, 20, 0 } }, "out"),
	K(0.3, { T = { -250, -6, -18, 0, 0.7, 0.2 }, LL = { 70, 30, 0 }, RL = { 20, 30, 0 } }, "linear"),
	K(0.42, { T = { -300, -10, -40, 0, 0.8, 0.5 }, RL = { 88, 85, 0 }, LL = { 0, 10, 0 }, H = { -60, 0, 25 } }, "in"),
	K(0.55, { T = { -320, -6, -30, 0, 0.3, 0.5 }, RL = { 70, 60, 0 } }, "linear"),
	K(1.0, { T = { -380, 6, 0, 0, -0.12, 0 } }, "inout"),
}, { hit = 0.42, priority = 3 })

strike("question_mark_kick", "kick", 0.85, 0.36,
	{ T = { 30, 0, -10, 0, 0, 0 }, RL = { 70, 20, 0 } }, -- fakes low...
	{ T = { 70, -10, -44, 0, 0.3, 0.3 }, RL = { 95, 75, 0 }, H = { -60, 0, 30 } }) -- ...lands high

---------------------------------------------------------------------------
-- 5. KNEES, ELBOWS, HEADBUTT --------------------------------------------
---------------------------------------------------------------------------
strike("knee_rear", "knee", 0.55, 0.22,
	{ T = { 5, -10, 0, 0, 0.05, 0 }, RL = { 40, 4, 0 }, LA = { 110, -20, 0 }, RA = { 110, -20, 0 } },
	{ T = { 10, -18, 0, 0, 0.25, 0.45 }, RL = { 115, 2, 0 }, LA = { 95, -10, 0 }, RA = { 95, -10, 0 }, H = { 0, 10, 0 } })

strike("knee_lead", "knee", 0.5, 0.2,
	{ T = { -15, -8, 0, 0, 0.05, 0 }, LL = { 40, 4, 0 } },
	{ T = { -15, -16, 0, 0, 0.22, 0.35 }, LL = { 112, 2, 0 } })

add("flying_knee", "knee", 0.9, {
	K(0, {}),
	K(0.15, { T = { 0, 10, 0, 0, -0.3, 0 }, RL = { -30, 4, 0 }, LL = { 20, 4, 0 } }, "out"),
	K(0.36, { T = { 10, -20, 0, 0, 1.2, 1.8 }, RL = { 130, 2, 0 }, LL = { -20, 4, 0 }, LA = { 150, 10, 0 }, RA = { 30, 10, 0 }, H = { 0, 12, 0 } }, "in"),
	K(0.5, { T = { 10, -14, 0, 0, 0.7, 1.6 }, RL = { 120, 2, 0 } }, "linear"),
	K(0.9, {}, "inout"),
}, { hit = 0.36, priority = 3 })

strike("clinch_knee", "knee", 0.6, 0.25,
	{ T = { 0, 20, 0, 0, -0.1, 0.2 }, LA = { 120, -40, 0 }, RA = { 120, -40, 0 }, RL = { -40, 6, 0 } },
	{ T = { 0, -10, 0, 0, 0.2, 0.4 }, LA = { 100, -45, 0 }, RA = { 100, -45, 0 }, RL = { 118, 2, 0 }, H = { 0, 20, 0 } })

strike("elbow_horizontal", "elbow", 0.45, 0.17,
	{ T = { 35, 6, 0, 0, -0.15, 0 }, RA = { 95, 70, 30 } },
	{ T = { -40, 10, 0, 0, -0.18, 0.4 }, RA = { 98, -50, 30 }, H = { 30, 0, 0 } })

strike("elbow_lead", "elbow", 0.42, 0.15,
	{ T = { -40, 6, 0, 0, -0.15, 0 }, LA = { 95, 70, -30 } },
	{ T = { 35, 10, 0, 0, -0.18, 0.35 }, LA = { 98, -50, -30 }, H = { -20, 0, 0 } })

strike("elbow_uppercut", "elbow", 0.5, 0.19,
	{ T = { 10, 14, 0, 0, -0.35, 0 }, RA = { 30, -30, 0 } },
	{ T = { 25, -10, 0, 0, 0.05, 0.4 }, RA = { 165, -40, 0 }, H = { -10, -15, 0 } })

strike("elbow_downward", "elbow", 0.6, 0.24,
	{ T = { 0, -12, 0, 0, 0.1, 0 }, RA = { 178, -10, 0 } },
	{ T = { 10, 28, 0, 0, -0.4, 0.4 }, RA = { 85, -40, 0 }, H = { 0, 18, 0 } })

add("spinning_elbow", "elbow", 0.75, {
	K(0, {}),
	K(0.16, { T = { -140, 6, 0, 0, -0.1, 0 } }, "out"),
	K(0.3, { T = { -290, 8, 0, 0, -0.12, 0.45 }, RA = { 95, 80, 30 }, H = { 20, 0, 0 } }, "in"),
	K(0.42, { T = { -320, 8, 0, 0, -0.12, 0.4 }, RA = { 95, 60, 30 } }, "linear"),
	K(0.75, { T = { -380, 6, 0, 0, -0.12, 0 } }, "inout"),
}, { hit = 0.3, priority = 3 })

strike("headbutt", "head", 0.55, 0.22,
	{ T = { 0, -18, 0, 0, 0.05, -0.2 }, H = { 0, -25, 0 }, LA = { 110, -40, 0 }, RA = { 110, -40, 0 } },
	{ T = { 0, 30, 0, 0, -0.2, 0.6 }, H = { 0, 30, 0 }, LA = { 100, -45, 0 }, RA = { 100, -45, 0 } }, 0.1)

---------------------------------------------------------------------------
-- 6. BATON & RIOT SHIELD (Spartan mode) ----------------------------------
---------------------------------------------------------------------------
strike("baton_swing", "baton", 0.5, 0.19,
	{ T = { 40, 4, 0, 0, -0.1, 0 }, RA = { 110, 80, -30 } },
	{ T = { -35, 10, 0, 0, -0.2, 0.4 }, RA = { 95, -40, 30 }, H = { 20, 0, 0 } })

strike("baton_backhand", "baton", 0.5, 0.19,
	{ T = { -40, 4, 0, 0, -0.1, 0 }, RA = { 100, -60, 40 } },
	{ T = { 35, 8, 0, 0, -0.15, 0.35 }, RA = { 95, 60, -30 }, H = { -10, 0, 0 } })

strike("baton_overhead", "baton", 0.7, 0.29,
	{ T = { 10, -14, 0, 0, 0.1, -0.1 }, RA = { 200, 0, 0 }, H = { 0, -10, 0 } },
	{ T = { 0, 26, 0, 0, -0.4, 0.5 }, RA = { 70, -10, 0 }, H = { 0, 15, 0 } }, 0.1)

strike("baton_thrust", "baton", 0.5, 0.2,
	{ T = { 20, 4, 0, 0, -0.1, -0.2 }, RA = { 70, 10, 0 } },
	{ T = { 25, 14, 0, 0, -0.25, 0.8 }, RA = { 92, -10, 0 } })

strike("baton_low_sweep", "baton", 0.62, 0.25,
	{ T = { 40, 20, 0, 0, -0.45, 0 }, RA = { 30, 70, 0 } },
	{ T = { -40, 26, 0, 0, -0.55, 0.3 }, RA = { 35, -50, 0 } })

add("baton_flurry", "baton", 0.95, {
	K(0, {}),
	K(0.1, { T = { 40, 4, 0, 0, -0.1, 0 }, RA = { 110, 80, -30 } }, "out"),
	K(0.2, { T = { -30, 10, 0, 0, -0.2, 0.3 }, RA = { 95, -40, 30 } }, "in"),
	K(0.3, { T = { -35, 6, 0, 0, -0.15, 0.3 }, RA = { 110, -60, 40 } }, "out"),
	K(0.42, { T = { 35, 8, 0, 0, -0.15, 0.4 }, RA = { 95, 60, -30 } }, "in"),
	K(0.55, { T = { 10, -14, 0, 0, 0.1, 0.2 }, RA = { 200, 0, 0 } }, "out"),
	K(0.66, { T = { 0, 26, 0, 0, -0.4, 0.6 }, RA = { 70, -10, 0 } }, "in"),
	K(0.95, {}, "inout"),
}, { hit = 0.66, priority = 3 })

strike("shield_bash", "shield", 0.55, 0.21,
	{ T = { -40, 4, 0, 0, -0.1, -0.2 }, LA = { 88, -30, 0 } },
	{ T = { -30, 14, 0, 0, -0.2, 0.9 }, LA = { 92, -45, 0 }, H = { 25, 5, 0 } })

add("shield_charge", "shield", 1.0, {
	K(0, {}),
	K(0.18, { T = { -40, 20, 0, 0, -0.3, -0.3 }, LA = { 90, -55, 0 }, H = { 30, 10, 0 } }, "out"),
	K(0.48, { T = { -35, 24, 0, 0, -0.3, 2.4 }, LA = { 92, -55, 0 }, LL = { 40, 6, 0 }, RL = { -40, 6, 0 } }, "in"),
	K(0.6, { T = { -35, 20, 0, 0, -0.3, 2.4 }, LA = { 92, -55, 0 } }, "linear"),
	K(1.0, {}, "inout"),
}, { hit = 0.48, priority = 3 })

strike("shield_uppercut", "shield", 0.6, 0.24,
	{ T = { -20, 18, 0, 0, -0.45, 0 }, LA = { 40, -40, 0 } },
	{ T = { -25, -10, 0, 0, 0.1, 0.4 }, LA = { 150, -40, 0 }, H = { 20, -12, 0 } })

---------------------------------------------------------------------------
-- 7. DEFENCE ---------------------------------------------------------------
---------------------------------------------------------------------------
local function quick(name: string, cat: string, dur: number, peakT: number, pose: Pose, priority: number?)
	add(name, cat, dur, {
		K(0, {}),
		K(peakT, pose, "out"),
		K(dur * 0.7, pose, "linear"),
		K(dur, {}, "inout"),
	}, { priority = priority or 2 })
end

quick("block_impact", "defense", 0.28, 0.05, { T = { -10, 4, 0, 0, -0.3, -0.35 }, H = { 8, 18, 0 }, LA = { 135, -48, 20 }, RA = { 132, -50, -20 } })
quick("shield_impact", "defense", 0.3, 0.05, { T = { -25, 0, 0, 0, -0.25, -0.4 }, H = { 20, 12, 0 }, LA = { 98, -55, 0 } })
quick("block_body", "defense", 0.4, 0.06, { T = { -10, 24, 0, 0, -0.5, 0 }, LA = { 60, -50, 0 }, RA = { 58, -52, -20 }, H = { 8, 10, 0 } })
quick("parry_lead", "defense", 0.42, 0.06, { T = { 25, 4, 0, 0, -0.15, 0 }, LA = { 110, 40, 0 }, H = { 15, 0, 0 } }, 4)
quick("parry_rear", "defense", 0.42, 0.06, { T = { -35, 4, 0, 0, -0.15, 0 }, RA = { 110, 45, -40 }, H = { 25, 0, 0 } }, 4)
quick("parry_shield", "defense", 0.45, 0.06, { T = { 20, 6, 0, 0, -0.2, 0.3 }, LA = { 110, 20, 0 }, H = { 10, 0, 0 } }, 4)
quick("parry_baton", "defense", 0.45, 0.06, { T = { 20, 4, 0, 0, -0.15, 0.2 }, RA = { 140, -60, 80 }, H = { 5, -8, 0 } }, 4)
quick("slip_left", "evade", 0.4, 0.1, { T = { 10, 12, -26, -0.7, -0.35, 0 }, H = { 0, 0, -18 } })
quick("slip_right", "evade", 0.4, 0.1, { T = { -10, 12, 26, 0.7, -0.35, 0 }, H = { 0, 0, 18 } })
quick("duck", "evade", 0.45, 0.1, { T = { 0, 30, 0, 0, -0.9, 0 }, H = { 0, -25, 0 }, LL = { 35, 15, 0 }, RL = { -35, 15, 0 } })

add("weave_left", "evade", 0.55, {
	K(0, {}),
	K(0.14, { T = { 0, 25, 10, 0.4, -0.85, 0 }, H = { 0, -20, 0 } }, "out"),
	K(0.3, { T = { 0, 28, -10, -0.5, -0.9, 0 }, H = { 0, -22, 0 } }, "inout"),
	K(0.55, {}, "inout"),
}, { priority = 2 })
mirrorAnim(Library.weave_left, "weave_right")

quick("backstep", "evade", 0.4, 0.1, { T = { 0, -12, 0, 0, -0.05, -0.4 }, LL = { -10, 6, 0 }, RL = { -30, 6, 0 }, H = { 0, 6, 0 } })
quick("sidestep_left", "evade", 0.4, 0.1, { T = { 15, 6, -12, -0.4, -0.25, 0 }, LL = { 0, 30, 0 }, RL = { 0, 4, 0 } })
quick("sidestep_right", "evade", 0.4, 0.1, { T = { -15, 6, 12, 0.4, -0.25, 0 }, RL = { 0, 30, 0 }, LL = { 0, 4, 0 } })
quick("dash_forward", "evade", 0.4, 0.1, { T = { 0, 22, 0, 0, -0.3, 0.4 }, LL = { 40, 6, 0 }, RL = { -45, 6, 0 } })
quick("guard_break", "reaction", 0.9, 0.08, { T = { 0, -20, 0, 0, -0.1, -0.5 }, H = { 0, -30, 0 }, LA = { 40, 70, 0 }, RA = { 50, 75, 0 } }, 5)

---------------------------------------------------------------------------
-- 8. HIT REACTIONS -------------------------------------------------------
---------------------------------------------------------------------------
quick("hit_head_left", "reaction", 0.42, 0.05, { T = { 20, -4, -8, 0, -0.1, -0.15 }, H = { 45, -8, -20 } }, 4)
quick("hit_head_right", "reaction", 0.42, 0.05, { T = { -20, -4, 8, 0, -0.1, -0.15 }, H = { -45, -8, 20 } }, 4)
quick("hit_head_back", "reaction", 0.45, 0.05, { T = { 0, -18, 0, 0, -0.05, -0.4 }, H = { 0, -40, 0 }, LA = { 70, 0, 0 }, RA = { 70, 0, 0 } }, 4)
quick("hit_uppercut", "reaction", 0.55, 0.06, { T = { 0, -26, 0, 0, 0.1, -0.3 }, H = { 0, -55, 0 }, LA = { 40, 30, 0 }, RA = { 40, 30, 0 } }, 4)
quick("hit_body", "reaction", 0.5, 0.06, { T = { 0, 30, 0, 0, -0.35, -0.3 }, H = { 0, 15, 0 }, LA = { 50, -40, 0 }, RA = { 45, -40, 0 } }, 4)
quick("hit_liver", "reaction", 0.7, 0.07, { T = { -10, 36, 18, 0, -0.55, -0.2 }, H = { 10, 20, 10 }, RA = { 30, -50, 0 }, LA = { 40, -20, 0 } }, 4)
quick("hit_leg", "reaction", 0.45, 0.06, { T = { 0, 6, 12, 0, -0.35, 0 }, LL = { -10, 25, 0 }, H = { 0, 10, 0 } }, 4)
quick("hit_baton", "reaction", 0.5, 0.05, { T = { 25, -10, -14, 0, -0.15, -0.3 }, H = { 55, -12, -25 }, LA = { 60, 40, 0 } }, 4)
quick("stagger_back", "reaction", 0.75, 0.1, { T = { 0, -22, 0, 0, -0.1, -0.9 }, H = { 0, -25, 0 }, LA = { 30, 50, 0 }, RA = { 30, 50, 0 }, LL = { -15, 10, 0 }, RL = { 20, 10, 0 } }, 4)
add("stagger_spin", "reaction", 0.85, {
	K(0, {}),
	K(0.25, { T = { 140, -10, 10, 0, -0.2, -0.3 }, H = { 40, -20, 20 }, LA = { 60, 70, 0 }, RA = { 30, 60, 0 } }, "out"),
	K(0.55, { T = { 300, 4, 0, 0, -0.25, -0.3 } }, "inout"),
	K(0.85, { T = { 360, 0, 0, 0, 0, 0 } }, "inout"),
}, { priority = 4 })
quick("parried_stagger", "reaction", 1.1, 0.08, { T = { 25, -24, 0, 0, -0.05, -0.6 }, H = { -15, -30, 0 }, LA = { 140, 60, 0 }, RA = { 150, 70, 0 }, LL = { -10, 10, 0 } }, 5)

---------------------------------------------------------------------------
-- 9. KNOCKDOWNS & GETTING UP ---------------------------------------------
---------------------------------------------------------------------------
add("ko_fall_back", "ko", 0.95, {
	K(0, {}),
	K(0.2, { T = { 0, -28, 0, 0, -0.4, -0.5 }, H = { 0, -40, 0 }, LA = { 60, 50, 0 }, RA = { 60, 50, 0 } }, "out"),
	K(0.6, { T = { 0, -80, 4, 0, -2.2, -1.4 }, H = { 0, -10, 0 }, LA = { 130, 40, 0 }, RA = { 110, 50, 0 }, LL = { 30, 8, 0 }, RL = { 15, 14, 0 } }, "in"),
	K(0.72, { T = { 0, -92, 0, 0, -2.55, -1.6 }, H = { 0, 15, 0 } }, "out"),
	K(0.95, { T = { 0, -90, 0, 0, -2.5, -1.6 }, H = { 0, 10, 0 }, LA = { 120, 40, 0 }, RA = { 100, 50, 0 }, LL = { 10, 8, 0 }, RL = { 4, 14, 0 } }, "inout"),
}, { priority = 6 })

add("ko_fall_forward", "ko", 1.0, {
	K(0, {}),
	K(0.25, { T = { 0, 25, 0, 0, -0.6, 0.2 }, H = { 0, 30, 0 }, LA = { 20, 10, 0 }, RA = { 20, 10, 0 }, LL = { 25, 6, 0 } }, "out"),
	K(0.65, { T = { 0, 82, 0, 0, -2.2, 1.4 }, H = { 30, -10, 0 }, LA = { 150, 20, 0 }, RA = { 40, 30, 0 } }, "in"),
	K(0.78, { T = { 0, 92, 0, 0, -2.55, 1.6 } }, "out"),
	K(1.0, { T = { 0, 90, 0, 0, -2.5, 1.6 }, H = { 40, -20, 0 }, LA = { 170, 20, 0 }, RA = { 20, 30, 0 }, LL = { 0, 6, 0 }, RL = { 0, 10, 0 } }, "inout"),
}, { priority = 6 })

add("ko_spin_drop", "ko", 1.1, {
	K(0, {}),
	K(0.3, { T = { 120, -10, 10, 0, -0.4, 0 }, H = { 50, -20, 20 }, LA = { 80, 70, 0 }, RA = { 60, 60, 0 } }, "out"),
	K(0.7, { T = { 200, -60, 0, 0, -1.8, -1.0 }, LA = { 130, 40, 0 } }, "in"),
	K(0.85, { T = { 180, -92, 0, 0, -2.55, -1.6 } }, "out"),
	K(1.1, { T = { 180, -90, 0, 0, -2.5, -1.6 }, H = { 0, 10, 0 }, LA = { 120, 40, 0 }, RA = { 100, 50, 0 }, LL = { 10, 8, 0 }, RL = { 4, 14, 0 } }, "inout"),
}, { priority = 6 })

add("ko_faceplant", "ko", 0.7, { -- stiff, out cold before the floor
	K(0, {}),
	K(0.5, { T = { 0, 88, 0, 0, -2.3, 1.5 }, LA = { 0, 5, 0 }, RA = { 0, 5, 0 }, LL = { 0, 3, 0 }, RL = { 0, 3, 0 } }, "in"),
	K(0.58, { T = { 0, 92, 0, 0, -2.55, 1.6 } }, "out"),
	K(0.7, { T = { 0, 90, 0, 0, -2.5, 1.6 }, H = { 40, -20, 0 }, LA = { 10, 6, 0 }, RA = { 10, 6, 0 } }, "inout"),
}, { priority = 6 })

add("getup_struggle", "ko", 0.5, { -- played every time you mash while down (on your back)
	K(0, { T = { 0, -90, 0, 0, -2.5, -1.6 }, LA = { 120, 40, 0 }, RA = { 100, 50, 0 } }),
	K(0.18, { T = { 0, -70, 6, 0, -2.25, -1.4 }, H = { 0, 25, 0 }, LA = { 30, 40, 0 }, RA = { 20, 40, 0 }, LL = { 30, 10, 0 } }, "out"),
	K(0.5, { T = { 0, -88, 0, 0, -2.5, -1.6 }, H = { 0, 10, 0 }, LA = { 110, 40, 0 }, RA = { 100, 50, 0 } }, "inout"),
}, { priority = 6 })

add("getup_back", "ko", 1.3, {
	K(0, { T = { 0, -90, 0, 0, -2.5, -1.6 }, LA = { 120, 40, 0 }, RA = { 100, 50, 0 } }),
	K(0.35, { T = { 0, -40, 0, 0, -1.9, -0.9 }, H = { 0, 25, 0 }, LA = { -20, 30, 0 }, RA = { -20, 30, 0 }, LL = { 80, 10, 0 }, RL = { 80, 14, 0 } }, "out"),
	K(0.7, { T = { 0, 30, 0, 0, -1.2, 0.2 }, H = { 0, -10, 0 }, LA = { 10, 20, 0 }, RA = { 60, 20, 0 }, LL = { 60, 10, 0 }, RL = { -40, 10, 0 } }, "inout"),
	K(1.0, { T = { 0, 18, 0, 0, -0.5, 0 }, LA = { 20, 20, 0 }, RA = { 30, 20, 0 } }, "inout"),
	K(1.3, {}, "inout"),
}, { priority = 6 })

add("getup_front", "ko", 1.25, {
	K(0, { T = { 0, 90, 0, 0, -2.5, 1.6 }, LA = { 170, 20, 0 }, RA = { 20, 30, 0 } }),
	K(0.35, { T = { 0, 60, 0, 0, -1.9, 1.0 }, LA = { 90, 20, 0 }, RA = { 90, 20, 0 }, H = { 0, -30, 0 } }, "out"),
	K(0.75, { T = { 0, 35, 0, 0, -1.1, 0.4 }, LA = { 40, 20, 0 }, RA = { 40, 20, 0 }, LL = { 70, 10, 0 } }, "inout"),
	K(1.25, {}, "inout"),
}, { priority = 6 })

add("ringout_stumble", "ko", 1.0, {
	K(0, {}),
	K(0.2, { T = { 0, -20, 0, 0, -0.1, -0.5 }, LA = { 100, 70, 0 }, RA = { 110, 75, 0 }, H = { 0, -20, 0 } }, "out"),
	K(0.5, { T = { 0, -12, 10, 0, -0.2, -0.9 }, LA = { 140, 80, 0 }, RA = { 60, 70, 0 }, LL = { -25, 8, 0 }, RL = { 25, 8, 0 } }, "inout"),
	K(1.0, { T = { 0, 10, 0, 0, -0.4, -0.6 }, H = { 0, 25, 0 }, LA = { 10, 10, 0 }, RA = { 10, 10, 0 } }, "inout"),
}, { priority = 6 })

---------------------------------------------------------------------------
-- 10. INTROS, TAUNTS & RESULTS --------------------------------------------
---------------------------------------------------------------------------
add("taunt_beckon", "taunt", 1.4, {
	K(0, {}),
	K(0.2, { T = { 0, -4, 0, 0, 0, 0 }, RA = { 85, -10, 60 }, LA = { 20, 10, 0 }, H = { 0, -8, 0 } }, "out"),
	K(0.45, { RA = { 100, -15, 60 } }, "inout"),
	K(0.7, { RA = { 85, -10, 60 } }, "inout"),
	K(0.95, { RA = { 100, -15, 60 } }, "inout"),
	K(1.4, {}, "inout"),
}, { priority = 2 })

add("taunt_chest_pound", "taunt", 1.6, {
	K(0, {}),
	K(0.2, { T = { 0, -10, 0, 0, 0, 0 }, H = { 0, -15, 0 }, RA = { 90, -70, 0 }, LA = { 90, -70, 0 } }, "out"),
	K(0.4, { RA = { 70, -75, 0 }, LA = { 95, -70, 0 } }, "in"),
	K(0.6, { RA = { 95, -70, 0 }, LA = { 70, -75, 0 } }, "in"),
	K(0.8, { RA = { 70, -75, 0 }, LA = { 95, -70, 0 } }, "in"),
	K(1.0, { RA = { 95, -70, 0 }, LA = { 70, -75, 0 } }, "in"),
	K(1.6, {}, "inout"),
}, { priority = 2 })

add("taunt_neck_crack", "taunt", 1.6, {
	K(0, {}),
	K(0.4, { H = { 0, 0, 40 }, T = { 0, 0, 0, 0, 0, 0 } }, "inout"),
	K(0.5, { H = { 0, 0, 46 } }, "in"),
	K(0.9, { H = { 0, 0, -40 } }, "inout"),
	K(1.0, { H = { 0, 0, -46 } }, "in"),
	K(1.6, {}, "inout"),
}, { priority = 2 })

add("taunt_shadowbox", "taunt", 1.8, {
	K(0, {}),
	K(0.2, { T = { -38, 9, 0, 0, -0.15, 0.3 }, LA = { 92, -6, 0 } }, "in"),
	K(0.4, { T = { -10, 6, 0, 0, -0.12, 0 }, LA = { 96, -28, 0 } }, "out"),
	K(0.6, { T = { 30, 12, 0, 0, -0.2, 0.4 }, RA = { 93, -4, 0 } }, "in"),
	K(0.8, { T = { -10, 6, 0, 0, -0.12, 0 }, RA = { 84, -40, 0 } }, "out"),
	K(1.0, { T = { 10, 18, 0, 0, -0.5, 0 } }, "inout"),
	K(1.2, { T = { -10, 18, 0, 0, -0.5, 0 } }, "inout"),
	K(1.8, {}, "inout"),
}, { priority = 2 })

add("taunt_bow", "taunt", 1.8, {
	K(0, {}),
	K(0.5, { T = { 0, 45, 0, 0, -0.2, 0 }, H = { 0, 20, 0 }, LA = { 5, 4, 0 }, RA = { 5, 4, 0 }, LL = { 0, 3, 0 }, RL = { 0, 3, 0 } }, "inout"),
	K(1.2, { T = { 0, 45, 0, 0, -0.2, 0 } }, "linear"),
	K(1.8, {}, "inout"),
}, { priority = 2 })

add("taunt_flex", "taunt", 1.8, {
	K(0, {}),
	K(0.35, { T = { 0, -6, 0, 0, 0.05, 0 }, H = { 0, -10, 0 }, LA = { 0, 90, 0 }, RA = { 0, 90, 0 } }, "out"),
	K(0.6, { LA = { 60, 90, 0 }, RA = { 60, 90, 0 } }, "inout"),
	K(1.2, { LA = { 65, 92, 0 }, RA = { 65, 92, 0 } }, "linear"),
	K(1.8, {}, "inout"),
}, { priority = 2 })

add("taunt_shrug", "taunt", 1.2, {
	K(0, {}),
	K(0.3, { T = { 0, -4, 0, 0, 0.12, 0 }, H = { 0, 0, 12 }, LA = { 30, 40, -40 }, RA = { 30, 40, 40 } }, "out"),
	K(0.8, { T = { 0, -4, 0, 0, 0.1, 0 }, LA = { 30, 40, -40 }, RA = { 30, 40, 40 } }, "linear"),
	K(1.2, {}, "inout"),
}, { priority = 2 })

add("taunt_slit", "taunt", 1.4, {
	K(0, {}),
	K(0.3, { RA = { 100, -70, 0 }, H = { 0, -10, 0 } }, "out"),
	K(0.7, { RA = { 100, 10, 0 } }, "in"),
	K(1.0, { RA = { 100, 10, 0 } }, "linear"),
	K(1.4, {}, "inout"),
}, { priority = 2 })

add("intro_shoulder_roll", "intro", 2.0, {
	K(0, { T = { 0, 0, 0, 0, 0, 0 }, LA = { 0, 8, 0 }, RA = { 0, 8, 0 } }),
	K(0.5, { T = { 0, 0, 10, 0, 0.1, 0 }, LA = { -20, 20, 0 }, RA = { 20, 10, 0 } }, "inout"),
	K(1.0, { T = { 0, 0, -10, 0, 0.1, 0 }, LA = { 20, 10, 0 }, RA = { -20, 20, 0 } }, "inout"),
	K(1.5, { T = { 0, 0, 10, 0, 0, 0 }, H = { 0, 0, 30 } }, "inout"),
	K(2.0, {}, "inout"),
}, { priority = 2 })

add("intro_bounce", "intro", 1.6, {
	K(0, {}),
	K(0.2, { T = { 0, 4, 0, 0, 0.35, 0 }, LL = { 5, 6, 0 }, RL = { -5, 6, 0 } }, "out"),
	K(0.4, { T = { 0, 6, 0, 0, -0.1, 0 } }, "in"),
	K(0.6, { T = { 0, 4, 0, 0, 0.35, 0 } }, "out"),
	K(0.8, { T = { 0, 6, 0, 0, -0.1, 0 } }, "in"),
	K(1.0, { T = { 0, 4, 0, 0, 0.35, 0 } }, "out"),
	K(1.2, { T = { 0, 6, 0, 0, -0.1, 0 } }, "in"),
	K(1.6, {}, "inout"),
}, { priority = 2 })

add("intro_glove_tap", "intro", 1.4, {
	K(0, {}),
	K(0.3, { T = { 0, 6, 0, 0, -0.1, 0 }, LA = { 90, -40, 0 }, RA = { 90, -40, 0 }, H = { 0, 8, 0 } }, "out"),
	K(0.5, { LA = { 92, -55, 0 }, RA = { 92, -55, 0 } }, "in"),
	K(0.7, { LA = { 90, -35, 0 }, RA = { 90, -35, 0 } }, "out"),
	K(0.9, { LA = { 92, -55, 0 }, RA = { 92, -55, 0 } }, "in"),
	K(1.4, {}, "inout"),
}, { priority = 2 })

add("intro_wrap_hands", "intro", 2.2, {
	K(0, {}),
	K(0.4, { T = { 0, 14, 0, 0, 0, 0 }, H = { 0, 30, 0 }, LA = { 55, -40, 0 }, RA = { 60, -30, 30 } }, "inout"),
	K(0.8, { RA = { 70, -50, -30 } }, "inout"),
	K(1.2, { RA = { 60, -30, 30 } }, "inout"),
	K(1.6, { RA = { 70, -50, -30 } }, "inout"),
	K(2.2, {}, "inout"),
}, { priority = 2 })

add("victory_arms_up", "result", 2.4, {
	K(0, {}),
	K(0.35, { T = { 0, -10, 0, 0, 0.1, 0 }, H = { 0, -25, 0 }, LA = { 170, 25, 0 }, RA = { 170, 25, 0 } }, "out"),
	K(2.0, { T = { 0, -12, 0, 0, 0.12, 0 }, H = { 0, -28, 0 }, LA = { 172, 28, 0 }, RA = { 172, 28, 0 } }, "linear"),
	K(2.4, {}, "inout"),
}, { priority = 2 })

add("victory_point", "result", 2.0, {
	K(0, {}),
	K(0.3, { T = { 0, -4, 0, 0, 0, 0 }, RA = { 110, -20, 0 }, H = { 0, -6, 0 } }, "out"),
	K(1.6, { RA = { 112, -20, 0 } }, "linear"),
	K(2.0, {}, "inout"),
}, { priority = 2 })

add("victory_roar", "result", 2.2, {
	K(0, {}),
	K(0.4, { T = { 0, 18, 0, 0, -0.3, 0 }, H = { 0, -30, 0 }, LA = { 30, 60, 0 }, RA = { 30, 60, 0 } }, "out"),
	K(1.8, { T = { 0, 20, 0, 0, -0.32, 0 }, LA = { 32, 62, 0 }, RA = { 32, 62, 0 } }, "linear"),
	K(2.2, {}, "inout"),
}, { priority = 2 })

add("defeat_kneel", "result", 2.4, {
	K(0, {}),
	K(0.6, { T = { 0, 30, 0, 0, -1.3, 0.3 }, H = { 0, 30, 0 }, LL = { 90, 6, 0 }, RL = { -10, 6, 0 }, LA = { 20, 10, 0 }, RA = { 20, 10, 0 } }, "inout"),
	K(2.4, { T = { 0, 34, 0, 0, -1.32, 0.3 }, H = { 0, 35, 0 }, LL = { 90, 6, 0 }, RL = { -10, 6, 0 } }, "linear"),
}, { priority = 2 })

add("defeat_head_shake", "result", 2.0, {
	K(0, {}),
	K(0.3, { H = { 25, 25, 0 }, T = { 0, 10, 0, 0, -0.05, 0 } }, "inout"),
	K(0.6, { H = { -25, 25, 0 } }, "inout"),
	K(0.9, { H = { 25, 25, 0 } }, "inout"),
	K(1.2, { H = { -25, 25, 0 } }, "inout"),
	K(2.0, {}, "inout"),
}, { priority = 2 })

add("respect_fist_bump", "result", 1.6, {
	K(0, {}),
	K(0.4, { RA = { 90, -10, 0 }, T = { 10, 6, 0, 0, 0, 0.2 } }, "out"),
	K(1.2, { RA = { 90, -10, 0 } }, "linear"),
	K(1.6, {}, "inout"),
}, { priority = 2 })

---------------------------------------------------------------------------
-- Mirrored variants of every strike & directional reaction
---------------------------------------------------------------------------
local MIRROR_CATEGORIES = { punch = true, kick = true, knee = true, elbow = true }
local toMirror: { Anim } = {}
for _, name in Order do
	local a = Library[name]
	if MIRROR_CATEGORIES[a.category] then
		table.insert(toMirror, a)
	end
end
for _, a in toMirror do
	mirrorAnim(a, a.name .. "_m")
end

---------------------------------------------------------------------------
local AnimationLibrary = {}
AnimationLibrary.Anims = Library
AnimationLibrary.Order = Order
AnimationLibrary.mirrorPose = mirrorPose

function AnimationLibrary.get(name: string): Anim?
	return Library[name]
end

function AnimationLibrary.count(): number
	return #Order
end

-- Server needs the impact time for authoritative hit detection.
function AnimationLibrary.hitTime(name: string): number
	local a = Library[name]
	return if a and a.hit then a.hit else 0.2
end

function AnimationLibrary.duration(name: string): number
	local a = Library[name]
	return if a then a.duration else 0.5
end

return AnimationLibrary
